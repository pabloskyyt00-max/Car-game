class_name TeamPages
extends RefCounted
## Equipo de rally: fundarlo o entrar con un código, la caja y las mejoras, los pilotos y el rally de la semana. Las reglas están en Team.
var m: Control
var _dirty := false
var _name := ""
var _code := ""
var _alias := ""
var _c1 := 6
var _c2 := 1
var _gift := 2


func _init(main: Control) -> void:
	m = main
	Cloud.team_changed.connect(func() -> void: _dirty = true)
	Cloud.team_said.connect(func(t: String) -> void: m.toast(t))


func tick() -> void:
	if not _dirty: return
	_dirty = false
	if m.game == null and m.stack.size() and m.stack[-1].is_valid() and (m.stack[-1].get_object() == self or (m.stack[-1] == m.rally.page_rally and RallyPages.TABS[m.rally.tab][0] == "team")): m._rebuild()


func _open() -> void:
	m.rally.tab = 2
	m.stack = [m.page_home, m.rally.page_rally]
	m._rebuild()


## Pide algo y cuenta cómo ha ido; al acabar vuelve a la pestaña del equipo
func _do(que: String, x := {}, cost := 0, what := "", done := "") -> void:
	var why: String = await Team.ask(que, x, cost, what)
	if why != "": m.toast(why)
	elif done != "": m.toast(done)
	if why == "" and m.game == null and m.stack.size() and m.stack[-1].get_object() == self: _open()


# --- Pestaña del equipo ---------------------------------------------------------------------------------------------------
func fill(c: VBoxContainer, v: VBoxContainer) -> void:
	if not Cloud.on():
		c.add_child(Kit.label("Tu propio equipo de rally", 28, Kit.TXT, "Black"))
		c.add_child(Kit.flow(Kit.label("Hasta cuatro amigos con una caja común: mecánicos más rápidos, inscripciones y recambios más baratos para todos, y un rally cada semana contra otros equipos.", 23)))
		c.add_child(Kit.flow(Kit.label("Para saber quién es quién hace falta una cuenta en la nube. Es una clave que se crea sola: sin correo ni contraseña.", 22, Kit.DIM)))
		if Cloud.exists(): v.add_child(Kit.button("Crear la cuenta o entrar en la mía", m.go.bind(m.saves.page_saves), 27, true))
		return
	if Team.age() > 20.0 and not Team.busy: Team.refresh()
	if Team.live.is_empty():
		m._gap(c)
		c.add_child(Kit.flow(Kit.label("Buscando tu equipo…" if Team.busy else Team.note, 26, Kit.TXT, "Bold")))
		if Team.mine(): c.add_child(Kit.flow(Kit.label(Loc.f("Mientras no haya conexión, las mejoras de %s siguen valiendo.", Team.data().name), 21, Kit.DIM)))
		if not Team.busy: c.add_child(Kit.button("Reintentar", Team.refresh, 25))
		return
	if Team.team().is_empty(): _none(c)
	else: _team(c)


func _none(c: VBoxContainer) -> void:
	if Team.data().pend.size(): c.add_child(Kit.flow(Kit.label("Hay un equipo pagado que aún no ha llegado al servidor. Se vuelve a intentar al entrar aquí.", 21, RallyPages.WARN)))
	var q: Array = m.rally._box()
	c.add_child(q[0])
	q[1].add_child(Kit.label("Fundar un equipo", 28, Kit.TXT, "Black"))
	q[1].add_child(Kit.flow(Kit.label("Tuyo y de hasta tres amigos más, con vuestro nombre y vuestros colores. Empieza con 150.000 Cr en la caja.", 21, Kit.DIM)))
	q[1].add_child(Kit.button(Loc.f("Fundar mi equipo · %s", Career.fmt(Team.PRICE)), m.go.bind(page_found), 25, true))
	q = m.rally._box()
	c.add_child(q[0])
	q[1].add_child(Kit.label("Entrar en el de un amigo", 28, Kit.TXT, "Black"))
	q[1].add_child(Kit.flow(Kit.label("Con el código de ocho letras que te pase. Entrar es gratis.", 21, Kit.DIM)))
	var h := HBoxContainer.new()
	h.add_child(m.net._field(_code, "Código", 12, func(t: String) -> void: _code = t, 260))
	h.add_child(Kit.button("Entrar", _join, 26))
	q[1].add_child(h)
	_week(c, false)


