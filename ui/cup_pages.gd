class_name CupPages
extends RefCounted
## Competiciones: campeonatos, resistencia, eventos especiales y pruebas de habilidad. Reglas y premios están en Cups y Skill.
const TABS := [["champ", "Campeonatos"], ["group", "Por grupos"], ["moto", "Motos"], ["endu", "Resistencia"], ["event", "Especiales"], ["skill", "Pruebas"], ["drift", "Derrape"], ["drag", "Aceleración"]]
const RULES := {Cups.ELIM: "Eliminación", Cups.CHASE: "Persecución", Cups.DUEL: "Duelo", Cups.TEAM: "Por equipos", Cups.LEAD: "Rey de la pista", Cups.CLOCK: "Contra el reloj"}
const HOW := {Cups.ELIM: "Cada vez que el grupo pasa por meta, el último se va a casa. Gana el que queda.",
	Cups.CHASE: "Salen de uno en uno, del más lento al más rápido, y tú el último. Si todos corrieran perfecto, llegaríais juntos.",
	Cups.DUEL: "Tú y otro. Nada más.",
	Cups.TEAM: "Naranjas contra azules. El primero suma tantos puntos como coches hay, el segundo uno menos, y así hasta el último. Cobra el equipo que más junta.",
	Cups.LEAD: "Gana quien más tiempo va en cabeza, no quien llega antes. Al que va primero el motor le afloja poco a poco, hasta un 10 %; al perder el puesto se recupera.",
	Cups.CLOCK: "Cada piloto tiene unos segundos, y cada sector le da más. Lo que se gana encoge en cada sector. A cero, fuera: gana el que más aguanta. Atajar cuesta 3 s."}
var m: Control
var tab := 0
var level := -1          ## nivel elegido para la próxima inscripción
var ride := 0            ## con qué coche tuyo se derrapa (0 = el prestado)
var _last := {}          ## resultado de la última prueba de habilidad


func _init(main: Control) -> void:
	m = main


# --- Lista ---------------------------------------------------------------------------------------------------------------
func page_cups() -> void:
	var w := minf(1500.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe())
	var v: VBoxContainer = m._panel(w, "Competiciones")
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
	if TABS[tab][0] == "skill": _skills(c, w)
	elif TABS[tab][0] == "drift": _drifts(c, w)
	elif TABS[tab][0] == "group": _groups(c, w)
	elif TABS[tab][0] == "drag": m.drag.fill(c)
	else:
		var g := _grid(c, w)
		if TABS[tab][0] == "event":
			for d in [Cups.daily(Cups.day_key()), Cups.weekly(Cups.week_key())]: g.add_child(_card(d))
		for d in Cups.of_kind(TABS[tab][0]): g.add_child(_card(d))
	v.add_child(Kit.button("Volver", m.back))


## Copas de un modelo, de una casa y por caballos. Delante, las que se pueden correr con lo que hay en el garaje.
func _groups(c: VBoxContainer, w: float) -> void:
	c.add_child(Kit.flow(Kit.label("Parrillas de coches parecidos. En las de un solo modelo la organización pone los neumáticos y la preparación: todos llevan exactamente lo mismo y no gastas ruedas ni reparaciones.", 21, Kit.DIM)))
	for s in CupGroups.SECTIONS:
		c.add_child(Kit.label(s[1], 18, Kit.ACC, "Bold"))
		var g := _grid(c, w)
		var l := CupGroups.of(s[0]).map(func(d: Dictionary) -> Array: return [d, _mine(d)])
		for q in l.filter(func(x: Array) -> bool: return x[1] != "") + l.filter(func(x: Array) -> bool: return x[1] == ""):
			var d: Dictionary = q[0]
			var st := _status(d)
			g.add_child(_tile(_tag(d) if q[1] == "" else Loc.f("Tienes coche · %s", q[1]), st[0], st[1], d.name, d.about, Cups.terms(d), Cups.best(d.id) == 1, m.go.bind(page_cup.bind(d.id))))


## Primer coche del garaje que entra en esa copa ("" si ninguno)
func _mine(d: Dictionary) -> String:
	for q in Career.garage(): if Cups.why_not(d, q, 0) == "": return VehicleSpec.peek(q.id).model
	return ""


