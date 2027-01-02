class_name Roam
extends Game
## Modo libre: el mundo abierto con tráfico, retos, mapa y viajes. Usa el mismo coche, mandos, cámaras y ajustes que las carreras.
var world: OpenWorld
var net: RoadNet
var traffic: Traffic
var people: People
var goals: Goals
var meets: MeetKeeper               ## quedadas de coches
var dest: Variant = null            ## destino marcado (Vector3) o null
var gps := PackedVector3Array()
var gps_left := 0.0
var turn := {}                      ## próximo giro: {dist, side (-1 izquierda, 1 derecha, 0 glorieta)}
var place := ""                     ## calle o carretera
var limit := 0
signal map_requested
signal race_wanted(rid: String)
signal arrested(info: Dictionary)      ## la policía te ha detenido
signal shaken(info: Dictionary)        ## has escapado de la policía después de una carrera ilegal
signal meet_wanted(m: Meet)
signal talk_wanted(q: Dictionary)       ## alguien se para a hablar contigo
signal job_wanted(o: Dictionary)
signal loan_ended(info: Dictionary)      ## se acabó un traslado: el coche ya no es tuyo
var race := {}                      ## carrera urbana en marcha
var race_level := 0
var drag := {}                      ## la pasada en la pista de aceleración que se corre (ver start_drag)
var props: StreetProps
var foot: OnFoot                    ## a pie por el mundo
var street: StreetLife               ## la vida de la calle: gente con la que hablar, retos, bancos y tesoros
var bet := {}                       ## apuesta de la carrera ilegal que se corre, o que ya ha acabado con la policía detrás
var _ghosts := {}                   ## lo que queda de una carrera que se ha deshecho: {s, way, props, t}
var _hour0 := -1.0                  ## hora que hacía antes de un evento nocturno
var _path := PackedVector3Array()
var _lead: TrafficCar               ## su recorrido
var pilot := false                  ## la autoprueba conduce sola por su carril
var jobs: JobKeeper                 ## encargos: solo jugando por tu cuenta
var police: Police                  ## nada si se juega con amigos o se ha quitado al empezar
var blip := 0.0                     ## acelerón con el coche sujeto, en una quedada
var pilot_input: Array = []         ## o hace exactamente esto: [volante, gas, freno]
var _gps_k := 0
var _gps_t := 0.0
var _last_ok := Transform3D()
var _place_t := 0.0
var _held := false
var _music := 0.0
var _kept := 0.0                    ## kilómetros de esta salida que el coche ya tiene apuntados


static func default_roam() -> Dictionary:
	var d := Settings.data
	var c := Career.current()
	return {"roam": true, "world": "aldamar", "vehicle": c.get("id", "tarvos_seren_gt"), "look": Look.of_car(c), "uid": int(c.get("uid", 0)), "trial": c.is_empty(),
		"weather": int(d.weather), "hour": float(d.hour), "hour_speed": 60.0 / 3600.0, "traffic": 1.0, "start": -1, "seed": 0}


