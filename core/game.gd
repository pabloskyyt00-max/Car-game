class_name Game
extends Node3D
## Una partida en marcha: circuito, clima, coches, reglas, cámara, efectos, HUD y mandos.
signal results_ready(results: Array)
signal pause_requested
signal loading(text: String, frac: float)
signal failed(why: String)

var _few_lights := RenderingServer.get_current_rendering_method() == "gl_compatibility"
var cfg := {}
var track: Track
var atmo: Atmosphere
var session: RaceSession
var player: Car
var cars: Array = []
var rig: CameraRig
var fx: TyreEffects
var hud: Hud
var touch: TouchControls
var ghost: Node3D
var ui: CanvasLayer
var ready_to_run := false
var notices := []            ## desafíos y logros completados al salir
var _gap := 0.0
var _auto_lights := true
var _km := 0.0
var _secs := 0.0
var _scale := 1.0
var _ft := 0.016
var _res_t := 0.0
var _slow_t := 0.0
var _capped := false
var _slow_tick := 0.0
var _hint_t := 0.0
var _hinted := false
var online := false          ## partida en red
var held := false            ## menú abierto en una partida en red: el mundo sigue, tu coche se detiene
var mates := {}              ## id -> coche de otra persona
var _seen := {}
var _send_n := 0
var _more := {"toots": 0}      ## lo que se cuenta de mí a los demás, además del coche
var _toot_t := 0.0
var mirror: LiveMirror
var replay: Replay           ## graba la partida y la vuelve a poner
var talker: Codriver         ## voz del copiloto en los tramos de rally
var skill: Skill             ## prueba de habilidad en marcha
signal skill_ended(res: Dictionary)
var _tagged := 0


## Sesión con el coche en uso. Sin garaje todavía, una prueba que no cuenta para nada.
static func default_config() -> Dictionary:
	var d := Settings.data
	var c := Career.current()
	return {"mode": RaceSession.Mode.RACE, "track": d.track if Circuits.exists(String(d.track)) else Circuits.HOME, "vehicle": c.get("id", "tarvos_seren_gt"), "look": Look.of_car(c), "uid": int(c.get("uid", 0)), "trial": c.is_empty(),
		"laps": int(d.laps), "rivals": int(d.rivals), "kind": int(d.rival_kind), "difficulty": int(d.difficulty), "weather": int(d.weather), "hour": float(d.hour), "grid": 1, "hour_speed": 0.0, "seed": 0}