func _grid(c: Container, w: float) -> GridContainer:
	var g := GridContainer.new()
	g.columns = maxi(1, int((w - 60.0) / 560.0))
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(g)
	return g


## Tarjeta-botón: etiqueta y estado arriba, nombre, descripción y una línea de datos
func _tile(tag: String, status: String, scol: Color, name_: String, about: String, foot: String, done: bool, cb: Callable) -> Button:
	var b := Kit.button("", cb, 20)
	b.tooltip_text = name_
	b.custom_minimum_size = Vector2(0, 208)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if done: b.add_theme_stylebox_override("normal", Kit.box(Color(Kit.OK, 0.10), 6, Color(Kit.OK, 0.35), 18))
	var mg := MarginContainer.new()
	mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + s, 16)
	b.add_child(mg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	mg.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var t := Kit.label(Loc.up(tag), 17, Kit.ACC, "Bold")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	h.add_child(Kit.label(status, 18, scol, "Bold"))
	v.add_child(CircuitPages._fit(Kit.label(name_, 26, Kit.TXT, "Black")))
	var a := Kit.flow(Kit.label(about, 18, Kit.DIM))
	a.size_flags_vertical = Control.SIZE_EXPAND_FILL
	a.max_lines_visible = 3
	a.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(a)
	v.add_child(CircuitPages._fit(Kit.label(foot, 18, Kit.TXT, "Bold")))
	CircuitPages._mute(mg)
	return b


func _status(d: Dictionary) -> Array:
	var a := Cups.active(d.id)
	if not a.is_empty(): return [Loc.f("En curso · ronda %d de %d", [int(a.round) + 1, d.rounds.size()]) if d.rounds.size() > 1 else "Inscrito", Color(1.0, 0.72, 0.2)]
	if d.kind == "dated": return ["Cobrado", Kit.OK] if Cups.dated_done(d.id) else [Loc.f("Premio %s", Career.fmt(int(d.prize))), Kit.TXT]
	var b := Cups.best(d.id)
	if b == 1: return ["Ganado" if not Cups.series(d) else "Campeón", Kit.OK]
	if b > 0 and b < 99: return [Loc.f("Tu mejor puesto: %dº", b), Kit.DIM]
	return [Loc.f("Premio %s", Career.fmt(int(d.prize))), Kit.TXT]


func _tag(d: Dictionary) -> String:
	if RULES.has(Cups.rule(d)): return RULES[Cups.rule(d)]
	if Cups.series(d): return Loc.f("%d rondas", d.rounds.size())
	if d.kind == "endu": return Loc.f("Resistencia · %d %s", [int(d.stops), "parada" if int(d.stops) == 1 else "paradas"])
	return "Carrera"


func _card(d: Dictionary) -> Control:
	var st := _status(d)
	var foot := Cups.terms(d)
	if d.has("gift"): foot += Loc.f("  ·  %s de premio", VehicleSpec.peek(d.gift).noun())
	return _tile(_tag(d), st[0], st[1], d.name, d.about, foot, Cups.best(d.id) == 1 or d.kind == "dated" and Cups.dated_done(d.id), m.go.bind(page_cup.bind(d.id)))


# --- Ficha de una competición --------------------------------------------------------------------------------------------
func page_cup(id: String) -> void:
	var d := Cups.by_id(id)
	var a := Cups.active(id)
	var rw := 660.0 if m.size.x > 1560.0 else 570.0
	var lw := minf(880.0, m.size.x - rw - 3.0 * m.margin() - 2.0 * m._safe())
	var v: VBoxContainer = m._panel(lw, d.name, d.about)
	var c: VBoxContainer = m._scroll(v)
	if HOW.has(Cups.rule(d)):
		c.add_child(Kit.flow(Kit.label(HOW[Cups.rule(d)], 21, Kit.TXT)))
		m._gap(c, 10)
	if a.is_empty(): _calendar(c, d, -1)
	else:
		_standings(c, d, a, [])
		m._gap(c, 10)
		_calendar(c, d, int(a.round))
	var r: VBoxContainer = m._panel(rw, "Inscripción" if a.is_empty() else "En curso", "", true)
	var rc: VBoxContainer = m._scroll(r)
	m._fact(rc, "Requisitos" if Cups.loan(d) == "" else "Coche", VehicleSpec.peek(Cups.loan(d)).display_name() if Cups.loan(d) != "" else "")
	if Cups.loan(d) == "": rc.add_child(Kit.flow(Kit.label(Cups.terms(d), 22, Kit.TXT, "Bold")))
	m._fact(rc, "Rivales", str(int(d.rivals)) if not d.has("rival") else VehicleSpec.peek(d.rival).display_name())
	if int(d.get("stops", 0)) > 0: m._fact(rc, "Paradas obligatorias", Loc.f("%d · o +60 s cada una", int(d.stops)) if m.size.x > 1560.0 else str(int(d.stops)))
	if d.kind == "dated": m._fact(rc, "Premio por ganar", "ya cobrado" if Cups.dated_done(id) else Career.fmt(int(d.prize)), Kit.DIM if Cups.dated_done(id) else Kit.OK)
	else: m._fact(rc, "Premio 1º / 2º / 3º" if m.size.x > 1560.0 else "Premios", " / ".join([1, 2, 3].map(func(p: int) -> String: return Career.fmt(Cups.payout(d, p)).trim_suffix(" Cr"))) + Loc.t(" Cr"), Kit.OK)
	if d.has("gift") and Cups.best(id) != 1: m._fact(rc, "Si ganas, te llevas" if m.size.x > 1560.0 else "Y te llevas", VehicleSpec.peek(d.gift).display_name(), Kit.OK)
	if Cups.best(id) > 0 and Cups.best(id) < 99: m._fact(rc, "Tu mejor puesto", Loc.f("%dº", Cups.best(id)), Kit.BEST)
	if a.is_empty() and not d.has("level"):
		if level < 0: level = int(Settings.data.difficulty)
		rc.add_child(Kit.row("Nivel de los rivales", Kit.option(RaceSession.DIFF.map(func(q: Array) -> String: return q[0]), level, func(i: int) -> void: level = i, 220)))
	else: m._fact(rc, "Nivel de los rivales", RaceSession.DIFF[int(a.get("level", d.get("level", 1)))][0])
	var why := ""
	if Cups.loan(d) == "": why = _garage(rc, d)
	var go_txt := "Inscribirme y correr" if a.is_empty() else (Loc.f("Correr la ronda %d", (int(a.round) + 1)) if d.rounds.size() > 1 else "Correr")
	var b := Kit.guarded(go_txt, why, func() -> void:
		if Cups.active(id).is_empty(): Cups.enter(id, maxi(level, 0))
		play(id), 28)
	b.set_meta("starts", true)
	r.add_child(b)
	if not a.is_empty(): r.add_child(Kit.button("Abandonar", _confirm_quit.bind(id), 22))
	v.add_child(Kit.button("Volver", m.back))


## Coches del garaje: los que valen se pueden elegir aquí mismo. Devuelve por qué no puede correr el coche en uso.
func _garage(c: VBoxContainer, d: Dictionary) -> String:
	m._gap(c, 6)
	c.add_child(Kit.label("CON QUÉ MOTO" if d.get("bike", false) else "CON QUÉ COCHE", 18, Kit.ACC, "Bold"))
	var why := "Necesitas una moto" if d.get("bike", false) else "Necesitas un coche"
	var any := false
	for q in Career.garage():
		var ix := Perf.index(Career.spec_of(q), m.track_ref)
		var w := Cups.why_not(d, q, ix)
		var on: bool = int(q.uid) == int(SaveGame.data.current)
		if on: why = w
		if w != "" and not on: continue
		any = any or w == ""
		var lb := Kit.list_button(on, func() -> void:
			Career.select(int(q.uid))
			if m.show3d: m.show3d.show_current()
			m._rebuild(), 64.0 if Kit.big() else 54.0)
		c.add_child(lb[0])
		var l := CircuitPages._fit(Kit.label(VehicleSpec.peek(q.id).display_name(), 22, Kit.TXT if w == "" else Kit.BAD, "Bold"))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb[1].add_child(l)
		var bd := Kit.badge(ix, 18)
		bd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		CircuitPages._mute(bd)
		lb[1].add_child(bd)
	if not any:
		var some := Cups.eligible(d).filter(func(id: String) -> bool: return not Career.owns(id))
		some.sort_custom(func(x: String, y: String) -> bool: return VehicleSpec.peek(x).price < VehicleSpec.peek(y).price)
		if d.get("filter", {}).has("model"):
			var id: String = d.filter.model
			c.add_child(Kit.flow(Kit.label(Loc.f("Hace falta este modelo: %s (%s).", [VehicleSpec.peek(id).display_name(), Career.fmt(VehicleSpec.peek(id).price)]), 20, Kit.DIM)))
			c.add_child(Kit.button("Ver la moto" if d.get("bike", false) else "Ver el coche", m.go.bind(m.dealer.page_car.bind(id)), 22))
			return why
		if some.size(): c.add_child(Kit.flow(Kit.label(Loc.f("Valen, por ejemplo: %s.", Loc.list(some.slice(0, 3).map(func(id: String) -> String: return Loc.f("%s (%s)", [VehicleSpec.peek(id).display_name(), Career.fmt(VehicleSpec.peek(id).price)])))), 20, Kit.DIM)))
		c.add_child(Kit.button("Ir al concesionario", m.go.bind(m.dealer.page_hall.bind(d.get("bike", false))), 22))
	return why


func _calendar(c: VBoxContainer, d: Dictionary, now: int) -> void:
	c.add_child(Kit.label("CALENDARIO" if d.rounds.size() > 1 else "LA CARRERA", 18, Kit.ACC, "Bold"))
	for i in d.rounds.size():
		var r: Array = d.rounds[i]
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACC, 0.18) if i == now else Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 12))
		c.add_child(p)
		var h := HBoxContainer.new()
		p.add_child(h)
		var mp := MiniMap.new()
		mp.info = Circuits.info(r[0])
		mp.custom_minimum_size = Vector2(92, 62)
		h.add_child(mp)
		var b := VBoxContainer.new()
		b.add_theme_constant_override("separation", 0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		b.add_child(CircuitPages._fit(Kit.label(Circuits.info(r[0]).name, 23, Kit.TXT if i >= now else Kit.DIM, "Bold")))
		var laps: int = int(d.rivals) if Cups.rule(d) == Cups.ELIM else int(r[1])
		var far := "hasta que se acabe el tiempo" if Cups.rule(d) == Cups.CLOCK else Career.n_of(laps, "vuelta", "vueltas")
		b.add_child(Kit.label(Loc.f("%s · %s · %s", [far, Loc.low(Atmosphere.W_NAMES[int(r[2])]), Kit.hhmm(float(r[3]))]), 19, Kit.DIM))
		if i < now:
			var ok := Kit.label("Corrida", 20, Kit.OK, "Bold")
			ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(ok)


## Clasificación. gained: puntos de cada piloto en la última ronda
func _standings(c: VBoxContainer, d: Dictionary, a: Dictionary, gained: Array) -> void:
	if d.rounds.size() < 2: return
	c.add_child(Kit.label(Loc.f("CLASIFICACIÓN · %d DE %d RONDAS", [int(a.round), d.rounds.size()]), 18, Kit.ACC, "Bold"))
	var o := Cups.table(a)
	for i in o.size():
		var who: int = o[i]
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACC, 0.24) if who == 0 else Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 9))
		c.add_child(p)
		var h := HBoxContainer.new()
		p.add_child(h)
		var car := "" if who == 0 else VehicleSpec.peek(a.field[who - 1].id).display_name()
		for q in [[str(i + 1), 44, "Black", Kit.TXT], [Cups.driver(a, who), 190, "Bold", Kit.TXT], [car, 0, "Medium", Kit.DIM], [Loc.f("+%d", int(gained[who])) if gained.size() > who and int(gained[who]) > 0 else "", 60, "Medium", Kit.OK], ["%d" % int(a.pts[who]), 60, "Black", Kit.TXT]]:
			var l := Kit.label(q[0], 23, q[3], q[2])
			l.custom_minimum_size.x = q[1]
			if int(q[1]) == 0:
				CircuitPages._fit(l)
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			elif q[1] == 60: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			h.add_child(l)


