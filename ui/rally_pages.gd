class_name RallyPages
extends RefCounted
## Rally: licencias y temporadas, parque de asistencia entre tramos, tramos sueltos y resultados. Las reglas están en Rally.
const TABS := [["champ", "Campeonato"], ["loose", "Tramos sueltos"], ["team", "Equipo"]]
const WARN := Color(1.0, 0.72, 0.2)
var m: Control
var tab := 0
var diff := -1                 ## nivel de los rivales para la próxima temporada
var weather := 0               ## tramo suelto: tiempo, hora, sentido
var hour := 11.0
var back_way := false
var _last := {}                ## lo que se acaba de ganar, para enseñarlo ya fuera del coche


func _init(main: Control) -> void:
	m = main


func _w() -> float: return minf(1500.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe())


# --- Portada ------------------------------------------------------------------------------------------------------------------
func page_rally() -> void:
	var v: VBoxContainer = m._panel(_w(), "Rally")
	var tabs := HBoxContainer.new()
	v.add_child(tabs)
	tabs.set_meta("tabs", tab)
	for i in TABS.size():
		var b := Kit.button(TABS[i][1], func() -> void:
			tab = i
			m._rebuild(), 24, i == tab)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tabs.add_child(b)
	var c: VBoxContainer = m._scroll(v)
	match TABS[tab][0]:
		"champ": _champ(c)
		"loose": _loose(c)
		"team": m.team.fill(c, v)
	v.add_child(Kit.button("Volver", m.back))


func _champ(c: VBoxContainer) -> void:
	var s := Rally.season()
	if s.is_empty():
		c.add_child(Kit.flow(Kit.label("Paga la licencia con tus créditos, prepara uno de tus coches y corre contra otros nueve equipos que te acompañan toda la temporada. Entre tramo y tramo solo hay unos minutos para arreglarlo.", 22, Kit.DIM)))
		for i in Rally.LEVELS.size(): c.add_child(_level_card(i))
		var st: Dictionary = Rally.data().stats
		if int(st.stages) > 0: c.add_child(Kit.label(Loc.f("%s · %s ganados · %s · %s", [Career.n_of(int(st.stages), "tramo corrido", "tramos corridos"), int(st.stage_wins), Career.n_of(int(st.rallies), "rally", "rallies"), Career.n_of(int(st.wins), "victoria", "victorias")]), 20, Kit.DIM))
		return
	_season(c, s)


func _box(col := Color(1, 1, 1, 0.05)) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(col, 6, Color(0, 0, 0, 0), 16))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	return [p, v]


func _level_card(i: int) -> Control:
	var L: Dictionary = Rally.LEVELS[i]
	var own := Rally.licence() > i
	var q := _box(Color(Kit.OK, 0.08) if own else Color(1, 1, 1, 0.05))
	var h := HBoxContainer.new()
	q[1].add_child(h)
	var a := VBoxContainer.new()
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.add_theme_constant_override("separation", 3)
	h.add_child(a)
	var t := HBoxContainer.new()
	a.add_child(t)
	t.add_child(Kit.label(L.name, 28, Kit.TXT, "Black"))
	if Rally.best(i) < 99: t.add_child(Kit.label(Loc.f("mejor puesto: %dº", Rally.best(i)), 20, Kit.BEST, "Bold"))
	a.add_child(Kit.flow(Kit.label(L.about, 20, Kit.DIM)))
	a.add_child(Kit.flow(Kit.label(Loc.f("%d rallies de %d tramos · hasta clase %s · inscripción %s por rally", [L.rallies.size(), L.stages, L.group, Career.fmt(Rally.entry_fee(i))]), 20, Kit.TXT, "Bold")))
	a.add_child(Kit.flow(Kit.label(Loc.f("Ganar un rally: %s · ganar el campeonato: %s", [Career.fmt(L.prize[0]), Career.fmt(L.title[0])]), 20, Kit.OK)))
	var why := Rally.cannot_licence(i) if not own else ""
	var b := Kit.button("Empezar temporada", m.go.bind(page_new_season.bind(i)), 24, true) if own else Kit.guarded(Loc.f("Licencia\n%s", Career.fmt(L.licence)), why, func() -> void:
		Rally.buy_licence(i)
		m._rebuild(), 22)
	b.custom_minimum_size.x = 330
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	return q[0]