func build(c: Dictionary) -> void:
	cfg = c
	online = cfg.get("net", false)
	CarAudio.ensure_buses()
	var stage := String(cfg.get("stage", ""))      # tramo de rally: vienen dentro del juego, solo hay que bajar el coche
	var bar := func(what: String) -> Callable: return func(a: float, b: float) -> void: loading.emit(Loc.f("%s  ·  %.1f de %.1f MB", [what, a / 1048576.0, b / 1048576.0]), 0.8 * a / b)
	if not await Packs.fetch(([Packs.circuit(cfg.track)] if stage == "" else []) + Packs.need([cfg.vehicle], true, Look.of(cfg.look).eng), 0.0, bar.call("Descargando circuito y coche" if stage == "" else "Descargando el coche")) and stage == "":
		if not Packs.has(Packs.circuit(cfg.track)):
			failed.emit("No se ha podido descargar el circuito. Comprueba la conexión y vuelve a intentarlo.")
			return
	track = Track.new() if stage == "" else Stage.new()
	track.progress.connect(func(t: String, f: float) -> void: loading.emit(t, f * 0.8))
	add_child(track)
	await track.load_track(cfg.track if stage == "" else stage)
	loading.emit("Preparando el clima", 0.82)
	atmo = Atmosphere.new()
	add_child(atmo)
	atmo.bounce = 0.42 if cfg.track == "puerto" else 0.32      # sin esto las sombras salían casi negras
	if stage != "" and track.data.theme.has("white"):
		atmo.bounce = 0.62      # la nieve devuelve mucha luz
		atmo.snow = true
	atmo.setup(int(cfg.weather), float(cfg.hour), float(cfg.hour_speed))
	if online: atmo.share(int(cfg.seed), float(cfg.t0))
	track.set_night(atmo.lamps)
	fx = TyreEffects.new()
	if track.data.theme.has("dust"): fx.dust = Color(track.data.theme.dust[0], track.data.theme.dust[1], track.data.theme.dust[2])
	add_child(fx)
	var race := int(cfg.mode) == RaceSession.Mode.RACE
	if online: await Packs.fetch(Packs.need(cfg.order.map(func(id: int) -> String: return Net.ride(id).car), not Lite.on()), 20.0, bar.call("Descargando los coches de los demás"))
	var field: Array = cfg.get("field", [])      # inscritos de una competición o de una prueba: pilotos y coches ya decididos
	var drill: bool = cfg.get("practice", false) and stage == ""      # entrenamiento en circuito, con más gente en pista
	var n := 0 if online else (int(cfg.rivals) + 1 if race or drill or not field.is_empty() else 1)
	var slot := 0
	if not field.is_empty(): slot = cfg.order.find(0)
	elif race and not online: slot = [0, n / 2, n - 1][int(cfg.grid)]
	var tune := {}
	if not cfg.trial: tune = Career.tune_of(Career.car(int(cfg.uid)), stage != "")
	if cfg.has("same"): tune = cfg.same.duplicate()      # copa monomarca: la organización pone la preparación y las ruedas
	elif cfg.trial and cfg.has("tune"): tune = cfg.tune      # un coche del taller, con sus averías
	var me := Perf.tuned(cfg.vehicle, tune)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg.seed) if int(cfg.seed) != 0 else randi()
	var rivals := await _pick_rivals(me, n - 1, rng) if field.is_empty() else await _pick_field(me, field)
	# Los modelos completos de los rivales, si hay que bajarlos, no retrasan la salida más de 20 s: el que no llegue corre con el ligero.
	if not rivals.is_empty():
		var ids := rivals.map(func(r: Dictionary) -> String: return r.id)
		await Packs.fetch(Packs.need(ids), 60.0, bar.call("Descargando los coches rivales"))
		if not Lite.on(): await Packs.fetch(Packs.need(ids, true), 20.0, bar.call("Descargando los coches rivales"))
	var ri := 0
	for i in n:
		loading.emit("Colocando los coches", 0.86 + 0.11 * i / n)
		var car: Car
		if i == slot:
			car = Car.create(cfg.vehicle, cfg.look, true, "Tú", tune)
			player = car
		elif not field.is_empty():
			var e: Dictionary = rivals[ri]
			car = Car.create(e.id, e.entry.look, false, e.entry.name, e.tune)
			car.set_meta("drv", e.entry)
			car.set_meta("who", e.who)
			car.set_meta("ref", e.lap)
			ri += 1
		else:
			car = Car.create(rivals[ri].id, _rival_look(rng, ri), false, RaceSession.NAMES[ri % RaceSession.NAMES.size()], rivals[ri].tune)
			ri += 1
		cars.append(car)
		add_child(car)
		if i == slot and cfg.has("wreck") and not car.visual.solid_far:
			var w := WreckVisual.new()
			car.add_child(w)
			w.setup(car.visual, cfg.wreck)
		fx.add_car(car)
		await get_tree().process_frame
	if online: await _net_cars(tune)
	apply_settings()
	if stage != "": session = NetRally.new() if online else RallySession.new()
	else: session = NetSession.new() if online else RaceSession.new()
	if stage != "":
		(session as RallySession).rivals = cfg.get("times", [])
		if cfg.has("team_stage"): (session as RallySession).team = cfg
		(session as RallySession).best_splits = cfg.get("best_splits", [])
		(session as RallySession).autopilot = cfg.get("autopilot", {})
		(session as RallySession).rally = cfg.get("rally", false)
		(session as RallySession).spares = int(tune.get("rally", {}).get("spare", 0))
	if online:
		session.set("slots", cfg.order)
		session.set("mates", mates)
	session.official = not cfg.trial and not online      # con amigos no hay premios, ni desgaste, ni récords
	session.uid = int(cfg.uid)
	session.free_pit = cfg.has("same")
	session.gap = _gap
	session.rule = int(cfg.get("rule", 0))
	session.cup = cfg.get("cup", "")
	session.min_stops = int(cfg.get("stops", 0))
	session.chased = cfg.get("chased", {})
	for q in cars: q.wear_k = float(cfg.get("wear_k", 1.0))
	add_child(session)
	session.start(int(cfg.mode), track, atmo, cars, player, int(cfg.laps), int(cfg.difficulty), int(cfg.seed))
	session.finished.connect(_on_finished)
	session.state_changed.connect(_on_state)
	session.lights.connect(func(k: int) -> void: _beep("light_on" if k > 0 else "light_go"))
	player.collided.connect(func(dv: float, _p: Vector3) -> void: PlayerInput.rumble(dv / 4.0, dv / 6.0, 0.18))
	player.engine_blown.connect(func() -> void: hud.show_message("¡Motor roto! Tendrás que repararlo en el taller", "warn"))
	rig = CameraRig.new()
	add_child(rig)
	rig.follow(player, track)
	_build_ghost()
	ui = CanvasLayer.new()
	add_child(ui)
	hud = Hud.new()
	ui.add_child(hud)
	hud.setup(self)
	_radio_tag()
	_ride()
	touch = TouchControls.new()
	ui.add_child(touch)
	touch.visible = _touch_on()
	touch.wheelie = player is Moto and not player.spec.no_wheelie
	PlayerInput.device_changed.connect(_on_device)
	PlayerInput.camera_pressed.connect(_on_camera)
	PlayerInput.pause_pressed.connect(func() -> void: pause_requested.emit())
	PlayerInput.reset_pressed.connect(_on_reset)
	PlayerInput.lights_pressed.connect(_on_lights)
	PlayerInput.horn_pressed.connect(_on_horn)
	Settings.changed.connect(apply_settings)
	if cfg.get("skill", "") != "":
		skill = Lesson.new() if not School.by_id(cfg.skill).is_empty() else DriftRun.new() if Skill.by_id(cfg.skill).kind == "chain" else Skill.new()
		add_child(skill)
		skill.setup(self, cfg.skill)
		skill.ended.connect(func(r: Dictionary) -> void: skill_ended.emit(r))
		touch.by_hand = skill is Lesson and (skill as Lesson).by_hand()
	if session is RallySession:
		talker = Codriver.new()
		add_child(talker)
		talker.setup(session)
	_set_lights(atmo.lamps > 0.15 or atmo.rain > 0.3)
	_make_replay()
	if CrashVisual.on(): CrashVisual.of(player.visual).warm()
	loading.emit("Compilando sombreadores", 0.97)
	for i in 3: await get_tree().process_frame
	ready_to_run = true
	loading.emit("", 1.0)
	_net_begin()


