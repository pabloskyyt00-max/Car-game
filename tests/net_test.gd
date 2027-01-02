extends Node
## Una copia del juego dentro de una prueba en red. Varias a la vez, cada una en su proceso, juegan la misma partida:
##   rol=crea|entra  sala=<archivo con el código>  prueba=carrera|paseo  gente=N  lag=segundos  perdida=0..1  nombre=X  registro=<archivo>
var m: Control
var arg := {}
var fails := 0
var log_: FileAccess
var done := false
var _t := 0.0
var _start := 0


func ok(c: bool, t: String) -> void:
	if not c: fails += 1
	print("%s  %s: %s" % ["bien" if c else "MAL ", arg.nombre, t])


func _ready() -> void:
	_start = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		var q := a.split("=", true, 1)
		arg[q[0]] = q[1] if q.size() > 1 else ""
	Settings.data.net_name = arg.nombre
	if arg.get("prueba", "") == "andar": SaveGame.data.avatar = {"body": 3, "top": 5}
	Net.lag = float(arg.get("lag", "0"))
	Net.loss = float(arg.get("perdida", "0"))
	if arg.has("registro"): log_ = FileAccess.open(arg.registro, FileAccess.WRITE)
	if arg.has("coche"):
		SaveGame.data.money = 9000000
		Career.buy(arg.coche, 1)
		if arg.has("motor"): Engines.fit(1, arg.motor, -1)
	if arg.has("feo"):      # lo que mandaría un juego retocado
		var l: Dictionary = Career.current().get("look", {}) if Career.current().size() else {}
		if Career.current().is_empty(): Career.buy("tarvos_vento" if SaveGame.data.money > 900000 else Practice.BASIC, 1)
		Career.current().look = l
		l.plate = "PU7A"
		var a := Vinyl.layer(Vinyl.TEXT)
		a.t = "MIERDA"
		l.art = Vinyl.encode([a, Vinyl.layer(0)])
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(1600, 900)
	for i in 4: await get_tree().process_frame
	Net.closed.connect(func(w: String) -> void: print("     %s: sala cerrada «%s»" % [arg.nombre, w]))
	m.go(m.net.page_net)
	if arg.has("tarde"): await get_tree().create_timer(float(arg.tarde)).timeout
	if arg.rol == "reune": Net.meet("TEAMX")
	elif arg.rol == "publica": await _open_room()
	elif arg.rol == "crea": await _host()
	else: await _guest()
	if arg.has("elige"): Net.pick = arg.elige
	Net.update_me()
	await get_tree().create_timer(0.5).timeout
	_was = _wallet()
	await call("_" + arg.prueba)
	_same_wallet()
	print("     %s: %.0f s · enviado %.1f kB · recibido %.1f kB" % [arg.nombre, (Time.get_ticks_msec() - _start) / 1000.0, Net.sent / 1000.0, Net.received / 1000.0])
	print("fin %s fallos %d" % [arg.nombre, fails])
	get_tree().quit(1 if fails > 0 else 0)


func until(f: Callable, secs: float) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		if f.call(): return true
		await get_tree().process_frame
	return f.call()


func _press(t: String) -> bool:
	for b in m.layer.find_children("*", "Button", true, false):
		if b.text.begins_with(t) and b.is_visible_in_tree():
			b.pressed.emit()
			return true
	print("     no hay botón «%s»" % t)
	return false


## Lo que no puede cambiar por jugar con amigos: dinero, experiencia, carreras, récords, retos y el coche del garaje
func _wallet() -> String:
	var d: Dictionary = SaveGame.data
	var st: Dictionary = d.stats.duplicate()
	st.erase("time")
	var g: Array = d.garage.map(func(c: Dictionary) -> Array: return [c.id, c.km, c.dmg, c.sets])
	return JSON.stringify([d.money, d.get("xp", 0), st, g, d.world.get("medals", {}), d.world.get("boards", []), d.world.get("roads", ""), d.get("records", {}).size()])


var _was := ""


func _same_wallet() -> void:
	ok(_wallet() == _was, "ni dinero, ni experiencia, ni kilómetros, ni desgaste (%s)" % Career.fmt(Career.money()))
	if _wallet() != _was: print("     antes %s\n     ahora %s" % [_was, _wallet()])


## Sala del equipo: todos pulsan a la vez, sin saber quién la abre; si se va quien la abrió, los demás vuelven a encontrarse
func _reunion() -> void:
	ok(await until(func() -> bool: return Net.active() and Net.players.size() == int(arg.gente), 40.0), "%d juntos en la sala %s, soy %s" % [Net.players.size(), Net.code, "quien la ha abierto" if Net.is_host() else "invitado"])
	await get_tree().create_timer(2.0).timeout
	if Net.is_host():
		Net.leave()
		return
	ok(await until(func() -> bool: return not Net.active(), 15.0), "quien la abrió se va")
	Net.meet("TEAMX")
	ok(await until(func() -> bool: return Net.active() and Net.players.size() == int(arg.gente) - 1, 45.0), "los demás se reencuentran: %d, soy %s" % [Net.players.size(), "quien la ha abierto" if Net.is_host() else "invitado"])
	await get_tree().create_timer(3.0).timeout


## La primera vez salen las normas; al aceptarlas sigue con lo que se había pedido
func _rules() -> void:
	if Safety.agreed(): return
	for i in 3: await get_tree().process_frame
	ok(m.stack[-1] == m.safety.page_rules and not Net.active(), "antes, las normas")
	_press("Acepto las normas")


