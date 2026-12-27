extends Node
## Cambio de motor sin gráficos: catálogo, hueco, ficha resultante, compra, almacén, venta, guardado, red, copas y desguace.
## Uso: [-- parte=N] reparte los coches en cuatro para el repaso de todas las parejas
var fails := 0


func _ok(t: String, v: bool) -> void:
	if not v: fails += 1
	print("%s %s" % ["OK  " if v else "MAL ", t])


func _bad(l: Array, t: String) -> void: _ok("%s%s" % [t, "" if l.is_empty() else ": " + ", ".join(l.slice(0, 6))], l.is_empty())


func _ready() -> void:
	var part := -1
	for a in OS.get_cmdline_user_args(): if a.begins_with("parte="): part = int(a.get_slice("=", 1))
	if part >= 0: _pairs(part)
	else:
		_catalogue()
		_stock()
		_money()
		_cups()
		_look()
		_yard()
		_meets()
	print("RESULTADO MOTORES: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)
	get_tree().quit(1 if fails else 0)


func _catalogue() -> void:
	var kinds := {}
	var bad := []
	for e: String in Engines.ids():
		var d := Engines.of(e)
		kinds[d.kind] = true
		if not CarParts.engines().has(d.kind) or not ResourceLoader.exists("res://assets/shop/motor_%s.glb" % d.kind): bad.append(e + " sin modelo")
		if not FileAccess.file_exists("res://assets/audio/%s.json" % d.bank): bad.append(e + " sin sonido")
		var s := VehicleSpec.new()
		s.tech = {"engine": d.tech, "aspiration": d.asp}
		if CarParts.kind(s) != d.kind: bad.append("%s se despieza como %s" % [e, CarParts.kind(s)])
		if Engines.list_for("dunmore_bison").is_empty(): bad.append(e)
		var n := 0
		for c in Engines.data().cars: if Engines.closed(c) == "" and Engines.fits(c, e): n += 1
		if n < 10: bad.append("%s solo cabe en %d" % [e, n])
	_bad(bad, "%d motores de %d tipos, todos con modelo, sonido y coches donde caben" % [Engines.ids().size(), kinds.size()])
	_ok("están los que se pidieron: 4 en línea, V4, V8, y además 2, 3, 5 y 6 en línea, V6, V10, V12, bóxer y rotativo", ["i4", "v4", "v8", "i2", "i3", "i5", "i6", "v6", "v10", "v12", "h4", "h6", "rot"].all(func(k: String) -> bool: return kinds.has(k)))
	bad = []
	var kind_bad := []
	for id in VehicleSpec.list_ids():
		var b := Engines.bay(id)
		if not Engines.data().cars.has(id): bad.append(id)
		elif Engines.closed(id) == "":
			if Engines.list_for(id).size() < (1 if id == "hoshiro_mame" else 3): bad.append("%s solo admite %d" % [id, Engines.list_for(id).size()])
			for i in 3: if float(b.size[i]) > float(b.bay[i]): bad.append(id + " no admite ni el suyo")
			if b.k != CarParts.kind(VehicleSpec.peek(id)) and b.k != "i8": kind_bad.append("%s %s/%s" % [id, b.k, CarParts.kind(VehicleSpec.peek(id))])
	_bad(bad, "los %d coches tienen su hueco medido y admiten varios motores" % VehicleSpec.list_ids().size())
	_bad(kind_bad, "el despiece de cada coche es el de su tipo de motor")
	_ok("un V12 no cabe en un kei: «%s»" % Engines.why_not("hoshiro_koi", "v12_65"), Engines.why_not("hoshiro_koi", "v12_65").begins_with("No cabe: le faltan"))
	_ok("un eléctrico no admite ninguno: «%s»" % Engines.closed("tarvos_scossa" if VehicleSpec.list_ids().has("tarvos_scossa") else Array(VehicleSpec.list_ids()).filter(func(i: String) -> bool: return VehicleSpec.peek(i).is_electric())[0]), Array(VehicleSpec.list_ids()).filter(func(i: String) -> bool: return VehicleSpec.peek(i).is_electric()).all(func(i: String) -> bool: return Engines.closed(i) != ""))


## Todas las parejas que caben: fichas sanas
func _pairs(part: int) -> void:
	var ids: Array = Engines.data().cars.keys()
	var bad := []
	var n := 0
	var lo := 1e9
	var hi := 0.0
	var jump := 0.0
	for i in range(part, ids.size(), 4):
		var id: String = ids[i]
		if Engines.closed(id) != "": continue
		var s := VehicleSpec.peek(id)
		for e in Engines.list_for(id):
			var q := VehicleSpec.load_id(id)
			var f0 := q.freq_front
			Engines.apply(q, e)
			n += 1
			var nm := "%s con %s" % [id, e]
			if absf(q.peak_power().x - Engines.power(e)) > 2.0: bad.append(nm + ": otra potencia")
			if q.mass < s.mass * 0.55 or q.mass > s.mass * 1.6 or absf(q.mass - (s.mass - Engines.bay(id).kg + Engines.of(e).kg)) > 0.5: bad.append(nm + ": peso %d" % q.mass)
			if q.weight_front <= 0.25 or q.weight_front >= 0.72: bad.append(nm + ": reparto %.2f" % q.weight_front)
			if q.ratios.size() < s.ratios.size() or q.ratios.size() > 10: bad.append(nm + ": marchas")
			for k in q.ratios.size() - 1:
				jump = maxf(jump, q.ratios[k] / q.ratios[k + 1])
				if q.ratios[k + 1] >= q.ratios[k]: bad.append(nm + ": marchas desordenadas")
				if q.ratios[k] / q.ratios[k + 1] * 0.98 > q.redline / q.idle_rpm: bad.append(nm + ": salto imposible")
			if not is_finite(q.final_drive) or q.final_drive < 0.7 or q.final_drive > 40.0: bad.append(nm + ": grupo %.2f" % q.final_drive)
			if q.limiter <= q.redline or q.idle_rpm >= q.redline * 0.4: bad.append(nm + ": régimen")
			if absf(q.freq_front / f0 - 1.0) > 0.19: bad.append(nm + ": muelles")
			var v1 := q.redline * TAU / 60.0 / (q.ratios[0] * q.final_drive) * q.wheel_radius * 3.6
			lo = minf(lo, v1)
			hi = maxf(hi, v1)
			if v1 < 18.0 or v1 > 125.0: bad.append(nm + ": primera hasta %d km/h" % v1)
	_bad(bad, "%d parejas de coche y motor con la ficha sana (primera entre %d y %d km/h, salto mayor entre marchas %.2f)" % [n, lo, hi, jump])


func _stock() -> void:
	var a := VehicleSpec.load_id("solenne_pico")
	a.apply_tune({"eng": ""})
	var b := VehicleSpec.peek("solenne_pico")
	_ok("sin cambio, el coche queda idéntico", a.mass == b.mass and a.final_drive == b.final_drive and a.torque_curve == b.torque_curve and a.sound_bank == b.sound_bank and a.swapped == "")
	var td := TrackData.load_id(Circuits.HOME)
	var q := Perf.tuned("dunmore_vandal", {"eng": "v8_70c"})
	var z := Perf.tuned("dunmore_vandal", {"eng": "i4_16v"})
	_ok("más motor, más índice; menos motor, menos: %d < %d < %d" % [Perf.index(z, td), Perf.index(VehicleSpec.load_id("dunmore_vandal"), td), Perf.index(q, td)], Perf.index(z, td) < Perf.index(VehicleSpec.load_id("dunmore_vandal"), td) and Perf.index(q, td) >= Perf.index(VehicleSpec.load_id("dunmore_vandal"), td) - 5)
	_ok("con un motor ligero el morro pesa menos (%.3f y %.3f)" % [z.weight_front, q.weight_front], z.weight_front < q.weight_front and z.mass < q.mass)
	var f := Engines.figures(VehicleSpec.peek("hoshiro_sori"))
	_ok("las prestaciones calculadas del coche de serie son las medidas: %.2f s y %d km/h" % f, absf(f[0] - VehicleSpec.peek("hoshiro_sori").t_0_100) < 0.03 and absf(f[1] - VehicleSpec.peek("hoshiro_sori").v_max) < 1.0)
	var up := Perf.tuned("solenne_pico", {"eng": "v4_17", "up": {"engine": 3, "turbo": 2}})
	_ok("las mejoras se suman al motor nuevo: %d CV" % roundi(up.peak_power().x), up.peak_power().x > Engines.power("v4_17") * 1.5)


func _money() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 400000
	var u := Career.buy("solenne_pico", 5)
	var c := Career.car(u)
	Career.set_upgrade(u, "engine", 2)
	Career.set_upgrade(u, "brakes", 1)
	c.dmg.engine = 0.2
	var sv := Career.sell_value(c)
	var m := Career.money()
	var e := "v4_20t"
	var why := Engines.cannot_fit(c, e)
	if why != "":
		e = "v4_11r"
		why = Engines.cannot_fit(c, e)
	var k := Engines.cost(c, e)
	_ok("montar un %s en el Pico cuesta %s (%s de mano de obra)" % [Engines.name_of(e), Career.fmt(k), Career.fmt(Engines.labour(c.id, e))], why == "" and k > int(Engines.of(e).price))
	_ok("se monta y se cobra", Engines.fit(u, e) and Career.money() == m - k + 2500 and Engines.mounted(c) == e)      # más el logro del primer trasplante
	_ok("el motor nuevo llega sin mejoras y sin daños; los frenos siguen", Career.upgrade_level(c, "engine") == 0 and float(c.dmg.engine) == 0.0 and Career.upgrade_level(c, "brakes") == 1)
	_ok("la ficha con la que corre es la nueva: %d CV" % roundi(Career.spec_of(c).peak_power().x), roundi(Career.spec_of(c).peak_power().x) == Engines.power(e))
	_ok("vale más que antes, pero menos de lo que costó (%s)" % Career.fmt(Career.sell_value(c)), Career.sell_value(c) > sv and Career.sell_value(c) - sv < k)
	_ok("no se puede montar el mismo otra vez (%s)" % Engines.cannot_fit(c, e), not Engines.fit(u, e))
	_ok("uno que no cabe no se puede montar", not Engines.fit(u, "v12_65") and Engines.mounted(c) == e)
	c.dmg.engine = 0.3
	_ok("reparar un motor caro cuesta como el motor, no como el coche", Career.part_cost(c, "engine") > int((900 + 9500 * 0.1) * 0.3) + 100)
	var p0 := Career.upgrade_price(c, "engine", 1)
	_ok("y mejorarlo, también (%s)" % Career.fmt(p0), p0 > Career.upgrade_price({"id": c.id}, "engine", 1))
	Career.set_upgrade(u, "engine", 1)
	m = Career.money()
	_ok("volver al de serie: recupera sus mejoras y sus daños", Engines.fit(u, "") and Engines.mounted(c) == "" and not c.has("stock") and Career.upgrade_level(c, "engine") == 2 and is_equal_approx(float(c.dmg.engine), 0.2) and Career.money() == m - 600)
	_ok("el otro queda en el almacén con lo suyo", Engines.store().size() == 1 and Engines.store()[0].id == e and int(Engines.store()[0].up.engine) == 1 and is_equal_approx(float(Engines.store()[0].dmg), 0.3))
	var u2 := Career.buy("hoshiro_sori", 3)
	m = Career.money()
	_ok("se puede llevar a otro coche pagando solo la mano de obra", Engines.fit(u2, e, 0) and Career.money() == m - Engines.labour("hoshiro_sori", e) and Engines.store().is_empty() and Career.upgrade_level(Career.car(u2), "engine") == 1 and is_equal_approx(float(Career.car(u2).dmg.engine), 0.3))
	_ok("cambiar un motor por otro guarda el primero", Engines.fit(u2, "i4_16v") and Engines.store().size() == 1 and Engines.store()[0].id == e)
	m = Career.money()
	var pr := Engines.used_price(Engines.store()[0])
	_ok("vender el del almacén: %s de los %s que costó" % [Career.fmt(pr), Career.fmt(int(Engines.of(e).price))], pr < int(Engines.of(e).price) * 0.7 and Engines.sell(0) and Career.money() == m + pr and Engines.store().is_empty())
	# ni comprando y vendiendo se saca dinero
	var bad := []
	for id in ["solenne_pico", "dunmore_vandal", "tarvos_vento"]:
		var w := Career.new_car(id, 0)
		for q in Engines.list_for(id):
			var x := w.duplicate(true)
			x.eng = q
			if Career.sell_value(x) - Career.sell_value(w) > Engines.cost(w, q): bad.append("%s con %s" % [id, q])
			if Engines.used_price({"id": q}) >= int(Engines.of(q).price): bad.append(q)
	_bad(bad, "comprar un motor para revender el coche nunca da dinero")
	# sin dinero y almacén lleno
	SaveGame.data.money = 100
	_ok("sin dinero no se monta (%s)" % Engines.cannot_fit(Career.car(u2), "i4_twin"), not Engines.fit(u2, "i4_twin") and Engines.mounted(Career.car(u2)) == "i4_16v")
	SaveGame.data.money = 900000
	for i in Engines.STORE: Engines.store().append({"id": "i4_16v", "up": {}, "dmg": 0.0})
	_ok("con el almacén lleno hay que vender antes (%s)" % Engines.cannot_fit(Career.car(u2), "i4_twin"), not Engines.fit(u2, "i4_twin") and Engines.fit(u2, "i4_16v", 3) == true)
	# guardar y volver a abrir
	SaveGame.data.engines = [{"id": "v4_11r", "up": {"turbo": 1}, "dmg": 0.1}, {"id": "inventado"}, 7]
	Career.car(u).eng = "no_existe"
	Career.car(u).stock = {"up": {"turbo": 1}, "dmg": 0.0}
	SaveGame.save_game()
	SaveGame.data = {}
	SaveGame.load_game()
	_ok("al abrir la partida el motor sigue montado y el almacén se limpia de lo que no existe", Engines.mounted(Career.car(u2)) == "i4_16v" and Engines.store().size() == 1 and int(Engines.store()[0].up.turbo) == 1)
	_ok("un motor que ya no exista devuelve el de serie con sus mejoras", not Career.car(u).has("eng") and int(Career.car(u).up.turbo) == 1)
	_ok("logros: primer trasplante hecho", SaveGame.data.achievements.has("trasplante"))


func _cups() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 400000
	var c := Career.car(Career.buy("solenne_pico", 5))
	var d: Dictionary = CupGroups.of("power").filter(func(q: Dictionary) -> bool: return q.id == "cv_cv110")[0]
	_ok("de serie entra en la copa de 110 CV", Cups.why_not(d, c, 1) == "" or Cups.why_not(d, c, 1).begins_with("Te falta"))
	Engines.fit(c.uid, "v4_11r")
	var w := Cups.why_not(d, c, 1)
	_ok("con otro motor, no: «%s»" % w, "CV" in w)
	var o: Dictionary = CupGroups.of("make").filter(func(q: Dictionary) -> bool: return q.filter.model == "solenne_pico")[0]
	_ok("en la monomarca sí: la organización pone el motor de serie", not "CV" in Cups.why_not(o, c, 1) and not CupGroups.same(o, 0).has("eng"))
	var sp := Engines.base_of(c)
	_ok("su clase pasa de %s a %s" % [VehicleSpec.class_of(VehicleSpec.peek(c.id).index), VehicleSpec.class_of(sp.index)], sp.index > VehicleSpec.peek(c.id).index + 40)
	_ok("el índice de rally también lo nota", RallyKit.index(c.id, {"eng": "v4_11r"}) != RallyKit.index(c.id, {}))


func _look() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 400000
	var c := Career.car(Career.buy("hoshiro_sori", 5))
	Engines.fit(c.uid, "rot_13")
	var l := Look.of_car(c)
	_ok("los demás reciben qué motor llevas", l.eng == "rot_13" and Look.checked(JSON.parse_string(JSON.stringify(l))).eng == "rot_13")
	_ok("y si llega uno inventado se ignora", Look.checked({"eng": "../../x"}).eng == "" and Look.checked({"eng": 5}).eng == "")
	Career.apply_look(c.uid, l)
	_ok("la personalización no guarda el motor", not c.get("look", {}).has("eng"))
	var r := RemoteCar.make({"id": 7, "car": c.id, "look": l, "name": "Ana"}, false)
	_ok("el coche de un amigo suena y pesa como el suyo (%s)" % r.spec.sound_bank, r.spec.sound_bank == "rotativo" and r.spec.swapped == "rot_13")
	r.free()
	_ok("el sonido que se descarga es el del motor nuevo", Packs.sound("rotativo") in Packs.need([c.id], true, "rot_13"))
	_ok("bajo el capó va el motor nuevo", Packs.engine("rot") in HoodKit.packs(c.id, l))


func _yard() -> void:
	SaveGame.new_game()
	var bad := []
	for id in ["kessin_k86", "kessin_k64", "edelhorn_firn", "edelhorn_bergkonig", "solenne_pico"]:
		if not VehicleSpec.peek(id).scrappable(): continue
		var p := Scrap.make(77, 0, [], id)
		# como lo guardaba la versión anterior: con las piezas de un cuatro en línea
		var now: Array = p.parts.keys()
		for k in now: if CarParts.ENGINE.has(CarParts.split(k)[0]): p.parts.erase(k)
		for k in CarParts.pieces("i4", 0, false): p.parts[k] = [0.5, Scrap.ST_ON, 0, 1]
		var d := Scrap.defaults()
		d.projects = [p]
		d.inv = [{"k": "piston_4", "id": id, "c": 0.4, "q": 0}, {"k": "pieza_rara", "id": id, "c": 0.4, "q": 0}]
		SaveGame.data.scrap = d
		Scrap.data()
		var defs := CarParts.of(id)
		for k in defs: if not p.parts.has(k): bad.append("%s sin %s" % [id, k])
		for k in p.parts: if not defs.has(k): bad.append("%s con %s de más" % [id, k])
		for x in SaveGame.data.scrap.inv: if CarParts.ENGINE.has(CarParts.split(x.k)[0]) and not defs.has(x.k): bad.append("almacén %s" % x.k)
	_bad(bad, "los proyectos del desguace empezados con el motor equivocado se completan")


func _meets() -> void:
	var n := 0
	var all := 0
	var bad := []
	for i in 160:
		var ids := VehicleSpec.list_ids()
		var id: String = ids[(i * 7) % ids.size()]
		if VehicleSpec.peek(id).odd(): continue
		all += 1
		var w := Meets.owner_of(id, "potencia", "Ana", 1000 + i)
		var e := Engines.mounted(w.car)
		if e == "": continue
		n += 1
		if not Engines.fits(id, e): bad.append(id)
		if Look.of_car(w.car).eng != e: bad.append(id + " apariencia")
	_bad(bad, "en las quedadas, %d de %d coches de potencia llevan otro motor, y todos caben" % [n, all])
	_ok("ni todos ni ninguno", n > all / 8 and n < all * 2 / 3)
