class_name MarketPages
extends RefCounted
## Mercado entre jugadores: mirar, comprar, poner un coche a la venta, cambiarle el precio y recogerlo.
const CLASSES := ["", "D", "C", "B", "A", "S", "R"]
const W := 640.0
var m: Control
var cls := ""
var cheap := false
var _list := []
var _cars := {}            ## número de anuncio -> coche ya comprobado
var _total := 0
var _why := ""
var _got := ""             ## qué lista es la que se tiene
var _at := -1e9
var _asking := ""
var _wait := ""
var _dirty := false
var _sel := 0              ## coche del garaje que se va a vender
var _price := 0
var _want := 0             ## precio nuevo de un anuncio propio
var _alias := ""


func _init(main: Control) -> void:
	m = main


func setup() -> void:
	Cloud.market_said.connect(func(t: String) -> void: m.toast(t))
	Cloud.market_changed.connect(func() -> void: _dirty = true)


func tick() -> void:
	if not _dirty: return
	_dirty = false
	if m.stack.is_empty(): return
	var top: Callable = m.stack[-1]
	if top.get_object() == self and top.get_method() in ["page_market", "page_mine", "page_ad"]: m._rebuild()


func _what() -> String: return "%s|%s" % [cls, cheap]


func _car(ad: Dictionary) -> Dictionary:
	var n := int(ad.get("n", 0))
	if not _cars.has(n): _cars[n] = Market.checked(ad.get("coche"))
	return _cars[n]


func _load(more := false) -> void:
	var k := _what()
	if _asking == k or (not more and _got == k and Time.get_ticks_msec() / 1000.0 - _at < 30.0): return
	_asking = k
	var r: Dictionary = await Market.fetch(cls, cheap, _list.size() if more else 0)
	if _asking != k: return      # ya se mira otra lista
	_asking = ""
	_why = "" if r.code == 200 else Cloud._why(r)
	if r.code == 200:
		if not more: _list = []
		var had := _list.map(func(q: Dictionary) -> int: return int(q.n))
		for q in r.body.get("lista", []): if q is Dictionary and q.has("n") and q.has("precio") and not int(q.n) in had and not _car(q).is_empty(): _list.append(q)      # los de una versión más nueva no se pueden enseñar
		_total = int(r.body.get("total", 0))
	_got = k
	_at = Time.get_ticks_msec() / 1000.0
	_dirty = true


func _forget() -> void:
	_at = -1e9
	_cars.clear()


func page_market() -> void:
	var v: VBoxContainer = m._panel(W, "Mercado", "Coches de otros jugadores")
	if m.show3d: m.show3d.show_current()
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	tabs.set_meta("tabs", CLASSES.find(cls))
	for k in CLASSES:
		var b := Kit.button("Todos" if k == "" else k, func() -> void:
			cls = k
			m._rebuild(), 22, k == cls)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tabs.add_child(b)
	_load()
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.row("Primero", Kit.option(["Los más nuevos", "Los más baratos"], int(cheap), func(i: int) -> void:
		cheap = i == 1
		m._rebuild.call_deferred(), 300)))
	if _got != _what(): c.add_child(Kit.label("Mirando qué hay…", 25, Kit.DIM))
	elif _why != "":
		c.add_child(Kit.flow(Kit.label(_why, 25, Kit.BAD, "Bold")))
		c.add_child(Kit.button("Reintentar", func() -> void:
			_forget()
			_got = ""
			m._rebuild(), 25))
	elif _list.is_empty(): c.add_child(Kit.flow(Kit.label(Loc.f("Ahora mismo no hay ningún coche de clase %s a la venta.", cls) if cls != "" else "Ahora mismo no hay ningún coche a la venta.", 25, Kit.DIM)))
	else:
		for q in _list: if not Safety.blocked("c:" + str(q.get("quien", ""))): c.add_child(_row(q, _car(q), m.go.bind(page_ad.bind(q))))
		if _total > _list.size() and _list.size() % 20 == 0: c.add_child(Kit.button("Ver más", _load.bind(true), 24))
	v.add_child(Kit.button(Loc.f("Mis anuncios%s", (Loc.f(" (%d)", int(Market.data().ads)) if int(Market.data().ads) else "")), m.go.bind(page_mine), 26, true))
	v.add_child(Kit.button("Volver", m.back))


