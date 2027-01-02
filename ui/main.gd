extends Control
## Menús del juego y paso entre menú, carrera, pausa y resultados.
var show3d: Showroom
var stage: Node3D               ## desguace o taller, en lugar del expositor
var game: Game
var layer: Control
var stack: Array = []            ## páginas abiertas: Callable que las reconstruye
var track_ref: TrackData         ## circuito con el que se mide el índice de los coches (siempre el mismo)
var track_info: TrackData        ## circuito elegido
var _loading: Control
var _quitting := false
var _load_lbl: Label
var _load_bar: ProgressBar
var _last_cfg := {}
var _tab := 0
var _editor: TouchControls
var _results: Array = []
const QUICK := [Cups.NORMAL, Cups.ELIM, Cups.CHASE, Cups.TEAM, Cups.LEAD, Cups.CLOCK]      ## tipos de carrera rápida
var dealer := DealerPages.new(self)
var garage := GaragePages.new(self)
var engines := EnginePages.new(self)
var custom := CustomPages.new(self)
var vinyls := VinylPages.new(self)
var times := WorldPages.new(self)
var market := MarketPages.new(self)
var career := CareerPages.new(self)
var circuits := CircuitPages.new(self)
var roam := RoamPages.new(self)
var seasons := SeasonPages.new(self)
var outlaw := OutlawPages.new(self)
var drag := DragPages.new(self)
var net := NetPages.new(self)
var safety := SafetyPages.new(self)
var saves := SavePages.new(self)
var cups := CupPages.new(self)
var yard := YardPages.new(self)
var auction := AuctionPages.new(self)
var shop := ShopPages.new(self)
var business := BusinessPages.new(self)
var _biz_t := 0.0
var controls := ControlPages.new(self)
var rally := RallyPages.new(self)
var sponsors := SponsorPages.new(self)
var team := TeamPages.new(self)
var practice := PracticePages.new(self)
var school := SchoolPages.new(self)
var photo := PhotoPage.new(self)
var replays := ReplayPage.new(self)
var meets := MeetPages.new(self)
var talk := TalkPages.new(self)
var avatar := AvatarPage.new(self)
var jobs := JobPages.new(self)
var pad: PadNav
var _focus := {}                 ## página -> qué botón tenía elegido, para volver a él
var _shown := ""
var _after := Callable()         ## lo que toca al terminar de cargar (la sala puede cerrarse mientras tanto)
var trial_from := ""             ## coche que se está probando desde el concesionario
var _toast: Control
var _save_t := -1.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Kit.theme()
	get_tree().quit_on_go_back = false
	CarAudio.ensure_buses()
	Radio.main = self
	Settings.apply_viewport(get_viewport())
	Settings.changed.connect(_on_settings)
	track_ref = TrackData.load_id(Circuits.HOME)
	track_info = track_ref
	pick_circuit(String(Settings.data.track))
	mouse_filter = MOUSE_FILTER_PASS
	_scale_ui()
	_open_showroom()
	pad = PadNav.new(self)
	add_child(pad)
	go(page_home)
	if not Settings.data.edition_seen and not OS.has_feature("editor") and not "--autoprueba" in OS.get_cmdline_user_args(): go(page_editions)
	var mine := Loc.known(Settings.first_lang())
	if mine != Loc.code: _speak.call_deferred(mine, false)      # en el navegador, si la página no lo ha traído ya
	Net.changed.connect(func() -> void: net.dirty = true)
	Net.open.changed.connect(func() -> void: net.dirty = true)
	Net.started.connect(_net_started)
	Net.ended.connect(func() -> void: _when_loaded(func() -> void: if _online(): leave_game([page_home, net.page_net, net.page_room])))
	Net.closed.connect(_net_closed)
	get_tree().auto_accept_quit = false
	Cloud.free = func() -> bool: return game == null and _loading == null and stage == null and not Net.active()
	Cloud.calm = func() -> bool: return Cloud.free.call() or (game != null and stack.size() > 0 and stack[-1] == page_pause and not game.online)
	times.setup()
	market.setup()
	Cloud.changed.connect(saves.cloud_changed)
	Cloud.pulled.connect(saves.cloud_pulled)
	net.from_link()
	saves.from_link()
	vinyls.from_link()
	if not OS.is_userfs_persistent(): toast.call_deferred("Este navegador no deja guardar: la partida se perderá al cerrar")
	if "--sin3d" in OS.get_cmdline_user_args(): get_viewport().disable_3d = true
	if "--medir" in OS.get_cmdline_user_args(): _measure()
	if "--autoprueba" in OS.get_cmdline_user_args(): _self_test()


## Cambia el circuito elegido (y lo recuerda)
func pick_circuit(id: String) -> void:
	if not Circuits.exists(id): id = Circuits.HOME
	Settings.data.track = id
	if track_info.id != id: track_info = track_ref if id == Circuits.HOME else TrackData.load_id(id)


## Escribe cada 2 s en la consola lo que cuestan la física y el dibujo.
func _measure() -> void:
	var cap := AudioEffectCapture.new()
	if not Settings.is_web(): AudioServer.add_bus_effect(0, cap)
	while true:
		await get_tree().create_timer(2.0, true, false, true).timeout
		print("MEDIDA fps %d · paso de física %.2f ms · proceso %.1f ms · %d dibujos · %d k primitivas · %.0f MB de vídeo" % [
			Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
		var top := 0.0
		var sum := 0.0
		if Settings.is_web(): continue
		var buf := cap.get_buffer(cap.get_frames_available())
		for f in buf:
			top = maxf(top, maxf(absf(f.x), absf(f.y)))
			sum += f.x * f.x
		if buf.size() > 0: print("SONIDO rms %.3f cresta %.2f" % [sqrt(sum / buf.size()), top])


## Comprobación de una compilación ya exportada: corre 25 s de carrera sola y sale con código 0 si todo va bien.
func _self_test() -> void:
	if "red" in OS.get_cmdline_user_args():
		_self_test_net()
		return
	if "mundo" in OS.get_cmdline_user_args():
		await _self_test_world()
		return
	if OS.get_cmdline_user_args().has("motor"):
		await _self_test_engine()
		return
	if "subasta" in OS.get_cmdline_user_args():
		go(auction.page_hall)
		while not stage is AuctionScene: await get_tree().process_frame
		print("AUTOPRUEBA SUBASTA CORRECTA · %s · sala montada, %d lotes" % [OS.get_name(), Auction.lots().size()])
		if not Settings.is_web(): get_tree().quit(0)
		return
	if "repeticion" in OS.get_cmdline_user_args():
		await _self_test_replay()
		return
	if "vinilos" in OS.get_cmdline_user_args():
		await _self_test_vinyl()
		return
	if "negocio" in OS.get_cmdline_user_args():
		await _self_test_business()
		return
	for arg in OS.get_cmdline_user_args(): if arg.begins_with("clase="):
		await _self_test_school(arg.get_slice("=", 1))
		return
	if "golpe" in OS.get_cmdline_user_args():
		await _self_test_crash()
		return
	var cfg := Game.default_config()
	cfg.merge({"mode": RaceSession.Mode.RACE, "laps": 1, "rivals": 3, "difficulty": 2, "weather": 0, "hour": 12.0, "trial": true, "uid": 0}, true)
	for arg in OS.get_cmdline_user_args():      # parrilla y duración para medir: rivales=5 segundos=60
		if arg.begins_with("rivales="): cfg.rivals = int(arg.get_slice("=", 1))
		if arg.begins_with("pista="):
			pick_circuit(arg.get_slice("=", 1))
			cfg.track = track_info.id
		if arg.begins_with("calidad="): Settings.set_quality(int(arg.get_slice("=", 1)))
	for arg in OS.get_cmdline_user_args(): if arg.begins_with("copa="):      # un evento de coche prestado o una prueba de habilidad
		var id := arg.get_slice("=", 1)
		if not Skill.by_id(id).is_empty(): cfg = Skill.config(id)
		else:
			Cups.enter(id, 1)
			cfg = Cups.config(id)
			if Cups.loan(Cups.by_id(id)) == "" and not Cups.fits(Cups.by_id(id), VehicleSpec.peek(cfg.vehicle)):      # la partida de prueba no tiene con qué correrla
				for v in VehicleSpec.list_all(): if Cups.fits(Cups.by_id(id), VehicleSpec.peek(v)):
					_test_ride(cfg, v)
					break
	for arg in OS.get_cmdline_user_args(): if arg.begins_with("coche="): _test_ride(cfg, arg.get_slice("=", 1))
	await start(cfg)
	if game == null:
		print("AUTOPRUEBA sin partida: ha vuelto al menú")
		return
	game.session._give_ai(game.player, 0.9, 0.5, 1.0, 3)
	var secs := 25.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("segundos="): secs = float(arg.get_slice("=", 1))
	while game.session.clock < secs: await get_tree().process_frame
	var ok := game.player.track_s > 0.0 and game.player.speed > 5.0 and game.cars.size() == int(cfg.rivals) + 1
	print("AUTOPRUEBA %s · %s · %s · %s · %.0f km/h · %d FPS" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), game.player.spec.display_name(), RenderingServer.get_video_adapter_name(), game.player.speed * 3.6, Engine.get_frames_per_second()])
	get_tree().quit(0 if ok else 1)


## Con qué se corre la prueba, prestado y con su pintura de serie
func _test_ride(cfg: Dictionary, id: String) -> void:
	if VehicleSpec.exists(id): cfg.merge({"vehicle": id, "look": Look.of({"paint": VehicleSpec.peek(id).default_paint}), "uid": 0, "trial": true}, true)


## Corre un trozo, lo vuelve a ver comparándolo con lo que pasó, lo guarda, lo abre y lo borra
func _self_test_replay() -> void:
	var cfg := Game.default_config()
	cfg.merge({"mode": RaceSession.Mode.RACE, "laps": 1, "rivals": 3, "difficulty": 2, "weather": 0, "hour": 17.0, "trial": true, "uid": 0}, true)
	await start(cfg)
	game.session._give_ai(game.player, 0.9, 0.5, 1.0, 3)
	var seen := []
	while game.session.clock < 21.0:      # la última muestra, a los 20: la cinta tiene que pasar de ahí
		await get_tree().physics_frame
		if game.session.clock > 4.0 * (seen.size() + 1) and seen.size() < 5: seen.append([game.replay.clock + 1.0 / Engine.physics_ticks_per_second, game.cars.map(func(c: Car) -> Vector3: return c.global_position)])
	pause()
	replays.show("todo")
	await get_tree().process_frame
	var r := game.replay
	var off := 0.0
	r.play(false)
	for q in seen:
		r.seek(q[0])
		for i in game.cars.size(): off = maxf(off, game.cars[i].global_position.distance_to(q[1][i]))
	r.seek(r.a + 8.0)
	r.play(true)
	await get_tree().create_timer(4.0).timeout
	var ran := r.t - r.a - 8.0
	r.set_speed(0.25)
	var t0 := r.t
	var ms := Time.get_ticks_msec()
	while Time.get_ticks_msec() - ms < 2000: await get_tree().process_frame
	var slow := (r.t - t0) / 2.0
	r.set_speed(1.0)
	var before := ReplayStore.list().map(func(q: Array) -> String: return q[0])
	replays._keep()
	var made := ReplayStore.list().map(func(q: Array) -> String: return q[0]).filter(func(f: String) -> bool: return not f in before)
	var ok := off < 0.08 and ran > 2.0 and absf(slow - 0.25) < 0.08 and made.size() == 1
	leave_game([page_home, replays.page_list])
	for i in 3: await get_tree().process_frame
	if made.size():
		replays.open_file(made[0])
		var w := 0
		while not replays.up() and w < 60 * 60:
			w += 1
			await get_tree().process_frame
		ok = ok and replays.up() and game.replay._nodes.size() == 4
		ReplayStore.erase(made[0])
	print("AUTOPRUEBA REPETICION %s · %s · a %.1f cm de lo que pasó · cámara lenta x%.2f · %d coches" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), off * 100.0, slow, game.replay._nodes.size() if game else 0])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


## Decora un coche en el editor, lo aplica, comprueba que se ha impreso y sale a pista con él. Solo con la partida vacía.
func _self_test_vinyl() -> void:
	if not Career.garage().is_empty():
		print("AUTOPRUEBA VINILOS: necesita una partida sin empezar")
		return
	SaveGame.hold = true      # nada de esto se guarda
	SaveGame.data.money = 90000
	Career.buy("hoshiro_kanna", 5)
	stack = [page_home, garage.page_garage]
	go(custom.page.bind(int(Career.garage()[0].uid)))
	custom.tab = 1
	vinyls.open()
	vinyls.layers = Vinyl.decode(VinylHouse.code(0))
	var l := Vinyl.layer(Vinyl.TEXT)
	l.t = "AÑO 2026"
	l.f = 1
	vinyls.add(l)
	_rebuild()
	await get_tree().create_timer(3.0).timeout
	var live: bool = show3d.visual.paint_mat.has_meta("live")
	while stack[-1] == vinyls.page: back()
	var ok := live and Career.apply_look(custom.uid, custom.draft)
	_rebuild()
	var ms := Time.get_ticks_msec()
	while VinylPress.pending() and Time.get_ticks_msec() - ms < 15000: await get_tree().process_frame
	for i in 5: await get_tree().process_frame
	var ink := 0
	var t: Variant = show3d.visual.paint_mat.get_shader_parameter("art")
	if t is ImageTexture:
		var im: Image = (t as ImageTexture).get_image()
		for y in range(0, im.get_height(), 8): for x in range(0, im.get_width(), 8): if im.get_pixel(x, y).a > 0.5: ink += 1
		ink = ink * 6400 / (im.get_width() * im.get_height())
	ok = ok and (ink > 3 and ink < 60 or DisplayServer.get_name() == "headless")
	Career.select(custom.uid)
	var cfg := Game.default_config()
	cfg.merge({"mode": RaceSession.Mode.RACE, "laps": 1, "rivals": 2, "weather": 0, "hour": 12.0}, true)
	await start(cfg)
	game.session._give_ai(game.player, 0.8, 0.5, 1.0, 3)
	while game.session.clock < 6.0: await get_tree().process_frame
	ok = ok and String(game.player.visual.look.art) == Look.of_car(Career.garage()[0]).art and Vinyl.count(game.player.visual.look.art) == 8
	print("AUTOPRUEBA VINILOS %s · %s · %d capas · %d %% de la lámina pintada" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), Vinyl.count(game.player.visual.look.art), ink])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