func _host() -> void:
	_press("Crear una sala")
	await _rules()
	ok(await until(Net.active, 15.0), "sala abierta")
	var f := FileAccess.open(arg.sala + ".tmp", FileAccess.WRITE)
	f.store_string(Net.code)
	f.close()
	DirAccess.rename_absolute(arg.sala + ".tmp", arg.sala)
	ok(await until(func() -> bool: return Net.players.size() == int(arg.get("espera", arg.gente)), 40.0), "han entrado %d de %s" % [Net.players.size(), arg.gente])
	await get_tree().create_timer(2.5).timeout


func _guest() -> void:
	await until(func() -> bool: return FileAccess.file_exists(arg.sala), 20.0)
	m.net._code = FileAccess.get_file_as_string(arg.sala).to_lower()
	_press("Entrar")
	await _rules()
	ok(await until(Net.active, 30.0), "dentro de la sala %s como %s" % [Net.code, Net.players.get(Net.me, {}).get("name", "?")])


func _physics_process(_dt: float) -> void:
	if m == null or m.game == null or not m.game.ready_to_run or log_ == null or Engine.get_physics_frames() % 4 != 0: return
	var g: Game = m.game
	var p := g.player.global_position
	log_.store_line("yo %d %.4f %.3f %.3f %.3f %.2f" % [Net.me, Net.tick(), p.x, p.y, p.z, g.player.speed])
	for id in g.mates:
		var c: RemoteCar = g.mates[id]
		var q := c.global_position
		if c.visible or c._t >= 0.0: log_.store_line("el %d %.4f %.3f %.3f %.3f %.3f" % [id, Net.tick(), q.x, q.y, q.z, c.fresh])


func _carrera() -> void:
	if Net.is_host():
		Net.set_room("mode", 1)
		Net.set_room("track", arg.get("pista", "valdoria"))
		Net.set_room("laps", 1)
		Net.set_room("car", arg.get("modelo", ""))
		Net.set_room("weather", 4)
		_press("Empezar")
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run, 60.0), "partida cargada")
	var g: Game = m.game
	if g == null: return
	var s: NetSession = g.session
	ok(g.cars.size() == int(arg.gente), "%d coches en parrilla" % g.cars.size())
	s._give_ai(g.player, float(arg.get("nivel", "0.9")), 0.4, 0.9, 7)
	ok(await until(func() -> bool: return s.state == RaceSession.State.RUNNING, 60.0), "semáforo en verde")
	print("     %s: salida a las %.3f, desfase de reloj local %.3f" % [arg.nombre, Net.now(), Net._off])
	if arg.has("abandona"):
		await get_tree().create_timer(float(arg.abandona)).timeout
		m.pause()
		ok(g.held and not get_tree().paused, "la pausa no para la partida")
		await until(func() -> bool: return g.player.speed < 0.5, 25.0)
		s.ai.erase(g.player)
		ok(await until(func() -> bool: return g.player.speed < 0.5, 25.0), "el coche se detiene con el menú abierto")
		ok(_press("Volver a la sala"), "vuelve a la sala")
		for i in 5: await get_tree().process_frame
		ok(m.game == null and Net.active(), "en la sala, sin partida")
		ok(await until(func() -> bool: return not Net.running, 150.0), "la carrera acaba para los demás")
		return
	ok(await until(func() -> bool: return s.state == RaceSession.State.FINISHED, 200.0), "carrera terminada")
	var res := []
	for r in m._results: res.append("%s %s %s" % [Settings.data.net_name if r.player else r.name, "%.3f" % r.time if r.finished else ("abandona" if r.out else "sin acabar"), r.laps])
	print("RESULTADO ", " | ".join(res))
	ok(s.reward.is_empty() and not s.official, "sin premios")
	print("     %s: premio %s · vueltas de los demás %s · chocado %d veces" % [arg.nombre, s.reward.get("total", "ninguno"), s.cars.map(func(c: Car) -> int: return s.timers[c].lap), s.hits])
	for i in 5: await get_tree().process_frame
	if not s.reward.is_empty(): _press("Ver premios")
	for i in 5: await get_tree().process_frame
	ok(_press("Volver a la sala"), "botón para volver a la sala")
	for i in 5: await get_tree().process_frame
	ok(m.game == null and Net.active() and not Net.running, "de vuelta en la sala")
	await get_tree().create_timer(3.0).timeout