func page_new_season(level: int) -> void:
	var L: Dictionary = Rally.LEVELS[level]
	if diff < 0: diff = int(Settings.data.difficulty)
	var v: VBoxContainer = m._panel(760, L.name, "Temporada nueva")
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.row("Nivel de los rivales", Kit.option(RaceSession.DIFF.map(func(q: Array) -> String: return q[0]), diff, func(i: int) -> void: diff = i, 240), "Vale para toda la temporada."))
	for i in L.rallies.size():
		var r := StageData.rally(L.rallies[i])
		m._fact(c, Loc.f("%d. %s", [i + 1, r.name]), _surface(r.surface))
	m._gap(c, 8)
	c.add_child(Kit.flow(Kit.label(Loc.f("El coche se elige en cada rally: en tierra, asfalto y nieve no manda el mismo. Hace falta la jaula de seguridad y no pasar de la clase %s.", L.group), 21, Kit.DIM)))
	v.add_child(Kit.button("Empezar", func() -> void:
		Rally.new_season(level, diff)
		m.back(), 28, true))
	v.add_child(Kit.button("Volver", m.back))


static func _surface(s: String) -> String: return {"tierra": "Tierra", "asfalto": "Asfalto", "nieve": "Nieve y hielo", "mixto": "Mixto"}.get(s, s)


func _table(c: Container, s: Dictionary, got := {}) -> void:
	c.add_child(Kit.label("CAMPEONATO", 18, Kit.ACC, "Bold"))
	var o := Rally.table(s)
	for i in o.size():
		var w: int = o[i]
		var d: Array = ["Tú"] if w == 0 else Rally.driver(s, w)
		var car := "" if w == 0 or s.field.is_empty() else VehicleSpec.peek(s.field[w - 1].id).display_name()
		_line(c, [[str(i + 1), 44, "Black", Kit.TXT], [d[0], 270, "Bold", Kit.TXT], [car, 0, "Medium", Kit.DIM], [Loc.f("+%d", int(got[str(w)])) if got.has(str(w)) else "", 64, "Medium", Kit.OK], [str(int(s.points[str(w)])), 64, "Black", Kit.TXT]], w == 0)


## Fila de clasificación: [[texto, ancho (0 = lo que sobre), peso, color], …]
func _line(c: Container, cols: Array, mine: bool) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACC, 0.24) if mine else Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 9))
	c.add_child(p)
	var h := HBoxContainer.new()
	p.add_child(h)
	for q in cols:
		var l := CircuitPages._fit(Kit.label(q[0], 22, q[3], q[2]))
		l.custom_minimum_size.x = q[1]
		if int(q[1]) == 0: l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		elif q == cols[-1] or q == cols[-2]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(l)


func _season(c: VBoxContainer, s: Dictionary) -> void:
	var L := Rally.level_of(s)
	var cal := Rally.calendar(s)
	var over := Rally.season_over()
	var top := HBoxContainer.new()
	c.add_child(top)
	var t := Kit.label(Loc.f("%s · %s", [L.name, "temporada terminada" if over else Loc.f("rally %d de %d", [int(s.round) + 1, L.rallies.size()])]), 28, Kit.TXT, "Black")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(CircuitPages._fit(t))
	if over:
		var pos := int(s.done)
		c.add_child(Kit.label(Loc.f("¡Campeón de %s!", L.name) if pos == 1 else Loc.f("Has acabado %dº en el campeonato.", pos), 26, Kit.OK if pos <= 3 else Kit.DIM, "Bold"))
		c.add_child(Kit.button("Cerrar la temporada y empezar otra", func() -> void:
			Rally.quit_season()
			m._rebuild(), 26, true))
	elif not Rally.event().is_empty(): c.add_child(Kit.button(Loc.f("Seguir con el %s", Rally.event().name), m.go.bind(page_event), 28, true))
	else: c.add_child(Kit.button(Loc.f("Inscribirme en el %s", cal[int(s.round)].name), m.go.bind(page_enter), 28, true))
	m._gap(c, 6)
	var two: BoxContainer = HBoxContainer.new() if m.size.x > 1500.0 else VBoxContainer.new()
	two.add_theme_constant_override("separation", 24)
	c.add_child(two)
	var a := VBoxContainer.new()
	var b := VBoxContainer.new()
	for x in [a, b]:
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		two.add_child(x)
	_table(a, s)
	b.add_child(Kit.label("CALENDARIO", 18, Kit.ACC, "Bold"))
	for i in cal.size():
		var r := StageData.rally(cal[i].rally)
		var q := _box(Color(Kit.ACC, 0.16) if i == int(s.round) and not over else Color(1, 1, 1, 0.05))
		b.add_child(q[0])
		var h := HBoxContainer.new()
		q[1].add_child(h)
		var n := Kit.label(r.name, 23, Kit.TXT, "Bold")
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(CircuitPages._fit(n))
		if i < s.results.size(): h.add_child(Kit.label(Loc.f("%dº · %d puntos", [int(s.results[i].pos), int(s.results[i].points)]), 21, Kit.OK if int(s.results[i].pos) <= 3 else Kit.TXT, "Bold"))
		q[1].add_child(Kit.flow(Kit.label(Loc.f("%s · %s", [_surface(r.surface), Loc.list(cal[i].stages.map(func(x: Dictionary) -> String: return StageData.info(x.id).name))]), 19, Kit.DIM)))
	if not over: c.add_child(Kit.button("Abandonar la temporada", func() -> void: m.go(_quit_season), 21))


