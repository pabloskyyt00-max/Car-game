class_name RoamPages
extends RefCounted
## Páginas del modo libre: preparación, mapa con retos y viajes, y pausa.
const POLICE := ["Sin policía", "Poca", "Normal"]
const DENSITY := [["Sin tráfico", 0.0], ["Poco", 0.5], ["Normal", 1.0], ["Mucho", 1.6]]
var m: Control
var _sel := {}
var _map: RoadMap
var _net: RoadNet
var _drag := false
var _moved := 0.0
var _info: VBoxContainer
var _touch := {}
var _meet := -1          ## quedada en la que empezar (su sitio), o -1


func _init(main: Control) -> void:
	m = main


func net() -> RoadNet:
	if m.game is Roam and m.game.net: return m.game.net
	if _net == null: _net = RoadNet.load_id("aldamar")
	return _net


## Lo que llevas hecho, para la portada y la pausa
static func summary(n: RoadNet) -> String:
	var st := Goals.state()
	var won := 0
	for k in st.medals: won += int(st.medals[k])
	var r: String = st.roads
	return Loc.f("Carreteras %d%%  ·  Carteles %d/%d  ·  Medallas %d/%d", [roundi(100.0 * r.count("1") / maxf(1.0, r.length())), st.boards.size(), n.meta.boards.size(), won, Goals.list(n).size() * 3])


func page_setup() -> void:
	var d := Settings.data
	var car := Career.current()
	var v: VBoxContainer = m._panel(minf(820.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "Mundo abierto", "Comarca de Aldamar: 59 km de carreteras, ciudad, autovía, puerto de montaña y costa.")
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.label(summary(net()), 21, Kit.ACC, "Bold"))
	var names: Array = net().meta.travel.map(func(t: Dictionary) -> String: return t.name)
	var has_pos: bool = Goals.state().pos.size() == 4
	if not has_pos and int(d.free_start) < 0: d.free_start = 0
	c.add_child(Kit.button(SeasonPages.label(), m.go.bind(m.seasons.page_week), 25))
	c.add_child(Kit.button("Tu personaje", m.go.bind(m.avatar.page), 25))
	c.add_child(Kit.row("Empezar en", Kit.option((["Donde lo dejaste"] if has_pos else []) + names, int(d.free_start) + (1 if has_pos else 0), func(i: int) -> void: Settings.data.free_start = i - (1 if has_pos else 0))))
	var now := Meets.open_at(Meets.edition(), Meets.fame_level())
	if not now.any(func(o: Dictionary) -> bool: return o.place == _meet): _meet = -1
	c.add_child(Kit.row("Quedadas de ahora", Kit.option(["Ninguna"] + now.map(func(o: Dictionary) -> String: return Loc.f("%s · %s", [Meets.short_place(o.place), Meets.title(o)])), 1 + now.map(func(o: Dictionary) -> int: return o.place).find(_meet), func(i: int) -> void: _meet = -1 if i == 0 else int(now[i - 1].place), 330), Loc.f("Quedan %d min. Elige una para empezar en su puerta.", ceili(Meets.left() / 60.0))))
	c.add_child(Kit.row("Tráfico", Kit.option(DENSITY.map(func(q: Array) -> String: return q[0]), int(d.free_traffic), func(i: int) -> void: Settings.data.free_traffic = i)))
	c.add_child(Kit.row("Policía", Kit.option(POLICE, int(d.free_police), func(i: int) -> void: Settings.data.free_police = i)))
	c.add_child(Kit.row("Estación", Kit.option([Loc.t("La de la semana: ") + Season.NAMES[Season.of_week(Season.week())]] + Season.NAMES, int(d.free_season), func(i: int) -> void:
		Settings.data.free_season = i
		m._rebuild.call_deferred())))
	c.add_child(Kit.row("Meteorología", Kit.option(Season.weather_names(Season.chosen()), int(d.weather), func(i: int) -> void: Settings.data.weather = i)))
	if Season.chosen() == Season.WINTER and not car.is_empty() and VehicleSpec.LOOSE[car.compound][2] < 0.45:
		c.add_child(Kit.flow(Kit.label(Loc.f("Si nieva, tu «%s» agarrará muy poco: en el garaje tienes neumáticos de invierno.", car.compound), 20, Color(1.0, 0.72, 0.2))))
	c.add_child(Kit.row("Hora", Kit.slider(float(d.hour), 0, 23.75, 0.25, Kit.hhmm, func(x: float) -> void: Settings.data.hour = x, 260)))
	c.add_child(Kit.row("Paso del tiempo", Kit.option(["Detenido", "Tiempo real", "60 veces más rápido"], int(d.free_clock), func(i: int) -> void: Settings.data.free_clock = i)))
	var h := HBoxContainer.new()
	v.add_child(h)
	var b := Kit.button("Volver", m.back)
	b.custom_minimum_size.x = 170
	h.add_child(b)
	var go := Kit.button("Salir a la carretera", func() -> void:
		Settings.save_settings()
		var cfg := config()
		if _meet >= 0: cfg.meet = _meet
		_meet = -1
		Settings.data.free_start = -1      # la próxima vez, donde lo dejes
		m.start(cfg), 30, true)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(go)
	if m.show3d: m.show3d.show_current()


