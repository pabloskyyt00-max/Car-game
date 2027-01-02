class_name Market
extends RefCounted
## Mercado entre jugadores. Al poner un coche a la venta sale del garaje y lo guarda el servidor; quien lo compra se lo lleva tal cual.
## Cada operación lleva su número y queda apuntada en la partida hasta que el servidor contesta: si se corta la conexión se repite
## con el mismo número, y ni se cobra, ni se paga, ni se entrega nada dos veces.
const FEE := 0.05          ## lo que se queda el mercado de cada venta
const MAX := 5
static var busy := false
static var mine := []             ## mis anuncios, como los da el servidor
static var seen := -1e9
static var _key := ""


static func data() -> Dictionary:
	var d: Dictionary = SaveGame.data.market
	for q in [["alias", ""], ["pend", []], ["ads", 0], ["kept", {}]]: if not d.has(q[0]): d[q[0]] = q[1]
	return d


static func age() -> float: return Time.get_ticks_msec() / 1000.0 - seen if _key == Cloud.key else INF
static func waiting() -> bool: return Cloud.on() and not busy and (data().pend.size() > 0 or (int(data().ads) > 0 and age() > 60.0))
static func alias() -> String:
	for t in [String(data().alias), String(WorldTimes.data().alias), String(Settings.data.net_name)]: if t.strip_edges() != "": return t
	return "Piloto"


# --- El coche -------------------------------------------------------------------------------------------------------------
## Lo que viaja: el coche entero, sin matrícula, vinilos, publicidad ni reglajes
static func parcel(c: Dictionary) -> Dictionary:
	var o := c.duplicate(true)
	for k in ["uid", "setups", "setup", "paid", "ads"]: o.erase(k)
	if o.has("look"): for k in ["plate", "art", "ads", "eng", "paint", "rally"]: o.look.erase(k)
	return o


static func _num(v: Variant, a: float, b: float) -> float: return clampf(float(v), a, b) if (v is float or v is int) and is_finite(float(v)) else a


## Un coche que llega de fuera, rehecho pieza a pieza con lo que el juego conoce. Vacío si no se puede.
static func checked(v: Variant) -> Dictionary:
	if not v is Dictionary or not VehicleSpec.exists(str(v.get("id", ""))): return {}
	var sp := VehicleSpec.load_id(str(v.id))
	var o := Career.new_car(sp.id, int(_num(v.get("paint"), 0, CarVisual.PAINTS.size() - 1)))
	o.km = _num(v.get("km"), 0, 1e6)
	o.races = int(_num(v.get("races"), 0, 1e5))
	o.wins = mini(int(_num(v.get("wins"), 0, 1e5)), o.races)
	o.invested = int(_num(v.get("invested"), 0, sp.price * 2.0 + 200000.0))
	if o.invested == 0: o.erase("invested")
	_hurt(o.dmg, v.get("dmg"))
	o.hits = Crash.checked(v.get("hits"))
	if o.hits.is_empty(): o.erase("hits")
	var e: Variant = v.get("eng", "")
	if e is String and Engines.exists(e) and Engines.why_not(sp.id, e) == "":
		o.eng = e
		o.stock = {"up": _ups(sp, v.stock.get("up") if v.get("stock") is Dictionary else null, true), "dmg": _num(v.stock.get("dmg"), 0, 1) if v.get("stock") is Dictionary else 0.0}
	var up := _ups(sp, v.get("up"))
	if up.size(): o.up = up
	if v.has("nos"): o.nos = _num(v.nos, 0, 1)
	var l: Variant = v.get("look")
	if l is Dictionary:
		var q := Look.checked(l)
		o.look = {}
		for k in q: if not k in ["plate", "art", "ads", "eng", "paint", "rally", "hits"] and q[k] != Look.DEF[k]: o.look[k] = q[k]
		if o.look.is_empty(): o.erase("look")
	var r: Variant = v.get("rally")
	if r is Dictionary and RallyKit.why_not(sp) == "":
		var own: Dictionary = r.get("own") if r.get("own") is Dictionary else {}
		var n := {"own": o.rally.own if o.has("rally") else {}, "on": bool(r.get("on")) if r.get("on") is bool else false}
		if o.has("rally"): n.kit = 1
		for p in RallyKit.PARTS:
			var has := []
			if own.get(p[0]) is Array: for x in own[p[0]]: if (x is float or x is int) and int(x) >= 1 and int(x) <= p[2].size() and not int(x) in has: has.append(int(x))
			if has.is_empty(): continue
			n.own[p[0]] = has
			if int(_num(r.get(p[0]), 0, 9)) in has: n[p[0]] = int(r[p[0]])
		if r.has("flapc"): n.flapc = int(_num(r.flapc, 0, Look.COLORS.size() - 1))
		if n.own.size(): o.rally = n
	var s: Variant = v.get("sets")
	if s is Dictionary:
		for k in s:
			if VehicleSpec.BIKE_TYRES.has(k) != sp.bike or not Career.TYRE_PRICE.has(k) or not s[k] is Array or s[k].size() != 4 or (VehicleSpec.RALLY_TYRES.has(k) and not RallyKit.has_kit(o)): continue
			o.sets[k] = s[k].map(func(x: Variant) -> float: return _num(x, 0, 1))
	if o.sets.has(str(v.get("compound", ""))): o.compound = str(v.compound)
	if v.get("rest") is Dictionary and Scrap.STORIES.has(str(v.rest.get("story", ""))):
		o.rest = {"q": _num(v.rest.get("q"), 0, 1), "story": str(v.rest.story), "spent": 0, "date": ""}
	return o