## Un encargo entero en el taller: abrir, aceptar, que lo arregle un mecánico y entregarlo. Solo con la partida vacía.
func _self_test_business() -> void:
	if not Career.garage().is_empty() or Scrap.projects().size():
		print("AUTOPRUEBA NEGOCIO: necesita una partida sin empezar")
		return
	SaveGame.hold = true      # nada de esto se guarda
	SaveGame.data.money = 60000
	go(business.page_desk)
	while not stage is ShopScene: await get_tree().process_frame
	var ok := Business.grow() and Business.hire(0)
	var i := 0
	while Business.cannot_take(i) != "": i += 1
	var u := Business.take(i)
	stack = [page_home, business.page_desk, shop.page_shop]
	_rebuild()
	while stack[-1].get_method() != "page_order": await get_tree().process_frame
	var p := Scrap.project(u)
	await get_tree().create_timer(4.0).timeout
	Business.assign(Business.staff()[0], p)
	_rebuild()
	for k in 200:
		if Business.left(p).is_empty(): break
		Scrap.clock_offset += 40
		await get_tree().create_timer(1.1).timeout
	await get_tree().create_timer(3.0).timeout
	business._deliver()
	var b := business.bill
	ok = ok and not b.is_empty() and stack[-1].get_method() == "page_bill" and int(b.stars) >= 4
	print("AUTOPRUEBA NEGOCIO %s · %s · %s · %d estrellas · gana %s" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), b.get("car", "-"), int(b.get("stars", 0)), Career.fmt(int(b.get("net", 0)))])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


## Dos copias en red: una con «sala» crea la sala y escribe su código; la otra entra por el enlace ?sala=CÓDIGO.
func _self_test_net() -> void:
	var o := {"gente": 2, "segundos": 15, "carrera": 0, "calidad": 0}
	for arg in OS.get_cmdline_user_args():
		var q := arg.split("=")
		if q.size() == 2 and o.has(q[0]): o[q[0]] = int(q[1])
	Settings.set_quality(o.calidad)
	Settings.data.net_name = "Ana" if stack[-1] == page_home else "Bea"
	Net.closed.connect(func(w: String) -> void: print("SALA cerrada «%s»" % w))
	var host: bool = stack[-1] == page_home
	if host:
		Net.create()
		while not Net.active(): await get_tree().process_frame
		print("SALA %s abierta" % Net.code)
		while Net.players.size() < o.gente: await get_tree().process_frame
		await get_tree().create_timer(4.0).timeout
		for kv in [["mode", o.carrera], ["track", "puerto"], ["laps", 1], ["start", 4]]: Net.set_room(kv[0], kv[1])
		Net.start_game()
	else:
		Net.leave()
		net.from_link()
	while game == null or not game.ready_to_run or not Net.in_game(Net.me): await get_tree().process_frame
	print("SALA %s: partida cargada, %d en la sala" % [Net.code, Net.players.size()])
	while game.mates.size() < o.gente - 1: await get_tree().process_frame
	var mate: RemoteCar = game.mates.values()[0]
	if game is Roam: (game as Roam).pilot = true
	else:
		while game.session.state != RaceSession.State.RUNNING: await get_tree().process_frame
		game.session._give_ai(game.player, 0.9, 0.5, 1.0, 3)
	while is_instance_valid(mate) and mate.fresh > 90.0: await get_tree().process_frame      # hasta su primer dato no hay nada que medir
	var t: float = game._secs
	var a := mate.global_position
	var far := 0.0
	var worst := 0.0
	while game and game._secs - t < o.segundos:
		await get_tree().process_frame
		if not is_instance_valid(mate): break
		far = maxf(far, a.distance_to(mate.global_position))
		worst = maxf(worst, mate.fresh)
	var ok := far > 15.0 and worst < 3.0
	print("AUTOPRUEBA EN RED %s · %s ve a %s moverse %.0f m · peor silencio %.2f s · %d ms · %d FPS · %.0f kB enviados" % ["CORRECTA" if ok else "FALLIDA", Settings.data.net_name, mate.driver_name if is_instance_valid(mate) else "nadie", far, worst, Net.players[Net.me].ping if Net.active() else 0, Engine.get_frames_per_second(), Net.sent / 1000.0])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


## Cambio de motor de principio a fin: verlo, oírlo, montarlo y correr con él. Solo con la partida vacía, para no tocar la de nadie.
func _self_test_engine() -> void:
	if not Career.garage().is_empty():
		print("AUTOPRUEBA MOTOR: hace falta una partida vacía")
		return
	var id := "hoshiro_sori"
	var e := "v8_62"
	var secs := 15.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("coche="): id = arg.get_slice("=", 1)
		if arg.begins_with("cual="): e = arg.get_slice("=", 1)
		if arg.begins_with("segundos="): secs = float(arg.get_slice("=", 1))
		if arg.begins_with("calidad="): Settings.set_quality(int(arg.get_slice("=", 1)))
	SaveGame.data.money = 2000000
	Career.buy(id, 5)
	garage.tab = 5
	stack = [page_home, garage.page_garage, garage.page_workshop.bind(1)]
	_rebuild()
	while HoodKit.on(show3d.visual) == null: await get_tree().process_frame
	print("AUTOPRUEBA MOTOR · capó levantado · caben %d" % Engines.list_for(id).size())
	await get_tree().create_timer(4.0).timeout
	engines.in_car = false
	go(engines.page_engine.bind(1, e, -1))
	while show3d.stand == null: await get_tree().process_frame
	print("AUTOPRUEBA MOTOR · %s en el soporte" % Engines.name_of(e))
	engines.hear(e)
	var top := 0.0
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 20000:
		await get_tree().process_frame
		for q in get_children(): if q is EngineDemo and not q.is_queued_for_deletion(): top = maxf(top, q._rpm)
		if top > float(Engines.of(e).redline) * 0.95: break
	print("AUTOPRUEBA MOTOR · ha sonado hasta %d rpm" % top)
	engines._mount(1, e, -1)
	await get_tree().create_timer(4.0).timeout
	var cfg := Game.default_config()
	cfg.merge({"mode": RaceSession.Mode.RACE, "laps": 1, "rivals": 3, "difficulty": 2, "weather": 0, "hour": 12.0}, true)
	await start(cfg)
	if game == null:
		print("AUTOPRUEBA sin partida: ha vuelto al menú")
		return
	game.session._give_ai(game.player, 0.9, 0.5, 1.0, 3)
	while game.session.clock < secs: await get_tree().process_frame
	var p := game.player
	var ok := p.spec.swapped == e and p.spec.sound_bank == String(Engines.of(e).bank) and p.speed > 5.0 and top > 3000.0
	print("AUTOPRUEBA MOTOR %s · %s · %s con %s, %d CV · %.0f km/h · %d FPS" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), p.spec.id, Engines.name_of(p.spec.swapped), roundi(p.spec.peak_power().x), p.speed * 3.6, Engine.get_frames_per_second()])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


## Una clase entera de la autoescuela, conducida por la instructora
func _self_test_school(id: String) -> void:
	await start(School.config(id, true))
	var le := game.skill as Lesson
	var t := 0.0
	while le.state != Lesson.DONE and t < 90.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	var ok := le.state == Lesson.DONE and le.spoken.size() > 2 and le.spoken.all(func(k: String) -> bool: return ResourceLoader.exists(Lesson.VOICE % k))
	print("AUTOPRUEBA CLASE %s · %s · %s en %.0f s, %d frases dichas" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), id, t, le.spoken.size()])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


## Un alcance por detrás: los dos coches tienen que quedar marcados
func _self_test_crash() -> void:
	var cfg := Game.default_config()
	cfg.merge({"mode": RaceSession.Mode.RACE, "laps": 1, "rivals": 1, "difficulty": 2, "weather": 0, "hour": 12.0, "trial": true, "uid": 0}, true)
	await start(cfg)
	while game.session.state != RaceSession.State.RUNNING: await get_tree().process_frame
	var a := game.player
	var b: Car = game.cars[1] if game.cars[0] == a else game.cars[0]
	var f := -a.global_basis.z
	b.global_transform = Transform3D(a.global_basis, a.global_position + f * 11.0)
	b.linear_velocity = Vector3.ZERO
	a.linear_velocity = f * 19.0
	var t := 0.0
	while t < 2.5:
		await get_tree().process_frame
		t += get_process_delta_time()
	var ok := a.hits().size() > 0 and b.hits().size() > 0
	print("AUTOPRUEBA GOLPE %s · %s · %d marcas en el tuyo y %d en el otro" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), a.hits().size(), b.hits().size()])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


## A pie: bajarse, andar y destapar un coche olvidado
func _self_test_walk(g: Roam) -> void:
	var f: Dictionary = g.street.finds[0]
	var dir := Vector3(cos(f.yaw), 0, -sin(f.yaw))
	await g.travel(Transform3D(Basis.looking_at(Vector3.RIGHT), f.pos + dir * 7.0 + Vector3(0, 0.6, 0)))
	var nap := func(s: float) -> void:
		while s > 0.0:
			await get_tree().process_frame
			s -= get_process_delta_time()
	await nap.call(1.0)
	g.player.linear_velocity = Vector3.ZERO
	await get_tree().physics_frame
	g.foot.toggle()
	await nap.call(2.0)
	var from := g.foot.pos()
	var off := from - g.player.global_position      # alejándose del coche
	g.foot.pilot = {"want": Vector2(off.x, off.z).normalized(), "fast": false}
	await nap.call(1.5)
	g.foot.pilot = {}
	var way := from.distance_to(g.foot.pos())
	var t := 0.0
	while f.node == null and t < 30.0:
		await nap.call(0.2)
		t += 0.2
	var car := f.node != null and (f.lot.parts as Dictionary).size() > 30
	if car: g.street.uncover(f)
	await nap.call(2.0)
	var ok: bool = car and g.foot.on and way > 0.8 and not f.node.cloth.visible
	print("AUTOPRUEBA A PIE %s · %s · %.1f m andados · bajo la lona, %s con %d piezas" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), way, VehicleSpec.peek(f.lot.id).display_name() if f.has("lot") else "nada", (f.lot.parts as Dictionary).size() if f.has("lot") else 0])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