## Cómo se sale a la carretera con lo que hay elegido
func config() -> Dictionary:
	var d := Settings.data
	var cfg := Roam.default_roam()
	cfg.merge({"start": int(d.free_start), "traffic": DENSITY[int(d.free_traffic)][1], "hour_speed": [0.0, 1.0 / 3600.0, 60.0 / 3600.0][int(d.free_clock)], "police": int(d.free_police)}, true)
	return cfg


func page_pause() -> void:
	var g: Roam = m.game
	m._dim()
	var l: Array[Control] = []
	if g.session == null: l.append(Kit.button("Mapa", m.go.bind(page_map), 32))
	if g.foot.on:
		l.append(Kit.button("Tu personaje", m.go.bind(m.avatar.page), 32))
		l.append(Kit.button("Traer el coche", func() -> void:
			var ok := g.foot.bring_car()
			m.resume()
			g.hud.show_message("Tu coche te espera al lado" if ok else "Aquí no llega el coche: acércate a una calle", "info"), 32))
	if g.session == null and not g.online: l.append(Kit.button("Retos de la semana", m.go.bind(m.seasons.page_week), 32))
	if g.session == null and g.jobs: l.append(Kit.button("Encargo en marcha" if g.jobs.on() else "Encargos", m.go.bind(m.jobs.page_board), 32))
	if g.wanted(): l.append(Kit.button("Entregarte a la policía", surrender, 32))
	if g.session == null and g.meets.here() and not g.wanted(): l.append(m.meets.button(g.meets.here()))
	if g.session is DragSession:
		var d := g.session as DragSession
		if not d.match_: l.append(Kit.button("Repetir la pasada", m.restart, 32))
		l.append(Kit.button("Abandonar y perder la eliminatoria" if d.at_stake() else "Salir de la pista", keep_driving, 32))
	elif g.session:
		if not g.session is OutlawSession: l.append(Kit.button("Volver a empezar la carrera", m.restart, 32))
		l.append(Kit.button("Abandonar la carrera" if g.bet.is_empty() else "Abandonar y perder la apuesta", keep_driving, 32))
	if not g.goals.route.is_empty(): l.append(Kit.button("Abandonar la prueba" if g.goals.route.has("limit") else "Abandonar la ruta", func() -> void:
		g.goals.abort_route()
		m.resume(), 32))
	var cost := g.repair_price()
	if cost > 0: l.append(Kit.guarded(Loc.f("Reparar el coche · %s", Career.fmt(cost)), "Con la policía detrás no puedes reparar" if g.wanted() else "" if Career.money() >= cost else Loc.f("Te faltan %s", Career.fmt(cost - Career.money())), func() -> void:
		if g.repair(): m.toast("Coche reparado")
		m._rebuild(), 32, false))
	l.append(m.replays.button(32, "todo"))
	l.append(m.photo.button(32))
	l.append(Kit.button("Ajustes", m.go.bind(m.page_settings), 32))
	l.append(Kit.button("Salir al menú", m.quit_to_menu, 32))
	# con mucho que hacer (policía, encargos, quedadas…) no cabe en una columna: se reparte en dos
	var two := l.size() > (5 if Kit.big() else 7)
	var v: VBoxContainer = m._panel(minf(960.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()) if two else 520.0, "Pausa", summary(g.net))
	m._gap(v)
	v.add_child(Kit.button("Continuar", m.resume, 32, true))
	var gr := GridContainer.new()
	gr.columns = 2 if two else 1
	v.add_child(gr)
	for b in l:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if two and b is Button: b.add_theme_font_size_override("font_size", 26)
		gr.add_child(b)
	m._gap(v)


