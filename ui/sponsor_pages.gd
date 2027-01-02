class_name SponsorPages
extends RefCounted
## Patrocinios: contratos en marcha y ofertas de publicidad para el coche en uso. Las condiciones están en Sponsors.
var m: Control
var slot := ""


func _init(main: Control) -> void:
	m = main


static func sticker(brand: int, h: float) -> TextureRect:
	var a := AtlasTexture.new()
	a.atlas = load("res://assets/tex/ads.png")
	a.region = Rect2(brand % 4 * 512, brand / 4 * 192, 512, 192)
	var t := TextureRect.new()
	t.texture = a
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(h * 512.0 / 192.0, h)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func page_sponsors() -> void:
	Sponsors.refresh()
	var v: VBoxContainer = m._panel(minf(980.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "Patrocinios", "Cobra por llevar publicidad en tus coches")
	var c: VBoxContainer = m._scroll(v)
	var car := Career.current()
	if Career.is_bike(car):
		car = {}
		c.add_child(Kit.flow(Kit.label("La publicidad se pega en coches, y ahora llevas una moto. Elige un coche en el garaje para firmar contratos.", 23, Kit.DIM)))
	elif car.is_empty(): c.add_child(Kit.flow(Kit.label("Sin coche no hay dónde poner la publicidad.", 23, Kit.DIM)))
	var act := Sponsors.active()
	if act.size():
		c.add_child(Kit.label("CONTRATOS EN MARCHA", 18, Kit.ACC, "Bold"))
		for a in act: c.add_child(_deal(a))
		m._gap(c, 8)
	c.add_child(Kit.label(Loc.f("OFERTAS · CAMBIAN CADA %d SALIDAS Y CADA DÍA", Sponsors.EVERY), 18, Kit.ACC, "Bold"))
	var of: Array = Sponsors.data().offers
	for i in of.size(): c.add_child(_offer(i, of[i], car))
	if of.is_empty(): c.add_child(Kit.label("Ahora mismo nadie más se anuncia. Vuelve después de correr.", 22, Kit.DIM))
	c.add_child(Kit.flow(Kit.label("Pagan más cuanto mayor es tu nivel, cuantas más carreras ganas y si has cumplido contratos con la marca. Las carreras, las copas, las urbanas y los tramos del campeonato de rally cuentan como salida. Todas las marcas son inventadas.", 19, Kit.DIM)))
	v.add_child(Kit.button("Volver", m.back))
	if m.show3d: m.show3d.show_current()


func _row(brand: int, col := Color(1, 1, 1, 0.05)) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(col, 6, Color(0, 0, 0, 0), 14))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	h.add_child(sticker(brand, 66.0))
	var a := VBoxContainer.new()
	a.add_theme_constant_override("separation", 1)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(a)
	return [p, h, a]


func _deal(a: Dictionary) -> Control:
	var q := _row(int(a.brand), Color(Kit.OK, 0.07))
	var car := Career.car(int(a.uid))
	if car.is_empty(): car = Outlaw.held_car(int(a.uid)).get("car", {})
	q[2].add_child(CircuitPages._fit(Kit.label(Loc.f("%s · %s", [VehicleSpec.peek(car.id).display_name() if not car.is_empty() else "", Sponsors.SLOTS[Sponsors.slot_ix(a.slot)][1]]), 22, Kit.TXT, "Bold")))
	q[2].add_child(Kit.flow(Kit.label(Loc.f("%s por salida · %s", [Career.fmt(int(a.per)), Loc.f("quedan %d", int(a.left))]), 19, Kit.OK)))
	q[2].add_child(Kit.flow(Kit.label(Loc.f("%s: %d de %d%s", [Sponsors.goal_text(a), mini(int(a.have), int(a.n)), int(a.n), " · cobrado" if a.paid else Loc.f(" · prima %s", Career.fmt(int(a.bonus)))]), 19, Kit.DIM)))
	var b := Kit.button("Romper", m.go.bind(_ask_break.bind(a)), 20)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	q[1].add_child(b)
	return q[0]


