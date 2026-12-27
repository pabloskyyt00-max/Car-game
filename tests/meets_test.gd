extends Node
## Quedadas sin gráficos: convocatorias, coches de la gente, regateo, compra, cambio, venta, concurso, piques y fama. Uso: -- [parte 0-2]
var bad := 0


func ok(c: bool, t: String) -> void:
	if not c:
		bad += 1
		if bad < 30: print("FALLO ", t)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var part := int(a[0]) if a.size() else 0
	SaveGame.data = SaveGame._defaults()
	[_calendar, _money, _style][part].call()
	print("PARTE %d: %s" % [part, "CORRECTA" if bad == 0 else "%d FALLOS" % bad])
	get_tree().quit(bad)


func fresh(money := 50000000) -> void:
	SaveGame.data = SaveGame._defaults()
	SaveGame.data.money = money
	SaveGame.data.slots = 60
	for q in Career.achievements(): SaveGame.data.achievements[q[0]] = "ya"      # que los premios de los logros no líen las cuentas
	Goals.sandbox(false)


func _calendar() -> void:
	var places := {}
	var themes := {}
	var n := 0
	var ncar := 0
	var styles := {}
	var t0 := Time.get_ticks_msec()
	for ed in 300:
		var l := Meets.open_at(ed)
		ok(l == Meets.open_at(ed), "la convocatoria %d cambia al volver a mirarla" % ed)
		var seen := {}
		for o in l:
			ok(not seen.has(o.place), "sitio repetido en %d" % ed)
			seen[o.place] = true
			places[Meets.PLACES[o.place].id] = int(places.get(Meets.PLACES[o.place].id, 0)) + 1
			themes[o.theme] = int(themes.get(o.theme, 0)) + 1
			ok(o.theme != "leyendas", "leyendas sin fama")
			if ed >= 35: continue
			var cs := Meets.cars_of(o)
			n += 1
			ncar += cs.size()
			ok(cs.size() >= 12, "%s %s: solo %d coches" % [o.key, o.theme, cs.size()])
			ok(str(cs) == str(Meets.cars_of(o)), "los coches de %s no son estables" % o.key)
			ok(str(cs.slice(0, 6)) == str(Meets.cars_of(o, 6)), "con menos coches no salen los mismos")
			var ids := {}
			var who := {}
			var in_theme := 0
			for w in cs:
				styles[w.style] = int(styles.get(w.style, 0)) + 1
				ok(not ids.has(w.car.id), "%s: coche repetido %s" % [o.key, w.car.id])
				ok(not who.has(w.who), "%s: persona repetida %s" % [o.key, w.who])
				ids[w.car.id] = true
				who[w.who] = true
				in_theme += 1 if Meets.fits(w.car, o.theme) else 0
				_sane(w, o)
			if o.theme != "tuning": ok(in_theme == cs.size(), "%s: %d de %d encajan en %s" % [o.key, in_theme, cs.size(), o.theme])
			else: ok(in_theme >= cs.size() * 0.7, "tuning: solo %d de %d trabajados" % [in_theme, cs.size()])
	var vip := 0
	for ed in 400: for o in Meets.open_at(ed, 3): vip += 1 if o.theme == "leyendas" else 0
	ok(vip > 200 and vip < 280, "noches de leyendas: %d de 400" % vip)
	ok(places.size() == 5, "sitios sin usar: " + str(places))
	ok(themes.size() == 8, "temas sin usar: " + str(themes))
	print("quedadas %d, coches %d, %d ms; sitios %s; temas %s; estilos %s; leyendas %d" % [n, ncar, Time.get_ticks_msec() - t0, places, themes, styles, vip])
	t0 = Time.get_ticks_msec()
	for ed in range(500, 510): Meets.cars_of(Meets.open_at(ed)[0])
	print("preparar una quedada: %.1f ms" % ((Time.get_ticks_msec() - t0) / 10.0))
	var e := Meets.edition(12000.0 + 5.0)
	ok(e == 10 and Meets.left(12005.0) == 1195, "reloj de la convocatoria")