## Te paras y que te multen
func surrender() -> void:
	var g: Roam = m.game
	m.resume()
	g.police.give_up()


## Detenido: lo que ha pasado y lo que cuesta
func page_caught(q: Dictionary) -> void:
	m._dim()
	var v: VBoxContainer = m._panel(minf(680.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "Te han detenido", String(q.why))
	var c: VBoxContainer = m._scroll(v)
	m._fact(c, "Nivel de la persecución", Loc.f("%d de 5", int(q.level)))
	m._fact(c, "Has aguantado", LapTimer.fmt(float(q.time)).get_slice(".", 0))
	m._fact(c, "Velocidad máxima", Loc.f("%d %s", [roundi(float(q.top) * (2.23694 if Settings.data.units == "mph" else 3.6)), "mph" if Settings.data.units == "mph" else "km/h"]))
	if int(q.rammed) > 0: m._fact(c, "Golpes a la policía", str(int(q.rammed)))
	if not q.get("seized", false): m._fact(c, "Multa", "-" + Career.fmt(int(q.fine)) if int(q.fine) > 0 else "Sin multa", Kit.BAD if int(q.fine) > 0 else Kit.OK)
	c.add_child(m.replays.button(24, "todo", "Ver la persecución"))
	if q.has("seized") and m.outlaw.caught(c, v, q): return
	if int(q.fine) < Police.FINE[int(q.level)] and not m.game.cfg.trial: c.add_child(Kit.flow(Kit.label("Te han rebajado la multa: no te dejan sin dinero para seguir.", 20, Kit.DIM)))
	v.add_child(Kit.button("Seguir conduciendo", func() -> void:
		var g: Roam = m.game
		g.end_race()
		m.resume()
		g.police.release(), 28, true))


## Cierra la carrera y sigue conduciendo desde donde esté el coche
func keep_driving() -> void:
	(m.game as Roam).leave_race()
	m.resume()


# --- Carreras urbanas ----------------------------------------------------------------------------------------------------
const KINDS := {"loop": "Circuito urbano", "sprint": "Punto a punto", "duel": "Duelo", "drag": "Aceleración"}
var _level := -1


## Ficha de una carrera: recorrido, condiciones, nivel de los rivales y premio
func page_race(rid: String) -> void:
	var g: Roam = m.game
	var r := StreetData.find(rid)
	var won := StreetSession.won(rid)
	if _level < 0 or _level > won: _level = mini(won, 2)
	m._dim()
	var v: VBoxContainer = m._panel(minf(860.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), r.name, Loc.f("%s%s  ·  %s", [KINDS[r.kind], " nocturno" if int(r.night) and r.kind != "drag" else "", r.about]))
	var c: VBoxContainer = m._scroll(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	c.add_child(top)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(230, 170)
	pic.draw.connect(_sketch.bind(pic, r))
	top.add_child(pic)
	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(facts)
	m._fact(facts, "Distancia", (Loc.f("%d m", roundi(float(r.km) * 1000.0))) if float(r.km) < 1.0 else Loc.f("%.1f km%s", [r.km, Loc.f(" en %d vueltas", int(r.laps)) if int(r.laps) > 1 else ""]))
	m._fact(facts, "Rivales", str(int(r.rivals)))
	m._fact(facts, "Tráfico", "Calles cortadas" if float(r.traffic) == 0.0 else ("Sin tráfico" if float(g.cfg.traffic) == 0.0 else ("Mucho" if float(r.traffic) > 0.7 else "Algo")))
	if g.snowy() and r.kind != "drag" and VehicleSpec.LOOSE[g.player.spec.compound][2] < 0.45: c.add_child(Kit.flow(Kit.label(Loc.f("Hay nieve en la calzada: los rivales llevan neumáticos de invierno y tú, «%s».", g.player.spec.compound), 21, Color(1.0, 0.72, 0.2))))
	var b := Goals.best("race", r.name)
	m._fact(facts, "Tu mejor tiempo", LapTimer.fmt(b) if b > 0.0 else "Sin correr", Kit.BEST if b > 0.0 else Kit.DIM)
	c.add_child(Kit.label("Nivel de los rivales", 20, Kit.DIM, "Bold"))
	var h := HBoxContainer.new()
	c.add_child(h)
	for i in 3:
		var q := Kit.guarded(StreetSession.LEVELS[i][0] + Loc.t("  ·  ganada" if won > i else ""), "" if i <= won else Loc.f("Gana antes en %s", StreetSession.LEVELS[i - 1][0]), func() -> void:
			_level = i
			m._rebuild(), 21, i == _level)
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(q)
	if g.cfg.trial: c.add_child(Kit.label("Con un coche prestado se corre sin premios.", 20, Kit.DIM))
	else:
		var info := {"laps": int(r.laps), "lap_km": maxf(float(r.km), 2.2) / int(r.laps), "cars": int(r.rivals) + 1, "difficulty": StreetSession.LEVELS[_level][1], "class": VehicleSpec.class_of(g.player.spec.index)}
		m._fact(c, "Premio al ganador", Career.fmt(Career.prize(info, 1)), Kit.OK)
		if won <= _level: m._fact(c, "Primera victoria en este nivel", "+" + Career.fmt(StreetSession.FIRST[_level]), Kit.OK)
	var e := HBoxContainer.new()
	v.add_child(e)
	var back := Kit.button("Volver", m.back, 27)
	back.custom_minimum_size.x = 170
	e.add_child(back)
	var go := Kit.guarded("Correr", "En una sala en red no hay carreras de calle" if g.online else "", func() -> void: m.street_race(rid, _level), 30)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_child(go)


## Dibujo del recorrido, con la salida en verde y la meta a cuadros
func _sketch(c: Control, r: Dictionary) -> void:
	var p := PackedVector2Array()
	var lo := Vector2(INF, INF)
	var hi := -lo
	for i in range(0, r.path.size(), 2):
		var q := Vector2(r.path[i], r.path[i + 1])
		p.append(q)
		lo = lo.min(q)
		hi = hi.max(q)
	if r.kind == "loop": p.append(p[0])
	var sz := (hi - lo).max(Vector2(1, 1))
	var k := minf((c.size.x - 28.0) / sz.x, (c.size.y - 28.0) / sz.y)
	var o := (c.size - sz * k) * 0.5
	for i in p.size(): p[i] = o + (p[i] - lo) * k
	c.draw_polyline(p, Color(0.02, 0.025, 0.03, 0.9), 11.0, true)
	c.draw_polyline(p, Kit.ACC, 5.0, true)
	c.draw_circle(o + (Vector2(r.pos[0], r.pos[2]) - lo) * k, 8.0, Kit.OK, true, -1.0, true)
	if r.kind != "loop":
		c.draw_circle(p[-1], 8.0, Color.WHITE, true, -1.0, true)
		c.draw_circle(p[-1], 4.0, Color.BLACK, true, -1.0, true)


# --- Mapa ----------------------------------------------------------------------------------------------------------------
func page_map() -> void:
	var g: Roam = m.game
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.20, 0.30)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.layer.add_child(bg)
	_map = RoadMap.new()
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.setup(g.net, true)
	m.layer.add_child(_map)
	var p := g.player.global_position
	var f := -g.player.global_basis.z
	_map.at = Vector2(p.x, p.z)
	_map.me = _map.at
	_map.heading = -atan2(f.x, -f.z)
	_map.zoom = 0.30
	_map.offset = Vector2(0.62, 0.5)
	_map.set_route(g.gps_ahead())
	_map.dest = Vector2(g.dest.x, g.dest.z) if g.dest != null else Vector2.INF
	_map.gui_input.connect(_on_map)
	_map.resized.connect(_map.refresh)
	_sel = {}
	var v: VBoxContainer = m._panel(500 if Kit.big() else 470, "Mapa", summary(g.net))
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 10)
	v.add_child(_info)
	var c: VBoxContainer = m._scroll(v)
	for q in g.meets.list() + _jobs(g): _entry(c, q)
	for q in Goals.list(g.net): if q.kind == "race": _entry(c, q)
	if not g.online: for q in Goals.outlaws(): _entry(c, q)
	for t in g.net.meta.travel.size():
		var q: Dictionary = g.net.meta.travel[t]
		_entry(c, {"kind": "travel", "name": q.name, "pos": Vector3(q.pos[0], q.pos[1], q.pos[2]), "yaw": float(q.yaw)})
	for q in Goals.list(g.net): if q.kind != "race": _entry(c, q)
	v.add_child(Kit.button("Volver", m.back))
	_detail()
	_icons()
	_map.refresh.call_deferred()


