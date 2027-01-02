class_name WorldPages
extends RefCounted
## La tabla mundial: ver los mejores tiempos de cada trazado, apuntarse y correr contra el fantasma de otra persona.
const FRESH := 30.0
var m: Control
var track := ""
var wet := false
var cls := ""
var _got := {}             ## tabla -> {t, code, body}
var _mine := {}
var _dirty := false
var _asking := ""
var _alias := ""
var _why := ""
var _wait := ""            ## qué se está haciendo


func _init(main: Control) -> void:
	m = main


func setup() -> void:
	Cloud.world_said.connect(func(t: String) -> void:
		_got.clear()
		_mine.clear()
		m.toast(t))


func tick() -> void:
	if not _dirty: return
	_dirty = false
	if m.stack.size() and m.stack[-1] in [page_table, page_me]: m._rebuild()


## Abre la tabla de un trazado
func open(id: String, with_water := false, k := "") -> void:
	track = id
	wet = with_water
	cls = k
	_why = ""
	m.go(page_table)


func _key() -> String: return WorldTimes.board(track, wet, cls)


func _load() -> void:
	var k := _key()
	if _asking == k or (_got.has(k) and Time.get_ticks_msec() / 1000.0 - float(_got[k].t) < FRESH): return
	_asking = k
	var r: Dictionary = await WorldTimes.fetch(track, wet, cls)
	_got[k] = {"t": Time.get_ticks_msec() / 1000.0, "code": r.code, "body": r.body, "why": "" if r.code == 200 else Cloud._why(r)}
	if _asking == k: _asking = ""
	_dirty = true