func _self_test_world() -> void:
	var cfg := Roam.default_roam()
	cfg.merge({"trial": true, "uid": 0, "start": 4, "hour": 12.0, "hour_speed": 0.0, "weather": 0, "seed": 3}, true)
	var secs := 20.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("calidad="): Settings.set_quality(int(arg.get_slice("=", 1)))
		if arg.begins_with("segundos="): secs = float(arg.get_slice("=", 1))
		if arg.begins_with("inicio="): cfg.start = int(arg.get_slice("=", 1))
		if arg.begins_with("semilla="): cfg.seed = int(arg.get_slice("=", 1))
		if arg == "policia": cfg.police = 2
		if arg.begins_with("coche="): _test_ride(cfg, arg.get_slice("=", 1))
		if arg.begins_with("ilegal="):
			if Career.garage().size() > 0:      # apuesta dinero de verdad: solo con una partida sin estrenar
				print("AUTOPRUEBA ILEGAL: hace falta una partida vacía")
				if not Settings.is_web(): get_tree().quit(1)
				return
			SaveGame.data.money = 300000
			cfg.merge({"vehicle": "kessin_340c", "uid": Career.buy("kessin_340c", 5), "trial": false}, true)
			Outlaw.rig = {"cop": "me", "at": 0.05, "seize": 1.0}
	await start(cfg)
	if game == null:
		print("AUTOPRUEBA sin partida: ha vuelto al menú")
		return
	var g := game as Roam
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("carrera="):
			await _self_test_street(g, arg.get_slice("=", 1), secs)
			return
		if arg.begins_with("pasada="):
			await _self_test_drag(g, int(arg.get_slice("=", 1)))
			return
		if arg.begins_with("ilegal="):
			await _self_test_outlaw(g, arg.get_slice("=", 1), secs)
			return
	if "pie" in OS.get_cmdline_user_args():
		await _self_test_walk(g)
		return
	if "quedada" in OS.get_cmdline_user_args():
		var o: Dictionary = g.meets.open[0]
		await g.travel(g.meets.gate(o))
		var w := 0.0
		while not (g.meets.live.has(o.key) and g.meets.live[o.key].built) and w < 60.0:
			await get_tree().process_frame
			w += get_process_delta_time()
		var there: bool = g.meets.live.has(o.key) and g.meets.live[o.key].built
		print("AUTOPRUEBA QUEDADA %s · %s · %s · %d coches y %d personas" % ["CORRECTA" if there else "FALLIDA", OS.get_name(), Meets.title(o), g.meets.live[o.key].cars.size() if there else 0, g.people.folk.filter(func(x: People.Person) -> bool: return x.tag == 2).size()])
		if not Settings.is_web(): get_tree().quit(0 if there else 1)
		return
	g.pilot = true
	if "policia" in OS.get_cmdline_user_args():
		g.police.hunt(2.2, "Autoprueba")
		while g._secs < secs and g.police.units.size() < 2: await get_tree().process_frame
		print("AUTOPRUEBA POLICÍA %s · %s · %d patrullas detrás" % ["CORRECTA" if g.police.units.size() > 0 else "FALLIDA", OS.get_name(), g.police.units.size()])
		if not Settings.is_web(): get_tree().quit(0 if g.police.units.size() > 0 else 1)
		return
	var km := g._km
	var n := 0
	var sum := 0.0
	var talk: bool = "traza" in OS.get_cmdline_user_args()      # cuenta segundo a segundo qué hace el coche
	var last := -1
	while g._secs < secs:
		await get_tree().process_frame
		n += 1
		sum += Engine.get_frames_per_second()
		if talk and int(g._secs) != last:
			last = int(g._secs)
			var c := g.player
			var near := 1e9
			for t in g.traffic.cars: near = minf(near, t.global_position.distance_to(c.global_position))
			print("TRAZA %2d s · %s · %.1f km/h · arriba %.2f · suelo %d · marcha %d · gas %.2f freno %.2f giro %.2f · carril %s · coche más cerca %.1f m" % [last, c.global_position.snapped(Vector3.ONE * 0.1), c.speed * 3.6, c.global_basis.y.y, c.on_track_wheels, c.gear, c.input.throttle, c.input.brake, c.input.steer, "sí" if not g.goals.here.is_empty() else "NO", near])
	var ok := g._km - km > secs * 0.008 and g.traffic.cars.size() > 3 and g.world.solid_at(g.player.global_position)
	print("AUTOPRUEBA MUNDO %s · %s · %.0f m · %d coches · %s · %d FPS de media · %d dibujos" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), (g._km - km) * 1000.0, g.traffic.cars.size(), g.place, sum / maxf(1, n), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


## Pasada en la pista de aceleración: pasada=<2, 4 o 5>. Suelta un poco después del verde
func _self_test_drag(g: Roam, to: int) -> void:
	await drag.race({"to": to})
	var s := g.session as DragSession
	while s.state != RaceSession.State.FINISHED and s.clock < 90.0:
		await get_tree().process_frame
		if s.step == DragSession.Step.BURN or (s.step >= DragSession.Step.TREE and s.green): Input.action_press("gas")
		else: Input.action_release("gas")
		if s.finish_order.has(g.player):      # tras la meta, a frenar
			Input.action_release("gas")
			Input.action_press("freno")
	Input.action_release("gas")
	Input.action_release("freno")
	var me: Dictionary = s.slips[g.player]
	var ok: bool = me.t.size() > to and not me.foul
	print("AUTOPRUEBA PASADA %s · %s · %s" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), Loc.f("%.3f s a %d km/h, reacción %.3f", [me.t[to], roundi(me.v[to]), me.rt]) if ok else str(me)])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


## Carrera de calle: carrera=<id>, con la IA al volante del coche del jugador
func _self_test_street(g: Roam, rid: String, secs: float) -> void:
	await street_race(rid, 0)
	var s := g.session as StreetSession
	s._give_ai(g.player, 0.95, 0.6, 0.9, 3)
	if s.road.kind == "drag": s.ai[g.player].home_bias = s.road.lane_of(s.cars.find(g.player))
	var done := []
	s.finished.connect(func(r: Array) -> void: done.append_array(r))
	var n := 0
	var sum := 0.0
	while done.is_empty() and s.clock < secs:
		await get_tree().process_frame
		n += 1
		sum += Engine.get_frames_per_second()
	var lt: StreetTimer = s.timers[g.player]
	var ok := s.finish_order.has(g.player) or lt.progress > secs * 8.0 and not lt.missed
	print("AUTOPRUEBA CALLE %s · %s · %s · %d coches · %.0f m · %d controles · %s · %d FPS de media" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), s.def.name, g.cars.size(), lt.progress, lt.next, "terminada" if not done.is_empty() else "en marcha", sum / maxf(1, n)])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


## Carrera ilegal: ilegal=<id>, con la policía viniendo a por ti; al acabar el tiempo te entregas y el coche va al depósito
func _self_test_outlaw(g: Roam, rid: String, secs: float) -> void:
	await outlaw_race(rid, 0)
	var s := g.session as OutlawSession
	if s == null:
		print("AUTOPRUEBA ILEGAL FALLIDA: no se ha podido apostar")
		return
	s._give_ai(g.player, 0.95, 0.6, 0.9, 3)
	var most := 0
	var n := 0
	var sum := 0.0
	while g.session and s.clock < secs:
		await get_tree().process_frame
		n += 1
		sum += Engine.get_frames_per_second()
		if g.police: most = maxi(most, g.police.units.size())
	var hunted := g.wanted()
	var km: float = s.timers[g.player].progress
	if hunted: g.police.give_up()
	for i in 5: await get_tree().process_frame
	var ok := hunted and most > 0 and Outlaw.held().size() == 1 and stack.size() > 0
	print("AUTOPRUEBA ILEGAL %s · %s · %s · %.0f m · %d patrullas · coche en el depósito: %d · %d FPS de media" % ["CORRECTA" if ok else "FALLIDA", OS.get_name(), s.def.name, km, most, Outlaw.held().size(), sum / maxi(1, n)])
	if not Settings.is_web(): get_tree().quit(0 if ok else 1)


func _scale_ui() -> void:
	get_window().content_scale_factor = (1.25 if game else 1.45) if Kit.big() else 1.0


func _on_settings() -> void:
	if game == null:
		Settings.apply_viewport(get_viewport())
	Settings.apply_audio()


## Cambia el expositor por el desguace o el taller. Devuelve false mientras se descarga (solo en el navegador).
func open_stage(kind: String) -> bool:
	var pk := "subasta" if kind == "auction" else "taller"
	if not Packs.has(pk):
		Packs.ask(pk)
		if not Packs.arrived.is_connected(_stage_ready): Packs.arrived.connect(_stage_ready)
		return false
	if stage and stage.get_meta("kind") == kind: return true
	_close_stage()
	if show3d:
		show3d.queue_free()
		show3d = null
	stage = YardScene.new() if kind == "yard" else (AuctionScene.new() if kind == "auction" else ShopScene.new())
	stage.set_meta("kind", kind)
	add_child(stage)
	move_child(stage, 0)
	if kind == "shop": shop.hook(stage)
	return true


func _stage_ready(k: String) -> void:
	if k in ["taller", "subasta"] and stack.size(): _rebuild()


func _close_stage() -> void:
	if stage == null: return
	var old := stage
	stage = null
	old.hide()
	if old is ShopScene and old.busy:      # hay una animación a medias: se le deja terminar de golpe
		old._skip = true
		while old.busy: await get_tree().process_frame
	old.queue_free()


func _open_showroom() -> void:
	if show3d: return
	show3d = Showroom.new()
	add_child(show3d)
	CarAudio.set_inside(false)


# --- Navegación -------------------------------------------------------------------------------
func go(p: Callable) -> void:
	stack.append(p)
	_focus.erase(_page_key())
	_rebuild()


func back() -> void:
	if stack.size() <= 1: return
	if vinyls.up() and vinyls.leaving():
		vinyls.leave()
		return
	if photo.direct and stack[-1] == photo.page:      # se entró conduciendo, con la tecla: se vuelve a conducir
		photo.close()
		resume()
		return
	if game and game.replay and game.replay.alone and stack[-1] == replays.page:      # era una guardada: se vuelve a la lista
		leave_game([page_home, replays.page_list])
		return
	_flush()
	stack.pop_back()
	_rebuild()


func _page_key() -> String:
	return "" if stack.is_empty() else "%d:%s" % [stack.size(), stack[-1].get_method()]


## Todo lo que se puede elegir en la página, en el orden en que se lee
func focusables(n: Node, l: Array[Control] = []) -> Array[Control]:
	for c in n.get_children():
		if c is Control and c.focus_mode == FOCUS_ALL and c.is_visible_in_tree() and not c.has_meta("skip") and not (c is BaseButton and c.disabled): l.append(c)
		focusables(c, l)
	return l


func _remember() -> void:
	var o := get_viewport().gui_get_focus_owner()
	if o == null or _shown == "" or not layer.is_ancestor_of(o): return
	_focus[_shown] = [focusables(layer).find(o), o.text if o is Button else ""]


## Deja elegido lo mismo que antes de rehacer la página o de pasar a otra; si es nueva, lo primero
func focus_page() -> void:
	if layer == null: return
	var l := focusables(layer)
	if l.is_empty(): return
	var was: Array = _focus.get(_shown, [])
	var to: Control = l[0]
	if was.size():
		to = l[clampi(int(was[0]), 0, l.size() - 1)]
		if was[1] != "" and not (to is Button and to.text == was[1]):
			for c in l: if c is Button and c.text == was[1]: to = c
	to.grab_focus()


func _rebuild() -> void:
	if layer:
		_remember()
		remove_child(layer)
		layer.queue_free()
	layer = Control.new()
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(layer)
	if game and game.ui: game.ui.visible = stack.is_empty()      # con un menú abierto no se ven ni el HUD ni los mandos táctiles
	if stack.is_empty(): return
	if game == null:
		if not stack[-1].get_object() is WorkPages:
			_close_stage()
			_open_showroom()
		_top_bar()
	_shown = _page_key()
	stack[-1].call()
	if Kit.big(): _compact_feet()
	if not Kit.big() or PlayerInput.last_device == "mando": focus_page.call_deferred()


## Nivel y saldo, siempre a la vista en los menús
func _top_bar() -> void:
	var h := HBoxContainer.new()
	h.set_anchors_preset(PRESET_TOP_RIGHT)
	h.grow_horizontal = GROW_DIRECTION_BEGIN
	h.offset_right = -margin() - _safe()
	h.offset_left = h.offset_right
	h.offset_top = margin() * 0.5
	h.add_theme_constant_override("separation", 26)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	layer.add_child(h)
	if stack[-1].get_object() is WorkPages:      # el desguace y el taller son claros: el saldo lleva fondo para leerse
		var bg := Panel.new()
		bg.add_theme_stylebox_override("panel", Kit.box(Color(0.045, 0.05, 0.06, 0.82), 8))
		bg.show_behind_parent = true
		bg.mouse_filter = MOUSE_FILTER_IGNORE
		h.draw.connect(func() -> void:
			bg.position = h.global_position - Vector2(18, 4)
			bg.size = h.size + Vector2(36, 8))
		layer.add_child(bg)
		layer.move_child(bg, 0)
	var b := CareerPages.level_bar()
	b.custom_minimum_size.x = 250
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(b)
	var l := Kit.label(Career.fmt(Career.money()), 32, Kit.TXT, "Black")
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(l)


## Aviso breve en la parte alta de la pantalla
func toast(t: String) -> void:
	if is_instance_valid(_toast): _toast.queue_free()
	var p := PanelContainer.new()
	_toast = p
	p.add_theme_stylebox_override("panel", Kit.box(Color(0.05, 0.16, 0.10, 0.96), 8, Color(Kit.OK, 0.7), 18))
	p.add_child(Kit.label(t, 26, Kit.TXT, "Bold"))
	p.set_anchors_preset(PRESET_CENTER_TOP)
	p.grow_horizontal = GROW_DIRECTION_BOTH
	p.offset_top = 18
	p.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


## Los deslizadores del taller cambian muchas veces por segundo: se guarda al soltarlos
func save_soon() -> void:
	_save_t = 0.8


func _flush() -> void:
	if _save_t < 0.0: return
	_save_t = -1.0
	SaveGame.save_game()


## El negocio sigue mientras se está en los menús: plazos, mecánicos y lo que hayan hecho durante una carrera
func _business(dt: float) -> void:
	if not Business.open_(): return
	_biz_t += dt
	if _biz_t < 1.0: return
	Business.tick(_biz_t)
	_biz_t = 0.0
	if game or _loading or not Packs.has("taller"): return
	Business.hands = int(Scrap.data().sel) if stack.size() and stack[-1].get_method() in ["page_work", "page_bulk"] else 0
	for t in Business.work(): toast(t)
	if stage is ShopScene and not stage.p.is_empty() and Business.touched.has(int(stage.p.get("uid", 0))) and not stage.busy:
		for z in Business.touched[int(stage.p.uid)]: stage.wreck.fill(z, 15)
		stage.refresh()
		business.crew()
	Business.touched.clear()


func _process(dt: float) -> void:
	net.tick(dt)
	saves.tick()
	team.tick()
	photo.tick(dt)
	replays.tick(dt)
	meets.tick(dt)
	talk.tick()
	avatar.tick()
	roam.tick()
	vinyls.tick(dt)
	times.tick()
	market.tick()
	drag.tick(dt)
	_business(dt)
	if game == null and stack.size() and stack[-1].get_object() is WorkPages: stack[-1].get_object().tick(dt)
	if _save_t < 0.0: return
	_save_t -= dt
	if _save_t < 0.0:
		_save_t = 0.0
		_flush()


