class_name PracticePages
extends RefCounted
## Entrenamiento: cualquier coche del juego, en cualquier circuito o tramo, sin dinero, experiencia ni desgaste.
const WHY := "Aquí no se gana ni se pierde nada: ni dinero, ni experiencia, ni récords. Y tu vehículo vuelve al garaje tal como estaba."
var m: Control
var o := {"pick": "", "stage": "", "rivals": 0, "level": 1, "weather": 0, "hour": 12.0, "speed": 0.0, "tyre": ""}
var place := 0                  ## 0 circuito, 1 tramo de rally
var track := "cortijo"          ## tramo elegido, sin el sentido
var back_way := false
var _get := Callable()          ## la página de elegir coche la usan también las salas
var _set := Callable()
var _rally := false


func _init(main: Control) -> void:
	m = main


func _stage() -> String: return track + ("_r" if back_way else "") if place == 1 else ""


func page_practice() -> void:
	var rw := 640.0 if m.size.x > 1560.0 else 540.0
	var v: VBoxContainer = m._panel(minf(840.0, m.size.x - rw - 3.0 * m.margin() - 2.0 * m._safe()), "Entrenamiento", "Rueda lo que quieras, con el coche o la moto que quieras.")
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.row("Dónde", Kit.option(["Circuito", "Tramo de rally"], place, func(i: int) -> void:
		place = i
		o.tyre = ""
		m._rebuild(), 300)))
	if place == 0: _track_rows(c)
	else: stage_rows(c, track, back_way, func(t: String, b: bool) -> void:
		track = t
		back_way = b
		m._rebuild())
	var snow := place == 1 and String(StageData.info(track).surface) == "nieve"
	c.add_child(Kit.row("Meteorología", Kit.option(range(5).map(func(i: int) -> String: return Rally.SNOW_W[i]) if snow else Atmosphere.W_NAMES, mini(int(o.weather), 4) if snow else int(o.weather), func(i: int) -> void: o.weather = i, 300)))
	c.add_child(Kit.row("Hora", Kit.slider(float(o.hour), 0, 23.75, 0.25, Kit.hhmm, func(x: float) -> void: o.hour = x, 240)))
	var speeds := [0.0, 10.0 / 3600.0, 60.0 / 3600.0]
	c.add_child(Kit.row("Paso del tiempo", Kit.option(["Detenido", "10 veces más rápido", "60 veces más rápido"], maxi(0, speeds.find(o.speed)), func(i: int) -> void: o.speed = speeds[i], 300)))
	var r := Practice.ride(o.pick, _stage())
	var sp := VehicleSpec.peek(r.vehicle)
	var ty: Array = (VehicleSpec.RALLY_TYRES if place == 1 else sp.tyres()).keys()
	if not o.tyre in ty: o.tyre = ""      # se ha pasado de coche a moto, o al revés
	c.add_child(Kit.row("Neumáticos", Kit.option([("Los de la moto" if sp.bike else "Los del coche") if place == 0 else "Los que pide el tramo"] + ty, ty.find(o.tyre) + 1, func(i: int) -> void: o.tyre = "" if i == 0 else ty[i - 1], 300), "Prueba cualquiera, los tengas o no."))
	v.add_child(Kit.button("Volver", m.back))
	var p: VBoxContainer = m._panel(rw, sp.display_name(), "", true)
	var h := HBoxContainer.new()
	p.add_child(h)
	h.add_child(Kit.badge(sp.index, 24))
	var ch := Kit.button("Cambiar de coche" if place == 1 else "Cambiar de coche o moto", m.go.bind(pick_page(func() -> String: return o.pick, func(id: String) -> void: o.pick = id, place == 1)), 21)
	ch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch.alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(ch)
	p.add_child(Kit.label(whose(r, place == 1), 20, Kit.DIM))
	if place == 0:
		var mv := MapView.new()
		mv.data = m.track_info
		mv.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(mv)
	else:
		var mp := StageMap.new(StageData.info(_stage()))
		mp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		p.add_child(mp)
	p.add_child(Kit.flow(Kit.label(WHY, 20, Kit.DIM)))
	var b := Kit.button("Salir a entrenar", func() -> void:
		o.stage = _stage()
		m.trial_from = ""
		m.start(Practice.cfg(o)), 30, true)
	b.set_meta("starts", true)
	p.add_child(b)
	if m.show3d: m.show3d.show_car(r.vehicle, r.look)


static func whose(r: Dictionary, stage: bool) -> String:
	if not r.loan: return "Tu moto" if VehicleSpec.is_bike(r.vehicle) else "Tu coche"
	if stage and not Career.current().is_empty() and r.vehicle == Rally.SCHOOL: return "El de la escuela: con moto no se corren rallies" if Career.is_bike(Career.current()) else "El de la escuela: el tuyo no lleva jaula"
	return "Prestado"


func _track_rows(c: VBoxContainer) -> void:
	c.add_child(Kit.row("Circuito", Kit.button(m.track_info.name, m.go.bind(m.circuits.page), 23)))
	c.add_child(Kit.row("Coches en pista", Kit.slider(int(o.rivals), 0, 11, 1, func(x: float) -> String: return str(int(x)) if x > 0.0 else "Solo", func(x: float) -> void: o.rivals = int(x), 240), "Otros pilotos rodando a la vez. No es una carrera: cada uno a lo suyo."))
	c.add_child(Kit.row("Su nivel", Kit.option(RaceSession.DIFF.map(func(q: Array) -> String: return q[0]), int(o.level), func(i: int) -> void: o.level = i, 300)))