static func _hurt(d: Dictionary, v: Variant) -> void:
	if not v is Dictionary: return
	for k in d:
		if k != "wheels": d[k] = _num(v.get(k), -1 if k == "suspension" else 0, 1) if v.has(k) else 0.0
		elif v.get(k) is Array and v[k].size() == 4: d[k] = v[k].map(func(x: Variant) -> float: return _num(x, 0, 1))


static func _ups(sp: VehicleSpec, v: Variant, inside := false) -> Dictionary:
	var o := {}
	if v is Dictionary:
		for u in sp.upgrades():
			if inside and not u[0] in VehicleSpec.IN_ENGINE: continue
			var n := int(_num(v.get(u[0]), 0, u[2].size()))
			if n > 0: o[u[0]] = n
	return o


static func index(c: Dictionary) -> int: return Perf.index(Career.spec_of(c), TrackData.load_id(Circuits.HOME))
static func name_of(c: Dictionary) -> String: return VehicleSpec.peek(c.id).display_name()


## Lo que vale entre particulares: algo más de lo que da el concesionario
static func worth(c: Dictionary) -> int: return maxi(1000, int(roundf(Career.sell_value(c) * 1.35 / 100.0) * 100.0))


static func limits(c: Dictionary) -> Array:
	var w := worth(c)
	return [maxi(500, int(roundf(w * 0.4 / 100.0) * 100.0)), mini(int(roundf(w * 2.0 / 100.0) * 100.0), VehicleSpec.peek(c.id).price * 2 + 200000)]


static func after_fee(n: int) -> int: return int(roundf(n * (1.0 - FEE)))


static func cannot_put(c: Dictionary) -> String:
	if not Cloud.on(): return "Hace falta tener la partida en la nube"
	if c.has("gift"): return "Un premio no se vende aquí"
	if int(data().ads) + data().pend.filter(func(p: Dictionary) -> bool: return p.que == "poner").size() >= MAX: return Loc.f("Ya tienes %d coches en el mercado", MAX)
	if Career.garage().size() <= 1 and Career.money() < Career.cheapest(): return "Es tu único coche y no podrías comprar otro"
	return Career.cannot_sell(c)


static func cannot_buy(price: int) -> String:
	if not Cloud.on(): return "Hace falta tener la partida en la nube"
	if Career.full(): return "Garaje lleno"
	return "" if Career.money() >= price else Loc.f("Te faltan %s", Career.fmt(price - Career.money()))


# --- Operaciones ----------------------------------------------------------------------------------------------------------
static func put(uid: int, price: int) -> String:
	var c := Career.car(uid)
	if c.is_empty() or cannot_put(c) != "": return "No se puede poner a la venta"
	Career.garage().erase(c)
	if int(SaveGame.data.current) == uid: SaveGame.data.current = int(Career.garage()[0].uid) if Career.garage().size() else 0
	return await _do({"que": "poner", "car": c, "price": price, "cls": VehicleSpec.class_of(index(c)), "name": name_of(c)})


static func buy(ad: Dictionary) -> String:
	var price := int(ad.precio)
	var c := checked(ad.coche)
	if c.is_empty() or cannot_buy(price) != "" or not Career.spend(price, Loc.t("Mercado: ") + name_of(c)): return "No se puede comprar"
	return await _do({"que": "comprar", "n": int(ad.n), "price": price, "name": name_of(c)})


static func back(ad: Dictionary) -> String:
	if Career.full(): return "Garaje lleno"
	return await _do({"que": "retirar", "n": int(ad.n), "name": name_of(checked(ad.coche)) if checked(ad.coche).size() else "Coche"})


static func reprice(ad: Dictionary, price: int) -> String:
	return await _do({"que": "precio", "n": int(ad.n), "price": price, "name": ""})


static func _do(p: Dictionary) -> String:
	if busy: await _free()
	busy = true
	p.op = Crypto.new().generate_random_bytes(8).hex_encode()
	data().pend.append(p)
	SaveGame.save_game()
	Cloud.market_changed.emit()
	var why := await _send(p)
	busy = false
	Cloud.market_changed.emit()
	return why


static func _free() -> void:
	while busy: await SaveGame.get_tree().process_frame


