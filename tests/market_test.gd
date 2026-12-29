extends "res://tests/cloud_test.gd"
## El mercado con el juego de verdad: V pone coches a la venta, C los compra y V cobra; con cortes de conexión por medio.
func _open(p: Callable) -> void:
	m.stack = [m.page_home]
	m.go(p)
	await frames()


func _settled() -> bool: return await until(func() -> bool: return not Market.busy and m.market._wait == "" and not m.market._dirty, 12.0)
func _slim(c: Dictionary) -> String:
	var o := c.duplicate(true)
	for k in ["uid", "paid"]: o.erase(k)
	return JSON.stringify(JSON.parse_string(JSON.stringify(o)), "", true)


func _account() -> void:
	Cloud.create()
	ok(await until(idle), "cuenta creada")


func _v_vende() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 2000000
	SaveGame.data.slots = 6
	_junk()
	var a := Career.buy("solenne_pico", 3)
	Career.set_upgrade(a, "engine", 2)
	Career.set_upgrade(a, "brakes", 1)
	Career.buy_tyres(a, "Semislick")
	Engines.fit(a, Engines.list_for("solenne_pico")[2])
	var car := Career.car(a)
	car.look = {"plate": "HOLA", "c2": 4, "pattern": 2}
	car.km = 812.5
	car.dmg.aero = 0.2
	car.setups[0] = {"bias": 0.6}
	var b := Career.buy("norrland_rask", 1)
	RallyKit.fit(b, "pods", 2)
	Career.buy("hoshiro_mame", 1)
	await _open(m.market.page_mine)
	ok(says("hace falta tener la partida en la nube"), "sin cuenta lo explica")
	await _account()
	await _open(m.market.page_market)
	ok(await until(func() -> bool: return says("no hay ningún coche"), 8.0), "mercado vacío")
	await _open(m.garage.page_sell.bind(a))
	await press("Venderlo a otro jugador")
	var was := _slim(car)
	ok(says("Recibes"), "dice lo que se recibe")
	m.market._price = 12000 if 12000 <= int(Market.limits(car)[1]) else int(Market.limits(car)[1])
	m._rebuild()
	await press("Ponerlo a la venta")
	ok(await _settled() and Career.car(a).is_empty() and Market.mine.size() == 1 and says("Quedan 7 días"), "a la venta y fuera del garaje")
	await press_row(0)
	await press("Recogerlo")
	ok(await _settled() and Market.mine.is_empty() and Career.garage().size() == 3, "recogido")
	ok(_slim(Career.garage()[-1]) == was, "vuelve idéntico, con su matrícula y sus reglajes")
	if _slim(Career.garage()[-1]) != was: print("     ", was, "\n     ", _slim(Career.garage()[-1]))
	a = int(Career.garage()[-1].uid)
	# Una moto se vende igual que un coche
	var mo := Career.buy("brennard_merlin", 2)
	Career.set_upgrade(mo, "engine", 1)
	Career.buy_tyres(mo, "Moto slick")
	Career.car(mo).look = {"c2": 3}
	Career.car(mo).km = 77.0
	var bike := _slim(Career.car(mo))
	ok(await Market.put(mo, roundi(Market.limits(Career.car(mo))[1] * 0.8)) == "" and Career.car(mo).is_empty() and Market.mine.size() == 1, "una moto a la venta")
	await _open(m.market.page_mine)
	await press_row(0)
	await press("Recogerlo")
	ok(await _settled() and _slim(Career.garage()[-1]) == bike, "y recogida, idéntica")
	Career.sell(int(Career.garage()[-1].uid))
	var url := Cloud.url
	Cloud.url = "http://127.0.0.1:9"
	ok((await Market.put(a, 12000)).begins_with("Sin conexión") and Career.car(a).is_empty() and Market.data().pend.size() == 1, "sin conexión queda apuntado")
	Cloud.url = url
	await Market.refresh()
	ok(Market.data().pend.is_empty() and Market.mine.size() == 1, "y se pone al volver")
	await Market.put(b, 60000)
	ok(Market.mine.size() == 2 and Career.garage().size() == 1, "también el de rally")
	ok(Market.cannot_put(Career.garage()[0]) == "", "con dinero de sobra, hasta el último")
	SaveGame.data.money = 1000
	ok("único" in Market.cannot_put(Career.garage()[0]), "sin dinero, el último no")
	await _open(m.market.page_market)
	ok(await until(func() -> bool: return m.market._list.size() == 2, 8.0) and says("de ti"), "salen en el mercado, y dice que son míos")
	SaveGame.save_game()
	await until(func() -> bool: return idle() and not Cloud.pending(), 12.0)
	share("precios", Market.mine.map(func(q: Dictionary) -> int: return int(q.precio)))


func press_row(i: int) -> void:
	var l: Array = m.layer.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.text == "" and not x is OptionButton and x.is_visible_in_tree())
	l[i].pressed.emit()
	await frames()


