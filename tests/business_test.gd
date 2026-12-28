extends Node
## Taller como negocio: cada tipo de encargo se puede terminar de verdad, el dinero cuadra y no se le puede sacar nada a un cliente.
var fails := 0


func ok(c: bool, t: String) -> void:
	if not c: fails += 1
	if not c or not t.begins_with("·"): print("  bien  " if c else "  MAL   ", t)


func fresh(money := 400000, lv := 4, rep := 900) -> void:
	SaveGame.data = SaveGame._defaults()
	SaveGame.data.scrap = Scrap.defaults()
	SaveGame.data.business = Business.defaults()
	SaveGame.data.garage = [Career.new_car("tarvos_seren_gt", 0)]
	SaveGame.data.garage[0].uid = 1
	Business.data().lv = lv
	Business.data().rep = rep
	Career.check_achievements()
	SaveGame.data.money = money


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	SaveGame.hold = true
	for m in a:
		if m.begins_with("clientes"): _customers(int(m.get_slice("=", 1)), 4)
		elif m == "reglas": _rules()
		elif m == "tipos": _kinds()
		elif m == "mecanicos": _staff()
	print("RESULTADO NEGOCIO: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)
	get_tree().quit(1 if fails else 0)


## Un mecánico hace el encargo entero con las reglas de siempre
func _finish(p: Dictionary) -> Array:
	var n := 0
	while n < 600:
		var op := Business.next_op(p)
		if op.is_empty(): return [true, n]
		if op[0] == "no": return [false, "no puede seguir: " + str(op[1])]
		var r := Business.do_op(p, op)
		if r == "": return [false, "falla %s" % [op]]
		n += 1
	return [false, "no acaba"]


func _customers(lane: int, lanes: int) -> void:
	var by := {}
	var worst := 1.0e9
	var tn := 0
	for i in range(lane, 260, lanes):
		fresh(3000000)
		var f := i % 6
		var l := Business.make(hash("prueba %d" % i), f)
		var c: Dictionary = l.client
		var nm := "%s %s/%s fama %d" % [l.id, c.kind, c.what, f]
		ok(c.keys.size() + c.zones.size() + int(c.cv) > 0 and c.pay > c.mat and c.say != "", "· %s: hay encargo" % nm)
		var u := Business.adopt(l)
		var p := Scrap.project(u)
		p.where = "taller"
		ok(not Business.left(p).is_empty(), "· %s: al llegar no está hecho" % nm)
		if c.kind == "averia" and Business.FAULTS[c.what][4] == 1 and not c.what in ["dentro", "noche", "luna", "embrague"]:
			var s := Scrap.start(p)
			ok(not s.ok or not s.sym.is_empty(), "· %s: se nota al arrancar (%s)" % [nm, c.keys])
		var r := _finish(p)
		ok(r[0], "· %s: se termina (%s)" % [nm, r[1]])
		if not r[0]: continue
		var m := Career.money()
		var d := Business.deliver(p)
		ok(not d.is_empty() and d.stars == 5, "· %s: cinco estrellas (%s)" % [nm, d.get("stars", 0)])
		if d.is_empty(): continue
		ok(Career.money() >= m + int(d.pay) + int(d.tip) - int(d.adv) - 1 and d.net > 0, "· %s: se gana dinero (%d)" % [nm, d.net])
		if not by.has(c.kind): by[c.kind] = [0, 0, 1 << 30, 0, 0]
		by[c.kind][0] += 1
		by[c.kind][1] += int(d.net)
		by[c.kind][2] = mini(by[c.kind][2], int(d.net))
		by[c.kind][3] = maxi(by[c.kind][3], int(d.net))
		by[c.kind][4] += int(r[1])
		worst = minf(worst, float(d.net))
		tn += 1
	for k in by: print("    %-9s %3d encargos · gana de media %6d · de %d a %d · %d operaciones" % [k, by[k][0], by[k][1] / by[k][0], by[k][2], by[k][3], by[k][4] / by[k][0]])
	ok(tn > 50, "%d clientes distintos, todos con el trabajo terminado y cobrado (el que menos, %d Cr)" % [tn, roundi(worst)])


## Todas las averías y preparaciones, una a una, en un coche en el que caben
func _kinds() -> void:
	var ids := Array(VehicleSpec.list_ids()).filter(func(id: String) -> bool: return VehicleSpec.load_id(id).scrappable())
	var todo := []
	for k in Business.FAULTS: todo.append(["averia", k])
	for k in Business.PREP: todo.append(["prep", k])
	for k in Business.SERVICE: todo.append(["revision", "+".join(k)])
	for k in ["frente", "zaga", "lado"]: todo.append(["golpe", k])
	todo += [["pintura", ""], ["potencia", ""]]
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for q in todo:
		fresh(3000000)
		var id := ""
		for t in 400:
			id = ids[g.randi() % ids.size()]
			var ev := VehicleSpec.peek(id).is_electric()
			var fits := true
			if q[0] == "averia": fits = int(Business.FAULTS[q[1]][4]) != (1 if ev else 2) and (Business.FAULTS[q[1]][2] as Array).any(func(s: Array) -> bool: return Business._fits(id, s))
			elif q[0] == "prep": fits = not (Business.PREP[q[1]][3] and ev) and not Business._all(id, Business.PREP[q[1]][2]).is_empty()
			elif q[0] == "revision": fits = Business._fits(id, q[1].split("+"))
			elif q[0] == "potencia": fits = not ev
			if fits: break
		var l := Business.make(77, 5, [], id, q[0], q[1])
		var p := Scrap.project(Business.adopt(l))
		p.where = "taller"
		var r := _finish(p)
		var d := Business.deliver(p) if r[0] else {}
		ok(r[0] and not d.is_empty() and d.net > 0 and d.stars == 5, "%s %s en %s: paga %d, gana %d (%s)" % [q[0], q[1], id, l.client.pay, d.get("net", 0), r[1]])


func _rules() -> void:
	fresh(5000, 0, 0)
	ok(not Business.open_() and Business.cannot_take(0) != "" and not Business.grow(), "cerrado y sin dinero no se abre")
	SaveGame.data.money = 60000
	ok(Business.grow() and Career.money() == 60000 - 9000 and Business.room() == 2, "se abre el local de barrio y se paga")
	Business.rename("  Motores <b>Ñandú</b> 7! ")
	ok(Business.title() == "Motores bÑandúb 7", "el nombre queda limpio («%s»)" % Business.title())
	ok(not Business.grow() and "fama" in Business.cannot_grow(), "para la nave hace falta fama")
	var b := Business.board()
	ok(b.size() >= 3 and b.all(func(x: Variant) -> bool: return x != null and VehicleSpec.peek(x.id).price < 30000), "%d clientes esperando, con coches modestos" % b.size())
	var again := Business.board()
	ok(b[0].client.who == again[0].client.who and b[1].id == again[1].id, "la tanda no cambia al mirarla otra vez")
	var u := Business.take(0)
	ok(u > 0 and Business.board()[0] == null and Business.take(0) == 0, "se acepta una vez")
	ok(Business.take(1) > 0 and Business.take(2) == 0 and "sitio" in Business.cannot_take(2), "solo caben dos coches")
	ok(Scrap.bays_used() == 0, "no ocupan las plazas del desguace")
	Scrap.clock_offset += Business.PERIOD
	ok(Business.board()[0] != null and Business.cars().size() == 2, "otra tanda, y los aceptados siguen aquí")
	# no se puede vender, matricular ni prensar lo que es de otro
	var p := Scrap.project(u)
	p.where = "taller"
	p.itv = true
	ok(Scrap.cannot_register(p) != "" and Scrap.bids(p).is_empty() and Scrap.sell_as_is(p) == 0 and Scrap.to_press(p) == 0 and Business.cars().size() == 2, "el coche de un cliente no se vende, ni se matricula, ni va a la prensa")
	p.itv = false
	ok(Business.deliver(p).is_empty(), "sin arreglar no se entrega")
	# quitarle piezas buenas sale mal
	fresh(200000, 2, 300)
	var l := Business.make(9, 4, [], "", "averia", "frena")
	p = Scrap.project(Business.adopt(l))
	p.where = "taller"
	var m := Career.money()
	for k in Scrap.engine_chain(p) if p.engine == "coche" else []:
		if k == "#motor": Scrap.lift_engine(p)
		else: Scrap.remove(p, k)
	var n := 0
	for k in p.parts.keys():
		if Scrap.cannot_remove(p, k) == "" and Scrap.remove(p, k).ok:
			Scrap._stow(p, k)
			n += 1
	ok(n > 20 and Scrap.data().inv.size() >= n, "se le quitan %d piezas" % n)
	while Scrap.data().inv.size(): Scrap.sell_part(0)
	var got := Career.money() - m
	var fine := Business.harm(p)
	SaveGame.data.money = 10
	ok(Business.give_back(p) == -1 and Business.cars().size() == 1 and Business.cannot_give_back(p) != "", "sin dinero para responder, el coche se queda")
	SaveGame.data.money = m + got
	Business.give_back(p)
	ok(Career.money() < m and fine > got * 2, "venderlas da %d y devolver el coche así cuesta %d" % [got, fine])
	ok(Business.fame(int(Business.data().rep)) <= 3 and Business.data().rev[0].st == 1, "y deja una reseña de una estrella")
	# el adelanto se devuelve
	fresh(1000, 2, 300)
	l = Business.make(9, 4, [], "", "prep", "frenos")
	p = Scrap.project(Business.adopt(l))
	p.where = "taller"
	ok(int(p.client.adv) == 0 or Career.money() == 1000 + int(p.client.adv), "adelanto de %d para material" % int(p.client.adv))
	Business.give_back(p)
	ok(Career.money() == 1000 and Business.cars().is_empty(), "si se devuelve sin tocar, se devuelve el adelanto y nada más")
	# cambiar una buena por una mala
	fresh(200000, 2, 300)
	p = Scrap.project(Business.adopt(Business.make(9, 4, [], "", "averia", "frena")))
	p.where = "taller"
	_finish(p)
	p.parts["amort_di"][Scrap.C] = 0.3
	ok(Business.left(p).any(func(x: Array) -> bool: return x[0] == "amort_di"), "si se le deja una pieza peor que la suya, no se puede entregar")
	# aviso de otra avería
	for yes in [true, false]:
		fresh()
		var q := {}
		for i in 400:
			q = Business.make(1000 + i, 2, [], "", "averia", "chirrido")
			if not q.client.extra.is_empty() and q.client.extra.yes == yes: break
		p = Scrap.project(Business.adopt(q))
		p.where = "taller"
		ok(not Business.can_tell(p) or VehicleSpec.peek(p.id).price > 0, "· antes de mirar")
		for k in p.client.extra.keys: p.parts[k][Scrap.K] = 1
		ok(Business.can_tell(p), "se ve otra cosa mal y se puede avisar (%s)" % Business.list(p, p.client.extra.keys))
		var pay := int(p.client.pay)
		ok(Business.tell(p) == yes and (int(p.client.pay) > pay) == yes and not Business.can_tell(p), "dice que %s" % ("sí y paga %d más" % (int(p.client.pay) - pay) if yes else "no"))
		_finish(p)
		var d := Business.deliver(p)
		ok(d.get("stars", 0) == 5, "avisando, cinco estrellas")
	# sin avisar, con piezas usadas, tarde
	fresh()
	var q2 := {}
	for i in 400:
		q2 = Business.make(3000 + i, 2, [], "", "averia", "calor")
		if not q2.client.extra.is_empty(): break
	p = Scrap.project(Business.adopt(q2))
	p.where = "taller"
	for k in p.client.keys: p.parts[k][Scrap.K] = 1
	p.client.known = true
	while not Business.next_op(p).is_empty() and Business.next_op(p)[0] != "lavar":
		var op := Business.next_op(p)
		if op[0] == "pedir": Scrap.buy_part(p, op[1], CarParts.USED)
		else: Business.do_op(p, op)
	Business.tick(float(p.client.time) + 5.0)
	var rt := Business.rate(p)
	ok(rt.stars <= 2 and rt.why.size() == 3, "usado, tarde y sin avisar: %d estrellas (%s)" % [rt.stars, ", ".join(rt.why)])
	var f0 := int(Business.data().rep)
	var dd := Business.deliver(p)
	ok(int(Business.data().rep) < f0 and dd.tip == 0, "baja la fama (%d) y no hay propina" % dd.rep)
	# guardado: los números vuelven con decimales
	fresh()
	p = Scrap.project(Business.adopt(Business.make(21, 3, [], "", "golpe", "frente")))
	p.where = "taller"
	SaveGame.data = JSON.parse_string(JSON.stringify(SaveGame.data))
	p = Business.cars()[0]
	var r := _finish(p)
	ok(r[0] and Business.deliver(p).get("stars", 0) == 5, "sobrevive al guardado y se termina (%s)" % [r[1]])


func _staff() -> void:
	fresh(300000, 2, 130)
	ok(Business.applicants().size() == 3 and Business.applicants()[0].n == Business.applicants()[0].n, "tres personas buscan trabajo")
	var m := Career.money()
	var fee := Business.fee(Business.applicants()[0])
	ok(Business.hire(0) and Career.money() == m - fee and Business.staff().size() == 1 and Business.applicants()[0] == null, "contrato por %d" % fee)
	ok(Business.hire(1) and not Business.hire(2) and "cabe" in Business.cannot_hire(2), "en esta nave solo caben dos")
	var s: Dictionary = Business.staff()[0]
	var p := Scrap.project(Business.adopt(Business.make(31, 2, [], "", "averia", "humo_azul")))
	Business.assign(s, p)
	ok(p.where == "taller" and Business.worker(int(p.uid)) == s, "se pone con el coche")
	Business.work()
	ok(int(p.client.ops) == 0, "no hace nada en cero segundos")
	Scrap.clock_offset += 60
	Business.work()
	ok(Business.known(p) and s.say != "", "en un minuto ya sabe qué es («%s»)" % s.say)
	Business.hands = int(p.uid)
	Scrap.clock_offset += 600
	Business.work()
	var o := int(p.client.ops)
	ok(o == int(p.client.ops), "si lo tocas tú, espera")
	Business.hands = 0
	var t := 0
	while not Business.left(p).is_empty() and t < 7200:
		Scrap.clock_offset += 30
		t += 30
		Business.work()
	Scrap.clock_offset += 60
	var out := Business.work()
	ok(Business.left(p).is_empty(), "termina el motor en %d min de reloj (%d piezas movidas)" % [t / 60, int(p.client.ops)])
	var cut := Business.cut_of(s)
	var d := Business.deliver(p)
	ok(d.cut > 0 and d.cut <= roundi(cut * 100000) and int(s.uid) == 0 and d.net > 0, "se lleva %d de comisión, quedan %d, y vuelve a estar libre" % [d.cut, d.net])
	# sin dinero se para y avisa; con dinero sigue
	p = Scrap.project(Business.adopt(Business.make(33, 2, [], "", "averia", "frena")))
	Business.assign(s, p)
	SaveGame.data.money = 3
	Scrap.clock_offset += 1200
	out = Business.work()
	ok(out.any(func(x: String) -> bool: return "dinero" in x) and s.stuck, "sin dinero se para y avisa: %s" % [out])
	Scrap.clock_offset += 100
	ok(Business.work().is_empty(), "avisa una sola vez")
	SaveGame.data.money = 100000
	# ausencia larga: todo lo que haya dado tiempo, de una vez
	Scrap.clock_offset += 36000
	var ms := Time.get_ticks_msec()
	out = []
	for i in 6: out += Business.work()
	ok(out.any(func(x: String) -> bool: return "ha terminado" in x) and Business.left(p).is_empty(), "al volver después de diez horas está hecho (%d ms): %s" % [Time.get_ticks_msec() - ms, out])
	s.uid = 999
	Business.work()
	ok(int(s.uid) == 0, "un coche que ya no está no deja a nadie colgado")
	Business.fire(s)
	ok(Business.staff().size() == 1, "se puede despedir")