## Pellizco con dos dedos: se convierte en el gesto de ampliar, y mientras dura no se gira la vista ni se toca nada
var _fingers := {}
func _pinch(ev: InputEvent) -> InputEvent:
	if ev is InputEventScreenTouch:
		if ev.pressed: _fingers[ev.index] = ev.position
		else: _fingers.erase(ev.index)
		if _fingers.size() == 2 and stage: stage.set("_moved", 99.0)
	elif ev is InputEventScreenDrag and _fingers.has(ev.index):
		var g: InputEventMagnifyGesture = null
		if _fingers.size() == 2:
			var o: Vector2
			for k in _fingers: if k != ev.index: o = _fingers[k]
			g = InputEventMagnifyGesture.new()
			g.factor = maxf(ev.position.distance_to(o), 1.0) / maxf((_fingers[ev.index] as Vector2).distance_to(o), 1.0)
			g.position = (ev.position + o) * 0.5
		_fingers[ev.index] = ev.position
		if g: return g
	elif ev is InputEventMouseMotion and _fingers.size() > 1: return null
	return ev


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") and not (game and stack.is_empty()):
		if _at_root(): resume()
		elif stage is ShopScene and stage.job.has("key"): shop.stop_job()
		else: back()
		get_viewport().set_input_as_handled()
	if vinyls.input(ev): return
	if game == null: ev = _pinch(ev)
	if ev == null: return
	if stage and game == null: stage.input(ev)
	elif show3d and game == null:
		if ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT: show3d.rotate_by(ev.relative)
		elif ev is InputEventMouseButton and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_WHEEL_UP: show3d.zoom(0.94)
			elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: show3d.zoom(1.06)
		elif ev is InputEventMagnifyGesture: show3d.zoom(1.0 / ev.factor)


func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_GO_BACK_REQUEST:
		if game and stack.is_empty(): pause()
		elif _at_root(): resume()
		elif stack.size() > 1: back()
		elif game == null: quit()
	elif w == NOTIFICATION_APPLICATION_PAUSED or (w == NOTIFICATION_WM_WINDOW_FOCUS_OUT and not "--ventana" in OS.get_cmdline_user_args()):
		if game and game.ready_to_run and stack.is_empty() and not game.online: pause()
	elif w == NOTIFICATION_WM_CLOSE_REQUEST: quit()


## Guarda y sale. Con cuenta en la nube, antes sube lo que falte.
func quit() -> void:
	if _quitting: return
	_quitting = true
	SaveGame.save_game()
	if Cloud.on() and (Cloud.state == Cloud.BUSY or Cloud.pending()):
		toast("Guardando en la nube…")
		await Cloud.flush()
	get_tree().quit()


# --- Armazón de las páginas ---------------------------------------------------------------------
func margin() -> float:
	return 24.0 if Kit.big() else 40.0


func view3d() -> Node3D:
	return stage if stage else show3d


## Ficha en la parte baja, a la derecha de un panel izquierdo de ancho w
func _strip(w: float, h: float) -> VBoxContainer:
	var p := PanelContainer.new()
	var mg := margin()
	var x := w + 2.0 * mg + _safe()
	var room := size.x - x - mg - _safe()
	p.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	p.offset_right = -mg - _safe()
	p.offset_left = p.offset_right - minf(room, 860.0)
	p.offset_bottom = -mg
	p.offset_top = -mg - 120.0
	p.grow_vertical = GROW_DIRECTION_BEGIN
	layer.add_child(p)
	if view3d(): view3d().frame((w + mg + _safe()) / maxf(size.x, 1.0), h / maxf(size.y, 1.0))
	var v := VBoxContainer.new()
	p.add_child(v)
	return v


## Muestrario de pinturas. tag da el precio que se escribe al lado del nombre; cb recibe el índice elegido.
func swatches(c: Container, cur: int, price: Callable, cb: Callable) -> void:
	var nm := Kit.label("", 24, Kit.TXT, "Bold")
	var g := GridContainer.new()
	g.columns = 6 if Kit.big() else 5
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	c.add_child(g)
	c.add_child(nm)
	var tag := func(i: int) -> void: nm.text = Loc.f("%s  ·  %s", [CarVisual.PAINTS[i][0], price.call(i)])
	tag.call(cur)
	var bs: Array[Button] = []
	for i in CarVisual.PAINTS.size():
		var b := Button.new()
		bs.append(b)
		b.custom_minimum_size = Vector2(80, 60) if Kit.big() else Vector2(94, 74)
		b.tooltip_text = CarVisual.PAINTS[i][0]
		var col: Color = (CarVisual.PAINTS[i][1] as Color).linear_to_srgb()
		b.pressed.connect(func() -> void:
			Kit.sound("ui_ok")
			tag.call(i)
			for k in bs.size(): bs[k].add_theme_stylebox_override("normal", Kit.box((CarVisual.PAINTS[k][1] as Color).linear_to_srgb(), 8, Color.WHITE if k == i else Color(1, 1, 1, 0.12)))
			cb.call(i))
		b.add_theme_stylebox_override("normal", Kit.box(col, 8, Color.WHITE if i == cur else Color(1, 1, 1, 0.12)))
		b.add_theme_stylebox_override("hover", Kit.box(col.lightened(0.15), 8, Color(1, 1, 1, 0.6)))
		b.add_theme_stylebox_override("pressed", Kit.box(col.darkened(0.2), 8, Color.WHITE))
		b.add_theme_stylebox_override("focus", Kit.box(Color(0, 0, 0, 0), 8, Kit.ACC))
		g.add_child(b)


func _panel(w: float, title: String, sub := "", right := false) -> VBoxContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(PRESET_RIGHT_WIDE if right else PRESET_LEFT_WIDE)
	var m := margin()
	var safe := _safe()
	if right:
		p.offset_left = -w - m - safe
		p.offset_right = -m - safe
	else:
		p.offset_left = m + safe
		p.offset_right = m + w + safe
	var under_bar := game == null and (right or w + 2.0 * m + safe > size.x - 500.0)
	p.offset_top = m * 0.5 + 78.0 if under_bar else m      # deja libre la barra de nivel y saldo
	if Kit.big(): p.add_theme_stylebox_override("panel", Kit.box(Color(0.045, 0.05, 0.06, 0.985), 10, Color(1, 1, 1, 0.12), 26))
	p.offset_bottom = -m
	layer.add_child(p)
	if view3d(): view3d().frame((w + m + safe) / maxf(size.x, 1.0) * (-1.0 if right else 1.0))
	var v := VBoxContainer.new()
	p.add_child(v)
	if Kit.big() and title != "" and sub != "" and sub.length() < 32:      # en el teléfono, título y subtítulo en la misma línea
		var h := HBoxContainer.new()
		v.add_child(h)
		var t := Kit.label(title, 40 if title.length() + sub.length() * 0.55 < w / 21.0 else 29, Kit.TXT, "Black")
		t.clip_text = true
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(t)
		var s := Kit.label(sub, 21, Kit.DIM)
		s.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(s)
		return v
	if title != "": v.add_child(Kit.label(title, 44, Kit.TXT, "Black"))
	if sub != "":
		var s := Kit.label(sub, 21, Kit.DIM)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(s)
	return v


## En el teléfono la altura es lo que falta: los botones del pie de cada panel con lista se reparten en filas
func _compact_feet() -> void:
	for p in layer.get_children():
		if not p is PanelContainer or p.get_child_count() == 0: continue
		var v := p.get_child(0)
		var from := -1
		for i in v.get_child_count():
			if v.get_child(i) is ScrollContainer: from = i
		if from < 0: continue
		var bs: Array[Control] = []
		var rows: Array[Control] = []
		for i in range(from + 1, v.get_child_count()):
			var c := v.get_child(i)
			if c is Button: bs.append(c)
			elif c is HBoxContainer and c.get_child_count() > 0 and c.get_children().all(func(x: Node) -> bool: return x is Button):
				rows.append(c)
				bs.append_array(c.get_children())
		if bs.size() < 2: continue
		var f := HFlowContainer.new()
		f.add_theme_constant_override("h_separation", 12)
		f.add_theme_constant_override("v_separation", 12)
		v.add_child(f)
		for pass_ in 2:
			for b in bs:
				if (b.text == "Volver") != (pass_ == 0): continue
				b.reparent(f, false)
				b.size_flags_horizontal = SIZE_FILL if pass_ == 0 else SIZE_EXPAND_FILL
		for r in rows:
			v.remove_child(r)
			r.queue_free()


## Pie que se rehace al cambiar la selección: en el teléfono es una fila que ya lleva «Volver»; en PC, una columna
func foot(v: Container, cb: Callable) -> BoxContainer:
	var h: BoxContainer = HBoxContainer.new() if Kit.big() else VBoxContainer.new()
	v.add_child(h)
	if Kit.big(): h.add_child(Kit.button("Volver", cb))
	return h


func _safe() -> float:
	if not Settings.is_mobile(): return 0.0
	var sa := DisplayServer.get_display_safe_area()
	var sc := DisplayServer.screen_get_size()
	return maxf(sa.position.x, sc.x - sa.end.x) * get_viewport_rect().size.x / maxf(1.0, sc.x)


func _scroll(v: VBoxContainer) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	s.scroll_deadzone = 14
	v.add_child(s)
	var c := VBoxContainer.new()
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	var mg := MarginContainer.new()
	mg.size_flags_horizontal = SIZE_EXPAND_FILL
	mg.add_theme_constant_override("margin_right", 18)
	mg.add_child(c)
	s.add_child(mg)
	return c


func _gap(v: Container, h := 0.0) -> void:
	var c := Control.new()
	if h > 0.0: c.custom_minimum_size.y = h
	else: c.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(c)


func _fact(v: Container, k: String, val: String, col := Kit.TXT) -> void:
	var h := HBoxContainer.new()
	var a := Kit.label(k, 23, Kit.DIM)
	a.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(Kit.label(val, 25, col, "Bold"))
	v.add_child(h)


# --- Páginas --------------------------------------------------------------------------------------
func page_home() -> void:
	var v := _panel(1010 if Kit.big() else 780, "", "")      # en el teléfono, cuatro columnas: la altura es lo que falta
	if show3d: show3d.show_current()
	var top: BoxContainer = v
	if Kit.big():      # en el teléfono, el lema va al lado del título
		top = HBoxContainer.new()
		top.add_theme_constant_override("separation", 22)
		v.add_child(top)
	top.add_child(Kit.label("VÉRTICE", 50 if Kit.big() else 86, Kit.TXT, "Black"))
	top.add_child(Kit.label("Simulación de conducción", 23, Kit.ACC, "Bold"))
	if Kit.big(): (top.get_child(1) as Control).size_flags_vertical = SIZE_SHRINK_CENTER
	_gap(v)
	var g := GridContainer.new()
	g.columns = 4 if Kit.big() else 3
	g.add_theme_constant_override("h_separation", 8 if Kit.big() else 12)
	g.add_theme_constant_override("v_separation", 8 if Kit.big() else 12)
	v.add_child(g)
	var l := []
	if Career.garage().is_empty():
		v.add_child(Kit.flow(Kit.label(Loc.f("Tienes %s para tu primer coche. Pruébalos antes de decidir.", Career.fmt(Career.money())), 23)))
		v.move_child(g, -1)
		l.append(["Elegir mi primer coche", go.bind(dealer.page_dealer), true])
		l.append(["Desguace", go.bind(yard.page_yard), false])
		if Scrap.projects().size(): l.append(["Mi taller", go.bind(shop.page_shop), false])
		l.append([_net_name(), _open_net, false])
		l.append(["Rally", go.bind(rally.page_rally), false])
		l.append(["Autoescuela", go.bind(school.page_school), false])
		l.append(["Entrenamiento", go.bind(practice.page_practice), false])
		l.append(["Ya tengo una partida", go.bind(saves.page_saves), false])
	else:
		l += [["Carrera", go.bind(page_setup.bind(RaceSession.Mode.RACE)), true], ["Competiciones", go.bind(cups.page_cups), false], ["Mundo abierto", go.bind(roam.page_setup), false], [_net_name(), _open_net, false], ["Contrarreloj", go.bind(page_setup.bind(RaceSession.Mode.TIME_TRIAL)), false], ["Entrenamiento", go.bind(practice.page_practice), false], [school.home_name(), go.bind(school.page_school), false], ["Rally", go.bind(rally.page_rally), false],
			["Garaje", go.bind(garage.page_garage), false], ["Concesionario", go.bind(dealer.page_dealer), false], ["Desguace", go.bind(yard.page_yard), false], [Loc.t("Clientes") + (Loc.f(" (%d)", Business.cars().size()) if Business.cars().size() else ""), go.bind(business.page_desk), false], ["Mi taller", go.bind(shop.page_shop), false], ["Subastas", go.bind(auction.page_hall), false], ["Mercado", go.bind(market.page_market), false], ["Patrocinios", go.bind(sponsors.page_sponsors), false], ["Progreso", go.bind(career.page_progress), false]]
		l.append([replays.home_name(), go.bind(replays.page_list), false])
		l.append([saves.home_name(), go.bind(saves.page_saves), false])
	var ed := Loc.f("Edición %s", Settings.Q_NAMES[int(Settings.data.quality)])
	if not Kit.big(): l.append([ed, go.bind(page_editions), false])
	l.append(["Ajustes", go.bind(page_settings), false])
	if Kit.big():      # en el teléfono, arriba: así la rejilla son cinco filas justas
		var fill := Control.new()
		fill.size_flags_horizontal = SIZE_EXPAND_FILL
		top.add_child(fill)
		top.add_child(Kit.button(ed, go.bind(page_editions), 22))
		top.add_child(lang_button(22))
		top.add_child(Kit.button("Créditos", go.bind(page_credits), 22))
	else: l.append(["Créditos", go.bind(page_credits), false])
	if not (OS.has_feature("ios") or Settings.is_web()):
		if Kit.big(): top.add_child(Kit.button("Salir", quit, 22))
		else: l.append(["Salir", func() -> void: quit(), false])
	for q in l:
		var b := Kit.button(q[0], q[1], 36 if q[2] and not Kit.big() else 25, q[2])
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		if q[2] and not Kit.big():      # en pantalla grande, la acción principal ocupa todo el ancho
			b.custom_minimum_size.y = 84
			v.add_child(b)
			v.move_child(b, g.get_index())
		else: g.add_child(b)
	_gap(v)
	var st: Dictionary = SaveGame.data.stats
	v.add_child(saves.home_line())
	if int(st.races) > 0 or float(st.km) > 1.0: v.add_child(Kit.label(Loc.f("%.0f km   ·   %s   ·   %s", [float(st.km), Career.n_of(int(st.races), "carrera", "carreras"), Career.n_of(int(st.wins), "victoria", "victorias")]), 19, Kit.DIM))


