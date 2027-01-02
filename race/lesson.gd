class_name Lesson
extends Skill
## Lección de la autoescuela en marcha. Mide cómo se conduce (no solo el tiempo), corrige en el momento con la voz de la instructora
## y al final reparte cien puntos entre lo que se enseñaba. En la demostración conduce ella, con las mismas órdenes que daría un jugador.
const VOICE := "res://assets/audio/instructor/%s.ogg"
const BLUE := Color(0.04, 0.32, 1.0)
const GREEN := Color(0.0, 0.75, 0.25)
const YELLOW := Color(1.0, 0.78, 0.05)
const PLATES := [130.0, 270.0, 410.0]      ## trompo: a qué distancia está cada placa
static var HELP := 0.75                    ## trompo: tope de la ayuda a la dirección; con toda se salvaría solo
static var KICK := 5.5                     ## empujón de la placa sobre el eje de atrás, en m/s²; la tercera tira más
static var SLICK := 0.78                     ## y lo que agarra ese eje recién salido de ella
const BOX_AT := -26.0                      ## marcha atrás: centro del hueco, contado desde la salida
## Trazada: [avance, qué es]. El lateral sale de la trazada buena del circuito
const MARKS := [[600.0, "entrada"], [694.0, "vértice"], [770.0, "salida"], [838.0, "vértice"], [908.0, "salida"], [1036.0, "vértice"], [1218.0, "entrada"], [1324.0, "vértice"], [1412.0, "salida"]]

var demo := false                ## conduce la instructora
var button := ""                 ## acción cuyo botón de mando se dibuja delante de la línea de ayuda
var said := ""                   ## lo último que ha dicho, para el letrero
var said_t := 0.0
var spoken: Array = []           ## claves dichas en este intento
var board: Array = []            ## lo que se mide, en directo: [nombre, valor, -1 mal · 0 normal · 1 bien]
var score := 0.0
var parts: Array = []            ## la nota: [nombre, puntos, máximo, qué hacer para mejorar]

var _up := false
var _t := 0.0
var _last := {}
var _rank := 0
var _talk := 0.0
var _p := AudioStreamPlayer.new()
var _offs := 0
var _out := false
var _bumps := 0
var _still := 0.0
var _acc := 0.0
var _v0 := 0.0
var _flags := {}
var _sum := {}
var _pads: Array = []            ## {at, lat, mesh, hit, what}
var _ai_on := false
var _dir := 1.0
var _kick := 0.0
var _gear := 1
var _cut := 0.0
var _rpm := 0.0
var _flick := 0.0


func setup(g: Game, id: String) -> void:
	game = g
	def = School.by_id(id)
	demo = bool(g.cfg.get("demo", false))
	_p.bus = "Efectos"
	_p.volume_db = 4.0
	add_child(_p)
	var end := float(def.s) + float(def.d)
	match String(def.kind):
		"pedales": _box(end - float(def.box), end)
		"marcha": _garage()
		"umbral": _stripe(end, Color(0.95, 0.04, 0.04))
		"trazada":
			for q in MARKS: _pad(float(q[0]) - float(def.s), String(q[1]))
			_gate(end, Color.WHITE)
		"trompo":
			for a: float in PLATES: _plate(a)
			_gate(end, Color.WHITE)
		"derrape":
			DriftRun.kit(g.player.spec)
			_gate(end, Color.WHITE)
		"lanzada": pass
		_: _gate(end, Color.WHITE)
	if def.kind != "marcha": _gate(float(def.s), Color(0.15, 0.85, 0.35))
	g.player.collided.connect(_hit)
	for c: Car in g.cars: c.wear_enabled = false
	restart()


func restart() -> void:
	if _up: demo = false
	_t = 0.0
	_last = {}
	_offs = 0
	_out = false
	_bumps = 0
	_still = 0.0
	_acc = 0.0
	_v0 = 0.0
	_flags = {}
	_sum = {}
	_kick = 0.0
	_cut = 0.0
	_gear = 1
	score = 0.0
	parts = []
	board = []
	spoken = []
	said = ""
	said_t = 0.0
	_talk = 0.0
	_rank = 0
	_p.stop()
	game.player.grease = 1.0
	for q: Dictionary in _pads: _tint(q, false)
	pilot = _teacher if demo else Callable()
	super()
	_ai_on = false
	trim()
	_gear = game.player.gear
	if demo: say("mira", 3)
	elif not _up or not _flags_seen: say("hola_" + String(def.kind), 3)
	if not demo: _flags_seen = true
	_wait = clampf(_talk + 0.5, 3.0, 11.0)
	if _wait > 3.0: text = ""
	if demo: hint = ask("recolocar", "coger tú el volante")
	button = "recolocar" if demo else ""
	if def.kind == "marcha" and game.rig: game.rig.from_above(true, _data().frame(float(def.s) + BOX_AT, float(def.side), 0.0).origin)
	_up = true


var _flags_seen := false         ## la explicación larga, solo la primera vez


## Las ayudas que esta lección quita o pone, digan lo que digan los ajustes
func trim() -> void:
	var p := game.player
	match String(def.kind):
		"umbral": p.abs_on = false
		"salida", "lanzada":
			p.tc_level = 0.0
			p.esc_on = false
		"cambio": p.auto_gears = false
		"trompo":
			p.esc_on = false
			p.drift_aid = 0.0
			p.steer_assist = minf(p.steer_assist, HELP)
		"derrape":
			p.tc_level = 0.0
			p.esc_on = false
			p.drift_aid = 1.0 if Settings.data.drift_aid else 0.0


## ¿Hay que enseñar las levas en la pantalla táctil?
func by_hand() -> bool: return def.kind == "cambio"


# --- La voz --------------------------------------------------------------------------------------------------------------
## rank: 0 comentario (calla si hay algo sonando), 1 aviso, 2 orden que no puede esperar, 3 explicación
func say(k: String, rank := 1) -> void:
	if def.kind == "examen" and rank < 3: return
	if _t - float(_last.get(k, -99.0)) < (4.5 if rank < 2 else 1.5): return
	if _talk > 0.0 and (_rank == 3 and rank < 3 and state != RUN or rank < 2 and _rank >= rank): return
	_last[k] = _t
	_rank = rank
	said = School.line(k)
	spoken.append(k)
	_talk = 0.9 + said.length() * 0.055
	if Settings.data.codriver and ResourceLoader.exists(VOICE % k):
		_p.stream = load(VOICE % k)
		_p.play()
		_talk = _p.stream.get_length()
		Radio.hush(_talk + 0.4)
	said_t = _talk + 0.9