## Los demás jugadores siguen moviéndose con el mapa abierto
func tick() -> void:
	if not is_instance_valid(_map) or not m.game is Roam or not m.game.online or Engine.get_process_frames() % 10 != 0: return
	_map.others = m.game.mate_dots()
	_map.refresh()


static func _jobs(g: Roam) -> Array: return g.jobs.list() if g.jobs else []


static func _all(g: Roam) -> Array: return Goals.list(g.net) + ([] if g.online else Goals.outlaws()) + g.meets.list() + _jobs(g)


func _entry(c: Container, q: Dictionary) -> void:
	var b := Kit.button(("  " + q.name), pick.bind(q, true), 21)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.alignment = BoxContainer.ALIGNMENT_END
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var won := Goals.medal(q.kind, q.name) if q.kind != "travel" else 0
	var tag: String = "Viaje" if q.kind == "travel" else (Goals.MEDAL[won] if won > 0 else Goals.KIND[q.kind])
	var week := not Weekly.about(q.kind, q.name).is_empty()
	var l := Kit.label(("Reto semanal" if week else tag) + "   ", 17, Season.COLOR[Season.of_week(Season.week())] if week else RoadMap.ICON[q.kind], "Bold")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	c.add_child(b)


func _icons() -> void:
	var g: Roam = m.game
	var l := []
	for t in g.net.meta.travel: l.append([Vector2(t.pos[0], t.pos[2]), "travel", 0, _sel.get("name", "") == t.name and _sel.kind == "travel"])
	for q in _all(g): l.append([Vector2(q.pos.x, q.pos.z), q.kind, Goals.medal(q.kind, q.name), _sel.get("name", "") == q.name and _sel.kind == q.kind])
	_map.icons = l