func build(c: Dictionary) -> void:
	cfg = c
	online = cfg.get("net", false)
	Goals.sandbox(online)
	CarAudio.ensure_buses()
	if not await Packs.fetch([Packs.world(cfg.world)] + Packs.need([cfg.vehicle], true, Look.of(cfg.look).eng) + Traffic.models().map(Packs.light) + (Police.packs() if int(cfg.get("police", 0)) > 0 and not online else []), 0.0, _bar("Descargando la comarca y tu coche")):
		if not Packs.has(Packs.world(cfg.world)):
			failed.emit("No se ha podido descargar la comarca. Comprueba la conexión y vuelve a intentarlo.")
			return
	loading.emit("Preparando el clima", 0.04)
	atmo = Atmosphere.new()
	add_child(atmo)
	atmo.moonlight = 1.3
	atmo.urban = 1.0
	atmo.bounce = 0.4
	if not cfg.has("season"): cfg.season = Season.of_week(Season.week(float(cfg.t0))) if online else Season.chosen()
	atmo.season = int(cfg.season)
	if atmo.season == Season.WINTER: atmo.bounce = 0.58
	atmo.setup(int(cfg.weather), float(cfg.hour), float(cfg.hour_speed))
	if online: atmo.share(int(cfg.seed), float(cfg.t0))
	world = OpenWorld.new()
	world.season = atmo.season
	add_child(world)
	world.progress.connect(func(t: String, f: float) -> void: loading.emit(t, 0.05 + f * 0.80))
	var at := _start_pose()
	await world.load_world(cfg.world, at.origin)
	net = world.net
	world.set_night(atmo.lamps)
	fx = TyreEffects.new()
	if atmo.season == Season.WINTER: fx.dust = Color(0.80, 0.84, 0.90)
	add_child(fx)
	loading.emit("Sacando la moto" if VehicleSpec.is_bike(cfg.vehicle) else "Sacando el coche", 0.88)
	await get_tree().process_frame
	player = Car.create(cfg.vehicle, cfg.look, true, "Tú", cfg.get("tune", {}) if cfg.trial else Career.tune_of(Career.car(int(cfg.uid))))
	cars = [player]
	add_child(player)
	fx.add_car(player)
	player.nos_ok = true
	player.engine_blown.connect(func() -> void: if not session is DragSession: hud.show_message("¡Motor roto! Llévalo al taller", "warn"))
	apply_settings()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_drop(at)
	if online: _drop(_queue_pose())
	player.collided.connect(func(dv: float, _p: Vector3) -> void: PlayerInput.rumble(dv / 4.0, dv / 6.0, 0.18))
	rig = CameraRig.new()
	rig.net = net
	add_child(rig)
	rig.follow(player, null)
	foot = OnFoot.new()
	add_child(foot)
	foot.setup(self)
	rig.foot = foot
	goals = Goals.new()
	add_child(goals)
	goals.setup(net, player)
	goals.races_on = not online
	Weekly.live = -1 if online or cfg.trial else atmo.season
	Chauffeur.winter = atmo.season == Season.WINTER
	Chauffeur.snow = atmo.road_snow
	goals.race_asked.connect(func(rid: String) -> void: if engaged() == "": race_wanted.emit(rid))
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(world, player, float(cfg.traffic), int(cfg.seed))
	goals.traffic = traffic
	traffic.fill()
	people = People.new()
	add_child(people)
	people.rain = atmo.rain
	people.setup(world, player, int(cfg.seed) if not online else 0)
	people.fill()
	meets = MeetKeeper.new()
	add_child(meets)
	meets.setup(self)
	meets.wanted.connect(func(m: Meet) -> void: if engaged() == "": meet_wanted.emit(m))
	meets.fill()
	if not online and int(cfg.get("police", 0)) > 0:
		_make_police(int(cfg.police))
		traffic.fill()
	if not online:
		jobs = JobKeeper.new()
		add_child(jobs)
		jobs.setup(self)
		jobs.asked.connect(func(o: Dictionary) -> void: job_wanted.emit(o))
		jobs.ended.connect(func(q: Dictionary) -> void: if q.job.kind == "traslado": loan_ended.emit(q))
	street = StreetLife.new()
	add_child(street)
	street.setup(self)
	street.talk.connect(func(q: Dictionary) -> void: talk_wanted.emit(q))
	street.step(true)
	ui = CanvasLayer.new()
	add_child(ui)
	hud = RoamHud.new()
	ui.add_child(hud)
	hud.setup(self)
	_radio_tag()
	_ride()
	touch = TouchControls.new()
	touch.wheelie = player is Moto and not player.spec.no_wheelie
	touch.roam = self
	ui.add_child(touch)
	touch.visible = _touch_on()
	PlayerInput.device_changed.connect(_on_device)
	PlayerInput.camera_pressed.connect(_on_camera)
	PlayerInput.pause_pressed.connect(func() -> void: pause_requested.emit())
	PlayerInput.map_pressed.connect(func() -> void: map_requested.emit())
	PlayerInput.reset_pressed.connect(_on_reset)
	PlayerInput.lights_pressed.connect(_on_lights)
	PlayerInput.horn_pressed.connect(_on_horn)
	PlayerInput.exit_pressed.connect(func() -> void: if foot: foot.toggle())
	Settings.changed.connect(apply_settings)
	_set_lights(atmo.lamps > 0.15 or atmo.rain > 0.3)
	_make_replay()
	if CrashVisual.on(): CrashVisual.of(player.visual).warm()
	loading.emit("Compilando sombreadores", 0.97)
	for i in 3: await get_tree().process_frame
	ready_to_run = true
	loading.emit("", 1.0)
	_net_begin()


## amount: patrullas entre el tráfico. Con 0 solo está para cuando haga falta en una carrera ilegal.
func _make_police(amount: int) -> void:
	police = Police.new()
	add_child(police)
	police.setup(self, amount)
	police.caught.connect(_nabbed)
	police.away.connect(_lost_them)
	if hud: (hud as RoamHud).link_police()


## En red todos salen del mismo punto: cada uno, un hueco más atrás en el carril
func _queue_pose() -> Transform3D:
	var h := net.locate(player.global_position, 60.0)
	if h.is_empty() or h[0].lanes.is_empty():      # aeródromo: en dos filas, si no hay nada en medio
		var k := int(Net.players[Net.me].slot)
		var o := player.global_transform
		var xf := o.translated_local(Vector3(4.0 * (k % 2), 0, 9.0 * (k / 2)))
		var q := PhysicsRayQueryParameters3D.create(o.origin + Vector3(0, 1.2, 0), xf.origin + Vector3(0, 1.2, 0), 3)
		return xf if k == 0 or get_world_3d().direct_space_state.intersect_ray(q).is_empty() else o
	var way := 1.0 if h[0].dir(h[1]).dot(-player.global_basis.z) >= 0.0 else -1.0
	return net.behind(h[0], h[1], way, 9.0 * float(Net.players[Net.me].slot))


func _net_enter(id: int) -> void:
	hud.show_message(Loc.f("%s ha entrado", Net.players[id].name), "go")
	await Packs.fetch(Packs.need([Net.ride(id).car], not Lite.on(), Look.of(Net.ride(id).look).eng), 20.0, func(_a: float, _b: float) -> void: pass)
	if mates.has(id) or not Net.in_game(id) or not is_inside_tree(): return
	var c := RemoteCar.make(Net.ride(id), bool(cfg.contact))
	mates[id] = c
	c.tooted.connect(toot.bind(c))
	cars.append(c)
	add_child(c)
	fx.add_car(c)
	_pay_dents(id)