func _hit(dv: float, _at: Vector3) -> void:
	if state != RUN or dv < 1.6 or _t - float(_last.get("_bump", -9.0)) < 0.8: return
	_last["_bump"] = _t
	_bumps += 1
	say("golpe", 2)


# --- Las marcas en el suelo ----------------------------------------------------------------------------------------------
func _stripe(s: float, col: Color) -> void:
	var hw := _data().sample(_data().half_width, s)
	add_child(_paint([[s, -hw, hw, 1.0]], col))
	_gate(s, col)


func _pad(at: float, what: String) -> void:
	var s := float(def.s) + at
	var hw := _data().sample(_data().half_width, s)
	var lat := clampf(_data().sample(_data().line, s), -hw + 1.3, hw - 1.3)
	var l := []
	for i in 5: l.append([s - 4.8 + i * 2.4, _data().sample(_data().line, s - 4.8 + i * 2.4) - 1.1, _data().sample(_data().line, s - 4.8 + i * 2.4) + 1.1, 1.7])
	var q := {"at": at, "lat": lat, "what": what, "hit": false, "mesh": _paint(l, BLUE)}
	add_child(q.mesh)
	_pads.append(q)


func _plate(at: float) -> void:
	var s := float(def.s) + at
	var hw := _data().sample(_data().half_width, s)
	var q := {"at": at, "lat": 0.0, "what": "placa", "hit": false, "mesh": _paint([[s, -hw, hw, 5.0]], BLUE)}
	add_child(q.mesh)
	_pads.append(q)


func _tint(q: Dictionary, on: bool) -> void:
	q.hit = on
	var c := GREEN if on else BLUE
	q.mesh.material_override.albedo_color = c
	q.mesh.material_override.emission = c


## El hueco de la marcha atrás: recuadro amarillo entre conos
func _garage() -> void:
	var s := float(def.s) + BOX_AT
	var l := float(def.side)
	add_child(_paint([[s - 3.1, l - 1.55, l + 1.55, 0.25], [s, l - 1.55, l - 1.35, 6.4], [s, l + 1.35, l + 1.55, 6.4]], YELLOW))
	game.player.collision_mask |= CONES
	for i in 11: _cones.append(_cone(i))


func _cone_at(i: int) -> Transform3D:
	var s := float(def.s) + BOX_AT
	var l := float(def.side)
	if i < 8: return _data().frame(s - 3.0 + 2.0 * float(i % 4), l + (-1.85 if i < 4 else 1.85), 0.0)
	return _data().frame(s - 3.9, l - 1.1 + 1.1 * float(i - 8), 0.0)


# --- Marcha --------------------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if game == null or not game.ready_to_run: return
	_t += dt
	_talk = maxf(0.0, _talk - dt)
	said_t = maxf(0.0, said_t - dt)
	if state == READY:
		if _wait > 3.0 and _t > 0.6 and PlayerInput.strength("gas") > 0.5 and not demo: _wait = 3.0      # quien ya la conoce no espera
		super(dt)
		if state == READY and _wait > 3.0: text = ""
		return
	super(dt)
	if demo and state == DONE and _wait <= 0.0: restart()


func _count(k: String, v: float) -> void: _sum[k] = float(_sum.get(k, 0.0)) + v
func _got(k: String) -> float: return float(_sum.get(k, 0.0))


## 1 si v llega a «good», 0 si se queda en «bad»
static func _span(v: float, bad: float, good: float) -> float: return clampf((v - bad) / (good - bad), 0.0, 1.0)


func _run(dt: float, p: Car) -> void:
	if pilot.is_valid(): pilot.call(dt)
	clock += dt
	var L := _data().length
	gone += wrapf(p.track_s - _prev, -L * 0.5, L * 0.5)
	_prev = p.track_s
	_acc = lerpf(_acc, p.g_long, minf(1.0, dt * 5.0))
	value = clock
	text = ""
	button = ""
	var hw := _data().sample(_data().half_width, p.track_s)
	var off := p.on_track_wheels == 0 and absf(p.track_lat) > hw + 0.4
	if off and not _out:
		_offs += 1
		say("fuera", 2)
	_out = off
	_count("off", dt if off else 0.0)
	_still = _still + dt if absf(p.speed) < 0.4 and not String(def.kind) in ["pedales", "marcha", "umbral"] else 0.0
	if _still > 9.0: return _finish(false, "Te has quedado parado")
	if clock > (260.0 if def.kind == "examen" else 130.0): return _finish(false, "Demasiado tiempo")
	if gone < -12.0 and def.kind != "marcha": return _finish(false, "Por ahí no era")
	call("_do_" + String(def.kind), dt, p)


func _slip(p: Car, rear := false) -> float:
	var k := 0.0
	for w in p.wheels: if w.contact and not (rear and w.front): k = maxf(k, w.slip)
	return k


func _beta(p: Car) -> float:
	var v := p.linear_velocity
	v.y = 0.0
	return atan2(v.dot(p.global_basis.x), v.dot(-p.global_basis.z)) if v.length() > 3.0 else 0.0


func _row(i: int, n: String, v: String, s := 0) -> void:
	while board.size() <= i: board.append(["", "", 0])
	board[i] = [n, v, s]


static func _n(v: float, d := 1) -> String: return String.num(v, d).pad_decimals(d).replace(".", ",")


