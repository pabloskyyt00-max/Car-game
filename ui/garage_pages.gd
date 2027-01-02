class_name GaragePages
extends RefCounted
## Garaje y taller: coches en propiedad, reparación, neumáticos, reglajes, pintura y venta.
var m: Control
var sel := 0
var tab := 0
## pestañas del taller y el orden en que se ven
const TABS := ["Reparar", "Mejoras", "Ruedas", "Rally", "Reglajes", "Motor"]
const ORDER := [0, 1, 5, 2, 3, 4]
const BIKE_ORDER := [0, 1, 2, 4]      ## a una moto no se le cambia el motor ni corre rallies


func _init(main: Control) -> void:
	m = main


func page_garage() -> void:
	var l := Career.garage()
	var v: VBoxContainer = m._panel(600, "Garaje", Loc.f("%d de %d plazas ocupadas", [Career.taken(), int(SaveGame.data.slots)]))
	if Career.car(sel).is_empty(): sel = int(SaveGame.data.current)
	var c: VBoxContainer = m._scroll(v)
	if l.is_empty(): c.add_child(Kit.flow(Kit.label("Todavía no tienes ningún coche ni moto.", 24, Kit.DIM)))
	var strip: VBoxContainer = m._strip(600, 300) if l.size() else null
	var rows := {}
	for q in l:
		var u := int(q.uid)
		var lb := Kit.list_button(u == sel, func() -> void:
			sel = u
			for k in rows: Kit.mark(rows[k], k == sel)
			_strip_fill(strip))
		rows[u] = lb[0]
		var d := Career.damage_level(q)
		DealerPages._row(lb[1], Engines.base_of(q), "En uso" if u == int(SaveGame.data.current) else "", Kit.ACC, Loc.f("%.0f km%s", [float(q.km), Loc.f("  ·  daños %d %%", roundi(d * 100.0)) if d > 0.005 else ""]))
		c.add_child(lb[0])
	if Outlaw.held().size() or Outlaw.debt() > 0: v.add_child(m.outlaw.button())
	v.add_child(Kit.button("Ir al concesionario", m.go.bind(m.dealer.page_dealer), 25, l.is_empty()))
	if int(SaveGame.data.slots) < Career.MAX_SLOTS and l.size(): v.add_child(Kit.guarded(Loc.f("Ampliar una plaza · %s", Career.fmt(Career.slot_price())), "" if Career.money() >= Career.slot_price() else Loc.f("Otra plaza cuesta %s", Career.fmt(Career.slot_price())), func() -> void:
		Career.buy_slot()
		m._rebuild(), 25, false))
	v.add_child(Kit.button("Volver", m.back))
	if strip: _strip_fill(strip)


func _strip_fill(v: VBoxContainer) -> void:
	for x in v.get_children():
		v.remove_child(x)
		x.queue_free()
	var c := Career.car(sel)
	var s := Career.spec_of(c)
	m.show3d.show_car(c.id, Look.of_car(c))
	var h := HBoxContainer.new()
	v.add_child(h)
	var nm := Kit.label(s.display_name(), 34, Kit.TXT, "Black")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	h.add_child(nm)
	h.add_child(Kit.badge(Perf.index(s, m.track_ref), 24))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 10)
	var d := Career.damage_level(c)
	var w := Career.wear_of(c, c.compound)
	g.add_child(Kit.bar("Estado", "Perfecto" if d < 0.005 else Loc.f("%d %% de daños", roundi(d * 100.0)), 1.0 - d, _health(d)))
	g.add_child(Kit.bar(c.compound, "Nuevos" if w < 0.005 else Loc.f("%d %% gastados", roundi(w * 100.0)), 1.0 - w, _health(w * 0.7)))
	v.add_child(g)
	if c.has("rest"): v.add_child(Kit.label(Loc.f("Restaurado por ti  ·  %s  ·  acabado al %d %%", [Scrap.STORIES[c.rest.story][0], roundi(float(c.rest.q) * 100.0)]), 20, Kit.OK))
	v.add_child(Kit.label(Loc.f("%s  ·  %s  ·  %s", [Career.n_of(int(c.races), "carrera", "carreras"), Career.n_of(int(c.wins), "victoria", "victorias"), Loc.f("reglaje %d", (int(c.setup) + 1)) if int(c.setup) >= 0 else "reglajes de serie"]), 20, Kit.DIM))
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 10)
	v.add_child(b)
	var l := [] if sel == int(SaveGame.data.current) else [Kit.button("Usar", func() -> void:
		Career.select(sel)
		m._rebuild(), 24, true)]
	l += [Kit.button("Taller", m.go.bind(page_workshop.bind(sel)), 24, l.is_empty()), Kit.button("Personalizar", m.go.bind(m.custom.page.bind(sel)), 24), Kit.button("Ficha", m.go.bind(m.dealer.page_car.bind(c.id, sel)), 24), Kit.button("Vender", m.go.bind(page_sell.bind(sel)), 24)]
	for q in l:
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(q)