## Hueco en la carretera justo detrás de otro jugador
func pose_by(id: int) -> Transform3D:
	var c: RemoteCar = mates[id]
	var h := net.locate(c.spot(), 400.0)
	if h.is_empty() or h[0].lanes.is_empty(): return c.global_transform.translated_local(Vector3(0, 0, 12))
	var way := 1.0 if h[0].dir(h[1]).dot(-c.global_basis.z) >= 0.0 else -1.0
	return net.behind(h[0], h[1], way, 14.0)


func _bar(what: String) -> Callable:
	return func(a: float, b: float) -> void: loading.emit(Loc.f("%s  ·  %.1f de %.1f MB", [what, a / 1048576.0, b / 1048576.0]), a / b)


## Donde lo dejaste, o uno de los puntos de viaje
func _start_pose() -> Transform3D:
	if cfg.has("at"): return cfg.at
	if int(cfg.get("meet", -1)) >= 0: return Meet.spot(Meets.PLACES[int(cfg.meet)].gate, Meets.PLACES[int(cfg.meet)].y)
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/%s.json" % cfg.world))
	var p: Array = Goals.state().pos
	if int(cfg.start) < 0 and p.size() == 4 and absf(float(p[0])) < 3150.0 and absf(float(p[2])) < 3150.0:
		return Transform3D(Basis(Vector3.UP, float(p[3])), Vector3(p[0], p[1], p[2]))
	var t: Dictionary = m.travel[clampi(int(cfg.start), 0, m.travel.size() - 1)]
	return Transform3D(Basis(Vector3.UP, float(t.yaw)), Vector3(t.pos[0], t.pos[1], t.pos[2]))


## Coloca el coche sobre el suelo que haya en ese punto
func _drop(xf: Transform3D) -> void:
	var q := PhysicsRayQueryParameters3D.create(xf.origin + Vector3(0, 6, 0), xf.origin - Vector3(0, 12, 0), 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty():
		var n: Vector3 = h.normal
		var f := -xf.basis.z
		f = (f - n * f.dot(n)).normalized()
		xf = Transform3D(Basis.looking_at(f, n), h.position + n * 0.04)
	player.place(xf)
	_net_jumped()
	_last_ok = xf


## Viaja a un punto. La llama el menú, que pone delante la pantalla de carga.
func travel(xf: Transform3D) -> void:
	await _go_to(xf)
	ready_to_run = true


func _go_to(xf: Transform3D) -> void:
	foot.home()
	if street: street.clear()
	goals.abort_route()
	if jobs: jobs.clear()
	if police: police.clear()
	ready_to_run = false
	player.freeze = true
	player.global_position = xf.origin
	await world.fill(xf.origin)
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.freeze = false
	_drop(xf)
	fx.clear()
	rig.follow_reset()
	traffic.fill()
	people.fill()
	if street: street.step(true)
	if meets:
		await meets.fetch(xf.origin, _bar("Descargando la quedada"))
		meets.fill()
	_gps_t = 0.0


# --- Carreras urbanas ----------------------------------------------------------------------------------------------------
## Monta la carrera: lleva el coche a la parrilla, trae a los rivales y arranca la sesión. El menú pone la pantalla de carga.
func start_race(rid: String, lv: int, seed_ := 0) -> void:
	await _run_race(StreetData.find(rid), lv, seed_, StreetSession.new())


## Una carrera ilegal, con su apuesta. False si no se ha podido apostar.
func start_outlaw(rid: String, k: int, seed_ := 0) -> bool:
	if online or cfg.trial: return false
	if police == null:
		await Packs.fetch(Police.packs(), 60.0, _bar("Avisando a la gente"))
		if Packs.has("policia"): _make_police(0)
	if session: _clear_race()
	_keep()
	bet = Outlaw.enter(rid, k, int(cfg.uid))
	if bet.is_empty(): return false
	if police == null: bet.cop = ""
	var s := OutlawSession.new()
	s.bet = bet
	s.roam = self
	s.run.connect(_on_run)
	await _run_race(Outlaw.find(rid), Outlaw.STAKES[k][1], seed_, s)
	return true


## Has cruzado la meta, o la carrera se ha acabado sin ti, con la policía detrás: el bote tendrá que esperar
func _on_run(pos: int, time: float) -> void:
	bet.fin = {"pos": pos, "time": time, "field": session.cars.size()}
	(hud as RoamHud).show_message("Ganas, pero no cobras hasta que los pierdas" if pos == 1 else (Loc.f("%dº. Ahora, a perderlos de vista", pos) if pos > 0 else "La carrera se acabó: que no te cojan"), "go" if pos == 1 else "warn")
	_disband.call_deferred()


## La carrera se deshace con la policía encima: cada rival tira por su lado y tú sigues huyendo por las calles
func _disband() -> void:
	if not session is OutlawSession: return
	_bury()
	var s := session as OutlawSession
	_ghosts = {"s": s, "way": track, "props": props, "t": 0.0, "cop": s.stopped.get("cop")}
	s.disband()
	session = null
	props = null
	track = null
	race = {}
	(hud as RoamHud).race_off()
	goals.pause(false)
	traffic.density = float(cfg.traffic)
	traffic.apply_quality()
	_hour0 = -1.0      # se queda de noche: no va a amanecer en mitad de la huida
	_path = PackedVector3Array()
	gps = _path
	turn = {}
	player.slipstream = 0.0
	player.frozen_controls = false


## Los rivales que ya no se ven dejan de existir; al final, el resto de la carrera
func _fade(dt: float) -> void:
	_ghosts.t = float(_ghosts.t) + dt
	var s: OutlawSession = _ghosts.s
	var cam := get_viewport().get_camera_3d()
	for c: Car in s.cars.duplicate():
		var d := c.global_position.distance_to(player.global_position)
		if d < 300.0 and (d < 45.0 or cam.is_position_in_frustum(c.global_position + Vector3.UP)) and float(_ghosts.t) < 45.0: continue
		s.cars.erase(c)
		s.order.erase(c)
		_remove_car(c)
	if s.cars.is_empty() and (float(_ghosts.t) > 45.0 or player.global_position.distance_to(s.road.center(s.road.finish if not s.road.loop else s.road.start_s)) > 260.0): _bury()


func _bury() -> void:
	if _ghosts.is_empty(): return
	for c: Car in _ghosts.s.cars.duplicate(): _remove_car(c)
	people.clear_crowd()
	for q in [_ghosts.s, _ghosts.props, _ghosts.way, _ghosts.cop]:
		if q == null or not is_instance_valid(q): continue
		remove_child(q)
		q.queue_free()
	_ghosts = {}


func _remove_car(c: Car) -> void:
	cars.erase(c)
	fx.remove_car(c)
	traffic.others = traffic.others.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o != c)
	people.others = people.others.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o != c)
	remove_child(c)
	c.queue_free()