## J1 bloquea a J2 y deja de ver lo suyo; luego lo bloquea el anfitrión: fuera, y no vuelve a entrar
func _bloqueo() -> void:
	var find := func(n: String) -> int:
		for id in Net.players: if Net.players[id].name == n: return id
		return 0
	var bad := int(find.call("J2"))
	ok(Net.players.values().all(func(p: Dictionary) -> bool: return Safety.is_pid(p.pid)) and Net.players.values().map(func(p: Dictionary) -> String: return p.pid).size() == int(arg.gente), "cada cual con su número")
	if arg.nombre != "J2": ok(Net.players[bad].look.plate == "" and String(Net.players[bad].look.art).length() > 8 and Vinyl.decode(Net.players[bad].look.art).size() == 1, "la matrícula y el rótulo feos no llegan; el resto del dibujo, sí")
	if arg.nombre == "J1":
		await get_tree().process_frame
		ok(_press("···"), "opciones junto al nombre")
		m.stack.pop_back()
		m.go(m.safety.page_person.bind(m.net._person(bad)))
		await get_tree().process_frame
		ok(_press("Bloquear"), "botón para bloquear")
		await get_tree().process_frame
		ok(Net.players[bad].name == Safety.HIDDEN and Net.players[bad].look.art == "" and m.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == Safety.HIDDEN), "sale como «%s», sin vinilos" % Net.players[bad].name)
		ok(await until(func() -> bool: return Net.players.size() == 2, 20.0), "y el anfitrión lo echa")
		await get_tree().create_timer(9.0).timeout
		ok(Net.players.size() == 2, "no vuelve")
	elif arg.nombre == "J2":
		var why := [""]
		Net.closed.connect(func(w: String) -> void: why[0] = w)
		ok(await until(func() -> bool: return not Net.active(), 25.0) and "sacado" in why[0], "me echan: " + why[0])
		for i in 3: await get_tree().process_frame
		m.net._join()
		ok(await until(func() -> bool: return "No puedes" in why[0], 25.0) and not Net.active(), "y no puedo volver: " + why[0])
	else:
		await get_tree().create_timer(5.0).timeout
		m.go(m.safety.page_person.bind(m.net._person(bad)))
		await get_tree().process_frame
		ok(_press("Bloquear"), "lo bloquea el anfitrión")
		ok(await until(func() -> bool: return not Net.players.has(bad), 5.0), "fuera")
		await get_tree().create_timer(12.0).timeout
		ok(Net.players.size() <= 2, "no ha vuelto")


## Entrenamiento libre: se sale de boxes, se rueda y la tabla de vueltas es la misma para todos
func _entreno() -> void:
	if arg.has("tarde"):
		ok(Net.running and Net.open_ended(), "la sala avisa de que hay un entrenamiento")
		for i in 4: await get_tree().process_frame
		ok(_press("Salir a pista"), "botón para entrar con él empezado")
	elif Net.is_host():
		Net.set_room("mode", Net.Play.FREE)
		Net.set_room("track", "desierto")
		Net.set_room("weather", 0)
		_press("Empezar")
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run, 60.0), "entrenamiento cargado")
	var g: Game = m.game
	if g == null: return
	var s: NetSession = g.session
	ok(g.player.spec.id == arg.get("elige", arg.get("coche", Practice.BASIC)) and s.mode == RaceSession.Mode.PRACTICE, "salgo con %s" % g.player.spec.display_name())
	ok(s.track.data.in_pit(g.player.track_s, g.player.track_lat) and s.pit[g.player].stops == 0, "desde boxes, hueco %d" % int(Net.players[Net.me].slot))
	ok(await until(func() -> bool: return g.mates.size() == int(arg.gente) - 1, 40.0), "veo a %d" % g.mates.size())
	for i in 20: await get_tree().physics_frame
	var c := g.player
	if Net.is_host():      # sale de boxes conduciendo, a 60 por hora y por su carril
		g.set_physics_process(false)
		var t0 := Time.get_ticks_msec()
		while c.track_s < 640.0 and Time.get_ticks_msec() - t0 < 60000:
			var td := s.track.data
			var want := td.pit_lane_lat(c.track_s) if c.track_s < 500.0 else lerpf(td.pit_lane_lat(500.0), 2.0, clampf((c.track_s - 500.0) / 90.0, 0.0, 1.0))
			var l := c.to_local(td.frame(c.track_s + 16.0, want).origin)
			c.input.analog_steer = true
			c.input.steer = clampf(atan2(l.x, -l.z) * 2.0, -1.0, 1.0)
			c.input.throttle = 1.0 if c.speed < 19.0 else 0.0
			c.input.brake = 0.0
			g._net_step()
			await get_tree().physics_frame
		ok(absf(c.track_lat) < 9.0 and s.hits == 0, "ha salido de boxes por su pie (a %.1f m del centro, %d golpes)" % [c.track_lat, s.hits])
		g.set_physics_process(true)
	s._give_ai(c, 0.9, 0.3, 0.9, 7)
	c.place(s.track.data.frame(s.track.data.start_s - 160.0, 0.0, 0.02), 30.0)
	c.track_s = s.track.data.start_s - 160.0
	s.timers[c].reset(c.track_s)
	ok(await until(func() -> bool: return s.timers[c].lap >= 2, 100.0), "vuelta completa: %s" % LapTimer.fmt(s.timers[c].best))
	ok(await until(func() -> bool: return s.board().size() == int(arg.gente), 60.0), "todos en la tabla")
	print("TABLA %s %s" % [arg.nombre, s.board().map(func(q: Array) -> String: return "%s %s" % [Settings.data.net_name if q[2] else q[0], q[1]])])
	await get_tree().create_timer(2.0).timeout
	m.pause()
	for i in 3: await get_tree().process_frame
	ok(_press("Coche nuevo"), "arreglar gratis")
	if Net.is_host():
		await get_tree().create_timer(3.0).timeout
		ok(_press("Terminar la partida"), "termina para todos")
	ok(await until(func() -> bool: return m.game == null, 20.0), "de vuelta en la sala")
	await get_tree().create_timer(1.0).timeout