func _do_pedales(dt: float, p: Car) -> void:
	var v := p.speed * 3.6
	var end := float(def.d)
	var a := end - float(def.box)
	var nose := gone - p.spec.front_z + 0.6
	var tail := gone - p.spec.rear_z - 0.6
	var braking: bool = _flags.has("para")
	if v >= 50.0 and not _flags.has("ya"):
		_flags.ya = true
		say("manten")
	if _flags.has("ya") and not braking:
		_count("t", dt)
		if v > 49.0 and v < 61.0: _count("ok", dt)
		elif v >= 61.0: say("levanta")
		else: say("dale")
	if nose > a - 48.0 and not braking:
		_flags.para = true
		say("para_dentro", 2)
	if braking or p.input.brake > 0.1:
		_sum.g = maxf(_got("g"), -_acc)
		if -_acc > 0.72 and p.speed > 3.0: say("suave")
	hint = Loc.f("Recuadro a %d m", maxi(0, int(a - nose))) if nose < a else "¡Para dentro!"
	if nose > a - 30.0 and absf(p.speed) < 0.1 and nose < a: hint = "Te falta un poco: avanza"
	_row(0, "Velocidad", Loc.f("%d km/h", roundi(v)), 1 if v > 49.0 and v < 61.0 else 0 if braking or not _flags.has("ya") else -1)
	_row(1, "En su sitio", Loc.f("%d %%", roundi(100.0 * _got("ok") / maxf(1.0, _got("t")))))
	_row(2, "Frenada más fuerte", Loc.f("%s g", _n(_got("g"), 2)), 0 if _got("g") < 0.02 else 1 if _got("g") < 0.62 else -1)
	if nose > end + 0.1: return _finish(false, "Te has pasado del recuadro")
	if clock > 60.0: return _finish(false, "Demasiado despacio")
	if tail > a and absf(p.speed) < 0.2:
		_add("Mantener la velocidad", 40.0 * _span(_got("ok") / maxf(9.0, _got("t")), 0.25, 0.92), 40, "Mira la aguja y corrige con el pie antes de salirte de 50–60.")
		_add("Frenar con suavidad", 35.0 * _span(_got("g"), 1.02, 0.60), 35, "Empieza a frenar antes: a toques si vas con teclado, y con menos pedal si no.")
		_add("Parar en el recuadro", 25.0, 25, "")
		_finish(true)


func _do_marcha(dt: float, p: Car) -> void:
	var dl := p.track_lat - float(def.side)
	var ang := rad_to_deg(_data().forward(p.track_s).signed_angle_to(-p.global_basis.z, Vector3.UP))
	for i in _cones.size():
		var c: RigidBody3D = _cones[i]
		if not c.get_meta("hit") and (c.global_position.distance_to(_cone_at(i).origin) > 0.25 or c.global_basis.y.y < 0.8):
			c.set_meta("hit", true)
			_count("conos", 1.0)
			say("golpe", 1)
	_sum.near = minf(float(_sum.get("near", 99.0)), absf(dl))
	if p.speed < -2.6: say("despacio")
	if p.speed < -0.4 and absf(dl) > _got("near") + 0.5: say("al_reves")
	if p.speed < -0.4 and absf(dl) < 0.45 and absf(ang) > 9.0: say("recto_ya")
	var left := gone - BOX_AT
	hint = Loc.f("Hueco a %d m, a tu derecha", maxi(0, roundi(left))) if left > 5.0 else "Dentro del recuadro y quieto"
	_row(0, "Ángulo", Loc.f("%d°", roundi(absf(ang))), 1 if absf(ang) < 4.0 else 0)
	_row(1, "Descentrado", Loc.f("%s m", _n(absf(dl))), 1 if absf(dl) < 0.35 else 0)
	_row(2, "Conos", str(int(_got("conos"))), -1 if _got("conos") > 0.0 else 0)
	_sum.quiet = _got("quiet") + dt if absf(p.speed) < 0.15 and absf(left) < 1.0 and absf(dl) < 0.8 else 0.0
	if _got("quiet") > 0.5:
		_add("Recto", 40.0 * _span(absf(ang), 12.0, 2.5), 40, "Endereza el coche antes de entrar entre los conos, no dentro.")
		_add("Centrado", 30.0 * _span(absf(dl), 0.75, 0.2), 30, "Apunta el paragolpes de atrás al centro del hueco.")
		_add("Sin conos ni prisas", maxf(0.0, 30.0 * _span(clock, 60.0, 30.0) - 12.0 * _got("conos")), 30, "Ve despacio, pero sin pararte a cada metro. Cada cono resta 12.")
		return _finish(true)
	if gone < BOX_AT - 5.0: return _finish(false, "Te has pasado del hueco")
	if gone > 14.0: return _finish(false, "Es marcha atrás")
	if clock > 90.0: _finish(false, "Demasiado tiempo")


func _do_umbral(dt: float, p: Car) -> void:
	var line := float(def.d)
	if not _flags.has("v0"):
		hint = Loc.f("Línea roja en %d m", maxi(0, int(line - gone)))
		_row(0, "Velocidad", Loc.f("%d km/h", roundi(p.speed * 3.6)))
		if p.input.brake > 0.2:
			_count("pronto", dt)
			say("pronto", 2)
		if gone < line: return
		_flags.v0 = true
		_v0 = p.speed
		if _v0 < 27.0: return _finish(false, "Llegas a la línea demasiado despacio")
		say("frena", 2)
		return
	var lock := 0
	for w in p.wheels: if w.contact and p.speed > 4.0 and w.omega * p.spec.wheel_radius < p.speed * 0.45: lock += 1
	_count("t", dt)
	_count("lock", dt * lock * 0.25)
	_sum.run = _got("run") + dt if lock > 1 else 0.0
	if p.speed > 6.0: _sum.ang = maxf(_got("ang"), rad_to_deg(absf(_beta(p))))
	if _got("run") > 0.18: say("bloqueas")
	elif lock == 0 and _got("t") > 0.7 and -_acc < float(def.ref) * 0.72 and p.speed > 7.0: say("mas_fuerte")
	var d := gone - line
	var g := (_v0 * _v0 - p.speed * p.speed) / (2.0 * 9.81 * maxf(d, 0.5))
	hint = "¡Frena!" if p.input.brake < 0.1 and p.speed > 2.0 else ""
	_row(0, "Distancia", Loc.f("%d m", roundi(d)))
	_row(1, "Frenada media", Loc.f("%s g", _n(g, 2)), 1 if g > float(def.ref) * 0.9 else 0)
	_row(2, "Ruedas bloqueadas", Loc.f("%d de 4", lock), -1 if lock > 0 else 0)
	if d > 260.0: return _finish(false, "No has frenado")
	if p.speed < 0.25:
		_flags.how = Loc.f("Has parado en %d m desde %d km/h", [roundi(d), roundi(_v0 * 3.6)])
		var stuck := _got("lock") / maxf(0.5, _got("t"))      # parar arrastrando las ruedas no es frenar al límite: la distancia deja de contar
		_add("Distancia", maxf(0.0, 45.0 * _span(g / float(def.ref), 0.60, 0.97) * _span(stuck, 0.80, 0.35) - minf(10.0, _got("pronto") * 25.0)), 45, "Llega antes al máximo que aguanta la goma, y mantenlo hasta el final.")
		_add("Sin bloquear", 40.0 * _span(stuck, 0.55, 0.06), 40, "En cuanto chille y no gire la rueda, suelta un poco y vuelve a apretar.")
		_add("En línea recta", 15.0 * _span(_got("ang"), 14.0, 3.0), 15, "Frena con el volante recto.")
		_finish(true)


