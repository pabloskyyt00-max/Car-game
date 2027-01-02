class_name JobPages
extends RefCounted
## Páginas de los encargos: la tanda de ahora, la ficha de cada uno y el recibo de un traslado.
var m: Control


func _init(main: Control) -> void:
	m = main


func roam() -> Roam: return m.game as Roam


static func tint(kind: String) -> Color:
	return {"carga": Color(1.0, 0.72, 0.30), "viaje": Color(0.45, 0.80, 1.0), "traslado": Color(0.78, 0.60, 1.0), "captura": Color(1.0, 0.38, 0.34)}[kind]


static func place(o: Dictionary) -> String:
	if o.kind == "captura": return Loc.f("Visto en %s", o.from.at)
	return Loc.f("%s → %s", [o.from.at, o.to[-1].at]) + (Loc.f("  (%d paradas)", o.to.size()) if o.to.size() > 1 else "")


## Lo que se lleva hecho: rango y lo que falta para el siguiente
static func standing() -> String:
	var s := Jobs.state()
	var r := Jobs.rank()
	return Loc.f("%s  ·  %d hechos%s", [Jobs.RANK[r], int(s.done), Loc.f("  ·  faltan %d de reputación para «%s»", [int(Jobs.STEP[r + 1]) - int(s.rep), Jobs.RANK[r + 1]]) if r < 4 else ""])


func page_board() -> void:
	var g := roam()
	m._dim()
	var v: VBoxContainer = m._panel(minf(900.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "Encargos", standing())
	if g.jobs.on():
		_running(v)
		v.add_child(Kit.button("Volver", m.back))
		return
	v.add_child(Kit.label(Loc.f("Tanda nueva dentro de %d min", ceili(Jobs.left() / 60.0)), 20, Kit.DIM))
	var c: VBoxContainer = m._scroll(v)
	var p := g.player.global_position
	for o in g.jobs.offers:
		var why := Jobs.cannot(o, g.player.spec)
		var q := Kit.list_button(false, m.go.bind(page_job.bind(o)))
		var h: HBoxContainer = q[1]
		h.add_theme_constant_override("separation", 14)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 0)
		a.alignment = BoxContainer.ALIGNMENT_CENTER
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t := Kit.label(Loc.f("%s  ·  %s", [Jobs.KIND[o.kind], o.name]), 23, tint(o.kind) if why == "" else Kit.DIM, "Bold")
		var s := Kit.label(Loc.f("%s  ·  a %.1f km", [place(o), p.distance_to(o.from.pos) / 1000.0]) if why == "" else why, 18, Kit.DIM)
		for l in [t, s]:
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			a.add_child(l)
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(a)
		var b := Kit.label(Career.fmt(Jobs.pay(o)), 25, Kit.TXT if why == "" else Kit.DIM, "Black")
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(b)
		c.add_child(q[0])
	v.add_child(Kit.button("Volver", m.back))


## El que está en marcha
func _running(v: VBoxContainer) -> void:
	var g := roam()
	var o := g.jobs.job
	v.add_child(Kit.label(Loc.f("En marcha: %s", o.name), 28, tint(o.kind), "Black"))
	v.add_child(Kit.flow(Kit.label(o.text, 21, Kit.DIM)))
	m._fact(v, "Trayecto", place(o))
	m._fact(v, "Paga", Career.fmt(Jobs.pay(o)))
	if g.jobs.phase == JobKeeper.CARRY:
		m._fact(v, "Tiempo", Loc.f("%s de %s", [LapTimer.fmt(g.jobs.t).get_slice(".", 0), LapTimer.fmt(g.jobs.limit).get_slice(".", 0)]))
		m._fact(v, "Viajero" if o.kind == "viaje" else "Estado de la carga" if o.kind == "carga" else "Estado del coche", Loc.f("%d %%", roundi(g.jobs.care)))
	m._gap(v)
	v.add_child(Kit.button("Dejar el encargo", drop, 28))


## Se deja a medias: con la carga ya en el coche, cuesta reputación
func drop() -> void:
	var g := roam()
	m.resume()
	g.jobs.fail("Has dejado el encargo")