static func _health(d: float) -> Color:
	return Kit.OK.lerp(Color(1.0, 0.72, 0.2), clampf(d * 4.0, 0.0, 1.0)).lerp(Kit.BAD, clampf(d * 2.5 - 0.6, 0.0, 1.0))


# --- Taller -------------------------------------------------------------------------------------------
func page_workshop(uid: int) -> void:
	var c := Career.car(uid)
	var s := DealerPages.spec(c.id)
	m.show3d.show_car(c.id, Look.of_car(c))
	var v: VBoxContainer = m._panel(740, "Taller", s.display_name(), true)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	var order := BIKE_ORDER if s.bike else ORDER
	if not tab in order: tab = 0
	tabs.set_meta("tabs", order.find(tab))      # el mando cambia de pestaña por el orden en que se ven
	for i in order:
		var b := Kit.button(TABS[i], func() -> void:
			tab = i
			m._rebuild(), 20, i == tab)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		for st in ["normal", "hover", "focus"]:      # seis pestañas en el ancho de cinco
			var bx: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
			bx.content_margin_left = 8
			bx.content_margin_right = 8
			b.add_theme_stylebox_override(st, bx)
		tabs.add_child(b)
	if Rally.locked(uid) and tab in [0, 1, 3, 5]:
		var b: VBoxContainer = m._scroll(v)
		b.add_child(Kit.label("En parque cerrado", 28, Kit.TXT, "Bold"))
		b.add_child(Kit.flow(Kit.label(Loc.f("Está corriendo el %s: hasta que acabe solo se toca en la asistencia, entre tramo y tramo.", Rally.event().name), 23, Kit.DIM)))
		b.add_child(Kit.button("Ir a la asistencia", m.go.bind(m.rally.page_event), 24, true))
	else: [_repair, _upgrades, _tyres, _rally, _setup, m.engines.tab][tab].call(v, c, s)
	v.add_child(Kit.button("Volver", m.back))


func _repair(v: VBoxContainer, c: Dictionary, _s: VehicleSpec) -> void:
	var b: VBoxContainer = m._scroll(v)
	var uid := int(c.uid)
	var effect := {"engine": "Pierde potencia", "gearbox": "Cambia más despacio", "aero": "Menos carga y más resistencia al aire", "suspension": "La dirección tira hacia un lado", "wheels": "Menos agarre en esa rueda"}
	for p in Career.PARTS + [["wheels", "Llantas y bujes", 0, 0]]:
		var d := Career.part_level(c, p[0])
		var h := HBoxContainer.new()
		h.custom_minimum_size.y = 76
		var bar := Kit.bar(p[1], "Perfecto" if d < 0.005 else Loc.f("%d %%", roundi(d * 100.0)), 1.0 - d, _health(d))
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if d >= 0.005: bar.add_child(Kit.label(effect[p[0]], 17, Kit.DIM))
		h.add_child(bar)
		var cost := Career.part_cost(c, p[0])
		if cost > 0:
			var q := Kit.guarded(Career.fmt(cost), "" if Career.money() >= cost else Career.fmt(cost), func() -> void:
				Career.repair(uid, p[0])
				m._rebuild(), 23, false)
			q.custom_minimum_size.x = 170
			q.alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(q)
		b.add_child(h)
	var tot := Career.repair_cost(c)
	if tot > 0: v.add_child(Kit.guarded(Loc.f("Reparar todo · %s", Career.fmt(tot)), "" if Career.money() >= tot else Loc.f("Repararlo todo cuesta %s", Career.fmt(tot)), func() -> void:
		Career.repair(uid)
		m._rebuild()))