## Las tres ediciones, con la misma escena dibujada en cada una. Se abre sola la primera vez.
func page_editions() -> void:
	var first: bool = stack[-1] == page_editions and stack.size() > 1 and not Settings.data.edition_seen
	if show3d: show3d.frame(0.0)
	var p := PanelContainer.new()
	p.set_anchors_preset(PRESET_FULL_RECT)
	var mg := margin()
	p.offset_left = mg + _safe()
	p.offset_right = -mg - _safe()
	p.offset_top = mg * 0.5 + 78.0
	p.offset_bottom = -mg
	if Kit.big(): p.add_theme_stylebox_override("panel", Kit.box(Color(0.045, 0.05, 0.06, 0.985), 10, Color(1, 1, 1, 0.12), 22))
	layer.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(Kit.label("Elige tu edición" if first else "Ediciones", 36 if Kit.big() else 44, Kit.TXT, "Black"))
	v.add_child(Kit.flow(Kit.label("El juego es el mismo en las tres: coches, circuitos, física y progreso. Puedes cambiarla cuando quieras en Ajustes › Gráficos.", 21, Kit.DIM)))
	var h := HBoxContainer.new()
	h.size_flags_vertical = SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	var best: int = Settings.best_for_device()
	for q in [Settings.Q.ULTRA, Settings.Q.MEDIUM, Settings.Q.LOW]:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = 1.0
		h.add_child(c)
		var t := TextureRect.new()
		t.texture = load("res://assets/ui/edicion_%d.jpg" % q)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.size_flags_vertical = SIZE_EXPAND_FILL
		t.custom_minimum_size.y = 120
		t.mouse_filter = MOUSE_FILTER_IGNORE
		c.add_child(t)
		var r := HBoxContainer.new()
		r.custom_minimum_size.y = 48
		c.add_child(r)
		var nm := Kit.label(Settings.Q_NAMES[q], 34, Kit.TXT, "Black")
		nm.size_flags_horizontal = SIZE_EXPAND_FILL
		r.add_child(nm)
		if q == best:
			var tag := Kit.label("Recomendada", 20, Kit.OK, "Bold")
			tag.size_flags_vertical = SIZE_SHRINK_CENTER
			r.add_child(tag)
		var about := Kit.flow(Kit.label(Settings.Q_ABOUT[q], 19 if Kit.big() else 21, Kit.DIM))
		about.custom_minimum_size.y = 116 if Kit.big() else 128
		c.add_child(about)
		var on: bool = not first and q == int(Settings.data.quality)
		var b := Kit.button("En uso" if on else Loc.t("Elegir ") + Loc.t(Settings.Q_NAMES[q]), func() -> void:
			Settings.data.edition_seen = true
			Settings.set_quality(q)
			back(), 27, q == best if first else on)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size.y = 84 if Kit.big() else 72
		c.add_child(b)
	if not first: v.add_child(Kit.button("Volver", back))


## Cuántos rivales salen: por equipos tienen que ser impares, para que con el jugador haya los mismos en cada lado
func _rivals(r: int) -> int:
	var n := int(Settings.data.rivals)
	return clampi(n + 1 - n % 2, 3, 11) if r == Cups.TEAM else n


func page_setup(mode: int) -> void:
	var race := mode == RaceSession.Mode.RACE
	var d := Settings.data
	var car := Career.current()
	var sp := Career.spec_of(car)
	var klass := VehicleSpec.class_of(sp.index)
	var rw := 660.0 if size.x > 1560.0 else 520.0
	var v := _panel(760 if size.x > 1560.0 else size.x - rw - 3.0 * margin() - 2.0 * _safe(), "Carrera" if race else "Contrarreloj", "Compite contra pilotos con las mismas físicas que tú." if race else "Tú, la pista y el fantasma de tu mejor vuelta.")
	var upd := [Callable()]
	var c := _scroll(v)
	var rl: int = int(d.race_rule) if race and int(d.race_rule) in QUICK else Cups.NORMAL
	if race:
		c.add_child(Kit.row("Tipo de carrera", Kit.option(QUICK.map(func(q: int) -> String: return CupPages.RULES.get(q, "Carrera normal")), QUICK.find(rl), func(i: int) -> void:
			Settings.data.race_rule = QUICK[i]
			_rebuild())))
		if CupPages.HOW.has(rl): c.add_child(Kit.flow(Kit.label(CupPages.HOW[rl], 20, Kit.DIM)))
		if rl != Cups.ELIM: c.add_child(Kit.row("Duración aproximada" if rl == Cups.CLOCK else "Vueltas", Kit.slider(int(d.laps), 1, 30, 1, func(x: float) -> String: return Career.n_of(int(x), "vuelta", "vueltas") if rl == Cups.CLOCK else str(int(x)), func(x: float) -> void:
			Settings.data.laps = int(x)
			upd[0].call(), 260)))
		c.add_child(Kit.row("Rivales", Kit.slider(_rivals(rl), 3 if rl == Cups.TEAM else 1, 11, 2 if rl == Cups.TEAM else 1, func(x: float) -> String: return str(int(x)), func(x: float) -> void:
			Settings.data.rivals = int(x)
			upd[0].call(), 260), {Cups.ELIM: "Una vuelta por rival: en cada una cae el último", Cups.TEAM: "Siempre impares, para que los equipos salgan iguales"}.get(rl, "")))
		c.add_child(Kit.row("Motos rivales" if sp.bike else "Coches rivales", Kit.option(GridBuilder.KIND_NAMES, int(d.rival_kind), func(i: int) -> void: Settings.data.rival_kind = i), "Equilibrados: modelos distintos, igualados al tuyo con potencia y lastre."))
		c.add_child(Kit.row("Nivel de los rivales", Kit.option(RaceSession.DIFF.map(func(q: Array) -> String: return q[0]), int(d.difficulty), func(i: int) -> void:
			Settings.data.difficulty = i
			upd[0].call())))
		if rl != Cups.CHASE: c.add_child(Kit.row("Posición de salida", Kit.option(["Primero", "Mitad de parrilla", "Último"], int(_last_cfg.get("grid", 1)), func(i: int) -> void: _last_cfg.grid = i)))
	c.add_child(Kit.row("Meteorología", Kit.option(Atmosphere.W_NAMES, int(d.weather), func(i: int) -> void:
		Settings.data.weather = i
		upd[0].call())))
	c.add_child(Kit.row("Hora", Kit.slider(float(d.hour), 0, 23.75, 0.25, Kit.hhmm, func(x: float) -> void: Settings.data.hour = x, 260)))
	var speeds := [0.0, 1.0 / 3600.0, 10.0 / 3600.0, 60.0 / 3600.0]
	c.add_child(Kit.row("Paso del tiempo", Kit.option(["Detenido", "Tiempo real", "10 veces más rápido", "60 veces más rápido"], maxi(0, speeds.find(_last_cfg.get("hour_speed", 0.0))), func(i: int) -> void: _last_cfg.hour_speed = speeds[i])))
	var h := HBoxContainer.new()
	v.add_child(h)
	var b1 := Kit.button("Volver", back)
	b1.custom_minimum_size.x = 170
	h.add_child(b1)
	var lic := not race or Career.has_licence(klass)
	var b2 := Kit.button("Salir a pista", func() -> void:
		Settings.save_settings()
		var cfg := Game.default_config()
		cfg.mode = mode
		cfg.grid = int(_last_cfg.get("grid", 1))
		if race:
			cfg.rule = rl
			cfg.rivals = _rivals(rl)
			if rl == Cups.ELIM: cfg.laps = cfg.rivals
			elif rl == Cups.CHASE: cfg.grid = 2
		cfg.hour_speed = float(_last_cfg.get("hour_speed", 0.0))
		start(cfg), 30, true) if lic else Kit.button(Loc.f("Sacar la licencia %s", klass), func() -> void:
		career.tab = 2
		go(career.page_progress), 28, true)
	b2.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(b2)
	var r := _panel(rw, sp.display_name(), "", true)
	var hb := HBoxContainer.new()
	r.add_child(hb)
	hb.add_child(Kit.badge(Perf.index(sp, track_ref), 24))
	var ch := Kit.button(Loc.f("Cambiar de %s", sp.noun()), go.bind(garage.page_garage), 21)
	ch.custom_minimum_size.y = 52 if Kit.big() else 42
	ch.size_flags_horizontal = SIZE_EXPAND_FILL
	ch.alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb.add_child(ch)
	var mv := MapView.new()
	mv.data = track_info
	mv.size_flags_vertical = SIZE_EXPAND_FILL
	mv.mouse_filter = MOUSE_FILTER_IGNORE
	r.add_child(mv)
	_fact(r, track_info.name, Loc.f("%.3f km · %d curvas", [track_info.length / 1000.0, track_info.corners.size()]))
	var bt := Kit.button("Cambiar de circuito", go.bind(circuits.page), 21)
	bt.custom_minimum_size.y = 52 if Kit.big() else 42
	bt.alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(bt)
	if not race:
		var bw := Kit.button("Tabla mundial", func() -> void: times.open(track_info.id, int(d.weather) < 5 and Atmosphere.W_PARAM[int(d.weather)][2] > 0.0, klass), 21)
		bw.custom_minimum_size.y = 52 if Kit.big() else 42
		bw.alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.add_child(bw)
	var dl := Career.damage_level(car)
	var wl := Career.wear_of(car, car.compound)
	if dl > 0.05: _fact(r, "Daños sin reparar", Loc.f("%d %%", roundi(dl * 100.0)), Color(1.0, 0.72, 0.2))
	_fact(r, "Neumáticos", "%s%s" % [car.compound, Loc.f(" · %d %% gastados", roundi(wl * 100.0)) if wl > 0.02 else ""], Color(1.0, 0.72, 0.2) if wl > 0.6 else Kit.TXT)
	var box := VBoxContainer.new()
	r.add_child(box)
	upd[0] = func() -> void:
		for x in box.get_children():
			box.remove_child(x)
			x.queue_free()
		var wet: bool = Atmosphere.W_PARAM[int(d.weather)][2] > 0.0 if int(d.weather) < 5 else false
		if wet and sp.wet_factor < 0.9: _fact(box, "Con agua agarran muy poco", car.compound, Kit.BAD)
		if race:
			var info := {"laps": _rivals(rl) if rl == Cups.ELIM else int(d.laps), "lap_km": track_info.length / 1000.0, "cars": _rivals(rl) + 1, "difficulty": int(d.difficulty), "class": klass}
			_fact(box, "Premio: 1º / 2º / 3º", " / ".join([1, 2, 3].map(func(p: int) -> String: return Career.fmt(Career.prize(info, p)).trim_suffix(" Cr"))) + Loc.t(" Cr"), Kit.OK)
		else:
			var ref := Perf.lap(sp, track_info, 1.0 if wet else 0.0)
			_fact(box, "Oro / plata / bronce", " / ".join([2, 1, 0].map(func(i: int) -> String: return LapTimer.fmt(ref * Career.MEDALS[i][1]).left(-4))), Kit.OK)
		var rec := SaveGame.get_record(track_info.id, car.id, wet)
		_fact(box, Loc.f("Tu récord en %s", ("mojado" if wet else "seco")), LapTimer.fmt(float(rec.get("time", 0.0))), Kit.BEST)
	upd[0].call()
	if show3d: show3d.frame(((760.0 if size.x > 1560.0 else size.x - rw) - rw) / size.x - 0.03, 0.0, 2.3 if size.x > 1560.0 else 1.5)


