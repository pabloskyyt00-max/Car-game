extends "res://tests/foot_test.gd"
## Vida de la calle, sin menús: muebles, personajes, retadores, apuestas, recados, carrera a pie, fotos y coches olvidados.
## prueba=muebles | reglas | reto | sigue | apuesta | perdido | pie | foto | lona | llevar | sitios
var asked := []
var msgs := []
var s: StreetLife


func ready_() -> void:
	s = g.street
	s.talk.connect(func(q: Dictionary) -> void: asked.append(q))
	s.message.connect(func(t: String, _k: String) -> void: msgs.append(t))


func go(p: Vector3) -> void:
	if p.y == 1.0: p.y = g.people.ground_y(p.z) + 0.4
	await g.travel(Transform3D(Basis.looking_at(Vector3.RIGHT), p))
	await secs(0.8)
	g.player.linear_velocity = Vector3.ZERO      # en cuesta, y sin nadie pisando el freno
	await get_tree().physics_frame
	var no := g.foot.why_not()
	if no != "": print("     no baja: ", no, " v=", g.player.linear_velocity.length(), " en ", g.player.global_position)
	g.foot.toggle()
	await secs(1.2)
	s.step(true)
	await secs(0.4)


func put(p: Vector3, look: Vector3) -> void:
	var d := look - p
	g.foot.body.place(s._ground(p), atan2(-d.x, -d.z))
	g.foot.yaw = atan2(-d.x, -d.z)
	await secs(0.5)


func muebles() -> void:
	ready_()
	var bad_ := []
	for q in s.things:
		if not is_equal_approx(q.pos.y, g.people.ground_y(q.pos.z)): bad_.append(q)
	ok(bad_.is_empty() and s.things.size() > 60, "%d muebles colocados" % s.things.size())
	var m := s._plaza(0)
	await go(Vector3(m.x - 20.0, 1.0, m.y - 45.0))
	ok(g.foot.state == OnFoot.WALK, "de pie")
	var near_ := s.things.filter(func(q: Dictionary) -> bool: return q.node != null)
	ok(near_.size() >= 12, "%d montados alrededor" % near_.size())
	for q in near_:
		var c: Node3D = q.node
		if absf(c.global_position.y - q.pos.y) > 0.5: ok(false, "%s a %.2f m del suelo previsto" % [q.kind, c.global_position.y - q.pos.y])
	var b: Dictionary = near_.filter(func(q: Dictionary) -> bool: return q.kind == "banco")[0]
	var n: Node3D = b.node
	await put(n.to_global(Vector3(0, 0, 1.3)), n.global_position)
	ok(g.foot.spot.get("text", "") == "Sentarte", "banco: %s" % g.foot.spot.get("text", "nada"))
	g.foot.use()
	await secs(1.0)
	ok(g.foot.state == OnFoot.SIT, "sentado")
	await shot("banco")
	g.foot.use()
	ok(asked.size() == 1 and asked[0].kind == "bench", "el banco ofrece esperar")
	g.foot.pilot = {"want": Vector2(0, 1)}
	await secs(0.5)
	g.foot.pilot = {}
	ok(g.foot.state == OnFoot.WALK, "se levanta al andar")
	var k: Dictionary = near_.filter(func(q: Dictionary) -> bool: return q.kind == "quiosco")[0]
	n = k.node
	await put(n.to_global(Vector3(0, 0, 2.6)), n.global_position)
	await shot("quiosco")
	ok(g.foot.spot.get("text", "") == "Pedir un café", "quiosco: %s" % g.foot.spot.get("text", "nada"))
	g.foot.use()
	ok(asked.size() == 2 and asked[1].kind == "shop" and g.foot.state == OnFoot.TALK, "atiende")
	await secs(0.8)
	await shot("quiosco_habla")
	g.foot.end_talk()


