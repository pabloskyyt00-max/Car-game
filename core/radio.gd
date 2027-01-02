extends Node
## La radio del coche y la música de los menús. Cuatro emisoras que siguen su programación aunque no las estés oyendo: al volver a
## una, va por donde tenga que ir. Entre canción y canción, sintonía y a veces el boletín, que habla de lo que pasa en tu partida.
## Decide sola qué toca: tema del juego en los menús, radio al volante, y nada durante una repetición.
signal tuned                       ## has cambiado de emisora o la has apagado
signal song_started                ## empieza una canción o entra una locución
const DIR := "res://assets/audio/radio/%s.ogg"
const LOOP := "res://assets/shop/musica_%s.ogg"      # las sesiones de las quedadas también se emiten
const THEME := "menu_vertice"
const GAP := 6.0                   ## lo que dura de media lo que hay entre dos canciones
enum { QUIET, MENU, ROAM, RACE }
const KEY := {ROAM: "radio_roam", RACE: "radio_race"}
var stations: Array = []
var ids := {}
var news_text := {}
var secs := {}                     ## duración de cada pista
var main: Control                  ## el menú principal, por donde se sabe en qué estás
var place := QUIET
var at := 0                        ## emisora puesta; 0 es apagada
var now := {}                      ## lo que suena: {f, t, a, len, talk}
var clock := 0.0                   ## segundos que lleva
var _st: Array = []                ## por emisora: {seq, k, t, left}
var _queue: Array = []             ## locuciones pendientes antes de la próxima canción
var _said: Array = []              ## últimos boletines, para no repetirlos
var _hush := 0.0
var _gain := {}
var _r: Voice
var _m: Voice
var _rng := RandomNumberGenerator.new()


## Un reproductor. En el navegador la música va por el elemento de audio de la página, que la baja según suena; así no pesa ni en la memoria del juego ni en cada fotograma.
class Voice:
	var p: AudioStreamPlayer
	var ch := ""
	var bus := ""
	var vol := ""
	var on := false
	var file := ""
	var _last := [-1.0, -1.0]

	func _init(home: Node, channel: String, b: String, v: String) -> void:
		ch = channel
		bus = b
		vol = v
		if web(): return
		p = AudioStreamPlayer.new()
		p.bus = b
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		home.add_child(p)

	static func web() -> bool: return OS.has_feature("web")

	func play(f: String, from := 0.0, loop := false) -> void:
		file = f
		on = true
		if web():
			JavaScriptBridge.eval("VTX.radio.pon('%s','datos/radio/%s.mp3',%.2f,%s)" % [ch, f.replace("@", "bucle_"), from, "true" if loop else "false"])
			_last = [-1.0, -1.0]
			return
		var s: AudioStreamOggVorbis = load(LOOP % f.substr(1) if f.begins_with("@") else DIR % f)
		if s.loop != loop:
			s = s.duplicate()      # el mismo archivo lo usa la quedada a su manera
			s.loop = loop
		p.stream = s
		p.stream_paused = false
		p.play(from)

	func stop() -> void:
		if not on: return
		on = false
		file = ""
		if web(): JavaScriptBridge.eval("VTX.radio.quita('%s')" % ch)
		else:
			p.stop()
			p.stream = null

	func hold(v: bool) -> void:
		if not on: return
		if web():
			if (_last[0] == -2.0) != v:
				JavaScriptBridge.eval("VTX.radio.para('%s',%s)" % [ch, "true" if v else "false"])
				_last = [-2.0 if v else -1.0, -1.0]
		elif p.stream_paused != v: p.stream_paused = v

	## g: ganancia; far: 1 oída desde fuera del coche, sin agudos
	func level(g: float, far := 0.0) -> void:
		if not on: return
		if web():
			var v := g * float(Settings.data[vol]) * float(Settings.data.vol_master) * db_to_linear(Settings.MIX_HEADROOM)
			if absf(v - _last[0]) > 0.004 or absf(far - _last[1]) > 0.02:
				_last = [v, far]
				JavaScriptBridge.eval("VTX.radio.vol('%s',%.3f,%d)" % [ch, v, roundi(20000.0 * pow(0.035, far))])
			return
		p.volume_db = linear_to_db(maxf(0.0001, g))
		var b := AudioServer.get_bus_index(bus)
		if b < 0 or AudioServer.get_bus_effect_count(b) == 0: return
		if AudioServer.is_bus_effect_enabled(b, 0) != (far > 0.02): AudioServer.set_bus_effect_enabled(b, 0, far > 0.02)
		if far > 0.02: (AudioServer.get_bus_effect(b, 0) as AudioEffectLowPassFilter).cutoff_hz = 20000.0 * pow(0.035, far)


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/radio.json"))
	stations = d.stations
	ids = d.ids
	news_text = d.news
	secs = JSON.parse_string(FileAccess.get_file_as_string("res://data/radio_len.json"))
	CarAudio.ensure_buses()
	_r = Voice.new(self, "r", "Radio", "vol_radio")
	_m = Voice.new(self, "m", "Menus", "vol_menu")
	_rng.randomize()
	for s: Dictionary in stations:
		var o := {"seq": range(s.songs.size()), "k": 0, "t": 0.0, "left": Time.get_ticks_msec()}
		_mix(o)
		o.t = _rng.randf() * 0.6 * length(s.songs[o.seq[0]])
		_st.append(o)
	PlayerInput.radio_pressed.connect(func() -> void: step(1))


