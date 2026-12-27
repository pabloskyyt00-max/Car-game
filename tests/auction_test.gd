extends Node
var fails := 0
func ok(v: bool, t: String) -> void:
	print("  %s  %s" % ["bien" if v else "FALLO", t])
	if not v: fails += 1
func q(l: Array, p: float) -> float:
	l.sort()
	return l[clampi(int(l.size() * p), 0, l.size() - 1)]


func fresh(money: int) -> void:
	SaveGame.data = SaveGame._defaults()
	SaveGame.data.money = money


func _ready() -> void:
	SaveGame.set_block_signals(true)
	fresh(1000000)
	# sesiones
	var bad := []
	var sales := {}
	var ratio := []
	var secs := []
	var nb := []
	var pass_ := 0
	var tot := 0
	var hid := 0
	var good := 0
	var win_by := {}
	var gain := []
	for ed in 60:
		var s := Auction.sale_of(1000 + ed)
		sales[s] = sales.get(s, 0) + 1
		Auction._ed = -1
		var l := Auction.lots(1000 + ed)
		var ids := {}
		for o in l:
			ids[o.car.id] = true
			tot += 1
			if o.bad != "": hid += 1
			if o.good != "": good += 1
			if o.rivals.size() < 2 or o.start <= 0 or o.start >= o.est[0] or o.est[0] >= o.est[1]: bad.append("%s %s" % [o.car.id, [o.start, o.est, o.rivals.size()]])
			var b := Bidding.new(o)
			var t := 0.0
			while not b.over() and t < 400.0:
				b.tick(0.05)
				t += 0.05
			if t >= 400.0: bad.append("no acaba")
			secs.append(t)
			nb.append(b.bids)
			if b.phase == Bidding.PASSED: pass_ += 1
			else:
				ratio.append(b.price / float(o.worth))
				win_by[b.who()] = win_by.get(b.who(), 0) + 1
			# tú pujas siempre el mínimo hasta ganar: lo que cuesta de verdad y lo que valdría revenderlo
			var c := Bidding.new(o)
			while not c.over():
				c.tick(0.05)
				if c.leader != Bidding.ME and not c.over() and c.quiet > 1.0: c.bid(c.ask)
			var pay := Auction.total(maxi(c.price, int(o.reserve)))
			gain.append((Career.sell_value(o.car) - pay) / float(o.worth))
		if ids.size() < 8: bad.append("coche repetido")
	print("  %d lotes · sesiones %s" % [tot, sales])
	print("  sin ti: martillo / valor %.2f · %.2f · %.2f (10 %%, mitad, 90 %%) · retirados %d %% · duran %.0f–%.0f s · %d–%d pujas" % [q(ratio, 0.1), q(ratio, 0.5), q(ratio, 0.9), 100 * pass_ / tot, q(secs, 0.1), q(secs, 0.9), q(nb, 0.1), q(nb, 0.9)])
	print("  llevándotelo tú: revenderlo deja %.2f · %.2f · %.2f · máximo %.2f del valor" % [q(gain, 0.1), q(gain, 0.5), q(gain, 0.9), q(gain, 1.0)])
	print("  con avería oculta %d %% · con mejora oculta %d %% · ganan %s" % [100 * hid / tot, 100 * good / tot, win_by])
	ok(bad.is_empty(), "todos los lotes son correctos %s" % [bad.slice(0, 5)])
	ok(q(gain, 0.97) < 0.02, "comprar y revender no da dinero solo")
	ok(q(secs, 0.5) > 15.0 and q(secs, 0.95) < 100.0, "duran lo justo")
	ok(sales.size() == Auction.SALES.size(), "salen todas las clases de sesión")
	# siempre hay algo para quien empieza
	var poor := 0
	for ed in 40:
		Auction._ed = -1
		if Auction.lots(2000 + ed).filter(func(o: Dictionary) -> bool: return Auction.total(int(o.worth * 1.12)) <= 25000).size() >= 2: poor += 1
	ok(poor >= 36, "con 25.000 Cr hay al menos dos lotes a tiro en %d de 40 sesiones" % poor)
	# comprar
	Scrap.clock_offset = 0
	Auction._ed = -1
	fresh(60000)
	var o: Dictionary = Auction.lots().filter(func(x: Dictionary) -> bool: return Auction.total(int(x.est[1] * 1.3)) < 60000)[0]
	ok(Auction.cannot_enter(o) == "", "se puede entrar")
	var m0 := Career.money()
	ok(Auction.check(o) and Career.money() == m0 - Auction.check_price(o) and not Auction.check(o), "revisarlo cuesta una vez: %s" % Auction.report(o)[0])
	var b := Bidding.new(o)
	var log := []
	b.told.connect(func(k: String, x: Dictionary) -> void: log.append("%s %s" % [k, x.get("n", x.get("who", ""))]))
	b.auto(40000)
	while not b.over(): b.tick(0.05)
	ok(b.leader == Bidding.ME and b.price <= 40000, "con puja máxima se lo lleva por %d (valor %d)" % [b.price, o.worth])
	m0 = int(SaveGame.data.stats.spent)      # el logro del primer coche también mueve el saldo
	var n := maxi(b.price, int(o.reserve))
	var u := Auction.win(o, n)
	ok(u > 0 and int(SaveGame.data.stats.spent) == m0 + Auction.total(n) and Career.garage().size() == 1 and int(Career.current().uid) == u, "pagado con su prima: %d" % Auction.total(n))
	ok(Auction.win(o, n) == 0 and Auction.gone(o.i).size() == 2 and Auction.cannot_enter(o) != "", "no se compra dos veces")
	ok(not b.bid(b.ask), "acabada la puja no se puja")
	print("   ", ", ".join(log.slice(0, 26)))
	# no se puede pujar sin dinero ni sin sitio
	fresh(500)
	ok(Auction.cannot_enter(Auction.lots()[4]) != "", "sin dinero no se entra")
	fresh(5000000)
	for i in int(SaveGame.data.slots): Career.buy("hoshiro_kanna", 0)
	ok(Auction.cannot_enter(Auction.lots()[1]) == "Garaje lleno", "sin plaza no se entra")
	# vender
	for r in 3:
		var got := []
		var back := 0
		for i in 150:
			Scrap.clock_offset = i * Auction.PERIOD
			fresh(200000)
			var id: String = DealerPages.catalogue()[(i * 7) % 110].id
			SaveGame.data.money = 90000000
			var uid := Career.buy(id, 0)
			Career.buy("hoshiro_kanna", 0)
			var c := Career.car(uid)
			var v := Career.sell_value(c)
			var x := Auction.consign(c, r)
			var k := Bidding.new(x)
			k.rush()
			if k.phase == Bidding.SOLD: got.append((Auction.net(k.price) - Auction.entry(c)) / float(v))
			else: back += 1
		print("  vender «%s»: neto / valor %.2f · %.2f · %.2f · vuelven %d %%" % [Auction.RESERVES[r][0], q(got, 0.1), q(got, 0.5), q(got, 0.9), back * 100 / 150])
	fresh(90000000)
	var a := Career.buy("hoshiro_kanna", 0)
	var e := Career.buy("hoshiro_ronin", 0)
	var x := Auction.consign(Career.car(e), 0)
	ok(Auction.cannot_sell(Career.car(a)) != "" and Auction.consign(Career.car(a), 0).is_empty(), "uno por sesión")
	m0 = Career.money()
	ok(Auction.sold(x, 10000) == 9000 and Career.money() == m0 + 9000 and Career.garage().size() == 1 and int(SaveGame.data.current) == a, "vendido: cobras menos la comisión y el coche se va")
	ok(Auction.sold(x, 10000) == 0, "no se cobra dos veces")
	Scrap.clock_offset += Auction.PERIOD
	fresh(3000)
	SaveGame.data.garage = [Career.new_car("hoshiro_kanna", 0)]
	SaveGame.data.garage[0].uid = 1
	ok(Auction.cannot_sell(Career.garage()[0]) != "", "nadie se queda sin coche y sin dinero")
	print("RESULTADO ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)
	get_tree().quit(1 if fails else 0)