## Apunta en la partida cómo está el coche y los kilómetros que aún no se habían apuntado
func _keep() -> void:
	if cfg.trial: return
	Career.store_condition(int(cfg.uid), player, _km - _kept)
	_kept = _km


## La policía te ha cogido
func _nabbed(q: Dictionary) -> void:
	if jobs: jobs.fail("Te han detenido con el encargo a medias")
	if street: street.drop()
	if bet.size():
		_seize(int(q.level), q)
		if not q.seized: q.fine = police.fine(int(q.level))
		bet = {}
	arrested.emit(q)


## Cierra la apuesta con la policía de por medio. El coche se guarda tal como está antes de que se lo lleven.
func _seize(level: int, q: Dictionary) -> void:
	_keep()
	q.merge(Outlaw.nabbed(bet, level), true)


## Los has perdido: si la carrera ya había acabado, se cobra ahora
func _lost_them(q: Dictionary) -> void:
	if bet.is_empty(): return
	q.notes += Outlaw.shaken()
	if session: return      # la carrera sigue
	var f: Dictionary = bet.get("fin", {"pos": 0, "time": 0.0, "field": 5})
	q.merge({"race": Outlaw.find(bet.id).name, "pos": int(f.pos), "put": int(bet.put), "pay": Outlaw.settle(bet, int(f.pos), float(f.time), int(f.field))}, true)
	bet = {}
	shaken.emit(q)


## Abandona la carrera. Con la policía detrás no se acaba nada: sigues huyendo.
func leave_race() -> void:
	if bet.size() and wanted() and session:
		_on_run(0, 0.0)
		return
	end_race()


## Un pique contra alguien de una quedada
func start_duel(o: Dictionary, w: Dictionary) -> void:
	var s := MeetDrag.new()
	s.meet = o
	s.rival = w
	s.prize = Meets.duel_prize(w, player.spec)
	await _run_race(MeetDrag.card(w), MeetDrag.LEVEL, 0, s, [{"id": w.car.id, "look": Look.of_car(w.car), "name": String(w.who), "tune": Meets.tune_of(w.car)}])


## Un reto de carretera a 402 metros
func start_street_drag(f: Dictionary, stake: int) -> void:
	var s := StreetDrag.new()
	s.foe = f
	s.stake = stake
	await _run_race(StreetDrag.card(f), MeetDrag.LEVEL, 0, s, [{"id": f.car, "look": f.look, "name": String(f.who), "tune": f.tune}])


## Arcos, vallas y público de una carrera, sin rivales: el decorado para ver una repetición guardada
func dress_race(q: Array) -> void:
	if q[0] == "drag":
		await start_drag({})
		return
	var out: bool = q[0] == "ilegal"
	var def: Dictionary = (Outlaw.find(q[1]) if out else StreetData.find(q[1])).duplicate(true)
	if def.is_empty(): return
	def.rivals = 0
	def.traffic = 0
	await _run_race(def, 1, 1, OutlawSession.new() if out else StreetSession.new())


## Una pasada en la pista de aceleración. o: {"to": distancia, "k": categoría del torneo o -1, "foe": rival o vacío}
func start_drag(o: Dictionary) -> void:
	var s := DragSession.new()
	var foe: Dictionary = o.get("foe", {})
	var k := int(o.get("k", -1))
	s.to = int(o.get("to", 4))
	s.match_ = k >= 0
	if k >= 0:
		s.index = float(Drag.CLASSES[k][1])
		s.pro = s.index == 0.0
	if not foe.is_empty(): s.plan(float(foe.t))
	drag = o
	var def := StreetData.find("cuarto").duplicate(true)
	def.name = "Pista de aceleración"
	def.night = 0
	def.traffic = 0
	def.rivals = 0 if foe.is_empty() else 1
	var rng := RandomNumberGenerator.new()
	rng.seed = int(foe.get("seed", 1))
	await _run_race(def, 1, 0, s, [] if foe.is_empty() else [{"id": foe.id, "look": _rival_look(rng, 0), "name": foe.name, "tune": foe.tune, "skill": foe.skill}])
	if not foe.is_empty() and s.foe: s.ai[s.foe].skill = float(foe.skill)


