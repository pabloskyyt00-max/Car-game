class_name NetPages
extends RefCounted
## Multijugador: crear una sala o entrar con código, y la sala de espera.
const PRIVACY := "Una sala junta a hasta 8 personas. Los juegos se conectan directamente entre sí, así que quien esté en tu sala puede llegar a ver tu dirección IP: juega con gente de confianza. PeerJS, un servicio gratuito ajeno al juego, solo hace las presentaciones."
const FREE := "Con amigos no se gana ni se pierde dinero: ni premios, ni experiencia, ni desgaste, ni facturas. Cada uno puede llevar su coche o cualquiera del catálogo, prestado."
const OPEN := "En una sala pública entra cualquiera. Los juegos se conectan directamente entre sí, así que esas personas pueden llegar a ver tu dirección IP, además de tu nombre y tu coche. No hay chat. A quien moleste puedes bloquearlo, denunciarlo o, si la sala es tuya, echarlo."
const QUICK := [Net.Play.RACE, Net.Play.ROAM, Net.Play.FREE, Net.Play.STAGE]
const MODES := ["Paseo por el mundo abierto", "Carrera", "Entrenamiento libre", "Tramo de rally"]
var m: Control
var dirty := false
var _seen := -1                ## estado de la red con el que se dibujó la página
var _code := ""
var _t := 0.0
var _pings := {}
var _clock: Label               ## cuenta atrás de una sala pública
var _seek := 0                  ## lo elegido en «Partida rápida»


func _init(main: Control) -> void:
	m = main


## La página se rehace cuando cambia la sala, salvo con una lista desplegada
func tick(dt: float) -> void:
	_t += dt
	if m.stack.is_empty() or m.game != null or m.stack[-1] not in [page_net, page_room, page_open]:
		dirty = false
		return
	if _t > 1.0:
		_t = 0.0
		for id in _pings: if Net.players.has(id) and is_instance_valid(_pings[id]): _pings[id].text = _ping(id)
		if is_instance_valid(_clock): _clock.text = _auto_text()
	if not dirty or m.find_children("*", "OptionButton", true, false).any(func(o: OptionButton) -> bool: return o.get_popup().visible): return
	var f: Control = m.get_viewport().gui_get_focus_owner()
	if f is LineEdit and Net.phase == _seen: return      # escribiendo no se rehace, salvo que se haya empezado a conectar o se haya cortado
	dirty = false
	if Net.phase == Net.Phase.LOBBY and m.stack[-1] != page_room:
		m.stack = [m.page_home, page_net]
		m.go(page_room)
		return
	var was: String = f.text if f is Button else ""
	m._rebuild()
	for b in m.layer.find_children("*", "Button", true, false):
		if was != "" and b.text == was and not Kit.big(): b.grab_focus.call_deferred()


## Casilla de texto. En un navegador táctil el teclado no sale sobre el juego: se pide con el cuadro del propio navegador.
func _field(value: String, hint: String, n: int, cb: Callable, w := 300) -> Control:
	if Settings.is_web() and DisplayServer.is_touchscreen_available():
		var b := Kit.button(value if value != "" else "Escribir…", Callable(), 26)
		b.custom_minimum_size.x = w
		b.pressed.connect(func() -> void:
			var r: Variant = JavaScriptBridge.eval("prompt(%s,%s)" % [JSON.stringify(hint), JSON.stringify(value)])
			if r is String:
				cb.call(String(r).left(n))
				m._rebuild())
		return b
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = hint
	e.max_length = n
	e.custom_minimum_size = Vector2(w, 68 if Kit.big() else 54)
	e.add_theme_font_size_override("font_size", 26)
	e.add_theme_font_override("font", Kit.font("Bold"))
	e.add_theme_stylebox_override("normal", Kit.box(Color(1, 1, 1, 0.09), 6, Color(1, 1, 1, 0.22), 14))
	e.add_theme_stylebox_override("focus", Kit.box(Color(1, 1, 1, 0.05), 6, Kit.ACC, 14))
	e.text_changed.connect(cb)
	return e