func _confirm_quit(id: String) -> void:
	m.go(func() -> void:
		var v: VBoxContainer = m._panel(620, "¿Abandonar?", "Se pierden los puntos de esta edición. Podrás volver a inscribirte cuando quieras.")
		m._gap(v)
		v.add_child(Kit.button("Seguir compitiendo", m.back, 30, true))
		v.add_child(Kit.button("Abandonar la competición", func() -> void:
			Cups.quit(id)
			m.back(), 30))
		m._gap(v))


# --- Correr --------------------------------------------------------------------------------------------------------------
## Empieza la ronda pendiente, desde los menús o desde los resultados de la anterior
func play(id: String) -> void:
	var d := Cups.by_id(id)
	if Cups.loan(d) == "":
		var car := Career.current()
		if Cups.why_not(d, car, Perf.index(Career.spec_of(car), m.track_ref) if not car.is_empty() else 0) != "":
			m.leave_game(pages(id))      # entre rondas se ha quedado sin coche válido: a la ficha, que explica por qué
			return
	m.play(Cups.config(id))


## Páginas a las que se vuelve al salir de una competición
func pages(id: String) -> Array:
	var l := [m.page_home, page_cups]
	if not Drift.by_id(id).is_empty(): l.append(page_drift.bind(id))
	elif Skill.by_id(id).is_empty() and not Cups.by_id(id).is_empty(): l.append(page_cup.bind(id))
	return l