## ¿Hay nieve en la calzada como para cambiar de neumáticos?
func snowy() -> bool: return atmo.season == Season.WINTER and (atmo.road_snow > 0.2 or atmo.rain > 0.1)


func _run_race(def: Dictionary, lv: int, seed_: int, s: StreetSession, guests: Array = []) -> void:
	var rid: String = def.id
	if session: _clear_race()
	foot.home()      # antes de parar los retos del mundo: al subir al coche se reanudan
	if street: street.clear()
	_bury()
	set_dest(null)
	race = def
	race_level = lv
	ready_to_run = false
	loading.emit("Cortando las calles", 0.05)
	await get_tree().process_frame
	var d := StreetData.load_race(rid)
	var way := Course.new()
	add_child(way)
	way.lay(d)
	track = way
	goals.pause(true)
	if int(race.night) and _hour0 < 0.0:
		_hour0 = atmo.hour
		atmo.hour = 23.25
	traffic.density = float(cfg.traffic) * float(race.traffic)
	traffic.apply_quality()
	var n := int(race.rivals)
	var slot := 0 if d.kind == "drag" else n      # sales el último: hay que remontar
	await _go_to(d.grid_frame(slot))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ if seed_ != 0 else randi()
	cfg.kind = GridBuilder.Kind.BALANCED
	_used_paints.clear()
	var rivals: Array = guests if guests.size() or n == 0 else await _pick_rivals(Perf.tuned(cfg.vehicle, {} if cfg.trial else Career.tune_of(Career.car(int(cfg.uid)))), n, rng)
	if snowy() and not s is DragSession:      # con la calzada nevada nadie corre con los de verano
		for r in rivals:
			r.tune = (r.tune as Dictionary).duplicate()
			r.tune.compound = "Invierno"
	var ids := rivals.map(func(r: Dictionary) -> String: return r.id)
	await Packs.fetch(Packs.need(ids), 60.0, _bar("Descargando los coches rivales"))
	if not Lite.on(): await Packs.fetch(Packs.need(ids, true), 20.0, _bar("Descargando los coches rivales"))
	cars = []
	var names := RaceSession.NAMES.duplicate()
	GridBuilder._shuffle(names, rng)
	var k := 0
	for i in n + 1:
		loading.emit("Llegan los rivales", 0.86 + 0.11 * i / (n + 1))
		if i == slot:
			cars.append(player)
			continue
		var c := Car.create(rivals[k].id, rivals[k].look if guests.size() else _rival_look(rng, k), false, rivals[k].name if guests.size() else names[k], rivals[k].tune)
		k += 1
		cars.append(c)
		add_child(c)
		c.global_transform = d.grid_frame(i)
		c.collision_mask |= TrafficCar.LAYER
		c.damage_enabled = Settings.data.damage
		c.wear_enabled = false
		fx.add_car(c)
		await get_tree().process_frame
	traffic.others = cars.filter(func(c: Car) -> bool: return c != player)
	traffic.racing = true
	if police: police.off = not s is OutlawSession
	session = s
	player.nos_ok = s is OutlawSession or s is DragSession      # en las carreras legales, el nitro no se abre
	s.official = not cfg.trial
	s.uid = int(cfg.uid)
	s.gap = _gap
	add_child(s)
	s.begin(race, lv, way, atmo, cars.duplicate(), player, world, traffic, rng.randi())      # una copia: los coches de la policía no compiten
	s.finished.connect(_on_finished)
	s.state_changed.connect(_on_state)
	s.lights.connect(func(q: int) -> void: _beep("light_on" if q > 0 else "light_go"))
	props = OutlawProps.new() if s is OutlawSession else (DragProps.new() if s is DragSession else StreetProps.new())
	add_child(props)
	props.setup(s)
	if s is OutlawSession: (props as OutlawProps).invite(self, rng)
	people.crowd(props.crowd_rows())
	_path = d.path()
	if d.loop: _path += d.path()
	_set_lights(atmo.lamps > 0.15 or atmo.rain > 0.3)
	_auto_lights = true
	_tagged = 0
	(hud as RoamHud).race_on(s)
	_last_ok = player.global_transform
	rig.follow_reset()
	loading.emit("Compilando sombreadores", 0.97)
	for i in 3: await get_tree().process_frame
	ready_to_run = true


func _clear_race() -> void:
	if session is DragSession: forfeit()
	(hud as RoamHud).race_off()
	people.clear_crowd()
	for c: Car in session.cars: if c != player: _remove_car(c)
	var cop: Variant = (session as OutlawSession).stopped.get("cop") if session is OutlawSession else null
	for q in [session, props, track, cop]:
		if q == null: continue
		remove_child(q)
		q.queue_free()
	session = null
	props = null
	track = null
	bet = {}
	traffic.racing = wanted()
	player.launch = 0
	player.nos_ok = true
	player.frozen_controls = false
	player.slipstream = 0.0
	player.input = DriverInput.new()
	apply_settings()
	gps = PackedVector3Array()
	turn = {}
	_path = gps