func _quit_season() -> void:
	var v: VBoxContainer = m._panel(720, "¿Abandonar la temporada?")
	v.add_child(Kit.flow(Kit.label("Se pierden los puntos y la inscripción del rally que tengas a medias. La licencia sigue siendo tuya.", 23)))
	v.add_child(Kit.button("Abandonar", func() -> void:
		Rally.quit_season()
		m.back(), 26))
	v.add_child(Kit.button("Seguir en ella", m.back, 26, true))


# --- Inscripción: con qué coche ---------------------------------------------------------------------------------------------------
func page_enter() -> void:
	var s := Rally.season()
	var cal: Dictionary = Rally.calendar(s)[int(s.round)]
	var L := Rally.level_of(s)
	var ra := StageData.rally(cal.rally)
	var v: VBoxContainer = m._panel(820 if m.size.x > 1560.0 else 620.0, cal.name, ra.text)
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.label("CON QUÉ COCHE", 18, Kit.ACC, "Bold"))
	var cur := Career.current()
	var why := Rally.car_why_not(cur, int(s.level))
	var none := true
	for q in Career.garage():
		var no := RallyKit.why_not(VehicleSpec.peek(q.id))
		if no != "": continue
		none = false
		var on: bool = int(q.uid) == int(SaveGame.data.current)
		var w := Rally.car_why_not(q, int(s.level))
		var lb := Kit.list_button(on, func() -> void:
			Career.select(int(q.uid))
			m._rebuild(), 78.0)
		c.add_child(lb[0])
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", 0)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.add_child(CircuitPages._fit(Kit.label(VehicleSpec.peek(q.id).display_name(), 23, Kit.TXT, "Bold")))
		t.add_child(CircuitPages._fit(Kit.label(w if w != "" else "Listo", 18, Kit.OK if w == "" else WARN)))
		CircuitPages._mute(t)
		lb[1].add_child(t)
		var ix := RallyKit.index(q.id, Career.tune_of(q, true))
		var g := Kit.label(Loc.f("%s · %d", [RallyKit.group_of(ix), ix]), 22, Kit.TXT, "Black")
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb[1].add_child(g)
	if none:
		var some := Array(RallyKit.eligible())
		some.sort_custom(func(x: String, y: String) -> bool: return VehicleSpec.peek(x).price < VehicleSpec.peek(y).price)
		c.add_child(Kit.flow(Kit.label(Loc.f("Ninguno de tus coches sirve para rally. Los más baratos que sí: %s.", Loc.list(some.slice(0, 4).map(func(id: String) -> String: return Loc.f("%s (%s)", [VehicleSpec.peek(id).display_name(), Career.fmt(VehicleSpec.peek(id).price)])))), 21, Kit.DIM)))
		c.add_child(Kit.button("Ir al concesionario", m.go.bind(m.dealer.page_dealer), 23))
	elif why != "" and RallyKit.why_not(VehicleSpec.peek(cur.id)) == "": c.add_child(Kit.button("Prepararlo en el taller", func() -> void:
		m.garage.tab = 3
		m.go(m.garage.page_workshop.bind(int(cur.uid))), 23, true))
	var fee := Rally.entry_fee(int(s.level))
	if why == "" and Career.free_money() < fee: why = Loc.f("La inscripción cuesta %s", Career.fmt(fee))
	v.add_child(Kit.guarded(Loc.f("Inscribirme · %s", Career.fmt(fee)), why, func() -> void:
		var no := Rally.enter(int(SaveGame.data.current))
		if no != "": m.toast(no)
		else:
			m.stack.pop_back()
			m.go(page_event), 27))
	v.add_child(Kit.button("Volver", m.back))
	if m.show3d: m.show3d.show_car(cur.id, Look.of_car(cur, true)) if RallyKit.has_kit(cur) else m.show3d.show_current()
	if m.size.x > 1700.0:
		var r: VBoxContainer = m._panel(560, "Recorrido", "", true)
		var rc: VBoxContainer = m._scroll(r)
		_itinerary(rc, cal.stages, -1, [])


