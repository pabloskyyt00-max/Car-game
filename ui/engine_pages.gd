class_name EnginePages
extends RefCounted
## Cambio de motor en el taller: qué cabe en cada coche, qué gana y qué pierde, y el almacén de los que has ido sacando.
var m: Control
var fam := 0
var in_car := false          ## en la página de un motor: verlo dentro del coche o en el soporte
var _wait := false
var _n := 0                   ## cambia con cada página, para dejar a medias lo que ya no se ve


func _init(main: Control) -> void:
	m = main


static func cm(v: float) -> int: return roundi(v * 100.0)


# --- Pestaña del taller ----------------------------------------------------------------------------------------------------------
func tab(v: VBoxContainer, c: Dictionary, _s: VehicleSpec) -> void:
	_n += 1
	var uid := int(c.uid)
	var why := Engines.closed(c.id)
	var now := Engines.mounted(c)
	var sp := Career.spec_of(c)
	show_in_car(c, now)
	var b: VBoxContainer = m._scroll(v)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 14))
	b.add_child(p)
	var a := VBoxContainer.new()
	a.add_theme_constant_override("separation", 4)
	p.add_child(a)
	a.add_child(Kit.flow(Kit.label(Engines.name_of(now) if now != "" else "Motor de serie", 27, Kit.TXT, "Bold")))
	a.add_child(Kit.flow(Kit.label(Loc.f("%s  ·  %d CV  ·  %d Nm  ·  %d kg el coche", [sp.tech.engine, roundi(sp.peak_power().x), roundi(sp.peak_torque().x), roundi(sp.mass)]), 21, Kit.DIM)))
	if why != "":
		b.add_child(Kit.flow(Kit.label(why + ".", 23, Kit.DIM)))
		return
	var bay := Engines.bay(c.id)
	a.add_child(Kit.flow(Kit.label(Loc.f("Hueco: %d × %d × %d cm. %s." if Kit.big() else "Hueco: %d cm de largo, %d de ancho y %d de alto. %s.", [cm(bay.bay[0]), cm(bay.bay[1]), cm(bay.bay[2]), Engines.PLACE[bay.at]]), 21, Kit.TXT)))
	if now != "": b.add_child(Kit.guarded(Loc.f("Volver a poner el de serie  ·  %s", Career.fmt(Engines.cost(c, ""))), Engines.cannot_fit(c, ""), func() -> void: _mount(uid, "", -1), 24, false))
	var st := Engines.store()
	if st.size():
		b.add_child(Kit.label(Loc.f("EN TU ALMACÉN  ·  %d de %d", [st.size(), Engines.STORE]), 20, Kit.ACC, "Bold"))
		for i in st.size(): _stored(b, c, i)
	b.add_child(Kit.row("Motores a la venta", Kit.option(Engines.FAMILIES.map(func(q: Array) -> String: return q[1]), fam, func(i: int) -> void:
		fam = i
		m._rebuild(), 300)))
	var l := Engines.ids().filter(func(e: String) -> bool: return Engines.fits(c.id, e) if fam == 0 else Engines.of(e).kind in Engines.FAMILIES[fam][2])
	l.sort_custom(func(x: String, y: String) -> bool: return Engines.of(x).price < Engines.of(y).price)
	for e: String in l: _row(b, c, e, e == now)
	if l.is_empty(): b.add_child(Kit.flow(Kit.label("Ninguno.", 22, Kit.DIM)))


## Una línea del catálogo: qué es, si cabe y cuánto vale
func _row(b: VBoxContainer, c: Dictionary, e: String, now: bool) -> void:
	var d := Engines.of(e)
	var why := Engines.why_not(c.id, e)
	var lack := Engines.lack(c.id, e)
	var w := Engines.work(c.id, e)
	var lb := Kit.list_button(now, func() -> void:
		in_car = false
		m.go(page_engine.bind(int(c.uid), e, -1)), 112.0 if Kit.big() else 92.0)
	lb[0].set_meta("engine", e)
	_two(lb[1], Engines.name_of(e), Loc.f("%s  ·  %d CV  ·  %d kg", [d.tech, Engines.power(e), int(d.kg)]))
	var r := VBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", 2)
	var state := "Lo lleva puesto" if now else (("No cabe" if Kit.big() and lack != "" else _short(lack)) if why != "" else ("Cabe con obra" if w > 0 else "Cabe"))
	for q in [[Career.fmt(int(d.price)), 22, Kit.TXT], [state, 18, Kit.ACC if now else (Color(1.0, 0.62, 0.45) if why != "" else (Color(1.0, 0.82, 0.35) if w > 0 else Kit.OK))]]:
		var t := Kit.label(q[0], q[1], q[2], "Bold")
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(t)
	lb[1].add_child(r)
	b.add_child(lb[0])