## Después de los premios: cómo queda la clasificación y qué viene ahora
func page_after() -> void:
	m._dim()
	var s: RaceSession = m.game.session
	var id := s.cup
	var d := Cups.by_id(id)
	var res: Dictionary = s.reward.cup
	var fin := int(res.final)
	var a: Dictionary = res.done if res.has("done") else Cups.active(id)
	var ttl := d.name as String
	if fin == 1: ttl = "¡Campeón!" if Cups.series(d) else "¡Ganado!"
	elif fin > 0 and fin < 99: ttl = Loc.f("Terminas %dº", fin)
	elif fin == 99: ttl = "Sin clasificar"
	var v: VBoxContainer = m._panel(minf(980.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), ttl, d.name if fin > 0 else Loc.f("Ronda %d de %d completada", [int(a.round), d.rounds.size()]))
	var c: VBoxContainer = m._scroll(v)
	for l in res.lines: m._fact(c, l[0], "+" + Career.fmt(int(l[1])) if int(l[1]) > 0 else "", Kit.OK)
	_standings(c, d, a, res.points)
	if fin == 0:
		m._gap(c, 8)
		var n: Array = d.rounds[int(a.round)]
		m._fact(c, "Siguiente", Loc.f("%s · %s · %s", [Circuits.info(n[0]).name, Career.n_of(int(n[1]), "vuelta", "vueltas"), Loc.low(Atmosphere.W_NAMES[int(n[2])])]))
		m._fact(c, "Sales", Loc.f("%dº, con la parrilla invertida", (Cups.config(id).order.find(0) + 1)))
	var h := HBoxContainer.new()
	v.add_child(h)
	var l := [Kit.button("Siguiente ronda", play.bind(id), 27, true)] if fin == 0 else [Kit.button("Volver a correrla", func() -> void:
		Cups.enter(id, int(m.game.cfg.difficulty))
		play(id), 27, fin != 1)]
	l.append(Kit.button("Salir a competiciones", func() -> void: m.leave_game(pages(id)), 27, fin == 1))
	for b in l:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)