func _join() -> void:
	if Cloud.clean(_code).length() != 8:
		m.toast("El código del equipo tiene ocho letras y números")
		return
	m.safety.gate(_do.bind("entrar", {"codigo": _code, "apodo": String(Settings.data.net_name)}, 0, "", "Ya estás en el equipo"))


func _team(c: VBoxContainer) -> void:
	var t := Team.team()
	var wide: bool = m.rally._w() > 1300.0
	if Team.data().pend.size(): c.add_child(Kit.flow(Kit.label("Una aportación no ha llegado todavía. Se envía sola en cuanto haya conexión.", 21, RallyPages.WARN)))
	var top := HBoxContainer.new()
	c.add_child(top)
	top.add_child(swatch(int(t.c1), int(t.c2), 46.0))
	var nm := CircuitPages._fit(Kit.label(t.nombre, 34, Kit.TXT, "Black"))
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	if t.get("oculto", false): c.add_child(Kit.flow(Kit.label("Varias personas han denunciado el nombre del equipo y los demás no lo ven. Quien lo lleva puede poner otro.", 22, Kit.BAD, "Bold")))
	top.add_child(Kit.label(Loc.f("Caja  %s", Career.fmt(int(t.caja))), 27, Kit.OK, "Black"))
	var a: Variant = t.get("anterior")
	if a is Dictionary and int(a.n) == int(Team.week().n) - 1:
		c.add_child(Kit.flow(Kit.label(Loc.f("La semana pasada: %s. %s a la caja.", [Loc.f("%dº de %s", [int(a.puesto), Career.n_of(int(a.total), "equipo", "equipos")]) if int(a.puesto) > 0 else "no acabasteis los tres tramos", Career.fmt(int(a.premio))]), 22, Kit.BEST, "Bold")))
	var box: Container = HBoxContainer.new() if wide else VBoxContainer.new()
	box.add_theme_constant_override("separation", 26)
	c.add_child(box)
	var l := VBoxContainer.new()
	var r := VBoxContainer.new()
	for x: VBoxContainer in [l, r]:
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		x.size_flags_stretch_ratio = 1.0
		x.custom_minimum_size.x = 100
		box.add_child(x)
	_week(l, true)
	_crew(r, t)
	_perks(r, t)


## Dos colores en diagonal: la chapa del equipo
static func swatch(c1: int, c2: int, h: float) -> Control:
	var p := Control.new()
	p.custom_minimum_size = Vector2(h * 1.3, h)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.draw.connect(func() -> void:
		var s := p.size
		p.draw_rect(Rect2(Vector2.ZERO, s), (Look.COLORS[clampi(c1, 0, 19)][1] as Color).linear_to_srgb())
		p.draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.62, 0), Vector2(s.x, 0), s, Vector2(s.x * 0.34, s.y)]), (Look.COLORS[clampi(c2, 0, 19)][1] as Color).linear_to_srgb()))
	return p