func _do_trazada(_dt: float, p: Car) -> void:
	var next := {}
	for q: Dictionary in _pads:
		if not q.hit and absf(gone - float(q.at)) < 6.0 and absf(p.track_lat - float(q.lat)) < 1.9 and p.on_track_wheels > 0:
			_tint(q, true)
			_count("pads", 1.0)
			game._beep("light_on")
		if next.is_empty() and gone < float(q.at): next = q
	if not next.is_empty():
		var far := float(next.at) - gone
		hint = Loc.f("%s a %d m", [Loc.cap(String(next.what)), int(far)])
		if far < 26.0 + p.speed * 0.8:
			match String(next.what):
				"entrada": if absf(p.track_lat - float(next.lat)) > 1.5: say("abre")
				"vértice": say("vertice", 0)
				"salida": say("deja_salir", 0)
	else: hint = Loc.f("%d m", maxi(0, int(float(def.d) - gone)))
	_row(0, "Marcas pisadas", Loc.f("%d de %d", [int(_got("pads")), _pads.size()]), 1 if _got("pads") > 6.0 else 0)
	_row(1, "Tiempo", Loc.f("%s s", _n(clock)))
	_row(2, "Salidas de pista", str(_offs), -1 if _offs else 0)
	if gone >= float(def.d):
		_flags.how = Loc.f("%d de %d marcas en %s s", [int(_got("pads")), _pads.size(), _n(clock)])
		_add("Pasar por el sitio", 65.0 * _got("pads") / _pads.size(), 65, "Mira la siguiente marca, no la que tienes delante del morro.")
		_add("Sin salirte", maxf(0.0, 15.0 - 8.0 * _offs - 5.0 * _bumps), 15, "Entra más despacio: el tiempo se gana saliendo.")
		_add("Ritmo", 20.0 * _span(clock, float(def.ref) * 1.55, float(def.ref) * 1.08), 20, "Cuando clavas el vértice puedes acelerar antes.")
		_finish(true)


func _do_cambio(dt: float, p: Car) -> void:
	var rpm := p.rpm()
	var red := p.spec.redline
	var down: bool = gone > 620.0
	if p.fuel_cut: _cut += dt
	if p.gear > _gear and _gear >= 1 and not down:
		var f := _rpm / red
		_count("ups", 1.0)
		if f >= 0.88 and _cut < 0.22:
			_count("good", 1.0)
			say("buen_cambio", 0)
		elif f < 0.88: say("temprano")
		else: say("tarde")
	elif p.gear < _gear and p.gear >= 1 and down:
		_count("downs", 1.0)
	if p.gear != _gear: _cut = 0.0
	_gear = p.gear
	_rpm = rpm
	if not down:
		if p.gear >= 1 and p.gear < p.spec.ratios.size() and rpm > red * 0.93: say("sube", 2)
		hint = ask("subir_marcha", "subir de marcha")
		button = "subir_marcha"
	else:
		if not _flags.has("top"):
			_flags.top = maxi(2, p.gear)
			_flags.vtop = p.speed
			say("ahora_baja", 2)
		if _got("ups") < 1.0: return _finish(false, "No has cambiado de marcha")
		hint = ask("bajar_marcha", "bajar de marcha. Acaba en segunda y a menos de 60")
		button = "bajar_marcha"
		# motor vivo al frenar: ni ahogado ni en punto muerto
		if p.input.brake > 0.1 and p.speed > 8.0:
			_count("bt", dt)
			if rpm > red * 0.38: _count("bok", dt)
	_row(0, "Marcha", str(p.gear), 0)
	_row(1, "Régimen", Loc.f("%d %%", roundi(rpm / red * 100.0)), 1 if rpm > red * 0.88 and not p.fuel_cut else -1 if p.fuel_cut else 0)
	_row(2, "Cambios buenos", Loc.f("%d de %d", [int(_got("good")), int(_got("ups"))]))
	var ready_: bool = down and p.speed < 60.0 / 3.6 and p.gear == 2
	if ready_ or gone >= float(def.d):
		var want := float(maxi(1, int(_flags.top) - 2))
		_add("Subir en la zona roja", 60.0 * _got("good") / maxf(3.0, _got("ups")), 60, "Espera a que la aguja llegue al rojo, y no te quedes en el corte.")
		_add("Reducir de una en una", (30.0 if ready_ else 12.0) * clampf(_got("downs") / want, 0.0, 1.0) * lerpf(0.4, 1.0, _span(_got("bok") / maxf(0.3, _got("bt")), 0.2, 0.75)), 30, "Baja una marcha cada vez que el motor se quede sin vueltas, sin esperar al final.")
		_add("Terminar donde toca", 10.0 if ready_ else 0.0, 10, "Hay que acabar en segunda y por debajo de 60.")
		_finish(true)