func page_net() -> void:
	_seen = Net.phase
	var v: VBoxContainer = m._panel(minf(860.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "Multijugador", "Carreras, tramos, entrenamientos y paseos con tus amigos, desde navegador, PC o móvil. Sin dinero de por medio.")
	if Net.phase == Net.Phase.CONNECTING or Net.open.quick >= 0:
		m._gap(v)
		v.add_child(Kit.flow(Kit.label(Net.open.told if Net.open.quick >= 0 else Net.note, 28, Kit.TXT, "Bold")))
		v.add_child(Kit.button("Cancelar", func() -> void:
			Net.open.stop()
			Net.leave(), 28))
		m._gap(v)
		return
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.row("Tu nombre", _field(Settings.data.net_name, "Tu nombre", 14, func(t: String) -> void:
		Settings.data.net_name = t
		m.save_soon())))
	c.add_child(Kit.label("Con quien haya", 26, Kit.TXT, "Bold"))
	c.add_child(Kit.row("Partida rápida", Kit.option(QUICK.map(func(i: int) -> String: return MODES[i]), _seek, func(i: int) -> void: _seek = i, 330), "Entra en una sala pública de ese tipo. Si no hay ninguna con sitio, abre una y espera a que llegue gente."))
	c.add_child(Kit.button("Buscar partida", func() -> void:
		_save()
		_meet_people(Net.open.seek.bind(QUICK[_seek])), 30, true))
	c.add_child(Kit.button("Ver las salas públicas", func() -> void:
		_save()
		_meet_people(m.go.bind(page_open)), 26))
	m._gap(c, 10)
	c.add_child(Kit.label("Con tus amigos", 26, Kit.TXT, "Bold"))
	var mk := Kit.button("Crear una sala", func() -> void:
		_save()
		m.safety.gate(Net.create), 30)
	c.add_child(mk)
	var h := HBoxContainer.new()
	var e := _field(_code, "Código", 8, func(t: String) -> void: _code = t, 210)
	if e is LineEdit: e.text_submitted.connect(func(_x: String) -> void: _join())
	h.add_child(e)
	h.add_child(Kit.button("Entrar", _join, 28))
	c.add_child(Kit.row("Entrar con código", h, "Cinco letras y números que te pasa quien ha creado la sala."))
	c.add_child(Kit.flow(Kit.label(PRIVACY, 19, Kit.DIM)))
	c.add_child(Kit.button("Normas y privacidad", m.go.bind(m.safety.page_rules), 21))
	v.add_child(Kit.button("Volver", m.back))
	if m.show3d: m.show3d.show_current()


## Delante de desconocidos: las normas, y la primera vez, qué es una sala pública
func _meet_people(next: Callable) -> void:
	m.safety.gate(func() -> void:
		if Settings.data.open_ok: next.call()
		else: m.go(page_open_ok.bind(next)))


func page_open_ok(next: Callable) -> void:
	var v: VBoxContainer = m._panel(minf(860.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "Salas públicas")
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label(OPEN, 24)))
	c.add_child(Kit.flow(Kit.label("Tu sala se anuncia en nuestro servicio con tu nombre, el modo y cuánta gente hay, y se borra sola al cerrarla.", 22, Kit.DIM)))
	v.add_child(Kit.button("De acuerdo", func() -> void:
		Settings.data.open_ok = true
		Settings.save_settings()
		m.back()
		next.call(), 29, true))
	v.add_child(Kit.button("Ahora no", m.back, 25))


