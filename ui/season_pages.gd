class_name SeasonPages
extends RefCounted
## La estación de la semana y sus seis retos: qué piden, con qué coche, dónde son y qué se lleva quien los acaba.
const W := 660.0
var m: Control


func _init(main: Control) -> void:
	m = main


func _in_world() -> bool: return m.game is Roam


## «Retos de la semana · 2 de 6», para los botones que llevan aquí
static func label() -> String: return Loc.f("Retos de la semana  ·  %d de %d", [Weekly.count(), Weekly.COUNT])


func _panel(title: String, sub: String) -> VBoxContainer:
	if _in_world(): m._dim()
	return m._panel(minf(W, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), title, sub)


func page_week() -> void:
	var s := Season.of_week(Season.week())
	var v := _panel("Retos de la semana", Loc.f("%s  ·  %s  ·  %d de %d", [Season.NAMES[s], Loc.low(Season.left_text()), Weekly.count(), Weekly.COUNT]))
	if m.show3d: m.show3d.show_car(Weekly.prize(), Weekly.prize_look())
	var c: VBoxContainer = m._scroll(v)
	for e in Weekly.events(): c.add_child(_row(e))
	var st := Weekly.state()
	m._gap(c)
	m._fact(c, "Con cuatro retos", "Cobrado" if st.four else Career.fmt(Weekly.FOUR), Kit.OK if st.four else Kit.TXT)
	m._fact(c, "Con los seis", "¡En tu garaje!" if st.six else Loc.f("%s de %s", [VehicleSpec.peek(Weekly.prize()).display_name(), Loc.low(Season.NAMES[s])]), Kit.OK if st.six else Season.COLOR[s])
	c.add_child(Kit.flow(Kit.label("Los retos cambian cada lunes, igual para todos. Se hacen en solitario, con un coche tuyo y en la estación de la semana.", 19, Kit.DIM)))
	v.add_child(Kit.button("Volver", m.back))


func _row(e: Dictionary) -> Control:
	var ok := Weekly.done(e.i)
	var b := Kit.list_button(false, m.go.bind(page_event.bind(int(e.i))))
	var a := VBoxContainer.new()
	a.add_theme_constant_override("separation", 0)
	a.alignment = BoxContainer.ALIGNMENT_CENTER
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b[1].add_child(a)
	a.add_child(CircuitPages._fit(Kit.label(e.name, 25, Kit.DIM if ok else Kit.TXT, "Bold")))
	a.add_child(CircuitPages._fit(Kit.label(Loc.t(Goals.KIND.get(e.kind, "Mundo abierto")) + (Loc.t("  ·  coche ") + Loc.t(e.ask) if e.ask != "" else ""), 19, Kit.DIM)))
	b[1].add_child(Kit.label("Hecho" if ok else _progress(e) if float(e.n) > 1.0 and float(Weekly.state().have[e.i]) > 0.0 else Career.fmt(int(e.pay)), 24, Kit.OK if ok else Kit.TXT, "Bold"))
	CircuitPages._mute(b[1])
	return b[0]


static func _progress(e: Dictionary) -> String:
	var h := float(Weekly.state().have[e.i])
	return Loc.f("%.1f / %d km", [h, int(e.n)]) if e.kind == "km" else Loc.f("%d / %d", [int(h), int(e.n)])


func page_event(i: int) -> void:
	var e: Dictionary = Weekly.events()[i]
	var s := Season.of_week(Season.week())
	var v := _panel(e.name, Loc.f("Reto de la semana  ·  %s", Goals.KIND.get(e.kind, "Mundo abierto")))
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label(e.text + ".", 25, Kit.TXT, "Bold")))
	m._fact(c, "Coche", Loc.f("Uno %s", e.ask) if e.ask != "" else "Cualquiera de los tuyos")
	if e.kind in ["radar", "zone", "drift", "route", "race"]:
		var b := Goals.best(e.kind, e.name)
		m._fact(c, "Tu mejor marca", Goals.show_value(e.kind, b) if b > 0.0 else "Sin marca", Kit.BEST if b > 0.0 else Kit.DIM)
	elif float(e.n) > 1.0: m._fact(c, "Llevas", _progress(e))
	m._fact(c, "Premio", "Cobrado" if Weekly.done(i) else Loc.f("%s  ·  %d XP", [Career.fmt(int(e.pay)), Weekly.XP]), Kit.OK)
	var h := HBoxContainer.new()
	v.add_child(h)
	var back := Kit.button("Volver", m.back, 27)
	back.custom_minimum_size.x = 160
	h.add_child(back)
	if _in_world(): _here(c, h, e, s)
	else: _from_menu(c, h, e, s)