func _offer(i: int, o: Dictionary, car: Dictionary) -> Control:
	var q := _row(int(o.brand))
	var B: Array = Sponsors.BRANDS[int(o.brand)]
	q[2].add_child(CircuitPages._fit(Kit.label(Loc.f("%s · %s", [B[0], Loc.low(B[1])]), 22, Kit.TXT, "Bold")))
	q[2].add_child(Kit.flow(Kit.label(Loc.f("Hasta %s al firmar y %s por salida, %d salidas", [Career.fmt(int(o.sign)), Career.fmt(int(o.per)), int(o.total)]), 19, Kit.OK)))
	q[2].add_child(Kit.flow(Kit.label(Loc.f("%s: hasta %s más", [Sponsors.goal_text(o), Career.fmt(int(o.bonus))]), 19, Kit.DIM)))
	var free: Array = Sponsors.free_slots(int(car.get("uid", 0)))
	var b := Kit.guarded("Ver oferta", "" if free.size() else "Sin hueco", func() -> void:
		slot = o.slot if o.slot in free else free[0]
		m.go(page_offer.bind(i)), 21, false)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	q[1].add_child(b)
	return q[0]


## Elegir sitio y firmar: el coche enseña cómo queda la pegatina
func page_offer(i: int) -> void:
	var of: Array = Sponsors.data().offers
	var car := Career.current()
	if i >= of.size() or car.is_empty() or Career.is_bike(car):
		page_sponsors()
		return
	var o: Dictionary = of[i]
	var B: Array = Sponsors.BRANDS[int(o.brand)]
	var free := Sponsors.free_slots(int(car.uid))
	if not slot in free: slot = free[0] if free.size() else ""
	var v: VBoxContainer = m._panel(680, B[0], B[1])
	var c: VBoxContainer = m._scroll(v)
	c.add_child(sticker(int(o.brand), 118.0))
	c.add_child(Kit.label(Loc.f("DÓNDE, EN TU %s", Loc.up(VehicleSpec.peek(car.id).display_name())), 18, Kit.ACC, "Bold"))
	for k in Sponsors.SLOTS:
		if not k[0] in free: continue
		var t := Sponsors.terms(o, k[0])
		var lb := Kit.list_button(k[0] == slot, func() -> void:
			slot = k[0]
			m._rebuild(), 60.0)
		c.add_child(lb[0])
		var l := Kit.label(k[1], 23, Kit.TXT, "Bold")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lb[1].add_child(l)
		var p := Kit.label(Career.fmt(int(t[1])) + Loc.t(" por salida"), 20, Kit.DIM)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lb[1].add_child(p)
		CircuitPages._mute(l)
		CircuitPages._mute(p)
	if slot != "":
		var t := Sponsors.terms(o, slot)
		m._fact(c, "Al firmar", "+" + Career.fmt(int(t[0])), Kit.OK)
		m._fact(c, "Por salida, si llegas a la meta", "+" + Career.fmt(int(t[1])), Kit.OK)
		m._fact(c, Sponsors.goal_text(o), "+" + Career.fmt(int(t[2])), Kit.OK)
		m._fact(c, "Dura", Career.n_of(int(o.total), "salida", "salidas"))
		c.add_child(Kit.flow(Kit.label(Loc.f("Mientras dure no puedes vender el coche. Romperlo antes cuesta %s y la marca se enfada.", Career.fmt(Sponsors._r(float(t[0]) * Sponsors.BREAK_K))), 20, Kit.DIM)))
	v.add_child(Kit.guarded("Firmar", "" if slot != "" else "Este coche no tiene hueco", func() -> void:
		if Sponsors.sign_deal(i, int(car.uid), slot):
			m.toast(Loc.f("Contrato firmado con %s", B[0]))
			m.back(), 28))
	v.add_child(Kit.button("Volver", m.back))
	if m.show3d:
		var l := Look.of_car(car)
		if l.ads.is_empty(): l.ads = [-1, -1, -1, -1]
		if slot != "": l.ads[Sponsors.slot_ix(slot)] = int(o.brand)
		m.show3d.show_car(car.id, l)


func _ask_break(a: Dictionary) -> void:
	var cost := Sponsors.break_cost(a)
	var v: VBoxContainer = m._panel(720, Loc.f("¿Romper el contrato con %s?", Sponsors.BRANDS[int(a.brand)][0]))
	v.add_child(Kit.flow(Kit.label(Loc.f("Te quedan %s. Hay que devolver la firma con recargo y la próxima oferta de esta marca será peor.", Career.n_of(int(a.left), "salida", "salidas")), 23)))
	v.add_child(Kit.guarded(Loc.f("Romperlo · %s", Career.fmt(cost)), "" if Career.money() >= cost else Loc.f("Cuesta %s", Career.fmt(cost)), func() -> void:
		Sponsors.break_deal(a)
		m.back(), 26, false))
	v.add_child(Kit.button("Mantenerlo", m.back, 26, true))
