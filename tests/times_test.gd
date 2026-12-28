extends "res://tests/cloud_test.gd"
## La tabla mundial con el juego de verdad: A corre una vuelta y un tramo de rally y se publican; B los ve, reta a su fantasma y lo supera.
var log_ := []


func _go(cfg: Dictionary) -> void:
	m.start(cfg)
	await _ready_game()


func _ready_game() -> void:
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run and m._loading == null, 60.0), "en pista")
	m.game.session.message.connect(func(t: String, _k: String) -> void: log_.append(t))


func _laps(n: int, skill: float) -> void:
	var ses: RaceSession = m.game.session
	var lt: LapTimer = ses.timers[ses.player]
	var got_ := []
	ses._give_ai(ses.player, skill, 0.3, 1.0, 3)
	lt.lap_completed.connect(func(t: float, v: bool, _s: Array) -> void: got_.append([t, v]))
	await until(func() -> bool: return got_.size() >= n, 100.0)
	print("     vueltas ", got_)
	ok(got_.any(func(q: Array) -> bool: return q[1]), "alguna vuelta válida")


func _a_corre() -> void:
	Cloud.world_said.connect(func(t: String) -> void: print("     dice: ", t))
	SaveGame.new_game()
	SaveGame.data.money = 900000
	Career.buy("solenne_pico", 1)
	Career.current().plate = "HOLA"
	m.go(m.saves.page_saves)
	await frames()
	await press("Crear una cuenta")
	ok(await until(idle), "cuenta creada")
	m.stack = [m.page_home]
	m.pick_circuit("desierto")
	m.go(m.page_setup.bind(RaceSession.Mode.TIME_TRIAL))
	await frames()
	await press("Tabla mundial")
	ok(await until(func() -> bool: return says("Nadie ha marcado"), 8.0) and m.times.track == "desierto" and m.times.cls != "", "tabla vacía de mi circuito y mi clase (%s)" % m.times.cls)
	await press("Todas")
	await press("Participar")
	ok(says("Cualquiera verá tu apodo"), "explica qué se publica")
	m.times._alias = "puto amo"
	await press("Participar")
	ok(await until(func() -> bool: return says("no se puede usar"), 8.0) and not WorldTimes.on(), "un apodo feo no pasa")
	m.times._alias = "Ana"
	await press("Participar")
	ok(await until(func() -> bool: return WorldTimes.on() and says("Aún no tienes ningún tiempo"), 8.0), "apuntada, sin tiempos todavía")
	var cfg := Game.default_config()
	cfg.merge({"mode": RaceSession.Mode.TIME_TRIAL, "weather": 0}, true)
	await _go(cfg)
	ok(m.game.session.world_cls != "" and m.game.session.chased.is_empty(), "la vuelta cuenta para la clase " + m.game.session.world_cls)
	await _laps(2, 0.92)
	ok(await until(func() -> bool: return WorldTimes.data().best.size() == 1 and WorldTimes.data().pend.is_empty(), 10.0), "se publica sola: %s" % WorldTimes.data().best)
	m.pause()
	await frames()
	m.quit_to_menu()
	await frames()
	# un tramo de rally sin conexión
	Career.buy("norrland_rask", 1)
	SaveGame.data.current = Career.garage().size() - 1
	var url := Cloud.url
	Cloud.url = "http://127.0.0.1:9"
	cfg = Rally.loose_cfg("cortijo", 0, 12.0, Career.current())
	cfg.autopilot = {"skill": 0.9}
	await _go(cfg)
	await until(func() -> bool: return m.game.session.state == RaceSession.State.FINISHED, 100.0)
	print("     ", log_.slice(-4), " sanción ", m.game.session.penalties[m.game.player], " clase ", m.game.session.world_cls)
	await frames(200)
	ok(WorldTimes.data().pend.size() == 1, "sin conexión, el tramo espera en la partida")
	Cloud.url = url
	m.quit_to_menu()
	WorldTimes.flush()
	ok(await until(func() -> bool: return WorldTimes.data().best.size() == 2 and WorldTimes.data().pend.is_empty(), 10.0), "al volver la red, se publica: %s" % WorldTimes.data().best)
	m.times.open("tramo_cortijo")
	ok(await until(func() -> bool: return says("Ana"), 8.0), "y está en la tabla del tramo")
	await press("Mis puestos")
	ok(await until(func() -> bool: return says("Clase") and says("de 1 piloto"), 8.0), "mis puestos")
	share("ana", WorldTimes.data().best)