## Mejoras mecánicas: cada nivel cambia la ficha con la que corre el coche
func _upgrades(v: VBoxContainer, c: Dictionary, _s: VehicleSpec) -> void:
	var uid := int(c.uid)
	var now := Career.spec_of(c)
	var i0 := Perf.index(now, m.track_ref)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	v.add_child(top)
	top.add_child(Kit.badge(i0, 24))
	var info := Kit.label(Loc.f("%d CV  ·  %d Nm  ·  %d kg", [roundi(now.peak_power().x), roundi(now.peak_torque().x), roundi(now.weight())]), 23, Kit.TXT, "Bold")
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(info)
	var bench := Kit.button("Banco de potencia", m.go.bind(m.drag.page_dyno.bind(uid)), 21)
	bench.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench.alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(bench)
	var b: VBoxContainer = m._scroll(v)
	var pend := []
	for u in VehicleSpec.load_id(c.id).upgrades():
		var k: String = u[0]
		var ls: Array = u[2]
		var lv := Career.upgrade_level(c, k)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Kit.box(Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 12))
		b.add_child(p)
		var h := HBoxContainer.new()
		p.add_child(h)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 2)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		var hh := HBoxContainer.new()
		a.add_child(hh)
		hh.add_child(Kit.label(u[1], 25, Kit.TXT, "Bold"))
		for i in ls.size():
			var dot := ColorRect.new()
			dot.custom_minimum_size = Vector2(22, 8)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dot.color = Kit.ACC if i < lv else Color(1, 1, 1, 0.16)
			hh.add_child(dot)
		a.add_child(Kit.flow(Kit.label((Loc.f("Montado: %s", ls[lv - 1][0])) if lv > 0 else String(u[3]), 18, Kit.DIM)))
		var gain := Kit.label(" ", 18, Kit.OK)
		if lv < ls.size():
			a.add_child(gain)
			pend.append([gain, k, lv + 1])
		var bb := VBoxContainer.new()
		bb.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(bb)
		if lv < ls.size():
			var cost := Career.upgrade_price(c, k)
			bb.add_child(Kit.guarded(Loc.f("%s\n%s", [ls[lv][0], Career.fmt(cost)]), "" if Career.money() >= cost else Loc.f("%s\n%s", [ls[lv][0], Career.fmt(cost)]), func() -> void:
				Career.set_upgrade(uid, k, lv + 1)
				m._rebuild(), 20, true))
		if lv > 0: bb.add_child(Kit.button("Quitar", func() -> void:
			Career.set_upgrade(uid, k, lv - 1)
			m._rebuild(), 18))
		for q in bb.get_children():
			q.custom_minimum_size.x = 240
			q.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fill_gain(pend, c, i0)


## Lo que ganaría el índice con cada mejora, calculado con el coche tal y como está
func _fill_gain(pend: Array, c: Dictionary, i0: int) -> void:
	for q in pend:
		await m.get_tree().process_frame
		if not is_instance_valid(q[0]) or not q[0].is_inside_tree(): return
		var t := Career.tune_of(c)
		var up: Dictionary = t.get("up", {}).duplicate()
		up[q[1]] = q[2]
		t.up = up
		var d := Perf.index(Perf.tuned(c.id, t), m.track_ref) - i0
		q[0].text = Loc.f("Índice %s%d", ["+" if d >= 0 else "", d]) if d != 0 else {"brakes": "Aguanta más frenadas seguidas", "gear": "Cambios más rápidos"}.get(q[1], "Más estable al acelerar")


func _tyres(v: VBoxContainer, c: Dictionary, s: VehicleSpec) -> void:
	var b: VBoxContainer = m._scroll(v)
	var uid := int(c.uid)
	var pend := []
	var all := s.tyres().duplicate()
	if RallyKit.has_kit(c): all.merge(VehicleSpec.RALLY_TYRES)
	for k: String in all:
		var t: Array = all[k]
		var rally := VehicleSpec.RALLY_TYRES.has(k)
		var own: bool = c.sets.has(k)
		var on: bool = c.compound == k
		var w := Career.wear_of(c, k)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACC, 0.18) if on else Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 12))
		b.add_child(p)
		var h := HBoxContainer.new()
		p.add_child(h)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 2)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		var hh := HBoxContainer.new()
		a.add_child(hh)
		hh.add_child(Kit.label(k, 25, Kit.TXT, "Bold"))
		var slot := HBoxContainer.new()
		hh.add_child(slot)
		pend.append([slot, k])
		if k == "Invierno": a.add_child(Kit.label(Loc.f("Nieve %d  ·  los demás de calle, %d a %d", [roundi(VehicleSpec.LOOSE[k][2] * 65.0), roundi(VehicleSpec.LOOSE["Altas prestaciones"][2] * 65.0), roundi(VehicleSpec.LOOSE["Todoterreno"][2] * 65.0)]), 18, Season.COLOR[Season.WINTER]))
		if rally: a.add_child(Kit.label(Loc.f("Tierra %d  ·  Barro %d  ·  Nieve %d", [roundi(VehicleSpec.LOOSE[k][0] * 65.0), roundi(VehicleSpec.LOOSE[k][1] * 65.0), roundi(VehicleSpec.LOOSE[k][2] * 65.0)]), 18, Kit.TXT))
		a.add_child(Kit.label(Loc.f("%s %d  ·  Mojado %d  ·  %s", ["Asfalto" if rally else "Seco", roundi(t[1] * 65.0), roundi(t[1] * t[6] * 65.0), "se gastan poco" if t[5] < 0.95 else ("se gastan rápido" if t[5] > 1.3 else "desgaste normal")]), 18, Kit.DIM))
		if own: a.add_child(Kit.label(("Montados · " if on else "En el almacén · ") + ("nuevos" if w < 0.005 else Loc.f("%d %% gastados", roundi(w * 100.0))), 18, _health(w * 0.7)))
		var bb := VBoxContainer.new()
		bb.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(bb)
		if own and not on: bb.add_child(Kit.button("Montar", func() -> void:
			Career.fit_tyres(uid, k)
			m._rebuild(), 22, true))
		if not own or w > 0.02:
			var cost := Career.tyre_price(s, k)
			var q := Kit.guarded(("Nuevos · " if own else "") + Career.fmt(cost), "" if Career.money() >= cost else Career.fmt(cost), func() -> void:
				Career.buy_tyres(uid, k)
				m._rebuild(), 22, false)
			bb.add_child(q)
		for q in bb.get_children():
			q.custom_minimum_size.x = 210
			q.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fill_index(pend, c)