## Cada idioma con su nombre, para que lo encuentre quien no entiende el que está puesto
func page_language() -> void:
	Kit.name_fonts()
	var v := _panel(1040, "Idioma")
	if Loc.code != "en": v.add_child(Kit.label('Language', 24, Kit.DIM, "Bold"))
	var c := _scroll(v)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	c.add_child(g)
	for l: Array in Loc.LIST:
		var b := Kit.button(l[1], func() -> void:
			_speak(l[0]), 26, l[0] == Loc.code)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.set_meta("lang", l[0])
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(b)
	if not Loc.code in Loc.BY_HAND: v.add_child(Kit.flow(Kit.label("La traducción a este idioma es automática y puede tener errores. Las voces del juego están en español.", 20, Kit.DIM)))
	elif Loc.code != "es": v.add_child(Kit.flow(Kit.label("Las voces del juego están en español.", 20, Kit.DIM)))
	v.add_child(Kit.button("Volver", back))


## Cambia de idioma. En el navegador puede haber que bajar antes sus textos y su letra
func _speak(c: String, keep := true) -> void:
	var p := Packs.lang(c)
	if not Packs.has(p):
		toast("Descargando el idioma…")
		if not await Packs.fetch([p], 30.0):
			toast("No se ha podido descargar. Comprueba la conexión.")
			return
	if keep: Settings.set_lang(c)
	else: Loc.set_lang(c)
	_rebuild()


func lang_button(size_ := 25) -> Button:
	var b := Kit.button(Loc.row(Loc.code)[1], go.bind(page_language), size_)
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return b


func page_settings() -> void:
	var v := _panel(1040, "Ajustes")
	v.add_child(Kit.row("Idioma" if Loc.code == "en" else "%s  ·  Language" % Loc.t("Idioma"), lang_button()))
	var tabs := HBoxContainer.new()
	v.add_child(tabs)
	tabs.set_meta("tabs", _tab)
	var body := _scroll(v)
	var names := ["Gráficos", "Conducción", "Controles", "Sonido"] + (["Partida"] if game == null else [])
	_tab = mini(_tab, names.size() - 1)
	for i in names.size():
		var b := Kit.button(names[i], func() -> void:
			_tab = i
			_rebuild(), 25, i == _tab)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tabs.add_child(b)
	[_tab_graphics, _tab_driving, _tab_controls, _tab_sound, _tab_save][_tab].call(body)
	v.add_child(Kit.button("Volver", back))


func _g_toggle(c: Container, t: String, key: String, help := "") -> void:
	c.add_child(Kit.row(t, Kit.toggle(bool(Settings.gfx(key)), func(x: bool) -> void: Settings.set_gfx(key, x)), help))


func _s_toggle(c: Container, t: String, key: String, help := "", after := Callable()) -> void:
	c.add_child(Kit.row(t, Kit.toggle(bool(Settings.data[key]), func(x: bool) -> void:
		Settings.setv(key, x)
		if after.is_valid(): after.call()), help))


func _s_pct(c: Container, t: String, key: String, lo: float, hi: float, help := "") -> void:
	c.add_child(Kit.row(t, Kit.slider(float(Settings.data[key]), lo, hi, 0.05, Kit.pct, func(x: float) -> void: Settings.setv(key, x)), help))


func _tab_graphics(c: Container) -> void:
	var mob := Settings.is_mobile()
	var fwd := RenderingServer.get_current_rendering_method() == "forward_plus"
	var h := HBoxContainer.new()
	for i in 3:
		var b := Kit.button(Settings.Q_NAMES[i], func() -> void:
			Settings.set_quality(i)
			_rebuild.call_deferred(), 28, i == int(Settings.data.quality))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(b)
	c.add_child(Kit.label("Edición del juego", 26, Kit.TXT, "Bold"))
	c.add_child(h)
	c.add_child(Kit.flow(Kit.label(Loc.t(Settings.Q_ABOUT[int(Settings.data.quality)]) + Loc.t("" if int(Settings.data.quality) != Settings.best_for_device() else " Es la recomendada para este equipo.") + Loc.t(" Se nota del todo al salir a la siguiente carrera." if game else ""), 21, Kit.DIM)))
	c.add_child(Kit.button("Comparar las tres ediciones", go.bind(page_editions), 23))
	c.add_child(Kit.label("Ajuste fino", 26, Kit.TXT, "Bold"))
	if not mob:
		_s_toggle(c, "Pantalla completa", "fullscreen", "", Settings.apply_window)
		_s_toggle(c, "Sincronización vertical", "vsync", "", Settings.apply_window)
		var caps := [0, 30, 60, 90, 120, 144, 240]
		c.add_child(Kit.row("Límite de FPS", Kit.option(caps.map(func(x: int) -> String: return "Sin límite" if x == 0 else str(x)), maxi(0, caps.find(int(Settings.data.fps_cap))), func(i: int) -> void:
			Settings.setv("fps_cap", caps[i])
			Settings.apply_window())))
	if not Settings.is_web():
		c.add_child(Kit.row("Motor de dibujo", Kit.option(["Moderno", "Compatible"], int(Settings.compat_saved()), func(i: int) -> void:
			Settings.set_compat(i == 1)
			_rebuild.call_deferred()), "¿Va a tirones incluso en la edición Baja? El compatible (OpenGL) suele ir mejor en móviles y ordenadores antiguos. Se aplica al volver a abrir el juego."))
		if Settings.compat_saved() != Settings.compat_now() and not OS.has_feature("ios"):
			c.add_child(Kit.button("Cerrar el juego para aplicarlo" if mob else "Reiniciar el juego para aplicarlo", func() -> void:
				SaveGame.save_game()
				if not mob: OS.set_restart_on_exit(true, OS.get_cmdline_args())
				get_tree().quit(), 23))
	c.add_child(Kit.row("Resolución de la escena 3D", Kit.slider(float(Settings.gfx("scale")), 0.35, 1.5, 0.05, Kit.pct, func(x: float) -> void: Settings.set_gfx("scale", x))))
	_s_toggle(c, "Resolución dinámica", "dynamic_res", "Baja la resolución 3D cuando hace falta para mantener los FPS.")
	var tf := [30, 60, 90, 120]
	c.add_child(Kit.row("FPS objetivo", Kit.option(tf, maxi(0, tf.find(int(Settings.data.target_fps))), func(i: int) -> void:
		Settings.setv("target_fps", tf[i])
		Settings.apply_window())))
	if mob: _s_toggle(c, "Protección térmica", "thermal", "Si el rendimiento cae de forma sostenida, limita a 30 FPS para que el teléfono se enfríe.")
	c.add_child(Kit.row("Distancia de dibujado", Kit.slider(float(Settings.gfx("draw_dist")), 300, 5000, 100, func(x: float) -> String: return Loc.f("%d m", int(x)), func(x: float) -> void: Settings.set_gfx("draw_dist", x))))
	var ss := [1024, 2048, 4096, 8192]
	if not Settings.lite: c.add_child(Kit.row("Detalle de las sombras", Kit.option(["Bajo", "Medio", "Alto", "Máximo"], maxi(0, ss.find(int(Settings.gfx("shadow_size")))), func(i: int) -> void:
		Settings.data.gfx.shadow_filter = [0, 1, 3, 4][i]
		Settings.set_gfx("shadow_size", ss[i]))))
	if not Settings.lite: c.add_child(Kit.row("Distancia de las sombras", Kit.slider(float(Settings.gfx("shadow_dist")), 30, 320, 10, func(x: float) -> String: return Loc.f("%d m", int(x)), func(x: float) -> void: Settings.set_gfx("shadow_dist", x))))
	c.add_child(Kit.row("Vegetación", Kit.slider(float(Settings.gfx("foliage")), 0, 1, 0.05, Kit.pct, func(x: float) -> void: Settings.set_gfx("foliage", x))))
	c.add_child(Kit.row("Público", Kit.slider(float(Settings.gfx("crowd")), 0, 1, 0.05, Kit.pct, func(x: float) -> void: Settings.set_gfx("crowd", x))))
	c.add_child(Kit.row("Suavizado de bordes", Kit.option(["Automático", "MSAA 2×", "MSAA 4×"], clampi(int(Settings.gfx("msaa")), 0, 2), func(i: int) -> void: Settings.set_gfx("msaa", i))))
	if not Settings.lite: _g_toggle(c, "Reflejos del entorno en el coche", "mirror", "La pintura refleja gradas, árboles y edificios. Vuelve a dibujar el paisaje varias veces por segundo.")
	if not Settings.lite and not fwd and Settings.is_web(): _g_toggle(c, "Sombreado de contacto", "ssao", "Oscurece los rincones y la unión de los objetos con el suelo.")
	if fwd: _g_toggle(c, "Sombras de los faros", "beams", "De noche, los faros proyectan sombras de vallas y coches.")
	if fwd:
		_g_toggle(c, "Reflejos en pantalla", "ssr", "Carretera mojada y suelos brillantes.")
		_g_toggle(c, "Oclusión ambiental", "ssao")
		_g_toggle(c, "Luz indirecta en pantalla", "ssil")
		_g_toggle(c, "Iluminación global", "gi", "Muy exigente: solo para tarjetas potentes.")
		_g_toggle(c, "Niebla volumétrica", "volfog")
		_g_toggle(c, "Antialiasing temporal", "taa")


func _tab_driving(c: Container) -> void:
	c.add_child(Kit.row("Cambio", Kit.option(["Manual", "Automático"], int(Settings.data.auto_gears), func(i: int) -> void: Settings.setv("auto_gears", i == 1))))
	_s_toggle(c, "ABS", "abs", "Evita que las ruedas se bloqueen al frenar.")
	c.add_child(Kit.row("Control de tracción", Kit.option(["Desactivado", "Medio", "Completo"], roundi(float(Settings.data.tc) * 2.0), func(i: int) -> void: Settings.setv("tc", i * 0.5))))
	_s_toggle(c, "Control de estabilidad", "esc")
	_s_pct(c, "Ayuda a la dirección", "steer_assist", 0.0, 1.0, "Limita el giro a lo que admite el neumático y ayuda a contravolantear.")
	_s_toggle(c, "Ayuda de derrape", "drift_aid", "En las pruebas de derrape pides ángulo con el volante y las ruedas delanteras se colocan solas.")
	_s_toggle(c, "Trazada recomendada", "racing_line", "Verde: a fondo. Rojo: frena.")
	_s_toggle(c, "Daños", "damage", "Los golpes afectan a motor, cambio, aerodinámica y dirección.")
	_s_toggle(c, "Golpes a la vista", "dents", "La chapa se hunde, los cristales se rompen y las piezas se sueltan. Con los daños activados se queda así hasta que lo repares.")
	_s_toggle(c, "Desgaste de neumáticos", "wear")
	_s_toggle(c, "Caídas en moto", "bike_falls", "Si te pasas, al suelo. Sin caídas, el piloto siempre consigue sujetarla.")
	_s_toggle(c, "Fantasma en contrarreloj", "ghost")
	_s_toggle(c, "Copiloto e instructora", "codriver", "Sus voces, en los tramos de rally y en la autoescuela. Lo escrito sale siempre.")
	_s_toggle(c, "Notas del copiloto en pantalla", "notes_hud", "La próxima curva y las siguientes, con su dificultad de 1 a 6.")
	c.add_child(Kit.row("Cámara", Kit.option(CameraRig.NAMES, int(Settings.data.camera), func(i: int) -> void:
		Settings.setv("camera", i)
		if game: game.rig.set_mode(i))))
	c.add_child(Kit.row("Campo de visión", Kit.slider(float(Settings.data.fov), 45, 85, 1, func(x: float) -> String: return Loc.f("%d°", int(x)), func(x: float) -> void: Settings.setv("fov", x))))
	c.add_child(Kit.row("Unidades", Kit.option(["km/h", "mph"], 1 if Settings.data.units == "mph" else 0, func(i: int) -> void: Settings.setv("units", ["kmh", "mph"][i]))))


func _tab_controls(c: Container) -> void:
	c.add_child(Kit.label("Mando, volante y teclado", 28, Kit.TXT, "Black"))
	c.add_child(Kit.label(controls.connected(), 22, Kit.OK if Input.get_connected_joypads().size() else Kit.DIM, "Bold"))
	c.add_child(Kit.button("Cambiar teclas y botones", go.bind(controls.page_binds), 25))
	c.add_child(Kit.button("Probar el mando", go.bind(controls.page_test), 25))
	c.add_child(Kit.row("Qué tienes conectado", Kit.option(["Mando", "Volante y pedales"], 1 if Settings.data.steer_device == "wheel" else 0, func(i: int) -> void:
		Settings.setv("steer_device", ["auto", "wheel"][i])), "Con volante la dirección es directa, sin curva ni ayuda."))
	_s_pct(c, "Sensibilidad de la dirección", "steer_sens", 0.4, 1.6)
	_s_pct(c, "Zona muerta de la palanca", "deadzone", 0.0, 0.3, "Súbela si el coche se va solo sin tocar la palanca.")
	_s_pct(c, "Zona muerta de los gatillos", "trig_dead", 0.0, 0.3)
	c.add_child(Kit.row("Precisión en el centro", Kit.slider(float(Settings.data.steer_curve), 1.0, 2.5, 0.05, func(x: float) -> String: return "%.2f" % x, func(x: float) -> void: Settings.setv("steer_curve", x)), "1 es lineal. Más alto, más fino en las rectas."))
	_s_pct(c, "Vibración", "rumble", 0.0, 1.0)
	_s_toggle(c, "Mirar alrededor con la palanca derecha", "pad_look")
	_gap(c, 8)
	c.add_child(Kit.label("A pie", 28, Kit.TXT, "Black"))
	c.add_child(Kit.row("Cámara al andar", Kit.option(OnFoot.VIEWS, int(Settings.data.foot_view), func(i: int) -> void:
		Settings.setv("foot_view", i)
		if game is Roam: (game as Roam).foot.view_now = i)))
	_s_pct(c, "Sensibilidad al mirar", "foot_sens", 0.3, 2.5)
	_s_toggle(c, "Invertir arriba y abajo", "foot_invert")
	_gap(c, 8)
	c.add_child(Kit.row("Símbolos de los botones", Kit.option(["Automáticos", "Xbox", "PlayStation", "Nintendo"], int(Settings.data.pad_icons), func(i: int) -> void:
		Settings.setv("pad_icons", i)
		_rebuild.call_deferred())))
	_gap(c, 8)
	c.add_child(Kit.label("Pantalla táctil", 28, Kit.TXT, "Black"))
	if not Settings.is_mobile(): _s_toggle(c, "Mostrar mandos táctiles", "touch_force", "Para tabletas y portátiles con pantalla táctil.", func() -> void:
		_scale_ui()
		_rebuild.call_deferred())
	var tm := ["wheel", "tilt", "buttons"]
	c.add_child(Kit.row("Dirección", Kit.option(["Volante virtual", "Inclinar el dispositivo", "Botones"], tm.find(Settings.data.touch_mode), func(i: int) -> void: Settings.setv("touch_mode", tm[i]))))
	_s_pct(c, "Sensibilidad del volante", "touch_sens", 0.5, 2.0)
	_s_pct(c, "Sensibilidad de la inclinación", "tilt_sens", 0.5, 2.0)
	_s_pct(c, "Opacidad", "touch_opacity", 0.15, 1.0)
	c.add_child(Kit.button("Mover y cambiar el tamaño de los mandos", go.bind(page_touch_editor), 25))


