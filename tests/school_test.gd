extends Node3D
## Autoescuela con el juego de verdad: la instructora da cada lección y tiene que sacar sobresaliente (si no, la nota no sería justa).
## Argumentos: ids de lección, y «demo», «mal», «premios», «teclado».
var game: Game
var fails := 0


func _ok(t: String, v: bool) -> void:
	print("%s %s" % ["OK  " if v else "MAL ", t])
	if not v: fails += 1


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for id in a:
		if id.begins_with("traza"): continue
		if id.begins_with("kick="):
			Lesson.KICK = float(id.get_slice("=", 1))
			continue
		if id.begins_with("help="):
			Lesson.HELP = float(id.get_slice("=", 1))
			continue
		if id.begins_with("slick="):
			Lesson.SLICK = float(id.get_slice("=", 1))
			continue
		match id:
			"demo": await _demo()
			"mal": await _bad()
			"manos": await _hands()
			"volantazo": await _reflex()
			"premios": _prizes()
			"teclado": await _keys()
			_: await _one(id)
	print("RESULTADO AUTOESCUELA %s: %s (%.0f s)" % [" ".join(a), "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails, Time.get_ticks_msec() / 1000.0])
	get_tree().quit(fails)


func _load(id: String, demo := false) -> void:
	SaveGame.data = SaveGame._defaults()
	if game: game.queue_free()
	game = Game.new()
	add_child(game)
	await game.build(School.config(id, demo))


func _run(limit: float) -> Dictionary:
	var out := [{}]
	game.skill_ended.connect(func(r: Dictionary) -> void: out[0] = r, CONNECT_ONE_SHOT)
	for i in int(limit * 60.0):
		await get_tree().process_frame
		if not out[0].is_empty(): break
	return out[0]


func _show(id: String, r: Dictionary, le: Lesson) -> void:
	if r.is_empty():
		print("     %-10s sin acabar: %.0f m, %.0f km/h, %s | %s" % [id, le.gone, game.player.speed * 3.6, le.hint, le.board])
		return
	print("     %-10s %5.1f  %s %s  %s  (reloj %.1f)" % [id, float(r.score), School.GRADES[int(r.grade)], r.why, r.how, le.clock])
	if le._flags.has("m0"): print("         ángulos ", [le._flags.get("m0"), le._flags.get("m1"), le._flags.get("m2")])
	for q: Array in r.parts: print("         %-26s %5.1f de %d" % [q[0], q[1], q[2]])
	print("         dijo: ", " ".join(le.spoken))


func _one(id: String) -> void:
	await _load(id)
	var le := game.skill as Lesson
	le.pilot = le._teacher
	if "traza" in OS.get_cmdline_user_args(): _trace(le)
	var r := await _run(280.0 if id == "e_examen" else 140.0)
	_show(id, r, le)
	_ok("%s: la instructora saca sobresaliente" % id, not r.is_empty() and r.ok and int(r.grade) == 3)


func _trace(le: Lesson) -> void:
	var p := game.player
	while is_instance_valid(le) and le.state != Skill.DONE:
		await get_tree().create_timer(0.4).timeout
		print("       %5.1f s %6.1f m lat %5.1f %5.0f km/h m%d %4.0f%% beta %4.0f vol %5.2f gas %.2f freno %.2f  desl %.2f/%.2f  %s" % [le.clock, le.gone, p.track_lat, p.speed * 3.6, p.gear, p.rpm() / p.spec.redline * 100.0, rad_to_deg(le._beta(p)), p.input.steer, p.input.throttle, p.input.brake, le._slip(p), le._slip(p, true), le.board])


## La demostración conduce sola, no puntúa y al acabar deja el coche listo para el jugador, con sus ayudas
func _demo() -> void:
	await _load("e_pedales", true)
	var le := game.skill as Lesson
	_ok("la demostración empieza conduciendo la instructora", le.demo and le.pilot.is_valid() and "mira" in le.spoken)
	var money: int = SaveGame.data.money
	var moved := 0.0
	var talk := {}
	for i in 60 * 60:
		await get_tree().process_frame
		moved = maxf(moved, le.gone)
		for k in le.spoken: talk[k] = true
		if not le.demo: break
	_ok("ha hecho el recorrido (%.0f m) y ha ido explicando %s" % [moved, talk.keys()], moved > 300.0 and talk.has("manten") and talk.has("para_dentro") and talk.has("ahora_tu"))
	_ok("después te toca a ti: coche parado en la salida y sin piloto", le.state == Skill.READY and not le.pilot.is_valid() and absf(le.gone) < 1.0 and not game.session.ai.has(game.player))
	_ok("ni nota ni dinero por mirar", int(SaveGame.data.money) == money and School.best("e_pedales") == 0.0)
	_ok("con las ayudas del jugador", game.player.steer_assist == float(Settings.data.steer_assist))
	await _load("e_umbral", true)
	le = game.skill as Lesson
	for i in 200: await get_tree().process_frame
	le.restart()
	_ok("se le puede quitar el volante a mitad", not le.demo and le.state == Skill.READY)
	_ok("la lección de frenar quita el antibloqueo y solo esa", not game.player.abs_on)
	game.apply_settings()
	_ok("aunque se toquen los ajustes en la pausa", not game.player.abs_on)
	await _load("e_cambio")
	_ok("en la de cambiar, las levas mandan y salen en la pantalla táctil", not game.player.auto_gears and game.touch.keys().has("up") and game.touch.keys().has("down"))


## Hacerlo mal tiene que notarse en la nota
func _bad() -> void:
	await _load("e_umbral")
	var le := game.skill as Lesson
	var p := game.player
	le.pilot = func(_dt: float) -> void:      # pedal clavado
		p.input.throttle = 1.0 if le.gone < 90.0 else 0.0
		p.input.brake = 1.0 if le.gone >= 90.0 else 0.0
		le._hold(p, 0.0)
	var r := await _run(60.0)
	_show("clavada", r, le)
	_ok("frenar bloqueando da mucha peor nota, y se lo dice", r.ok and float(r.score) < 60.0 and "bloqueas" in le.spoken)
	await _load("e_lanzada")
	le = game.skill as Lesson
	p = game.player
	var q := p
	le.pilot = func(_dt: float) -> void:
		q.input.throttle = 1.0
		le._hold(q, 0.0)
	r = await _run(60.0)
	_show("a fondo", r, le)
	_ok("salir a fondo también", not r.is_empty() and float(r.get("score", 0.0)) < 75.0 and "patinas" in le.spoken)
	await _hands()
	await _load("e_pedales")
	le = game.skill as Lesson
	p = game.player
	var q3 := p
	le.pilot = func(_dt: float) -> void:
		q3.input.throttle = 1.0
		le._hold(q3, 0.0)
	r = await _run(60.0)
	_ok("pasarse del recuadro no vale: «%s»" % r.get("why", ""), not r.is_empty() and not r.ok and int(r.grade) == 0)


func _hands() -> void:
	await _load("e_trompo")
	var le := game.skill as Lesson
	var p := game.player
	var q2 := p
	le.pilot = func(_dt: float) -> void:
		q2.input.throttle = 0.35 if q2.speed < 22.0 else 0.0
		if le._flags.has("live"):
			q2.input.steer = 0.0
			q2.input.analog_steer = false
			q2.steer_assist = Lesson.HELP
		else: le._hold(q2, 0.0)
	var r := await _run(90.0)
	_show("sin manos", r, le)
	_ok("sin tocar el volante, la placa te manda de vuelta", not r.is_empty() and (not r.ok or float(r.score) < 60.0) and "se_fue" in le.spoken)


## Con teclas solo hay todo o nada: dando toques también se aprueba
func _keys() -> void:
	await _reflex()
	for id in ["e_pedales", "e_umbral", "e_lanzada"]:
		await _load(id)
		var le := game.skill as Lesson
		var p := game.player
		var on := [false, 0.0]
		le.pilot = func(dt: float) -> void:
			le._teacher(dt)
			var i := p.input
			on[1] -= dt
			if le.def.kind == "umbral":      # suelta al notar que bloquea y vuelve a pisar, con 0,1 s de reacción
				if le.gone < 90.0: return
				var lock := false
				for w in p.wheels: if w.contact and w.omega * p.spec.wheel_radius < p.speed * 0.75: lock = true
				if on[1] <= 0.0:
					on[0] = not lock
					on[1] = 0.10
			elif le.def.kind == "lanzada":      # suelta al oír que patinan y vuelve a dar gas cuando agarran
				if on[1] <= 0.0:
					on[0] = le._slip(p, true) < 1.1
					on[1] = 0.10
			elif on[1] <= 0.0:
				var want := i.brake
				on[0] = not on[0] if want > 0.03 and want < 0.97 else want >= 0.97
				on[1] = 0.22 * (want if on[0] else 1.0 - want) + 0.03
			if le.def.kind == "lanzada": i.throttle = 1.0 if on[0] else 0.0
			else: i.brake = 1.0 if on[0] else 0.0
		var r := await _run(100.0)
		_show(id + "/t", r, le)
		if le.def.kind == "lanzada": print("         patinando %.2f s" % le._got("spin"))
		_ok("%s: con teclado, a toques, se aprueba" % id, not r.is_empty() and r.ok and int(r.grade) >= 1)


func _reflex() -> void:
	await _load("e_trompo")
	var lt := game.skill as Lesson
	var pt := game.player
	var late := []            # lo que haría un piloto fino, visto con retraso
	var st := [0.0, 0.0, 0.0]
	var lag := int((float(OS.get_environment("LAG")) if OS.has_environment("LAG") else 0.2) * Engine.physics_ticks_per_second)
	lt.pilot = func(dt: float) -> void:      # solo izquierda, nada o derecha, a toques, y con dos décimas de reacción
		var a0: float = minf(float(Settings.data.steer_assist), Lesson.HELP)
		lt._teacher(dt)
		late.append(pt.input.steer)
		var w: float = late.pop_front() if late.size() > lag else 0.0
		st[0] -= dt
		st[2] = clampf(st[2] + (w - st[1]) * dt, -0.15, 0.15)
		if st[0] <= 0.0:
			st[0] = 0.06
			st[1] = signf(st[2]) if absf(st[2]) > 0.03 else 0.0
		pt.input.steer = st[1]
		pt.input.analog_steer = false
		pt.steer_assist = a0
	var rt := await _run(100.0)
	_show("trompo/t", rt, lt)
	_ok("e_trompo: con teclas y reflejos normales, se aprueba", not rt.is_empty() and rt.ok and int(rt.grade) >= 1)


func _prizes() -> void:
	SaveGame.data = SaveGame._defaults()
	var m0: int = SaveGame.data.money
	_ok("mirar la lista no escribe nada", School.count(1) == 0 and School.next().id == "e_pedales" and SaveGame.data.school.is_empty())
	var a := School.settle("e_pedales", 55.0)
	_ok("aprobado: %d Cr" % (int(SaveGame.data.money) - m0), int(a.grade) == 1 and int(SaveGame.data.money) - m0 >= 300)
	var m1: int = SaveGame.data.money
	a = School.settle("e_pedales", 60.0)
	_ok("repetir la misma nota no paga", int(SaveGame.data.money) == m1 and School.best("e_pedales") == 60.0)
	a = School.settle("e_pedales", 40.0)
	_ok("y hacerlo peor no baja la que tenías", School.best("e_pedales") == 60.0 and int(SaveGame.data.money) == m1)
	a = School.settle("e_pedales", 95.0)
	_ok("de aprobado a sobresaliente se paga lo que falta", int(SaveGame.data.money) - m1 >= 500 + 900)
	var n := Career.garage().size()
	for d in School.LIST: a = School.settle(d.id, maxf(70.0, School.best(d.id)))
	_ok("con todas aprobadas: diploma, licencia B y coche", a.diploma and Career.has_licence("B") and Career.garage().size() == n + 1 and Career.garage()[-1].id == School.GIFT)
	n = Career.garage().size()
	for d in School.LIST: a = School.settle(d.id, 96.0)
	_ok("con sobresaliente en todas, el otro coche", Career.garage().size() == n + 1 and Career.garage()[-1].id == School.GIFT_TOP)
	n = Career.garage().size()
	for d in School.LIST: School.settle(d.id, 99.0)
	_ok("y solo una vez", Career.garage().size() == n)
	var j: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.data))
	SaveGame.data = j
	_ok("se conserva al guardar y cargar", School.count(3) == 12 and School.grade("e_examen") == 3)
	var miss := []
	for k: String in JSON.parse_string(FileAccess.get_file_as_string("res://data/instructor.json")): if not ResourceLoader.exists(Lesson.VOICE % k): miss.append(k)
	_ok("todas las frases tienen voz", miss.is_empty())
	for d in School.LIST: _ok("%s: coche, circuito, explicación y ficha" % d.id, VehicleSpec.list_ids().has(d.car) and Circuits.info(d.track).size() > 0 and School.line("hola_" + d.kind) != "" and SchoolPages.ABOUT.has(d.kind))