func _itinerary(c: Container, stages: Array, now: int, times: Array) -> void:
	for i in stages.size():
		var st: Dictionary = stages[i]
		var info := StageData.info(st.id)
		if int(st.service) > 0: c.add_child(Kit.label(Loc.f("%s · %d min", ["Asistencia" if int(st.service) > Rally.REMOTE else "Asistencia corta", int(st.service)]), 18, Kit.DIM))
		var q := _box(Color(Kit.ACC, 0.18) if i == now else Color(1, 1, 1, 0.05))
		c.add_child(q[0])
		var h := HBoxContainer.new()
		q[1].add_child(h)
		var mp := StageMap.new(info, false)
		mp.custom_minimum_size = Vector2(96, 60)
		h.add_child(mp)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 0)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(a)
		a.add_child(CircuitPages._fit(Kit.label(Loc.f("%d. %s", [i + 1, info.name]), 22, Kit.TXT, "Bold")))
		a.add_child(CircuitPages._fit(Kit.label(Loc.f("%.1f km · %s · %s", [float(info.km), Loc.low(Rally.weather_name(st.id, int(st.weather))), Kit.hhmm(float(st.hour))]), 18, Kit.DIM)))
		if i < times.size():
			var pos := 1
			for t in times[i].slice(1): if float(t) > 0.0 and float(t) < float(times[i][0]): pos += 1
			var l := Kit.label(Loc.f("%s · %dº", [LapTimer.fmt(float(times[i][0])), pos]), 21, Kit.OK if pos <= 3 else Kit.TXT, "Bold")
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(l)


# --- Parque de asistencia: lo que hay entre tramo y tramo -------------------------------------------------------------------------------
func page_event() -> void:
	var e := Rally.event()
	if e.is_empty():
		page_rally()
		return
	var s := Rally.season()
	var k := int(e.next)
	var car := Career.car(int(e.uid))
	var rw := 640.0 if m.size.x > 1560.0 else 610.0
	var lw := minf(900.0, m.size.x - rw - 3.0 * m.margin() - 2.0 * m._safe())
	var v: VBoxContainer = m._panel(lw, e.name, Loc.f("Tramo %d de %d", [k + 1, e.stages.size()]))
	var c: VBoxContainer = m._scroll(v)
	if k > 0:
		c.add_child(Kit.label("GENERAL", 18, Kit.ACC, "Bold"))
		_overall(c, s, e)
		m._gap(c, 8)
	c.add_child(Kit.label("RECORRIDO", 18, Kit.ACC, "Bold"))
	_itinerary(c, e.stages, k, e.times)
	v.add_child(Kit.button("Volver", m.back))
	var st: Dictionary = e.stages[k]
	var info := StageData.info(st.id)
	var r: VBoxContainer = m._panel(rw, info.name, "", true)
	var rc: VBoxContainer = m._scroll(r)
	_stage_facts(rc, info, int(st.weather), float(st.hour))
	_tyre_rows(rc, car, st.id)
	if float(st.hour) > 20.0 and RallyKit.fitted(car, "pods") == 0: rc.add_child(Kit.flow(Kit.label(Loc.t("Este tramo es de noche y no llevas faros supletorios.") + Loc.t(" Todavía puedes montarlos en el taller." if k == 0 else ""), 20, WARN)))
	if k > 0: _service(rc, car, e)
	else:
		var dl := Career.damage_level(car)
		if dl > 0.03: rc.add_child(Kit.flow(Kit.label(Loc.f("El coche tiene daños sin reparar (%d %%). Antes del primer tramo se arregla en el taller, sin prisas.", roundi(dl * 100.0)), 20, WARN)))
		var hb := Kit.button("Taller", func() -> void:
			m.garage.tab = 0 if dl > 0.03 else 3
			m.go(m.garage.page_workshop.bind(int(car.uid))), 22)
		rc.add_child(hb)
	var b := Kit.button("Salir al tramo", func() -> void: m.play(Rally.stage_cfg()), 30, true)
	b.set_meta("starts", true)
	r.add_child(b)
	if m.show3d: m.show3d.show_car(car.id, Look.of_car(car, true))


func _stage_facts(c: Container, info: Dictionary, w: int, hr: float, with_when := true) -> void:
	var mp := StageMap.new(info)
	mp.custom_minimum_size = Vector2(0, 210 if m.size.y > 900.0 else 170)
	c.add_child(mp)
	m._fact(c, Loc.f("%.1f km · %s", [float(info.km), Loc.low(_surface(info.surface)) if float(info.asphalt) < 0.08 or float(info.asphalt) > 0.92 else Loc.f("mixto, %d %% asfalto", roundi(float(info.asphalt) * 100.0))]), Loc.f("%d curvas", int(info.corners)))
	m._fact(c, Loc.f("%s · %s", [Career.n_of(int(info.hairpins), "horquilla", "horquillas"), Career.n_of(int(info.jumps), "salto", "saltos")]), Loc.f("+%d m / −%d m", [int(info.up), int(info.down)]))
	if with_when: m._fact(c, Rally.weather_name(info.key, w), Kit.hhmm(hr))


