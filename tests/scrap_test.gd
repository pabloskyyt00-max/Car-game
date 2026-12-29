extends Node
## Desguace y taller sin gráficos: todos los coches se rompen, se desmontan enteros, se arreglan y pasan la ITV; y las cuentas salen.
## Uso: -- [parte] [de cuántas]  (reparte los coches para probar en paralelo; con 38 partes, cuatro coches en cada una)
var bad := 0


func ok(c: bool, t: String) -> void:
	if not c:
		bad += 1
		if bad < 25: print("FALLO ", t)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var part := int(a[0]) if a.size() else 0
	SaveGame.data = SaveGame._defaults()
	if part == 0: _yard()
	_cars(part, int(a[1]) if a.size() > 1 else 38)
	print("PARTE %d: %s" % [part, "CORRECTA" if bad == 0 else "%d FALLOS" % bad])
	get_tree().quit(bad)


## Desmonta todo lo desmontable, en el orden que sea posible
func strip(p: Dictionary) -> int:
	var n := 0
	if Scrap.cannot_lift_engine(p) == "": Scrap.lift_engine(p)
	var go := true
	while go:
		go = false
		for k in p.parts:
			if Scrap.cannot_remove(p, k) == "":
				Scrap.remove(p, k)
				n += 1
				go = true
		if p.engine == "coche" and Scrap.cannot_lift_engine(p) == "":
			Scrap.lift_engine(p)
			go = true
	return n


func build(p: Dictionary) -> void:
	var go := true
	while go:
		go = false
		for k in p.parts:
			if Scrap.cannot_mount(p, k) == "":
				Scrap.mount(p, k)
				go = true
		if p.engine != "coche" and Scrap.cannot_drop_engine(p) == "":
			Scrap.drop_engine(p)
			go = true


## Arregla como lo haría un jugador con cabeza: lo barato, salvo lo que no conviene de segunda mano
func fix(p: Dictionary) -> void:
	for k in p.parts:
		if k.begins_with("z"): continue
		var a: Array = p.parts[k]
		if a[1] != 0 and a[0] >= 0.55: continue
		var used := CarParts.price(p.id, k, 1)
		if a[1] != 0 and Scrap.can_fix(p.id, k, a[0]) and Scrap.fix_cost(p.id, k, a[0]) <= used: ok(Scrap.repair(p, k), "arreglar " + k)
		else: ok(Scrap.buy_part(p, k, 2 if CarParts.split(k)[0] in ["bateria", "correa", "filtro_aceite", "filtro_aire", "junta"] or k.begins_with("neum") or k.begins_with("pastilla") else 1), "comprar %s: %s" % [k, Scrap.cannot_get(p, k)])


func body(p: Dictionary) -> void:
	if not p.aligned: ok(Scrap.align(p), "bancada")
	for k in p.parts:
		if not k.begins_with("z"): continue
		var z := int(k.substr(1))
		if p.parts[k][1] == 0 or p.parts[k][0] < 0.25 and z <= 10:
			if p.parts[k][1] == 1: Scrap.remove(p, k)
			ok(Scrap.buy_part(p, k, 1), "panel " + k)
		if p.parts[k][1] == 2: ok(Scrap.mount(p, k), "montar panel %s %s" % [k, Scrap.cannot_mount(p, k)])
		for i in range(p.body.dents.size() - 1, -1, -1): if int(p.body.dents[i][8]) == z: Scrap.fix_dent(p, i)
		if float(p.body.zh[z]) > 0.0: ok(Scrap.pro_zone(p, z), "chapista")
		var s := Scrap.zone_state(p, z)
		if s.ok: continue
		if s.paint:
			for st in 4: ok(Scrap.pay_step(p, z, st), "material")
			p.body.cov[str(z)] = [1.0, 1.0, 1.0, 1.0]
		else: p.body.cov[str(z)] = [1.0, 0.0, 0.0, 0.0]
		ok(Scrap.zone_state(p, z).ok, "zona %d acabada" % z)


