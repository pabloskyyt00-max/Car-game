class_name YardPages
extends WorkPages
## Desguace: los ocho coches de la tanda, con su reloj; mirar, regatear, reservar, comprar y pedir la grúa. Y la estantería de piezas sueltas.
var sel := 0
var tried := {}            ## semilla del lote -> lo que pasó al girar la llave
var said := ""             ## última respuesta del vendedor
var _slot := -1
var _clock: Label
var _t := 0.0


func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	if is_instance_valid(_clock): _clock.text = Loc.t("Cambia en ") + clock(Scrap.seconds_left())
	if _slot < 0: _slot = Scrap.slot()
	if _slot == Scrap.slot(): return
	_slot = Scrap.slot()
	said = ""
	var on_lot: bool = m.stack[-1].get_method() in ["page_lot", "page_buy"] and sel >= 0
	while m.stack.size() > 1 and on_lot and m.stack[-1].get_method() != "page_yard": m.stack.pop_back()
	m._rebuild()
	m.toast("El desguace ha cambiado: coches nuevos")


## El lote elegido: uno de los ocho, o el reservado (sel = -1)
func lot() -> Variant:
	if sel < 0: return Scrap.kept().get("lot")
	return Scrap.lots()[sel] if sel < Scrap.LOTS else null


func price() -> int:
	return int(Scrap.kept().price) if sel < 0 else Scrap.lot_price(sel)


func _show() -> void:
	var l: Variant = lot()
	if l == null: return
	m.stage.show_lot(l)
	m.stage.show_row(Scrap.lots(), l)


static func known(l: Dictionary) -> bool:
	return l.parts.values().all(func(a: Array) -> bool: return int(a[Scrap.K]) == 1)


# --- La tanda ---------------------------------------------------------------------------------------------------
func page_yard() -> void:
	if not m.open_stage("yard"):
		waiting("Desguace")
		return
	_slot = Scrap.slot()
	var v: VBoxContainer = m._panel(560, "Desguace")
	var h := HBoxContainer.new()
	v.add_child(h)
	_clock = Kit.label(Loc.t("Cambia en ") + clock(Scrap.seconds_left()), 23, Kit.ACC, "Bold")
	_clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_clock)
	h.add_child(Kit.label(Loc.f("Plazas libres en tu taller: %d", (int(Scrap.data().bays) - Scrap.bays_used())), 20, Kit.DIM))
	if Career.garage().is_empty(): v.add_child(Kit.flow(Kit.label(Loc.f("Aún no tienes coche: %s quedan reservados para comprar uno que ande.", Career.fmt(Career.cheapest())), 20, Kit.DIM)))
	var c: VBoxContainer = m._scroll(v)
	var ls := Scrap.lots()
	var k := Scrap.kept()
	if lot() == null:
		sel = -1 if not k.is_empty() else 0
		for i in ls.size(): if ls[i] != null:
			sel = i
			break
	var rows := {}
	var strip: VBoxContainer = m._strip(560, 300) if lot() != null else null
	var pick := func(i: int) -> void:
		sel = i
		said = ""
		for q in rows: Kit.mark(rows[q], q == sel)
		_strip_fill(strip)
	if not k.is_empty():
		rows[-1] = line(sel == -1, pick.bind(-1), VehicleSpec.peek(k.lot.id).display_name(), Loc.f("Reservado · quedan %d min", ceili((int(k.until) - Scrap.now()) / 60.0)), Career.fmt(int(k.price)), Kit.OK)
		c.add_child(rows[-1])
	for i in ls.size():
		if ls[i] == null: continue
		var l: Dictionary = ls[i]
		var n := Scrap.lot_price(i)
		rows[i] = line(sel == i, pick.bind(i), VehicleSpec.peek(l.id).display_name(), Loc.f("%s · %s", [Scrap.STORIES[l.story][0], Loc.f("a %d km", int(l.dist))]), Career.fmt(n), Kit.TXT if n <= Career.free_money() else Kit.DIM)
		c.add_child(rows[i])
	if rows.is_empty(): c.add_child(Kit.flow(Kit.label("Te has llevado todo lo que había. En un momento llega otra tanda.", 23, Kit.DIM)))
	var f := HBoxContainer.new()
	v.add_child(f)
	add(f, Kit.button("Piezas sueltas", m.go.bind(page_parts), 24))
	add(f, Kit.button(Loc.f("Mi taller (%d)", Scrap.bays_used()), m.go.bind(m.shop.page_shop), 24))
	v.add_child(Kit.button("Volver", m.back))
	if strip: _strip_fill(strip)