## Dejar a medias una eliminatoria de aceleración es perderla
func forfeit() -> void:
	if session is DragSession and (session as DragSession).abandon(): notices.append(["Eliminatoria abandonada: la gana tu rival", 0])


## Se acabó la carrera, corrida o abandonada: la ciudad vuelve a lo suyo
func end_race() -> void:
	if session == null: return
	_clear_race()
	race = {}
	if police: police.off = false
	goals.pause(false)
	traffic.density = float(cfg.traffic)
	traffic.apply_quality()
	if _hour0 >= 0.0:
		atmo.hour = _hour0
		_hour0 = -1.0
	_set_lights(atmo.lamps > 0.15 or atmo.rain > 0.3)


## Los rivales sobre el minimapa: naranja el que va justo delante
func _race_dots() -> Array:
	var l := police.dots() if police else []
	var me := session.position_of(player)
	for c: Car in session.cars:
		if c != player: l.append([Vector2(c.global_position.x, c.global_position.z), Color(1.0, 0.55, 0.1) if session.position_of(c) == me - 1 else Color(1.0, 0.16, 0.18), ""])
	return l


func set_dest(p: Variant) -> void:
	dest = p
	gps = PackedVector3Array()
	gps_left = 0.0
	turn = {}
	_gps_t = 0.0


func _exit_tree() -> void:
	CarAudio.set_echo(0.0)
	Goals.sandbox(false)
	Weekly.live = -1
	SaveGame.data.stats.time = float(SaveGame.data.stats.time) + _secs
	if player and ready_to_run:
		if police: _quit_chased()
		var p := player.position      # el coche ya ha salido del árbol: la partida está en el origen, así que vale la posición local
		if p.y > 0.5 and not online: Goals.state().pos = [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1), snappedf(player.rotation.y, 0.01)]
		if not cfg.trial:
			_keep()
			notices += Career.drove(_km, player.spec)
	SaveGame.save_game()
	Engine.max_fps = 0
	Settings.apply_window()


## Cierras la partida con la policía detrás: cuenta como si te hubieran cogido
func _quit_chased() -> void:
	if bet.size() and wanted():
		var q := {}
		_seize(police.level(), q)
		if q.seized: notices.append([Loc.f("Te han incautado: %s", q.car), 0])
		else: police.fine(police.level())
	police.give_up(true)


func apply_settings() -> void:
	var d := Settings.data
	player.auto_gears = d.auto_gears
	player.abs_on = d.abs
	player.tc_level = float(d.tc)
	player.esc_on = d.esc
	player.steer_assist = float(d.steer_assist)
	player.damage_enabled = d.damage
	player.wear_enabled = d.wear
	if not is_inside_tree(): return
	_scale = float(Settings.gfx("scale"))
	_ultra()
	Settings.apply_viewport(get_viewport())
	if touch: touch.visible = _touch_on()


func _watch_world(c: Car, cam: Camera3D) -> void:
	world.wet = atmo.wetness
	world.road_snow = atmo.road_snow
	var roof := net.shelter(cam.global_position)
	atmo.shelter = roof
	world.set_night(atmo.lamps)
	world.update_lamps(c.global_position, -cam.global_basis.z)
	world.update(c.global_position + c.linear_velocity * (0.8 if replay.rate > 0.0 else 0.0))


func _physics_process(dt: float) -> void:
	if not ready_to_run or replay.on: return
	if session and session.ai.has(player): pass
	elif pilot and session == null: _autopilot()
	elif held or foot.on:
		_hands_off()
		if blip > 0.0: player.input.throttle = blip      # en punto muerto, para que lo oigan
	else:
		PlayerInput.fill(player.input)
		if session: session.filter_input(player.input)
	if online: _net_step()
	_km += absf(player.speed) * dt / 1000.0
	_secs += dt
	# si el suelo todavía no está cargado, el coche espera
	var hold := not world.solid_at(player.global_position)
	if hold != _held:
		_held = hold
		player.freeze = hold
	if Engine.get_physics_frames() % 12 == 0:
		if touch: touch.nitro = player.nos_ok and player.spec.nos_cv > 0.0
		player.wetness = atmo.wetness * (1.0 - atmo.shelter)
		player.snow_road = atmo.road_snow * (1.0 - atmo.shelter) if not session is DragSession else 0.0
		Chauffeur.snow = atmo.road_snow
		player.ambient_temp = atmo.ambient_temp()
		_watch()
		if Input.get_connected_joypads().size() > 0: _pad_feedback()