func pick(q: Dictionary, center := false) -> void:
	_sel = q
	if center: _map.at = Vector2(q.pos.x, q.pos.z)
	_icons()
	_detail()
	_map.refresh()


func _detail() -> void:
	var g: Roam = m.game
	for x in _info.get_children():
		_info.remove_child(x)
		x.queue_free()
	if _sel.is_empty():
		_info.add_child(Kit.flow(Kit.label("Elige un reto o un lugar, o toca el mapa para fijar un destino.", 20, Kit.DIM)))
		if g.dest != null: _info.add_child(Kit.button("Quitar el destino", func() -> void:
			g.set_dest(null)
			_map.dest = Vector2.INF
			_map.set_route(PackedVector3Array())
			_detail(), 24))
		return
	var kind: String = _sel.kind
	_info.add_child(Kit.label(_sel.name, 28, Kit.TXT, "Black"))
	if kind == "route":
		var i := int(_sel.i)
		var t := g.goals.trace_of(i)
		var km := 0.0
		for k in t.size() - 1: km += t[k].distance_to(t[k + 1])
		var gl := g.goals.goal_of(i)
		_info.add_child(Kit.label(Loc.f("Ruta contra el reloj · %.1f km", (km / 1000.0)), 20, Kit.DIM))
		_info.add_child(Kit.label(Loc.f("Oro %s  ·  Plata %s  ·  Bronce %s", [LapTimer.fmt(gl[2]).trim_suffix(".000"), LapTimer.fmt(gl[1]).trim_suffix(".000"), LapTimer.fmt(gl[0]).trim_suffix(".000")]), 19))
	elif kind == "race":
		var r := StreetData.find(_sel.id)
		_info.add_child(Kit.label(Loc.f("%s · %.1f km · %s%s", [KINDS[r.kind], r.km, Loc.n_of(int(r.rivals), "rival", "rivales"), " · de noche" if int(r.night) else ""]), 20, Kit.DIM))
	elif kind == "outlaw":
		var r := Outlaw.find(_sel.id)
		_info.add_child(Kit.label(Loc.f("Ilegal · %.1f km · %s", [r.km, "cara a cara" if Outlaw.duel(r) else Loc.f("%d rivales", int(r.rivals))]), 20, RoadMap.ICON.outlaw, "Bold"))
		var won := int(Outlaw.data().best.get(_sel.id, 0))
		_info.add_child(Kit.label(Loc.f("Ganada apostando %s", Career.fmt(int(Outlaw.STAKES[won - 1][0]))) if won > 0 else Loc.f("Sin ganar  ·  desde %s", Career.fmt(int(Outlaw.STAKES[0][0]))), 19))
	elif kind == "drag":
		_info.add_child(Kit.flow(Kit.label("Pasadas de 201, 402 y 805 metros con semáforo, y torneos por categorías.", 20, Kit.DIM)))
		var t := Drag.best_of(Career.car(int(g.cfg.uid)), 4) if not g.cfg.trial else []
		_info.add_child(Kit.label(Loc.f("Tu coche, en 402 m: %.3f s", float(t[0])) if t.size() else "Este coche no ha corrido todavía", 19))
	elif kind == "job":
		_info.add_child(Kit.label(Loc.f("%s  ·  %s", [Jobs.KIND[_sel.o.kind], Career.fmt(Jobs.pay(_sel.o))]), 20, JobPages.tint(_sel.o.kind), "Bold"))
		_info.add_child(Kit.flow(Kit.label(JobPages.place(_sel.o), 19, Kit.DIM)))
	elif kind == "meet":
		_info.add_child(Kit.label(Loc.f("%s  ·  quedan %d min", [Meets.title(_sel.o), ceili(g.meets.left() / 60.0)]), 20, RoadMap.ICON.meet.lightened(0.3), "Bold"))
		_info.add_child(Kit.flow(Kit.label(Loc.f("%s. %s.", [Meets.THEMES[_sel.o.theme][1], Meets.PLACES[_sel.o.place].at]), 19, Kit.DIM)))
	elif kind != "travel" and kind != "point":
		_info.add_child(Kit.label({"radar": "Pasa por el radar lo más rápido que puedas", "zone": "Mantén la media entre los dos puntos", "drift": "Derrapa sin parar dentro de la zona", "limit": Loc.f("Adelanta muy cerca de los demás, a más de %d km/h. Cada pasada seguida sube el multiplicador; un golpe lo devuelve a uno", int(LimitRun.SLOW))}[kind], 19, Kit.DIM))
		_info.add_child(Kit.label(Loc.f("Oro %d  ·  Plata %d  ·  Bronce %d%s", [int(_sel.goal[2]), int(_sel.goal[1]), int(_sel.goal[0]), " puntos" if kind in ["drift", "limit"] else " km/h"]), 19))
	if not kind in ["travel", "point", "meet", "job", "outlaw", "drag"]:
		var b := Goals.best(kind, _sel.name)
		_info.add_child(Kit.label((Loc.f("Tu marca: %s · %s", [Goals.show_value(kind, b), Goals.MEDAL[Goals.medal(kind, _sel.name)] if kind != "race" else ["sin ganar", "nivel Aficionados", "nivel Expertos", "nivel Leyendas"][Goals.medal(kind, _sel.name)]])) if b > 0.0 else "Sin marca todavía", 19, Kit.BEST if b > 0.0 else Kit.DIM))
	var wk := Weekly.about(kind, _sel.name)
	if not wk.is_empty(): _info.add_child(Kit.flow(Kit.label(Loc.f("Reto de la semana: %s%s.", [wk.text, Loc.t(", con un coche ") + Loc.t(wk.ask) if wk.ask != "" else ""]), 19, Season.COLOR[Season.of_week(Season.week())], "Bold")))
	var h := HBoxContainer.new()
	_info.add_child(h)
	var a := Kit.button("Guiarme", func() -> void:
		g.set_dest(_sel.pos)
		m.resume(), 24, not kind in ["travel", "route", "limit", "race", "meet", "job", "outlaw", "drag"])
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	if kind in ["race", "outlaw"]:
		var t := Kit.guarded("Ver carrera", g.engaged(), m.go.bind((page_race if kind == "race" else m.outlaw.page_race).bind(String(_sel.id))), 24, true)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
	if kind == "drag":
		var t := Kit.guarded("Ir a la pista", g.engaged(), m.go.bind(m.drag.page_strip), 24, true)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
	if kind == "job":
		var t := Kit.button("Ver encargo", m.go.bind(m.jobs.page_job.bind(_sel.o)), 24, true)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
	if kind in ["travel", "route", "meet", "limit"]:
		var goes: bool = kind in ["route", "limit"]
		var t := Kit.guarded("Empezar" if goes else "Viajar", "Con amigos no hay hora punta: pruébalo a solas" if kind == "limit" and g.online else g.engaged(), func() -> void:
			var xf := g.meets.gate(_sel.o) if kind == "meet" else g.goals.start_pose(int(_sel.i)) if goes else Transform3D(Basis(Vector3.UP, float(_sel.yaw)), _sel.pos)
			m.roam_travel(xf, int(_sel.i) if goes else -1), 24, true)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)