# --- Pruebas de habilidad ------------------------------------------------------------------------------------------------
func _skills(c: VBoxContainer, w: float) -> void:
	c.add_child(Kit.flow(Kit.label("Ejercicios cortos con coche prestado. Cada medalla nueva se paga una vez, y con un bronce en las cuatro de un grupo te llevas su licencia.", 21, Kit.DIM)))
	for g in Skill.GROUPS.size():
		var l := Skill.group(g)
		var n := l.filter(func(d: Dictionary) -> bool: return Skill.medal(d.id) > 0).size()
		c.add_child(Kit.label(Loc.f("%s · %d de %d%s", [Loc.up(Skill.GROUPS[g][0]), n, l.size(), "" if Career.has_licence(Skill.GROUPS[g][1]) else Loc.f(" · PREMIO: LICENCIA %s", Skill.GROUPS[g][1])]), 18, Kit.ACC, "Bold"))
		var gr := _grid(c, w)
		for d in l:
			var k := Skill.medal(d.id)
			gr.add_child(_tile(VehicleSpec.peek(d.car).display_name(), Career.MEDALS[k - 1][0] if k > 0 else "Sin medalla", _medal_col(k), d.name, d.how,
				Loc.f("Oro %s · Plata %s · Bronce %s", [Skill.label(d, d.goal[2]), Skill.label(d, d.goal[1]), Skill.label(d, d.goal[0])]) if k == 0 else Loc.f("Tu marca: %s  ·  %s", [Skill.label(d, Skill.best(d.id)), "oro conseguido" if k == 3 else Loc.f("para %s, %s", [Loc.low(Career.MEDALS[k][0]), Skill.label(d, d.goal[k])])]), k == 3, func() -> void: m.play(Skill.config(d.id))))
			gr.get_child(-1).set_meta("starts", true)