## Tramo de rally: salidas escalonadas, se ven sin tocarse, y la clasificación es la misma para todos
func _tramo() -> void:
	if Net.is_host():
		Net.set_room("mode", Net.Play.STAGE)
		Net.set_room("stage", arg.get("tramo", "cala"))
		Net.set_room("weather", 0)
		_press("Empezar")
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run, 60.0), "tramo cargado")
	var g: Game = m.game
	if g == null: return
	var s: NetRally = g.session
	s.autopilot = {"skill": float(arg.get("nivel", "0.9"))}
	var k := s.slots.find(Net.me)
	print("     %s: sale el %d con %s (%s, jaula %s)" % [arg.nombre, k + 1, g.player.spec.display_name(), g.player.spec.compound, g.cfg.tune.rally.get("kit", 0)])
	ok(g.player.spec.id == arg.get("espero", Rally.SCHOOL), "coche con jaula")
	ok(await until(func() -> bool: return not s._go.is_empty(), 60.0), "hay hora de salida")
	ok(g.mates.values().all(func(c: RemoteCar) -> bool: return c.veiled and not c.solid), "los demás, en la cola")
	ok(await until(func() -> bool: return s.state == RaceSession.State.RUNNING, 60.0), "salgo")
	ok(absf(Net.now() - s.at(Net.me)) < 0.3, "a mi hora (%.0f s después del primero)" % (s.at(Net.me) - float(s._go.go)))
	ok(s.slots.all(func(id: int) -> bool: return id == Net.me or not g.mates.has(id) or g.mates[id].veiled == (s.slots.find(id) > k)), "veo a los que ya han salido y no a los que esperan")
	await get_tree().create_timer(18.0 - 3.0 * k).timeout
	var lt: StageTimer = s.timers[g.player]
	ok(absf(lt.time - (Net.now() - s.at(Net.me))) < 0.15, "el crono va con el reloj de la sala: %.2f" % lt.time)
	g.player.place(s.sd.frame(s.sd.finish - 260.0, 0.0, 0.1), 15.0)      # el tramo entero dura tres minutos: se salta el medio
	g.player.track_s = s.sd.finish - 260.0
	ok(await until(func() -> bool: return lt.done, 60.0), "meta: %s" % LapTimer.fmt(lt.last))
	ok(await until(func() -> bool: return s.state == RaceSession.State.FINISHED, 60.0), "acaba cuando llegan todos")
	print("RESULTADO ", " | ".join(m._results.map(func(r: Dictionary) -> String: return "%s %.3f +%d" % [Settings.data.net_name if r.player else r.name, r.time, r.penalty])))
	ok(s.reward.is_empty() and not s.official, "sin premios")
	for i in 5: await get_tree().process_frame
	ok(_press("Volver a la sala"), "botón para volver a la sala")
	for i in 5: await get_tree().process_frame
	ok(m.game == null and Net.active() and not Net.running, "de vuelta en la sala")
	await get_tree().create_timer(2.0).timeout


## Cada coche ajeno lleva el motor que dice su dueño: potencia, sonido y número de cilindros
func _hearts(g: Game) -> void:
	for id in g.mates:
		var c: RemoteCar = g.mates[id]
		var e := String(Net.players[id].look.get("eng", ""))
		var d := Engines.base(c.spec.id, e)
		ok(c.spec.sound_bank == d.sound_bank and roundi(c.spec.peak_power().x) >= roundi(d.peak_power().x) and c.spec.swapped == e, "%s lleva %s: %d CV, suena a %s" % [c.driver_name, Engines.name_of(e) if e != "" else "el de serie", c.spec.peak_power().x, c.spec.sound_bank])


func _paseo() -> void:
	var g: Roam
	if Net.is_host():
		Net.set_room("mode", 0)
		Net.set_room("weather", 5)
		Net.set_room("start", int(arg.get("inicio", "1")))
		_press("Empezar")
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run, 60.0), "paseo cargado")
	g = m.game
	if g == null: return
	ok(await until(func() -> bool: return g.mates.size() == int(arg.gente) - 1, 30.0), "veo a %d jugadores" % g.mates.size())
	_hearts(g)
	await get_tree().create_timer(2.0 + 2.5 * int(Net.players[Net.me].slot)).timeout
	g.pilot = true
	await get_tree().create_timer(float(arg.get("segundos", "20"))).timeout
	if not is_instance_valid(g): return      # el anfitrión ya ha terminado la partida
	print("CIELO %s hora %.4f nubes %.3f lluvia %.3f mojado %.3f a %.1f" % [arg.nombre, g.atmo.hour, g.atmo.cover, g.atmo.rain, g.atmo.wetness, Net.now() - float(g.cfg.t0)])
	var named: Array = g.mate_dots().filter(func(q: Array) -> bool: return q.size() > 2).map(func(q: Array) -> String: return str(q[2]))      # en el mapa hay más puntos: retadores, encargos, policía
	ok(g.mates.values().all(func(c: RemoteCar) -> bool: return c.driver_name in named), "todos en el mapa")
	g.pilot = false
	if Net.is_host():
		await get_tree().create_timer(12.0).timeout
		_press_pause("Terminar la partida")
		ok(await until(func() -> bool: return m.game == null, 5.0), "partida terminada para todos")
		await get_tree().create_timer(3.0).timeout
		Net.leave()
		ok(not Net.active() and m.stack[-1] == m.net.page_net, "sala cerrada")
		return
	var id: int = g.mates.keys()[0]
	m.pause()
	for i in 3: await get_tree().process_frame
	ok(_press("Ir con"), "botón para ir con otro")
	ok(await until(func() -> bool: return g.ready_to_run and m._loading == null, 15.0), "viaje hecho")
	await get_tree().create_timer(1.0).timeout
	ok(g.mates.has(id) and g.player.global_position.distance_to(g.mates[id].global_position) < 60.0, "a %.0f m del otro" % (g.player.global_position.distance_to(g.mates[id].global_position) if g.mates.has(id) else -1.0))
	ok(await until(func() -> bool: return m.game == null, 40.0), "el anfitrión la termina")
	ok(Net.active(), "sigo en la sala")
	ok(await until(func() -> bool: return not Net.active(), 40.0), "la sala se cierra")


