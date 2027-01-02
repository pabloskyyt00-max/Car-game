class_name CustomPages
extends RefCounted
## Personalización: se prueba todo sobre el coche del expositor y se paga al final solo lo que ha cambiado.
var m: Control
var uid := 0
var tab := 0
var draft := {}
var _foot: VBoxContainer
const TABS := ["Pintura", "Vinilos", "Llantas", "Carrocería", "Detalles"]
const BIKE_TABS := [0, 1, 4]      ## una moto no lleva alerones ni juego de llantas: el color de las suyas está en Detalles


func _init(main: Control) -> void:
	m = main


func page(u: int) -> void:
	var c := Career.car(u)
	if uid != u or draft.is_empty():
		_spare()
		uid = u
		tab = 0
		draft = Look.of_car(c)
	m.show3d.show_car(c.id, draft)
	var v: VBoxContainer = m._panel(700, "Personalizar", DealerPages.spec(c.id).display_name(), true)
	var tabs := HFlowContainer.new()
	v.add_child(tabs)
	var bike := Career.is_bike(c)
	var order := BIKE_TABS if bike else range(TABS.size())
	if not tab in order: tab = 0
	tabs.set_meta("tabs", order.find(tab))
	for i: int in order:
		var b := Kit.button(TABS[i], func() -> void:
			tab = i
			m._rebuild(), 21, i == tab)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(118, 58 if Kit.big() else 46)
		tabs.add_child(b)
	var b: VBoxContainer = m._scroll(v)
	[_paint, _vinyl, _rims, _body, _details][tab].call(b, c)
	_foot = VBoxContainer.new()
	v.add_child(_foot)
	_total()


## Un diseño que no se llegó a aplicar no se pierde: queda en la lista
func _spare() -> void:
	if draft.is_empty() or Career.car(uid).is_empty(): return
	if draft.art != Look.of_car(Career.car(uid)).art and VinylBook.keep(draft.art): m.toast(Loc.f("Tu diseño queda guardado como «%s»", VinylBook.LAST))


func _leave() -> void:
	_spare()
	draft = {}
	m.back()


## Cambia algo del borrador y lo enseña al momento
func _put(k: String, v: Variant, rebuild := false) -> void:
	draft[k] = v
	m.show3d.visual.set_look(draft.duplicate(true))
	if rebuild: m._rebuild()
	else: _total()


func _total() -> void:
	for x in _foot.get_children():
		_foot.remove_child(x)
		x.queue_free()
	var now := Look.of_car(Career.car(uid))
	var same := true
	for k in now:
		if now[k] != draft[k]: same = false
	var n := Career.look_cost(uid, draft)
	var h: BoxContainer = m.foot(_foot, _leave)
	var why := "Nada que cambiar" if same else ("" if Career.money() >= n else Loc.f("Cuesta %s", Career.fmt(n)))
	h.add_child(Kit.expand(Kit.guarded(Loc.f("Aplicar · %s", ("gratis" if n == 0 else Career.fmt(n))), why, func() -> void:
		if Career.apply_look(uid, draft):
			m.toast("Moto personalizada" if Career.is_bike(Career.car(uid)) else "Coche personalizado")
			m._rebuild(), 25)))
	if not same: h.add_child(Kit.button("Deshacer", func() -> void:
		_spare()
		draft = Look.of_car(Career.car(uid))
		m.show3d.visual.set_look(draft.duplicate(true))
		m._rebuild(), 25))
	if not Kit.big(): _foot.add_child(Kit.button("Volver", _leave))