func _tab_sound(c: Container) -> void:
	_s_pct(c, "Volumen general", "vol_master", 0.0, 1.0)
	_s_pct(c, "Motores", "vol_engine", 0.0, 1.0)
	_s_pct(c, "Neumáticos, viento y ambiente", "vol_fx", 0.0, 1.0)
	_s_pct(c, "Menús", "vol_ui", 0.0, 1.0)
	_s_pct(c, "Radio del coche", "vol_radio", 0.0, 1.0)
	_s_pct(c, "Música de los menús", "vol_menu", 0.0, 1.0)
	_s_pct(c, "Música de las quedadas", "vol_music", 0.0, 1.0)
	_gap(c, 8)
	c.add_child(Kit.row("Emisora en el mundo abierto", Kit.option(Radio.names(), int(Settings.data.radio_roam), func(i: int) -> void: Settings.setv("radio_roam", i))))
	c.add_child(Kit.row("Emisora en las carreras", Kit.option(Radio.names(), int(Settings.data.radio_race), func(i: int) -> void: Settings.setv("radio_race", i))))
	c.add_child(Kit.flow(Kit.label(Loc.f("También se cambia conduciendo: %s.", ("con el botón RADIO de la pantalla" if Kit.big() else Loc.f("tecla %s, o el botón de la radio del mando", ControlPages.key_name(PlayerInput.keys_of("radio")[0])))), 21, Kit.DIM)))


func _tab_save(c: Container) -> void:
	var st: Dictionary = SaveGame.data.stats
	_fact(c, "Saldo", Career.fmt(Career.money()))
	_fact(c, "Nivel", str(Career.level()))
	_fact(c, "Coches", str(Career.garage().size()))
	_fact(c, "Kilómetros", Loc.f("%.0f km", float(st.km)))
	_fact(c, "Tiempo al volante", Loc.f("%d h %02d min", [int(float(st.time) / 3600.0), int(fmod(float(st.time), 3600.0) / 60.0)]))
	c.add_child(Kit.flow(Kit.label("La partida se guarda sola después de cada carrera, compra o cambio en el taller.", 21, Kit.DIM)))
	_gap(c, 8)
	c.add_child(Kit.button("Guardar y cargar", go.bind(saves.page_saves), 25))
	c.add_child(Kit.button("Privacidad y otros jugadores", go.bind(safety.page_privacy), 25))


func page_new_game() -> void:
	var v := _panel(720, "Partida nueva")
	v.add_child(Kit.flow(Kit.label(Loc.f("Se borrarán tu dinero, %s, tu nivel, tus récords y tus logros. Empezarás con %s. La partida de ahora queda guardada aparte por si te arrepientes, hasta que cambies otra vez de partida.", [Career.n_of(Career.garage().size(), "coche", "coches"), Career.fmt(Career.START_MONEY)]), 25)))
	if Cloud.on(): v.add_child(Kit.flow(Kit.label("La partida nueva sustituye también a la de la nube, y con ella la de tus otros dispositivos.", 25, Kit.ACC, "Bold")))
	_gap(v)
	v.add_child(Kit.button("Volver sin borrar nada", back, 28, true))
	v.add_child(Kit.button("Borrar y empezar de nuevo", func() -> void:
		SaveGame.keep_previous()
		SaveGame.new_game()
		after_save_change(), 28))


## La partida ha cambiado entera: se vuelve al inicio con la nueva
func after_save_change() -> void:
	garage.sel = 0
	stack = [page_home]
	if show3d: show3d.show_current()
	_rebuild()


func page_touch_editor() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.03, 0.82)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	_editor = TouchControls.new()
	_editor.editing = true
	layer.add_child(_editor)
	var v := VBoxContainer.new()
	v.set_anchors_preset(PRESET_CENTER_TOP)
	v.offset_left = -300
	v.offset_right = 300
	v.offset_top = 170
	layer.add_child(v)
	var l := Kit.label("Toca un mando y arrástralo", 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var ed := _editor
	var sl := Kit.slider(1.0, 0.6, 1.8, 0.05, Kit.pct, func(x: float) -> void:
		if ed.selected != "": ed.set_scale_of(ed.selected, x), 380)
	v.add_child(Kit.row("Tamaño", sl))
	ed.layout_changed.connect(func() -> void: (sl.get_child(0) as HSlider).value = ed.scale_of(ed.selected))
	v.add_child(Kit.button("Restaurar posiciones", func() -> void:
		Settings.data.touch_layout = {}
		Settings.save_settings()
		ed.queue_redraw(), 25))
	v.add_child(Kit.button("Guardar y volver", back, 25, true))


func page_credits() -> void:
	var v := _panel(1000, "Créditos")
	var c := _scroll(v)
	for t in [
		["Vehículo", "La geometría del Tarvos Seren GT, y los neumáticos, discos y pinzas de los demás coches, parten de «Car Concept», de Eric Chadwick y Darmstadt Graphics Group GmbH para Khronos (glTF Sample Assets), con licencia CC BY 4.0, basado a su vez en un modelo CC0 de Unity Fan. Se han modificado proporciones, materiales, llantas, luces, zaga y cuadro digital, y se han retirado los logotipos.", "\nhttps://github.com/KhronosGroup/glTF-Sample-Assets\nhttps://creativecommons.org/licenses/by/4.0/"],
		["Marcas", "Todos los fabricantes, los modelos, los circuitos y los patrocinadores son ficticios. Los demás coches son diseños originales de este juego."],
		["Motor", "Hecho con Godot Engine (licencia MIT) y Jolt Physics (licencia MIT).", " https://godotengine.org/license"],
		["Multijugador", "Las salas usan PeerJS (peerjs.com), un servicio gratuito ajeno a este juego, para presentar a los jugadores; después se conectan entre sí. En PC y móvil la conexión la pone webrtc-native (MIT), con libdatachannel y libjuice (MPL 2.0, código en github.com/paullouisageneau), usrsctp y libsrtp (BSD), Mbed TLS (Apache 2.0) y plog (MIT)."],
		["Copiloto, instructora, radio, policía y subastador", "Voz sintetizada con SVOX Pico, de SVOX AG (licencia Apache 2.0) y retocada para este juego."],
		["Música", "Las canciones de la radio, sus grupos y el tema del menú son originales: están compuestos y sintetizados para este juego. Ningún artista ni emisora existe de verdad."],
		["Idiomas", "El inglés está escrito para este juego. Los demás idiomas son traducciones automáticas hechas con los modelos de Firefox Translations, de Mozilla (licencia MPL 2.0), y con Apertium, más un glosario propio para los textos cortos."],
		["Tipografía", "Inter, de Rasmus Andersson, y las familias Noto, de Google y Adobe, para japonés, coreano, chino, árabe, hindi y tailandés. Todas con licencia SIL Open Font License 1.1."],
		["Letras de los vinilos", "Racing Sans One (Pablo Impallari y Rodrigo Fuenzalida), Black Ops One (The Black-Ops Project Authors), Bebas Neue (Dharma Type), Audiowide (Astigmatic), Bungee (The Bungee Project Authors), Pacifico (The Pacifico Project Authors), UnifrakturCook (j. «mach» wust y Peter Wiegel) y Press Start 2P (The Press Start 2P Project Authors), con licencia SIL Open Font License 1.1; y Permanent Marker (Font Diner), con licencia Apache 2.0."],
		["Circuito, sonido y texturas", "Generados por código expresamente para este juego."],
	]:
		c.add_child(Kit.label(t[0], 28, Kit.ACC, "Black"))
		var l := Kit.label(Loc.t(t[1]) + (t[2] if t.size() > 2 else ""), 23)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(l)
		_gap(c, 8)
	v.add_child(Kit.button("Volver", back))


# --- Partida ----------------------------------------------------------------------------------------
func start(cfg: Dictionary) -> void:
	_flush()
	if cfg.get("net", false):
		if not cfg.roam and not cfg.has("stage"): track_info = track_ref if cfg.track == Circuits.HOME else TrackData.load_id(cfg.track)
	elif cfg.has("cup") or cfg.has("skill"): track_info = track_ref if cfg.track == Circuits.HOME else TrackData.load_id(cfg.track)
	elif not cfg.get("roam", false) and not cfg.has("stage") and not cfg.has("practice"): _last_cfg.merge(cfg, true)
	stack.clear()
	_rebuild()
	_show_loading("Comarca de Aldamar" if cfg.get("roam", false) else StageData.info(cfg.stage).name if cfg.has("stage") else track_info.name)
	_close_stage()
	if show3d:
		show3d.queue_free()
		show3d = null
	await get_tree().process_frame
	await get_tree().process_frame
	var free: bool = cfg.get("roam", false)
	game = Roam.new() if free else Game.new()
	game.process_mode = PROCESS_MODE_PAUSABLE
	_scale_ui()
	add_child(game)
	move_child(game, 0)
	game.loading.connect(func(t: String, f: float) -> void:
		if not is_instance_valid(_load_lbl): return      # un viaje sin la pantalla de carga delante
		if t != "": _load_lbl.text = t
		_load_bar.value = f * 100.0)
	if not PlayerInput.photo_pressed.is_connected(photo.key): PlayerInput.photo_pressed.connect(photo.key)
	game.pause_requested.connect(func() -> void:
		if stack.is_empty(): pause()
		elif _at_root(): resume())
	if free:
		(game as Roam).map_requested.connect(open_map)
		(game as Roam).race_wanted.connect(func(rid: String) -> void:
			if game.stopped() or not stack.is_empty(): return
			pause()
			if rid == "drag": go(drag.page_strip)
			else: go((roam.page_race if Outlaw.find(rid).is_empty() else outlaw.page_race).bind(rid)))
		(game as Roam).arrested.connect(func(q: Dictionary) -> void:
			pause()
			stack.clear()
			go(roam.page_caught.bind(q)))
		(game as Roam).job_wanted.connect(func(o: Dictionary) -> void:
			if game.stopped() or not stack.is_empty(): return
			pause()
			go(jobs.page_job.bind(o)))
		(game as Roam).loan_ended.connect(func(q: Dictionary) -> void:
			pause()
			stack.clear()
			go(jobs.page_done.bind(q)))
		(game as Roam).talk_wanted.connect(func(q: Dictionary) -> void: if not game.stopped() and stack.is_empty(): talk.enter(q))
		(game as Roam).meet_wanted.connect(func(x: Meet) -> void: if not game.stopped() and stack.is_empty(): meets.enter(x))
	game.results_ready.connect(func(r: Array) -> void:
		_results = r
		stack.clear()
		go(page_results))
	game.skill_ended.connect(func(r: Dictionary) -> void:
		if game.skill is Lesson: school.done(r)
		else: cups.skill_done(r))
	var why := [""]
	game.failed.connect(func(t: String) -> void: why[0] = t)
	await game.build(cfg)
	_loading.queue_free()
	_loading = null
	if why[0] != "":      # sin circuito no hay partida: de vuelta al menú, con el motivo
		if cfg.get("net", false): net.back_to_room()
		else: quit_to_menu()
		toast(why[0])
	elif cfg.get("net", false) and not _after.is_valid(): Net.ready_in_game()
	if _after.is_valid():
		var f := _after
		_after = Callable()
		f.call()


# --- Partidas en red -------------------------------------------------------------------------------------------------------
func _online() -> bool:
	return game != null and game.online


func _net_name() -> String:
	return Loc.f("Sala %s · %d", [Net.code, Net.players.size()]) if Net.active() else "Multijugador"


func _open_net() -> void:
	go(net.page_net)
	if Net.active(): go(net.page_room)


## Mientras se carga una partida no se puede cerrar: se deja apuntado
func _when_loaded(f: Callable) -> void:
	if _loading: _after = f
	else: f.call()


func _net_started(c: Dictionary) -> void:
	_when_loaded(func() -> void:
		if not Net.active() or int(Net.cfg.get("seed", 0)) != int(c.seed): return
		if game: leave_game([page_home, net.page_net, net.page_room])
		var d := Roam.default_roam() if c.roam else Game.default_config()
		d.merge(c, true)
		var me: Dictionary = Net.my_ride()      # con amigos no se gana ni se gasta: el coche del garaje no se toca
		d.merge({"vehicle": me.vehicle, "look": me.look, "tune": me.tune, "uid": 0, "trial": true, "mode": RaceSession.Mode.PRACTICE if c.play == Net.Play.FREE else RaceSession.Mode.RACE, "traffic": 0.0, "hour_speed": 60.0 / 3600.0 if c.roam else 0.0, "difficulty": 1}, true)
		trial_from = ""
		start(d))


func _net_closed(why: String) -> void:
	_when_loaded(func() -> void:
		if _online(): leave_game([page_home, net.page_net])
		elif game == null and stack.any(func(p: Callable) -> bool: return p == net.page_net): 
			stack = [page_home, net.page_net]
			_rebuild()
		if why != "" and Net.open.quick < 0: toast(why))      # buscando partida se pasa a la sala siguiente sin decir nada


## Una repetición guardada: se monta el sitio y se abre directamente
func watch(cfg: Dictionary) -> void:
	await start(cfg)
	if game == null or not game.ready_to_run: return
	if cfg.has("show_race"): await (game as Roam).dress_race(cfg.show_race)
	stack = [page_home, replays.page]
	_rebuild()


## Cierra la partida y abre los menús por la página indicada
func leave_game(pages: Array) -> void:
	var notes := _close_game()
	_scale_ui()
	_open_showroom()
	pick_circuit(String(Settings.data.track))
	stack = pages.duplicate()
	_rebuild()
	_tell(notes)


func _show_loading(title: String) -> void:
	_loading = ColorRect.new()
	_loading.color = Kit.BG
	_loading.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_loading)
	var v := VBoxContainer.new()
	v.set_anchors_preset(PRESET_BOTTOM_LEFT)
	v.offset_left = 90
	v.offset_top = -210
	v.offset_right = 890
	v.offset_bottom = -80
	_loading.add_child(v)
	v.add_child(Kit.label(title, 54, Kit.TXT, "Black"))
	_load_lbl = Kit.label("Cargando", 24, Kit.DIM)
	v.add_child(_load_lbl)
	_load_bar = ProgressBar.new()
	_load_bar.show_percentage = false
	_load_bar.custom_minimum_size.y = 8
	_load_bar.add_theme_stylebox_override("background", Kit.box(Color(1, 1, 1, 0.12), 4))
	_load_bar.add_theme_stylebox_override("fill", Kit.box(Kit.ACC, 4))
	v.add_child(_load_bar)