## Los amigos se juntan en una quedada: ven los mismos coches, votan al mejor y nadie gana ni gasta nada
func _quedada() -> void:
	if Net.is_host():
		Net.set_room("mode", 0)
		Net.set_room("start", 1)
		_press("Empezar")
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run and m._loading == null, 60.0), "paseo cargado")
	var g: Roam = m.game
	if g == null: return
	ok(await until(func() -> bool: return g.mates.size() == int(arg.gente) - 1, 30.0), "veo a %d jugadores" % g.mates.size())
	var o: Dictionary = g.meets.open[0]
	m.roam_travel(g.meets.gate(o))
	await get_tree().process_frame
	ok(await until(func() -> bool: return g.ready_to_run and m._loading == null and g.meets.live.has(o.key), 25.0), "viaje a la quedada")
	var x: Meet = g.meets.live[o.key]
	print("QUEDADA %s" % JSON.stringify([o.key, o.theme, x.guests.map(func(w: Dictionary) -> Array: return [w.who, w.car.id, w.car.look])]).sha256_text().left(16))
	m.meets.enter(x)
	for i in 3: await get_tree().process_frame
	ok(m.stack.size() == 1 and g.held, "dentro de la quedada")
	var txt: String = " ".join(m.layer.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	ok(not "lo vende" in txt and not "puntos de estilo" in txt, "sin precios ni concurso con dinero")
	m.meets._look(0)
	m.go(m.meets.page_car)
	await get_tree().process_frame
	var bs: Array = m.layer.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	ok(not bs.any(func(t: String) -> bool: return t.begins_with("Hablar del precio") or t.begins_with("Ofrecer") or t.begins_with("Picarse") or t == "¿Lo vendes?"), "la ficha no deja comprar ni picarse")
	m.back()
	await get_tree().process_frame
	ok(_press("Votar al mejor"), "botón de votar")
	await get_tree().process_frame
	Net.send_vote(Net.me)
	await get_tree().create_timer(1.0).timeout
	ok(not Net.votes.has(Net.me), "votarse a uno mismo no vale")
	await get_tree().create_timer(3.0).timeout
	var ids: Array = g.mates.keys()
	ids.sort()
	var to: int = ids[0]
	m.meets._look(-1, to)
	m._rebuild()
	await get_tree().process_frame
	ok(_press("Votar por"), "voto a %s" % Net.players[to].name)
	ok(await until(func() -> bool: return Net.votes.size() == int(arg.gente), 20.0), "llegan los %d votos" % Net.votes.size())
	await get_tree().create_timer(1.0).timeout
	var t := Net.tally()
	print("VOTOS %s" % JSON.stringify([t.keys().map(func(k: int) -> String: return "%d:%d" % [k, t[k]])]))
	for i in 3: await get_tree().process_frame
	ok(m.layer.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return "%d voto" % t.values().max() in l.text), "la página se pone al día sola")
	m.resume()
	if Net.is_host():
		await get_tree().create_timer(6.0).timeout
		_press_pause("Terminar la partida")
		await get_tree().create_timer(2.0).timeout
		Net.leave()
		return
	ok(await until(func() -> bool: return m.game == null, 30.0), "el anfitrión la termina")
	ok(m.meets.cam == null, "la cámara de la quedada se recoge")


## Uno parado y otro que lo embiste por detrás. Con choques, los dos lo notan; sin ellos, lo atraviesa.
func _choque() -> void:
	if Net.is_host():
		Net.set_room("mode", 0)
		Net.set_room("start", int(arg.get("inicio", "1")))
		Net.set_room("contact", arg.get("choques", "si") == "si")
		_press("Empezar")
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run and m.game.mates.size() == 1, 60.0), "paseo cargado")
	var g: Roam = m.game
	var on: bool = g.cfg.contact
	var hit := [0.0, 0.0]
	g.player.collided.connect(func(dv: float, _p: Vector3) -> void: hit[0] = maxf(hit[0], dv))
	var o: RemoteCar = g.mates.values()[0]
	if Net.is_host():
		g.held = true      # quieto, con el freno de mano
		var p := g.player.global_position
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 17000:
			hit[1] = maxf(hit[1], g.player.linear_velocity.length())
			await get_tree().physics_frame
		var d := g.player.global_position.distance_to(p)
		print("     J0: golpe %.1f m/s, sale a %.1f m/s, desplazado %.2f m" % [hit[0], hit[1], d])
		ok((d > 0.4 and hit[0] > 0.5 and hit[1] < 25.0) if on else (d < 0.2 and hit[0] == 0.0), "el embestido %s" % ("se mueve" if on else "ni se entera"))
	else:
		await get_tree().create_timer(3.0).timeout
		print("     J1: a %.1f m del otro en la cola" % g.player.global_position.distance_to(o.global_position))
		g._drop(o.target(Net.tick()).translated_local(Vector3(0, 0, 22)))
		g.held = true
		await get_tree().create_timer(3.0).timeout
		g.set_physics_process(false)
		var i := g.player.input
		i.handbrake = 0.0
		var top := 0.0
		var after := 99.0
		var up := 0.0
		var t := Time.get_ticks_msec()
		var gap := 99.0
		while Time.get_ticks_msec() - t < 6000:
			i.throttle = 1.0 if gap > 1.0 and hit[0] == 0.0 else 0.0
			g._net_step()
			i.analog_steer = true
			var l := g.player.to_local(o.global_position)
			i.steer = clampf(atan2(l.x, -l.z), -1.0, 1.0) if l.z < -6.0 else 0.0
			gap = minf(gap, g.player.global_position.distance_to(o.global_position))
			if hit[0] == 0.0: top = maxf(top, g.player.speed)
			else: after = minf(after, g.player.speed)
			up = maxf(up, absf(g.player.linear_velocity.y))
			await get_tree().physics_frame
		print("     J1: llega a %.1f m/s, golpe %.1f, queda en %.1f m/s, se acerca a %.2f m, salto vertical %.1f m/s" % [top, hit[0], after, gap, up])
		ok((hit[0] > 1.0 and after < top - 1.0 and up < 4.0) if on else (hit[0] == 0.0 and gap < 1.5), "el que embiste %s" % ("se frena" if on else "lo atraviesa"))
		await get_tree().create_timer(3.0).timeout