func _do_lanzada(dt: float, p: Car) -> void:
	var s := _slip(p, true)
	if p.speed * 3.6 < 100.0:
		if p.input.throttle > 0.05 or p.speed > 0.5: _count("t", dt)
		if s > 1.7: _count("spin", dt)
		_sum.run = _got("run") + dt if s > 1.9 else 0.0
		if _got("run") > 0.25: say("patinas")
		elif s < 0.55 and p.speed > 1.5 and p.speed < 20.0 and p.input.throttle < 0.85: say("mas_gas", 0)
	hint = "Hasta 100 km/h"
	_row(0, "De 0 a 100", Loc.f("%s s", _n(clock)))
	_row(1, "Ruedas traseras", "patinando" if s > 1.7 else "justo al límite" if s > 0.8 else "agarradas", -1 if s > 1.7 else 1 if s > 0.8 else 0)
	_row(2, "Tiempo patinando", Loc.f("%s s", _n(_got("spin"))), -1 if _got("spin") > 0.8 else 0)
	if p.speed * 3.6 >= 100.0:
		_flags.how = Loc.f("De 0 a 100 en %s s", _n(clock, 2))
		_add("De 0 a 100", 45.0 * _span(clock, float(def.ref) * 1.7, float(def.ref) * 1.04), 45, "Suelta gas en cuanto patinen y vuelve a darlo poco a poco.")
		_add("Sin patinar", 55.0 * _span(_got("spin"), 2.6, 0.45), 55, "Sal con medio gas y ve pisando según gane velocidad.")
		return _finish(true)
	if gone >= float(def.d): _finish(false, "Se te ha acabado la recta sin llegar a 100")


func _do_salida(dt: float, p: Car) -> void:
	var s := _slip(p, true)
	var turn := absf(p.g_lat) > 0.45
	if turn and p.input.throttle > 0.15:
		_count("t", dt)
		if s > 1.35: _count("spin", dt)
		if s > 1.5: say("patinas")
	_sum.ang = maxf(_got("ang"), rad_to_deg(absf(_beta(p))) if p.speed > 8.0 else 0.0)
	var k0 := absf(_data().sample(_data().curv, p.track_s))
	if k0 < 0.002 and absf(_data().sample(_data().curv, p.track_s - 40.0)) > 0.006 and p.input.throttle < 0.7: say("ya_gas", 0)
	hint = Loc.f("%d m", maxi(0, int(float(def.d) - gone)))
	_row(0, "Tiempo", Loc.f("%s s", _n(clock)))
	_row(1, "Rueda trasera", "patinando" if s > 1.35 else "al límite" if s > 0.85 else "agarrada", -1 if s > 1.35 else 1 if s > 0.85 else 0)
	_row(2, "Ángulo mayor", Loc.f("%d°", roundi(_got("ang"))), -1 if _got("ang") > 14.0 else 0)
	if absf(_beta(p)) > 1.6: return _finish(false, "Has hecho un trompo")
	if gone >= float(def.d):
		_flags.how = Loc.f("Tramo en %s s", _n(clock))
		_add("Gas sin patinar", 45.0 * _span(_got("spin"), 2.4, 0.35), 45, "En el vértice, gas a medias; a fondo solo con el volante recto.")
		_add("Coche en su sitio", maxf(0.0, 20.0 * _span(_got("ang"), 30.0, 11.0) - 8.0 * _offs - 6.0 * _bumps), 20, "Si la cola se mueve, suelta gas con suavidad, no de golpe.")
		_add("Ritmo", 35.0 * _span(clock, float(def.ref) * 1.45, float(def.ref) * 1.06), 35, "Frena recto y fuerte, y cuida la salida: ahí se gana la recta.")
		_finish(true)


func _do_trompo(dt: float, p: Car) -> void:
	var i := int(_got("i"))
	var b := rad_to_deg(_beta(p))
	if _kick > 0.0:      # la placa se desplaza y se lleva las ruedas de atrás
		_kick -= dt
		p.apply_force(p.global_basis.x * _dir * p.mass * KICK * (0.95 + 0.08 * i), p.global_basis.z * p.spec.rear_z)
	if _flags.has("live"):
		_count("since", dt)
		p.grease = lerpf(SLICK, 1.0, _span(_got("since"), 0.35, 1.2))
		_sum.max = maxf(_got("max"), absf(b))
		if _got("since") > 0.22 and absf(b) > 9.0: say("contravolante", 2)
		_sum.calm = _got("calm") + dt if absf(b) < 5.0 and absf(p.angular_velocity.y) < 0.18 and _got("since") > 0.6 else 0.0
		var lost := absf(b) > 75.0 or _out or absf(p.speed) < 1.5
		if _got("calm") > 0.45 or lost or _got("since") > 6.0:
			_flags.erase("live")
			_flags["m%d" % i] = roundi(_got("max"))
			p.grease = 1.0
			var saved := _got("calm") > 0.45 and not lost
			_flags["r%d" % i] = clampf(1.0 - maxf(0.0, _got("max") - 34.0) / 50.0, 0.35, 1.0) * (1.0 if _got("since") < 4.0 else 0.75) if saved else 0.0
			if saved: _tint(_pads[i], true)
			say("lo_tienes" if saved else "se_fue", 2)
			_sum.i = i + 1
			if not saved and i < 2: _put(PLATES[i + 1] - 70.0, float(def.v))
	elif i < 3 and gone - p.spec.rear_z * 0.5 >= float(_pads[i].at) - 2.0 and gone < float(_pads[i].at) + 30.0:
		if p.speed < 15.0: return _finish(false, "Muy despacio: mantén unos 80 por hora")
		_flags.live = true
		_dir = 1.0 if randf() < 0.5 else -1.0
		_kick = 0.24
		_sum.since = 0.0
		_sum.max = 0.0
		_sum.calm = 0.0
	i = int(_got("i"))
	var ok := 0
	for k in 3: if float(_flags.get("r%d" % k, 0.0)) > 0.0: ok += 1
	if _flags.has("live"): hint = "¡Contravolante!" if absf(b) > 8.0 else "Endereza"
	elif i < 3: hint = Loc.f("Placa a %d m · mantén 80 km/h", maxi(0, int(float(_pads[i].at) - gone)))
	else: hint = Loc.f("%d m", maxi(0, int(float(def.d) - gone)))
	_row(0, "Ángulo", Loc.f("%d°", roundi(absf(b))), -1 if absf(b) > 35.0 else 0)
	_row(1, "Velocidad", Loc.f("%d km/h", roundi(p.speed * 3.6)), 0 if p.speed > 17.0 else -1)
	_row(2, "Salvados", Loc.f("%d de %d", [ok, i]), 1 if ok == i and i > 0 else -1 if ok < i else 0)
	if gone >= float(def.d):
		for k in 3: _add(Loc.f("Placa %d", (k + 1)), 30.0 * float(_flags.get("r%d" % k, 0.0)), 30, "En cuanto se mueva la cola: gas fuera, volante hacia donde quieres ir, y vuelve a enderezar antes de que se cruce al otro lado.")
		_add("Sin golpes", maxf(0.0, 10.0 - 5.0 * _bumps), 10, "")
		_finish(ok > 0, "" if ok > 0 else "No has salvado ninguno")