func _seller(ad: Dictionary) -> String: return Safety.HIDDEN if Safety.blocked("c:" + str(ad.get("quien", ""))) else Net.clean_name(str(ad.get("apodo", "")))


func _row(ad: Dictionary, car: Dictionary, cb: Callable, note := "") -> Control:
	var b := Kit.list_button(false, cb)
	b[1].add_child(Kit.badge(Market.index(car), 19))
	var a := VBoxContainer.new()
	a.add_theme_constant_override("separation", 0)
	a.alignment = BoxContainer.ALIGNMENT_CENTER
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b[1].add_child(a)
	a.add_child(CircuitPages._fit(Kit.label(Market.name_of(car), 25, Kit.TXT, "Bold")))
	a.add_child(CircuitPages._fit(Kit.label(note if note != "" else Loc.f("%s km · de %s", [YardPages._thousands(int(car.km)), "ti" if ad.get("tuyo", false) else _seller(ad)]), 19, Kit.DIM)))
	b[1].add_child(Kit.label(Career.fmt(int(ad.precio)), 25, Kit.TXT if ad.get("tuyo", false) or Career.money() >= int(ad.precio) else Kit.DIM, "Bold"))
	CircuitPages._mute(b[1])
	return b[0]


## Lo que hay que saber de un coche antes de pagarlo
func _facts(c: Container, car: Dictionary) -> void:
	var sp := VehicleSpec.load_id(car.id)
	var t := Career.spec_of(car)
	var h := HBoxContainer.new()
	c.add_child(h)
	h.add_child(Kit.badge(Market.index(car), 24))
	h.add_child(Kit.label(Loc.f("%d · %s", [sp.year, sp.category]), 22, Kit.DIM))
	m._fact(c, "Potencia", Loc.f("%d CV", roundi(t.peak_power().x)))
	m._fact(c, "Peso", Loc.f("%d kg", roundi(t.mass)))
	m._fact(c, "Kilómetros", Loc.f("%s km", YardPages._thousands(int(car.km))))
	var d := Career.damage_level(car)
	m._fact(c, "Daños", "Ninguno" if d < 0.005 else Loc.f("Arreglarlo costaría %s", Career.fmt(Career.repair_cost(car))), Kit.OK if d < 0.005 else Kit.BAD)
	if Engines.mounted(car) != "": m._fact(c, "Motor cambiado", Engines.name_of(car.eng), Kit.ACC)
	if car.has("rest"): m._fact(c, "Restaurado", Loc.f("Acabado al %d %%", roundi(float(car.rest.q) * 100.0)), Kit.ACC)
	if RallyKit.has_kit(car): m._fact(c, "Preparado para rally", RallyKit.group_of(RallyKit.index(car.id, Career.tune_of(car, true))), Kit.ACC)
	var up: Array = car.get("up", {}).keys().map(func(k: String) -> String:
		for u in sp.upgrades(): if u[0] == k: return Loc.low(String(u[2][int(car.up[k]) - 1][0]))
		return "")
	c.add_child(Kit.flow(Kit.label(Loc.f("Mejoras: %s.", Loc.list(up)) if up.size() else "Sin mejoras.", 21, Kit.DIM)))
	c.add_child(Kit.flow(Kit.label(Loc.f("Neumáticos: %s.", Loc.list(car.sets.keys().map(func(k: String) -> String: return Loc.low(k) + (Loc.f(" (%d %% gastados)", roundi(Career.wear_of(car, k) * 100.0)) if Career.wear_of(car, k) > 0.02 else "")))), 21, Kit.DIM)))
	m._fact(c, "Nuevo, de serie", Career.fmt(sp.price))