static func _short(lack: String) -> String:
	return Loc.f("Faltan %s", lack) if lack != "" else "Muy poco motor"


func _two(h: HBoxContainer, a: String, b: String) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for q in [[a, 24, Kit.TXT, "Bold"], [b, 18, Kit.DIM, "Medium"]]:
		var t := Kit.label(q[0], q[1], q[2], q[3])
		t.clip_text = true
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(t)
	h.add_child(v)


func _stored(b: VBoxContainer, c: Dictionary, i: int) -> void:
	var q: Dictionary = Engines.store()[i]
	var d := Engines.of(q.id)
	var n := 0
	for k in q.get("up", {}): n += int(q.up[k])
	var dm := roundi(100.0 * float(q.get("dmg", 0.0)))
	var h := HBoxContainer.new()
	h.custom_minimum_size.y = 84 if Kit.big() else 66
	b.add_child(h)
	_two(h, Engines.name_of(q.id), Loc.f("%s  ·  %s%s", [d.tech, Loc.f("%d %% de daños", dm) if dm > 0 else "en buen estado", Loc.f("  ·  %s", ("1 mejora" if n == 1 else Loc.f("%d mejoras", n))) if n else ""]))
	var why := Engines.why_not(c.id, q.id)
	var go := Kit.guarded("Montar", "No cabe" if why != "" else "", func() -> void:
		in_car = false
		m.go(page_engine.bind(int(c.uid), q.id, i)), 21, false)
	var sell := Kit.button(Loc.f("Vender  ·  %s", Career.fmt(Engines.used_price(q))), m.go.bind(page_sell.bind(i)), 21)
	for x in [go, sell]:
		x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(x)