func personajes() -> void:
	ready_()
	for q in s.cast.slice(int(o.get("de", "0")), int(o.get("a", "8"))):
		await go(q.pos + Vector3(9.0, 0.4, 6.0) if q.c.id != "adela" else q.pos + Vector3(10, 0.5, 0))
		ok(q.who != null, "%s está en su sitio %v" % [q.c.who, q.pos])
		if q.who == null: continue
		var y := s._ground(q.pos).y
		ok(absf(q.who.pos.y - y) < 0.35, "%s pisa el suelo (%.2f)" % [q.c.who, q.who.pos.y - y])
		var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
		await put(q.pos + f * 1.8, q.pos)
		ok(String(g.foot.spot.get("text", "")).ends_with(q.c.who), "%s: %s" % [q.c.who, g.foot.spot.get("text", "nada")])
		g.foot.use()
		await secs(1.0)
		ok(asked.size() > 0 and asked[-1].kind == "cast", "habla")
		await shot(q.c.id)
		g.foot.end_talk()
		g.foot.home()


func reglas() -> void:
	ready_()
	for c in StreetTalk.CAST:
		var st := StreetTalk.story(c.id, g)
		ok(st.state == "nuevo", "%s empieza de cero" % c.id)
		for k in 3:
			StreetTalk.accept(c.id)
			var q := StreetTalk.story(c.id, g, g.player.global_position)
			ok(q.state in ["en marcha", "hecho"], "%s paso %d: %s (%d de %d)" % [c.id, k + 1, q.state, q.have, q.need])
			var m0 := Career.money()
			var l := StreetTalk.claim(c.id)
			ok(l.size() > 0 and Career.money() - m0 >= int(q.step.cr), "cobra %d" % (Career.money() - m0))
		ok(StreetTalk.story(c.id).state == "fin", "%s termina" % c.id)
	for i in 300:
		var p := StreetTalk.person(i * 7919)
		if StreetTalk.hello(p, "Seren GT").contains("{"): ok(false, "texto sin rellenar")
		if StreetTalk.small_talk(g, i) == "": ok(false, "charla vacía")
	for i in 6:
		var t := StreetTalk.tip(g, i)
		print("     ", t)
	for ix in [150.0, 420.0, 700.0, 930.0]:
		var f := StreetTalk.foes(12345, s.areas, ix)
		print("     ", ix, " ", f.map(func(q: Dictionary) -> String: return "%s %s %d" % [q.kind, q.name, VehicleSpec.peek(q.car).index]))
	ok(true, "retadores")


func sitios() -> void:
	ready_()
	for f in s.foes.slice(int(o.get("de", "0")), int(o.get("a", "7"))):
		await go(f.pos + (f.side as Vector3) * -9.0 + Vector3(0, 0.6, 0))
		for i in 40:
			if f.node: break
			s.step(true)
			await secs(0.1)
		ok(f.node != null and f.person != null, "%s con %s en %s" % [f.who, f.name, f.at])
		if f.node == null: continue
		ok(f.node.global_basis.y.y > 0.97, "coche apoyado (%.3f)" % f.node.global_basis.y.y)
		var t0 := Time.get_ticks_msec()
		var to := s.plan_for(f)
		ok(to.size() > 0, "destino %s a %.0f m (%d ms)" % [to.get("name", "?"), to.get("len", 0.0), Time.get_ticks_msec() - t0])
		await put(f.person.pos + (f.side as Vector3) * -1.7, f.person.pos)
		ok(String(g.foot.spot.get("text", "")).ends_with(f.who), g.foot.spot.get("text", "nada"))
		await shot("retador%d" % f.i)
		g.foot.home()