## Juegos de ruedas del coche: se elige el que se monta y se avisa si no es el del piso
func _tyre_rows(c: Container, car: Dictionary, sid: String) -> void:
	var want := RallyKit.tyre_for(StageData.load_stage(sid))
	var names: Array = car.sets.keys()
	if not car.sets.has(want): names.append(want)
	c.add_child(Kit.label("NEUMÁTICOS", 18, Kit.ACC, "Bold"))
	var fl := HFlowContainer.new()
	c.add_child(fl)
	for k: String in names:
		var own: bool = car.sets.has(k)
		var on: bool = own and car.compound == k
		var w := Career.wear_of(car, k)
		var cost := Career.tyre_price(VehicleSpec.peek(car.id), k)
		var fresh := own and w > 0.35
		var t := k + ("" if own and w < 0.02 else Loc.f(" · %d %% gastado", roundi(w * 100.0)) if own else Loc.f(" · %s", Career.fmt(cost)))
		if own: fl.add_child(Kit.button(t, func() -> void:
			Career.fit_tyres(int(car.uid), k)
			m._rebuild(), 20, on))
		if not own or fresh: fl.add_child(Kit.guarded(t if not own else Loc.f("%s nuevos · %s", [k, Career.fmt(cost)]), "Pide la jaula" if VehicleSpec.RALLY_TYRES.has(k) and not RallyKit.has_kit(car) else "" if Career.money() >= cost else t, func() -> void:
			Career.buy_tyres(int(car.uid), k)
			m._rebuild(), 20, not own))
	if car.compound != want: c.add_child(Kit.flow(Kit.label(Loc.f("Para este piso lo suyo es «%s».", want), 20, WARN)))


func _service(c: Container, car: Dictionary, e: Dictionary) -> void:
	c.add_child(Kit.label(Loc.f("ASISTENCIA · quedan %d min", int(e.left)), 18, Kit.ACC, "Bold"))
	var any := false
	for p in Career.PARTS + [["wheels", "Llantas y bujes", 0, 0]]:
		var j := Rally.service_job(p[0])
		var d := 0.0
		d = Career.part_level(car, p[0])
		if d < 0.005: continue
		any = true
		var h := HBoxContainer.new()
		c.add_child(h)
		var bar := Kit.bar(p[1], Loc.f("%d %%", roundi(d * 100.0)), 1.0 - d, GaragePages._health(d))
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(bar)
		var t := Loc.f("%d min · %s", [int(j[0]), Career.fmt(int(j[1]))])
		var b := Kit.guarded(("Arreglar\n" if float(j[2]) >= 0.999 else Loc.f("Arreglar el %d %%\n", roundi(float(j[2]) * 100.0))) + t, "Sin tiempo" if int(e.left) <= 0 else "" if Career.money() >= int(j[1]) else t, func() -> void:
			Rally.service(p[0])
			m._rebuild(), 19, false)
		b.custom_minimum_size.x = 230
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(b)
	if not any: c.add_child(Kit.label("El coche está entero.", 21, Kit.OK))


func _overall(c: Container, s: Dictionary, e: Dictionary, top := 99) -> void:
	var o := Rally.overall(e)
	for i in mini(o.size(), top):
		var w: int = o[i][0]
		var t := float(o[i][1])
		_line(c, [[str(i + 1), 40, "Black", Kit.TXT], ["Tú" if w == 0 else Rally.driver(s, w)[0], 250, "Bold", Kit.TXT], [VehicleSpec.peek(s.field[w - 1].id).display_name() if w > 0 else "", 0, "Medium", Kit.DIM],
			["Retirado" if t < 0.0 else LapTimer.fmt(t) if i == 0 else Loc.f("+%.1f", (t - float(o[0][1]))), 150, "Bold", Kit.TXT]], w == 0)