func _make_replay() -> void:
	replay = Replay.new()
	add_child(replay)
	replay.setup(self)
	if cfg.has("tape"):
		replay.alone = true
		replay.tape = cfg.tape


## Mientras se ve una repetición: el cielo, el mundo y los reflejos siguen a su cámara
func _watching(dt: float) -> void:
	var c := replay.car_of(replay.who)
	var cam := replay.cam.cam
	atmo.follow(cam.global_position, c.linear_velocity if replay.rate > 0.0 else Vector3.ZERO, false, c.global_position.y)
	_slow_tick += dt / maxf(Engine.time_scale, 0.01)
	if _slow_tick > 0.1:
		_slow_tick = 0.0
		_watch_world(c, cam)
		if _few_lights and atmo.lamps > 0.05: _limit_beams(cam.global_position)
	if mirror: mirror.follow(c.global_position, dt)


func _watch_world(c: Car, _cam: Camera3D) -> void:
	track.set_night(atmo.lamps)
	track.update_lamps(track.data.project(c.global_position).x)
	if track is Stage: (track as Stage).cheer(c.global_position)


# --- Partida en red --------------------------------------------------------------------------------------------------------
## Los coches de la carrera, en el orden de la parrilla
func _net_cars(tune: Dictionary) -> void:
	var sum := 0.0
	var mine := Engines.base(cfg.vehicle, String(tune.get("eng", ""))).index
	for id: int in cfg.order if int(cfg.play) != Net.Play.FREE else [Net.me]:      # a un entrenamiento se llega cuando se quiere
		var c: Car
		if id == Net.me:
			c = Car.create(cfg.vehicle, cfg.look, true, "Tú", tune)
			player = c
		elif Net.players.has(id):
			var q: Dictionary = Net.ride(id)
			c = RemoteCar.make(q, bool(cfg.contact) and not cfg.has("stage"))
			mates[id] = c
			c.tooted.connect(toot.bind(c))
			sum += c.spec.index
		else: continue
		loading.emit("Colocando los coches", 0.90)
		cars.append(c)
		add_child(c)
		fx.add_car(c)
		await get_tree().process_frame
	_gap = sum / mates.size() - mine if mates.size() > 0 else 0.0