# --- Un motor -----------------------------------------------------------------------------------------------------------------------
## from: puesto en el almacén, o -1 si es nuevo
func page_engine(uid: int, e: String, from := -1) -> void:
	_n += 1
	var c := Career.car(uid)
	var d := Engines.of(e)
	if c.is_empty() or (from >= 0 and (from >= Engines.store().size() or Engines.store()[from].id != e)):      # ya no está ahí
		m.back()
		return
	var why := Engines.why_not(c.id, e)
	var hood := _no_hood(c)
	if in_car and why == "" and hood == "": show_in_car(c, e)
	else: show_alone(e)
	var v: VBoxContainer = m._panel(740, Engines.name_of(e), Loc.f("%s · %d", [d.tech, int(d.year)]), true)
	var b: VBoxContainer = m._scroll(v)
	var h := HBoxContainer.new()
	b.add_child(h)
	h.add_child(Kit.expand(Kit.button("Escucharlo", hear.bind(e), 23)))
	h.add_child(Kit.expand(Kit.guarded("Verlo suelto" if in_car else "Verlo en el coche", "No cabe" if Engines.lack(c.id, e) != "" else ("No se puede montar" if why != "" else ("Sin capó que abrir" if hood != "" else "")), func() -> void:
		in_car = not in_car
		m._rebuild(), 23, false)))
	b.add_child(Kit.flow(Kit.label(d.about, 22)))
	# ¿cabe?
	b.add_child(Kit.label(Loc.f("EN EL HUECO DEL %s", Loc.up(VehicleSpec.peek(c.id).model)), 20, Kit.ACC, "Bold"))
	var bay: Array = Engines.bay(c.id).get("bay", [1, 1, 1])
	var g := Engines.gaps(c.id, e)
	for i in 3:
		var over := -int(g[i])
		var col: Color = Kit.OK if over <= 0 else (Color(1.0, 0.82, 0.35) if over <= cm(Engines.WORK) else Kit.BAD)
		b.add_child(Kit.bar(Loc.cap(String(Engines.DIM[i])), Loc.f("%d cm de %d%s", [cm(d.size[i]), cm(bay[i]), Loc.f("  ·  sobran %d", over) if over > 0 else ""]), float(d.size[i]) / maxf(float(bay[i]), float(d.size[i])), col))
	var w := Engines.work(c.id, e)
	b.add_child(Kit.flow(Kit.label(why + "." if why != "" else (Loc.f("Entra, pero hay que cortar y soldar: %d cm entre todo.", w) if w > 0 else "Entra tal cual."), 21, Kit.BAD.lightened(0.25) if why != "" else (Color(1.0, 0.82, 0.35) if w > 0 else Kit.OK))))
	# lo que cambia
	var was := Career.spec_of(c)
	var t := Career.tune_of(c)
	t.eng = e
	var up: Dictionary = (t.get("up", {}) as Dictionary).duplicate()
	for k in VehicleSpec.IN_ENGINE: up.erase(k)
	var used: Dictionary = Engines.store()[from] if from >= 0 else {}
	up.merge(used.get("up", {}), true)
	t.up = up
	var will := Perf.tuned(c.id, t)
	b.add_child(Kit.label("AHORA  →  CON ESTE", 20, Kit.ACC, "Bold"))
	b.add_child(PowerGraph.new(will, was))
	var a0 := was.peak_power()
	var a1 := will.peak_power()
	for q in [["Potencia", a0.x, a1.x, "%d CV", 1], ["Régimen de potencia máxima", a0.y, a1.y, "%d rpm", 0], ["Par máximo", was.peak_torque().x, will.peak_torque().x, "%d Nm", 1], ["Peso del coche", was.mass, will.mass, "%d kg", -1],
		["Peso en el eje delantero", was.weight_front * 100.0, will.weight_front * 100.0, "%d %%", 0], ["Marchas", was.ratios.size(), will.ratios.size(), "%d", 0]]: _change(b, q)
	var pend := VBoxContainer.new()
	b.add_child(pend)
	_measure(pend, was, will)
	# cuentas
	var k := Engines.cost(c, e, from)
	if why == "": m._fact(v, Loc.f("Mano de obra%s", (" y chapa" if w > 0 else "")), Career.fmt(Engines.labour(c.id, e)))
	var no := Engines.cannot_fit(c, e, from)
	v.add_child(Kit.guarded(Loc.f("%s  ·  %s", ["Montarlo" if from >= 0 else "Comprar y montar", Career.fmt(k)]), _short(Engines.lack(c.id, e)) if Engines.lack(c.id, e) != "" else no, func() -> void: _mount(uid, e, from), 27, true))
	v.add_child(Kit.button("Volver", m.back))


func _change(b: Container, q: Array) -> void:
	var a := Loc.f(q[3], roundi(q[1]))
	var z := Loc.f(q[3], roundi(q[2]))
	var up := signf(float(roundi(q[2]) - roundi(q[1]))) * float(q[4])
	m._fact(b, q[0], a if a == z else Loc.f("%s  →  %s", [a, z]), Kit.TXT if up == 0.0 else (Kit.OK if up > 0.0 else Color(1.0, 0.62, 0.45)))


## Índice, aceleración y velocidad: se calculan un momento después para no parar el menú
func _measure(b: VBoxContainer, was: VehicleSpec, will: VehicleSpec) -> void:
	var n := _n
	for i in 2: await m.get_tree().process_frame
	if n != _n or not is_instance_valid(b): return
	var i0 := Perf.index(was, m.track_ref)
	var i1 := Perf.index(will, m.track_ref)
	await m.get_tree().process_frame
	if n != _n or not is_instance_valid(b): return
	var f0 := Engines.figures(was)
	var f1 := Engines.figures(will)
	var s := func(x: float) -> String: return Loc.f("%.1f s", x) if x > 0.0 else "no llega"
	m._fact(b, "0-100 km/h (calculado)", Loc.f("%s  →  %s", [s.call(f0[0]), s.call(f1[0])]), Kit.OK if f1[0] > 0.0 and (f0[0] == 0.0 or f1[0] < f0[0] - 0.05) else (Kit.TXT if absf(f1[0] - f0[0]) <= 0.05 else Color(1.0, 0.62, 0.45)))
	_change(b, ["Velocidad máxima (calculada)", f0[1], f1[1], "%d km/h", 1])
	_change(b, [Loc.f("Índice en %s", m.track_ref.name), i0, i1, "%d", 1])