# --- Pruebas de derrape --------------------------------------------------------------------------------------------------
func _drifts(c: VBoxContainer, w: float) -> void:
	c.add_child(Kit.flow(Kit.label("Puntúan el ángulo y la velocidad. Encadena sin enderezar, cambia de lado y pisa las zonas pintadas para subir el multiplicador; un trompo o un golpe tira la cadena. Todos llevan el mismo kit de giro y de goma trasera.", 21, Kit.DIM)))
	if Drift.chain() > 0: c.add_child(Kit.label(Loc.f("Tu mejor cadena: %s puntos", DriftRun.points(Drift.chain())), 21, Kit.BEST, "Bold"))
	for g in Drift.GROUPS.size():
		var l := Drift.group(g)
		var n := l.filter(func(d: Dictionary) -> bool: return Skill.medal(d.id) > 0).size()
		c.add_child(Kit.label(Loc.f("%s · %d de %d%s", [Loc.up(Drift.GROUPS[g]), n, l.size(), Loc.f(" · CON PLATA EN LAS NUEVE: %s", Loc.up(VehicleSpec.peek(Drift.GIFT).display_name())) if g == 0 and Drift.count(2) < Drift.LIST.size() else ""]), 18, Kit.ACC, "Bold"))
		var gr := _grid(c, w)
		for d in l:
			var k := Skill.medal(d.id)
			gr.add_child(_tile(Circuits.info(d.track).name, Career.MEDALS[k - 1][0] if k > 0 else "Sin medalla", _medal_col(k), d.name, d.how,
				Loc.f("Oro %s · Plata %s · Bronce %s", [DriftRun.points(d.goal[2]), DriftRun.points(d.goal[1]), DriftRun.points(d.goal[0])]) if k == 0 else Loc.f("Tu marca: %s  ·  %s", [DriftRun.points(Skill.best(d.id)), VehicleSpec.peek(Drift.record(d.id).car).display_name()]), k == 3, m.go.bind(page_drift.bind(d.id))))