func _crew(c: VBoxContainer, t: Dictionary) -> void:
	c.add_child(Kit.label(Loc.f("PILOTOS · %d de %d", [t.pilotos.size(), Team.CREW]), 18, Kit.ACC, "Bold"))
	for p in t.pilotos:
		var me: bool = int(p.hueco) == int(t.yo)
		var q := PanelContainer.new()
		q.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACC, 0.24) if me else Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 10))
		c.add_child(q)
		var h := HBoxContainer.new()
		q.add_child(h)
		var a := Kit.label(p.apodo + Loc.t("  ·  jefe" if p.jefe else ""), 23, Kit.TXT, "Bold")
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(CircuitPages._fit(a))
		h.add_child(Kit.label(Loc.f("ha puesto %s", Career.fmt(int(p.aportado))), 20, Kit.DIM))
		if t.jefe and not me: h.add_child(Kit.button("Sacar", m.go.bind(page_kick.bind(int(p.hueco), String(p.apodo))), 19))
	if t.pilotos.size() < Team.CREW:
		c.add_child(Kit.button(Loc.f("Invitar · código %s %s", [String(t.codigo).left(4), String(t.codigo).substr(4)]), _share, 23, t.pilotos.size() == 1))
	var h2 := HFlowContainer.new()
	c.add_child(h2)
	h2.add_child(Kit.button("Sala del equipo", _room, 22))
	h2.add_child(Kit.button("Nombre y colores" if t.jefe else "Mi nombre", _edit, 22))
	h2.add_child(Kit.button("Dejar el equipo", m.go.bind(page_leave), 22))


func _share() -> void:
	var t := Loc.f("Entra en mi equipo de rally de VÉRTICE (%s). Abre %s y en Rally › Equipo pon el código %s", [Team.data().name, Net.PAGE, Team.data().code])
	if m.net._can_share(): Kit.share(t)
	else:
		Kit.copy(t, "Copia la invitación")
		m.toast("Invitación copiada: pégala en un mensaje")


## La sala tiene siempre el mismo código para el equipo: el primero la abre y los demás entran
func _room() -> void:
	m.net._save()
	m.go(m.net.page_net)
	Net.meet(Team.room_code())


func _perks(c: VBoxContainer, t: Dictionary) -> void:
	c.add_child(Kit.label("MEJORAS PARA TODO EL EQUIPO", 18, Kit.ACC, "Bold"))
	for q in Team.PERKS:
		var n := int(t.mejoras[q[0]])
		var h := HBoxContainer.new()
		c.add_child(h)
		var a := VBoxContainer.new()
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.add_theme_constant_override("separation", 1)
		h.add_child(a)
		a.add_child(Kit.label(Loc.f("%s · nivel %d", [q[1], n]), 23, Kit.TXT, "Bold"))
		a.add_child(Kit.flow(Kit.label(Loc.f(q[2], roundi(q[3][maxi(n, 1)] * 100.0)) + Loc.t("" if n > 0 else ", en el nivel 1"), 19, Kit.OK if n > 0 else Kit.DIM)))
		if n >= 3: h.add_child(Kit.label("al máximo", 20, Kit.BEST, "Bold"))
		else:
			var b := Kit.guarded(Loc.f("Nivel %d · %s", [n + 1, Career.fmt(Team.UP[n])]), "" if int(t.caja) >= Team.UP[n] else Loc.f("A la caja le faltan %s", Career.fmt(Team.UP[n] - int(t.caja))), _do.bind("mejorar", {"cual": q[0], "nivel": n + 1}, 0, "", Loc.f("%s, nivel %d", [q[1], n + 1])), 20, false)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(b)
	var h3 := HBoxContainer.new()
	c.add_child(h3)
	var o := Kit.option(Team.GIFTS.map(func(x: int) -> String: return Career.fmt(x)), _gift, func(i: int) -> void:
		_gift = i
		m._rebuild(), 220)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h3.add_child(o)
	var n: int = Team.GIFTS[_gift]
	h3.add_child(Kit.guarded("Poner en la caja", "" if Career.free_money() >= n else Loc.f("Tienes %s", Career.fmt(Career.money())), _do.bind("aportar", {"cantidad": n}, n, "Caja del equipo de rally", Loc.f("%s a la caja del equipo", Career.fmt(n))), 22, false))
	c.add_child(Kit.flow(Kit.label("Lo que entra en la caja ya no sale: solo sirve para mejorar el equipo.", 19, Kit.DIM)))