func _strip_fill(v: VBoxContainer) -> void:
	wipe(v)
	var l: Dictionary = lot()
	_show()
	var sp := VehicleSpec.load_id(l.id)
	var h := HBoxContainer.new()
	v.add_child(h)
	var nm := Kit.label(sp.display_name(), 32, Kit.TXT, "Black")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	h.add_child(nm)
	h.add_child(Kit.badge(sp.index, 22))
	h.add_child(Kit.label(Career.fmt(price()), 30, Kit.TXT, "Black"))
	v.add_child(Kit.flow(Kit.label(l.text, 21)))
	v.add_child(Kit.label(Loc.f("%d · %s km · en %s, a %d km   ·   Nuevo valía %s", [sp.year, _thousands(int(l.km)), l.place, int(l.dist), Career.fmt(sp.price)]), 19, Kit.DIM))
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 10)
	v.add_child(b)
	add(b, Kit.button("Mirarlo bien", m.go.bind(page_lot), 25))
	add(b, Kit.button("Llevármelo", m.go.bind(page_buy), 25, true))


static func _thousands(n: int) -> String:
	var s := str(n)
	return s if n < 1000 else s.left(s.length() - 3) + Loc.dot + s.right(3)


# --- Un lote, de cerca -------------------------------------------------------------------------------------------
func page_lot() -> void:
	var l: Variant = lot()
	if l == null or not m.open_stage("yard"):
		m.back.call_deferred()
		return
	_show()
	var sp := VehicleSpec.load_id(l.id)
	var v: VBoxContainer = m._panel(600, sp.display_name(), Scrap.STORIES[l.story][0], true)
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label(l.text, 22)))
	var full := known(l)
	var miss: Array = l.parts.keys().filter(func(k: String) -> bool: return int(l.parts[k][Scrap.M]) == Scrap.ST_NONE)
	var bad: Array = l.parts.keys().filter(func(k: String) -> bool: return int(l.parts[k][Scrap.M]) != Scrap.ST_NONE and int(l.parts[k][Scrap.K]) == 1 and float(l.parts[k][Scrap.C]) < 0.5)
	var hid: int = l.parts.values().filter(func(a: Array) -> bool: return int(a[Scrap.K]) == 0 and int(a[Scrap.M]) != Scrap.ST_NONE).size()
	m._fact(c, "Precio", Career.fmt(price()))
	m._fact(c, "Vale arreglado, sobre", Career.fmt(Scrap.market(l, 0.76)))
	m._fact(c, "Faltan", Loc.f("%d piezas", miss.size()) if miss.size() else "Está entero", Kit.BAD if miss.size() > 8 else Kit.TXT)
	m._fact(c, "Mal a la vista", Loc.f("%d piezas", bad.size()), Kit.ACC if bad.size() > 20 else Kit.TXT)
	m._fact(c, "Sin comprobar", Loc.f("%d piezas", hid) if hid else "Nada", Kit.TXT if hid else Kit.OK)
	if not l.aligned: m._fact(c, "Chasis", "Doblado", Kit.BAD)
	if full: m._fact(c, "Arreglarlo costaría, sobre", Career.fmt(Scrap.estimate(l)), Kit.ACC)
	if tried.has(l.seed):
		var r: Dictionary = tried[l.seed]
		c.add_child(Kit.flow(Kit.label(Loc.t("La llave: ") + r.say, 22, Kit.OK if r.ok else Kit.ACC, "Bold")))
		for s in r.sym: c.add_child(Kit.flow(Kit.label("· " + s[1], 20, Kit.DIM)))
	if said != "": c.add_child(Kit.flow(Kit.label(Loc.f("«%s»", said), 23, Kit.ACC, "Bold")))
	var defs := CarParts.of(l.id)
	if miss.size(): c.add_child(Kit.flow(Kit.label(Loc.t("Falta: ") + _names(defs, miss), 19, Kit.DIM)))
	if bad.size(): c.add_child(Kit.flow(Kit.label(Loc.t("Mal: ") + _names(defs, bad), 19, Kit.DIM)))
	var f := flowbox(v)
	add(f, Kit.button("Girar la llave", _try_key, 24))
	if sel >= 0:
		if not full: add(f, _paid("Que lo mire un mecánico", Scrap.inspect_cost(l), func() -> void:
			if Scrap.inspect(sel):
				Kit.sound("ui_ok")
				m._rebuild()))
		var hg: Dictionary = Scrap.data().haggle.get(str(sel), {})
		if not hg.has("price") and int(hg.get("n", 0)) < 3:
			for q in [5, 10, 15, 20]: add(f, Kit.button(Loc.f("−%d %%", q), _haggle.bind(q / 100.0), 24)).tooltip_text = Loc.f("Ofrecer un %d %% menos", q)
		if Scrap.kept().is_empty(): add(f, _paid("Reservar 1 hora", Scrap.keep_cost(sel), func() -> void:
			if Scrap.keep(sel):
				sel = -1
				m.back()
				m.toast("Reservado: la señal se descuenta del precio")))
	v.add_child(Kit.button(Loc.f("Llevármelo por %s", Career.fmt(price())), m.go.bind(page_buy), 27, true))
	v.add_child(Kit.button("Volver", m.back))