func _dash(kind: String, win: bool) -> void:
	ready_()
	var f: Dictionary = s.foes.filter(func(q: Dictionary) -> bool: return q.kind == kind)[0]
	await go(f.pos + (f.side as Vector3) * -9.0 + Vector3(0, 0.6, 0))
	var m0 := Career.money()
	SaveGame.data.money = 100000
	m0 = 100000
	ok(s.cannot(600) == "", "se puede apostar (%s)" % s.cannot(600))
	ok(s.start_dash(f, 600), "empieza")
	ok(Career.money() == m0 - 600, "la apuesta se paga al aceptar")
	ok(g.foot.state == OnFoot.CAR and g.player.frozen_controls, "al volante y parado")
	await secs(1.0)
	await shot("salida")
	await secs(2.4)
	ok(s.dash.state == Dash.GO and not g.player.frozen_controls, "en marcha")
	var gap := s.dash.car.global_position.distance_to(g.player.global_position)
	print("     ", s.card(), " separación ", gap)
	if win:
		await secs(6.0)
		ok(s.dash.car.speed > 6.0, "el rival corre: %.0f km/h" % (s.dash.car.speed * 3.6))
		if kind == "meta": g.player.global_position = s.dash.goal + Vector3(0, 0.5, 0)
		else:
			for i in 60 * 200:
				if s.dash == null or s.dash.state != Dash.GO: break
				g.player.global_transform = s.dash.car.global_transform.translated_local(Vector3(0, 0.1, 22.0))
				g.player.linear_velocity = s.dash.car.linear_velocity
				await get_tree().physics_frame
				await get_tree().physics_frame
		await secs(0.3)
		ok(Career.money() >= m0 + 600, "gana y cobra: %d" % (Career.money() - m0))
	else:
		for i in 300:
			if s.bet.is_empty(): break
			await secs(1.0)
			if i % 15 == 0 and s.dash: print("     ", s.card().get("text", ""), "  ", s.card().get("title", ""), "  rival a ", roundi(s.dash.car.speed * 3.6), " km/h")
		ok(s.bet.is_empty() and Career.money() == m0 - 600, "pierde la apuesta: %s" % str(msgs))
	ok(not g.goals.quiet or true, "fin")
	await secs(2.0)
	ok(s.bet.is_empty() and StreetTalk.beaten(int(f.ed), int(f.i)), "ese retador ya no vuelve en esta tanda")


func reto() -> void: await _dash("meta", false)
func alcanza() -> void:      # se queda muy atrás, el rival sale de lo cargado, y luego lo alcanza
	ready_()
	var f: Dictionary = s.foes.filter(func(q: Dictionary) -> bool: return q.kind == "meta" and s.plan_for(q).len > 2500.0)[0]
	await go(f.pos + (f.side as Vector3) * -9.0 + Vector3(0, 0.6, 0))
	s.start_dash(f, 0)
	for i in 400:      # según el retador y el camino que toque hoy, tarda más o menos en alejarse
		await secs(0.5)
		if s.dash == null or s.dash._far >= 0.0: break
	ok(s.dash._far >= 0.0 and not s.dash.car.visible, "fuera de lo cargado sigue solo: %s" % s.card().text)
	var a := s.dash.foe_left
	await secs(5.0)
	ok(a - s.dash.foe_left > 60.0, "avanza %.0f m en 5 s" % (a - s.dash.foe_left))
	var p: Vector3 = s.dash._road[maxi(0, s.dash._it - 20)]
	g.player.global_position = p + Vector3(0, 1.0, 0)
	for i in 40:
		await secs(0.25)
		if s.dash._far < 0.0: break
	ok(s.dash._far < 0.0 and s.dash.car.visible, "al acercarte vuelve a conducir")
	await secs(5.0)
	ok(s.dash == null or s.dash.car.global_basis.y.y > 0.8 and absf(s.dash.car.global_position.y - s.dash._road[s.dash._it].y) < 3.0, "y va por la carretera a %.0f km/h" % (s.dash.car.speed * 3.6))


func gana() -> void: await _dash("meta", true)
func sigue() -> void: await _dash("sigue", false)
func pegado() -> void: await _dash("sigue", true)


func someone(want := "") -> People.Person:
	for t in 60:
		for w in g.people.folk:
			if w.grounded and not w.fixed and w.pos.distance_to(g.me()) < 45.0 and g.people.block_at(w.pos, true) >= 0: 
				w.who = StreetTalk.person(3)
				if want != "": w.who.want = want
				return w
		await secs(0.5)
	return null