func _net_begin() -> void:
	if not online: return
	Net.state.connect(_on_state_in)
	Net.changed.connect(_net_sync)
	Net.game_msg.connect(_on_dent)
	player.dented.connect(Net.send_dent)
	player.mended.connect(func() -> void: Net.send_dent([]))
	_net_sync()


func _on_state_in(id: int, b: PackedByteArray, at: int) -> void:
	if mates.has(id): mates[id].push(b, at)


## Golpes de los demás: los cuenta el dueño de cada coche
func _on_dent(_from: int, kind: int, d: Dictionary) -> void:
	if kind != Net.DENT or not CrashVisual.on(): return
	var id := int(d.get("id", 0))
	var c: RemoteCar = mates.get(id)
	if d.has("all"):
		if c: CrashVisual.of(c.visual).restore(Crash.checked(d.all))
		else: _owed[id] = Crash.checked(d.all)
		return
	for h in Crash.checked([d.get("h")]):
		if c: CrashVisual.of(c.visual).strike(h)
		elif _owed.has(id): Crash.add(_owed[id], h)
		elif Net.players.has(id):
			_owed[id] = Look.of(Net.ride(id).look).hits.duplicate(true)
			Crash.add(_owed[id], h)


var _owed := {}      ## golpes de quien todavía no ha terminado de aparecer


func _pay_dents(id: int) -> void:
	if not _owed.has(id): return
	CrashVisual.of(mates[id].visual).restore(_owed[id])
	_owed.erase(id)


## Quién sigue en la partida. En carrera los coches salen de la parrilla; en el mundo abierto se entra y se sale cuando se quiere.
func _net_sync() -> void:
	for id in Net.players:
		if id != Net.me and Net.in_game(id) and not _seen.has(id):
			_seen[id] = Net.players[id].name
			_net_enter(id)
	for id in mates.keys() + _seen.keys():
		if Net.players.has(id) and (Net.in_game(id) or not _seen.has(id)): continue
		if mates.has(id):
			hud.show_message(Loc.f("%s ha salido", mates[id].driver_name), "info")
			_net_drop(id)
		_seen.erase(id)


func _net_enter(id: int) -> void:
	if int(cfg.play) != Net.Play.FREE: return      # en carrera ya está en la parrilla
	hud.show_message(Loc.f("%s sale a pista", Net.players[id].name), "go")
	await Packs.fetch(Packs.need([Net.ride(id).car], not Lite.on(), Look.of(Net.ride(id).look).eng), 20.0, func(_a: float, _b: float) -> void: pass)
	if mates.has(id) or not Net.in_game(id) or not is_inside_tree(): return
	var c := RemoteCar.make(Net.ride(id), bool(cfg.contact))
	mates[id] = c
	c.tooted.connect(toot.bind(c))
	(session as NetSession).join(id, c)
	cars.append(c)
	add_child(c)
	fx.add_car(c)
	_pay_dents(id)


func _net_drop(id: int) -> void:
	var c: RemoteCar = mates[id]
	_owed.erase(id)
	if session: session.call("drop", id)
	mates.erase(id)
	cars.erase(c)
	fx.remove_car(c)
	c.queue_free()


## Manda mi estado 20 veces por segundo y decide con quién se puede chocar
func _net_step() -> void:
	_send_n += 1
	if _send_n % 6 == 0: Net.send_state(RemoteCar.pack(player, Net.tick(), _more))
	if _send_n % 8 == 0: for id in mates: mates[id].settle(player)