## Sigue el mismo tipo de recorrido que los coches del tráfico: frena en las curvas, rodea las glorietas y no embiste a nadie
func _autopilot() -> void:
	if pilot_input.size() == 3:
		player.input.analog_steer = true
		player.input.steer = pilot_input[0]
		player.input.throttle = pilot_input[1]
		player.input.brake = pilot_input[2]
		return
	var p := player.global_position
	if _lead == null or _lead.at(_lead.s).distance_to(p) > 25.0:
		var h: Array = goals.here
		if h.is_empty() or h[0].lanes.is_empty(): return
		if _lead: _lead.free()
		else: tree_exiting.connect(func() -> void: _lead.free())
		_lead = TrafficCar.new()
		_lead.net = net
		_lead.spec = player.spec
		_lead.begin(h[0], 1 if h[0].dir(h[1]).dot(-player.global_basis.z) >= 0.0 else -1, 0, h[1])
	var g := _lead
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([cfg.get("seed", 0), int(g.cum[-1])])
	while g.left() < 150.0 and not g.ended: g.extend(rng)
	while g.left() > 2.0 and g.at(g.s + 1.0).distance_squared_to(p) < g.at(g.s).distance_squared_to(p): g.s += 1.0
	g.trim()
	var l := player.to_local(g.at(minf(g.s + 5.0 + player.speed * 0.45, g.cum[-1])))
	player.input.analog_steer = true
	player.input.steer = clampf(atan2(l.x, -l.z) * 1.6, -1.0, 1.0)
	var want := minf(24.0, g.limit_at(g.s + player.speed * 0.5))
	for c in traffic.cars:      # si alguien va más despacio por su carril, se queda detrás
		var q := player.to_local(c.global_position)
		if absf(q.x) < 2.0 and q.z < 0.0: want = minf(want, c.v + maxf(0.0, -q.z - 9.0) * 0.45)
	player.input.throttle = clampf((want - player.speed) * 0.4, 0.0, 1.0)
	player.input.brake = clampf((player.speed - want - 1.0) * 0.25, 0.0, 1.0)


## Recuerda el último sitio bueno y saca el coche del agua
func _watch() -> void:
	var p := player.global_position
	if session and p.y < -0.4:
		session.reset_to_track(player)
		rig.follow_reset()
		return
	if goals.on_road and not foot.on and player.on_track_wheels == 4 and player.global_basis.y.y > 0.8:
		var e: RoadNet.Edge = goals.here[0]
		if not e.lanes.is_empty(): _last_ok = _lane_pose(e, goals.here[1])
	if p.y < -0.4:
		hud.show_message("¡Al agua!", "warn")
		_drop(_last_ok)
		rig.follow_reset()


func _lane_pose(e: RoadNet.Edge, s: float) -> Transform3D:
	var d := e.dir(s)
	var dir := 1 if d.dot(-player.global_basis.z) >= 0.0 else -1
	s = clampf(s, minf(e.ia + 8.0, e.length * 0.5), maxf(e.length - e.ib - 8.0, e.length * 0.5))
	return Transform3D(Basis.looking_at(e.dir(s) * dir), RoadNet.level(e, e.side(s, float(e.lanes[0]) * dir)))


func _process(dt: float) -> void:
	if not ready_to_run: return
	if replay.on:
		_watching(dt)
		return
	var p := me()
	var cam := rig.cam
	atmo.follow(cam.global_position, player.linear_velocity if not foot.on else foot.body.velocity, rig.is_inside(), p.y)
	world.update(p + player.linear_velocity * 0.8)
	_slow_tick += dt
	if _slow_tick > 0.1:
		_slow_tick = 0.0
		world.wet = atmo.wetness
		world.road_snow = atmo.road_snow
		var roof := net.shelter(cam.global_position)
		if roof != atmo.shelter:
			atmo.shelter = roof
			CarAudio.set_echo(roof)
		world.set_night(atmo.lamps)
		world.update_lamps(p, -cam.global_basis.z)
		if player.visual.cabin_light: player.visual.cabin_light.light_energy = atmo.cabin * player.visual.cabin_gain
		if _auto_lights:
			var want := atmo.lamps > 0.15 or atmo.rain > 0.25 or atmo.fog > 0.004 or roof > 0.0
			for c in cars: if not c is RemoteCar and c.visual.lights_on != (want and not c.asleep): c.visual.set_lights(want and not c.asleep)
		if session:
			track.update_line(player.track_s, maxf(player.speed, 0.0), player.spec.road_k(atmo.wetness, atmo.road_snow), player.pace_profile(track.data), 8.4 * player.spec.mu_long)
			if _few_lights and atmo.lamps > 0.05: _limit_beams(cam.global_position)
		traffic.warn_player()
		people.rain = atmo.rain
		people.others = cars.filter(func(c: Node3D) -> bool: return c != player)
	_place_t -= dt
	if _place_t < 0.0:
		_place_t = 0.4
		place = net.place_name(p)
		limit = roundi(goals.here[0].limit * 3.6) if goals.on_road else 0
	if _ghosts.size(): _fade(dt)
	_guide(dt)
	_dynamic_resolution(dt)
	_follow_mirror(dt)


## Navegador: calcula la ruta, la recorta según avanzas y la rehace si te desvías
func _guide(dt: float) -> void:
	if session:
		_gps_t -= dt
		if _gps_t > 0.0: return
		_gps_t = 0.15
		gps = _path
		_gps_k = int(player.track_s / track.data.step / 4.0)
		_next_turn()
		return
	if goals.route.has("limit"):      # recto hasta la meta
		if gps.size() > 0: gps = PackedVector3Array()
		turn = {}
		return
	if goals.route.size() > 0:
		gps = goals.route.pts
		_gps_k = int(goals.route.k)
	elif dest == null:
		if gps.size() > 0: gps = PackedVector3Array()
		turn = {}
		return
	_gps_t -= dt
	if _gps_t > 0.0: return
	_gps_t = 0.25
	var p := me()
	if goals.route.is_empty():
		if p.distance_to(dest) < 28.0 and jobs and jobs.on() and jobs.target() != null:      # el último tramo, a ojo
			gps = PackedVector3Array()
			turn = {}
			gps_left = 0.0
			if (jobs.target() as Vector3).distance_to(dest) > 60.0: set_dest(jobs.target())
			return
		if p.distance_to(dest) < 28.0:
			hud.show_message("Has llegado a tu destino", "go")
			set_dest(null)
			return
		if gps.is_empty():
			gps = net.trace(net.route(p, dest, -player.global_basis.z if not foot.on else Vector3(-sin(foot.yaw), 0, -cos(foot.yaw))), 10.0)
			_gps_k = 0
			if gps.is_empty():
				hud.show_message("No hay carretera cerca del destino", "warn")
				set_dest(null)
				return
		var bd := INF
		var bk := _gps_k
		for k in range(_gps_k, mini(_gps_k + 25, gps.size())):
			var d := gps[k].distance_squared_to(p)
			if d < bd:
				bd = d
				bk = k
		_gps_k = bk
		if bd > 2500.0:
			gps = PackedVector3Array()
			_gps_t = 0.6
			return
	gps_left = 0.0
	for k in range(_gps_k, gps.size() - 1): gps_left += gps[k].distance_to(gps[k + 1])
	_next_turn()