## Lista de salas públicas
func page_open() -> void:
	_seen = Net.phase
	if Net.phase == Net.Phase.CONNECTING:
		page_net()
		return
	var o: OpenRooms = Net.open
	var v: VBoxContainer = m._panel(minf(960.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "Salas públicas", "Cualquiera puede entrar. Sin dinero de por medio.")
	var c: VBoxContainer = m._scroll(v)
	if o.at < 0.0 and not o.busy and o.bad == "": o.load_list()
	if o.busy: c.add_child(Kit.label("Buscando salas…", 25, Kit.DIM))
	elif o.bad != "": c.add_child(Kit.flow(Kit.label(o.bad, 25, Kit.BAD, "Bold")))
	elif o.rooms.is_empty(): c.add_child(Kit.flow(Kit.label("Ahora mismo no hay ninguna sala pública abierta. Abre tú una y espera a que llegue gente.", 24, Kit.DIM)))
	else: for q: Dictionary in o.rooms:
		var b := Kit.list_button(false, func() -> void: Net.join(q.code, true))
		c.add_child(b[0])
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 0)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b[1].add_child(a)
		a.add_child(Kit.label(MODES[q.mode] + _where(q), 24, Kit.TXT, "Bold"))
		var t := "Sala de %s" % q.name
		if q.mode != Net.Play.ROAM: t += "  ·  " + (Rally.weather_name(q.track, mini(q.weather, 4)) if q.mode == Net.Play.STAGE else Atmosphere.W_NAMES[q.weather])
		if q.car != "": t += "  ·  Todos con " + VehicleSpec.peek(q.car).display_name()
		if q.busy: t += "  ·  Corriendo: esperas a la siguiente"
		a.add_child(Kit.label(t, 19, Kit.DIM))
		b[1].add_child(Kit.label("%d / %d" % [q.n, Net.MAX], 26, Kit.ACC, "Black"))
	v.add_child(Kit.button("Actualizar la lista", o.load_list, 25))
	v.add_child(Kit.button("Abrir una sala pública", func() -> void:
		Net.create()
		while Net.phase == Net.Phase.CONNECTING: await m.get_tree().process_frame
		o.open(true), 27, true))
	v.add_child(Kit.button("Volver", func() -> void:
		o.at = -1000.0
		m.back()))
	if m.show3d: m.show3d.show_current()


static func _where(q: Dictionary) -> String:
	match int(q.mode):
		Net.Play.ROAM: return ""
		Net.Play.STAGE: return "  ·  " + String(StageData.info(q.track).name)
		Net.Play.RACE: return "  ·  %s, %s" % [Circuits.info(q.track).get("name", ""), Career.n_of(q.laps, "vuelta", "vueltas")]
	return "  ·  " + String(Circuits.info(q.track).get("name", ""))


func _auto_text() -> String:
	var t := float(Net.room.auto)
	return "Empieza sola en %d s" % maxi(0, ceili(t - Net.now())) if t > 0.0 else "Empezará sola cuando haya al menos dos personas"


func _save() -> void:
	Settings.data.net_name = Net.clean_name(String(Settings.data.net_name))
	Settings.save_settings()


func _join() -> void:
	if Net.clean_code(_code).length() != Net.CODE_LEN:
		m.toast("El código tiene cinco letras y números")
		return
	_save()
	m.safety.gate(Net.join.bind(_code))


## Enlace de invitación: la página se abre con ?sala=CÓDIGO
func from_link() -> void:
	if not Settings.is_web(): return
	var c: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('sala')||''")
	if not c is String or Net.clean_code(c).length() != Net.CODE_LEN: return
	_code = Net.clean_code(c)
	m.go(page_net)
	m.safety.gate(Net.join.bind(_code))


func _ping(id: int) -> String:
	var ms := int(Net.players[id].ping)
	return "Anfitrión" if id == 1 else ("%d ms" % ms if ms > 0 else "")