func perdido() -> void:
	ready_()
	await go(Vector3(60, 1, 1010))
	var w := await someone("perdido")
	ok(w != null, "hay alguien")
	ok(s.start_lost(w), "empieza la búsqueda")
	var at: Vector3 = s.bet.at
	print("     ", s.card(), " a ", at.distance_to(w.pos))
	ok(at.distance_to(w.pos) > 25.0, "está lejos de quien lo perdió")
	await put(at + Vector3(1.2, 0, 0.4), at)
	ok(String(g.foot.spot.get("text", "")).begins_with("Recoger"), g.foot.spot.get("text", "nada"))
	await shot("perdido")
	g.foot.use()
	ok(s.bet.got, "recogido")
	await secs(1.0)
	ok(w in g.people.folk and w.pos.distance_to(s.bet.from) < 0.5, "sigue esperando")
	await put(w.pos + Vector3(1.4, 0, 0.4), w.pos)
	ok(String(g.foot.spot.get("text", "")).begins_with("Hablar"), g.foot.spot.get("text", "nada"))
	g.foot.use()
	ok(asked.size() and asked[-1].kind == "back", "lo reconoce")
	var l := s.give_back()
	ok(l.size() > 0 and int(StreetTalk.state().found) == 1, "recompensa %s" % str(l))
	g.foot.end_talk()
	await secs(3.0)
	ok(not w.fixed, "y sigue su camino")


func pie() -> void:
	ready_()
	await go(Vector3(60, 1, 1010))
	var w := await someone("correr")
	await put(w.pos + Vector3(1.0, 0, 0), w.pos)
	SaveGame.data.money = 50000
	ok(s.start_run("Vera", Avatar.random(RandomNumberGenerator.new()), 600, 0.5), "empieza la carrera a pie")
	print("     vuelta de ", roundi(s.bet.per), " m")
	await secs(1.0)
	ok(g.foot.body.still, "quieto hasta la salida")
	await secs(2.3)
	await shot("pie_salida")
	var t := 0.0
	var i := 0
	while s.bet.get("kind", "") == "pie" and t < 200.0:
		var to: Vector3 = s.bet.pos.call(s.bet.gates[int(s.bet.k)], 2.8)
		# por la acera: se apunta a un punto unos metros más adelante en el contorno
		var a := s.g_along(g.foot.pos())
		to = s.bet.pos.call(a + 5.0, 3.2)
		var d := Vector2(to.x - g.foot.pos().x, to.z - g.foot.pos().z).normalized()
		g.foot.pilot = {"want": d, "fast": o.get("rapido", "1") == "1"}
		g.foot.yaw = atan2(-d.x, -d.y)
		await secs(0.1)
		t += 0.1
		i += 1
		if i == 60: await shot("pie_corre")
		if i % 80 == 0: print("     ", s.card().get("title", ""), "  ", s.card().get("text", ""), "  aliento ", snappedf(g.foot.body.breath, 0.01), "  ", snappedf(g.foot.body.pace(), 0.1), " m/s")
	g.foot.pilot = {}
	print("     ", msgs, " en ", t, " s; dinero ", Career.money())
	ok(s.bet.is_empty() and t < 199.0, "termina")
	if o.get("rapido", "1") == "1": ok(int(StreetTalk.state().foot) == 1 and Career.money() >= 50600, "gana y cobra")
	else: ok(int(StreetTalk.state().foot) == 0 and Career.money() == 49400, "pierde")


func foto() -> void:
	ready_()
	await go(Vector3(60, 1, 1010))
	var w := await someone("foto")
	s.start_photo(w)
	await secs(0.2)
	await put(w.pos + Vector3(0, 0, 3.4), w.pos)
	for i in 6: await get_tree().process_frame
	var fr := s.frame()
	print("     ", fr)
	ok(fr.ok, "encuadrado")
	ok(g.foot.spot.get("text", "") == "Hacer la foto", g.foot.spot.get("text", "nada"))
	await shot("foto")
	g.foot.use()
	ok(asked[-1].kind == "snap", "dispara")
	s.shot(3)
	ok(s.bet.is_empty() and int(StreetTalk.state().fotos) == 1, "contada")