## Acabo de aparecer en otro sitio: hasta que no haya hueco, nadie choca conmigo
func _net_jumped() -> void:
	for id in mates: mates[id].touchless()


## Con el menú abierto en una partida en red el coche frena solo
func _hands_off() -> void:
	var i := player.input
	i.throttle = 0.0
	i.steer = 0.0
	i.brake = 0.35 if player.speed > 3.0 else 0.0
	i.handbrake = 0.0 if player.speed > 3.0 else 1.0


func stopped() -> bool:
	return held or get_tree().paused or replay != null and replay.on


## Aspecto de cada rival: ninguno repite el color del jugador ni el de otro
var _used_paints := []


func _rival_look(rng: RandomNumberGenerator, i: int) -> Dictionary:
	if _used_paints.is_empty(): _used_paints.append(int(Look.of(cfg.look).paint))
	var l := Look.random(rng)
	for k in 40:
		if not l.paint in _used_paints: break
		l.paint = rng.randi() % CarVisual.PAINTS.size()
	_used_paints.append(l.paint)
	l.number = (int(l.number) * 7 + i * 13) % 98 + 1
	return l


## Coches de los inscritos, en el orden de la parrilla (sin contar el hueco del jugador)
func _pick_field(me: VehicleSpec, field: Array) -> Array:
	loading.emit("Preparando a los rivales", 0.84)
	var wet := 1.0 if atmo.wetness > 0.25 else 0.0
	var td := track.data
	var box := []
	var id := WorkerThreadPool.add_task(func() -> void:
		var home := td if td.id == Circuits.HOME else TrackData.load_id(Circuits.HOME)
		box.append(GridBuilder.field(me, field, wet, td, home, Callable(), cfg.get("same", {})))
		box.append(Perf.lap(me, td.coarse(), wet)))
	while not WorkerThreadPool.is_task_completed(id): await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	var out := []
	var sum := 0.0
	for who in cfg.order:
		if int(who) == 0: continue
		var r: Dictionary = box[0][int(who) - 1]
		r.entry = field[int(who) - 1]
		r.who = int(who)
		sum += float(r.lap)
		out.append(r)
	_gap = VehicleSpec.index_from(sum / out.size()) - VehicleSpec.index_from(float(box[1]))
	return out


## Elige los rivales en otro hilo: con doce modelos y varios neumáticos son cientos de vueltas calculadas.
func _pick_rivals(me: VehicleSpec, n: int, rng: RandomNumberGenerator) -> Array:
	if n < 1: return []
	loading.emit("Eligiendo rivales", 0.84)
	var td := track.data.coarse()
	var wet := 1.0 if atmo.wetness > 0.25 else 0.0
	var mine := Perf.lap(me, td, wet)
	var box := []
	var id := WorkerThreadPool.add_task(func() -> void: box.append(GridBuilder.pick(me, n, int(cfg.kind), wet, td, rng)))
	while not WorkerThreadPool.is_task_completed(id): await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	var out: Array = box[0]
	if int(cfg.get("rule", 0)) == Cups.CHASE:      # en la persecución rápida cada rival va un poco más despacio que el anterior
		var slow := range(out.size()).map(func(i: int) -> Dictionary: return {"id": out[i].id, "ix": me.index, "slow": 0.012 + 0.008 * i})
		var t2 := WorkerThreadPool.add_task(func() -> void: box.append(GridBuilder.field(me, slow, wet, td, td)))
		while not WorkerThreadPool.is_task_completed(t2): await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(t2)
		out = box[1]
	var sum := 0.0
	for r in out: sum += float(r.lap)
	_gap = VehicleSpec.index_from(sum / n) - VehicleSpec.index_from(mine)
	if int(cfg.kind) == GridBuilder.Kind.OPEN and int(cfg.get("rule", 0)) != Cups.CHASE: out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.lap < b.lap)
	return out


func _exit_tree() -> void:
	Crumple.forget()
	SaveGame.data.stats.time = float(SaveGame.data.stats.time) + _secs
	if ready_to_run and not cfg.trial:
		if cfg.has("same"): Career.add_km(int(cfg.uid), _km)      # las ruedas y los golpes los paga la organización
		else:
			session.pay_pit()
			Career.store_condition(int(cfg.uid), player, _km)
		notices = Career.drove(_km, player.spec)
	SaveGame.save_game()
	Engine.max_fps = 0
	Settings.apply_window()