func page_room() -> void:
	_seen = Net.phase
	if not Net.active():
		page_net()
		return
	Net.update_me()
	var host: bool = Net.is_host()
	var wide: bool = m.size.x > 1560.0
	var rw := 700.0 if wide else 600.0
	var v: VBoxContainer = m._panel(700.0 if wide else m.size.x - rw - 3.0 * m.margin() - 2.0 * m._safe(), "Sala %s" % Net.code, "%d de %d" % [Net.players.size(), Net.MAX])
	var c: VBoxContainer = m._scroll(v)
	_pings.clear()
	for id in Net.players: c.add_child(_who(id, host))
	if Net.room.open:
		c.add_child(Kit.flow(Kit.label("Sala pública: puede entrar gente que no conoces.", 20, Kit.ACC, "Bold")))
		if not Net.running:
			_clock = Kit.label(_auto_text(), 24, Kit.TXT, "Bold")
			c.add_child(_clock)
	if Net.open.why != "": c.add_child(Kit.flow(Kit.label("No sale en la lista pública: " + Net.open.why, 20, Kit.BAD)))
	if Net.players.size() == 1: c.add_child(Kit.flow(Kit.label("Pasa el código o el enlace a tus amigos. Entran desde Chrome, sin instalar nada.", 20, Kit.DIM)))
	var share := Kit.button("Compartir la invitación" if _can_share() else "Copiar el enlace de invitación", _share, 25)
	v.add_child(share)
	if String(Net.room.car) == "": v.add_child(Kit.button("Elegir mi coche", m.go.bind(m.practice.pick_page(func() -> String: return Net.pick, func(id: String) -> void: Net.pick = id, int(Net.room.mode) == Net.Play.STAGE)), 25))
	v.add_child(Kit.button("Salir de la sala", func() -> void: Net.leave(), 25))
	var r: VBoxContainer = m._panel(rw, "Partida", "" if host else "La prepara el anfitrión.", true)
	var o: VBoxContainer = m._scroll(r)
	if host and not Net.running: _options(o)
	else: _summary(o)
	o.add_child(Kit.flow(Kit.label(FREE, 19, Kit.DIM)))
	if Net.running:
		var play := int(Net.cfg.get("play", 1))
		o.add_child(Kit.flow(Kit.label(["Hay un paseo en marcha.", "Hay una carrera en marcha. Cuando acabe podrás entrar en la siguiente.", "Hay un entrenamiento en marcha.", "Hay un tramo en marcha. Cuando acabe podrás entrar en el siguiente."][play], 22, Kit.ACC, "Bold")))
		if Net.open_ended(): r.add_child(Kit.button("Entrar en el paseo" if play == Net.Play.ROAM else "Salir a pista", Net.enter_game, 30, true))
		if host: r.add_child(Kit.button("Terminar la partida para todos", Net.end_game, 24))
	elif host: r.add_child(Kit.button("Empezar", func() -> void:
		Settings.save_settings()
		Net.start_game(), 30, true))
	else: r.add_child(Kit.flow(Kit.label("Esperando a que empiece %s…" % Net.players[1].name if Net.players.has(1) else "", 22, Kit.DIM)))
	if m.show3d: m.show3d.show_current()


func _who(id: int, host: bool) -> Control:
	var p: Dictionary = Net.players[id]
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACC, 0.22) if id == Net.me else Color(1, 1, 1, 0.06), 6, Color(0, 0, 0, 0), 12))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	box.add_child(h)
	var a := VBoxContainer.new()
	a.add_theme_constant_override("separation", 0)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	a.add_child(Kit.label(p.name, 26, Kit.TXT, "Bold"))
	var stage := int(Net.room.mode) == Net.Play.STAGE
	var cid: String = (p.rcar if stage else p.car) if String(Net.room.car) == "" else Net.room.car
	var car := VehicleSpec.peek(cid).display_name()
	a.add_child(Kit.label(car + ("  ·  en la partida" if Net.in_game(id) and Net.running else ""), 19, Kit.DIM))
	var l := Kit.label(_ping(id), 19, Kit.DIM)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pings[id] = l
	h.add_child(l)
	var bd := Kit.badge(VehicleSpec.peek(cid).index, 20)
	bd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bd)
	if host and id != 1:
		var b := Kit.button("Echar", Net.kick.bind(id), 19)
		b.set_meta("skip", true)      # que el mando no empiece encima
		b.custom_minimum_size.y = 52 if Kit.big() else 40
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	if id != Net.me: h.add_child(m.safety.button(_person(id)))
	return box


## Lo que hace falta para bloquear o denunciar a alguien de la sala
func _person(id: int) -> Dictionary:
	var p: Dictionary = Net.players[id]
	return {"name": p.name, "who": "p:" + String(p.pid) if p.pid != "" else "", "peer": id, "rep": {"tipo": "sala", "ref": p.pid, "apodo": p.name}}