# --- Rally de la semana ---------------------------------------------------------------------------------------------------
static func left(until: int) -> String:
	var s := maxi(0, until - int(Time.get_unix_time_from_system()))
	return Career.n_of(s / 86400, "día", "días") if s >= 172800 else Loc.f("%d h", (s / 3600)) if s >= 3600 else Loc.f("%d min", (s / 60))


func _week(c: VBoxContainer, mine: bool) -> void:
	var w := Team.week()
	c.add_child(Kit.label(Loc.f("RALLY DE LA SEMANA · quedan %s", left(int(w.fin))), 18, Kit.ACC, "Bold"))
	c.add_child(Kit.flow(Kit.label(Loc.f("Tres tramos, los mismos para todos los equipos y con el mismo coche prestado: %s. En cada tramo cuenta el mejor tiempo del equipo.%s", [VehicleSpec.peek(w.coche).display_name(), " El premio va a la caja." if mine else ""]), 20, Kit.DIM)))
	if mine:
		for i in w.tramos.size():
			var s: Dictionary = w.tramos[i]
			var info := StageData.info(s.id)
			var lb := Kit.list_button(false, m.go.bind(page_week.bind(i)))
			c.add_child(lb[0])
			var a := VBoxContainer.new()
			a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			a.alignment = BoxContainer.ALIGNMENT_CENTER
			a.add_theme_constant_override("separation", 0)
			a.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lb[1].add_child(a)
			var best := Team.times_of(i)
			for q in [CircuitPages._fit(Kit.label(Loc.f("%d. %s", [i + 1, info.name]), 23, Kit.TXT, "Bold")), CircuitPages._fit(Kit.label(Loc.f("%s · %s · %s", [Loc.low(RallyPages._surface(info.surface)), Loc.low(Rally.weather_name(s.id, int(s.clima))), Kit.hhmm(float(s.hora))]), 19, Kit.DIM))]:
				a.add_child(q)
				CircuitPages._mute(q)
			var t := Kit.label(Loc.f("%s\n%s", [LapTimer.fmt(best[0].ms / 1000.0), Team.pilot(int(best[0].hueco))]) if best.size() else "sin tiempo", 20, Kit.BEST if best.size() else Kit.DIM, "Bold")
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			CircuitPages._mute(t)
			lb[1].add_child(t)
	c.add_child(Kit.label("CLASIFICACIÓN", 18, Kit.ACC, "Bold"))
	if w.tabla.is_empty(): c.add_child(Kit.flow(Kit.label("Esta semana todavía no ha corrido nadie.", 21, Kit.DIM)))
	for x in w.tabla:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACC, 0.24) if x.tuyo else Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 9))
		c.add_child(p)
		var h := HBoxContainer.new()
		p.add_child(h)
		var n := Kit.label(str(int(x.puesto)) if int(x.tramos) == 3 else "–", 22, Kit.TXT, "Black")
		n.custom_minimum_size.x = 34
		h.add_child(n)
		h.add_child(swatch(int(x.c1), int(x.c2), 24.0))
		var a := CircuitPages._fit(Kit.label(x.nombre, 22, Kit.TXT, "Bold"))
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		h.add_child(Kit.label(LapTimer.fmt(x.ms / 1000.0) if int(x.tramos) == 3 else Loc.f("%d de 3 tramos", int(x.tramos)), 21, Kit.TXT if int(x.tramos) == 3 else Kit.DIM, "Bold"))
		if not x.tuyo and str(x.get("ref", "")) != "": h.add_child(m.safety.button({"name": x.nombre, "rep": {"tipo": "equipo", "ref": str(x.ref)}}))