# --- Resultado de un tramo ---------------------------------------------------------------------------------------------------------------
func page_result() -> void:
	m._dim()
	var g: Game = m.game
	var ses := g.session as RallySession
	var info := StageData.info(g.cfg.stage)
	var me := {}
	var pos := 1
	for i in m._results.size(): if m._results[i].player:
		me = m._results[i]
		pos = i + 1
	var w := minf(1240.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe())
	if not g.cfg.get("rally", false):
		var v: VBoxContainer = m._panel(minf(w, 860.0), LapTimer.fmt(float(me.time)), info.name)
		var c: VBoxContainer = m._scroll(v)
		if ses.new_record and not g.cfg.trial: c.add_child(Kit.label("¡Nuevo récord!", 28, Kit.BEST, "Black"))
		if ses.medal > 0: c.add_child(Kit.label(Loc.f("Medalla de %s", Loc.low(Career.MEDALS[ses.medal - 1][0])), 26, Kit.OK, "Bold"))
		if g.cfg.has("team_stage"): m.team.result(c, g.cfg, me)
		_my_facts(c, ses, me)
		if g.cfg.has("team_stage"): pass
		elif g.cfg.trial: c.add_child(Kit.flow(Kit.label("Entrenando no se apuntan tiempos ni se cobra." if g.cfg.has("practice") else "Con el coche de la escuela no se apuntan tiempos ni se cobra.", 21, Kit.DIM)))
		else:
			for i in [2, 1, 0]: m._fact(c, Loc.f("Tiempo de %s", Loc.low(Career.MEDALS[i][0])), LapTimer.fmt(ses.ref_lap * Career.MEDALS[i][1]).left(-4))
			if int(ses.reward.get("total", 0)) > 0: m._fact(c, "Has ganado", "+" + Career.fmt(int(ses.reward.total)), Kit.OK)
			c.add_child(CareerPages.level_bar(Loc.f(" (+%d de experiencia)", int(ses.reward.get("xp", 0)))))
		_two(v, [m.replays.button(27), Kit.button("Repetir el tramo", m.restart, 27), Kit.button("Salir", m.quit_to_menu, 27, true)])
		return
	var R: Dictionary = ses.reward
	var v: VBoxContainer = m._panel(w, "¡Tramo ganado!" if pos == 1 else Loc.f("%dº en el tramo", pos), info.name)
	var c: VBoxContainer = m._scroll(v)
	_my_facts(c, ses, me)
	c.add_child(Kit.label("TIEMPOS DEL TRAMO", 18, Kit.ACC, "Bold"))
	var lead := float(m._results[0].time)
	for i in m._results.size():
		var r: Dictionary = m._results[i]
		var note := ""
		if not r.player: for x in ses.rivals: if int(x.who) == int(r.who): note = x.note
		_line(c, [[str(i + 1), 40, "Black", Kit.TXT], [r.name, 260, "Bold", Kit.TXT], [r.model, 0, "Medium", Kit.DIM], [note, 170, "Medium", WARN], ["Retirado" if not r.finished else LapTimer.fmt(float(r.time)) if i == 0 else Loc.f("+%.1f", (float(r.time) - lead)), 150, "Bold", Kit.TXT]], r.player)
	m._gap(c, 6)
	_money(c, R)
	_two(v, [m.replays.button(28), Kit.button("Continuar", _leave, 28, true)])


func _my_facts(c: Container, ses: RallySession, me: Dictionary) -> void:
	var sp: Array = me.get("splits", [])
	for i in mini(2, sp.size()): m._fact(c, Loc.f("Parcial %d", (i + 1)), LapTimer.fmt(float(sp[i])))
	if float(me.penalty) > 0.0:
		var why := []
		if ses.resets > 0: why.append(Career.n_of(ses.resets, "rescate", "rescates"))
		if ses.cuts > 0: why.append(Career.n_of(ses.cuts, "atajo", "atajos"))
		if ses.changes > 0: why.append(Career.n_of(ses.changes, "rueda cambiada", "ruedas cambiadas"))
		m._fact(c, Loc.f("Sanciones: %s", Loc.list(why)), Loc.f("+%d s", int(me.penalty)), WARN)
	if ses.has_flat(): m._fact(c, "Llegas con una rueda pinchada", "", WARN)


func _money(c: Container, R: Dictionary) -> void:
	c.add_child(Kit.label("PREMIOS", 18, Kit.ACC, "Bold"))
	if R.lines.is_empty() and R.done.is_empty(): c.add_child(Kit.label("Esta vez, nada.", 21, Kit.DIM))
	for l in R.lines + R.done: m._fact(c, l[0], ("+" if int(l[1]) > 0 else "") + Career.fmt(int(l[1])), Kit.OK if int(l[1]) > 0 else Kit.DIM)
	c.add_child(CareerPages.level_bar(Loc.f(" (+%d de experiencia)", int(R.xp))))


func _two(v: Container, l: Array) -> void:
	var h := HBoxContainer.new()
	v.add_child(h)
	for b: Button in l:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(b)


## Del tramo se vuelve a la asistencia o, si era el último, al podio
func _leave() -> void:
	_last = m.game.session.reward.duplicate(true)
	tab = 0
	m.leave_game([m.page_home, page_rally, page_podium] if _last.get("over", false) else [m.page_home, page_rally, page_event])