func _do_mojado(dt: float, p: Car) -> void:
	var s := _slip(p)
	if p.speed > 6.0:
		_count("t", dt)
		if s > 1.3: _count("slide", dt)
		if s > 1.55: say("brusco")
	hint = Loc.f("%d m", maxi(0, int(float(def.d) - gone)))
	var f := 100.0 * _got("slide") / maxf(1.0, _got("t"))
	_row(0, "Tiempo", Loc.f("%s s", _n(clock)))
	_row(1, "Deslizando", Loc.f("%d %%", roundi(f)), 1 if f < 8.0 else -1 if f > 20.0 else 0)
	_row(2, "Salidas de pista", str(_offs), -1 if _offs else 0)
	if absf(_beta(p)) > 1.6: return _finish(false, "Has hecho un trompo")
	if gone >= float(def.d):
		_flags.how = Loc.f("%s s, deslizando el %d %% del tiempo", [_n(clock), roundi(f)])
		_add("Suavidad", 50.0 * _span(f, 38.0, 6.0), 50, "Frena, gira y acelera por separado: el neumático mojado no puede con dos cosas a la vez.")
		_add("Dentro de la pista", maxf(0.0, 20.0 - 8.0 * _offs - 6.0 * _bumps), 20, "Entra en la curva más despacio de lo que crees.")
		_add("Ritmo", 30.0 * _span(clock, float(def.ref) * 1.5, float(def.ref) * 1.08), 30, "Con el coche recto sí puedes acelerar.")
		_finish(true)


func _do_rebufo(dt: float, p: Car) -> void:
	var o: Car = null
	for c: Car in game.cars: if c != p: o = c
	var L := _data().length
	var ds := wrapf(o.track_s - p.track_s, -L * 0.5, L * 0.5)
	if ds > 0.0 and not _flags.has("past"):
		if p.slipstream > 0.35:
			_count("tow", dt)
			if _got("tow") < 1.0: say("dentro_rebufo", 0)
			if ds < 13.0 and _got("tow") > 3.0: say("sal_ahora")
		elif ds > 36.0 and clock > 4.0: say("acercate")
	elif ds < -6.0 and not _flags.has("past"):
		_flags.past = clock
		say("lo_tienes")
	if ds > 8.0: _flags.erase("past")
	hint = (Loc.f("Va %d m por delante", int(ds)) if ds > 0.0 else "Pasado") + Loc.f(" · %d m", maxi(0, int(float(def.d) - gone)))
	_row(0, "Rebufo", Loc.f("%d %%", roundi(p.slipstream * 100.0)), 1 if p.slipstream > 0.35 else 0)
	_row(1, "Tiempo dentro", Loc.f("%s s", _n(_got("tow"))), 1 if _got("tow") >= 5.0 else 0)
	_row(2, "Roces", str(_bumps), -1 if _bumps else 0)
	if gone >= float(def.d):
		var past: bool = _flags.has("past")
		_add("Usar el rebufo", 40.0 * _span(_got("tow"), 0.5, 5.0), 40, "Colócate justo detrás, a menos de 35 metros, y aguanta ahí unos segundos.")
		_add("Adelantar", 40.0 if past else 0.0, 40, "Sal con tiempo: la diferencia de velocidad se acaba al salir del hueco de aire.")
		_add("Limpio", maxf(0.0, 20.0 - 10.0 * _bumps - 8.0 * _offs), 20, "Cambia de carril antes de llegar a su altura.")
		_finish(true)


func _do_derrape(dt: float, p: Car) -> void:
	var a := rad_to_deg(absf(_beta(p)))
	var on := p.speed > 6.0 and p.on_track_wheels >= 2
	if on and a >= 15.0 and a <= 60.0:
		_count("hold", dt)
		_count("one", dt)
		_sum.best = maxf(_got("best"), _got("one"))
		if _got("one") > 1.0: say("aguanta", 0)
	else:
		if a < 10.0: _sum.one = 0.0
		if on and a > 60.0: say("menos_angulo")
		elif on and a > 8.0 and a < 15.0: say("mas_angulo", 0)
	if a > 110.0 and p.speed > 4.0 and not _flags.has("spin"):
		_flags.spin = true
		_count("spins", 1.0)
	elif a < 30.0: _flags.erase("spin")
	hint = Loc.f("%d° · %d m", [roundi(a), maxi(0, int(float(def.d) - gone))])
	_row(0, "De lado", Loc.f("%s s", _n(_got("hold"))), 1 if _got("hold") >= 9.0 else 0)
	_row(1, "El más largo", Loc.f("%s s", _n(_got("best"))), 1 if _got("best") >= 2.5 else 0)
	_row(2, "Trompos", str(int(_got("spins"))), -1 if _got("spins") > 0.0 else 0)
	if gone >= float(def.d):
		_flags.how = Loc.f("%s s de lado, el más largo de %s s", [_n(_got("hold")), _n(_got("best"))])
		_add("Tiempo de lado", 55.0 * _span(_got("hold"), 0.8, 9.0), 55, "Entra en la curva con un toque de freno de mano y no sueltes el gas del todo.")
		_add("Aguantar uno largo", 30.0 * _span(_got("best"), 0.5, 2.5), 30, "Manda con el gas: más para abrir el ángulo, menos para cerrarlo.")
		_add("Sin trompos ni salidas", maxf(0.0, 15.0 - 6.0 * _got("spins") - 4.0 * _offs - 4.0 * _bumps), 15, "Contravolante a tiempo, y afloja si pasas de 50 grados.")
		_finish(true)