static func _paid(t: String, n: int, cb: Callable) -> Button:
	return Kit.guarded(Loc.f("%s · %s", [t, Career.fmt(n)]), "" if Career.free_money() >= n else Loc.f("%s: te faltan %s", [t, Career.fmt(n - Career.free_money())]), cb, 24, false)


static func _names(defs: Dictionary, ks: Array) -> String:
	var l := ks.slice(0, 14).map(func(k: String) -> String: return Scrap._low(defs[k].n))
	return Loc.list(l) + (Loc.f(" y %d más", (ks.size() - 14)) if ks.size() > 14 else "")


func _try_key() -> void:
	var l: Dictionary = lot()
	var r := Scrap.start(l, true)
	tried[l.seed] = r
	m.stage.crank(r)
	m._rebuild()


func _haggle(cut: float) -> void:
	var r := Scrap.haggle(sel, cut)
	said = r.say
	Kit.sound("ui_ok")
	m._rebuild()


# --- Compra y transporte -------------------------------------------------------------------------------------------
func page_buy() -> void:
	var l: Variant = lot()
	if l == null or not m.open_stage("yard"):
		m.back.call_deferred()
		return
	_show()
	var v: VBoxContainer = m._panel(600, "Transporte", VehicleSpec.peek(l.id).display_name(), true)
	var c: VBoxContainer = m._scroll(v)
	m._fact(c, "Coche", Career.fmt(price()))
	m._fact(c, "Tu saldo", Career.fmt(Career.money()))
	if Career.garage().is_empty(): m._fact(c, "Reservado para un coche que ande", Career.fmt(Career.cheapest()), Kit.ACC)
	var full: bool = Scrap.bays_used() >= int(Scrap.data().bays)
	for q in [["grua", "Grúa", Loc.f("Llega a tu taller en %s", clock(Scrap.tow_time(l))), Scrap.tow_cost(l)], ["urgente", "Grúa urgente", "Llega ahora mismo", Scrap.tow_cost(l, true)], ["rodando", "Llevarlo conduciendo", "Una garrafa de gasolina, unas pinzas y a casa", 25]]:
		var why := ""
		var n: int = price() + int(q[3])
		if full: why = "No te queda plaza en el taller"
		elif q[0] == "rodando" and not Scrap.can_drive_home(l):
			var s := Scrap.start(l, true)
			why = Loc.t("No se puede conducir: ") + (Scrap._low(s.say) if not s.ok else Loc.f("así no puede salir a la calle (%s)", Scrap._no_road(l)))
		elif Career.free_money() < n: why = Loc.t("Te faltan ") + Career.fmt(n - Career.free_money())
		m._gap(c, 6)
		c.add_child(Kit.label(q[1], 26, Kit.TXT, "Bold"))
		c.add_child(Kit.flow(Kit.label(q[2] if why == "" or full else why, 20, Kit.DIM if why == "" else Color(1.0, 0.62, 0.45))))
		c.add_child(Kit.guarded(Loc.f("%s · %s en total", [q[1], Career.fmt(n)]), "" if why == "" else ("No disponible" if q[0] == "rodando" and not full else why), _buy.bind(q[0]), 25, q[0] == "grua"))
	if full: c.add_child(Kit.button("Ampliar el taller", m.go.bind(m.shop.page_tools), 24))
	v.add_child(Kit.button("Volver", m.back))


