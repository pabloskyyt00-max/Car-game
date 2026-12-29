class_name CarAudio
extends Node3D
## Sonido del coche. El motor mezcla bucles por régimen, con y sin carga, afinados de forma continua.
const D := "res://assets/audio/"
var body: VehicleBody
var layers: Array = []       # [player, rpm, con_carga]
var rpms: Array = []
var squeal: AudioStreamPlayer3D
var scrub: AudioStreamPlayer3D
var road: AudioStreamPlayer3D
var wind: AudioStreamPlayer3D
var kerb: AudioStreamPlayer3D
var gravel: AudioStreamPlayer3D
var shot: AudioStreamPlayer3D
var hit: AudioStreamPlayer3D
var _smash: AudioStreamPlayer3D
var turbo: AudioStreamPlayer3D
var nitro: AudioStreamPlayer3D
var _blew := false
var _boost_prev := 0.0
var _load := 0.0
var _thr_prev := 0.0
var _player := false
var _kerb_t := 0.0


static func looped(path: String) -> AudioStreamWAV:
	var s: AudioStreamWAV = load(path)
	if s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = roundi(s.get_length() * s.mix_rate)      # en muestras: los datos van comprimidos
	return s


static func ensure_buses() -> void:
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, lim)
	for n in ["Motor", "Efectos", "Interfaz", "Musica", "Radio", "Menus"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
			if n == "Motor":
				var lp := AudioEffectLowPassFilter.new()
				lp.cutoff_hz = 20000
				AudioServer.add_bus_effect(AudioServer.bus_count - 1, lp)
			elif n == "Radio":      # solo se enciende al bajarse del coche
				AudioServer.add_bus_effect(AudioServer.bus_count - 1, AudioEffectLowPassFilter.new())
				AudioServer.set_bus_effect_enabled(AudioServer.bus_count - 1, 0, false)
	Settings.apply_audio()


## Eco de túnel: 0 al aire libre, 1 bajo techo
static func set_echo(v: float) -> void:
	for n in ["Motor", "Efectos"]:
		var b := AudioServer.get_bus_index(n)
		if b < 0: continue
		var k := AudioServer.get_bus_effect_count(b) - 1
		if k < 0 or not AudioServer.get_bus_effect(b, k) is AudioEffectReverb:
			if v <= 0.0: continue
			var r := AudioEffectReverb.new()
			r.room_size = 0.72
			r.damping = 0.35
			r.predelay_msec = 35.0
			r.predelay_feedback = 0.25
			r.hipass = 0.12
			AudioServer.add_bus_effect(b, r)
			k += 1
		(AudioServer.get_bus_effect(b, k) as AudioEffectReverb).wet = 0.32 * v
		AudioServer.set_bus_effect_enabled(b, k, v > 0.01)


## Dentro del habitáculo el motor llega amortiguado por el mamparo y los cristales.
static var slow := 1.0       ## tono de todo a cámara lenta (repeticiones)
var _cry := 0.9
var _on := 1.0               ## baja a cero cuando se apaga el motor


static func set_inside(v: bool) -> void:
	var b := AudioServer.get_bus_index("Motor")
	if b < 0: return
	var lp: AudioEffectLowPassFilter = AudioServer.get_bus_effect(b, 0)
	lp.cutoff_hz = 2600.0 if v else 20000.0
	lp.resonance = 0.6
	if Settings.is_web():
		Settings.engine_trim = -5.0 if v else 0.0
		Settings.apply_audio()


func _mk(stream: AudioStream, bus: String, unit := 9.0, pos := Vector3.ZERO) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = bus
	p.unit_size = unit
	p.max_distance = 420.0
	p.position = pos
	p.max_db = 3.0
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	p.attenuation_filter_cutoff_hz = 9000.0
	add_child(p)
	return p


func setup(car: VehicleBody, is_player: bool) -> void:
	body = car
	_player = is_player
	ensure_buses()
	var bank := car.spec.sound_bank
	rpms = JSON.parse_string(FileAccess.get_file_as_string(D + bank + ".json")).rpms
	if not is_player: rpms = [rpms[1], rpms[3], rpms[5]]
	if Packs.has(Packs.sound(bank)): _engine(bank)
	else:      # en el navegador aún no ha llegado: suena en cuanto se descargue
		Packs.arrived.connect(func(k: String) -> void: if layers.is_empty() and k == Packs.sound(bank): _engine(bank))
		Packs.ask(Packs.sound(bank))
	if is_player:
		squeal = _loop("tyre_squeal"); scrub = _loop("tyre_scrub"); road = _loop("road")
		wind = _loop("wind"); kerb = _loop("kerb"); gravel = _loop("gravel")
		car.gear_changed.connect(func(_g: int) -> void: _one("shift", -7.0, randf_range(0.94, 1.06)))
	else:
		squeal = _loop("tyre_squeal")
	if is_player and car.spec.turbo_share > 0.0:
		turbo = _mk(looped(D + "turbo.wav"), "Motor", 6.0, Vector3(0, 0.6, float(car.spec.vis.engine_z)))
		turbo.volume_db = -80
		turbo.autoplay = true
	shot = _mk(null, "Efectos", 9.0)
	hit = _mk(null, "Efectos", 14.0)
	car.collided.connect(_on_hit)
	if car.spec.nos_cv > 0.0: nitro = _loop("nitro")
	car.engine_blown.connect(func() -> void: _one("motor_roto", 3.0))


## Los bucles del motor, uno por régimen; el tuyo, además, con carga y sin ella
func _engine(bank: String) -> void:
	var src := Vector3(0, 0.5, lerpf(float(body.spec.vis.engine_z), float(body.spec.vis.z_rear), 0.55))      # entre el motor y el escape
	for r in rpms:
		for ld in (["on", "off"] if _player else ["on"]):
			var p := _mk(looped("%s%s_%d_%s.wav" % [D, bank, int(r), ld]), "Motor", 10.0, src)
			p.volume_db = -80
			p.autoplay = true
			if is_inside_tree(): p.play()
			layers.append([p, float(r), ld == "on"])


func _loop(n: String) -> AudioStreamPlayer3D:
	var p := _mk(looped(D + n + ".wav"), "Efectos", 7.0)
	p.volume_db = -80
	p.autoplay = true
	return p


func _one(n: String, db: float, pitch := 1.0) -> void:
	shot.stream = load(D + n + ".wav")
	shot.volume_db = db
	shot.pitch_scale = pitch * slow
	shot.play()


func _on_hit(dv: float, at: Vector3) -> void:
	hit.stream = load(D + ("impact_hard" if dv > 2.5 else "impact_soft") + ".wav")
	hit.position = at
	hit.volume_db = clampf(linear_to_db(dv / 6.0), -22.0, 4.0)
	hit.pitch_scale = randf_range(0.88, 1.1) * slow
	hit.play()


## Cristales que se rompen y piezas que caen
func smash(what: String, at: Vector3, k: float) -> void:
	var s := load(D + what + ".wav")
	if s == null: return
	if _smash == null: _smash = _mk(null, "Efectos", 12.0)
	_smash.stream = s
	_smash.position = at
	_smash.volume_db = linear_to_db(clampf(k, 0.05, 1.0))
	_smash.pitch_scale = randf_range(0.9, 1.12) * slow
	_smash.play()


## Cuánto suena el bucle grabado a r cuando el motor gira a rpm
static func share(all: Array, r: float, rpm: float) -> float:
	var i := all.find(r)
	if i < 0: i = all.find(int(r))
	if rpm <= r: return 1.0 if i == 0 else sqrt(clampf((rpm - all[i - 1]) / (r - all[i - 1]), 0.0, 1.0))
	return 1.0 if i == all.size() - 1 else sqrt(clampf(1.0 - (rpm - r) / (all[i + 1] - r), 0.0, 1.0))


static func _db(v: float) -> float:
	return linear_to_db(maxf(0.0001, v))


func _process(dt: float) -> void:
	if body == null: return
	var ev := body.spec.is_electric()
	var rpm := maxf(body.rpm(), 500.0)
	var still := clampf((body.rpm() - 350.0) / 2500.0, 0.0, 1.0) if ev else 1.0      # un eléctrico parado no suena
	var want := 0.0 if body.fuel_cut else body.throttle_eff
	_on = move_toward(_on, 0.0 if body.asleep else 1.0, dt * 3.0)
	still *= _on
	var sick := 1.0      # un motor roto cojea
	if body.blown():
		sick = 0.55
		rpm *= 1.0 + 0.10 * sin(Time.get_ticks_msec() * 0.031) + randf_range(-0.05, 0.05)
	if nitro:
		if body.nos_on and not _blew: _one("purga", -8.0, 1.25)
		_blew = body.nos_on
		nitro.volume_db = lerpf(nitro.volume_db, _db(0.8 if body.nos_on else 0.0), 1.0 - exp(-dt * 26.0))
	_load = lerpf(_load, want, 1.0 - exp(-dt * 22.0))
	# mezcla a potencia constante entre los dos bucles vecinos
	for l in layers:
		var r: float = l[1]
		var w := share(rpms, r, rpm)
		var ld := 1.0
		if _player: ld = sqrt(_load) if l[2] else sqrt(1.0 - _load)
		else: ld = 0.45 + 0.55 * _load
		var p: AudioStreamPlayer3D = l[0]
		p.volume_db = _db(w * ld * still * sick * (0.85 if _player else 0.7))
		p.pitch_scale = clampf(rpm / r * body.spec.tone, 0.3, 2.6) * slow
	var slide := 0.0
	var scr := 0.0
	var on_kerb := 0.0
	var on_grav := 0.0
	for w in body.wheels:
		if not w.contact: continue
		var hard: bool = w.surface in [Surfaces.ASPHALT, Surfaces.KERB, Surfaces.RUNOFF, Surfaces.CONCRETE]
		if hard:
			slide = maxf(slide, clampf((w.slip - 0.92) * 0.9, 0.0, 1.0) * clampf(w.slide_v / 5.0, 0.0, 1.0) * clampf(w.load_n / 4000.0, 0.2, 1.3))
			scr = maxf(scr, clampf((w.slip - 0.45) * 0.8, 0.0, 0.7) * clampf(absf(body.speed) / 15.0, 0.0, 1.0))
		if w.surface == Surfaces.KERB: on_kerb = 1.0
		if w.surface == Surfaces.GRASS: on_grav = maxf(on_grav, 0.45)
		if w.surface == Surfaces.GRAVEL: on_grav = 1.0
		if w.surface == Surfaces.DIRT: on_grav = maxf(on_grav, 0.62 + 0.3 * clampf(w.slip - 0.6, 0.0, 1.0))
		if w.surface == Surfaces.SNOW: on_grav = maxf(on_grav, 0.34)
	var dry := 1.0 - 0.75 * body.wetness
	squeal.volume_db = lerpf(squeal.volume_db, _db(slide * 0.75 * dry), 1.0 - exp(-dt * 16.0))
	_cry = lerpf(_cry, 0.86 + 0.22 * slide + clampf(absf(body.speed) / 250.0, 0.0, 0.2), 0.12)
	squeal.pitch_scale = _cry * slow
	if not _player: return
	var v := absf(body.speed)
	scrub.volume_db = lerpf(scrub.volume_db, _db(scr * 0.6), 0.2)
	road.volume_db = _db(clampf(v / 60.0, 0.0, 1.0) * 0.5 * (1.0 + 0.5 * body.wetness))
	road.pitch_scale = (0.7 + v / 90.0) * slow
	wind.volume_db = _db(pow(clampf(v / 90.0, 0.0, 1.0), 1.7) * 0.85)
	wind.pitch_scale = (0.8 + v / 160.0) * slow
	kerb.volume_db = lerpf(kerb.volume_db, _db(on_kerb * clampf(v / 25.0, 0.0, 1.0) * 0.85), 0.35)
	kerb.pitch_scale = clampf(v / 34.0, 0.4, 2.2) * slow
	gravel.volume_db = lerpf(gravel.volume_db, _db(on_grav * clampf(v / 18.0, 0.0, 1.0)), 0.25)
	if turbo:
		turbo.volume_db = _db(pow(body.boost, 1.6) * 0.42)
		turbo.pitch_scale = (0.45 + 0.75 * body.boost) * slow
		if _boost_prev > 0.7 and body.boost < _boost_prev - 0.06 and body.throttle_eff < 0.3:
			_one("blowoff", -8.0, randf_range(0.92, 1.08))
			_boost_prev = 0.0
		_boost_prev = maxf(body.boost, _boost_prev - dt * 0.8) if body.throttle_eff > 0.5 else _boost_prev * 0.9
	if not body.spec.is_electric() and _thr_prev > 0.75 and body.throttle_eff < 0.2 and rpm > body.spec.redline * 0.62 and randf() < 0.55:
		_one("backfire", -9.0, randf_range(0.85, 1.2))
	_thr_prev = lerpf(_thr_prev, body.throttle_eff, 0.4)
	if body.throttle_eff < 0.2 and _thr_prev < 0.5: _thr_prev = 0.0