## Elegir un tramo y su sentido. La usan también las salas.
static func stage_rows(c: VBoxContainer, id: String, rev: bool, cb: Callable, w := 300) -> void:
	var ids := []
	var names := []
	for r in StageData.rallies(): for s in r.stages:
		ids.append(String(s.id))
		names.append(Loc.f("%s · %s", [s.name, Loc.low(RallyPages._surface(r.surface))]))
	c.add_child(Kit.row("Tramo", Kit.option(names, maxi(0, ids.find(id)), func(i: int) -> void: cb.call(ids[i], rev), w)))
	c.add_child(Kit.row("Al revés", Kit.toggle(rev, func(x: bool) -> void: cb.call(id, x))))


# --- Elegir coche --------------------------------------------------------------------------------------------------------
## Página para elegir un coche del catálogo o el propio. getter: el elegido ahora; setter: guarda el nuevo
var now := ""      ## coche marcado en la lista
func pick_page(getter: Callable, setter: Callable, stage: bool) -> Callable:
	return func() -> void:
		_get = getter
		_set = setter
		_rally = stage
		page_pick()


func page_pick() -> void:
	var D: DealerPages = m.dealer
	var v: VBoxContainer = m._panel(600, "Elige con qué", "Todo el catálogo, prestado.")
	if _rally: D.bikes = false
	else: D.hall_tabs(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var nf := D.active_filters()
	var fb := Kit.button(Loc.f("Filtros%s", (Loc.f(" (%d)", nf) if nf else "")), m.go.bind(D.page_filters), 24, nf > 0)
	fb.custom_minimum_size.x = 170
	h.add_child(fb)
	var so := Kit.option(D.SORTS, D.sort, func(i: int) -> void:
		D.sort = i
		m._rebuild())
	so.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(so)
	var c: VBoxContainer = m._scroll(v)
	now = _get.call()
	var strip: VBoxContainer = m._strip(600, 300)
	var rows := {}
	var choose := func(id: String) -> void:
		now = id
		for k in rows: Kit.mark(rows[k], k == id)
		_strip_fill(strip, id)
	if not Career.current().is_empty():
		var mine := VehicleSpec.peek(Career.current().id)
		var lb := Kit.list_button(now == "", func() -> void: choose.call(""))
		rows[""] = lb[0]
		D._row(lb[1], mine, "", Kit.TXT, "el tuyo" if not _rally or RallyKit.has_kit(Career.current()) else "la tuya, pero aquí se corre en coche" if mine.bike else "el tuyo, pero no lleva jaula")
		c.add_child(lb[0])
	var l := D.filtered().filter(func(s: VehicleSpec) -> bool: return not _rally or s.id in RallyKit.eligible())
	if l.is_empty():
		c.add_child(Kit.flow(Kit.label("Nada cumple esos filtros.", 24, Kit.DIM)))
		c.add_child(Kit.button("Quitar filtros", D._clear, 25))
	for s: VehicleSpec in l:
		var lb := Kit.list_button(s.id == now, func() -> void: choose.call(s.id))
		rows[s.id] = lb[0]
		D._row(lb[1], s, Loc.f("%d CV", roundi(s.peak_power().x)), Kit.DIM, s.drivetrain)
		c.add_child(lb[0])
	v.add_child(Kit.button("Volver", m.back))
	_strip_fill(strip, now)


func _strip_fill(v: VBoxContainer, id: String) -> void:
	for x in v.get_children():
		v.remove_child(x)
		x.queue_free()
	var r := Practice.ride(id, "cortijo" if _rally else "")
	var s := VehicleSpec.peek(r.vehicle)
	if m.show3d: m.show3d.show_car(r.vehicle, r.look)
	var h := HBoxContainer.new()
	v.add_child(h)
	var nm := Kit.label(s.display_name(), 34, Kit.TXT, "Black")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	h.add_child(nm)
	h.add_child(Kit.badge(s.index, 24))
	v.add_child(DealerPages.bars(s))
	v.add_child(Kit.button("Usar esta moto" if s.bike else "Usar este coche", func() -> void:
		_set.call(id)
		m.back(), 27, true))


# --- En marcha -----------------------------------------------------------------------------------------------------------
func page_pause() -> void:
	m._dim()
	var g: Game = m.game
	var v: VBoxContainer = m._panel(560, "Entrenamiento", g.track.data.name)
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.button("Continuar", m.resume, 30, true))
	c.add_child(Kit.button("Volver a empezar", m.restart, 30))
	c.add_child(fix_button())
	c.add_child(m.replays.button(30, "todo"))
	c.add_child(m.photo.button(30))
	board(c)
	c.add_child(Kit.button("Ajustes", m.go.bind(m.page_settings), 30))
	c.add_child(Kit.button("Cambiar de vehículo o de sitio", m.quit_to_menu, 30))


## Entrenando, el coche se arregla cuando se quiere y gratis
func fix_button() -> Button:
	return Kit.button("Dejarlo como nuevo: ruedas y golpes", func() -> void:
		var p: Car = m.game.player
		p.fit_new_tyres()
		p.repair()
		m.toast("Como recién salido del taller"), 30)


func board(c: Container) -> void:
	var l: Array = m.game.session.board()
	if l.is_empty(): return
	c.add_child(Kit.label("MEJORES VUELTAS", 18, Kit.ACC, "Bold"))
	for i in l.size(): m._fact(c, Loc.f("%d   %s", [i + 1, l[i][0]]), l[i][1], Kit.BEST if i == 0 else Kit.TXT)


func leave() -> void:
	m.leave_game([m.page_home, page_practice])