func apply_settings() -> void:
	var d := Settings.data
	aids()
	for c in cars:
		c.damage_enabled = d.damage
		c.wear_enabled = (d.wear or int(cfg.get("stops", 0)) > 0) and skill == null      # en resistencia el desgaste es la prueba
	if skill: skill.trim()
	if not is_inside_tree(): return      # la partida se está cerrando
	_scale = float(Settings.gfx("scale"))
	Settings.apply_viewport(get_viewport())
	_ultra()
	track.apply_quality()
	track.line_mesh.visible = d.racing_line and not skill is DriftRun
	if touch: touch.visible = _touch_on()


## Las ayudas a la conducción, como las tiene puestas el jugador
func _radio_tag() -> void:
	var t := RadioTag.new()
	ui.add_child(t)
	t.setup(self)


func aids() -> void:
	var d := Settings.data
	player.auto_gears = d.auto_gears
	player.abs_on = d.abs
	player.tc_level = float(d.tc)
	player.esc_on = d.esc
	player.steer_assist = float(d.steer_assist)
	if player is Moto: (player as Moto).can_fall = d.bike_falls


## Lo que solo pasa en moto: las caídas y los caballitos
func _ride() -> void:
	if not player is Moto: return
	var b := player as Moto
	b.fell.connect(func(k: String) -> void:
		if b.asleep: return
		hud.show_message({"trazada": "Se te ha ido la rueda", "golpe": "¡Al suelo!"}.get(k, "¡Has volcado!"), "warn")
		PlayerInput.rumble(1.0, 1.0, 0.45))
	b.stunt.connect(func(d: float) -> void: if d >= 15.0: hud.show_message(Loc.f("Caballito: %d m", roundi(d)), "record" if Career.wheelie(d) else "go"))


## Lo que solo tiene la edición Ultra: reflejos del entorno en la pintura y sombras de los faros propios
func _ultra() -> void:
	var on := bool(Settings.gfx("mirror")) and not Lite.on()
	if on != (mirror != null):
		if on:
			mirror = LiveMirror.new()
			add_child(mirror)
		else:
			mirror.queue_free()
			mirror = null
		_tagged = 0
	var beams := bool(Settings.gfx("beams")) and not Lite.on()
	LiveMirror.tag(player, true, on or beams)      # su propia carrocería no debe tapar el faro
	player.visual.set_beam_shadows(beams)


func _follow_mirror(dt: float) -> void:
	if mirror == null: return
	mirror.follow(player.global_position, dt)
	if _tagged == cars.size() + mates.size(): return
	_tagged = cars.size() + mates.size()
	for c in cars + mates.values(): if c != player: LiveMirror.tag(c, false, true)


func _build_ghost() -> void:
	ghost = Node3D.new()
	add_child(ghost)
	var sp := player.spec
	var look: Dictionary = player.visual.look
	var at := player.wheels.map(func(w: WheelState) -> Vector3: return Vector3(w.anchor.x, sp.wheel_radius, w.anchor.z))
	if session.chased.get("car", "") != "":      # el coche con el que hizo la vuelta la otra persona
		var o := VehicleSpec.load_id(session.chased.car)
		look = session.chased.look
		at = [Vector3(-o.track_half, o.wheel_radius, o.front_z), Vector3(o.track_half, o.wheel_radius, o.front_z), Vector3(-o.track_half, o.wheel_radius, o.rear_z), Vector3(o.track_half, o.wheel_radius, o.rear_z)]
		sp = o
	var g: CarLite = BikeLite.new() if sp.bike else CarLite.new()
	ghost.add_child(g)
	g.setup(sp, look, at)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.62, 0.45, 1.0, 0.20)
	m.emission_enabled = true
	m.emission = Color(0.5, 0.32, 1.0)
	m.emission_energy_multiplier = 0.35
	m.roughness = 0.4
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.visible = false
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _physics_process(dt: float) -> void:
	if not ready_to_run or replay.on: return
	if session.ai.has(player) or (skill and skill.pilot.is_valid()): pass
	elif held: _hands_off()
	else: PlayerInput.fill(player.input)
	if online: _net_step()
	_km += absf(player.speed) * dt / 1000.0
	_secs += dt
	if Input.get_connected_joypads().size() > 0 and Engine.get_physics_frames() % 12 == 0: _pad_feedback()