func hear(e: String) -> void:
	var d := Engines.of(e)
	var n := _n
	var k := Packs.sound(d.bank)
	if not Packs.has(k):
		m.toast("Trayendo el sonido…")
		if not await Packs.fetch([k], 30.0):
			m.toast("No ha llegado el sonido. Comprueba la conexión.")
			return
	if n != _n: return
	EngineDemo.play(m, d, func() -> bool: return n == _n and m.stack.size() > 0 and m.stack[-1].get_object() == self)


func _mount(uid: int, e: String, from: int) -> void:
	var c := Career.car(uid)
	var why := Engines.cannot_fit(c, e, from)
	if why != "":
		m.toast(why)
		return
	if not Engines.fit(uid, e, from): return
	Kit.sound("ui_ok")
	m.toast("Vuelve a llevar su motor" if e == "" else Loc.f("%s montado: %d CV", [Engines.name_of(e), roundi(Career.spec_of(Career.car(uid)).peak_power().x)]))
	if m.stack[-1].get_method() == "page_engine": m.back()
	else: m._rebuild()


func page_sell(i: int) -> void:
	_n += 1
	if i >= Engines.store().size():
		m.back()
		return
	var q: Dictionary = Engines.store()[i]
	show_alone(q.id)
	var v: VBoxContainer = m._panel(620, "Vender el motor", Engines.name_of(q.id), true)
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label(Engines.of(q.id).about, 22)))
	m._fact(c, "Nuevo costaba", Career.fmt(int(Engines.of(q.id).price)))
	var dm := float(q.get("dmg", 0.0))
	m._fact(c, "Estado", "Perfecto" if dm < 0.005 else Loc.f("%d %% de daños", roundi(dm * 100.0)))
	for k in q.get("up", {}): m._fact(c, VehicleSpec.upgrade(k)[1], VehicleSpec.upgrade(k)[2][int(q.up[k]) - 1][0])
	m._fact(v, "Te dan", Career.fmt(Engines.used_price(q)), Kit.OK)
	v.add_child(Kit.button("Venderlo", func() -> void:
		if Engines.sell(i): m.toast("Motor vendido")
		m.back(), 27, true))
	v.add_child(Kit.button("Volver", m.back))


# --- Lo que se ve ---------------------------------------------------------------------------------------------------------------------
## Por qué este coche no enseña el motor, o nada
func _no_hood(c: Dictionary) -> String:
	if not Packs.has("taller"): return ""
	return HoodKit.cannot(c.id, Look.of_car(c))


## El coche con el capó levantado y ese motor dentro
func show_in_car(c: Dictionary, e: String) -> void:
	var l := Look.of_car(c)
	l.eng = e
	m.show3d.show_car(c.id, l)
	var n := _n
	var need := HoodKit.packs(c.id, l)
	if not need.all(func(q: String) -> bool: return Packs.has(q)) and not await Packs.fetch(need, 40.0): return
	if n != _n or not is_instance_valid(m) or m.show3d == null or HoodKit.cannot(c.id, l) != "": return
	m.show3d.show_hood(Engines.base(c.id, e))


## El motor en su soporte
func show_alone(e: String) -> void:
	var n := _n
	var d := Engines.of(e)
	var need := ["taller", Packs.engine(d.kind)]
	if not need.all(func(q: String) -> bool: return Packs.has(q)):
		m.toast("Trayendo el motor…")
		if not await Packs.fetch(need, 40.0): return
	if n != _n or not is_instance_valid(m) or m.show3d == null: return
	m.show3d.show_engine(e)