func page_podium() -> void:
	var L: Dictionary = Rally.data().get("last", {})
	if L.is_empty() or not _last.has("rally_pos"):
		page_rally()
		return
	var s := Rally.season()
	var pos := int(L.pos)
	var v: VBoxContainer = m._panel(_w(), Loc.f("¡Has ganado el %s!", L.event.name) if pos == 1 else Loc.f("%s: %dº", [L.event.name, pos]), Loc.f("+%d puntos", int(_last.points)))
	var c: VBoxContainer = m._scroll(v)
	if _last.has("season_pos"): c.add_child(Kit.label(Loc.f("¡CAMPEÓN DE %s!", Loc.up(Rally.level_of(s).name)) if int(_last.season_pos) == 1 else Loc.f("Has acabado %dº en el campeonato", int(_last.season_pos)), 30, Kit.OK, "Black"))
	var two: BoxContainer = HBoxContainer.new() if m.size.x > 1500.0 else VBoxContainer.new()
	two.add_theme_constant_override("separation", 24)
	c.add_child(two)
	var a := VBoxContainer.new()
	var b := VBoxContainer.new()
	for x in [a, b]:
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		two.add_child(x)
	a.add_child(Kit.label("GENERAL DEL RALLY", 18, Kit.ACC, "Bold"))
	_overall(a, s, L.event)
	_table(b, s, L.got)
	_money(c, _last)
	v.add_child(Kit.button("Continuar", m.back, 28, true))
	if m.show3d: m.show3d.show_current()


## Pausa durante un tramo
func page_pause() -> void:
	m._dim()
	var v: VBoxContainer = m._panel(560, "Pausa", StageData.info(m.game.cfg.stage).name)
	m._gap(v)
	v.add_child(Kit.button("Continuar", m.resume, 32, true))
	if not m.game.cfg.get("rally", false): v.add_child(Kit.button("Volver a empezar", m.restart, 32))
	v.add_child(m.replays.button(32, "todo"))
	v.add_child(m.photo.button(32))
	v.add_child(Kit.button("Ajustes", m.go.bind(m.page_settings), 32))
	if m.game.cfg.get("rally", false): v.add_child(Kit.button("Abandonar el tramo", m.go.bind(_ask_retire), 32))
	else: v.add_child(Kit.button("Salir", m.quit_to_menu, 32))
	m._gap(v)


func _ask_retire() -> void:
	m._dim()
	var v: VBoxContainer = m._panel(720, "¿Abandonar el tramo?")
	v.add_child(Kit.flow(Kit.label("Te apuntan el peor tiempo más dos minutos, pero sigues en el rally y puedes salir en el siguiente tramo.", 24)))
	v.add_child(Kit.button("Abandonar el tramo", retire, 28))
	v.add_child(Kit.button("Seguir corriendo", m.back, 28, true))


func retire() -> void:
	var ses := m.game.session as RallySession
	if ses.state != RaceSession.State.FINISHED: ses.reward = Rally.stage_done(-1.0, ses.rivals)
	ses.state = RaceSession.State.FINISHED
	_leave()
	if _last.get("over", false) == false: m.toast("Tramo abandonado")


# --- Tramos sueltos --------------------------------------------------------------------------------------------------------------------------
func _loose(c: VBoxContainer) -> void:
	c.add_child(Kit.flow(Kit.label("Los quince tramos, en los dos sentidos, a la hora y con el tiempo que quieras. Aquí no hay rivales: el crono, tu récord y las medallas.", 22, Kit.DIM)))
	for r in StageData.rallies():
		c.add_child(Kit.label(Loc.f("%s · %s", [Loc.up(String(r.name)), Loc.low(_surface(r.surface))]), 18, Kit.ACC, "Bold"))
		var g := GridContainer.new()
		g.columns = maxi(1, int((_w() - 60.0) / 440.0))
		g.add_theme_constant_override("h_separation", 14)
		g.add_theme_constant_override("v_separation", 14)
		c.add_child(g)
		for s in r.stages:
			var info := StageData.info(s.id)
			var b := Kit.button("", func() -> void:
				back_way = false
				m.go(page_stage.bind(String(s.id))), 20)
			b.tooltip_text = info.name
			b.custom_minimum_size = Vector2(0, 236)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var mg := MarginContainer.new()
			mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			for x in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + x, 14)
			b.add_child(mg)
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 2)
			mg.add_child(v)
			v.add_child(CircuitPages._fit(Kit.label(info.name, 24, Kit.TXT, "Black")))
			var mp := StageMap.new(info)
			mp.size_flags_vertical = Control.SIZE_EXPAND_FILL
			v.add_child(mp)
			v.add_child(CircuitPages._fit(Kit.label(Loc.f("%.1f km · %d curvas · %s", [float(info.km), int(info.corners), Career.n_of(int(info.jumps), "salto", "saltos")]), 18, Kit.DIM)))
			CircuitPages._mute(mg)
			g.add_child(b)