## Cada coche tiene que valer tal cual para el garaje
func _sane(w: Dictionary, o: Dictionary) -> void:
	var c: Dictionary = w.car
	var ref := Career.new_car(c.id, 0)
	for k in ref: ok(c.has(k), "%s: falta %s en su ficha" % [c.id, k])
	var l := Look.of_car(c)
	ok(Look.checked(l) == l, "%s: aspecto no válido" % c.id)
	var sp := VehicleSpec.peek(c.id)
	if not sp.takes_kit(): ok(l.wing + l.split + l.skirt + l.diff == 0, "%s: lleva kit y no lo admite" % c.id)
	for u in c.get("up", {}): ok(sp.upgrades().any(func(q: Array) -> bool: return q[0] == u and int(c.up[u]) <= q[2].size()), "%s: mejora imposible %s" % [c.id, u])
	ok(JSON.parse_string(JSON.stringify(c)) != null, "no se puede guardar")
	ok(int(w.floor) <= int(w.ask) and int(w.floor) >= Career.sell_value(c) * 1.03, "%s: pide %d, mínimo %d, vale %d" % [c.id, w.ask, w.floor, Career.sell_value(c)])
	ok(int(w.ask) < sp.price * 1.6 + int(c.invested), "%s: precio disparatado" % c.id)
	for t in ["hola", "hecho", "corre", "venta"]:
		var s := Meets.talk(w, t, o)
		ok(s.length() > 8 and not "%" in s and not "<null>" in s, "%s: charla rara: %s" % [c.id, s])


