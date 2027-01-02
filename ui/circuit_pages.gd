class_name CircuitPages
extends RefCounted
## Selector de circuito: siluetas, datos y tu mejor marca en cada uno.
var m: Control


func _init(main: Control) -> void:
	m = main


func page() -> void:
	var w := minf(1500.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe())
	var v: VBoxContainer = m._panel(w, "Circuitos", Loc.f("%d trazados distintos. El elegido vale para carrera y contrarreloj.", Circuits.all().size()))
	var c: VBoxContainer = m._scroll(v)
	var g := GridContainer.new()
	g.columns = maxi(1, int((w - 60.0) / 440.0))
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(g)
	var car := Career.current()
	for q in Circuits.all(): g.add_child(_card(q, car))
	v.add_child(Kit.button("Volver", m.back))


func _card(q: Dictionary, car: Dictionary) -> Control:
	var on: bool = q.id == m.track_info.id
	var b := Kit.button("", func() -> void:
		m.pick_circuit(q.id)
		Settings.save_settings()
		m.back(), 20)
	b.custom_minimum_size = Vector2(0, 372)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = q.name
	if on: b.add_theme_stylebox_override("normal", Kit.box(Color(Kit.ACC, 0.16), 6, Kit.ACC, 18))
	var mg := MarginContainer.new()
	mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + s, 16)
	b.add_child(mg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	mg.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var ty := Kit.label(Loc.up(String(q.type)), 17, Kit.ACC, "Bold")
	ty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ty)
	if on: h.add_child(Kit.label("ELEGIDO", 17, Kit.OK, "Bold"))
	v.add_child(_fit(Kit.label(q.name, 24, Kit.TXT, "Black")))
	var mp := MiniMap.new()
	mp.info = q
	mp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(mp)
	var climb := float(q.climb)
	v.add_child(Kit.label(Loc.f("%.2f km · %d curvas · %s", [float(q.length) / 1000.0, int(q.corners), Loc.f("%d m de desnivel", roundi(climb)) if climb >= 1.0 else "llano"]), 19, Kit.TXT, "Bold"))
	var d := Kit.label(q.desc, 17, Kit.DIM)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	if not car.is_empty():
		var r := SaveGame.get_record(q.id, car.id, false)
		v.add_child(Kit.label(Loc.f("Tu récord con este coche: %s", (LapTimer.fmt(float(r.time)) if not r.is_empty() else "sin marca")), 17, Kit.BEST if not r.is_empty() else Kit.DIM))
	_mute(mg)
	return b


static func _fit(l: Label) -> Label:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


## Todo lo de dentro deja pasar el ratón al botón
static func _mute(n: Node) -> void:
	if n is Control: n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for x in n.get_children(): _mute(x)