func _buy(how: String) -> void:
	var l: Dictionary = lot()
	var u := Scrap.buy_kept(how) if sel < 0 else Scrap.buy(sel, how)
	if u == 0: return
	Kit.sound("light_go")
	sel = 0
	said = ""
	m.stack = [m.page_home, m.shop.page_shop]
	m._rebuild()
	m.toast(Loc.t("La grúa sale a por él: llega en ") + clock(Scrap.tow_time(l)) if how == "grua" else VehicleSpec.peek(l.id).display_name() + Loc.t(" ya es tuyo"))


# --- Piezas sueltas ----------------------------------------------------------------------------------------------------
func page_parts() -> void:
	if not m.open_stage("yard"):
		waiting("Piezas sueltas")
		return
	_slot = Scrap.slot()
	var v: VBoxContainer = m._panel(720, "Piezas sueltas", "Usadas, a mucho menos que en la tienda. Las primeras son de lo que les falta a tus coches.")
	_clock = Kit.label(Loc.t("Cambia en ") + clock(Scrap.seconds_left()), 23, Kit.ACC, "Bold")
	v.add_child(_clock)
	var c: VBoxContainer = m._scroll(v)
	for x in Scrap.shelf():
		var who := ""
		for p in Scrap.projects():
			if CarParts.fits(x.k, x.id, p.id):
				who = VehicleSpec.peek(p.id).model
				if not Scrap.on(p, x.k): break
		var h := HBoxContainer.new()
		c.add_child(h)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 0)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		var nm := Kit.label(CarParts.of(x.id)[x.k].n, 24, Kit.TXT, "Bold")
		nm.clip_text = true
		a.add_child(nm)
		var su := Kit.label((Loc.f("Le vale a tu %s", who)) if who != "" else Loc.t("De un ") + VehicleSpec.peek(x.id).display_name(), 18, Kit.OK if who != "" else Kit.DIM)
		su.clip_text = true
		a.add_child(su)
		var q := Kit.label(Loc.f("%d %%", roundi(float(x.c) * 100.0)), 22, tint(float(x.c)), "Bold")
		q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(q)
		var b := Kit.guarded(Career.fmt(int(x.price)), "" if Career.free_money() >= int(x.price) else Career.fmt(int(x.price)) + Loc.t(": no te llega"), func() -> void:
			if Scrap.buy_shelf(x):
				m._rebuild()
				m.toast(Loc.t("En el almacén: ") + Scrap._low(CarParts.of(x.id)[x.k].n)), 23)
		b.custom_minimum_size.x = 170
		h.add_child(b)
	v.add_child(Kit.button("Volver", m.back))