func page_drift(id: String) -> void:
	var d := Drift.by_id(id)
	var v: VBoxContainer = m._panel(minf(860.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), d.name, d.how)
	var c: VBoxContainer = m._scroll(v)
	var k := Skill.medal(id)
	m._fact(c, "Dónde", Loc.f("%s · %d m · %s", [Circuits.info(d.track).name, int(d.d), Loc.low(Atmosphere.W_NAMES[int(d.weather)])]))
	for i in [2, 1, 0]: m._fact(c, Career.MEDALS[i][0], Loc.f("%s puntos%s", [DriftRun.points(d.goal[i]), "" if k > i else Loc.f("  ·  +%s", Career.fmt(int(Drift.PRIZE[d.g][i])))]), _medal_col(i + 1) if k > i else Kit.DIM)
	var q := Drift.record(id)
	if not q.is_empty(): m._fact(c, "Tu marca", Loc.f("%s · %s", [DriftRun.points(float(q.best)), VehicleSpec.peek(q.car).display_name()]), Kit.BEST)
	m._gap(c, 8)
	c.add_child(Kit.label("CON QUÉ COCHE", 18, Kit.ACC, "Bold"))
	if ride > 0 and Drift.why_not(Career.car(ride)) != "": ride = 0
	c.add_child(WorkPages.line(ride == 0, _ride.bind(0), VehicleSpec.peek(d.car).display_name(), "Te lo prestan, ya preparado", "Prestado"))
	for o in Career.garage():
		var why := Drift.why_not(o)
		var b := WorkPages.line(ride == int(o.uid), _ride.bind(int(o.uid)), VehicleSpec.peek(o.id).display_name(), why if why != "" else "Con tus mejoras. No se gasta ni se daña", Loc.f("%d CV", roundi(Career.spec_of(o).peak_power().x)), Kit.DIM if why != "" else Kit.TXT)
		b.disabled = why != ""
		c.add_child(b)
	var b0 := Kit.button("Empezar", func() -> void: m.play(Drift.config(id, ride)), 30, true)
	b0.set_meta("starts", true)
	v.add_child(b0)
	v.add_child(Kit.button("Volver", m.back))


func _ride(uid: int) -> void:
	ride = uid
	m._rebuild()


## Lo que dice el juez de una bajada
func _judge(c: VBoxContainer, r: Dictionary) -> void:
	m._fact(c, "Mejor cadena", Loc.f("%s · hasta ×%s", [DriftRun.points(float(r.chain)), String.num(float(r.top), 1).replace(".", ",")]), Kit.ACC)
	m._fact(c, "Zonas y cambios de lado", Loc.f("%d de %d · %d", [int(r.clips), int(r.zones), int(r.links)]))
	m._fact(c, "De media", Loc.f("%d° a %d km/h", [roundi(float(r.angle)), roundi(float(r.speed))]))
	if float(r.lost) >= 1.0: m._fact(c, "Puntos perdidos", DriftRun.points(float(r.lost)), Kit.BAD)
	var n: Array = r.notes
	m._fact(c, "El juez", Loc.f("Ángulo %s · Línea %s · Continuidad %s", n.map(func(x: float) -> String: return String.num(x, 1).replace(".", ","))))


static func _medal_col(k: int) -> Color:
	return [Kit.DIM, Color(0.86, 0.55, 0.32), Color(0.80, 0.84, 0.90), Color(1.0, 0.80, 0.25)][k]


func skill_done(r: Dictionary) -> void:
	_last = r
	m.stack.clear()
	m.go(page_skill_result)


func page_skill_result() -> void:
	m._dim()
	var r := _last
	var d := Skill.by_id(r.id)
	var k := int(r.get("medal", 0))
	var v: VBoxContainer = m._panel(720, "No vale" if not r.ok else (Loc.f("Medalla de %s", Loc.low(Career.MEDALS[k - 1][0])) if k > 0 else "Sin medalla"), d.name)
	var c: VBoxContainer = m._scroll(v)
	if not r.ok: c.add_child(Kit.flow(Kit.label(r.why + ".", 26, Color(1.0, 0.72, 0.2), "Bold")))
	else: m._fact(c, "Tu marca", Skill.label(d, float(r.value)), _medal_col(k) if k > 0 else Kit.TXT)
	if r.has("notes"): _judge(c, r)
	if r.ok and float(r.old) > 0.0: m._fact(c, "Mejor marca anterior", Skill.label(d, float(r.old)), Kit.BEST if not r.best else Kit.DIM)
	for i in [2, 1, 0]: m._fact(c, Career.MEDALS[i][0], Skill.label(d, d.goal[i]), _medal_col(i + 1) if k > i else Kit.DIM)
	for l in r.get("lines", []): m._fact(c, l[0], "+" + Career.fmt(int(l[1])) if int(l[1]) > 0 else "", Kit.OK)
	var h := HBoxContainer.new()
	v.add_child(h)
	for b in [m.replays.button(28, "carrera", "Ver repetición"), Kit.button("Otra vez", again, 28, k < 3), Kit.button("Más pruebas", func() -> void: m.leave_game(pages(r.id)), 28, k == 3)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)


## Repite sin volver a cargar nada
func again() -> void:
	m.resume()
	m.game.skill.restart()