## El mapa que hay a la vista, si se está en su página
func map_open() -> Control:
	return _map if is_instance_valid(_map) and m.stack.size() and m.stack[-1].get_method() == "page_map" else null


func _on_map(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_drag = ev.pressed
			if ev.pressed: _moved = 0.0
			elif _moved < 12.0 and _touch.size() < 2: _tap(ev.position)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom(1.18, ev.position)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom(1.0 / 1.18, ev.position)
	elif ev is InputEventMouseMotion and _drag and _touch.size() < 2:
		_moved += ev.relative.length()
		_shift(ev.relative)
	elif ev is InputEventMagnifyGesture: _zoom(ev.factor, ev.position)
	elif ev is InputEventScreenTouch:
		if ev.pressed: _touch[ev.index] = ev.position
		else: _touch.erase(ev.index)
	elif ev is InputEventScreenDrag and _touch.has(ev.index):
		if _touch.size() == 2:      # pellizco
			var o: Vector2
			for k in _touch: if k != ev.index: o = _touch[k]
			_zoom(maxf(ev.position.distance_to(o), 1.0) / maxf((_touch[ev.index] as Vector2).distance_to(o), 1.0), (ev.position + o) * 0.5)
			_moved = 99.0
		_touch[ev.index] = ev.position


func _shift(d: Vector2) -> void:
	_map.at = (_map.at - d / _map.zoom).clamp(Vector2(-3200, -3200), Vector2(3200, 3200))
	_map.refresh()


func _zoom(k: float, p: Vector2) -> void:
	var w := _map.to_world(p)
	_map.zoom = clampf(_map.zoom * k, 0.11, 1.6)
	_map.at = (_map.at + w - _map.to_world(p)).clamp(Vector2(-3200, -3200), Vector2(3200, 3200))
	_map.refresh()


func _tap(p: Vector2) -> void:
	var g: Roam = m.game
	var best := {}
	var bd := 26.0
	for t in g.net.meta.travel:
		var d := _map.to_screen(Vector2(t.pos[0], t.pos[2])).distance_to(p)
		if d < bd:
			bd = d
			best = {"kind": "travel", "name": t.name, "pos": Vector3(t.pos[0], t.pos[1], t.pos[2]), "yaw": float(t.yaw)}
	for q in _all(g):
		var d := _map.to_screen(Vector2(q.pos.x, q.pos.z)).distance_to(p)
		if d < bd:
			bd = d
			best = q
	if not best.is_empty():
		pick(best)
		return
	var w := _map.to_world(p)
	var h := g.net.locate(Vector3(w.x, 30.0, w.y), 300.0)
	if h.is_empty():
		m.toast("Ahí no llega ninguna carretera")
		return
	var at: Vector3 = h[0].point(h[1])
	g.set_dest(at)
	_map.dest = Vector2(at.x, at.z)
	_map.set_route(g.net.trace(g.net.route(g.player.global_position, at, -g.player.global_basis.z), 10.0))
	pick({"kind": "point", "name": h[0].name, "pos": at})