func page_job(o: Dictionary, leave := Callable()) -> void:
	var g := roam()
	m._dim()
	var v: VBoxContainer = m._panel(minf(720.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), o.name, Loc.f("%s para %s", [Jobs.KIND[o.kind], o.who]) if o.kind != "captura" else "Aviso de la emisora")
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label(o.text, 23, tint(o.kind), "Bold")))
	if o.kind == "captura":
		m._fact(c, "Visto por última vez", o.from.at)
		m._fact(c, "A", Loc.f("%.1f km de aquí", (g.player.global_position.distance_to(o.from.pos) / 1000.0)))
		c.add_child(Kit.flow(Kit.label("Mientras lo persigues, la policía hace la vista gorda con tu velocidad.", 20, Kit.DIM)))
	else:
		m._fact(c, "Se recoge en", o.from.at)
		for i in o.to.size(): m._fact(c, "Se lleva a" if o.to.size() == 1 else Loc.f("Parada %d", (i + 1)), o.to[i].at)
		m._fact(c, "Trayecto", Loc.f("%.1f km", float(o.km)))
	if o.kind == "carga": m._fact(c, "Peso", Loc.f("%d kg", int(o.cargo.kg)))
	if o.kind == "traslado":
		var sp := VehicleSpec.peek(o.car)
		m._fact(c, "Coche", Loc.f("%s · %d CV · %s", [sp.category, roundi(sp.peak_power().x), VehicleSpec.class_of(sp.index)]))
	m._fact(c, "Paga", Career.fmt(Jobs.pay(o)), Kit.OK)
	m._fact(c, "Propina, si queda perfecto", "+" + Career.fmt(roundi(Jobs.pay(o) * 0.05) * 10))
	var why := Jobs.cannot(o, g.player.spec)
	if why == "": why = g.engaged()
	v.add_child(Kit.guarded("Aceptar", why, take.bind(o), 30))
	v.add_child(Kit.button("Volver", leave if leave.is_valid() else (func() -> void: m.resume()) if m.stack.size() == 1 else m.back))


func take(o: Dictionary) -> void:
	var g := roam()
	if o.kind != "traslado":
		m.resume()
		g.jobs.accept(o)
		return
	# el tuyo se queda en el garaje y sales con el del cliente
	Jobs.take(o)
	var sp := VehicleSpec.peek(o.car)
	var cfg := _same(g)
	cfg.merge({"vehicle": o.car, "look": Look.of(sp.default_paint), "uid": 0, "trial": true, "job": o, "at": Jobs.pose(g.net, o.from)}, true)
	m.trial_from = ""
	m._close_game()
	m.start(cfg)


## La misma partida, con la hora y el tiempo que hace ahora
func _same(g: Roam) -> Dictionary:
	var c := g.cfg.duplicate()
	for k in ["job", "at", "meet", "tune"]: c.erase(k)
	c.hour = g.atmo.hour
	return c


## Recibo de un traslado: a partir de aquí se sigue con el coche propio
func page_done(q: Dictionary) -> void:
	var g := roam()
	var o: Dictionary = q.job
	m._dim()
	var v: VBoxContainer = m._panel(minf(680.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "Coche entregado" if q.ok else "Traslado perdido", o.name)
	var c: VBoxContainer = m._scroll(v)
	if q.ok:
		c.add_child(Kit.label("★".repeat(int(q.stars)) + "☆".repeat(5 - int(q.stars)), 44, Kit.BEST, "Black"))
		m._fact(c, "Estado del coche", Loc.f("%d %%", roundi(q.care)), Kit.OK if q.care > 90.0 else Kit.BAD if q.care < 55.0 else Kit.TXT)
		m._fact(c, "Tiempo", Loc.f("%s de %s", [LapTimer.fmt(q.t).get_slice(".", 0), LapTimer.fmt(q.limit).get_slice(".", 0)]))
		m._fact(c, "Paga", "+" + Career.fmt(int(q.pay)), Kit.OK)
		if int(q.tip) > 0: m._fact(c, "Propina", "+" + Career.fmt(int(q.tip)), Kit.OK)
		if int(q.pay) < int(q.base): c.add_child(Kit.flow(Kit.label("Te han descontado los golpes y el retraso.", 20, Kit.DIM)))
	else: c.add_child(Kit.flow(Kit.label(Loc.f("%s. No has cobrado nada.", q.why), 23, Kit.BAD)))
	m._fact(c, "Rango", Jobs.RANK[int(q.rank)])
	var mine := Career.current()
	v.add_child(Kit.guarded("Seguir con mi coche", "No tienes ningún coche" if mine.is_empty() else "", func() -> void:
		var cfg := _same(g)
		cfg.merge({"vehicle": mine.id, "look": Look.of_car(mine), "uid": int(mine.uid), "trial": false, "start": -1}, true)
		m._close_game()
		m.start(cfg), 30))
	v.add_child(Kit.button("Salir al menú", m.quit_to_menu))