func page_ad(ad: Dictionary) -> void:
	var car := _car(ad)
	if m.show3d: m.show3d.show_car(car.id, Look.of_car(car))
	var price := int(ad.precio)
	var v: VBoxContainer = m._panel(560, Market.name_of(car), Loc.f("Lo vende %s", ("tú" if ad.get("tuyo", false) else _seller(ad))), true)
	var c: VBoxContainer = m._scroll(v)
	m._fact(c, "Precio", Career.fmt(price), Kit.OK)
	_facts(c, car)
	if _why != "": v.add_child(Kit.flow(Kit.label(_why, 23, Kit.BAD, "Bold")))
	if ad.get("tuyo", false): v.add_child(Kit.button("Es tuyo: ver mis anuncios", m.go.bind(page_mine), 25))
	elif Cloud.on(): v.add_child(Kit.guarded(Loc.f("Comprar por %s", Career.fmt(price)), _wait if _wait != "" else Market.cannot_buy(price), _buy.bind(ad), 27))
	else: v.add_child(Kit.button("Guarda en la nube para comprar", m.go.bind(m.saves.page_saves), 25, true))
	if not ad.get("tuyo", false) and str(ad.get("quien", "")) != "": v.add_child(Kit.button("Bloquear o denunciar a quien vende", m.go.bind(m.safety.page_person.bind({"name": _seller(ad), "who": "c:" + str(ad.quien), "rep": {"tipo": "anuncio", "n": int(ad.n)}})), 21))
	v.add_child(Kit.button("Volver", _back))


func _back() -> void:
	_why = ""
	m.back()


func _buy(ad: Dictionary) -> void:
	if _wait != "": return
	_wait = "Comprando…"
	_why = ""
	m._rebuild()
	var why := await Market.buy(ad)
	_wait = ""
	_dirty = true
	_forget()
	var here: bool = m.stack.size() > 0 and m.stack[-1].get_method() == "page_ad"
	if why != "":
		if here: _why = why
		else: m.toast(why)
		return
	m.toast(Loc.f("%s es tuyo", Market.name_of(Career.current())))
	if here:
		m.garage.sel = int(SaveGame.data.current)
		m.stack = [m.page_home, m.garage.page_garage]
		m._rebuild()


# --- Lo mío ---------------------------------------------------------------------------------------------------------------
func page_mine() -> void:
	var v: VBoxContainer = m._panel(W, "Mis anuncios", Loc.f("El mercado se queda el %d %% de cada venta", roundi(Market.FEE * 100.0)))
	if m.show3d: m.show3d.show_current()
	var c: VBoxContainer = m._scroll(v)
	if not Cloud.on():
		c.add_child(Kit.flow(Kit.label("Para vender hace falta tener la partida en la nube: el coche se guarda allí mientras está a la venta.", 25)))
		c.add_child(Kit.button("Guardar en la nube", m.go.bind(m.saves.page_saves), 27, true))
	else:
		if Market.age() > 20.0 and not Market.busy: _look()
		if _why != "": c.add_child(Kit.flow(Kit.label(_why, 23, Kit.BAD, "Bold")))
		for p in Market.data().pend: c.add_child(Kit.flow(Kit.label(Loc.f({"poner": "Poniendo a la venta: %s", "comprar": "Comprando: %s", "retirar": "Recogiendo: %s", "cobrar": "Cobrando: %s"}.get(p.que, "Cambiando un precio…%s"), p.name), 22, Kit.ACC)))
		if Market.age() == INF: c.add_child(Kit.label("Mirando tus anuncios…", 25, Kit.DIM))
		elif Market.mine.is_empty(): c.add_child(Kit.flow(Kit.label("No tienes ningún coche a la venta. Los anuncios duran siete días; si nadie lo compra, lo recoges cuando quieras.", 24, Kit.DIM)))
		for q in Market.mine:
			var car := _car(q)
			if car.is_empty(): continue
			var left := int(q.hasta) - int(Time.get_unix_time_from_system())
			c.add_child(_row(q, car, m.go.bind(page_own.bind(q)), "Vendido" if int(q.estado) == 1 else ("Caducado: recógelo" if left <= 0 else Loc.t("Quedan ") + Loc.t(_left(left)))))
	v.add_child(Kit.guarded("Poner un coche a la venta", "" if Cloud.on() and Career.garage().size() else ("Sin partida en la nube" if not Cloud.on() else "No tienes coches"), func() -> void:
		_why = ""
		_sel = 0
		m.go(page_put), 26))
	v.add_child(Kit.button("Volver", _back))


func _look() -> void:
	_why = await Market.refresh()
	_dirty = true


static func _left(s: int) -> String:
	if s >= 172800: return Loc.f("%d días", ceili(s / 86400.0))
	return Loc.f("%d horas", maxi(1, int(s / 3600.0))) if s >= 7200 else "menos de dos horas"