func _do_examen(dt: float, p: Car) -> void:
	var line := _data().sample(_data().line, p.track_s)
	_count("m", absf(p.speed) * dt)
	_count("dev", absf(p.track_lat - line) * absf(p.speed) * dt)
	if _slip(p) > 1.4: _count("slide", dt)
	var dev := _got("dev") / maxf(1.0, _got("m"))
	hint = Loc.f("%d m", maxi(0, int(float(def.d) - gone)))
	_row(0, "Tiempo", LapTimer.fmt(clock))
	_row(1, "Salidas de pista", str(_offs), -1 if _offs else 0)
	_row(2, "Golpes", str(_bumps), -1 if _bumps else 0)
	if _offs >= 5: return _finish(false, "Demasiadas salidas de pista")
	if gone >= float(def.d):
		_flags.how = Loc.f("%s, a %s m de la trazada de media", [LapTimer.fmt(clock), _n(dev)])
		_add("Por el sitio", 25.0 * _span(dev, 4.2, 1.7), 25, "Abierto, vértice, abierto. En las rectas, colócate ya para la siguiente.")
		_add("Limpieza", maxf(0.0, 30.0 - 8.0 * _offs - 8.0 * _bumps), 30, "Si dudas en una frenada, frena antes.")
		_add("Suavidad", 15.0 * _span(_got("slide"), 14.0, 2.5), 15, "Las ruedas que chillan no agarran.")
		_add("Ritmo", 30.0 * _span(clock, float(def.ref) * 1.42, float(def.ref) * 1.07), 30, "Sal de las curvas con el gas abierto: el tiempo está en las rectas que vienen detrás.")
		_finish(true)


## Lo que hay que pulsar para algo, según con qué se juegue. Con mando, el dibujo del botón lo pone delante el HUD
static func ask(a: String, what: String) -> String:
	return Loc.cap(what) if PlayerInput.last_device == "mando" else Loc.f("%s: %s", [key(a), what])


static func key(a: String) -> String:
	if Settings.data.touch_force or Settings.is_mobile() or PlayerInput.last_device == "tactil": return {"subir_marcha": "Botón +", "bajar_marcha": "Botón −", "recolocar": "Botón PISTA"}.get(a, "")
	return Loc.t("Tecla ") + ControlPages.key_name(PlayerInput.keys_of(a)[0])


# --- Nota ----------------------------------------------------------------------------------------------------------------
func _add(n: String, v: float, top: int, tip: String) -> void: parts.append([n, snappedf(v, 0.1), top, tip])


## Lo que más puntos ha costado
func tip() -> String:
	var w := 0.0
	var t := ""
	for q: Array in parts:
		if float(q[2]) - float(q[1]) > maxf(w, 2.0) and String(q[3]) != "":
			w = float(q[2]) - float(q[1])
			t = q[3]
	return t


func _finish(ok: bool, why := "") -> void:
	if state == DONE: return
	game.player.grease = 1.0
	score = 0.0
	if ok: for q: Array in parts: score += float(q[1])
	score = snappedf(score, 0.1)
	var g := School.grade_of(score) if ok else 0
	if demo:
		state = DONE
		_wait = 2.4
		text = ""
		hint = "Ahora te toca a ti"
		say("ahora_tu", 3)
		game.player.frozen_controls = game.player.speed < 3.0
		if not game.player.frozen_controls and not game.session.ai.has(game.player): game.session._give_ai(game.player, 0.4, 0.2, 1.0, 1)
		return
	super(ok, why)
	text = Loc.up(School.GRADES[g]) if ok else "NO VALE"
	hint = why if not ok else Loc.f("%s de 10", _n(score * 0.1))
	_wait = 1.8
	_rank = 0
	_last.erase("suspenso")
	say("diploma" if _res.get("diploma", false) else ["suspenso", "aprobado", "notable", "sobresaliente"][g], 3)
	_res.merge({"score": score, "parts": parts, "tip": tip(), "how": _flags.get("how", ""), "grade": g}, true)


func _pay() -> Dictionary: return School.settle(def.id, score)


# --- La instructora al volante -------------------------------------------------------------------------------------------
func _put(at: float, v: float) -> void:
	var p := game.player
	var s := float(def.s) + at
	p.place(_data().frame(s, 0.0, 0.02), v)
	var pr := _data().project(p.global_position)
	p.track_s = pr.x
	p.track_lat = pr.y
	gone = at
	_prev = p.track_s
	_out = false
	game.session.timers[p].reset(pr.x)
	if game.rig: game.rig.follow_reset()


func _hold(p: Car, lat: float, ahead := 0.0) -> void:
	var a := ahead if ahead > 0.0 else 8.0 + p.speed * 0.5
	var at := p.to_local(_data().point(p.track_s + a, lat))
	p.input.analog_steer = true
	p.steer_assist = 0.0
	p.input.steer = clampf(atan((p.spec.rear_z - p.spec.front_z) * 2.0 * sin(atan2(at.x, -at.z)) / a) / p.spec.steer_lock, -1.0, 1.0)


func _as_ai(p: Car, sk: float) -> void:
	if _ai_on: return
	_ai_on = true
	game.session._give_ai(p, sk, 0.6, 1.0, 5)
	game.session.ai[p]._next_mistake = 1e9
	trim()