func _next_turn() -> void:
	turn = {}
	var d := 0.0
	for k in range(_gps_k + 1, mini(_gps_k + 70, gps.size() - 3)):
		d += gps[k].distance_to(gps[k - 1])
		if d > 450.0: return
		for c in net.meta.round:
			if Vector2(net.nodes[c].x - gps[k].x, net.nodes[c].z - gps[k].z).length() < 27.0:
				turn = {"dist": d, "side": 0}
				return
		var a := gps[k] - gps[k - 1]
		var b := gps[k + 2] - gps[k + 1]
		var g := Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))
		if absf(g) > 1.0:
			turn = {"dist": d, "side": 1 if g > 0.0 else -1}
			return


## Los demás jugadores en el mapa
func mate_dots() -> Array:
	if session: return _race_dots()
	var l := police.dots() if police else []
	if jobs: l += jobs.dots()
	if street: l += street.dots()
	for id in mates:
		var c: RemoteCar = mates[id]
		if c.fresh < 6.0: l.append([Vector2(c.spot().x, c.spot().z), Color(0.35, 0.85, 1.0), c.driver_name])
	return l


func gps_ahead() -> PackedVector3Array:
	return gps.slice(_gps_k) if gps.size() > 0 else gps


## Al volante, el claxon: el tráfico se aparta y la gente se vuelve. A pie, un saludo.
func _on_horn() -> void:
	if stopped(): return
	if foot.on:
		foot.wave()
		return
	var n: int = _more.toots
	super()
	if n == int(_more.toots): return
	traffic.hear(player)
	if people: people.hear(player.global_position, -player.global_basis.z)


func _on_camera() -> void:
	if stopped(): return
	if foot.on:
		foot.next_view()
		return
	rig.next()
	hud.show_message(CameraRig.NAMES[rig.mode], "info")


func _on_reset() -> void:
	if stopped(): return
	if foot.on:
		hud.show_message(("Tu moto te espera al lado" if player.spec.bike else "Tu coche te espera al lado") if foot.bring_car() else "Aquí no llega: acércate a una calle", "info")
		return
	if absf(player.speed) > 14.0:
		hud.show_message("Reduce la velocidad para volver a la carretera", "warn")
		return
	if session:
		if session.state != RaceSession.State.RUNNING: return
		session.reset_to_track(player)
		rig.follow_reset()
		return
	var h := net.locate(player.global_position, 900.0)
	while not h.is_empty() and h[0].lanes.is_empty(): h = []
	_drop(_lane_pose(h[0], h[1]) if not h.is_empty() else _last_ok)
	rig.follow_reset()


## Dónde estás tú: a pie o al volante
func me() -> Vector3: return foot.pos() if foot else player.global_position


func _on_lights() -> void:
	if foot.on:
		if not stopped(): foot.torch()
	else: super()


## Con la policía detrás no se viaja, ni se corre, ni se para a charlar
func wanted() -> bool: return police != null and police.busy()


## Lo que tienes entre manos y no deja hacer otra cosa ("" si nada)
func engaged() -> String:
	return "Te persigue la policía" if wanted() else "Termina antes el encargo" if jobs and jobs.on() else "Termina antes el reto" if street and street.busy() else ""


func flats() -> int: return player.wheels.filter(func(w: WheelState) -> bool: return w.flat).size()


## Precio de dejar el coche como nuevo sin volver al garaje
func repair_price() -> int:
	if cfg.trial or Career.car(int(cfg.uid)).is_empty(): return 0      # sin coche (en el depósito) no hay nada que reparar
	Career.store_condition(int(cfg.uid), player, 0.0)
	return Career.repair_cost(Career.car(int(cfg.uid))) + 120 * flats()


func repair() -> bool:
	if cfg.trial:
		player.fit_new_tyres()
		player.repair()
		return true
	if Career.repair_cost(Career.car(int(cfg.uid))) > 0 and not Career.repair(int(cfg.uid)): return false
	if flats() > 0:
		if not Career.spend_extra(120 * flats(), "Cambio de rueda"): return false
		for w in player.wheels:
			if w.flat: w.wear = minf(w.wear, 0.5)      # la de repuesto, a medio uso
			w.flat = false
		Career.store_condition(int(cfg.uid), player, 0.0)
	player.repair()
	return true