## Entradas rechazadas, expulsión y nombres repetidos
func _sala() -> void:
	if Net.is_host():
		ok(Net.players.values().any(func(p: Dictionary) -> bool: return p.name == "J0 2"), "el nombre repetido se distingue: %s" % [Net.players.values().map(func(p: Dictionary) -> String: return p.name)])
		await get_tree().process_frame
		ok(_press("Echar"), "botón de expulsar")
		ok(await until(func() -> bool: return Net.players.size() == 1, 5.0), "expulsado")
		await get_tree().create_timer(14.0).timeout
		ok(Net.players.size() == 1, "nadie más ha entrado")
		return
	ok(await until(func() -> bool: return not Net.active(), 10.0), "me echan")
	ProjectSettings.set_setting("application/config/version", "0.0.1")
	Net.join(m.net._code)
	var why := [""]
	Net.closed.connect(func(w: String) -> void: why[0] = w)
	ok(await until(func() -> bool: return why[0] != "", 10.0) and "versión" in why[0], "otra versión: rechazado")
	Net.join("ZZZZZ")
	ok(await until(func() -> bool: return Net.note.begins_with("Nadie contesta"), 10.0), "código inexistente: %s" % Net.note)
	for i in 4: await get_tree().process_frame
	ok(_press("Cancelar") and Net.phase == Net.Phase.OFF, "cancelar")
	m.net._code = "AB"
	for i in 4: await get_tree().process_frame
	_press("Entrar")
	ok(Net.phase == Net.Phase.OFF, "código incompleto: no lo intenta")


## Alguien desaparece de golpe en plena partida, y otro llega con el paseo empezado
func _corte() -> void:
	if arg.has("tarde"):
		ok(Net.running and Net.cfg.roam, "la sala avisa de que hay un paseo en marcha")
		for i in 4: await get_tree().process_frame
		ok(_press("Entrar en el paseo"), "botón para entrar")
	elif Net.is_host():
		Net.set_room("mode", 0)
		_press("Empezar")
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run, 60.0), "paseo cargado")
	var g: Roam = m.game
	if arg.has("muere"):
		await get_tree().create_timer(float(arg.muere)).timeout
		print("     %s: desaparece" % arg.nombre)
		OS.kill(OS.get_process_id())
	ok(await until(func() -> bool: return g.mates.size() == 2, 40.0), "somos tres")
	var t := Time.get_ticks_msec()
	if Net.is_host() or arg.has("tarde"):
		ok(await until(func() -> bool: return g.mates.size() == 1, 45.0), "detecto que falta uno a los %.0f s" % ((Time.get_ticks_msec() - t) / 1000.0))
		ok(m.game == g and Net.active(), "la partida sigue")
		if Net.is_host():
			await get_tree().create_timer(2.0).timeout
			OS.kill(OS.get_process_id())
		t = Time.get_ticks_msec()
		ok(await until(func() -> bool: return m.game == null, 45.0), "sin anfitrión, vuelvo al menú a los %.0f s" % ((Time.get_ticks_msec() - t) / 1000.0))
		ok(not Net.active() and m.stack[-1] == m.net.page_net, "y puedo crear otra sala")


func _press_pause(t: String) -> void:
	m.pause()
	for i in 3: await get_tree().process_frame
	ok(_press(t), "pausa: " + t)