func _teacher(dt: float) -> void:
	var p := game.player
	var v := p.speed
	var i := p.input
	match String(def.kind):
		"pedales":
			var left := float(def.d) - 6.6 - gone
			var stop := v * v / (2.0 * maxf(left, 0.05))
			if stop > 3.6: _flags.brk = true
			if _flags.has("brk"):
				i.throttle = 0.0
				i.brake = clampf(stop / 11.5 if v > 0.6 else 0.35, 0.0, 0.5)
			else:
				i.throttle = clampf(0.10 + (15.4 - v) * 0.22, 0.0, 0.6)
				i.brake = 0.0
			_hold(p, 0.0)
		"marcha": _reverse(p)
		"umbral":
			_hold(p, 0.0)
			i.throttle = clampf((float(def.v) - v) * 0.6 + 0.3, 0.0, 1.0) if gone < float(def.d) else 0.0
			if gone < float(def.d): i.brake = 0.0
			else:
				var worst := 0.0
				for w in p.wheels: if w.contact: worst = maxf(worst, absf(w.kappa) / w.kp)
				i.brake = clampf(i.brake + (0.98 - worst) * dt * 7.0, 0.35, 1.0) if v > 1.5 else 0.6
		"cambio":
			_hold(p, 0.0)
			var red := p.spec.redline
			if gone < 622.0:
				i.throttle = 1.0
				i.brake = 0.0
				if p.rpm() > red * 0.96 and p.shift_cooldown <= 0.0 and p.gear < p.spec.ratios.size(): i.shift_up = true
			else:
				i.throttle = 0.0
				i.brake = 0.62 if v > 14.0 else 0.0 if p.gear == 2 else 0.2
				if p.gear > 2 and p.shift_cooldown <= 0.0 and p.rpm() < red * 0.62: i.shift_down = true
		"lanzada":
			_hold(p, 0.0)
			i.brake = 0.0
			i.throttle = clampf(i.throttle + (1.02 - _slip(p, true)) * dt * 4.5, 0.22, 1.0)
		"trompo":
			var b := _beta(p)
			var at := p.to_local(_data().point(p.track_s + 10.0 + v * 0.7, 0.0))
			i.analog_steer = true
			p.steer_assist = 0.0
			i.steer = clampf((atan2(at.x, -at.z) * 0.55 + b * 0.75 + p.angular_velocity.y * 0.16) / p.spec.steer_lock, -1.0, 1.0)
			i.throttle = 0.0 if absf(b) > 0.10 else clampf((float(def.v) - v) * 0.3 + 0.1, 0.0, 0.6)
			i.brake = 0.0
		"derrape": _slide(p)
		"salida":
			_as_ai(p, 0.86)
			if _slip(p, true) > 1.0 and absf(p.g_lat) > 0.3: i.throttle *= clampf(1.0 - (_slip(p, true) - 1.0) * 2.4, 0.12, 1.0)
		"mojado": _as_ai(p, 0.80)
		"examen": _as_ai(p, 0.90)
		"rebufo":
			_as_ai(p, 0.93)
			_draft(p)
		_: _as_ai(p, 0.90)


## Se pega detrás unos segundos y sale cuando lleva inercia
func _draft(p: Car) -> void:
	var o: Car = null
	for c: Car in game.cars: if c != p: o = c
	var ds := wrapf(o.track_s - p.track_s, -_data().length * 0.5, _data().length * 0.5)
	if ds > 9.0 and ds < 60.0 and _got("tow") < 6.0:
		_hold(p, o.track_lat, 14.0 + p.speed * 0.45)
		if ds < 16.0: p.input.throttle = clampf(0.55 + (o.speed - p.speed) * 0.25, 0.0, 1.0)


## De culo al hueco: persigue un punto detrás, sobre una curva suave que acaba recta en el recuadro
func _reverse(p: Car) -> void:
	var i := p.input
	var rear := gone - p.spec.rear_z
	var look := rear - 5.0
	var f := smoothstep(-3.0, BOX_AT + 5.5, look)
	var at := p.to_local(_data().point(float(def.s) + look, float(def.side) * f)) - Vector3(0, 0, p.spec.rear_z)
	var wb := p.spec.rear_z - p.spec.front_z
	i.analog_steer = true
	p.steer_assist = 0.0
	i.steer = clampf(atan(wb * 2.0 * at.x / maxf(1.0, at.x * at.x + at.z * at.z)) / p.spec.steer_lock, -1.0, 1.0)
	var left := gone - BOX_AT
	var want := 1.9 if left > 4.0 else 0.8
	var back := left > 0.12
	i.brake = 0.0
	i.throttle = 0.0
	if back:      # con el cambio automático, en marcha atrás el freno acelera
		if p.gear != -1: i.brake = 1.0
		elif -p.speed < want: i.brake = clampf(0.16 + (want + p.speed) * 0.35, 0.0, 0.6)
		elif -p.speed > want + 0.5: i.throttle = 0.12
	else: i.handbrake = 1.0
	if back: i.handbrake = 0.0


func _slide(p: Car) -> void:
	var td := _data()
	var v := p.speed
	var k := td.sample(td.curv, p.track_s + 6.0 + v * 0.55)
	var sd := signf(k) if absf(k) > 0.004 else 0.0
	var loc := p.global_basis.inverse() * p.linear_velocity
	var beta := atan2(loc.x, maxf(-loc.z, 1.0))
	var want := -sd * 0.46
	var far := td.sample(td.curv, p.track_s + 30.0 + v)
	var lat := -sd * 0.6 if sd != 0.0 else -signf(far) * 2.6 if absf(far) > 0.004 else 0.0      # abierto a la entrada y por el centro de lado
	var at: Vector3 = p.to_local(td.point(p.track_s + 7.0 + v * 0.45, lat))
	var i := p.input
	i.analog_steer = true
	p.steer_assist = 0.0
	p.drift_aid = 0.0
	i.steer = clampf((atan2(at.x, -at.z) * 0.9 + (beta - want) * (0.9 if sd != 0.0 else 0.4) + p.angular_velocity.y * 0.10) / p.spec.steer_lock, -1.0, 1.0)
	var vt := 14.5 if sd != 0.0 else 19.0
	_flick -= 1.0 / 120.0
	if _flick < -1.2 and sd != 0.0 and absf(beta) < 0.12 and v > 11.0 and absf(td.sample(td.curv, p.track_s + 3.0)) > 0.004: _flick = 0.45
	i.handbrake = 1.0 if _flick > 0.0 else 0.0      # un tirón corto; lo demás, con el gas
	i.throttle = clampf(0.35 + (vt - v) * 0.2 + (0.5 if sd != 0.0 and absf(beta) < absf(want) else 0.0), 0.0, 1.0) * (0.3 if absf(beta) > 0.8 else 1.0)
	i.brake = clampf((v - vt - 3.0) * 0.12, 0.0, 0.7)