static func _send(p: Dictionary) -> String:
	var b := {"que": p.que, "op": p.op}
	if p.has("n"): b.n = int(p.n)
	if p.has("price"): b.precio = int(p.price)
	if p.que == "poner": b.merge({"coche": parcel(p.car), "clase": p.cls, "apodo": alias()})
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_POST, "/mercado", b)
	var sure: bool = r.code == 200 or (r.code >= 400 and r.code < 500 and not r.code in [401, 408, 429])      # contestación definitiva
	if not sure: return "Sin conexión con el mercado. Queda apuntado y se hará en cuanto vuelva."
	var l: Array = data().pend
	var had := false
	for i in range(l.size() - 1, -1, -1):
		if String(l[i].op) == String(p.op):
			l.remove_at(i)
			had = true
	if had:
		if r.code == 200: _good(p, r.body)
		else: _bad(p)
	if r.code == 200: _take(r.body)
	SaveGame.save_game()
	return "" if r.code == 200 else Cloud._why(r)


static func _good(p: Dictionary, b: Dictionary) -> void:
	var kept: Dictionary = data().kept      # lo que no viaja y es mío: vuelve si lo recojo
	match String(p.que):
		"poner":
			var l: Dictionary = p.car.get("look", {})
			kept[str(int(b.get("n", 0)))] = {"look": {"plate": l.get("plate", ""), "art": l.get("art", "")}, "setups": p.car.setups, "setup": p.car.setup, "paid": p.car.paid}
		"comprar", "retirar":
			var c := checked(b.get("coche"))
			if c.is_empty():      # de una versión más nueva del juego: no se pierde el dinero
				if p.que == "comprar": _refund(p)
				return
			c.uid = int(SaveGame.data.next_uid)
			c.paid = int(p.get("price", 0))
			SaveGame.data.next_uid = c.uid + 1
			var k: Dictionary = kept.get(str(int(p.n)), {})
			kept.erase(str(int(p.n)))
			if p.que == "retirar" and k.size():
				for x in ["setups", "setup", "paid"]: c[x] = k[x]
				for x in k.look:
					if String(k.look[x]) == "": continue
					if not c.has("look"): c.look = {}
					c.look[x] = k.look[x]
			Career.garage().append(c)
			if Career.car(int(SaveGame.data.current)).is_empty() or p.que == "comprar": SaveGame.data.current = c.uid
			if p.que == "comprar":
				SaveGame.data.stats.bought = int(SaveGame.data.stats.bought) + 1
				Career.check_achievements()
		"cobrar":
			kept.erase(str(int(p.n)))
			var n := after_fee(int(b.get("precio", 0)))
			Career.earn_sale(n, Loc.t("Mercado, vendido: ") + String(p.name))
			SaveGame.data.stats.sold = int(SaveGame.data.stats.sold) + 1
			Cloud.market_said.emit(Loc.f("Has vendido tu %s: +%s", [p.name, Career.fmt(n)]))


## Ha dicho que no: el coche vuelve al garaje, el dinero a la cuenta
static func _bad(p: Dictionary) -> void:
	if p.que == "poner": Career.garage().append(p.car)
	if p.que == "poner" and Career.car(int(SaveGame.data.current)).is_empty(): SaveGame.data.current = int(p.car.uid)
	if p.que == "comprar": _refund(p)


static func _refund(p: Dictionary) -> void:
	SaveGame.data.money = Career.money() + int(p.price)
	SaveGame.data.stats.spent = maxi(0, int(SaveGame.data.stats.spent) - int(p.price))
	Career._note(int(p.price), Loc.t("Devuelto por el mercado: ") + String(p.name))


static func _take(b: Dictionary) -> void:
	if not b.get("mios") is Array: return
	mine = b.mios.filter(func(q: Variant) -> bool: return q is Dictionary and q.has("n") and q.get("coche") is Dictionary)
	data().ads = mine.size()
	_key = Cloud.key
	seen = Time.get_ticks_msec() / 1000.0


## Repite lo que quedó a medias, mira mis anuncios y cobra lo vendido
static func refresh() -> String:
	if busy or not Cloud.on(): return ""
	busy = true
	for p in data().pend.duplicate(): await _send(p)
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_GET, "/mercado/mio")
	if r.code == 200:
		_take(r.body)
		for q in mine.duplicate():
			if int(q.get("estado", 0)) != 1: continue
			var c := checked(q.coche)
			var p := {"que": "cobrar", "n": int(q.n), "name": name_of(c) if c.size() else "coche", "op": Crypto.new().generate_random_bytes(8).hex_encode()}
			data().pend.append(p)
			SaveGame.save_game()
			await _send(p)
	busy = false
	Cloud.market_changed.emit()
	return "" if r.code == 200 else Cloud._why(r)


static func fetch(cls: String, cheap: bool, from: int) -> Dictionary:
	return await Cloud._ask(HTTPClient.METHOD_GET, "/mercado?clase=%s&orden=%s&desde=%d" % [cls, "precio" if cheap else "nuevo", from])