## Los de la sala, durante la partida
func page_people() -> void:
	m._dim()
	var v: VBoxContainer = m._panel(620, "Jugadores")
	var c: VBoxContainer = m._scroll(v)
	for id in Net.players: if id != Net.me: c.add_child(Kit.button(Net.players[id].name, m.go.bind(m.safety.page_person.bind(_person(id))), 27))
	if Net.players.size() < 2: c.add_child(Kit.label("Ahora mismo no hay nadie más.", 24, Kit.DIM))
	v.add_child(Kit.button("Volver", m.back))


func _options(o: VBoxContainer) -> void:
	if not Net._meet: o.add_child(Kit.row("Sala pública", Kit.toggle(Net.open.on, func(b: bool) -> void:
		if not b: Net.open.open(false)
		else:
			_meet_people(func() -> void: Net.open.open(true))
			if not Net.open.on: dirty = true), "Sale en la lista para que entre cualquiera."))
	var q: Dictionary = Net.room
	var play := int(q.mode)
	var race := play == Net.Play.RACE
	o.add_child(Kit.row("Modo", Kit.option(MODES, play, func(i: int) -> void:
		Net.set_room("mode", i)
		m._rebuild(), 330)))
	if play == Net.Play.STAGE: PracticePages.stage_rows(o, String(q.stage).trim_suffix("_r"), String(q.stage).ends_with("_r"), func(t: String, b: bool) -> void:
		Net.set_room("stage", t + ("_r" if b else ""))
		m._rebuild(), 330)
	elif play != Net.Play.ROAM:
		var ids := Circuits.all().map(func(x: Dictionary) -> String: return x.id)
		o.add_child(Kit.row("Circuito", Kit.option(Circuits.all().map(func(x: Dictionary) -> String: return x.name), maxi(0, ids.find(q.track)), func(i: int) -> void: Net.set_room("track", ids[i]), 330)))
		if race: o.add_child(Kit.row("Vueltas", Kit.slider(int(q.laps), 1, 20, 1, func(x: float) -> String: return str(int(x)), func(x: float) -> void: Net.set_room("laps", int(x)), 190)))
	else:
		var tr: Array = m.roam.net().meta.travel
		o.add_child(Kit.row("Punto de encuentro", Kit.option(tr.map(func(t: Dictionary) -> String: return t.name), int(q.start), func(i: int) -> void: Net.set_room("start", i), 330)))
	var snow := play == Net.Play.STAGE and String(StageData.info(q.stage).surface) == "nieve"
	o.add_child(Kit.row("Meteorología", Kit.option(range(5).map(func(i: int) -> String: return Rally.SNOW_W[i]) if snow else Atmosphere.W_NAMES, mini(int(q.weather), 4) if snow else int(q.weather), func(i: int) -> void: Net.set_room("weather", i), 330)))
	o.add_child(Kit.row("Hora", Kit.slider(float(q.hour), 0, 23.75, 0.25, Kit.hhmm, func(x: float) -> void: Net.set_room("hour", x), 190)))
	if play == Net.Play.STAGE: o.add_child(Kit.flow(Kit.label("Salís de uno en uno, cada %d segundos. Os veis, pero no os podéis tocar." % int(Net.STAGGER), 20, Kit.DIM)))
	else: o.add_child(Kit.row("Choques entre coches", Kit.toggle(bool(q.contact), func(b: bool) -> void: Net.set_room("contact", b)), "Sin choques, los coches se atraviesan."))
	var cars := Array(VehicleSpec.list_all() if play != Net.Play.STAGE else RallyKit.eligible())
	cars.sort_custom(func(a: String, b: String) -> bool: return VehicleSpec.peek(a).index < VehicleSpec.peek(b).index)
	o.add_child(Kit.row("Coches y motos" if play != Net.Play.STAGE else "Coches", Kit.option(["Cada uno el que quiera"] + cars.map(func(x: String) -> String: return "%s · %d" % [VehicleSpec.peek(x).display_name(), VehicleSpec.peek(x).index]), cars.find(q.car) + 1, func(i: int) -> void: Net.set_room("car", "" if i == 0 else cars[i - 1]), 330), "O el mismo para todos."))