func page_week(i: int) -> void:
	var w := Team.week()
	if w.is_empty() or Team.team().is_empty():
		_open()
		return
	var s: Dictionary = w.tramos[i]
	var info := StageData.info(s.id)
	var rw := 640.0 if m.size.x > 1560.0 else 560.0
	var v: VBoxContainer = m._panel(minf(760.0, m.size.x - rw - 3.0 * m.margin() - 2.0 * m._safe()), info.name, Loc.f("Rally de la semana · tramo %d de 3", (i + 1)))
	var c: VBoxContainer = m._scroll(v)
	m.rally._stage_facts(c, info, int(s.clima), float(s.hora))
	v.add_child(Kit.button("Volver", m.back))
	var r: VBoxContainer = m._panel(rw, VehicleSpec.peek(w.coche).display_name(), "Prestado, con vuestros colores", true)
	var o: VBoxContainer = m._scroll(r)
	o.add_child(Kit.label("TIEMPOS DEL EQUIPO", 18, Kit.ACC, "Bold"))
	var l := Team.times_of(i)
	if l.is_empty(): o.add_child(Kit.flow(Kit.label("Nadie del equipo lo ha corrido todavía.", 22, Kit.DIM)))
	for x in l: m._fact(o, Team.pilot(int(x.hueco)), LapTimer.fmt(x.ms / 1000.0), Kit.BEST if x == l[0] else Kit.TXT)
	if Team.data().times.size(): o.add_child(Kit.flow(Kit.label("Tienes un tiempo sin enviar. Sale solo en cuanto haya conexión.", 20, RallyPages.WARN)))
	o.add_child(Kit.flow(Kit.label("Puedes repetirlo las veces que quieras: queda tu mejor tiempo, con las penalizaciones incluidas.", 20, Kit.DIM)))
	var b := Kit.button("Salir al tramo", func() -> void: m.play(Team.stage_cfg(i)), 30, true)
	b.set_meta("starts", true)
	r.add_child(b)
	if m.show3d:
		var cfg := Team.stage_cfg(i)
		m.show3d.show_car(cfg.vehicle, cfg.look)


## Al llegar, dentro de la página de resultados del tramo
func result(c: VBoxContainer, cfg: Dictionary, me: Dictionary) -> void:
	c.add_child(Kit.label("¡Mejoras tu tiempo!" if cfg.get("team_better", false) else "No mejoras tu tiempo", 26, Kit.OK if cfg.get("team_better", false) else Kit.DIM, "Bold"))
	for x in m._results: if not x.player: m._fact(c, x.name, Loc.f("%s   %+.3f", [LapTimer.fmt(float(x.time)), float(x.time) - float(me.time)]))


func pages(i: int) -> Array:
	m.rally.tab = 2
	return [m.page_home, m.rally.page_rally, page_week.bind(i)]


# --- Fundar, cambiar y dejar ----------------------------------------------------------------------------------------------
func _show(c1: int, c2: int) -> void:
	if m.show3d: m.show3d.show_car(Rally.SCHOOL, Look.of(Team.paint(c1, c2).merged({"rally": RallyKit.standard("tierra")})))


func _colours(c: VBoxContainer) -> void:
	for q in [["Color principal", _c1, func(i: int) -> void: _c1 = i], ["Segundo color", _c2, func(i: int) -> void: _c2 = i]]:
		c.add_child(Kit.label(q[0], 22, Kit.DIM))
		Kit.palette(c, q[1], func(i: int) -> void:
			q[2].call(i)
			_show(_c1, _c2))