func _cars(part: int, of: int) -> void:
	var ids := VehicleSpec.list_ids()
	var st := Scrap.STORIES.keys()
	var rel := {}
	var n := 0
	var t0 := Time.get_ticks_msec()
	for i in range(part, ids.size(), of):
		var id: String = ids[i]
		var defs := CarParts.of(id)
		ok(defs.size() > 60, "%s tiene %d piezas" % [id, defs.size()])
		for j in st.size():
			var s: String = st[j]
			var l := Scrap.make(1000 * i + j, 0, [], id, s)
			ok(JSON.stringify(l) == JSON.stringify(Scrap.make(1000 * i + j, 0, [], id, s)), "misma semilla, mismo coche: " + id)
			SaveGame.data.money = 90000000
			SaveGame.data.scrap = {}
			var p: Dictionary = JSON.parse_string(JSON.stringify(l))      # como si viniera de una partida guardada
			var u := Scrap._adopt(p, int(p.ask), Scrap.tow_cost(p), "urgente")
			p = Scrap.project(u)
			var v := VehicleSpec.load_id(id).price
			ok(p.ask >= v * 0.035 and p.ask < v * 0.7 + 200, "%s %s pide %d de %d" % [id, s, p.ask, v])
			ok(not Scrap.itv_faults(p).is_empty(), "%s %s: pasa la ITV sin tocarlo" % [id, s])
			if j % 3 == 0: _chains(p)
			strip(p)
			for k in p.parts: ok(p.parts[k][1] != 1 or defs[k].get("weld", false), "%s %s: no se deja quitar %s (%s)" % [id, s, k, Scrap.cannot_remove(p, k)])
			fix(p)
			body(p)
			build(p)
			for k in p.parts: ok(p.parts[k][1] == 1, "%s %s: no se deja montar %s (%s)" % [id, s, k, Scrap.cannot_mount(p, k)])
			ok(p.engine == "coche", "%s motor dentro: %s" % [id, Scrap.cannot_drop_engine(p)])
			var r := Scrap.itv(p)
			ok(r.ok, "%s %s ITV: %s" % [id, s, r.faults.slice(0, 3)])
			var q := Scrap.quality(p)
			var gain := Scrap.market(p, q) - Scrap.invested(p)
			if not rel.has(s): rel[s] = []
			rel[s].append([float(gain) / v, float(gain), q, float(p.ask) / v])
			n += 1
	for s in rel:
		var m := [0.0, 0.0, 0.0, 0.0]
		var lo := 9.0
		for x in rel[s]:
			lo = minf(lo, x[0])
			for i in 4: m[i] += x[i] / rel[s].size()
		print("%-12s margen %5.1f %% (peor %5.1f)  calidad %.2f  precio %4.1f %%" % [s, m[0] * 100, lo * 100, m[2], m[3] * 100])
	print("%d restauraciones en %d ms" % [n, Time.get_ticks_msec() - t0])