## Con la partida en marcha: si vale el coche que llevas y cómo llegar
func _here(c: Container, h: Container, e: Dictionary, s: int) -> void:
	var g: Roam = m.game
	var no := "En una sala no cuentan los retos de la semana" if g.online else "Con un coche prestado no cuentan" if g.cfg.trial else "Solo cuentan en la estación de la semana" if int(g.cfg.season) != s else ""
	if no == "" and not Weekly.fits(e.need, g.player.spec): no = Loc.f("Tu %s no vale: hace falta uno %s", [g.player.spec.model, e.ask])
	c.add_child(Kit.flow(Kit.label(no + "." if no != "" else Loc.f("Tu %s vale para este reto.", g.player.spec.model), 22, Kit.BAD if no != "" else Kit.OK)))
	var at := spot(e)
	if at.is_empty(): return
	var a := Kit.button("Guiarme", func() -> void:
		g.set_dest(at[0])
		m.resume(), 27)
	var t := Kit.guarded("Viajar", g.engaged(), func() -> void: m.roam_travel(at[1], int(at[2])), 27, true)
	for b in [a, t]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)


## Desde el menú: elegir un coche que valga y salir
func _from_menu(c: Container, h: Container, e: Dictionary, _s: int) -> void:
	var car := Career.current()
	if m.show3d: m.show3d.show_current()
	if e.ask != "":
		var l := Career.garage().filter(func(q: Dictionary) -> bool: return Weekly.fits(e.need, Career.spec_of(q)))
		c.add_child(Kit.label("Tus coches que valen", 21, Kit.DIM, "Bold"))
		for q in l:
			var on: bool = int(q.uid) == int(SaveGame.data.current)
			var b := Kit.list_button(on, func() -> void:
				Career.select(int(q.uid))
				m._rebuild(), 62.0)
			b[1].add_child(Kit.badge(Market.index(q), 18))
			var n := CircuitPages._fit(Kit.label(Market.name_of(q), 23, Kit.TXT, "Bold"))
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b[1].add_child(n)
			b[1].add_child(Kit.label("En uso" if on else "Usar", 21, Kit.OK if on else Kit.ACC))
			CircuitPages._mute(b[1])
			c.add_child(b[0])
		if l.is_empty():
			var id := cheapest(e.need)
			c.add_child(Kit.flow(Kit.label(Loc.f("No tienes ninguno. El más barato del concesionario es el %s, por %s.", [VehicleSpec.peek(id).display_name(), Career.fmt(VehicleSpec.peek(id).price)]), 22, Kit.DIM)))
			c.add_child(Kit.button("Ver ese coche", m.go.bind(m.dealer.page_car.bind(id)), 24))
	var no := "Necesitas un coche" if car.is_empty() else "Elige un coche que valga" if not Weekly.fits(e.need, Career.spec_of(car)) else ""
	var go := Kit.guarded("Salir a por él" if e.kind in ["job", "meet", "km"] else "Ir allí", no, func() -> void: _drive(e), 29, true)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.set_meta("starts", true)
	h.add_child(go)


static func cheapest(need: Dictionary) -> String:
	var best := ""
	for id in VehicleSpec.list_ids():
		var s := VehicleSpec.peek(id)
		if Weekly.fits(need, s) and (best == "" or s.price < VehicleSpec.peek(best).price): best = id
	return best


func _drive(e: Dictionary) -> void:
	Settings.data.free_season = 0
	Settings.save_settings()
	var at := spot(e)
	var cfg: Dictionary = m.roam.config()
	if not at.is_empty(): cfg.at = at[1]
	m.start(cfg)


## [sitio en el mapa, desde dónde salir para llegar lanzado, número de la ruta o -1]. Vacío si no es en un sitio concreto.
func spot(e: Dictionary) -> Array:
	var n: RoadNet = m.roam.net()
	match String(e.kind):
		"radar":
			for r in n.meta.radars: if r.name == e.name:
				var g := n.edges[int(r.edge)]
				return [g.point(float(r.f) * g.length), _on(g, float(r.f) * g.length - 500.0), -1]
		"zone", "drift":
			for r in n.meta.zones + n.meta.drifts: if r.name == e.name:
				if int(r.edge) < 0:
					var p := Vector3((r.rect[0] + r.rect[1]) * 0.5, 24.0, (r.rect[2] + r.rect[3]) * 0.5)
					return [p, Transform3D(Basis(), p), -1]
				var g := n.edges[int(r.edge)]
				return [g.point(float(r.f0) * g.length), _on(g, float(r.f0) * g.length - 120.0), -1]
		"route":
			for i in n.meta.routes.size(): if n.meta.routes[i].name == e.name:
				var t := n.via_trace(n.meta.routes[i].via)
				var d := (t[2] - t[0]).normalized()
				return [n.via_point(n.meta.routes[i].via[0]), Transform3D(Basis.looking_at(d), t[0] + d.cross(Vector3.UP) * 2.2), i]
		"race":
			for r in StreetData.index(): if r.name == e.name:
				var p := Vector3(r.pos[0], r.pos[1], r.pos[2])
				var h := n.locate(p, 80.0)
				return [p, _on(h[0], float(h[1]) - 45.0) if not h.is_empty() else Transform3D(Basis(), p), -1]
	return []


static func _on(e: RoadNet.Edge, s: float) -> Transform3D:
	s = clampf(s, minf(e.ia + 8.0, e.length * 0.5), maxf(e.length - e.ib - 8.0, e.length * 0.5))
	return Transform3D(Basis.looking_at(e.dir(s)), RoadNet.level(e, e.side(s, float(e.lanes[0]) if not e.lanes.is_empty() else 0.0)))