func _c_compra() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 500000
	await _open(m.market.page_market)
	ok(await until(func() -> bool: return m.market._list.size() == 2, 8.0) and says("de "), "sin cuenta ya se ve")
	await press_row(0)
	ok(says("Lo vende") and says("Preparado para rally"), "ficha del coche")
	await press("Guarda en la nube")
	await _account()
	await _open(m.market.page_ad.bind(m.market._list[0]))
	var ad: Dictionary = m.market._list[0]
	var money := Career.money()
	await press("Comprar por")
	ok(await _settled() and Career.garage().size() == 1 and Career.current().id == "norrland_rask" and int(Career.current().rally.pods) == 2, "comprado, con sus focos")
	print("     ", SaveGame.data.ledger.map(func(l: Array) -> Array: return [l[1], l[2]]))
	for l in SaveGame.data.ledger: if int(l[2]) > 0 and String(l[1]).begins_with("Logro"): money += int(l[2])      # el primer coche tiene premio
	ok(Career.money() == money - 60000, "pagado una vez")
	var why := await Market.buy(ad)
	ok(why != "" and Career.money() == money - 60000 and Career.garage().size() == 1, "comprarlo otra vez no se puede y devuelve el dinero: " + why)
	ad = m.market._list[1] if m.market._list.size() > 1 else {}
	if ad.is_empty():
		var r: Dictionary = await Market.fetch("", false, 0)
		ad = r.body.lista[0]
	var url := Cloud.url
	Cloud.url = "http://127.0.0.1:9"
	why = await Market.buy(ad)
	ok(why.begins_with("Sin conexión") and Career.money() == money - 72000 and Career.garage().size() == 1, "sin conexión: pagado y pendiente")
	await _open(m.market.page_mine)
	ok(says("Comprando: "), "y lo dice")
	Cloud.url = url
	await Market.refresh()
	var c: Dictionary = Career.garage()[-1]
	ok(Career.garage().size() == 2 and c.id == "solenne_pico" and c.has("eng"), "al volver llega el coche")
	ok(c.get("look", {}).get("plate", "") == "" and int(c.look.c2) == 4 and is_equal_approx(float(c.km), 812.5) and c.sets.has("Semislick") and is_equal_approx(float(c.dmg.aero), 0.2), "tal como estaba, sin la matrícula")
	ok(Career.money() == money - 72000 and Market.data().pend.is_empty(), "sin cobrarlo dos veces")
	ok(Perf.index(Career.spec_of(c), TrackData.load_id(Circuits.HOME)) > 0, "y se puede conducir")
	await until(func() -> bool: return idle() and not Cloud.pending(), 12.0)


func _v_cobra() -> void:
	var said := []
	Cloud.market_said.connect(func(t: String) -> void: said.append(t))
	var money := 1000
	ok(await until(func() -> bool: return Career.money() == money + Market.after_fee(72000), 15.0), "al abrir el juego cobra sola: %d" % Career.money())
	ok(int(Market.data().ads) == 0 and Market.data().kept.is_empty() and Market.data().pend.is_empty(), "y no queda nada pendiente")
	await Market.refresh()
	ok(Career.money() == money + Market.after_fee(72000), "ni se cobra otra vez")
	print("     ", said)


## Coches imposibles: nada de lo que mande otro puede romper el juego
func _junk() -> void:
	var vals := [null, -1, 1e300, NAN, "x", "", [], {}, [1, 2, 3, 4], ["a", null, {}, []], {"a": 1}, true, 99999, {"kit": [1, 9, "x"]}, "Slick"]
	var keys := ["paint", "km", "races", "wins", "invested", "dmg", "eng", "stock", "up", "nos", "look", "rally", "sets", "compound", "rest"]
	var n := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var ids := VehicleSpec.list_all()
	for i in 400:
		var c := {"id": ids[rng.randi() % ids.size()]}
		for k in keys:
			if rng.randf() < 0.5: c[k] = vals[rng.randi() % vals.size()]
		for q in [["dmg", ["engine", "wheels", "suspension"]], ["up", ["engine", "turbo", "nitro"]], ["look", ["rim", "hsv", "c2", "finish", "paint", "rally", "art"]], ["rally", ["own", "kit", "on", "pods", "flapc"]], ["sets", ["Slick", "Lluvia", "Nada"]], ["rest", ["q", "story"]], ["stock", ["up", "dmg"]]]:
			if rng.randf() < 0.6:
				c[q[0]] = {}
				for k in q[1]: c[q[0]][k] = vals[rng.randi() % vals.size()]
		var o := Market.checked(c)
		if o.is_empty(): continue
		n += 1
		Market.limits(o)
		if i % 8 == 0: Market.index(o)
		Look.of_car(o)
	ok(n == 400 and Market.checked(null).is_empty() and Market.checked({"id": "ferrari"}).is_empty() and Market.checked({"id": 4}).is_empty(), "cuatrocientos coches con datos absurdos: ninguno rompe nada")