func _summary(o: VBoxContainer) -> void:
	var q: Dictionary = Net.cfg if Net.running else Net.room
	var play := int(q.play if q.has("play") else q.mode)
	m._fact(o, "Modo", MODES[play])
	if play == Net.Play.STAGE: m._fact(o, "Tramo", StageData.info(q.stage).name)
	elif play != Net.Play.ROAM:
		m._fact(o, "Circuito", Circuits.info(q.track).get("name", ""))
		if play == Net.Play.RACE: m._fact(o, "Vueltas", str(int(q.laps)))
	else: m._fact(o, "Punto de encuentro", m.roam.net().meta.travel[int(q.start)].name)
	m._fact(o, "Meteorología", Rally.weather_name(q.stage, int(q.weather)) if play == Net.Play.STAGE else Atmosphere.W_NAMES[int(q.weather)])
	m._fact(o, "Hora", Kit.hhmm(float(q.hour)))
	if play != Net.Play.STAGE: m._fact(o, "Choques entre coches", "Sí" if q.contact else "No")
	m._fact(o, "Coches", "Cada uno el que quiera" if q.car == "" else VehicleSpec.peek(q.car).display_name())


func _can_share() -> bool:
	return Settings.is_web() and DisplayServer.is_touchscreen_available() and bool(JavaScriptBridge.eval("!!navigator.share"))


func _share() -> void:
	var u: String = Net.link()
	if _can_share():
		JavaScriptBridge.eval("navigator.share({title:'VÉRTICE',text:'Entra en mi sala de VÉRTICE: %s',url:%s}).catch(()=>{})" % [Net.code, JSON.stringify(u)])
		return
	if Settings.is_web(): JavaScriptBridge.eval("navigator.clipboard.writeText(%s).catch(()=>prompt('Copia el enlace',%s))" % [JSON.stringify(u), JSON.stringify(u)])
	else: DisplayServer.clipboard_set(u)
	m.toast("Enlace copiado")


## Pausa durante una partida en red
func page_pause() -> void:
	m._dim()
	var g: Game = m.game
	var v: VBoxContainer = m._panel(560, "Sala %s" % Net.code, "La partida sigue mientras tanto.")
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.button("Continuar", m.resume, 30, true))
	if g is Roam:
		var r: Roam = g
		c.add_child(Kit.button("Mapa", m.go.bind(m.roam.page_map), 30))
		if r.meets.here(): c.add_child(m.meets.button(r.meets.here(), 30))
		for id in r.mates: if r.mates[id].fresh < 6.0:
			c.add_child(Kit.button("Ir con %s" % r.mates[id].driver_name, func() -> void:
				if r.mates.has(id): m.roam_travel(r.pose_by(id)), 30))
		if not r.goals.route.is_empty(): c.add_child(Kit.button("Abandonar la prueba" if r.goals.route.has("limit") else "Abandonar la ruta", func() -> void:
			r.goals.abort_route()
			m.resume(), 30))
	if Net.open_ended(): c.add_child(m.practice.fix_button())
	if int(g.cfg.play) == Net.Play.FREE: m.practice.board(c)
	if Net.players.size() > 1: c.add_child(Kit.button("Jugadores", m.go.bind(page_people), 30))
	c.add_child(m.photo.button(30))
	c.add_child(Kit.button("Ajustes", m.go.bind(m.page_settings), 30))
	c.add_child(Kit.button("Volver a la sala", back_to_room, 30))
	if Net.is_host() and Net.running: c.add_child(Kit.button("Terminar la partida para todos", Net.end_game, 30))
	c.add_child(Kit.button("Salir de la sala", func() -> void: Net.leave(), 30))


## Deja la partida y vuelve a la sala
func back_to_room() -> void:
	Net.away()
	m.leave_game([m.page_home, page_net, page_room])