func page_own(ad: Dictionary) -> void:
	var car := _car(ad)
	if m.show3d: m.show3d.show_car(car.id, Look.of_car(car))
	var v: VBoxContainer = m._panel(560, Market.name_of(car), Loc.f("A la venta por %s", Career.fmt(int(ad.precio))), true)
	var c: VBoxContainer = m._scroll(v)
	_facts(c, car)
	var lim := Market.limits(car)
	_want = clampi(int(ad.precio), lim[0], lim[1])
	var b := Kit.button("Cambiar el precio", func() -> void: _run(Market.reprice.bind(ad, _want), "Precio cambiado"), 25)
	c.add_child(Kit.row("Precio", _slider(lim)))
	c.add_child(b)
	v.add_child(Kit.guarded("Recogerlo", "Garaje lleno" if Career.full() else "", func() -> void: _run(Market.back.bind(ad), "Ya está en tu garaje"), 26))
	v.add_child(Kit.button("Volver", m.back))


func _slider(lim: Array) -> Control:
	return Kit.slider(_want, lim[0], lim[1], 100, func(x: float) -> String: return Career.fmt(int(x)), func(x: float) -> void: _want = int(x), 260)


## Hace algo con el mercado y vuelve a mis anuncios
func _run(f: Callable, done: String) -> void:
	if _wait != "": return
	_wait = "…"
	while m.stack.size() and m.stack[-1].get_method() in ["page_own", "page_put"]: m.stack.pop_back()
	if m.stack.is_empty() or m.stack[-1].get_method() != "page_mine": m.stack.append(page_mine)
	_why = ""
	m._rebuild()
	_why = await f.call()
	_wait = ""
	_forget()
	if _why == "": m.toast(done)
	_dirty = true


## Desde el garaje o desde mis anuncios
func offer(uid: int) -> void:
	_sel = uid
	_price = 0
	_why = ""
	m.go(page_put)


func page_put() -> void:
	var l := Career.garage()
	if Career.car(_sel).is_empty():
		_sel = int(l[0].uid) if l.size() else 0
		_price = 0
	var car := Career.car(_sel)
	if car.is_empty():
		m.back.call_deferred()
		return
	if m.show3d: m.show3d.show_car(car.id, Look.of_car(car))
	var lim := Market.limits(car)
	if _price < int(lim[0]) or _price > int(lim[1]): _price = clampi(Market.worth(car), lim[0], lim[1])
	if _alias == "": _alias = Market.alias()
	var v: VBoxContainer = m._panel(W, "Poner a la venta")
	var c: VBoxContainer = m._scroll(v)
	var o := [_price]
	var got := Kit.label("", 24, Kit.OK, "Bold")
	var tell := func() -> void: got.text = Loc.f("Recibes %s", Career.fmt(Market.after_fee(o[0])))
	tell.call()
	c.add_child(Kit.row("Coche", Kit.option(l.map(func(q: Dictionary) -> String: return Market.name_of(q)), l.find(car), func(i: int) -> void:
		_sel = int(l[i].uid)
		_price = 0
		m._rebuild.call_deferred(), 360)))
	c.add_child(Kit.row("Precio", Kit.slider(_price, lim[0], lim[1], 100, func(x: float) -> String: return Career.fmt(int(x)), func(x: float) -> void:
		o[0] = int(x)
		_price = o[0]
		tell.call(), 260)))
	c.add_child(got)
	m._fact(c, "El concesionario da", Career.fmt(Career.sell_value(car)))
	c.add_child(Kit.row("Tu apodo", m.net._field(_alias, "Tu apodo", 14, func(x: String) -> void: _alias = x, 260)))
	c.add_child(Kit.flow(Kit.label("Se va del garaje mientras está a la venta, con sus mejoras y sus neumáticos. Tu matrícula, tus vinilos y tus reglajes no se venden: vuelven con él si lo recoges.", 21, Kit.DIM)))
	v.add_child(Kit.guarded("Ponerlo a la venta", Market.cannot_put(car), m.safety.gate.bind(func() -> void:
		Market.data().alias = _alias.strip_edges().left(14)
		_run(Market.put.bind(int(car.uid), o[0]), "Ya está en el mercado")), 27))
	v.add_child(Kit.button("Volver", m.back))