func _money() -> void:
	var worst := 0.0
	var best_swap := 0.0
	var buys := 0
	var swaps := 0
	var suitors := 0
	var tries := 0
	for ed in range(1000, 1050):
		fresh()
		SaveGame.data.world.meets = {"fame": 900}      # con toda la rebaja posible
		for o in Meets.open_at(ed, 4):
			for w in Meets.cars_of(o):
				if Career.garage().size() >= 50: break
				var before := Career.money()
				if w.sells:
					for k in [0.05, 0.05, 0.05]: Meets.haggle(w, o, k + 0.15)      # tres intentos
					ok(not Meets.haggle(w, o, 0.01).ok, "%s: regatea más de tres veces" % w.who)
					var p := Meets.price(w, o)
					var uid := Meets.buy(w, o)
					ok(uid > 0, "no se deja comprar: " + Meets.cannot_buy(w, o))
					if uid <= 0: continue
					buys += 1
					ok(before - Career.money() == p, "cobra %d y pone %d" % [before - Career.money(), p])
					ok(Meets.buy(w, o) == 0, "se compra dos veces")
					var c := Career.car(uid)
					ok(c.id == w.car.id and Look.of_car(c) == Look.of_car(w.car), "no es el mismo coche")
					var back := Career.sell_value(c)
					worst = maxf(worst, float(back) / p)
					ok(back <= p, "%s: se compra por %d y se vende por %d" % [c.id, p, back])
					var s := Meets.suitor(o, c)
					tries += 1
					if not s.is_empty():
						suitors += 1
						ok(int(s.offer) - p <= 9000, "negocio redondo: %d" % (int(s.offer) - p))
				elif w.swaps and Career.garage().size() > 1:
					for mine in Career.garage().duplicate():
						if Meets.cannot_swap(w, o, mine) != "": continue
						var v0 := Career.money() + Career.sell_value(mine)
						var ids := Career.garage().size()
						SaveGame.data.current = mine.uid
						var uid := Meets.swap(w, o, mine)
						ok(uid > 0, "cambio fallido")
						var v1 := Career.money() + Career.sell_value(Career.car(uid))
						ok(v1 <= v0, "%s: con el cambio se ganan %d" % [w.car.id, v1 - v0])
						ok(Career.garage().size() == ids and Career.car(int(mine.uid)).is_empty() and int(SaveGame.data.current) == uid, "el garaje no cuadra tras el cambio")
						best_swap = maxf(best_swap, float(v1 - v0))
						swaps += 1
						break
	print("compras %d (lo mejor: revender al %.1f %%), cambios %d (mejor resultado %d Cr), pretendientes %d de %d" % [buys, worst * 100.0, swaps, best_swap, suitors, tries])
	ok(buys > 200 and swaps > 40 and suitors > 20, "pocas pruebas")
	# pretendiente, único coche y premios
	fresh()
	var o: Dictionary = Meets.open_at(5)[0]
	Career.garage().append(Career.new_car("tarvos_seren_gt", 0))
	Career.garage()[0].uid = 77
	SaveGame.data.current = 77
	ok(Meets.cannot_sell(o, Career.garage()[0]) != "", "deja vender el único coche")
	Career.garage().append(Career.new_car("solenne_pico", 0))
	Career.garage()[1].uid = 78
	var sold := 0
	for e in 60:
		var q: Dictionary = Meets.open_at(e)[0]
		if Meets.suitor(q, Career.garage()[0]).is_empty(): continue
		var m := Career.money()
		var off := int(Meets.suitor(q, Career.garage()[0]).offer)
		ok(Meets.cannot_sell(q, Career.garage()[0]) == "", "no deja vender: " + Meets.cannot_sell(q, Career.garage()[0]))
		sold = Meets.sell_mine(q, Career.garage()[0])
		ok(sold == off and Career.money() - m == off and Career.garage().size() == 1 and int(SaveGame.data.current) == 78, "venta al pretendiente mal cobrada")
		break
	ok(sold > 0, "ningún pretendiente en 60 noches")
	# sin dinero y sin sitio
	fresh(10)
	for w in Meets.cars_of(o): if w.sells: ok(Meets.buy(w, o) == 0 and "faltan" in Meets.cannot_buy(w, o), "compra sin dinero")
	fresh()
	SaveGame.data.slots = 0
	for w in Meets.cars_of(o): if w.sells: ok(Meets.buy(w, o) == 0 and Career.garage().is_empty(), "compra sin sitio")