## Con el mando en las manos, los mandos táctiles sobran; al tocar la pantalla vuelven
func _touch_on() -> bool:
	return Kit.big() and PlayerInput.last_device != "mando"


func _on_device(_k: String) -> void:
	if touch and touch.visible != _touch_on():
		touch.release_all()
		touch.visible = _touch_on()


## Vibración según pianos, hierba, derrape y ABS
func _pad_feedback() -> void:
	var weak := 0.0
	for w in player.wheels:
		if not w.contact: continue
		if w.surface in [Surfaces.KERB, Surfaces.GRASS, Surfaces.GRAVEL]: weak += 0.16 * clampf(absf(player.speed) / 20.0, 0, 1)
		elif Surfaces.loose(w.surface): weak += 0.05 * clampf(absf(player.speed) / 25.0, 0, 1)
		weak += clampf(w.slip - 1.1, 0.0, 0.6) * 0.25
	if player.abs_active: weak += 0.25
	if weak > 0.05: PlayerInput.rumble(weak, weak * 0.4, 0.12)


func _process(dt: float) -> void:
	if not ready_to_run: return
	if replay.on:
		_watching(dt)
		return
	if replay.alone: return
	var cam := rig.cam
	atmo.follow(cam.global_position, player.linear_velocity, rig.is_inside(), player.global_position.y)
	_slow_tick += dt
	if _slow_tick > 0.1:
		_slow_tick = 0.0
		track.set_night(atmo.lamps)
		if player.visual.cabin_light: player.visual.cabin_light.light_energy = atmo.cabin * player.visual.cabin_gain
		track.update_lamps(player.track_s)
		if track is Stage: (track as Stage).cheer(player.global_position)
		if Settings.data.racing_line and not skill is DriftRun: track.update_line(player.track_s, maxf(player.speed, 0.0), Surfaces.grip(0, atmo.wetness) * lerpf(1.0, player.spec.wet_factor, atmo.wetness), player.pace_profile(track.data), 8.4 * player.spec.mu_long)
		if _few_lights and atmo.lamps > 0.05: _limit_beams(cam.global_position)
		if _auto_lights:
			var want := atmo.lamps > 0.15 or atmo.rain > 0.25 or atmo.fog > 0.004
			for c in cars:
				if not c is RemoteCar and c.visual.lights_on != want: c.visual.set_lights(want)
	_update_ghost()
	_dynamic_resolution(dt)
	_follow_mirror(dt)
	if track.crowd_mat: track.crowd_mat.set_shader_parameter("excitement", 1.0 if session.state != RaceSession.State.RUNNING or session.clock < 12.0 else 0.35)