## Calcula el índice con cada compuesto, uno por fotograma para que el menú no se pare
func _fill_index(pend: Array, c: Dictionary) -> void:
	var t := Career.tune_of(c)
	for q in pend:
		await m.get_tree().process_frame
		if not is_instance_valid(q[0]) or not q[0].is_inside_tree(): return
		t.compound = q[1]
		q[0].add_child(Kit.badge(Perf.index(Perf.tuned(c.id, t), m.track_ref), 17))


## Preparación de rally: si el coche sirve, qué se le puede montar y cómo queda
func _rally(v: VBoxContainer, c: Dictionary, s: VehicleSpec) -> void:
	var b: VBoxContainer = m._scroll(v)
	var uid := int(c.uid)
	var no := RallyKit.why_not(s)
	if no != "":
		b.add_child(Kit.label("Este coche no sirve para rally", 28, Kit.TXT, "Bold"))
		b.add_child(Kit.flow(Kit.label(no + ".", 23, Kit.DIM)))
		b.add_child(Kit.flow(Kit.label(Loc.f("Sirven %d de los %d coches del catálogo: compactos, berlinas, familiares, clásicos, deportivos con altura suficiente y, claro, los de rally.", [RallyKit.eligible().size(), VehicleSpec.list_ids().size()]), 21, Kit.DIM)))
		return
	var kit := RallyKit.has_kit(c)
	if kit:
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 14)
		b.add_child(top)
		var info := Kit.label("Calculando…", 24, Kit.TXT, "Bold")
		top.add_child(info)
		_fill_rally(info, c)
		b.add_child(Kit.row("Llevarlo también fuera del rally", Kit.toggle(bool(c.rally.get("on", false)), func(x: bool) -> void:
			c.rally.on = x
			SaveGame.save_game()
			m._rebuild()), "En los tramos se monta siempre solo. Con esto lo llevas además en circuitos y por la calle."))
	else: b.add_child(Kit.flow(Kit.label("Empieza por la jaula: sin ella no te dejan tomar la salida. Después puedes montar todo lo demás.", 22, Kit.DIM)))
	for q in RallyKit.PARTS:
		var k: String = q[0]
		var opts: Array = q[2]
		var on := RallyKit.fitted(c, k)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACC, 0.14) if on > 0 else Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 12))
		b.add_child(p)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 6)
		p.add_child(a)
		a.add_child(Kit.label(q[1], 25, Kit.TXT, "Bold"))
		for i in opts.size():
			var o: Array = opts[i]
			var h := HBoxContainer.new()
			a.add_child(h)
			var t := VBoxContainer.new()
			t.add_theme_constant_override("separation", 0)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(t)
			t.add_child(Kit.label(o[0] + Loc.t("  ·  montado" if on == i + 1 else ""), 21, Kit.OK if on == i + 1 else Kit.TXT, "Bold"))
			t.add_child(Kit.flow(Kit.label(o[3], 18, Kit.DIM)))
			var cost := RallyKit.price(s, k, i + 1)
			var own := RallyKit.owned(c, k, i + 1)
			var x: Button
			if on == i + 1: x = Kit.button("Quitar", func() -> void:
				RallyKit.fit(uid, k, 0)
				m._rebuild(), 20)
			else: x = Kit.guarded("Montar" if own or cost == 0 else Career.fmt(cost), "Antes, la jaula" if k != "kit" and not kit else "" if own or Career.money() >= cost else Career.fmt(cost), func() -> void:
				RallyKit.fit(uid, k, i + 1)
				m._rebuild(), 20, not own)
			x.custom_minimum_size.x = 190
			x.alignment = HORIZONTAL_ALIGNMENT_CENTER
			x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(x)
		if k == "flaps" and on > 0: Kit.palette(a, int(c.rally.get("flapc", 1)), func(i: int) -> void:
			c.rally.flapc = i
			SaveGame.save_game()
			m.show3d.show_car(c.id, Look.of_car(c, true)))
	m.show3d.show_car(c.id, Look.of_car(c, true))
	if kit: b.add_child(Kit.flow(Kit.label("Los neumáticos de rally están en «Ruedas». Color, vinilos y dorsal, en «Personalizar».", 20, Kit.DIM)))