func _style() -> void:
	fresh()
	var hi := 0.0
	var lo := 999.0
	for id in VehicleSpec.list_ids():
		var c := Career.new_car(id, 0)
		var s := Meets.score(c, "todo")
		for q in Meets.CRITERIA: ok(float(s[q[0]]) >= 0.0 and float(s[q[0]]) <= float(q[2]) + 0.01, "%s: %s = %s" % [id, q[0], s[q[0]]])
		lo = minf(lo, s.total)
	# un coche arreglado siempre puntúa más que el mismo de serie, y roto menos
	for id in ["solenne_pico", "hoshiro_ronin", "tarvos_seren_gt", "kessin_130h"]:
		var c := Career.new_car(id, 0)
		var a := float(Meets.score(c, "tuning").total)
		c.look = {"finish": 5, "pattern": 3, "rim": Look.RIMS[3][0], "rimc": 7, "wing": 3, "split": 2, "skirt": 1, "diff": 1, "tint": 2, "caliper": 4, "head": 3, "neon": 13, "plate": "VERTICE", "accent": 5}
		c.up = {"engine": 3, "susp": 3, "width": 2, "brakes": 3, "weight": 3}
		var b := float(Meets.score(c, "tuning").total)
		hi = maxf(hi, b)
		ok(b > a + 25.0, "%s: de serie %.1f, preparado %.1f" % [id, a, b])
		c.dmg.aero = 0.6
		ok(Meets.score(c, "tuning").total < b - 5.0, "%s: roto puntúa igual" % id)
	# concurso: gana más quien más puntúa, y nadie gana siempre
	var wins := {"serie": 0, "bueno": 0}
	var pod := {"serie": 0, "bueno": 0}
	var n := 0
	for ed in 120:
		var o: Dictionary = Meets.open_at(ed)[0]
		var list := Meets.cars_of(o, 14)
		for k in wins:
			var c := Career.new_car("hoshiro_ronin", 0)
			c.uid = ed + 1
			if k == "bueno":
				c.look = {"finish": 5, "pattern": 3, "rim": Look.RIMS[3][0], "rimc": 7, "wing": 3, "split": 2, "skirt": 1, "diff": 1, "tint": 2, "caliper": 4, "head": 3, "neon": 13, "accent": 5}
				c.up = {"engine": 3, "susp": 3, "width": 2, "brakes": 3, "weight": 3}
			var r := Meets.contest(o, list, c)
			ok(r.size() == list.size() + 1, "faltan coches en el concurso")
			ok(str(r) == str(Meets.contest(o, list, c)), "el concurso cambia al repetirlo")
			var tot := 0
			for q in r: tot += q.votes
			ok(tot >= 60 and tot < 120, "votos: %d" % tot)
			for i in r.size(): if r[i].you:
				wins[k] += 1 if i == 0 else 0
				pod[k] += 1 if i < 3 else 0
		n += 1
	print("concurso en %d noches: de serie gana %d y sube %d; muy trabajado gana %d y sube %d. Puntos: mínimo %.0f, máximo %.0f" % [n, wins.serie, pod.serie, wins.bueno, pod.bueno, lo, hi])
	ok(wins.bueno > n * 0.3 and wins.bueno < n * 0.95 and wins.serie < n * 0.1, "reparto del concurso")
	# premios una sola vez, fama y logros
	fresh(0)
	var o: Dictionary = Meets.open_at(3)[0]
	var c := Career.new_car("tarvos_seren_gt", 0)
	c.uid = 5
	Career.garage().append(c)
	var r := Meets.enter(o, Meets.cars_of(o), c)
	ok(not r.is_empty() and Meets.enter(o, Meets.cars_of(o), c).is_empty(), "el concurso paga dos veces")
	var w: Dictionary = Meets.cars_of(o)[0]
	var f := Meets.fame()
	Meets.greet(o, w)
	Meets.greet(o, w)
	ok(Meets.fame() == f + 1, "saludar dos veces da fama dos veces")
	var pr := Meets.duel_prize(w, VehicleSpec.peek("tarvos_seren_gt"))
	ok(pr >= 200 and pr <= 15000, "premio de pique %d" % pr)
	var m := Career.money()
	var d := Meets.duel_done(o, w, true, pr)
	ok(int(d.money) == pr and Career.money() >= m + pr and Meets.duel_done(o, w, true, pr).is_empty(), "el pique no paga bien")
	Meets.add_fame(o, 1000)
	ok(Meets.fame_level() == 4, "fama")
	ok(Meets.done(o, "concurso"), "olvida el concurso")
	Meets.greet(Meets.open_at(4)[0], w)
	ok(not Meets.done(o, "concurso") and Meets.fame() > 1000, "no limpia la convocatoria anterior")
	# con amigos: ni dinero ni fama de verdad
	var snap := JSON.stringify(SaveGame.data.world)
	Goals.sandbox(true)
	Meets.greet(Meets.open_at(9)[0], w)
	Meets.add_fame(o, 50)
	ok(JSON.stringify(SaveGame.data.world) == snap, "con amigos cambia la partida")
	Goals.sandbox(false)
	# mirar no escribe
	fresh()
	var s0 := JSON.stringify(SaveGame.data)
	for q in Meets.open_at(30):
		for v in Meets.cars_of(q):
			Meets.talk(v, "hola", q)
			Meets.price(v, q)
		Meets.score(c, q.theme)
	var s1: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.data))
	ok(not s1.world.has("meets"), "mirar una quedada cambia la partida")
	ok(s0.length() > 100, "")