func pause() -> void:
	if game == null or not game.ready_to_run or game.stopped(): return
	if game.online: game.held = true
	else: get_tree().paused = true
	if game.touch: game.touch.release_all()
	stack.clear()
	go(page_pause)


## Mapa del mundo abierto, sin pasar por la pausa
func open_map() -> void:
	if game.session:
		game.hud.show_message("Termina la carrera o abandónala para usar el mapa", "info")
		return
	if game.stopped():
		if stack.size() == 1: resume()
		return
	pause()
	if game.stopped(): go(roam.page_map)


## Viaje dentro del mundo abierto, con la pantalla de carga delante. route: ruta que empieza al llegar (-1, ninguna)
func roam_travel(xf: Transform3D, route := -1) -> void:
	var g := game as Roam
	stack.clear()
	_rebuild()
	_show_loading("Comarca de Aldamar")
	get_tree().paused = false
	g.held = false
	await g.travel(xf)
	if _loading: _loading.queue_free()
	_loading = null
	if route >= 0: g.goals.start_route(route)
	if _after.is_valid():
		var f := _after
		_after = Callable()
		f.call()


## Carrera urbana: monta la parrilla detrás de la pantalla de carga
func street_race(rid: String, level: int) -> void:
	var g := game as Roam
	stack.clear()
	_rebuild()
	_show_loading(StreetData.find(rid).name)
	get_tree().paused = false
	g.held = false
	await g.start_race(rid, level)
	_loaded()


## Carrera ilegal: la apuesta se paga al entrar
func outlaw_race(rid: String, k: int) -> void:
	var g := game as Roam
	stack.clear()
	_rebuild()
	_show_loading(Outlaw.find(rid).name)
	get_tree().paused = false
	g.held = false
	var ok := await g.start_outlaw(rid, k)
	_loaded()
	if not ok: toast("No se ha podido apostar")


## Fuera la pantalla de carga; si la sala se cerró mientras tanto, se atiende ahora
func _loaded() -> void:
	if _loading: _loading.queue_free()
	_loading = null
	if _after.is_valid():
		var f := _after
		_after = Callable()
		f.call()


## En la primera página de la pausa o de una quedada: atrás es volver a conducir
func _at_root() -> bool:
	return game != null and stack.size() == 1 and (stack[0] == page_pause or stack[0] == meets.page_list or talk.root())


func resume() -> void:
	get_tree().paused = false
	if game: game.held = false
	stack.clear()
	_rebuild()
	get_viewport().gui_release_focus()


func restart() -> void:
	if game is Roam:
		if game.session is StreetDrag:
			talk.again()
			return
		if game.session is MeetDrag:
			meets.again()
			return
		if game.session is DragSession:
			drag.again()
			return
		if game.session is OutlawSession:      # otra apuesta, no la misma
			go(outlaw.page_race.bind((game as Roam).race.id))
			return
		street_race((game as Roam).race.id, (game as Roam).race_level)
		return
	if game.skill:      # una prueba de habilidad vuelve a empezar al instante
		cups.again()
		return
	play(game.cfg.duplicate())


## Empieza una partida, cerrando antes la que haya
func play(cfg: Dictionary) -> void:
	if game:
		_close_game()
		await get_tree().process_frame
	start(cfg)


func quit_to_menu() -> void:
	if game and game.skill is Lesson:
		leave_game(school.pages(game.cfg.skill))
		return
	if game and (game.cfg.has("cup") or game.cfg.has("skill")):      # de una competición se vuelve a su ficha
		leave_game(cups.pages(game.cfg.get("cup", game.cfg.get("skill", ""))))
		return
	if game and game.cfg.has("practice"):
		practice.leave()
		return
	if game and game.cfg.has("stage"):
		leave_game(rally.pages_after(game.cfg))
		return
	var trial: bool = game != null and bool(game.cfg.trial) and trial_from != ""
	var notes := _close_game()
	_scale_ui()
	stack.clear()
	if trial and trial_from.begins_with("#"):      # de vuelta al taller después de probar el coche que se está arreglando
		trial_from = ""
		stack = shop.base(shop.p())
		if not shop.p().has("client"):
			stack.append(shop.page_work)
			stack.append(shop.page_papers)
		_rebuild()
		return
	_open_showroom()
	if trial:
		stack = [page_home, dealer.page_dealer]
		dealer.sel = trial_from
		go(dealer.page_car.bind(trial_from))
	else: go(page_home)
	trial_from = ""
	_tell(notes)


## Lo que ha pasado al cerrar: un logro, un desafío… o que te han quitado el coche
func _tell(notes: Array) -> void:
	if notes.is_empty(): return
	toast((Loc.f("%s  ·  +%s", [notes[0][0], Career.fmt(int(notes[0][1]))])) if int(notes[0][1]) > 0 else String(notes[0][0]))


## Cierra la sesión y devuelve los desafíos y logros que se hayan completado al sumar los kilómetros
func _close_game() -> Array:
	get_tree().paused = false
	if game == null: return []
	if game is Roam: (game as Roam).forfeit()
	remove_child(game)
	var notes := game.notices
	game.queue_free()
	game = null
	return notes


func page_pause() -> void:
	if game.online:
		net.page_pause()
		return
	if game is Roam:
		roam.page_pause()
		return
	if game.cfg.has("practice"):
		practice.page_pause()
		return
	if game.cfg.has("stage"):
		rally.page_pause()
		return
	_dim()
	var v := _panel(480, "Pausa")
	_gap(v)
	v.add_child(Kit.button("Continuar", resume, 32, true))
	v.add_child(Kit.button("Volver a empezar", restart, 32))
	v.add_child(replays.button(32, "todo"))
	v.add_child(photo.button(32))
	v.add_child(Kit.button("Ajustes", go.bind(page_settings), 32))
	v.add_child(Kit.button(("Volver al taller" if trial_from.begins_with("#") else "Volver al concesionario") if game.cfg.trial and trial_from != "" else "Salir al menú", quit_to_menu, 32))
	_gap(v)


func _dim() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.012, 0.016, 0.55)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layer.add_child(bg)


func _title_of(pos: int) -> String:
	if game.session.rule == Cups.TEAM:
		var l: Array = _results.filter(func(r: Dictionary) -> bool: return r.finished).map(func(r: Dictionary) -> Car: return r.car)
		return "¡Gana tu equipo!" if game.session.book.winner(l) == 0 else "Pierde tu equipo"
	return Loc.f("Has terminado %dº", pos) if pos > 1 else "¡Victoria!"


## Marcador de una carrera por equipos
func _team_row(c: VBoxContainer) -> void:
	var l: Array = _results.filter(func(r: Dictionary) -> bool: return r.finished).map(func(r: Dictionary) -> Car: return r.car)
	var bk: RaceRules = game.session.book
	var p := bk.points(l)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 24)
	c.add_child(h)
	for q in [[Loc.f("%s  %d", [RaceRules.TEAMS[0], p[0]]), RaceRules.TEAM_COL[0]], ["Gana tu equipo" if bk.winner(l) == 0 else "Gana el otro equipo", Kit.TXT], [Loc.f("%d  %s", [p[1], RaceRules.TEAMS[1]]), RaceRules.TEAM_COL[1]]]:
		h.add_child(Kit.label(q[0], 30, q[1], "Black"))


func page_results() -> void:
	if game.session is DragSession:
		drag.page_slip()
		return
	if game.session is StreetDrag:
		talk.page_drag_end()
		return
	if game.session is MeetDrag:
		meets.page_duel_end()
		return
	if game.cfg.has("stage") and not game.online:
		rally.page_result()
		return
	_dim()
	var pos := 0
	for i in _results.size():
		if _results[i].player: pos = i + 1
	var v := _panel(minf(1180.0, size.x - 2.0 * margin() - 2.0 * _safe()), _title_of(pos), game.track.data.name if game.cfg.has("stage") else Loc.f("%s · %s", [track_info.name, CupPages.RULES[game.session.rule] if CupPages.RULES.has(game.session.rule) else Career.n_of(int(game.cfg.laps), "vuelta", "vueltas")]) if not game is Roam else Loc.f("%s · nivel %s", [game.race.name, StreetSession.LEVELS[game.race_level][0]]))
	var c := _scroll(v)
	if game.session.rule == Cups.TEAM: _team_row(c)
	var lead: float = _results[0].time
	var fast := INF
	for r in _results:
		if r.best > 0.0: fast = minf(fast, r.best)
	for i in _results.size():
		var r: Dictionary = _results[i]
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACC, 0.24) if r.player else Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 12))
		c.add_child(p)
		var h := HBoxContainer.new()
		p.add_child(h)
		if r.has("team"):
			var tg := ColorRect.new()
			tg.color = RaceRules.TEAM_COL[r.team]
			tg.custom_minimum_size = Vector2(8, 0)
			h.add_child(tg)
		var less := int(_results[0].laps) - int(r.laps)
		var t: String = r.note if r.has("note") else ("Abandona" if r.get("out", false) else "Sin clasificar") if not r.finished else LapTimer.fmt(r.time) if i == 0 else ("+" + Loc.n_of(less, "vuelta", "vueltas") if less > 0 else Loc.f("+%.3f", (r.time - lead)))
		for q in [[str(i + 1), 60, "Black", Kit.TXT], [r.name, 250, "Bold", Kit.TXT], [r.model, 260, "Medium", Kit.DIM], [t, 200, "Bold", Kit.TXT], [LapTimer.fmt(r.best), 170, "Medium", Kit.BEST if r.best > 0.0 and r.best <= fast else Kit.DIM], [Loc.f("+%d s", int(r.penalty)) if r.penalty > 0.0 else "", 80, "Medium", Color(1, 0.75, 0.2)]]:
			var l := Kit.label(q[0], 25, q[3], q[2])
			l.custom_minimum_size.x = q[1]
			h.add_child(l)
	if game.online: v.add_child(Kit.label("Con amigos se corre por gusto: aquí no hay premios ni gastos.", 20, Kit.DIM))
	if not game.session.reward.is_empty():
		v.add_child(replays.button(24))
		v.add_child(Kit.button(Loc.f("Ver premios · %s", Career.fmt(int(game.session.reward.total))), go.bind(career.page_rewards), 28, true))
		return
	var h2 := HBoxContainer.new()
	v.add_child(h2)
	for b in [replays.button(28), Kit.button("Volver a la sala", net.back_to_room, 28, true)] if game.online else [replays.button(28), Kit.button("Repetir la carrera", restart, 28), Kit.button("Seguir conduciendo", roam.keep_driving, 28, true)] if game is Roam else [replays.button(28), Kit.button("Repetir la carrera", restart, 28, true), Kit.button("Salir al menú", quit_to_menu, 28)]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		h2.add_child(b)