## Uno se baja del coche y anda: los demás le ven a pie, saludando, y oyen su claxon
func _andar() -> void:
	if Net.is_host():
		Net.set_room("mode", 0)
		Net.set_room("start", 1)
		_press("Empezar")
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run, 60.0), "paseo cargado")
	var g: Roam = m.game
	if g == null: return
	ok(await until(func() -> bool: return g.mates.size() == int(arg.gente) - 1, 30.0), "veo a %d" % g.mates.size())
	if g.mates.is_empty(): return
	var c: RemoteCar = g.mates.values()[0]
	if Net.is_host():
		var heard := [0]
		c.tooted.connect(func() -> void: heard[0] += 1)
		ok(await until(func() -> bool: return heard[0] > 0, 25.0), "oigo su claxon")
		ok(await until(func() -> bool: return c.on_foot, 20.0), "le veo a pie")
		var from := c.spot()
		ok(c.walker.visible and c.asleep, "con cuerpo, y su coche parado")
		ok(int(c._me.top) == 5 and int(c._me.body) == 3, "con su ropa: %s" % c._me)
		ok(await until(func() -> bool: return c.spot().distance_to(from) > 9.0, 12.0), "anda: %.1f m, marcha %.2f" % [c.spot().distance_to(from), c._gait])
		ok(c._fp.distance_to(c.spot()) < 0.8, "sin saltos: a %.2f m de su último dato" % c._fp.distance_to(c.spot()))
		ok(await until(func() -> bool: return c._posture == 9, 10.0), "me saluda")
		ok(g.mate_dots().any(func(d: Array) -> bool: return (d[0] as Vector2).distance_to(Vector2(c.spot().x, c.spot().z)) < 0.5), "en el mapa sale donde está")
		ok(await until(func() -> bool: return not c.on_foot, 25.0), "se sube al coche")
		ok(not c.asleep and not c.walker.visible and c.spot() == c.global_position, "y vuelve a ser su coche")
		await get_tree().create_timer(2.0).timeout
		Net.leave()
		return
	await get_tree().create_timer(4.0).timeout
	for i in 3:
		PlayerInput.horn_pressed.emit()
		await get_tree().create_timer(0.7).timeout
	g.foot.toggle()
	ok(await until(func() -> bool: return g.foot.state == OnFoot.WALK, 5.0), "abajo")
	var out := g.foot.body.global_position - g.player.global_position
	out.y = 0.0
	g.foot.pilot = {"want": Vector2(-g.player.global_basis.z.x, -g.player.global_basis.z.z).normalized()}
	await get_tree().create_timer(9.0).timeout
	g.foot.pilot = {}
	PlayerInput.horn_pressed.emit()
	await get_tree().create_timer(3.0).timeout
	g.foot.bring_car()
	await get_tree().create_timer(1.0).timeout
	g.foot.body.place(g.player.to_global(Vector3(-1.9, 0.3, 0)), 0.0)
	await get_tree().create_timer(0.5).timeout
	g.foot.toggle()
	ok(await until(func() -> bool: return g.foot.state == OnFoot.CAR, 6.0), "arriba")
	await until(func() -> bool: return not Net.active(), 20.0)


## Uno se pega un golpe, otro llega más tarde y todos ven el mismo coche abollado; al repararlo, todos lo ven entero
func _golpes() -> void:
	var tag := "golpe"
	if arg.has("tarde"):
		ok(await until(func() -> bool: return Net.running, 10.0), "hay un paseo en marcha")
		for i in 4: await get_tree().process_frame
		_press("Entrar en el paseo")
	elif Net.is_host():
		Net.set_room("mode", 0)
		Net.set_room("start", 1)
		_press("Empezar")
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run, 60.0), "paseo cargado")
	var g: Roam = m.game
	if g == null: return
	if arg.has("pega"):
		await until(func() -> bool: return g.mates.size() >= 1, 30.0)
		await get_tree().create_timer(3.0).timeout
		var sp := g.player.spec
		var pan := ZoneMap.panels(sp.id)
		for v in [6.0, 7.0]:
			g.player.dent(Crash.make(Vector3(0.1, 0.5, float(pan.bz[0]) + 0.05), Vector3(0, 0, 1), 0.5, v, 2.0))
			await get_tree().create_timer(1.0).timeout
		g.player.dent(Crash.make(Vector3(-0.85, 0.6, -0.1), Vector3(1, 0, 0), 0.2, 5.0, 2.0))
		ok(g.player.hits().size() == 2, "llevo %d golpes" % g.player.hits().size())
		await until(func() -> bool: return g.mates.size() >= int(arg.gente) - 1, 50.0)
		await get_tree().create_timer(12.0).timeout
		g.player.repair()
		ok(g.player.hits().is_empty(), "reparado")
		await until(func() -> bool: return not Net.active(), 25.0)
		return
	# los demás buscan al del golpe
	var who := [null]
	ok(await until(func() -> bool:
		for c: RemoteCar in g.mates.values(): if c.hits().size() == 2: who[0] = c
		return who[0] != null, 70.0), "veo el coche abollado (%s)" % tag)
	if who[0] == null: return
	var c: RemoteCar = who[0]
	ok(await until(func() -> bool: return int(c.visual.crash.state.front) == 2, 8.0), "sin el parachoques: %s" % c.visual.crash.state)
	ok(await until(func() -> bool: return int(c.visual.crash.state.pane[2]) == 2, 8.0), "y sin la ventanilla")
	ok(await until(func() -> bool: return c.hits().is_empty(), 60.0), "y luego, reparado")
	ok(c.visual.crash.sheets.is_empty(), "sin rastro")
	if Net.is_host():
		await get_tree().create_timer(3.0).timeout
		Net.leave()
	else: await until(func() -> bool: return not Net.active(), 20.0)


# --- Salas públicas -------------------------------------------------------------------------------------------------------
func _note(k: String, v := "") -> bool:
	if v != "":
		var f := FileAccess.open(String(arg.sala) + k + ".tmp", FileAccess.WRITE)
		f.store_string(v)
		f.close()
		DirAccess.rename_absolute(String(arg.sala) + k + ".tmp", String(arg.sala) + k)
	return FileAccess.file_exists(String(arg.sala) + k)