func page_table() -> void:
	if track == "": track = m.track_info.id
	if cls != "" and not cls in WorldTimes.classes(track): cls = ""
	var v: VBoxContainer = m._panel(minf(1080.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "Tabla mundial")
	var l := WorldTimes.tracks()
	var h := HBoxContainer.new()
	v.add_child(h)
	var o := Kit.option(l.map(func(q: Array) -> String: return q[1]), maxi(0, l.map(func(q: Array) -> String: return q[0]).find(track)), func(i: int) -> void:
		track = l[i][0]
		m._rebuild.call_deferred(), 480)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(o)
	h.add_child(Kit.option(["Seco", "Mojado"], int(wet), func(i: int) -> void:
		wet = i == 1
		m._rebuild.call_deferred(), 190))
	var tabs := HBoxContainer.new()
	v.add_child(tabs)
	var ks: Array = [""] + WorldTimes.classes(track)
	tabs.set_meta("tabs", ks.find(cls))
	for k: String in ks:
		var b := Kit.button("Todas" if k == "" else k, func() -> void:
			cls = k
			m._rebuild(), 24, k == cls)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tabs.add_child(b)
	_load()
	var c: VBoxContainer = m._scroll(v)
	if _why != "": c.add_child(Kit.flow(Kit.label(_why, 24, Kit.BAD, "Bold")))
	var q: Dictionary = _got.get(_key(), {})
	if _wait != "": c.add_child(Kit.label(_wait, 25, Kit.TXT, "Bold"))
	elif q.is_empty(): c.add_child(Kit.label("Cargando los tiempos…", 25, Kit.DIM))
	elif q.why != "":
		c.add_child(Kit.flow(Kit.label(q.why, 25, Kit.BAD, "Bold")))
		c.add_child(Kit.button("Reintentar", func() -> void:
			_got.erase(_key())
			m._rebuild(), 25))
	elif q.body.get("lista", []).is_empty(): c.add_child(Kit.flow(Kit.label(Loc.t("Nadie ha marcado un tiempo aquí todavía.") + Loc.t(" El primero puede ser el tuyo." if WorldTimes.on() else ""), 25, Kit.DIM)))
	else:
		var why := _cannot()
		for r in q.body.lista: _row(c, r, why)
		var yo: Variant = q.body.get("yo")
		if yo is Dictionary and int(yo.get("puesto", 0)) > q.body.lista.size(): _row(c, yo, why)
		c.add_child(Kit.label(Loc.f("%s con tiempo en esta tabla", Career.n_of(int(q.body.get("total", 0)), "piloto", "pilotos")), 20, Kit.DIM))
	c.add_child(Kit.flow(Kit.label("Cuentan los tramos sueltos sin sanción y con tu coche. La clase es la de rally, con lo que lleve montado. Con nitro no cuenta." if WorldTimes.is_stage(track) else "Cuentan las vueltas válidas en contrarreloj con tu coche. La clase es la que tiene con sus mejoras. Con nitro no cuenta.", 20, Kit.DIM)))
	var f := HBoxContainer.new()
	v.add_child(f)
	f.add_child(Kit.button("Volver", m.back, 27))
	var me := Kit.button("Mis puestos" if WorldTimes.on() else "Participar", m.go.bind(page_me), 27, not WorldTimes.on())
	me.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_child(me)


## Por qué no se puede salir a pista contra un fantasma con el coche que se lleva
func _cannot() -> String:
	var car := Career.current()
	if car.is_empty(): return "Sin coche"
	if WorldTimes.is_stage(track):
		if RallyKit.why_not(VehicleSpec.peek(car.id)) != "" or not RallyKit.has_kit(car): return "Sin coche de rally"
	return ""


func _row(c: Container, r: Dictionary, why: String) -> void:
	var h: HBoxContainer = m.career._card(c, bool(r.get("tuyo", false)))
	var pos := int(r.get("puesto", 0))
	var p := Kit.label(str(pos), 34, Kit.ACC if pos <= 3 else Kit.TXT, "Black")
	p.custom_minimum_size.x = 64
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(p)
	var a := VBoxContainer.new()
	a.add_theme_constant_override("separation", 0)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	var nm := Safety.HIDDEN if Safety.blocked("c:" + str(r.get("quien", ""))) else Net.clean_name(str(r.get("apodo", "")))
	a.add_child(CircuitPages._fit(Kit.label(nm + Loc.t("  ·  tú" if r.get("tuyo", false) else ""), 25, Kit.TXT, "Bold")))
	var id := str(r.get("coche", ""))
	a.add_child(CircuitPages._fit(Kit.label(Loc.f("%s · clase %s · %s", [VehicleSpec.peek(id).display_name() if VehicleSpec.exists(id) else "Otro coche", str(r.get("clase", "")).left(2), SavePages.ago(int(r.get("fecha", 0)))]), 19, Kit.DIM)))
	var t := Kit.label(LapTimer.fmt(int(r.get("ms", 0)) / 1000.0), 28, Kit.BEST, "Bold")
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	if not r.get("tuyo", false) and m.game == null and String(r.get("quien", "")) != "": h.add_child(m.safety.button({"name": nm, "who": "c:" + str(r.quien), "rep": {"tipo": "tiempo", "n": int(r.get("n", 0))}}))
	if r.get("fantasma", false) and m.game == null:
		var b := Kit.guarded("Retar", why, _challenge.bind(int(r.get("n", 0))), 22, false)
		b.tooltip_text = "Correr contra su fantasma"
		b.custom_minimum_size.x = 120
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.set_meta("starts", true)
		h.add_child(b)


## Baja su vuelta y sale a la misma pista, con el mismo tiempo, contra su fantasma
func _challenge(n: int) -> void:
	if _wait != "": return
	_why = ""
	_wait = "Trayendo su vuelta…"
	var id := track
	var w := wet
	m._rebuild()
	var r: Dictionary = await WorldTimes.rival(n)
	_wait = ""
	_dirty = true
	if m.stack.is_empty() or m.stack[-1] != page_table or m.game != null: return      # se ha ido a otra cosa
	if r.has("why"):
		_why = r.why
		_got.erase(_key())
		return
	var cfg := {}
	if WorldTimes.is_stage(id): cfg = Rally.loose_cfg(id.trim_prefix("tramo_"), 2 if w else 0, 12.0, Career.current())
	else:
		m.pick_circuit(id)
		cfg = Game.default_config()
		cfg.merge({"mode": RaceSession.Mode.TIME_TRIAL, "weather": 2 if w else 0, "hour_speed": 0.0}, true)
	cfg.chased = r
	m.play(cfg)


# --- Participar -----------------------------------------------------------------------------------------------------------
func page_me() -> void:
	var v: VBoxContainer = m._panel(minf(900.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "Mis puestos" if WorldTimes.on() else "Participar en la tabla mundial")
	var c: VBoxContainer = m._scroll(v)
	if _why != "": c.add_child(Kit.flow(Kit.label(_why, 24, Kit.BAD, "Bold")))
	if not Cloud.on():
		c.add_child(Kit.flow(Kit.label("Hace falta tener la partida en la nube: los tiempos van con tu cuenta.", 25)))
		c.add_child(Kit.button("Guardar en la nube", m.go.bind(m.saves.page_saves), 27, true))
	else:
		if _alias == "": _alias = String(WorldTimes.data().alias) if WorldTimes.data().alias != "" else String(Settings.data.net_name)
		if not WorldTimes.on(): c.add_child(Kit.flow(Kit.label("Tus mejores vueltas de contrarreloj y tus tramos sueltos se publicarán solos. Cualquiera verá tu apodo, el coche, el tiempo y el fantasma de la vuelta; nada más.", 24)))
		var h := HBoxContainer.new()
		h.add_child(m.net._field(_alias, "Tu apodo", 14, func(x: String) -> void: _alias = x, 320))
		h.add_child(Kit.button("Cambiar el apodo" if WorldTimes.on() else "Participar", m.safety.gate.bind(_join), 26, not WorldTimes.on()))
		c.add_child(h)
		if WorldTimes.on(): _places(c)
	if WorldTimes.on() and Cloud.on(): v.add_child(Kit.button("Salir de la tabla", m.go.bind(page_leave), 24))
	v.add_child(Kit.button("Volver", m.back))


func _join() -> void:
	if _wait != "": return
	_wait = "…"
	var first := not WorldTimes.on()
	_why = await WorldTimes.join(_alias)
	_wait = ""
	_got.clear()
	_mine.clear()
	if _why == "": m.toast(Loc.f("Ya participas como «%s»", WorldTimes.data().alias) if first else "Apodo cambiado")
	_dirty = true


func _places(c: Container) -> void:
	if WorldTimes.data().pend.size(): c.add_child(Kit.flow(Kit.label(Loc.f("%s por enviar", Career.n_of(WorldTimes.data().pend.size(), "vuelta", "vueltas")), 22, Kit.ACC)))
	if _mine.is_empty():
		_load_mine()
		c.add_child(Kit.label("Cargando tus puestos…", 25, Kit.DIM))
		return
	if _mine.why != "":
		c.add_child(Kit.flow(Kit.label(_mine.why, 25, Kit.BAD, "Bold")))
		c.add_child(Kit.button("Reintentar", func() -> void:
			_mine.clear()
			m._rebuild(), 25))
		return
	if _mine.hid: c.add_child(Kit.flow(Kit.label("Varias personas han denunciado tu apodo y los demás no lo ven. Cámbialo por otro.", 23, Kit.BAD, "Bold")))
	if _mine.list.is_empty(): c.add_child(Kit.flow(Kit.label("Aún no tienes ningún tiempo publicado. Da una vuelta válida en contrarreloj o corre un tramo suelto.", 24, Kit.DIM)))
	for q in _mine.list:
		var id := str(q.get("pista", ""))
		var k := str(q.get("clase", "")).left(2)
		var w := int(q.get("agua", 0)) == 1
		var b := Kit.list_button(false, func() -> void:
			m.stack.pop_back()
			if m.stack[-1] == page_table: m.stack.pop_back()
			open(id, w, k))
		c.add_child(b[0])
		var p := Kit.label(str(int(q.get("puesto", 0))), 32, Kit.ACC, "Black")
		p.custom_minimum_size.x = 60
		b[1].add_child(p)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 0)
		a.alignment = BoxContainer.ALIGNMENT_CENTER
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b[1].add_child(a)
		a.add_child(CircuitPages._fit(Kit.label(WorldTimes.track_name(id), 25, Kit.TXT, "Bold")))
		a.add_child(CircuitPages._fit(Kit.label(Loc.f("Clase %s%s · de %s", [k, " · mojado" if w else "", Career.n_of(int(q.get("total", 0)), "piloto", "pilotos")]), 19, Kit.DIM)))
		b[1].add_child(Kit.label(LapTimer.fmt(int(q.get("ms", 0)) / 1000.0), 27, Kit.BEST, "Bold"))
		CircuitPages._mute(b[1])


func _load_mine() -> void:
	if _asking == "mios": return
	_asking = "mios"
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_GET, "/tiempos/mios")
	if _asking == "mios": _asking = ""
	_mine = {"why": "" if r.code == 200 else Cloud._why(r), "list": r.body.get("lista", []), "hid": r.body.get("oculto", false) == true}
	_dirty = true


func page_leave() -> void:
	var v: VBoxContainer = m._panel(720, "Salir de la tabla mundial", "")
	v.add_child(Kit.flow(Kit.label("Se borran de todas las tablas tus tiempos, tus fantasmas y tu apodo. Los récords de tu partida no se tocan.", 25)))
	m._gap(v)
	v.add_child(Kit.button("Volver sin borrar nada", m.back, 28, true))
	v.add_child(Kit.button("Borrar mis tiempos y salir", func() -> void:
		m.back()
		_why = await WorldTimes.leave()
		_got.clear()
		_mine.clear()
		if _why == "": m.toast("Tus tiempos se han borrado")
		_dirty = true, 28))