func _yard() -> void:
	SaveGame.data.money = 60000
	var a := Scrap.lots()
	ok(a.size() == Scrap.LOTS, "número de lotes")
	for l in a: print("  %-22s %-12s pide %7s  arreglo ~%7s  valdría %7s  grúa %s" % [l.id, l.story, Career.fmt(l.ask), Career.fmt(Scrap.estimate(l)), Career.fmt(Scrap.market(l, 0.8)), Career.fmt(Scrap.tow_cost(l))])
	ok(a.filter(func(l: Dictionary) -> bool: return l.ask < 9000).size() >= 2, "hay coches baratos")
	var ids := a.map(func(l: Dictionary) -> String: return l.id)
	ok(ids.size() == ids.reduce(func(acc: Array, x: String) -> Array: return acc if x in acc else acc + [x], []).size(), "sin repetidos")
	ok(Scrap.seconds_left() > 0 and Scrap.seconds_left() <= 300, "cuenta atrás")
	# regateo
	var r := {}
	for i in 4:
		r = Scrap.haggle(0, 0.5)
		if r.end: break
	ok(not r.ok and r.end, "un regateo abusivo acaba mal")
	ok(Scrap.haggle(0, 0.01).ok == false, "después no hay más que hablar")
	ok(Scrap.haggle(1, 0.02).ok and Scrap.lot_price(1) < a[1].ask, "un regateo razonable baja el precio")
	var m := Career.money()
	ok(Scrap.inspect(1) and Career.money() < m and a[1].parts.values().all(func(x: Array) -> bool: return x[3] == 1), "la inspección lo enseña todo")
	ok(Scrap.keep(2) and Scrap.lots()[2] == null, "reserva")
	# compra con grúa: tarda y llega
	m = Career.money()
	var u := Scrap.buy(1, "grua")
	ok(u > 0 and Career.money() == m - Scrap.lot_price(1) - Scrap.tow_cost(a[1]), "compra con grúa")
	ok(Scrap.lots()[1] == null and Scrap.project(u).where == "camino", "sale del desguace y va en la grúa")
	ok(Scrap.buy(3, "grua") == 0, "sin plaza no se compra otro")
	Scrap.clock_offset = Scrap.PERIOD
	ok(Scrap.arrivals().size() == 1, "la grúa llega")
	var b := Scrap.lots()
	ok(b.all(func(l: Variant) -> bool: return l != null) and range(8).any(func(i: int) -> bool: return b[i].seed != a[i].seed), "a los 5 minutos hay coches nuevos")
	ok(not Scrap.kept().is_empty(), "la reserva sigue")
	SaveGame.data = JSON.parse_string(JSON.stringify(SaveGame.data))
	ok(Scrap.project(u).id == a[1].id and Scrap.shelf().size() >= 10, "sobrevive al guardado")
	Scrap.clock_offset += 3700
	ok(Scrap.kept().is_empty(), "la reserva caduca")
	# cuántos se pueden traer rodando y cuántos arrancan
	var go := 0
	var run := 0
	var asks := []
	var why := {}
	for s in 60:
		Scrap.clock_offset += Scrap.PERIOD
		for l in Scrap.lots():
			if Scrap.can_drive_home(l): go += 1
			if Scrap.start(l, true).ok:
				run += 1
				why[Scrap._no_road(l)] = int(why.get(Scrap._no_road(l), 0)) + 1
			asks.append(l.ask)
	asks.sort()
	print("  de 480 lotes arrancan %d y %d pueden venir rodando; precio: mín %d, mediana %d, máx %d" % [run, go, asks[0], asks[240], asks[-1]], why)
	ok(go > 15 and go < 240, "algunos vienen rodando")
	Scrap.clock_offset = 0


## Las listas de «lo que estorba» y «lo que falta por montar» se pueden seguir al pie de la letra
func _chains(p0: Dictionary) -> void:
	var p: Dictionary = p0.duplicate(true)
	var defs := CarParts.of(p.id)
	var k: String = defs.keys().filter(func(x: String) -> bool: return Scrap.on(p, x) and not defs[x].get("weld", false)).pick_random()
	var deep: Array = defs.keys().filter(func(x: String) -> bool: return Scrap.on(p, x) and x.begins_with("piston") or x == "rotor" or x == "ciguenal")
	for t in [k] + deep.slice(0, 1):
		for x in Scrap.chain_off(p, t):
			if x == "#motor": ok(Scrap.lift_engine(p), "%s sacar motor: %s" % [p.id, Scrap.cannot_lift_engine(p)])
			else: ok(Scrap.remove(p, x).ok, "%s quitar %s para %s: %s" % [p.id, x, t, Scrap.cannot_remove(p, x)])
		ok(not Scrap.on(p, t), "quitada " + t)
	ok(Scrap.next_step(p).size() == 3, "siguiente paso")
	Scrap.order(p, Scrap.to_order(p, 0.0), 2)
	for t in p.parts:
		if Scrap.on(p, t): continue
		var c := Scrap.chain_on(p, t)
		ok(c.miss.is_empty(), "%s: no falta nada para %s (%s)" % [p.id, t, c.miss])
		for x in c.keys:
			if x == "#motor": ok(Scrap.drop_engine(p), "%s meter motor: %s" % [p.id, Scrap.cannot_drop_engine(p)])
			else: ok(Scrap.mount(p, x), "%s montar %s para %s: %s" % [p.id, x, t, Scrap.cannot_mount(p, x)])
	if p.engine != "coche": ok(Scrap.drop_engine(p), "motor dentro")
	ok(p.parts.keys().all(func(x: String) -> bool: return Scrap.on(p, x)), p.id + ": todo montado siguiendo las listas")