func _button_up(t: String) -> bool:
	return m.layer.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text.begins_with(t) and b.is_visible_in_tree())


func _text_up(t: String) -> bool:
	return m.layer.find_children("*", "Label", true, false).any(func(b: Label) -> bool: return t in b.text and b.is_visible_in_tree())


## La primera vez: normas, qué es una sala pública, y sigue con lo pedido
func _accept() -> void:
	ok(await until(func() -> bool: return m.stack[-1] == m.safety.page_rules, 3.0), "antes, las normas")
	_press("Acepto las normas")
	ok(await until(func() -> bool: return _text_up("dirección IP"), 3.0), "y qué se ve de ti en una sala pública")
	_press("De acuerdo")


func _open_room() -> void:
	Net.open.wait = 14.0
	match arg.nombre:
		"J0":      # no hay ninguna: abre la suya
			_press("Buscar partida")
			await _accept()
			ok(await until(func() -> bool: return Net.is_host() and Net.open.on, 15.0) and Net.room.open and Net.room.mode == Net.Play.RACE, "sin salas, abre una pública de carrera")
			ok(await until(func() -> bool: return m.stack[-1] == m.net.page_room and _text_up("Sala pública: puede entrar"), 3.0), "y la pantalla lo dice")
			await Net.open.load_list()
			ok(Net.open.bad == "" and Net.open.rooms.is_empty(), "la mía no me sale en la lista")
			_note("", Net.code)
		"J1":      # antes de la buena hay una que ya no existe
			await until(_note.bind(""), 20.0)
			var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_POST, "/salas", {"codigo": "AAAAA", "de": "00000000000000aa", "nombre": "Nadie", "version": Net.version(), "modo": 1, "trazado": "valdoria", "vueltas": 3, "clima": 0, "hora": 12, "coche": "", "n": 5, "jugando": false})
			ok(r.code == 200, "una sala fantasma en la lista")
			_press("Buscar partida")
			await _accept()
			ok(await until(func() -> bool: return Net.active(), 20.0) and not Net.is_host(), "se salta la que no contesta y entra en la de %s" % Net.players.get(1, {}).get("name", "?"))
			_note("b", "1")
		_:
			await until(_note.bind("b"), 40.0)
			_press("Ver las salas públicas")
			await _accept()
			ok(await until(func() -> bool: return m.stack[-1] == m.net.page_open and _text_up("Sala de J0"), 8.0), "la lista enseña la sala de J0")
			await get_tree().create_timer(4.0).timeout
			_press("Actualizar la lista")
			ok(await until(_text_up.bind("2 / 8"), 8.0), "al actualizar, con dos dentro")
			for b in m.layer.find_children("*", "Button", true, false):
				if b.is_visible_in_tree() and b.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return "Sala de J0" in l.text): b.pressed.emit()
			ok(await until(func() -> bool: return Net.active(), 20.0), "entra desde la lista")
	ok(await until(func() -> bool: return Net.players.size() == 3, 40.0), "los tres dentro")


func _publica() -> void:
	ok(await until(func() -> bool: return float(Net.room.auto) > 0.0 and _text_up("Empieza sola en"), 5.0), "cuenta atrás a la vista")
	for k in 2:
		ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run, 75.0), "carrera %d: empieza sola" % (k + 1))
		ok(float(Net.room.auto) == 0.0 and m.game.cars.size() == 3, "con %d coches" % m.game.cars.size())
		if k == 0:
			await get_tree().create_timer(3.0).timeout
			if Net.is_host(): Net.end_game()
			ok(await until(func() -> bool: return m.game == null, 15.0), "se acaba y vuelven a la sala")
			ok(await until(func() -> bool: return float(Net.room.auto) > 0.0, 8.0), "y otra cuenta atrás")
	if Net.is_host():
		await Net.open.load_list()
		ok(await until(func() -> bool: return Net.players.keys().all(Net.in_game), 60.0), "los tres corriendo")
		await get_tree().create_timer(6.0).timeout
		var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_GET, "/salas?version=" + Net.version())
		ok(r.body.salas.any(func(q: Dictionary) -> bool: return q.codigo == Net.code and q.jugando and int(q.n) == 3), "en la lista sale corriendo y con tres")
		Net.end_game()
		await until(func() -> bool: return m.game == null, 15.0)
		Net.open.open(false)
		ok(not Net.room.open and float(Net.room.auto) == 0.0, "deja de ser pública")
		await get_tree().create_timer(1.5).timeout
		r = await Cloud._ask(HTTPClient.METHOD_GET, "/salas?version=" + Net.version())
		ok(not r.body.salas.any(func(q: Dictionary) -> bool: return q.codigo == Net.code), "y ya no está en la lista")
		_note("c", "1")
		ok(await until(func() -> bool: return Net.players.size() == 1, 25.0), "se van")
		await get_tree().create_timer(6.0).timeout
		ok(Net.players.size() == 1, "y no vuelven desde la lista")
		return
	ok(await until(_note.bind("c"), 40.0) and await until(func() -> bool: return not Net.room.open, 3.0), "sé que ya no es pública")
	var code := Net.code
	Net.leave()
	await get_tree().create_timer(1.5).timeout
	var why := [""]
	Net.closed.connect(func(w: String) -> void: why[0] = w)
	Net.join(code, true)
	ok(await until(func() -> bool: return why[0] != "", 15.0) and "pública" in why[0], "con la lista vieja no se entra: «%s»" % why[0])