func page_stage(id: String) -> void:
	var sid := id + ("_r" if back_way else "")
	var info := StageData.info(sid)
	var car := Career.current()
	var no := "No tienes coche" if car.is_empty() else RallyKit.why_not(VehicleSpec.peek(car.id))
	if no == "" and not RallyKit.has_kit(car): no = "Le falta la jaula"
	var snow := String(info.surface) == "nieve"
	var rw := 640.0 if m.size.x > 1560.0 else 560.0
	var v: VBoxContainer = m._panel(minf(820.0, m.size.x - rw - 3.0 * m.margin() - 2.0 * m._safe()), info.name, StageData.rally(info.rally).place)
	var c: VBoxContainer = m._scroll(v)
	_stage_facts(c, info, weather, hour, false)
	c.add_child(Kit.row("Al revés", Kit.toggle(back_way, func(x: bool) -> void:
		back_way = x
		m._rebuild())))
	c.add_child(Kit.row("Tiempo", Kit.option(range(5).map(func(i: int) -> String: return Rally.SNOW_W[i] if snow else Atmosphere.W_NAMES[i]), mini(weather, 4), func(i: int) -> void:
		weather = i
		m._rebuild(), 240)))
	c.add_child(Kit.row("Hora", Kit.slider(hour, 0, 23.75, 0.25, Kit.hhmm, func(x: float) -> void: hour = x, 260)))
	v.add_child(Kit.button("Volver", m.back))
	var r: VBoxContainer = m._panel(rw, VehicleSpec.peek(car.id).display_name() if not car.is_empty() else "Sin coche", "", true)
	var rc: VBoxContainer = m._scroll(r)
	if not car.is_empty(): rc.add_child(Kit.button("Cambiar de coche", m.go.bind(m.garage.page_garage), 21))
	if no != "":
		rc.add_child(Kit.flow(Kit.label(Loc.f("%s, así que no puede salir a un tramo.", no) if not car.is_empty() else "Compra uno en el concesionario o prueba con el de la escuela.", 22, WARN)))
		if not car.is_empty() and RallyKit.why_not(VehicleSpec.peek(car.id)) == "": rc.add_child(Kit.button("Prepararlo en el taller", func() -> void:
			m.garage.tab = 3
			m.go(m.garage.page_workshop.bind(int(car.uid))), 23, true))
	else:
		var tune := Career.tune_of(car, true)
		var ix := RallyKit.index(car.id, tune)
		m._fact(rc, "Clase de rally", Loc.f("%s · %d", [RallyKit.group_of(ix), ix]))
		var dl := Career.damage_level(car)
		if dl > 0.05: m._fact(rc, "Daños sin reparar", Loc.f("%d %%", roundi(dl * 100.0)), WARN)
		_tyre_rows(rc, car, sid)
		var sd := StageData.load_stage(sid)
		var wet: bool = not snow and weather < 5 and Atmosphere.W_PARAM[weather][2] > 0.0
		sd.wet = 1.0 if weather == 3 else 0.55 if wet else 0.0
		var ref: float = Perf.stage(Perf.tuned(car.id, tune), sd)[-1] * float(RallySession.PACE.get(sd.surface, 1.06))
		m._fact(rc, "Oro / plata / bronce", " / ".join([2, 1, 0].map(func(i: int) -> String: return LapTimer.fmt(ref * Career.MEDALS[i][1]).left(-4))), Kit.OK)
		var rec := SaveGame.get_record("tramo_" + sid, car.id, wet)
		m._fact(rc, "Tu récord", LapTimer.fmt(float(rec.get("time", 0.0))), Kit.BEST)
		rc.add_child(Kit.button("Tabla mundial", func() -> void: m.times.open("tramo_" + sid, wet, RallyKit.group_of(ix)), 21))
		var b := Kit.button("Salir al tramo", func() -> void: m.play(Rally.loose_cfg(sid, weather, hour, car)), 30, true)
		b.set_meta("starts", true)
		r.add_child(b)
	if no != "" or not RallyKit.factory(VehicleSpec.peek(car.id)):
		var b := Kit.button("Probar con el coche de la escuela", func() -> void: m.play(Rally.school_cfg(sid, weather, hour)), 24, no != "")
		b.set_meta("starts", true)
		r.add_child(b)
	if m.show3d:
		if no == "": m.show3d.show_car(car.id, Look.of_car(car, true))
		else: m.show3d.show_current()


## Adónde se vuelve al salir de un tramo suelto
func pages_after(cfg: Dictionary) -> Array:
	if cfg.has("team_stage"): return m.team.pages(int(cfg.team_stage))
	tab = 1
	back_way = String(cfg.stage).ends_with("_r")
	return [m.page_home, page_rally, page_stage.bind(String(cfg.stage).trim_suffix("_r"))]