## Solo los dos rivales más cercanos proyectan luz de verdad (WebGL).
func _limit_beams(eye: Vector3) -> void:
	var near := cars.filter(func(c: VehicleBody) -> bool: return c != player)
	near.sort_custom(func(a: VehicleBody, b: VehicleBody) -> bool: return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
	for i in near.size(): near[i].visual.set_beams(i < 2)


func _update_ghost() -> void:
	var lt: LapTimer = session.timers[player]
	var xf: Variant = null
	if session.mode != RaceSession.Mode.RACE and (Settings.data.ghost or session.chased.size()) and lt.lap > 0: xf = session.ghost_at(lt.time)
	ghost.visible = xf != null and rig.cam.global_position.distance_to((xf as Transform3D).origin) > 3.0
	if xf != null: ghost.global_transform = xf


## Ajusta la resolución 3D para sostener los FPS objetivo. En móvil, si aun al mínimo no llega durante
## mucho rato (señal típica de que el teléfono se ha calentado), baja el límite a 30 FPS para enfriarlo.
func _dynamic_resolution(dt: float) -> void:
	_ft = lerpf(_ft, dt, 0.05)
	if not Settings.data.dynamic_res: return
	_res_t += dt
	if _res_t < 0.5: return
	_res_t = 0.0
	var goal := 1.0 / float(Settings.data.target_fps if not _capped else 30)
	var top := float(Settings.gfx("scale"))
	if _ft > goal * 1.10: _scale = maxf(Settings.least_scale(), _scale - 0.05)
	elif _ft < goal * 1.03: _scale = minf(top, _scale + 0.02)
	get_viewport().scaling_3d_scale = _scale
	if not Settings.lite and not _hinted:
		_hint_t = _hint_t + 0.5 if _scale <= Settings.least_scale() + 0.01 and _ft > goal * 1.3 and _secs > 8.0 else 0.0
		if _hint_t > 8.0:
			_hinted = true
			hud.show_message("¿Va a tirones? Elige la edición Baja en Ajustes › Gráficos", "info")
	elif Settings.lite and not _hinted and Settings.is_mobile() and not Settings.is_web() and not Settings.compat_now():
		_hint_t = _hint_t + 0.5 if _scale <= Settings.least_scale() + 0.01 and _ft > goal * 1.5 and _secs > 8.0 else 0.0
		if _hint_t > 10.0:
			_hinted = true
			hud.show_message("¿Sigue a tirones? Prueba el motor compatible en Ajustes › Gráficos", "info")
	if Settings.is_mobile() and Settings.data.thermal and not _capped:
		_slow_t = _slow_t + 0.5 if _scale <= Settings.least_scale() + 0.01 and _ft > goal * 1.2 else 0.0
		if _slow_t > 20.0:
			_capped = true
			Engine.max_fps = 30
			hud.show_message("Rendimiento limitado a 30 FPS para enfriar el dispositivo", "info")


func _on_camera() -> void:
	if stopped(): return
	rig.next()
	hud.show_message(CameraRig.NAMES[rig.mode], "info")


func _on_reset() -> void:
	if skill:
		if not stopped(): skill.restart()
		return
	if stopped() or session.state != RaceSession.State.RUNNING: return
	if absf(player.speed) > 14.0:
		hud.show_message("Reduce la velocidad para volver a la pista", "warn")
		return
	if session is RallySession and (session as RallySession).change_wheel(): return
	if session is RallySession: (session as RallySession).rescue()
	else: session.reset_to_track(player)
	_net_jumped()
	rig.follow_reset()


## El claxon: lo oye todo el mundo, también los amigos en línea
func _on_horn() -> void:
	if stopped() or _more.has("foot") or Time.get_ticks_msec() * 0.001 - _toot_t < 0.45: return
	_toot_t = Time.get_ticks_msec() * 0.001
	_more.toots += 1
	toot(player)


## Cada coche con su voz: agudo el pequeño, grave el camión
func toot(c: Car) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = load(CarAudio.D + "horn.wav")
	p.bus = "Efectos"
	p.unit_size = 12.0
	p.max_distance = 260.0
	p.pitch_scale = clampf(1.26 - (c.spec.mass - 700.0) / 3400.0, 0.72, 1.24) + float(hash(c.spec.id) % 7 - 3) * 0.012
	c.add_child(p)
	p.position = Vector3(0, 0.5, float(c.spec.vis.z_front) * 0.8)
	p.finished.connect(p.queue_free)
	p.play()


func _on_lights() -> void:
	if stopped(): return
	_auto_lights = false
	player.visual.set_lights(not player.visual.lights_on)


func _set_lights(v: bool) -> void:
	for c in cars: if not c is RemoteCar: c.visual.set_lights(v)


func _beep(n: String) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/audio/%s.wav" % n)
	p.bus = "Efectos"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _on_state(st: int) -> void:
	if st == RaceSession.State.RUNNING and replay: replay.mark("salida", "Salida")
	if st == RaceSession.State.RUNNING: PlayerInput.rumble(0.3, 0.5, 0.2)


func _on_finished(res: Array) -> void:
	replay.mark("meta", "Llegada")
	results_ready.emit(res)


func safe_margin() -> float:
	if not Settings.is_mobile(): return 0.0
	var sa := DisplayServer.get_display_safe_area()
	var sc := DisplayServer.screen_get_size()
	var side := maxf(sa.position.x, sc.x - sa.end.x)
	return side * get_viewport().get_visible_rect().size.x / maxf(sc.x, 1.0)