func _fill_rally(l: Label, c: Dictionary) -> void:
	await m.get_tree().process_frame
	await m.get_tree().process_frame
	if not is_instance_valid(l) or not l.is_inside_tree(): return
	var i := RallyKit.index(c.id, Career.tune_of(c, true))
	var sp := VehicleSpec.load_id(c.id)
	sp.apply_tune(Career.tune_of(c, true))
	l.text = Loc.f("Clase %s  ·  índice de rally %d  ·  %d CV  ·  %d kg", [RallyKit.group_of(i), i, roundi(sp.peak_power().x), roundi(sp.mass)])


func _setup(v: VBoxContainer, c: Dictionary, s: VehicleSpec) -> void:
	var uid := int(c.uid)
	var cur := int(c.setup)
	var h := HBoxContainer.new()
	v.add_child(h)
	for i in 4:
		var b := Kit.button("De serie" if i == 0 else Loc.f("Reglaje %d", i), func() -> void:
			Career.set_setup(uid, i - 1)
			m._rebuild(), 21, i - 1 == cur)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(b)
	var b: VBoxContainer = m._scroll(v)
	if cur < 0:
		b.add_child(Kit.flow(Kit.label("Sale con los reglajes de fábrica. Elige uno de los tres huecos para guardar los tuyos: se quedan con él.", 23, Kit.DIM)))
	else:
		var st: Dictionary = c.setups[cur]
		for q in s.setups():
			var u: String = " " + q[5] if q[5] != "" else ""
			b.add_child(Kit.row(q[1], Kit.slider(float(st.get(q[0], 0)), q[2], q[3], q[4], func(x: float) -> String: return "%s%d%s" % ["+" if x > 0.0 else "", int(x), u], func(x: float) -> void:
				if int(x) == 0: st.erase(q[0])
				else: st[q[0]] = int(x)
				m.save_soon(), 210), q[6]))
		b.add_child(Kit.button("Poner todo a cero", func() -> void:
			st.clear()
			SaveGame.save_game()
			m._rebuild(), 23))
	v.add_child(Kit.button("Probarlo en contrarreloj", func() -> void:
		Career.select(uid)
		var cfg := Game.default_config()
		cfg.mode = RaceSession.Mode.TIME_TRIAL
		m.start(cfg), 25, true))


# --- Venta ---------------------------------------------------------------------------------------------
func page_sell(uid: int) -> void:
	var c := Career.car(uid)
	var s := DealerPages.spec(c.id)
	m.show3d.show_car(c.id, Look.of_car(c))
	var v: VBoxContainer = m._panel(560, "Vender", s.display_name(), true)
	m._fact(v, "Precio de catálogo", Career.fmt(s.price))
	m._fact(v, "Kilómetros", Loc.f("%.0f km", float(c.km)))
	var r := Career.repair_cost(c)
	if r > 0: m._fact(v, "Daños sin reparar", "-" + Career.fmt(r), Kit.BAD)
	m._fact(v, "Te dan", Career.fmt(Career.sell_value(c)), Kit.OK)
	v.add_child(Kit.flow(Kit.label("Se van con él sus neumáticos y sus reglajes. Tus récords se conservan.", 21, Kit.DIM)))
	m._gap(v)
	v.add_child(Kit.guarded(Loc.f("Vender por %s", Career.fmt(Career.sell_value(c))), Career.cannot_sell(c), func() -> void:
		Career.sell(uid)
		sel = 0
		m.stack = [m.page_home, page_garage]
		m._rebuild()))
	v.add_child(Kit.button("Venderlo a otro jugador", m.market.offer.bind(uid), 25))
	v.add_child(Kit.button("Volver", m.back))