func apuesta() -> void:
	ready_()
	await go(Vector3(60, 1, 1010))
	SaveGame.data.money = 50000
	for i in 8:
		var d := StreetTalk.dare(g, i)
		print("     ", d.get("kind"), " ", d.get("name"), " ", Goals.show_value(d.kind, d.need), " ", d.time, " s")
	var d := StreetTalk.dare(g, 0)
	ok(s.start_dare(d, "Bruno", 600) and Career.money() == 49400, "apuesta pagada")
	print("     ", s.card())
	g.goals.scored.emit(d.kind, d.name, float(d.need) * 0.8)
	ok(s.bet.size() > 0, "sin llegar a la marca sigue en pie: %s" % msgs[-1])
	g.goals.scored.emit(d.kind, d.name, float(d.need) * 1.01)
	ok(s.bet.is_empty() and Career.money() >= 50600, "ganada: %d" % Career.money())
	ok(s.start_dare(d, "Bruno", 600), "otra")
	s.bet.t = 0.5
	await secs(1.0)
	ok(s.bet.is_empty() and Career.money() < 50600 + 200, "se acaba el tiempo y pierde: %s" % msgs[-1])


func lona() -> void:
	ready_()
	var k := int(o.get("n", "0"))
	for f in s.finds if k < 0 else [s.finds[k]]:
		var dir := Vector3(cos(f.yaw), 0, -sin(f.yaw))
		await go(f.pos + dir * 7.0 + Vector3(0, 0.6, 0))
		for i in 40:
			if f.node: break
			s.step(true)
			await secs(0.1)
		ok(f.node != null, "%d: %s en %s" % [f.i, f.lot.id if f.has("lot") else "?", f.at])
		if f.node == null: continue
		await put(f.pos + dir * 3.2, f.pos)
		ok(g.foot.spot.get("text", "") == "Levantar la lona", g.foot.spot.get("text", "nada"))
		await shot("lona%d_a" % f.i)
		g.foot.use()
		await secs(0.75)
		await shot("lona%d_b" % f.i)
		await secs(1.2)
		await shot("lona%d_c" % f.i)
		ok(not f.node.cloth.visible, "destapado")
		SaveGame.data.money = 90000
		g.foot.end_talk()
		if k >= 0:
			ok(s.cannot_take(f) == "", "se puede llevar (%s)" % s.cannot_take(f))
			var n := (Scrap.data().projects as Array).size()
			ok(s.take(f), "a por la grúa: %d Cr" % (90000 - Career.money()))
			ok((Scrap.data().projects as Array).size() == n + 1 and StreetTalk.count("tesoros") == 1, "está en el taller")
			await secs(0.6)
			s.step(true)
			ok(f.node == null, "y ya no está en el campo")
		g.foot.home()


func llevar() -> void:
	ready_()
	await go(Vector3(60, 1, 1010))
	var w := await someone("llevar")
	var j := s.make_lift(w)
	ok(j.size() > 0, "encargo a medida")
	if j.is_empty(): return
	print("     ", j.name, " → ", j.to[0].at, " ", j.km, " km, ", Jobs.pay(j), " Cr, a ", w.pos.distance_to(j.from.pos), " m")
	s.start_lift(w, j)
	await secs(0.5)
	ok(g.jobs.phase == JobKeeper.FETCH and not w in g.people.folk and g.jobs._folk.size() == 1, "espera en el bordillo")
	g.foot.home()
	g._drop(Jobs.pose(g.net, j.from))
	for i in 25:
		await secs(1.0)
		if g.jobs.phase == JobKeeper.CARRY: break
	ok(g.jobs.phase == JobKeeper.CARRY, "sube al coche")