func page_found() -> void:
	if _alias == "": _alias = String(Settings.data.net_name)
	var v: VBoxContainer = m._panel(780, "Fundar un equipo de rally", "")
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.row("Nombre del equipo", m.net._field(_name, "Nombre", 22, func(t: String) -> void: _name = t, 380)))
	c.add_child(Kit.row("Tu nombre de piloto", m.net._field(_alias, "Tu nombre", 14, func(t: String) -> void: _alias = t, 380)))
	_colours(c)
	c.add_child(Kit.flow(Kit.label("El nombre del equipo se ve en la clasificación. El tuyo, solo entre los pilotos del equipo.", 20, Kit.DIM)))
	v.add_child(Kit.guarded(Loc.f("Fundarlo · %s", Career.fmt(Team.PRICE)), "Espera un momento…" if Team.busy else "" if Career.free_money() >= Team.PRICE else Loc.f("Te faltan %s", Career.fmt(Team.PRICE - Career.free_money())), func() -> void:
		if _name.strip_edges().length() < 2 or (_name.strip_edges().length() < 3 and _name.strip_edges().unicode_at(0) < 0x250):      # en chino o japonés basta con dos signos
			m.toast("El nombre necesita al menos tres letras")
			return
		m.safety.gate(_do.bind("fundar", {"nombre": _name, "c1": _c1, "c2": _c2, "apodo": _alias}, Team.PRICE, "Fundar el equipo de rally", Loc.f("%s ya existe. ¡Suerte!", _name.strip_edges()))), 28))
	v.add_child(Kit.button("Volver", m.back))
	_show(_c1, _c2)


func _edit() -> void:
	var t := Team.team()
	_name = t.nombre
	_alias = Team.pilot(int(t.yo))
	_c1 = int(t.c1)
	_c2 = int(t.c2)
	m.go(page_edit)


func page_edit() -> void:
	var t := Team.team()
	if t.is_empty():
		_open()
		return
	var v: VBoxContainer = m._panel(780, "Nombre y colores" if t.jefe else "Mi nombre", "")
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.row("Tu nombre de piloto", m.net._field(_alias, "Tu nombre", 14, func(x: String) -> void: _alias = x, 380)))
	if t.jefe:
		c.add_child(Kit.row("Nombre del equipo", m.net._field(_name, "Nombre", 22, func(x: String) -> void: _name = x, 380)))
		_colours(c)
	v.add_child(Kit.button("Guardar", func() -> void:
		if _alias.strip_edges() != Team.pilot(int(t.yo)):
			var why: String = await Team.ask("apodo", {"apodo": _alias})
			if why != "":
				m.toast(why)
				return
		if t.jefe: _do("editar", {"nombre": _name, "c1": _c1, "c2": _c2}, 0, "", "Guardado")
		else: _open(), 28, true))
	v.add_child(Kit.button("Volver", m.back))
	_show(_c1, _c2)


func page_leave() -> void:
	var t := Team.team()
	if t.is_empty():
		_open()
		return
	var last: bool = t.pilotos.size() == 1
	var v: VBoxContainer = m._panel(760, Loc.f("¿Dejar %s?", t.nombre))
	v.add_child(Kit.flow(Kit.label(Loc.f("Eres el último: el equipo desaparece, con su caja (%s) y sus mejoras. No se devuelve lo que costó.", Career.fmt(int(t.caja))) if last else Loc.f("Pierdes las mejoras y tus tiempos de esta semana. Lo que pusiste en la caja se queda en el equipo.%s Para volver hará falta el código.", (" El mando pasa a otro piloto." if t.jefe else "")), 24)))
	v.add_child(Kit.button("Dejar el equipo", _do.bind("salir", {}, 0, "", "Has dejado el equipo"), 26))
	v.add_child(Kit.button("Quedarme", m.back, 26, true))


func page_kick(slot: int, who: String) -> void:
	var v: VBoxContainer = m._panel(760, Loc.f("¿Sacar a %s?", who))
	v.add_child(Kit.flow(Kit.label("Pierde las mejoras y sus tiempos de esta semana. El código del equipo cambia: el que tiene ya no le servirá.", 24)))
	v.add_child(Kit.button("Sacar del equipo", _do.bind("echar", {"hueco": slot}, 0, "", Loc.f("%s ya no está en el equipo", who)), 26))
	v.add_child(Kit.button("Dejarlo como está", m.back, 26, true))