func _b_reta() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 900000
	Career.buy("tarvos_vento", 1)
	m.stack = [m.page_home]
	m.times.open("desierto")
	ok(await until(func() -> bool: return says("Ana"), 8.0) and says("Solenne"), "sin cuenta ya se ve la tabla, con Ana y su coche")
	await press("Retar")
	await _ready_game()
	var ses: RaceSession = m.game.session
	ok(ses.chased.name == "Ana" and ses.chased.car == "solenne_pico" and ses.chased.look.plate != "HOLA", "contra Ana, con su coche y sin su matrícula")
	ok(ses.ghost_ref.size() == ses.chased.ghost.size() and absf(ses.ghost_ref.size() / 70.0 - int(ses.chased.ms) / 1000.0) < 0.5, "su fantasma dura lo que su vuelta")
	var seen := [0, 0.0]
	var watch := func() -> void:
		if m.game and m.game.ghost.visible: seen[0] += 1
		var x: Variant = ses.ghost_at(ses.timers[ses.player].time)
		if x != null: seen[1] = maxf(seen[1], absf(m.game.track.data.project((x as Transform3D).origin).y))
	get_tree().process_frame.connect(watch)
	await _laps(1, 0.97)
	get_tree().process_frame.disconnect(watch)
	ok(seen[0] > 100 and seen[1] < 12.0, "el fantasma se ve y va por la pista (desvío máximo %.1f m)" % seen[1])
	ok(log_.any(func(t: String) -> bool: return "superas a Ana" in t), "avisa al superarla: %s" % [log_])
	ok(ses.ghost_ref.size() == ses.chased.ghost.size(), "y el fantasma sigue siendo el suyo")
	ok(WorldTimes.data().pend.is_empty(), "sin apuntarse no se publica nada")
	var rec := SaveGame.get_record("desierto", "tarvos_vento", false)
	ok(rec.get("ghost", []).size() > 300 and String(rec.get("cls", "")) != "", "mi récord guarda mi vuelta y su clase (%s)" % rec.get("cls", ""))
	m.quit_to_menu()
	await frames()
	m.times.open("desierto")
	await frames()
	await press("Participar")
	ok(says("Hace falta tener la partida en la nube"), "para publicar hace falta cuenta, y lo dice")
	Cloud.create()
	ok(await until(idle), "cuenta creada")
	m.stack = [m.page_home]
	m.times.open("desierto")
	await frames()
	await press("Participar")
	m.times._alias = "Bea"
	await press("Participar")
	ok(await until(func() -> bool: return WorldTimes.data().best.size() == 1, 10.0), "al apuntarse se publica el récord que ya tenía")
	m.stack = [m.page_home]
	m.times._got.clear()
	m.times.open("desierto")
	ok(await until(func() -> bool: return says("Bea  ·  tú") and says("Ana") and says("2 pilotos"), 8.0), "las dos en la tabla")


func _a_borra() -> void:
	ok(await until(idle, 8.0) and WorldTimes.on(), "sigue apuntada al abrir otra vez")
	m.times.open("desierto")
	await frames()
	await press("Mis puestos")
	await press("Salir de la tabla")
	await press("Borrar mis tiempos")
	ok(await until(func() -> bool: return not WorldTimes.on(), 8.0), "fuera")
	m.stack = [m.page_home]
	m.times.open("desierto")
	ok(await until(func() -> bool: return says("Bea"), 8.0) and not says("Ana"), "ya no sale en la tabla")
	ok(SaveGame.get_record("desierto", "solenne_pico", false).size() > 0, "su récord sigue en la partida")