## Lo que dura una canción en antena
func length(q: Dictionary) -> float: return float(secs[q.f]) * float(q.get("x", 1))


func station(i := -1) -> Dictionary: return {} if (at if i < 0 else i) == 0 else stations[(at if i < 0 else i) - 1]


static func names() -> Array: return ["Apagada"] + (JSON.parse_string(FileAccess.get_file_as_string("res://data/radio.json")).stations as Array).map(func(s: Dictionary) -> String: return Loc.f("%s · %s", [s.name, String(s.dial).replace(".", ",")]))


## Otra emisora (o apagarla), con el coche en marcha
func step(d: int) -> void:
	if not KEY.has(place) or main.stack.size() > 0 or (place == ROAM and (main.game as Roam).foot.on): return
	Settings.setv(KEY[place], posmod(at + d, stations.size() + 1))
	_tune(int(Settings.data[KEY[place]]), true)


## Alguien habla por el coche: la música baja lo que dure
func hush(t: float) -> void: _hush = maxf(_hush, t)


func _mix(o: Dictionary) -> void:
	var last: int = o.seq[-1]
	for i in range(o.seq.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var x: int = o.seq[i]
		o.seq[i] = o.seq[j]
		o.seq[j] = x
	if o.seq[0] == last and o.seq.size() > 1:      # nunca la misma dos veces seguidas
		o.seq[0] = o.seq[1]
		o.seq[1] = last


func _advance(o: Dictionary) -> void:
	o.k += 1
	o.t = 0.0
	if o.k >= o.seq.size():
		o.k = 0
		_mix(o)


func _tune(i: int, tell := false) -> void:
	if at > 0:      # la que dejas sigue emitiendo
		var o: Dictionary = _st[at - 1]
		o.t = clock if not now.get("talk", false) else 0.0
		o.left = Time.get_ticks_msec()
	at = i
	_queue.clear()
	now = {}
	if at == 0: _r.stop()
	else:
		var o: Dictionary = _st[at - 1]
		o.t += (Time.get_ticks_msec() - int(o.left)) * 0.001
		while o.t > length(station().songs[o.seq[o.k]]):
			var over: float = o.t - length(station().songs[o.seq[o.k]]) - GAP
			_advance(o)
			o.t = maxf(0.0, over)
		_song(o.t)
	if tell: tuned.emit()


func _song(from := 0.0) -> void:
	var o: Dictionary = _st[at - 1]
	var q: Dictionary = station().songs[o.seq[o.k]]
	now = {"f": q.f, "t": q.t, "a": q.a, "len": length(q), "talk": false}
	clock = from
	_r.play(q.f, fmod(from, float(secs[q.f])), q.has("x"))
	song_started.emit()


func _talk(f: String, t: String) -> void:
	now = {"f": f, "t": t, "a": "", "len": float(secs[f]), "talk": true}
	clock = 0.0
	_r.play(f)
	song_started.emit()


## Se acaba lo que sonaba: boletín (si hay de qué hablar), sintonía y otra canción
func _next() -> void:
	if now.is_empty(): return
	if not now.talk:
		_advance(_st[at - 1])
		var l := news()
		if l.size() and _rng.randf() < 0.6:
			var k: String = l[_rng.randi() % l.size()]
			_said.append(k)
			if _said.size() > 4: _said.pop_front()
			_queue.append(["n_" + k, news_text[k]])
		var i := _rng.randi() % (ids[station().id] as Array).size()
		_queue.append(["id_%s_%d" % [station().id, i], ids[station().id][i]])
	if _queue.size():
		var q: Array = _queue.pop_front()
		_talk(q[0], q[1])
	else: _song()


## De qué puede hablar el boletín ahora mismo, según tu partida
func news() -> Array:
	var l := []
	if main and main.game and main.game.atmo:
		var a: Atmosphere = main.game.atmo
		if a.rain > 0.2: l.append("nieve" if a.snow else ("tormenta" if a.rain > 0.75 else "lluvia"))
		elif a.fog > 0.004: l.append("niebla")
		if a.night > 0.5: l.append("noche")
		if main.game is Roam:
			var r := main.game as Roam
			if r.police and r.police.busy(): l = ["policia"]      # lo primero es lo primero
			else:
				if r.meets and r.meets.open.size(): l.append("quedada")
				if a.night > 0.5 and not r.online: l.append("ilegal")
				if l.is_empty() and not r.online: l.append("trafico")
	l = l.filter(func(k: String) -> bool: return not k in _said)
	if l.is_empty(): l = ["semana", "desguace", "subasta", "consejo1", "consejo2"].filter(func(k: String) -> bool: return not k in _said)
	return l


func _where() -> int:
	if main == null or not is_instance_valid(main): return QUIET
	var g: Game = main.game
	if g == null or not is_instance_valid(g) or not g.ready_to_run: return MENU
	if g.replay and g.replay.on: return QUIET
	return ROAM if g is Roam else RACE


func _process(dt: float) -> void:
	dt = minf(dt, 0.25)
	_hush = maxf(0.0, _hush - dt)
	place = _where()
	# Menús
	var want := 0.0
	if place == MENU:
		want = 1.0
		if main.stage and main.stage.get_meta("kind", "") == "auction": want = 0.3
		if _hush > 0.0: want *= 0.15
		if not _m.on and float(Settings.data.vol_menu) > 0.0: _m.play(THEME, 0.0, true)
	var g := _slide("m", want, dt, 0.7 if want > float(_gain.get("m", 0.0)) else 2.2)
	if place != MENU and g < 0.01: _m.stop()
	_m.level(g)
	# Coche
	var here := KEY.has(place)
	var k := int(Settings.data[KEY[place]]) if here else 0
	if k != at:
		_tune(k)
	if at == 0:
		_gain.r = 0.0
		return
	var stop := get_tree().paused
	_r.hold(stop)
	if stop: return
	want = 1.0
	var far := 0.0
	if place == ROAM:
		var r := main.game as Roam
		if r.foot.on:      # te has bajado: se oye salir del coche, cada vez menos
			far = 1.0
			want = 0.55 * clampf(1.0 - (r.foot.body.global_position.distance_to(r.player.global_position) - 2.0) / 20.0, 0.0, 1.0)
		if r.meets: for q: Meet in r.meets.live.values(): if q.music and q.music.playing: want *= smoothstep(30.0, 110.0, r.me().distance_to(q.music.global_position))      # en la quedada ya hay música
	if _hush > 0.0: want *= 0.32
	_r.level(_slide("r", want, dt, 9.0 if want < float(_gain.get("r", 0.0)) else 2.5), _slide("far", far, dt, 5.0))
	clock += dt
	if now.has("len") and clock >= float(now.len) - 0.02: _next()


func _slide(n: String, to: float, dt: float, k: float) -> float:
	_gain[n] = lerpf(float(_gain.get(n, 0.0)), to, 1.0 - exp(-dt * k))
	return _gain[n]