func _head(b: Container, t: String, price := -1) -> void:
	var h := HBoxContainer.new()
	var l := Kit.label(t, 24, Kit.TXT, "Bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	if price >= 0: h.add_child(Kit.label(Career.fmt(price) if price > 0 else "gratis", 20, Kit.DIM))
	b.add_child(h)


## Muestrario de colores. extra: primera casilla «de serie»
func _colors(b: Container, key: String, stock := "") -> void:
	Kit.palette(b, int(draft[key]), func(i: int) -> void: _put(key, i), stock)


## Lista de opciones con su precio
func _choices(b: Container, key: String, items: Array, price: Callable, note := Callable()) -> void:
	var rows := []
	for i in items.size():
		var on: bool = draft[key] == items[i][0]
		var lb := Kit.list_button(on, func() -> void:
			_put(key, items[i][0], true), 54.0)
		var h := HBoxContainer.new()
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(lb[1] as Container).add_child(h)
		var t := Kit.label(items[i][1], 23, Kit.TXT, "Bold")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		if note.is_valid():
			var s: String = note.call(i)
			if s != "": h.add_child(Kit.label(s, 18, Kit.OK))
		var p: int = price.call(i)
		h.add_child(Kit.label("  " + (Career.fmt(p) if p > 0 else "—"), 19, Kit.DIM))
		b.add_child(lb[0])
		rows.append(lb[0])


func _paint(b: Container, _c: Dictionary) -> void:
	_head(b, "Colores de fábrica")
	m.swatches(b, draft.paint, func(i: int) -> String: return Career.fmt(Career.paint_price(i)), func(i: int) -> void:
		draft.hsv = []
		draft.finish = -1
		_put("paint", i))
	_head(b, "Tu propio color")
	var base: Color = (Look.paint_of(draft)[0] as Color).linear_to_srgb()
	var hsv: Array = draft.hsv.duplicate() if draft.hsv.size() == 3 else [base.h, base.s, base.v]
	var chip := ColorRect.new()
	chip.custom_minimum_size = Vector2(0, 34)
	chip.color = Color.from_hsv(hsv[0], hsv[1], hsv[2])
	b.add_child(chip)
	for q in [[0, "Tono", 0.0, 1.0], [1, "Viveza", 0.0, 1.0], [2, "Luz", 0.04, 0.95]]:
		b.add_child(Kit.row(q[1], Kit.slider(float(hsv[q[0]]), q[2], q[3], 0.01, Kit.pct, func(x: float) -> void:
			hsv[q[0]] = snappedf(x, 0.01)
			chip.color = Color.from_hsv(hsv[0], hsv[1], hsv[2])
			_put("hsv", hsv.duplicate()), 260)))
	_head(b, "Acabado")
	var items := [[-1, "El del color de fábrica"]] if draft.hsv.is_empty() else []
	for i in Look.FINISHES.size(): items.append([i, Look.FINISHES[i][0]])
	if draft.hsv.size() == 3 and draft.finish < 0: draft.finish = 0
	_choices(b, "finish", items, func(i: int) -> int: return 0 if items[i][0] < 0 else Look.FINISHES[items[i][0]][5])


func _vinyl(b: Container, _c: Dictionary) -> void:
	_head(b, "Tu propio diseño")
	var n := Vinyl.count(draft.art)
	b.add_child(Kit.button("Crear un diseño" if n == 0 else Loc.f("Editar el diseño · %d %s", [n, "capa" if n == 1 else "capas"]), m.vinyls.open, 26, true))
	b.add_child(Kit.flow(Kit.label("Formas, letras y colores por capas, en cualquier parte de la carrocería. Se comparte con un enlace.", 20, Kit.DIM)))
	if n > 0: b.add_child(Kit.button("Quitar el diseño", func() -> void: _put("art", "", true), 23))
	_head(b, "Vinilo de catálogo")
	b.add_child(Kit.option(Look.PATTERNS.map(func(p: Array) -> String: return p[0] if p[1] == 0 else Loc.f("%s · %s", [p[0], Career.fmt(p[1])])), draft.pattern, func(i: int) -> void: _put("pattern", i, true), 420))
	if draft.pattern > 0:
		_head(b, "Color principal")
		_colors(b, "c2")
		_head(b, "Color de detalle")
		_colors(b, "c3")
	_head(b, "Dorsal" if Career.is_bike(_c) else "Dorsal en las puertas", 150)
	b.add_child(Kit.row("Llevar dorsal", Kit.toggle(draft.number >= 0, func(x: bool) -> void: _put("number", 7 if x else -1, true))))
	if draft.number >= 0: b.add_child(Kit.row("Número", Kit.slider(draft.number, 0, 99, 1, func(x: float) -> String: return str(int(x)), func(x: float) -> void: _put("number", int(x)), 260)))


func _rims(b: Container, c: Dictionary) -> void:
	var sp := DealerPages.spec(c.id)
	_head(b, "Color de las llantas", 280)
	_colors(b, "rimc", "De serie")
	_head(b, "Diseño")
	_choices(b, "rim", Look.RIMS, func(i: int) -> int: return 0 if i == 0 else Look.rim_price(sp))


func _body(b: Container, c: Dictionary) -> void:
	var sp := DealerPages.spec(c.id)
	if not sp.takes_kit():
		b.add_child(Kit.flow(Kit.label("Este coche no admite alerones ni faldones: su carrocería no tiene dónde ponerlos.", 22, Kit.DIM)))
		return
	var k := Look.scale_of(sp)
	b.add_child(Kit.flow(Kit.label("Estas piezas cambian la carga y la resistencia de verdad: míralo en el índice.", 20, Kit.DIM)))
	var now := HBoxContainer.new()
	var t := Career.tune_of(c)
	t.look = draft
	now.add_child(Kit.badge(Perf.index(Perf.tuned(c.id, t), m.track_ref), 22))
	b.add_child(now)
	var idx := func(l: Array) -> Array: return range(l.size()).map(func(i: int) -> Array: return [i, l[i][0]])
	var load_ := func(key: String, l: Array) -> Callable: return func(i: int) -> String:
		var a := Look.aero(Look.of({key: i}))
		return "" if i == 0 else Loc.f("+%d kg a 200", roundi((a[0] + a[1]) * 0.6 * 3086.0 / 9.81))
	if AeroKit.mount(c.id).stock_wing: b.add_child(Kit.flow(Kit.label("Alerón: este coche ya lleva el suyo de serie.", 21, Kit.DIM)))
	else:
		_head(b, "Alerón trasero")
		_choices(b, "wing", idx.call(Look.WINGS), func(i: int) -> int: return roundi(Look.WINGS[i][1] * k / 10.0) * 10, load_.call("wing", Look.WINGS))
		if draft.wing > 0: b.add_child(Kit.row("Del color del coche", Kit.toggle(draft.wingm == 1, func(x: bool) -> void: _put("wingm", 1 if x else 0))))
	for q in [["split", "Frontal", Look.SPLITS], ["skirt", "Laterales", Look.SKIRTS], ["diff", "Parte trasera", Look.DIFFS]]:
		if not AeroKit.fits(c.id, q[0]) and int(draft[q[0]]) == 0: continue
		_head(b, q[1])
		_choices(b, q[0], idx.call(q[2]), func(i: int) -> int: return roundi(q[2][i][1] * k / 10.0) * 10, load_.call(q[0], q[2]))


func _details(b: Container, c: Dictionary) -> void:
	var bike := Career.is_bike(c)
	var has: Array = DealerPages.spec(c.id).vis.get("mats", [])      # en una moto, solo lo que su modelo tiene
	if bike and ("Rim1" in has or "Rim2" in has):
		_head(b, "Color de las llantas", 280)
		_colors(b, "rimc", "De serie")
	if not bike or "Glass" in has:
		_head(b, "Cúpula" if bike else "Lunas")
		b.add_child(Kit.option(Look.TINTS.map(func(p: Array) -> String: return p[0] if p[1] == 0 else Loc.f("%s · %s", [p[0], Career.fmt(p[1])])), draft.tint, func(i: int) -> void: _put("tint", i), 420))
	if not bike or "Headlight" in has:
		_head(b, "Faro" if bike else "Faros", 240)
		b.add_child(Kit.option(Look.HEADS.map(func(p: Array) -> String: return p[0]), draft.head, func(i: int) -> void: _put("head", i), 420))
	if not bike or "Brake" in has:
		_head(b, "Pinzas de freno", 180)
		_colors(b, "caliper", "De serie")
	_head(b, "Luz bajo la moto" if bike else "Luz bajo el coche", 650)
	_colors(b, "neon", "Sin luz")
	if not bike or "Interior 3 Carmine" in has:
		_head(b, "Detalles de color" if bike else "Interior", 520)
		_colors(b, "accent", "De serie")
	if bike and not "Plate" in has: return
	_head(b, "Matrícula", 90)
	var e := LineEdit.new()
	e.text = draft.plate
	e.max_length = 9
	e.placeholder_text = "De serie"
	e.custom_minimum_size = Vector2(300, 64 if Kit.big() else 50)
	e.add_theme_font_size_override("font_size", 25)
	e.text_changed.connect(func(t: String) -> void: _put("plate", t.to_upper().strip_edges()))
	b.add_child(e)
