extends Node
## Recorre los menús, acciona todos los controles y exige que cada uno produzca un cambio. Después juega por la interfaz.
## Con «foto <carpeta>» guarda capturas de cada página en lugar de probar.
var m: Control
var fails := 0
var n := 0
var seed_setup := 0
var touch := false
var seed_cur := 2


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Cloud.leave()
	Cloud.url = "http://127.0.0.1:9"      # aquí nunca se toca la nube de verdad
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(1600, 900)
	for i in 4: await get_tree().process_frame
	if "tactil" in a:
		touch = true
		Settings.data.touch_force = true
		m._scale_ui()
		m._rebuild()
		for i in 3: await get_tree().process_frame
	for x in a:
		if x.begins_with("pista="): m.pick_circuit(x.substr(6))
		if x.begins_with("fotos="): _pics = x.substr(6)
		if x.begins_with("solo="): _only = x.substr(5).replace("_", " ")
		if x.begins_with("lengua="): _tongue(x.substr(7))
		if x.begins_with("parte="):      # las páginas se reparten entre varios procesos
			_part = int(x.substr(6))
			_parts = 4
	print("ventana ", get_window().size, " lienzo ", m.size)
	if "foto" in a: await _photos(a[a.find("foto") + 1], a)
	elif "repeticion" in a: await _replay_flow(a[a.find("repeticion") + 1])
	elif "vinilos" in a: await _vinyl_flow()
	elif "partida" in a: await _play()
	elif "compra" in a: await _buy_flow()
	elif "mando" in a: await _pad_flow()
	elif "alcance" in a:
		_reach = true
		await _press_all()
		await _yard_pages()
	elif "mundo" in a: await _world_flow()
	elif "copa" in a: await _cup_flow()
	elif "calle" in a: await _street_flow()
	elif "semana" in a: await _week_flow(a[a.find("semana") + 1] if a.size() > a.find("semana") + 1 and "/" in a[a.find("semana") + 1] else "")
	elif "quedada" in a: await _meet_flow(a[a.find("quedada") + 1])
	elif "charla" in a: await _talk_flow(a[a.find("charla") + 1])
	elif "policia" in a: await _police_flow()
	elif "ilegales" in a: await _outlaw_flow(a[a.find("ilegales") + 1] if a.size() > a.find("ilegales") + 1 and "/" in a[a.find("ilegales") + 1] else "")
	elif "pasada" in a: await _drag_flow(a[a.find("pasada") + 1] if a.size() > a.find("pasada") + 1 and "/" in a[a.find("pasada") + 1] else "")
	elif "encargos" in a: await _jobs_flow()
	elif "subasta" in a: await _auction_flow()
	elif "derrape" in a: await _drift_flow()
	elif "rally" in a: await _rally_flow()
	elif "tramo" in a: await _stage_flow()
	elif "entreno" in a: await _drill_flow()
	elif "escuela" in a: await _school_flow(a)
	elif "radio" in a: await _radio_flow(a)
	elif "motores" in a: await _swap_flow()
	elif "motos" in a: await _bikes_flow()
	elif "prueba" in a: await _skill_flow()
	elif "desguace" in a: await _yard_flow()
	elif "negocio" in a: await _business_flow()
	elif "clientes" in a: await _business_pages()
	elif "paginas" in a: await _yard_pages()
	else: await _press_all()
	if _lang == "falsa":      # lo que se dibuja a mano y se ha quedado en español
		for s: String in Loc._shown:
			if Loc._shown[s] == s and not _said.has(s) and RegEx.create_from_string("[A-Za-zÁÉÍÓÚÑáéíóúñü]{3,}").search(s): print("  SIN TRADUCIR: dibujado | ", s.replace("\n", "⏎").left(150))
	get_tree().quit(1 if fails > 0 else 0)


func _vinyl_state() -> Array:
	var v: VinylPages = m.vinyls
	return [var_to_str(v.layers), v.sel, v.zone, v.turn, v.group, v.word, v.face, v.custom, v.gone, v.naming, var_to_str(SaveGame.data.vinyls), m.show3d.pose if m.show3d else [], _toasts()]


## Avisos a la vista: hay botones que solo dejan eso
func _toasts() -> int:
	return m._toast.get_instance_id() if is_instance_valid(m._toast) else 0


var _opened := 0
func _net_state() -> Array:
	var g: GoogleLogin = m.saves.goo
	return [m.net._seek, Net.open.quick, Net.open.busy, Net.open.at, Net.open.on, Net.open.told, Settings.data.open_ok, Cloud.google, Cloud.key, Cloud.linked, _opened, [g.state, g._secret, g.note] if g else [], [m.times.track, m.times.wet, m.times.cls, m.times._why, m.times._wait, m.times._asking, m.times._alias, m.times._got.keys(), m.times._mine.size()], [m.market.cls, m.market.cheap, m.market._why, m.market._wait, m.market._asking, m.market._got, m.market._at, m.market._sel, m.market._price, m.market._want, m.market._alias], [m.saves._show, Cloud._busy if "_busy" in Cloud else 0], var_to_str([SaveGame.data.board, SaveGame.data.market, SaveGame.data.get("weekly", {})])]


func _state() -> int:
	return hash([Settings.compat_saved(), _net_state(), _vinyl_state(), m.replays._ask, ReplayStore.count(), var_to_str([SaveGame.data.rally, SaveGame.data.sponsors, SaveGame.data.team, SaveGame.data.engines, SaveGame.data.business, m.business.tab, SaveGame.data.get("avatar")]), m.engines.fam, m.engines.in_car, _demo(), [m.rally.tab, m.rally.diff, m.rally.weather, m.rally.hour, m.rally.back_way, m.sponsors.slot, m.practice.o, m.roam._meet, m.practice.place, m.practice.track, m.practice.back_way, m.practice.now, m.team._c1, m.team._c2, m.team._gift, Team.busy, Team.seen, Net.phase, m.show3d.shown if m.show3d else "", Net.pick], PlayerInput.capture.is_valid(), Cloud.state, Cloud.note, var_to_str(Settings.data), var_to_str([SaveGame.data.money, SaveGame.data.garage, SaveGame.data.current, SaveGame.data.slots, SaveGame.data.challenges, SaveGame.data.licences, SaveGame.data.id, SaveGame.data.cups]), m.cups.tab, m.cups.level, m.garage.sel, m.garage.tab, m.custom.tab, var_to_str(m.custom.draft), m.career.tab, m.dealer.sel, m.dealer.paint, m.dealer.sort, var_to_str([m.dealer.flt, m.dealer.cmp]), m.show3d.visual.paint_mat.get_shader_parameter("color") if m.show3d else null, m.stack.map(func(c: Callable) -> String: return str(c.get_method(), c.get_bound_arguments())), m._tab, var_to_str(m._last_cfg), m.game != null, get_tree().paused, Net.phase, var_to_str([Net.room, Net.running, Net.players.keys()]), m._toast.get_instance_id() if is_instance_valid(m._toast) else 0, _work_state()])


## El acelerón de muestra que esté sonando
func _demo() -> int:
	for q in m.get_children(): if q is EngineDemo and not q.is_queued_for_deletion(): return q.get_instance_id()
	return 0


func _work_state() -> int:
	var s: Dictionary = SaveGame.data.scrap
	var t := m.stage as ShopScene
	return hash([var_to_str(s), m.yard.sel, m.yard.said, m.yard.tried.keys(), m.shop.st, m.shop.part, m.shop.todo, m.shop.bulk_q, m.shop.run.size(), m.shop.power, m.shop.faults.size(), [t.busy, t.tool, t.job.get("key", ""), t._hold, t._flip_to, t._shake] if t else [m.stage._shake if m.stage and "_shake" in m.stage else 0.0]])


func _controls(k: Node) -> Array:
	var r := []
	for c in k.get_children():
		if c is BaseButton or c is HSlider: r.append(c)
		r.append_array(_controls(c))
	return r


func _name(c: Control) -> String:
	if c is Button and c.text != "": return c.text
	var p := c.get_parent()
	while p and p != m.layer:
		var l := p.find_children("*", "Label", true, false)
		if l.size(): return l[0].text
		p = p.get_parent()
	return c.tooltip_text


## Con un mando hay que poder llegar a todo: desde lo primero que sale elegido, con la cruceta y LB/RB
var _reach := false
func _reachable(title: String, open: Callable) -> void:
	_seed()
	PlayerInput.last_device = "mando"
	open.call()
	for i in 3: await get_tree().process_frame
	if get_viewport().gui_get_focus_owner() == null:
		fails += 1
		print("  NADA ELEGIDO AL ABRIR: ", title)
	_spread(title)


## Desde lo primero de la página que está abierta, ¿adónde se llega con la cruceta?
func _spread(title: String) -> void:
	var all: Array[Control] = m.focusables(m.layer)
	if all.is_empty():
		fails += 1
		print("  SIN NADA QUE ELEGIR: ", title)
		return
	var seen := {all[0]: true}
	var l := [all[0]]
	for t in m.layer.find_children("*", "Container", true, false):      # las pestañas se alcanzan con LB y RB
		if t.has_meta("tabs"): for b in t.get_children(): if b in all and not seen.has(b):
			seen[b] = true
			l.append(b)
	while l.size():
		var c: Control = l.pop_back()
		for s in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			if c is HSlider and s.x != 0.0: continue
			var q := PadNav.neighbor(c, all, s)
			if q and not seen.has(q):
				seen[q] = true
				l.append(q)
	n += all.size()
	if "--rects" in OS.get_cmdline_user_args() and all.any(func(c: Control) -> bool: return not seen.has(c)):
		for c in all: print("      ", _name(c).left(30), " ", c.get_global_rect(), " ", seen.has(c), " ", PadNav._box(c).get_global_rect() if PadNav._box(c) else "")
	for c in all: if not seen.has(c):
		fails += 1
		print("  NO SE LLEGA CON EL MANDO: %s / %s" % [title, _name(c)])


func _joy(b: int, frames := 3) -> void:
	for on in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b as JoyButton
		ev.pressed = on
		Input.parse_input_event(ev)
		for i in frames: await get_tree().process_frame


func _joy_axis(a: int, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = a as JoyAxis
	ev.axis_value = v
	Input.parse_input_event(ev)


func _at() -> String:
	var o := get_viewport().gui_get_focus_owner()
	return "" if o == null else (o.text if o is Button else o.get_class())


## Lleva la selección hasta un botón pulsando la cruceta, como lo haría una persona
func _joy_to(t: String) -> bool:
	for i in 60:      # hacia donde se ve el botón, como quien mira la pantalla; si por ahí no avanza, por el otro eje
		if _at() == t: return true
		var to := _controls(m.layer).filter(func(c: Control) -> bool: return c is Button and c.text == t and c.is_visible_in_tree())
		var was := get_viewport().gui_get_focus_owner()
		if to.is_empty(): break
		var d: Vector2 = to[0].get_global_rect().get_center() - was.get_global_rect().get_center() if was else Vector2.DOWN
		var h := 14 if d.x > 0.0 else 13
		var v := 12 if d.y > 0.0 else 11
		var first := v if absf(d.y) > 20.0 else h
		await _joy(first)
		if get_viewport().gui_get_focus_owner() == was: await _joy(h if first == v else v)
		if get_viewport().gui_get_focus_owner() == was: break
	for d in [12, 14, 11, 13, 12, 14, 12]:
		for i in 26:
			if _at() == t: return true
			var was := get_viewport().gui_get_focus_owner()
			await _joy(d)
			if get_viewport().gui_get_focus_owner() == was: break
	return _at() == t


func _joy_open(t: String) -> void:
	if not await _joy_to(t): _ok("con la cruceta se llega a «%s» (está en «%s»)" % [t, _at()], false)
	await _joy(0)
	for i in 3: await get_tree().process_frame


## Partida entera sin teclado ni ratón: portada, reasignar un botón, escribir, taller con la herramienta, carrera, pausa y salir
func _pad_flow() -> void:
	seed_cur = 1
	_seed()
	Settings.data.quality = 0
	Settings.data.auto_gears = true
	m.stack = [m.page_home]
	m._rebuild()
	await _joy(12)
	_ok("con el mando hay algo elegido («%s»)" % _at(), _at() != "" and PlayerInput.last_device == "mando")
	_ok("abajo sale la leyenda de botones (%d)" % m.pad._hints.size(), m.pad._hints.size() >= 2)
	await _joy_open("Ajustes")
	_ok("A abre Ajustes", m.stack[-1].get_method() == "page_settings")
	var tab: int = m._tab
	await _joy(10)
	_ok("RB pasa de pestaña", m._tab == tab + 1)
	await _joy(10)
	await _joy_open("Cambiar teclas y botones")
	_ok("se abre la página de reasignar", m.stack[-1].get_method() == "page_binds")
	# freno de mano (B) y subir marcha (A) se intercambian
	for i in 4: await _joy(12)
	await _joy(0)
	_ok("espera a que se pulse un botón", PlayerInput.capture.is_valid())
	await _joy(0)
	for i in 3: await get_tree().process_frame
	_ok("A pasa al freno de mano y B a subir marcha", PlayerInput.pad_of("freno_mano") == ["b", 0] and PlayerInput.pad_of("subir_marcha") == ["b", 1])
	_ok("el motor lo sabe", InputMap.action_get_events("freno_mano").any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton and e.button_index == 0))
	PlayerInput.listen(func(kind: String, x: Variant) -> void: PlayerInput.assign("gas", kind, x))
	PlayerInput._rest[2] = -1.0
	_joy_axis(2, 1.0)
	for i in 3: await get_tree().process_frame
	_ok("un pedal que descansa en −1 se calibra solo", PlayerInput.pad_of("gas") == ["a", 2, -1.0, 1.0])
	_joy_axis(2, 0.0)
	await get_tree().process_frame
	_ok("a medio pisar da la mitad (%.2f)" % PlayerInput.strength("gas"), absf(PlayerInput.strength("gas") - 0.5) < 0.02)
	_joy_axis(2, -1.0)
	PlayerInput.restore()
	_ok("«como venía» lo deja de fábrica", PlayerInput.pad_of("gas") == PlayerInput.def_of("gas")[3] and PlayerInput.pad_of("freno_mano") == ["b", 1])
	_joy_axis(2, 0.0)
	await _joy(1)
	_ok("B vuelve a Ajustes con el mismo botón elegido", m.stack[-1].get_method() == "page_settings" and _at() == "Cambiar teclas y botones")
	await _joy_open("Probar el mando")
	await _joy(1)
	_ok("en la prueba, B suelto no sale", m.stack[-1].get_method() == "page_test")
	await _joy(1, 60)
	_ok("y mantenido, sí", m.stack[-1].get_method() == "page_settings")
	# deslizador
	m._tab = 3
	m._rebuild()
	for i in 3: await get_tree().process_frame
	(m.layer.find_children("*", "HSlider", true, false)[0] as Control).grab_focus()
	var vol: float = Settings.data.vol_master
	await _joy(13)
	_ok("izquierda baja el volumen (%.2f → %.2f)" % [vol, Settings.data.vol_master], float(Settings.data.vol_master) < vol)
	# lista desplegable
	m._tab = 1
	m._rebuild()
	for i in 3: await get_tree().process_frame
	(m.layer.find_children("*", "OptionButton", true, false)[0] as Control).grab_focus()
	var gears: bool = Settings.data.auto_gears
	await _joy(0)
	_ok("A abre la lista", m.pad._popup())
	await _joy(11)
	await _joy(0)
	for i in 4: await get_tree().process_frame
	_ok("se elige otra opción", bool(Settings.data.auto_gears) != gears and not m.pad._popup())
	Settings.setv("auto_gears", true)
	# escribir
	m.stack = [m.page_home, m.net.page_net]
	m._rebuild()
	for i in 3: await get_tree().process_frame
	var e: LineEdit = m.layer.find_children("*", "LineEdit", true, false)[0]
	e.grab_focus()
	await _joy(0)
	_ok("A en una casilla abre el teclado", m.pad.osk != null)
	while m.pad.osk.text != "": await _joy(2)
	for d in [12, 0]: await _joy(d)      # de la Q a la A
	await _joy(6)
	_ok("se escribe con el mando («%s»)" % Settings.data.net_name, Settings.data.net_name == "A" and m.pad.osk == null)
	# girar el coche y acercar
	m.stack = [m.page_home]
	m._rebuild()
	for i in 3: await get_tree().process_frame
	var yaw: float = m.show3d.yaw
	_joy_axis(2, 1.0)
	for i in 20: await get_tree().process_frame
	_joy_axis(2, 0.0)
	_ok("la palanca derecha gira el coche", absf(m.show3d.yaw - yaw) > 0.1)
	var z: float = m.show3d.dist
	_joy_axis(5, 1.0)
	for i in 20: await get_tree().process_frame
	_joy_axis(5, 0.0)
	_ok("RT acerca", m.show3d.dist < z)
	# correr
	await _joy_open("Carrera")
	_ok("se abre Carrera", m.stack[-1].get_method() == "page_setup")
	await _joy_open("Salir a pista")
	await _wait_game()
	var g: Game = m.game
	while g.session.state != RaceSession.State.RUNNING: await get_tree().process_frame
	_ok("en carrera no hay menú ni leyenda", m.pad._hints.is_empty())
	_joy_axis(5, 1.0)
	for i in 200: await get_tree().process_frame
	_ok("RT acelera (%.0f km/h)" % (g.player.speed * 3.6), g.player.speed > 8.0)
	_joy_axis(0, 0.7)
	for i in 6: await get_tree().process_frame
	_ok("la palanca gira (%.2f)" % g.player.input.steer, g.player.input.steer > 0.3)
	_joy_axis(0, 0.05)
	for i in 6: await get_tree().process_frame
	_ok("dentro de la zona muerta no gira (%.3f)" % g.player.input.steer, absf(g.player.input.steer) < 0.001)
	_joy_axis(0, 0.0)
	_joy_axis(5, 0.0)
	_joy_axis(4, 1.0)
	for i in 5: await get_tree().process_frame
	_ok("LT frena", g.player.input.brake > 0.9)
	_joy_axis(4, 0.0)
	await _joy(6)
	_ok("START para el juego", m.stack.size() == 1 and get_tree().paused)
	await _joy(6)
	_ok("y START sigue", m.stack.is_empty() and not get_tree().paused)
	PlayerInput.pad_plugged.emit("", false)
	for i in 3: await get_tree().process_frame
	_ok("si el mando se desconecta, se para solo", m.stack.size() == 1 and get_tree().paused)
	await _joy_open("Salir al menú")
	for i in 4: await get_tree().process_frame
	_ok("se sale al menú con el mando", m.game == null and m.stack[-1] == m.page_home)
	print("RESULTADO MANDO: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


var _pics := ""     ## fotos=carpeta: solo se retratan las páginas
var _only := ""      ## solo=título_de_la_página
var _part := 0
var _parts := 1
var _k := 0


func _page(title: String, open: Callable) -> void:
	_k += 1
	if _only != "" and not title.begins_with(_only) or _only == "" and _k % _parts != _part: return
	if _reach:
		await _reachable(title, open)
		return
	_seed()
	open.call()
	for i in 3: await get_tree().process_frame
	_layout(title)
	if _lang != "":
		_read_page(title)
		return
	var cnt := _controls(m.layer).size()
	var done := 0
	var why := 0
	for i in cnt:
		_seed()
		open.call()
		await get_tree().process_frame
		var cs := _controls(m.layer)
		if i >= cs.size(): continue
		var c: Control = cs[i]
		var nm := _name(c)
		if nm in ["Reiniciar el juego para aplicarlo", "Salir", "Salir a pista", "Salir a la carretera", "Probar", "Probarlo en contrarreloj", "Empezar", "Entrar en el paseo", "Salir a pista"]: continue      # abren una partida: se prueban en «partida» y «compra»
		if c.has_meta("starts") and not c.disabled: continue      # también abren partida: se prueban en «copa»
		if c is BaseButton and c.disabled:
			why += 1
			if nm == "": print("  BOTÓN APAGADO SIN EXPLICACIÓN: ", title)
			continue
		if c is Button and _is_current(c, title): continue
		if nm == "Restaurar posiciones": Settings.data.touch_layout = {"gas": [0.5, 0.5, 1.0]}
		if title == "editor táctil" and c is HSlider: m._editor.selected = "gas"
		var before := _state()
		var cl := c.get_class()
		if c is OptionButton:
			var k: int = (c.selected + 1) % c.item_count
			c.selected = k
			c.item_selected.emit(k)
		elif c is CheckButton: c.button_pressed = not c.button_pressed
		elif c is HSlider: c.value = c.min_value if c.value > (c.min_value + c.max_value) * 0.5 else c.max_value
		else: c.pressed.emit()
		await get_tree().process_frame
		if nm.begins_with("Entrar"):      # sortear el cuadro de un torneo de aceleración lleva un momento
			while m.drag._busy: await get_tree().process_frame
			await get_tree().process_frame
		if nm == "Echar": await get_tree().create_timer(0.4).timeout      # antes de cortar espera a que le llegue el aviso
		n += 1
		if _state() == before:
			fails += 1
			print("  SIN EFECTO: %s / %s (%s)" % [title, nm, cl])
		else: done += 1
	print("%-24s %d controles, %d con efecto comprobado%s" % [title, cnt, done, ", %d apagados con su motivo" % why if why else ""])


## Pestaña, coche o color que ya está elegido: volver a pulsarlo no cambia nada
func _is_current(c: Button, title: String) -> bool:
	var sb := c.get_theme_stylebox("normal") as StyleBoxFlat
	if c.tooltip_text != "": return sb.border_color == Color.WHITE
	if title.begins_with("ajustes") and c.text == Settings.Q_NAMES[int(Settings.data.quality)]: return true
	if title == "ediciones" and c.text == "En uso": return true
	if title.begins_with("mundial") and c.get_parent().has_meta("tabs") and c.text == ("Todas" if m.times.cls == "" else m.times.cls): return true
	if title.begins_with("mercado") and c.get_parent().has_meta("tabs") and c.text == ("Todos" if m.market.cls == "" else m.market.cls): return true
	if title.begins_with("vinilos") and c.text == Vinyl.ZONES[m.vinyls.zone] and not m.vinyls.turn: return true
	if title.begins_with("formas") and c.get_parent().has_meta("tabs") and c.get_index() == m.vinyls.group: return true
	if title.begins_with("ajustes") and c.text == ["Gráficos", "Conducción", "Controles", "Sonido", "Partida"][m._tab]: return true
	if (title.begins_with("competiciones") or title.begins_with("copas de motos")) and c.text == CupPages.TABS[m.cups.tab][1]: return true
	if c.text.begins_with("Motos · " if m.dealer.bikes else "Coches · ") and c.get_parent().has_meta("tabs"): return true
	if title.begins_with("negocio, ") and c.text.begins_with(BusinessPages.TABS[m.business.tab][1]): return true
	if title.begins_with("rally") and c.text == RallyPages.TABS[m.rally.tab][1]: return true
	if title.begins_with("equipo") and c.text == "Equipo": return true
	if (title.begins_with("rally") or title.begins_with("tramo")) and c.text.begins_with(String(Career.current().get("compound", "-"))) and sb and sb.bg_color.is_equal_approx(Kit.ACC): return true
	if title.begins_with("progreso") and c.text == CareerPages.TABS[m.career.tab]: return true
	if title.begins_with("personalizar"):
		if c.text == CustomPages.TABS[m.custom.tab]: return true
		if sb and sb.border_color == Color.WHITE: return true
	if title.begins_with("puesto") and c.text == ShopPages.STATIONS.filter(func(x: Array) -> bool: return x[0] == m.shop.st)[0][1]: return true
	if title.begins_with("taller") or title.begins_with("motor"):
		if c.text == GaragePages.TABS[m.garage.tab]: return true
		var st := int(Career.car(m.garage.sel).setup)
		if c.text == ("De serie" if st < 0 else "Reglaje %d" % (st + 1)): return true
	return c.text == "" and not c is CheckButton and not c is OptionButton and sb and sb.border_width_left > 0


## Los paneles y la barra de saldo caben en la pantalla y no se pisan
## «lengua=xx»: las páginas en otro idioma, sin pulsar nada. Apunta lo que se sale de su sitio y los signos sin letra.
## «lengua=falsa»: cada frase traducida cambia sus letras latinas por otras; lo que siga en latín es que nadie lo traduce.
const LATIN := "abcdefghijklmnopqrstuvwxyzáéíóúñü"
const FALSE := "абцдефгхийклмнопярстувшхузаеиоуню"
var _lang := ""
var _said := {}
func _tongue(c: String) -> void:
	_lang = c
	if c != "falsa":
		Loc.set_lang(c)
		if Loc.code != c: fails += 1
		return
	var o := Translation.new()
	o.locale = "ru"
	var re := RegEx.create_from_string("%[+0-9.]*[dsf]|\\{[a-z_]+\\}")
	for k in Loc._lines("claves"):
		var s := k.c_unescape()
		var t := ""
		var at := 0
		for h in re.search_all(s):
			t += _false(s.substr(at, h.get_start() - at)) + h.get_string()
			at = h.get_end()
		o.add_message(s, t + _false(s.substr(at)))
	Loc._tr = o
	Loc.code = "ru"
	Loc.on = true
	TranslationServer.add_translation(o)
	TranslationServer.set_locale("ru")
	Loc._forget()


static func _false(s: String) -> String:
	var o := ""
	for ch in s:
		var i := LATIN.find(ch.to_lower())
		o += ch if i < 0 else (FALSE[i] if ch == ch.to_lower() else FALSE[i].to_upper())
	return o


func _read_page(title: String) -> void:
	n += 1
	for c in _all(m.layer):
		if not c is Control or not c.is_visible_in_tree(): continue
		var s := ""
		if c is Label or c is Button or c is RichTextLabel: s = c.atr(c.text) if c.can_auto_translate() else c.text
		if s.strip_edges() == "": continue
		if _lang == "falsa":
			if RegEx.create_from_string("[A-Za-zÁÉÍÓÚÑáéíóúñü]{3,}").search(s) and not _said.has(s):
				_said[s] = 1
				print("  SIN TRADUCIR: %s | %s" % [title, s.replace("\n", "⏎").left(150)])
			continue
		var f: Font = c.get_theme_font("font") if not c is RichTextLabel else c.get_theme_font("normal_font")
		for ch in s:
			if ch.unicode_at(0) > 32 and not f.has_char(ch.unicode_at(0)) and not _said.has(ch):
				_said[ch] = 1
				fails += 1
				print("  SIN LETRA: %s U+%04X en %s | %s" % [ch, ch.unicode_at(0), title, s.left(60)])
		var bad := ""
		if c is Label:
			if c.get_visible_line_count() < c.get_line_count() : bad = "no cabe"
			elif c.autowrap_mode == TextServer.AUTOWRAP_OFF and c.get_minimum_size().x > c.size.x + 1.0: bad = "más ancho que su hueco"
		elif c is Button and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x > c.size.x - 6.0: bad = "botón corto"
		if bad == "":      # fuera de la ventana que lo contiene, a lo ancho
			var p: Control = c.get_parent_control()
			var r: Rect2 = c.get_global_rect()
			while p and p != m.layer:
				if p.clip_contents or p is PanelContainer:
					var q: Rect2 = p.get_global_rect()
					if r.size.x > 1.0 and (r.end.x > q.end.x + 2.0 or r.position.x < q.position.x - 2.0): bad = "se sale de " + p.get_class()
					break
				p = p.get_parent_control()
		if bad != "" and not _said.has([title, s]):
			_said[[title, s]] = 1
			print("  ESTRECHO: %s | %s | %s" % [title, bad, s.replace("\n", "⏎").left(110)])


func _all(q: Node) -> Array:
	var o := [q]
	for c in q.get_children(): o.append_array(_all(c))
	return o


func _layout(title: String) -> void:
	if m.stack.size(): _spread(title)      # todo lo que se ve se alcanza también con el mando
	var l: Array[Control] = []
	for c in m.layer.get_children():
		if c is PanelContainer or c is HBoxContainer: l.append(c)
	for c in l:
		var r := c.get_global_rect()
		if not Rect2(Vector2.ZERO, m.size).grow(1.0).encloses(r):
			fails += 1
			print("  FUERA DE LA PANTALLA: %s %s en %s" % [title, r, m.size])
		for d in l:
			if d.get_index() > c.get_index() and r.intersects(d.get_global_rect()):
				fails += 1
				print("  PANELES PISADOS: %s %s con %s" % [title, r, d.get_global_rect()])


## Partida de prueba con de todo: varios coches, daños, juegos de neumáticos y dinero
func _seed() -> void:
	Settings.set_compat(false)
	GoogleLogin.opener = func(_u: String) -> void: _opened += 1
	if Cloud.google != "":
		Cloud.google = ""
		Cloud.key = ""
		Cloud.linked = false
		WorldTimes.busy = false
		Market.busy = false
		if m.saves.goo: m.saves.goo.state = GoogleLogin.OFF
	PlayerInput.capture = Callable()
	if Cloud.state != Cloud.OFF: Cloud._go(Cloud.OFF, "")
	Settings.data.edition_seen = true
	Settings.data.cloud_asked = true
	SaveGame.data = SaveGame._defaults()
	SaveGame.data.money = 90000
	for id in ["solenne_pico", "hoshiro_sori"]: Career.buy(id, 5)
	Career.buy_tyres(1, "Semislick")
	var c := Career.car(1)
	c.dmg = {"engine": 0.3, "gearbox": 0.1, "aero": 0.4, "suspension": -0.2, "wheels": [0.1, 0.0, 0.0, 0.0]}
	c.sets["Económico"] = [0.4, 0.4, 0.3, 0.3]
	c.setups[0] = {"final": 5, "arb_f": 2}
	Career.set_setup(1, seed_setup)
	Career.select(seed_cur)
	m.garage.sel = 1
	m.engines.fam = 0
	m.engines.in_car = false
	m.dealer.flt = DealerPages.NO_FILTER.duplicate()
	m.dealer.flt.price = 100000
	m.dealer.sort = 0
	m.dealer.cmp = ["solenne_pico", "hoshiro_sori", ""]
	m.dealer.sel = "hoshiro_kanna"
	m.dealer.bikes = false
	if seed_bike: _seed_bike()


## Con una moto en uso (la 3) y otra a medio gastar (la 4)
var seed_bike := false
func _seed_bike() -> void:
	SaveGame.data.money = 200000
	SaveGame.data.slots = 6
	for id in ["hoshiro_ikazuchi", "dunmore_nomad"]: Career.buy(id, 4)
	var c := Career.car(3)
	c.dmg = {"engine": 0.2, "gearbox": 0.1, "aero": 0.5, "suspension": 0.2, "wheels": [0.1, 0.1, 0.0, 0.0]}
	c.up = {"engine": 1, "ecu": 1}
	c.sets["Moto slick"] = [0.3, 0.3, 0.4, 0.4]
	c.setups[0] = {"final": 4, "spring_f": 2}
	Career.set_setup(3, 0)
	SaveGame.data.money = 90000
	Career.select(3)
	m.garage.sel = 3
	m.dealer.bikes = true
	m.dealer.flt = DealerPages.NO_FILTER.duplicate()
	m.dealer.flt.price = 100000
	m.dealer.cmp = ["hoshiro_ikazuchi", "dunmore_nomad", ""]
	m.dealer.sel = "haneul_jebi"


## Todos los menús que cambian llevando una moto
func _bikes_flow() -> void:
	seed_bike = true
	await _page("inicio con moto", func() -> void:
		m.stack = [m.page_home]
		m._rebuild())
	for q in [["carrera con moto", m.page_setup.bind(RaceSession.Mode.RACE)], ["contrarreloj con moto", m.page_setup.bind(RaceSession.Mode.TIME_TRIAL)], ["mundo con moto", m.roam.page_setup], ["sala de motos", m.dealer.page_dealer],
		["filtros de motos", m.dealer.page_filters], ["ficha de moto", m.dealer.page_car.bind("haneul_jebi")], ["comparador de motos", m.dealer.page_compare], ["compra de moto", m.dealer.page_buy.bind("haneul_jebi")], ["garaje con moto", m.garage.page_garage],
		["patrocinios con moto", m.sponsors.page_sponsors], ["copa de motos", m.cups.page_cup.bind("moto_super")], ["copa de un modelo de moto", m.cups.page_cup.bind("moto_mouette")], ["copa de coches con moto", m.cups.page_cup.bind("primer_volante")],
		["entrenamiento con moto", m.practice.page_practice], ["progreso con moto", m.career.page_progress]]:
		await _page(q[0], _open(q[1]))
	await _page("copas de motos", func() -> void:
		for i in CupPages.TABS.size(): if CupPages.TABS[i][0] == "moto": m.cups.tab = i
		_open(m.cups.page_cups).call())
	for t: int in GaragePages.BIKE_ORDER:
		await _page("taller de moto %d" % t, func() -> void:
			m.garage.tab = t
			_open(m.garage.page_workshop.bind(3)).call())
	for uid in [3, 4]: for t: int in CustomPages.BIKE_TABS:
		await _page("personalizar moto %d, %d" % [uid, t], func() -> void:
			m.custom.uid = uid
			m.custom.tab = t
			m.custom.draft = Look.of({"paint": 3, "hsv": [0.6, 0.8, 0.5], "finish": 1, "pattern": 1, "c2": 1, "c3": 4, "number": 27})
			_open(m.custom.page.bind(uid)).call())
	seed_bike = false


## El editor de vinilos en cada situación
func _vinyl(k: String) -> Callable:
	return func() -> void:
		SaveGame.data.vinyls = []
		m.custom.uid = 1
		m.custom.tab = 1
		m.custom.draft = Look.of({"paint": 3, "art": "" if k in ["vinilos vacío", "diseños vacío"] else VinylHouse.code(7)})
		m.stack = [m.page_home, m.garage.page_garage, m.custom.page.bind(1)]
		var v: VinylPages = m.vinyls
		v.word = "HOLA" if k == "texto escrito" else ""
		v.face = 0
		v.gone = -1
		v.naming = ""
		v.open()
		match k:
			"vinilos, derecha": v.zone = 1
			"vinilos, arriba": v.zone = 2
			"vinilos, frente": v.zone = 3
			"vinilos, forma": v.sel = 1
			"vinilos, letras": v.sel = 3
			"vinilos, fundido":
				v.layers = [Vinyl.layer(Vinyl.FADE), Vinyl.layer(5)]
				v.sel = 0
			"vinilos, reflejo":
				v.zone = 1
				v.sel = 1
				v.custom = true
			"vinilos, girando": v.turn = true
			"vinilos, lleno":
				while v.layers.size() < Vinyl.MAX: v.layers.append(Vinyl.layer(v.layers.size()))
			"diseños":
				VinylBook.save("Uno", VinylHouse.code(2))
				VinylBook.save("Dos", VinylHouse.code(3))
		if k in ["vinilos, izquierda", "vinilos, forma"]:
			v._touch("")
			v.layers[1].x += 0.1
		if k.begins_with("formas"):
			v.group = int(k.get_slice(" ", 1))
			m.stack.append(v.page_shapes)
		if k.begins_with("texto"): m.stack.append(v.page_text)
		if k.begins_with("diseños"): m.stack.append(v.page_designs)
		m._rebuild()


func _open(p: Callable, tab := -1) -> Callable:
	return func() -> void:
		if tab >= 0: m._tab = tab
		m.stack = [m.page_home, p]
		m._rebuild()


## Cambio de motor en todos sus estados
const SWAPS := ["motor puesto", "motor almacén", "motor familia", "motor eléctrico", "motor cabe", "motor en el coche", "motor con obra", "motor no cabe", "motor sin dinero", "motor usado", "motor vender"]
func _swap(k: String) -> Callable:
	return func() -> void:
		SaveGame.data.money = 400000
		m.engines.fam = 0
		m.engines.in_car = k == "motor en el coche"
		m.garage.tab = 5
		Engines.fit(2, "i5_23", -1)
		if k != "motor almacén": Engines.fit(2, "v8_62", -1)
		SaveGame.data.engines.append({"id": "v12_60tt", "up": {"engine": 1}, "dmg": 0.2})
		if k == "motor almacén": Engines.fit(2, "", -1)
		if k == "motor familia": m.engines.fam = 5
		if k == "motor sin dinero": SaveGame.data.money = 100
		var uid := 2
		var at: Callable = m.garage.page_workshop
		match k:
			"motor eléctrico":
				uid = Career.car(2).uid + 40
				SaveGame.data.garage.append(Career.car(2).duplicate(true))
				SaveGame.data.garage[-1].uid = uid
				SaveGame.data.garage[-1].id = "arrizu_espiral"
				SaveGame.data.garage[-1].erase("eng")
				at = at.bind(uid)
			"motor cabe", "motor en el coche", "motor sin dinero": at = m.engines.page_engine.bind(2, "v4_20t", -1)
			"motor con obra": at = m.engines.page_engine.bind(2, _tight("hoshiro_sori"), -1)
			"motor no cabe": at = m.engines.page_engine.bind(1, "v12_60tt", -1)
			"motor usado": at = m.engines.page_engine.bind(2, SaveGame.data.engines[0].id, 0)
			"motor vender": at = m.engines.page_sell.bind(0)
			_: at = at.bind(uid)
		m.stack = [m.page_home, m.garage.page_garage, at]
		m._rebuild()


## Un motor que en ese coche solo entra cortando chapa
func _tight(id: String) -> String:
	for e: String in Engines.ids(): if Engines.fits(id, e) and Engines.work(id, e) > 0: return e
	return "v8_62"


## Páginas de rally y de patrocinios en todos sus estados
const SCENES := ["rally sin licencia", "rally con licencia", "rally temporada nueva", "rally temporada", "rally inscripción", "rally sin coche", "rally asistencia 0", "rally asistencia 1", "rally final", "rally podio", "rally sueltos", "tramo", "tramo sin jaula", "tramo coche no válido",
	"taller rally completo", "taller rally no", "taller cerrado", "patrocinios", "patrocinios vacío", "patrocinio oferta", "patrocinio romper", "depósito", "depósito sin dinero", "depósito con deuda", "depósito vacío", "garaje con depósito", "patrocinios incautado",
	"aceleración", "aceleración torneo", "aceleración otro coche", "aceleración pobre", "banco", "banco preparado", "banco eléctrico"]
func _scene(k: String) -> Callable:
	return func() -> void:
		seed(7)
		SaveGame.data.money = 400000
		SaveGame.data.slots = 8
		m.rally.tab = 0
		m.rally.diff = -1
		m.rally.back_way = false
		m.rally.weather = 0
		m.rally.hour = 11.0
		var uid := Career.buy("hoshiro_kanna", 9)
		var c := Career.car(uid)
		var fit := func() -> void:
			for q in [["kit", 1], ["susp", 2], ["guard", 1], ["hb", 1], ["pods", 2], ["flaps", 1], ["scoop", 1], ["spare", 1]]: RallyKit.fit(uid, q[0], q[1])
			Career.buy_tyres(uid, "Tierra blanda")
			Career.buy_tyres(uid, "Rally asfalto")
		if k != "tramo sin jaula" and k != "rally sin coche": fit.call()
		if k in ["tramo coche no válido", "taller rally no", "rally sin coche"]:
			var bad := Career.buy("tarvos_vento", 3)
			Career.select(bad)
			if k == "rally sin coche":
				for x in Career.garage().duplicate(): if int(x.uid) != bad: Career.garage().erase(x)
			uid = bad
		m.garage.sel = uid
		if not k in ["rally sin licencia"]: Rally.data().licence = 2
		if k in ["rally temporada", "rally inscripción", "rally sin coche", "rally asistencia 0", "rally asistencia 1", "rally final", "rally podio", "taller cerrado"]: Rally.new_season(0, 1)
		var run := func(nst: int, t: float) -> void:
			for i in nst:
				var tm := Rally.rival_times(Rally.season(), Rally.event(), int(Rally.event().next))
				var l := tm.map(func(r: Dictionary) -> float: return r.times[-1])
				l.sort()
				m.rally._last = Rally.stage_done(l[4] * t, tm, {"clean": i % 2 == 0})
		if k in ["rally asistencia 0", "rally asistencia 1", "taller cerrado"]:
			Rally.enter(uid)
			if k != "rally asistencia 0":
				run.call(1, 0.99)
				c.dmg = {"engine": 0.12, "gearbox": 0.0, "aero": 0.35, "suspension": -0.22, "wheels": [0.2, 0.0, 0.0, 0.1]}
				c.sets["Tierra blanda"] = [0.4, 0.38, 0.5, 0.52]
		if k == "rally podio":
			Rally.enter(uid)
			run.call(3, 0.97)
		if k == "rally final":
			for i in 3:
				if Rally.enter(uid) != "": print("  NO SE PUDO INSCRIBIR: ", Rally.enter(uid))
				run.call(3, 0.97)
		if k in ["patrocinios", "patrocinio oferta", "patrocinio romper"]:
			SaveGame.data.xp = 60000
			Sponsors.refresh(true)
			Sponsors.sign_deal(0, uid, Sponsors.free_slots(uid)[0])
			Sponsors.sign_deal(0, uid, Sponsors.free_slots(uid)[0])
			Sponsors.refresh(true)
			m.sponsors.slot = Sponsors.free_slots(uid)[0]
		if k == "patrocinios vacío": SaveGame.data.garage = []
		m.garage.tab = 3
		if k == "rally sueltos": m.rally.tab = 1
		var p := {"rally temporada nueva": m.rally.page_new_season.bind(1), "rally inscripción": m.rally.page_enter, "rally sin coche": m.rally.page_enter, "rally asistencia 0": m.rally.page_event, "rally asistencia 1": m.rally.page_event, "rally podio": m.rally.page_podium,
			"tramo": m.rally.page_stage.bind("cortijo"), "tramo sin jaula": m.rally.page_stage.bind("revueltas"), "tramo coche no válido": m.rally.page_stage.bind("lago"), "taller rally completo": m.garage.page_workshop.bind(uid), "taller rally no": m.garage.page_workshop.bind(uid),
			"taller cerrado": m.garage.page_workshop.bind(uid), "patrocinios": m.sponsors.page_sponsors, "patrocinios vacío": m.sponsors.page_sponsors, "patrocinio oferta": m.sponsors.page_offer.bind(0)}
		if k.begins_with("depósito") or k in ["garaje con depósito", "patrocinios incautado"]:
			if k == "patrocinios incautado":
				SaveGame.data.xp = 60000
				Sponsors.refresh(true)
				Sponsors.sign_deal(0, uid, Sponsors.free_slots(uid)[0])
			var other := Career.buy("tarvos_vento", 3)
			for u: int in [uid, other]:
				if k == "depósito vacío" or k == "depósito con deuda" and u == other: continue
				Outlaw.rig = {"cop": "me", "seize": 1.0}
				Outlaw.nabbed(Outlaw.enter("callejones", 0, u), 3)
			Outlaw.rig = {}
			if k == "depósito sin dinero": SaveGame.data.money = 1200
			if k == "depósito con deuda": Outlaw.data().debt = 31500
			SaveGame.data.achievements = {}
			p[k] = m.garage.page_garage if k == "garaje con depósito" else (m.sponsors.page_sponsors if k == "patrocinios incautado" else m.outlaw.page_depot)
		if k.begins_with("aceleración") or k.begins_with("banco"):
			var id: String = {"banco eléctrico": "kessin_e1"}.get(k, "kessin_340c")
			var u := Career.buy(id, 4)
			Career.select(u)
			var car := Career.car(u)
			if k in ["aceleración", "banco preparado"]:
				for q in [["nitro", 2], ["ecu", 1], ["engine", 2]]: Career.set_upgrade(u, q[0], q[1])
				Drag.set_map(u, "a", 2)
				car.nos = 0.4
				car.drag = {"2": [8.412, 141.2], "4": [12.934, 176.9]}
				var r := DynoGraph.pull(Career.spec_of(car))
				r.merge({"et": 12.71, "kmh": 178.0})
				DynoGraph.last[u] = [r, r.merged({"p": r.p.map(func(x: float) -> float: return x * 0.86), "cv": r.cv * 0.86}, true)]
			if k in ["aceleración torneo", "aceleración otro coche"]:
				Drag.enter(5, u, 11)
				Drag.cup_result(true)
				if k == "aceleración otro coche": Career.select(uid)
			if k == "aceleración pobre": SaveGame.data.money = 500
			SaveGame.data.achievements = {}
			p[k] = m.drag.page_dyno.bind(u) if k.begins_with("banco") else m.drag.page_strip
		if k == "patrocinio romper": p[k] = m.sponsors._ask_break.bind(Sponsors.active()[0])
		_open(p.get(k, m.rally.page_rally)).call()


const DRILLS := ["entrenar circuito", "entrenar tramo", "entrenar sin coche", "elegir coche", "elegir coche rally"]
func _drill(k: String) -> Callable:
	return func() -> void:
		var P: PracticePages = m.practice
		P.o = {"pick": "", "stage": "", "rivals": 3, "level": 1, "weather": 0, "hour": 12.0, "speed": 0.0, "tyre": ""}
		P.place = 1 if k in ["entrenar tramo", "elegir coche rally"] else 0
		P.track = "umbria"
		P.back_way = false
		Net.pick = "" if k != "elegir coche" else "tarvos_vento"
		m.dealer.flt = DealerPages.NO_FILTER.duplicate()
		if k.begins_with("elegir"): m.dealer.flt.cv = 300      # con los filtros la lista es corta y se puede pulsar entera
		if k == "entrenar sin coche": SaveGame.data.garage = []
		m.stack = [m.page_home, P.page_practice]
		if k.begins_with("elegir"): m.stack.append(P.pick_page(func() -> String: return P.o.pick, func(id: String) -> void: P.o.pick = id, P.place == 1))
		m._rebuild()


const TEAMS := ["equipo sin nube", "equipo buscando", "equipo ninguno", "equipo dentro", "equipo jefe", "equipo tramo", "equipo fundar", "equipo sin dinero", "equipo editar", "equipo dejar", "equipo dejar último", "equipo sacar"]
## Equipo de mentira, sin servidor, para ver y accionar sus páginas
func _crew(k: String) -> Callable:
	return func() -> void:
		Net.leave()
		Cloud.url = "http://127.0.0.1:9"
		Cloud.key = "" if k == "equipo sin nube" else "ABCDEFGHJKMNPQRS"
		Cloud.state = Cloud.IDLE if Cloud.key != "" else Cloud.OFF
		SaveGame.data.money = 200000 if k == "equipo sin dinero" else 2500000
		SaveGame.data.team = {}
		Team._key = Cloud.key
		Team.busy = false
		Team.seen = Time.get_ticks_msec() / 1000.0
		Team.note = "No se ha podido llegar a la nube. Comprueba la conexión."
		Team.live = {}
		if k in ["equipo sin nube", "equipo buscando"]: return _rally_tab()
		var w := {"n": 2800, "fin": int(Time.get_unix_time_from_system()) + 260000, "coche": "moravik_130", "tramos": [{"id": "saltos", "clima": 0, "hora": 9}, {"id": "cala_r", "clima": 2, "hora": 17}, {"id": "lobo", "clima": 3, "hora": 12}],
			"tabla": [{"puesto": 1, "nombre": "Los del Puerto", "c1": 14, "c2": 0, "tramos": 3, "ms": 561230, "tuyo": false}, {"puesto": 2, "nombre": "Escudería Ámbar", "c1": 6, "c2": 1, "tramos": 3, "ms": 571894, "tuyo": true}, {"puesto": 3, "nombre": "Trasera Suelta", "c1": 10, "c2": 8, "tramos": 1, "ms": 181002, "tuyo": false}],
			"total": 3, "tiempos": [{"tramo": 0, "hueco": 1, "ms": 181230, "p1": 60000, "p2": 120000}, {"tramo": 0, "hueco": 0, "ms": 184230, "p1": 61000, "p2": 121000}, {"tramo": 1, "hueco": 0, "ms": 190664, "p1": 62000, "p2": 125000}, {"tramo": 2, "hueco": 2, "ms": 200000, "p1": 66000, "p2": 130000}]}
		var t: Variant = {"codigo": "AVRJHXZB", "nombre": "Escudería Ámbar", "c1": 6, "c2": 1, "caja": 460000, "mejoras": {"service": 1, "entry": 0, "parts": 3}, "jefe": k != "equipo dentro", "yo": 1 if k == "equipo dentro" else 0, "anterior": {"n": 2799, "puesto": 2, "total": 7, "premio": 160000},
			"pilotos": [{"hueco": 0, "apodo": "Marta", "desde": 1, "aportado": 1250000, "jefe": true}, {"hueco": 1, "apodo": "Iker", "desde": 1, "aportado": 200000, "jefe": false}, {"hueco": 2, "apodo": "ElRápido99", "desde": 1, "aportado": 0, "jefe": false}]}
		if k == "equipo dejar último": t.pilotos.resize(1)
		if k in ["equipo ninguno", "equipo fundar", "equipo sin dinero"]: t = null
		Team._take({"equipo": t, "semana": w})
		_rally_tab()
		if k == "equipo tramo": m.go(m.team.page_week.bind(0))
		if k in ["equipo fundar", "equipo sin dinero"]: m.go(m.team.page_found)
		if k == "equipo editar": m.team._edit()
		if k.begins_with("equipo dejar"): m.go(m.team.page_leave)
		if k == "equipo sacar": m.go(m.team.page_kick.bind(1, "Iker"))


func _rally_tab() -> void:
	m.team._dirty = false
	m.rally.tab = 2
	m.stack = [m.page_home, m.rally.page_rally]
	m._rebuild()


func _keep() -> String:
	var d: Dictionary = SaveGame.data
	var st: Dictionary = d.stats.duplicate()
	st.erase("time")
	return JSON.stringify([d.money, d.xp, st, d.garage, d.records.keys(), d.challenges])


## Entrenamiento en solitario: coche prestado, compañía en pista, vueltas, taller gratis y nada en la cuenta
func _drill_flow() -> void:
	_seed()
	m.stack = [m.page_home]
	m._rebuild()
	m.dealer.flt = DealerPages.NO_FILTER.duplicate()
	var was := _keep()
	await _click("Entrenamiento")
	await _click("Cambiar de coche")
	_ok("se puede elegir un coche que no es mío", not Career.owns("tarvos_vento") and await _row("Tarvos Vento V10") and await _click("Usar este coche") and m.practice.o.pick == "tarvos_vento" and _has("Prestado"))
	m.pick_circuit("desierto")
	m.practice.o.rivals = 3
	m._rebuild()
	await _click("Salir a entrenar")
	await _wait_game()
	var ses: RaceSession = m.game.session
	var car: Car = m.game.player
	_ok("en pista con otros tres, repartidos", car.spec.id == "tarvos_vento" and ses.cars.size() == 4 and ses.cars.all(func(c: Car) -> bool: return c == car or c.global_position.distance_to(car.global_position) > 200.0) and ses.state == RaceSession.State.RUNNING)
	ses._give_ai(car, 0.9, 0.3, 1.0, 3)
	await _run(110.0)
	_ok("vueltas en la tabla: %s" % [ses.board().map(func(q: Array) -> String: return "%s %s" % [q[0], q[1]])], ses.timers[car].best > 0.0 and ses.board().size() >= 3)
	_ok("con fantasma de mi mejor vuelta", ses.ghost_ref.size() > 700)
	car.damage.engine = 0.5
	car.wheels[0].wear = 0.6
	m.pause()
	await get_tree().process_frame
	_ok("arreglo gratis", await _click("Coche nuevo") and car.damage.engine == 0.0 and car.wheels[0].wear == 0.0)
	_ok("vuelta a la ficha", await _click("Cambiar de coche o de sitio") and m.game == null and m.stack[-1].get_method() == "page_practice")
	_ok("nada ha cambiado en la partida", _keep() == was)
	m.practice.o.pick = ""
	m.practice.place = 1
	m.practice.track = "cala"
	m._rebuild()
	await _click("Salir a entrenar")
	await _wait_game()
	var rs := m.game.session as RallySession
	_ok("tramo con el coche de la escuela: %s" % m.game.player.spec.compound, rs != null and m.game.player.spec.id == Rally.SCHOOL and m.game.player.spec.compound == "Rally asfalto")
	await _near_end(110.0)
	_ok("llega y no se apunta", await _results_up("page_results") and _has("Entrenando no se apuntan"))
	_ok("sale a la ficha", await _click("Salir") and m.game == null and m.stack[-1].get_method() == "page_practice")
	_ok("y sigue sin cambiar nada", _keep() == was)
	print("RESULTADO ENTRENO: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Autoescuela de principio a fin: ficha, lección, nota, siguiente, demostración y vuelta al menú. Con «fotos=», las guarda
func _school_flow(a: PackedStringArray) -> void:
	_seed()
	if _pics != "":
		_dark = true
		RenderingServer.render_loop_enabled = false
	if "tactil" in a: Settings.data.touch_force = true
	SaveGame.data.licences = ["D", "C"]
	m.stack = [m.page_home]
	m._rebuild()
	var ids: Array = a[a.find("escuela") + 1].split(",") if a.size() > a.find("escuela") + 1 and a[a.find("escuela") + 1].begins_with("e_") else ["e_pedales"]
	_ok("se entra desde el inicio", await _click("Autoescuela") and _top() == "page_school")
	await get_tree().process_frame
	var sc := m.layer.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	print("  foco: ", get_viewport().gui_get_focus_owner(), " desplazado ", sc.scroll_vertical)
	_ok("la lista se abre por el principio", sc.scroll_vertical == 0)
	var id: String = ids[0]
	_ok("cada lección abre su ficha", await _click_tile(School.by_id(id).name) and _top() == "page_lesson" and _has("QUÉ PUNTÚA"))
	await _click("Empezar")
	await _wait_game()
	var g: Game = m.game
	var le := g.skill as Lesson
	_ok("coche prestado, instructora hablando y cuenta atrás", le != null and g.player.spec.id == le.def.car and le.state == Skill.READY and le.said != "")
	if _pics != "": await _snap(_pics, "esc_%s_0" % id, 60)
	var money: int = SaveGame.data.money
	le.pilot = le._teacher
	await _lesson_run(le, id)
	_ok("al acabar sale la nota con sus partes", _top() == "page_result" and _has(School.GRADES[3]) and _has("Frenar con suavidad" if id == "e_pedales" else String(le.parts[0][0])))
	_ok("y el premio", SaveGame.data.money - money == 1700 if id == "e_pedales" else SaveGame.data.money > money)
	if _pics != "": await _snap(_pics, "esc_%s_nota" % id, 6)
	_ok("«Otra vez» no vuelve a cargar", await _click("Otra vez") and m.game == g and le.state == Skill.READY and not le.pilot.is_valid() and m.stack.is_empty())
	m.pause()
	await get_tree().process_frame
	_ok("la pausa tiene «Volver a empezar»", await _click("Volver a empezar") and m.game == g and not get_tree().paused)
	m.pause()
	await get_tree().process_frame
	_ok("y al salir se vuelve a la ficha de la lección", await _click("Salir al menú") and m.game == null and _top() == "page_lesson" and _has("Tu mejor nota"))
	await _click("Ver cómo lo hace la instructora")
	await _wait_game()
	le = m.game.skill as Lesson
	_ok("la demostración empieza sola", le.demo and le.pilot.is_valid())
	m.game._on_reset()
	_ok("y se le puede quitar el volante", not le.demo and not le.pilot.is_valid())
	le._finish(false, "Prueba")
	_ok("si no vale, ofrece ver cómo se hace", await _results_up("page_result") and _has("No vale") and _button("Ver cómo se hace"))
	await _click("Salir")
	_ok("de vuelta a la lista, con lo aprobado apuntado", _top() == "page_school" and _has("Has aprobado 1 de 12") if id == "e_pedales" else _top() == "page_school")
	for x: String in ids.slice(1):
		m.play(School.config(x))
		await get_tree().process_frame
		await _wait_game()
		le = m.game.skill as Lesson
		if _pics != "": await _snap(_pics, "esc_%s_0" % x, 40)
		le.pilot = le._teacher
		await _lesson_run(le, x)
		if _pics != "": await _snap(_pics, "esc_%s_nota" % x, 6)
	print("RESULTADO ESCUELA: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _button(t: String) -> bool:
	return _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text.begins_with(t))


## Pulsa la tarjeta que lleva ese título dentro
func _click_tile(t: String) -> bool:
	for l: Label in m.layer.find_children("*", "Label", true, false):
		if l.text != t and l.text != _say(t): continue
		var p: Node = l
		while p and not p is Button: p = p.get_parent()
		if p == null: continue
		(p as Button).pressed.emit()
		await get_tree().process_frame
		return true
	return false


func _lesson_run(le: Lesson, id: String) -> void:
	var at := {"e_pedales": [70.0, 335.0], "e_marcha": [-9.0, -23.0], "e_umbral": [70.0, 130.0], "e_trazada": [85.0, 700.0], "e_cambio": [150.0, 660.0], "e_lanzada": [6.0], "e_salida": [430.0], "e_trompo": [100.0, 141.0], "e_mojado": [140.0], "e_rebufo": [700.0], "e_derrape": [105.0, 330.0], "e_examen": [420.0]}
	var l: Array = at.get(id, [100.0]).duplicate()
	for i in 60 * 300:
		await get_tree().process_frame
		if _pics != "" and l.size() and le.state == Skill.RUN and (le.gone >= l[0] if l[0] > 0.0 else le.gone <= l[0]):
			await _snap(_pics, "esc_%s_%d" % [id, int(absf(l.pop_front()))], 1)
		if _top() == "page_result": break


## Sala de mentira, sin conexión, para ver y accionar sus páginas
func _room(kind: String) -> Callable:
	return func() -> void:
		Net.leave()
		Settings.data.net_name = "Marta"
		Net.open.stop()
		Net.open.on = false
		Net.open.why = ""
		Net.open.busy = false
		Net.open.bad = "No se ha podido llegar a la nube. Comprueba la conexión." if kind == "salas sin red" else ""
		Net.open.at = 1.0
		Net.open.rooms = [] if kind != "salas lista" else OpenRooms.clean([
			{"codigo": "ABCDE", "quien": "00000000000000ab", "nombre": "Lucía R.", "modo": 1, "trazado": "kurohane", "vueltas": 5, "clima": 2, "hora": 12, "coche": "hoshiro_kanna", "n": 4, "jugando": false},
			{"codigo": "BCDEF", "quien": "00000000000000ac", "nombre": "Iker", "modo": 0, "trazado": "valdoria", "vueltas": 1, "clima": 0, "hora": 12, "coche": "", "n": 7, "jugando": false},
			{"codigo": "CDEFG", "quien": "00000000000000ad", "nombre": "ElRápido99", "modo": 3, "trazado": "lago_r", "vueltas": 1, "clima": 4, "hora": 12, "coche": "", "n": 2, "jugando": true}])
		Settings.data.open_ok = kind != "salas aviso"
		if kind.begins_with("salas "):
			if kind == "salas buscando":
				Net.open.quick = 1
				Net.open.told = "Entrando en la sala de ElRápido99…"
			if kind == "salas aviso": _open(m.net.page_open_ok.bind(m.go.bind(m.net.page_open))).call()
			else: _open(m.net.page_net if kind == "salas buscando" else m.net.page_open).call()
			return
		if kind == "red" or kind == "conectando":
			if kind == "conectando":
				Net.phase = Net.Phase.CONNECTING
				Net.note = "Nadie contesta en la sala K7PQM. ¿Está bien el código? Sigo intentándolo…"
			_open(m.net.page_net).call()
			return
		var guest := kind in ["salainvitado"]
		Net.me = 2 if guest else 1
		Net.code = "K7PQM"
		Net.phase = Net.Phase.LOBBY
		for i in 4:
			var id := i + 1
			Net.players[id] = Net._clean({"name": ["Marta", "Iker", "Lucía R.", "ElRápido99"][i], "car": ["hoshiro_sori", "kessin_540", "tarvos_vento", "dunmore_talon"][i], "look": Look.of({"paint": i * 4}), "ix": [330, 560, 610, 540][i]}, id)
			Net.players[id].slot = i
			Net.players[id].ping = i * 23
		Net.room.mode = {"salapaseo": 0, "salaenmarcha": 0, "salaentreno": 2, "salaentrenando": 2, "salatramo": 3}.get(kind, 1)
		Net.room.stage = "lago_r"
		if kind == "salaenmarcha":
			Net.cfg = Net._clean_cfg({"play": 0, "mode": 0, "seed": 7, "order": [1, 2, 3], "people": Net.players, "t0": Net.now()})
			Net.running = true
			Net.players[2].game = 7
		if kind == "salaentrenando":
			Net.cfg = Net._clean_cfg({"play": 2, "mode": 2, "seed": 7, "order": [1, 2, 3], "people": Net.players, "t0": Net.now()})
			Net.running = true
			Net.players[2].game = 7
		if kind == "salapublica":
			Net.room.open = true
			Net.room.auto = Net.now() + 31.0
			Net.open.on = true
			Net.open._t = 1e6
			Net.open._last = str(Net.open._card())
		m.stack = [m.page_home, m.net.page_net, m.net.page_room]
		m._rebuild()


func _press_all() -> void:
	await _page("inicio", func() -> void:
		m.stack = [m.page_home]
		m._rebuild())
	await _page("carrera", _open(m.page_setup.bind(RaceSession.Mode.RACE)))
	await _page("contrarreloj", _open(m.page_setup.bind(RaceSession.Mode.TIME_TRIAL)))
	await _page("circuitos", _open(m.circuits.page))
	await _page("mundo abierto", _open(m.roam.page_setup))
	await _page("personaje", _open(m.avatar.page))
	await _page("autoescuela", _open(m.school.page_school))
	for k in ["e_pedales", "e_cambio", "e_examen"]: await _page("lección " + k.substr(2), _open(m.school.page_lesson.bind(k)))
	await _page("multijugador", _room("red"))
	for k in ["salas aviso", "salas lista", "salas vacías", "salas sin red", "salas buscando", "salapublica"]: await _page(k, _room(k))
	for k in ["conectando", "sala", "salapaseo", "salainvitado", "salaenmarcha", "salatramo", "salaentreno", "salaentrenando"]: await _page(k, _room(k))
	Net.leave()
	await _page("concesionario", _open(m.dealer.page_dealer))
	await _page("filtros", _open(m.dealer.page_filters))
	await _page("ficha", _open(m.dealer.page_car.bind("kessin_540")))
	await _page("comparador", _open(m.dealer.page_compare))
	await _page("compra", _open(m.dealer.page_buy.bind("hoshiro_kanna")))
	await _page("compra imposible", _open(m.dealer.page_buy.bind("kessin_k90_gt3")))
	await _page("garaje", _open(m.garage.page_garage))
	for t in GaragePages.TABS.size():
		await _page("taller %d" % t, func() -> void:
			m.garage.tab = t
			_open(m.garage.page_workshop.bind(1)).call())
	for k in SWAPS: await _page(k, _swap(k))
	seed_setup = -1
	await _page("taller de serie", func() -> void:
		m.garage.tab = 4
		_open(m.garage.page_workshop.bind(1)).call())
	seed_setup = 0
	for t in 5:
		await _page("personalizar %d" % t, func() -> void:
			m.custom.uid = 1
			m.custom.tab = t
			m.custom.draft = Look.of({"paint": 3, "hsv": [0.6, 0.8, 0.5], "finish": 1, "pattern": 1, "c2": 1, "c3": 4, "number": 27, "wing": 3})
			_open(m.custom.page.bind(1)).call())
	for k in ["vinilos vacío", "vinilos, izquierda", "vinilos, derecha", "vinilos, arriba", "vinilos, frente", "vinilos, forma", "vinilos, letras", "vinilos, fundido", "vinilos, reflejo", "vinilos, girando", "vinilos, lleno",
		"formas 0", "formas 2", "formas 4", "texto", "texto escrito", "diseños vacío", "diseños"]: await _page(k, _vinyl(k))
	await _page("venta", _open(m.garage.page_sell.bind(1)))
	for t in 5:
		await _page("progreso %d" % t, func() -> void:
			m.career.tab = t
			_open(m.career.page_progress).call())
	for t in CupPages.TABS.size():
		await _page("competiciones %d" % t, func() -> void:
			m.cups.tab = t
			_open(m.cups.page_cups).call())
	for q in _cup_pages(): await _page(q[0], q[1])
	for k in SCENES: await _page(k, _scene(k))
	for k in DRILLS: await _page(k, _drill(k))
	Net.pick = ""
	for k in TEAMS: await _page(k, _crew(k))
	_crew("equipo sin nube").call()
	Net.leave()
	await _page("partida nueva", _open(m.page_new_game))
	for t in 5: await _page("ajustes %d" % t, _open(m.page_settings, t))
	await _page("editor táctil", _open(m.page_touch_editor))
	await _page("ediciones", _open(m.page_editions))
	await _page("guardar y cargar", _open(m.saves.page_saves))
	await _page("reasignar", _open(m.controls.page_binds))
	await _page("probar mando", _open(m.controls.page_test))
	await _page("nube, pregunta", _open(m.saves.page_ask))
	await _page("nube, enlace", _open(m.saves.page_link))
	for k in ONLINE: await _page(k, _online(k))
	_seed()
	await _page("créditos", _open(m.page_credits))
	await _page("repeticiones", func() -> void:
		for q in ReplayStore.list(): ReplayStore.erase(q[0])
		var t := Tape.new()
		t.chunks = [{"t": 0.0, "ids": PackedInt32Array(), "d": PackedByteArray(), "x": PackedByteArray(), "xi": PackedInt32Array(), "sky": []}]
		for k in 3: ReplayStore.save(t, {"title": "Circuito de Valdoria", "car": "Kessin 340 C", "pos": k, "of": 8})
		m.replays._ask = ReplayStore.list()[1][0]
		_open(m.replays.page_list).call())
	print("Total: %d acciones, %d sin efecto" % [n, fails])
	print("RESULTADO MENÚS: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Google, la tabla mundial, el mercado y los retos de la semana, con lo que contestaría el servicio
const ONLINE := ["google preguntar", "google nube", "google unida", "google esperando", "google otra", "google trabajando", "google fallo", "google separar", "mundial llena", "mundial vacía", "mundial error", "mundial clase", "mundial puestos", "mundial participar", "mundial sin nube", "mundial salir", "mercado lleno", "mercado vacío", "mercado error", "mercado ficha", "mercado mi ficha", "mercado sin nube", "mercado míos", "mercado sin míos", "mercado anuncio", "mercado poner", "retos lista", "retos hechos", "retos radar", "retos zona", "retos ruta", "retos carrera", "retos encargos"]
func _online(k: String) -> Callable:
	return func() -> void:
		var now := Time.get_ticks_msec() / 1000.0
		Cloud.google = "prueba.apps.googleusercontent.com"
		Cloud.key = "" if k.ends_with("sin nube") or k in ["google preguntar", "google nube"] else "ABCDEFGHJKLMNPQR"
		Cloud.state = Cloud.IDLE if Cloud.key != "" else Cloud.OFF
		Cloud.linked = k == "google unida"
		if m.saves.goo == null:
			m.saves.goo = GoogleLogin.new()
			m.saves.goo.changed.connect(func() -> void: m.saves._goo_dirty = true)
			m.add_child(m.saves.goo)
		var g: GoogleLogin = m.saves.goo
		g.state = GoogleLogin.OFF
		var t: WorldPages = m.times
		t.track = "valdoria"
		t.wet = false
		t.cls = ""
		t._why = ""
		t._wait = ""
		t._asking = ""
		t._alias = ""
		t._mine = {}
		t._got = {}
		var q: MarketPages = m.market
		q.cls = ""
		q.cheap = false
		q._why = ""
		q._wait = ""
		q._asking = ""
		q._alias = ""
		q._sel = 0
		q._price = 0
		q._cars = {}
		q._list = []
		q._got = "|false"
		q._at = now
		Market.mine = []
		Market.seen = now
		Market._key = Cloud.key
		match k.get_slice(" ", 0):
			"google":
				g.start()
				g.state = {"google esperando": GoogleLogin.WAITING, "google otra": GoogleLogin.OTHER, "google trabajando": GoogleLogin.BUSY, "google fallo": GoogleLogin.FAILED}.get(k, GoogleLogin.OFF)
				g.note = {"google trabajando": "Entrando…", "google fallo": "Ha pasado demasiado tiempo. Vuelve a empezar."}.get(k, "")
				_open({"google preguntar": m.saves.page_ask, "google nube": m.saves.page_cloud, "google unida": m.saves.page_cloud, "google separar": m.saves.page_google_off}.get(k, m.saves.page_google)).call()
			"mundial":
				if not k in ["mundial participar", "mundial sin nube"]: SaveGame.data.board = {"on": true, "alias": "Vera", "best": {}, "pend": []}
				var l := []
				var ids := VehicleSpec.list_ids()
				for i in 20: l.append({"n": 40 + i, "puesto": i + 1, "apodo": ["Marta", "ElRayo", "Piloto de Fondo", "Ñu", "Kike 77"][i % 5], "coche": ids[(i * 37) % ids.size()], "clase": "RSABCD"[i / 4], "ms": 92000 + i * 713, "fecha": 1798000000, "fantasma": i != 3, "tuyo": i == 6 and k == "mundial clase"})
				var full := {"lista": l, "total": 214, "yo": {"n": 90, "puesto": 57, "apodo": "Vera", "coche": "solenne_pico", "clase": "D", "ms": 131204, "fecha": 1798000000, "fantasma": true, "tuyo": true}}
				if k == "mundial clase":
					t.cls = "B"
					t.track = "monteclaro" if "monteclaro" in WorldTimes.tracks().map(func(x: Array) -> String: return x[0]) else WorldTimes.tracks()[2][0]
				for x in WorldTimes.tracks(): for y in [""] + WorldTimes.classes(x[0]): for z in [false, true]:
					if k != "mundial error" or y == "": t._got[WorldTimes.board(x[0], z, y)] = {"t": now, "code": 200, "why": "Sin conexión con la nube" if k == "mundial error" else "", "body": {"lista": [], "total": 0} if k == "mundial vacía" else full}
				if k == "mundial puestos":
					t._mine = {"why": "", "list": [], "hid": k.ends_with("1")}
					for i in 7: t._mine.list.append({"pista": WorldTimes.tracks()[i * 3][0], "clase": WorldTimes.classes(WorldTimes.tracks()[i * 3][0])[i % 4], "agua": i % 2, "puesto": 1 + i * 13, "total": 214, "ms": 92000 + i * 2713})
				_open({"mundial puestos": t.page_me, "mundial participar": t.page_me, "mundial sin nube": t.page_me, "mundial salir": t.page_leave}.get(k, t.page_table)).call()
			"mercado":
				var ads := []
				for i in 20:
					var c := Career.new_car(["hoshiro_kanna", "kessin_340c", "tarvos_rondo", "norrland_fjell", "solenne_pico"][i % 5], i)
					c.km = i * 1733.0
					if i % 3 == 0: c.dmg.engine = 0.2
					if i % 4 == 1: c.up = {"turbo": 1, "brakes": 2}
					ads.append({"n": 70 + i, "precio": 4300 + i * 7100, "apodo": ["Marta", "ElRayo", "Piloto de Fondo"][i % 3], "tuyo": i == 2, "coche": Market.parcel(c), "estado": 0, "hasta": int(Time.get_unix_time_from_system()) + (i - 1) * 86400 + 3000})
				if k == "mercado lleno":
					q._list = ads
					q._total = 53
				if k == "mercado error": q._why = "Sin conexión con la nube"
				if k in ["mercado míos", "mercado anuncio"]:
					Market.mine = ads.slice(0, 4)
					Market.mine[3].estado = 1
					SaveGame.data.market = {"alias": "Vera", "pend": [{"que": "cobrar", "n": 73, "name": "Norrland Fjell", "op": "a"}], "ads": 4, "kept": {}}
				if k == "mercado poner": q._sel = 1
				_open({"mercado ficha": q.page_ad.bind(ads[1]), "mercado mi ficha": q.page_ad.bind(ads[2]), "mercado sin nube": q.page_mine, "mercado míos": q.page_mine, "mercado sin míos": q.page_mine, "mercado anuncio": q.page_own.bind(ads[1]), "mercado poner": q.page_put}.get(k, q.page_market)).call()
			"retos":
				SaveGame.data.weekly = Weekly.state()
				if k == "retos hechos": SaveGame.data.weekly = {"w": Season.week(), "have": Weekly.events().map(func(e: Dictionary) -> float: return float(e.n)), "four": true, "six": true}
				else: SaveGame.data.weekly.have[2] = 1.0
				var ix: int = ["retos radar", "retos zona", "retos derrape", "retos ruta", "retos carrera", "retos encargos"].find(k)
				_open(m.seasons.page_event.bind(ix) if ix >= 0 else m.seasons.page_week).call()
				if k.begins_with("retos premio"): m.show3d.show_car(Weekly.prize(Season.week() + int(k.right(1))), Weekly.prize_look(Season.week() + int(k.right(1))))


## Los retos de la semana con la partida en marcha: del menú a la carretera, la lista, la ficha, guiarse y viajar
func _week_flow(dir: String) -> void:
	SaveGame.new_game()
	SaveGame.data.money = 400000
	Settings.data.quality = 0
	Settings.data.free_police = 0
	Settings.data.free_traffic = 0
	var e: Dictionary = Weekly.events()[0]
	Career.buy("hoshiro_kanna", 5)
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Mundo abierto")
	_layout("mundo abierto")
	_ok("la salida al mundo abre los retos", await _click(SeasonPages.label()) and _top() == "page_week")
	_layout("retos de la semana")
	_ok("se pulsa el primero", await _row(e.name) and _top() == "page_event")
	_layout("reto, sin coche")
	var good := Weekly.fits(e.need, Career.spec_of(Career.current()))
	if not good:
		_ok("sin un coche que valga no deja salir, y dice cuál comprar", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Ver ese coche"))
		var id := SeasonPages.cheapest(e.need)
		await _click("Ver ese coche")
		_ok("lleva al %s" % id, _top() == "page_car")
		m.back()
		Career.buy(id, 3)
		m._rebuild()
		await get_tree().process_frame
		await _row(VehicleSpec.peek(id).display_name())
		_ok("se elige el coche en la propia ficha", Weekly.fits(e.need, Career.spec_of(Career.current())))
	Settings.data.free_season = 3
	_ok("«Ir allí» arranca", await _click("Ir allí"))
	while m.game == null or not m.game.ready_to_run: await get_tree().process_frame
	var g: Roam = m.game
	for i in 40: await get_tree().process_frame
	var at: Array = m.seasons.spot(e)
	var flat := g.player.global_position - (at[1] as Transform3D).origin
	_ok("sale en la estación de la semana, a %d m del radar y sobre la carretera" % roundi(g.player.global_position.distance_to(at[0])), int(g.cfg.season) == Season.of_week(Season.week()) and Vector2(flat.x, flat.z).length() < 6.0 and g.player.on_track_wheels == 4)
	_ok("los retos cuentan", Weekly.live == Season.of_week(Season.week()))
	m.pause()
	_ok("en la pausa también están", await _click("Retos de la semana") and _top() == "page_week")
	_layout("retos, en la partida")
	if dir != "": await _snap(dir, "ui_retos_dentro", 4)
	for i in Weekly.COUNT:
		var ev: Dictionary = Weekly.events()[i]
		var sp: Array = m.seasons.spot(ev)
		_ok("ficha de «%s»%s" % [ev.name, "" if sp.is_empty() else ", con su sitio en el mapa"], await _row(ev.name) and _top() == "page_event" and sp.is_empty() == (ev.kind in ["job", "km", "meet"]))
		_layout("reto %d, en la partida" % i)
		if dir != "" and i == 0: await _snap(dir, "ui_reto_dentro", 4)
		if sp.size():
			var near: Array = g.net.locate((sp[1] as Transform3D).origin, 60.0)
			if ev.kind != "drift": _ok("   se viaja a la calzada", not near.is_empty() and near[3] < near[0].hw + 0.5)
		if i in [2, 3]:
			await _click("Viajar")
			for k in 40: await get_tree().process_frame
			_ok("   «Viajar» lleva allí, sobre %s" % Surfaces.NAMES[g.player.wheels[0].surface], g.player.global_position.distance_to((sp[1] as Transform3D).origin) < 12.0 and m.stack.is_empty() and g.player.wheels.all(func(w: WheelState) -> bool: return w.contact and w.surface in [Surfaces.ASPHALT, Surfaces.CONCRETE]))
			m.pause()
			await _click("Retos de la semana")
			continue
		if i == 1:
			await _click("Guiarme")
			_ok("   «Guiarme» marca el camino y sigue la partida", g.dest != null and (g.dest as Vector3).distance_to(sp[0]) < 1.0 and m.stack.is_empty() and not get_tree().paused)
			m.pause()
			await _click("Retos de la semana")
			continue
		m.back()
		await get_tree().process_frame
	m.back()
	m.go(m.roam.page_map)
	for i in 3: await get_tree().process_frame
	_layout("mapa con retos")
	if dir != "": await _snap(dir, "ui_retos_mapa", 4)
	var tags: Array = m.layer.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text.begins_with("Reto semanal"))
	_ok("el mapa marca los retos (%d a la vista)" % tags.size(), tags.size() >= 1)
	print("RESULTADO SEMANA: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Fichas de competición en sus distintos estados: sin inscribir, a medias, coche no válido, préstamo y desafío ganado
func _cup_pages() -> Array:
	var half := func() -> void:
		Cups.enter("primer_volante", 1)
		Cups.round_done("primer_volante", [2, 0, 1, 3, 4, 5], 2)
		Career.select(1)
		_open(m.cups.page_cup.bind("primer_volante")).call()
	return [["copa", _open(m.cups.page_cup.bind("primer_volante"))], ["copa a medias", half], ["copa sin coche", _open(m.cups.page_cup.bind("mundial"))],
		["copa monomarca", _open(m.cups.page_cup.bind("modelo_hoshiro_sori"))], ["copa monomarca sin coche", _open(m.cups.page_cup.bind("modelo_kessin_k90s"))], ["copa por caballos", _open(m.cups.page_cup.bind("cv_cv110"))], ["resistencia", _open(m.cups.page_cup.bind("res_landas"))], ["evento del día", _open(m.cups.page_cup.bind("dia:2027-01-05"))], ["duelo", _open(m.cups.page_cup.bind("duelo_imp"))]]


## Radio y música: menús, mundo abierto, a pie, carrera, pausa, canciones que se acaban y ajustes
func _radio_flow(a: PackedStringArray) -> void:
	if _pics != "":
		_dark = true
		RenderingServer.render_loop_enabled = false
	SaveGame.new_game()
	SaveGame.data.money = 90000
	Career.buy("hoshiro_kanna", 5)
	Settings.data.quality = 0
	if "tactil" in a: Settings.data.touch_force = true
	var secs := func(t: float) -> void: for i in int(t * 60.0): await get_tree().process_frame
	var vol := func(v: Radio.Voice) -> float: return db_to_linear(v.p.volume_db) if v.on and not v.p.stream_paused else 0.0
	for s: Dictionary in Radio.stations:
		for q: Dictionary in s.songs:
			var st: AudioStream = load(Radio.LOOP % String(q.f).substr(1) if String(q.f).begins_with("@") else Radio.DIR % q.f)
			if st == null or absf(st.get_length() - float(Radio.secs[q.f])) > 0.1: _ok("«%s» existe y dura lo que dice" % q.t, false)
		for i in Radio.ids[s.id].size(): if not ResourceLoader.exists(Radio.DIR % ("id_%s_%d" % [s.id, i])): _ok("sintonía %s %d" % [s.id, i], false)
	for k in Radio.news_text: if not ResourceLoader.exists(Radio.DIR % ("n_" + k)): _ok("boletín " + k, false)
	_ok("16 canciones, 12 sintonías y %d boletines en su sitio" % Radio.news_text.size(), true)
	m.stack = [m.page_home]
	m._rebuild()
	await secs.call(3.0)
	_ok("en los menús suena el tema del juego", Radio._m.on and Radio._m.file == Radio.THEME and vol.call(Radio._m) > 0.8 and not Radio._r.on)
	Settings.setv("vol_menu", 0.0)
	_ok("y se puede quitar", AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Menus")) < -70.0)
	Settings.setv("vol_menu", 0.5)
	if "carrera" in a:
		await _radio_race(secs, vol)
		return
	await _click("Mundo abierto")
	await _click("Salir a la carretera")
	await _wait_game()
	var g := m.game as Roam
	await secs.call(2.5)
	_ok("al volante calla el menú y entra Neón 88", not Radio._m.on and Radio.at == 1 and Radio.station().name == "Neón 88" and vol.call(Radio._r) > 0.9)
	var tag := g.ui.find_children("*", "RadioTag", true, false)[0] as RadioTag
	_ok("con su rótulo en pantalla", tag != null and not Radio.now.is_empty())
	print("  suena ", Radio.now, " por ", snappedf(Radio.clock, 0.1))
	if "tactil" in a:
		_ok("el botón RADIO está", "radio" in g.touch.keys())
		g.touch._press("radio")
	else:
		var ev := InputEventAction.new()
		ev.action = "radio"
		ev.pressed = true
		Input.parse_input_event(ev)
	await secs.call(1.0)
	_ok("se cambia a Gasolina FM y se recuerda", Radio.at == 2 and int(Settings.data.radio_roam) == 2 and tag._t > 1.0)
	if _pics != "":
		tag.show_for(5.0)
		await _snap(_pics, "radio_mundo", 8)
	var was: Dictionary = Radio._st[0].duplicate(true)
	Radio.step(-1)
	_ok("Neón 88 ha seguido emitiendo mientras tanto", Radio.at == 1 and (Radio.clock >= float(was.t) and Radio._st[0].k == was.k or Radio._st[0].k != was.k))
	# acaba la canción: locución, y otra distinta
	var one: String = Radio.now.f
	Radio.clock = float(Radio.now.len) - 0.5
	await secs.call(1.0)
	_ok("al acabar habla la emisora: «%s»" % Radio.now.t, Radio.now.talk)
	if _pics != "":
		Radio._talk("n_quedada", Radio.news_text.quedada)
		await _snap(_pics, "radio_boletin", 8)
	for i in 60 * 25:
		if not Radio.now.talk: break
		await get_tree().process_frame
	_ok("y sigue con otra canción: %s" % Radio.now.t, not Radio.now.talk and Radio.now.f != one and Radio.clock < 1.0)
	# toda la rueda sin repetir dos seguidas
	var bad := 0
	var seen := {}
	for i in 24:
		var f: String = Radio.now.f
		Radio._queue.clear()
		Radio._advance(Radio._st[0])
		Radio._song()
		if Radio.now.f == f: bad += 1
		seen[Radio.now.f] = 1
	_ok("van saliendo todas sin repetir dos seguidas", bad == 0 and seen.size() == 4)
	Radio.hush(2.0)
	await secs.call(1.0)
	_ok("si alguien habla, baja (%.2f)" % vol.call(Radio._r), vol.call(Radio._r) < 0.45)
	await secs.call(3.5)
	_ok("y vuelve a subir", vol.call(Radio._r) > 0.85)
	# pausa
	m.pause()
	await secs.call(0.3)
	var c := Radio.clock
	await secs.call(0.5)
	_ok("en pausa se queda esperando", Radio._r.p.stream_paused and Radio.clock == c)
	await _click("Ajustes")
	await _click("Sonido")
	if _pics != "": await _snap(_pics, "radio_ajustes", 8)
	_ok("los ajustes tienen las dos emisoras", _has("Emisora en el mundo abierto") and _has("Emisora en las carreras"))
	Settings.setv("radio_roam", 4)
	m.stack.clear()
	m.resume()
	await secs.call(0.5)
	_ok("lo elegido ahí vale al volver", Radio.at == 4 and vol.call(Radio._r) > 0.3)
	# a pie
	g.player.linear_velocity = Vector3.ZERO
	g.foot.toggle()
	await secs.call(3.0)
	var by := AudioServer.get_bus_index("Radio")
	_ok("al bajarte se oye desde fuera del coche (%.2f)" % vol.call(Radio._r), g.foot.on and vol.call(Radio._r) < 0.6 and vol.call(Radio._r) > 0.3 and AudioServer.is_bus_effect_enabled(by, 0))
	Radio.step(1)
	_ok("de pie en la calle no se cambia de emisora", Radio.at == 4)
	g.foot.body.global_position += Vector3(40, 0, 0)
	await secs.call(1.5)
	_ok("y de lejos no se oye", vol.call(Radio._r) < 0.02)
	g.foot.home()
	await secs.call(2.0)
	_ok("al volver al coche, otra vez clara", vol.call(Radio._r) > 0.8 and not AudioServer.is_bus_effect_enabled(by, 0))
	# boletín según lo que pasa
	g.atmo.rain = 0.5
	g.atmo.snow = false
	g.atmo.night = 0.0
	Radio._said.clear()
	_ok("si llueve, el boletín puede contarlo", "lluvia" in Radio.news())
	g.atmo.rain = 0.0
	g.atmo.night = 1.0
	_ok("y de noche, otra cosa", "noche" in Radio.news() and not "lluvia" in Radio.news())
	var twice := false
	for i in 40:
		var l := Radio.news()
		if l.is_empty(): break
		var k: String = l[0]
		if k in Radio._said: twice = true
		Radio._said.append(k)
		if Radio._said.size() > 4: Radio._said.pop_front()
	_ok("sin repetirse", not twice)
	Settings.setv("radio_roam", 0)
	await secs.call(0.3)
	_ok("se puede apagar", not Radio._r.on and Radio.at == 0)
	m.quit_to_menu()
	await secs.call(3.0)
	_ok("al salir vuelve la música del menú", Radio._m.on and vol.call(Radio._m) > 0.8)
	print("RESULTADO RADIO: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _radio_race(secs: Callable, vol: Callable) -> void:
	m.play(School.config("e_pedales"))
	await _wait_game()
	await secs.call(3.0)
	_ok("en pista la radio empieza apagada", Radio.place == Radio.RACE and Radio.at == 0 and not Radio._r.on and not Radio._m.on)
	Radio.step(1)
	await secs.call(1.5)
	if _pics != "": await _snap(_pics, "radio_carrera", 8)
	_ok("se enciende con el mismo botón, y es aparte de la del mundo abierto", Radio.at == 1 and int(Settings.data.radio_race) == 1 and int(Settings.data.radio_roam) == 1)
	Settings.setv("radio_roam", 3)
	await secs.call(0.2)
	_ok("cambiar la del mundo abierto no toca la de carrera", Radio.at == 1)
	var le := m.game.skill as Lesson
	le.say("frena", 3)
	await secs.call(0.5)
	_ok("cuando habla la instructora, la música baja (%.2f)" % vol.call(Radio._r), vol.call(Radio._r) < 0.5)
	Settings.setv("radio_race", 0)
	await secs.call(0.2)
	_ok("apagada", not Radio._r.on)
	print("RESULTADO RADIO: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _wait_game() -> void:
	while m.game == null or not m.game.ready_to_run: await get_tree().process_frame


func _has(t: String) -> bool:
	return m.layer.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return _hit(t, l.text))


## ¿Está ese texto ahí, en español o en el idioma de la prueba?
func _hit(t: String, where: String) -> bool:
	return t in where or (_lang != "" and (_say(t) in where or _half(t) in _half(where)))


func _say(t: String) -> String: return _false(t) if _lang == "falsa" else Loc.t(Loc.show(t))


## Mezcla de las dos lenguas: todo a la falsa, para frases montadas con nombres propios
func _half(t: String) -> String: return _false(t) if _lang == "falsa" else t


## Campeonato por la interfaz: inscribirse, correr una ronda, cobrar, ver la clasificación, siguiente ronda, salir y abandonar
func _cup_flow() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 90000
	Career.buy("solenne_pico", 5)
	Settings.data.quality = 0
	m.stack = [m.page_home]
	m._rebuild()
	_ok("la portada ofrece las competiciones", await _click("Competiciones"))
	_ok("se abre la ficha de la copa", await _row("Copa Primer Volante") and m.stack[-1].get_method() == "page_cup")
	await _click("Inscribirme y correr")
	await _wait_game()
	var g: Game = m.game
	_ok("sale en %s con 5 rivales inscritos" % g.track.data.name, g.cars.size() == 6 and g.session.cup == "primer_volante" and g.cars.filter(func(c: Car) -> bool: return c.has_meta("who")).size() == 5)
	g.session.laps = 1
	g.session._give_ai(g.player, 1.0, 0.8, 1.0, 3)
	var before := Career.money()
	while m.stack.is_empty(): await get_tree().process_frame
	_ok("al acabar salen los resultados", m.stack[-1].get_method() == "page_results")
	_layout("resultados")
	_ok("ver premios", await _click("Ver premios"))
	_layout("premios")
	_ok("sin «Repetir la carrera»: la ronda ya cuenta", not _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text.begins_with("Repetir")))
	_ok("se cobra la carrera (%s)" % Career.fmt(Career.money() - before), Career.money() > before)
	await _click("Continuar")
	_layout("clasificación")
	var a := Cups.active("primer_volante")
	_ok("clasificación tras la ronda 1 con %d puntos míos" % int(a.pts[0]), int(a.round) == 1 and int(a.pts[0]) > 0 and _has("CLASIFICACIÓN"))
	await _click("Siguiente ronda")
	await get_tree().process_frame
	await _wait_game()
	_ok("segunda ronda en %s contra los mismos" % m.game.track.data.name, m.game.track.data.id == "kurohane" and m.game.cars.filter(func(c: Car) -> bool: return c.has_meta("who")).all(func(c: Car) -> bool: return c.driver_name == a.field[int(c.get_meta("who")) - 1].name))
	for i in 30: await get_tree().process_frame
	m.pause()
	for i in 2: await get_tree().process_frame
	await _click("Salir al menú")
	for i in 4: await get_tree().process_frame
	_ok("salir vuelve a la ficha, y la ronda sin acabar no cuenta", m.game == null and m.stack[-1].get_method() == "page_cup" and int(Cups.active("primer_volante").round) == 1)
	await _click("Abandonar")
	await _click("Abandonar la competición")
	_ok("se puede abandonar y volver a inscribirse", Cups.active("primer_volante").is_empty() and _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Inscribirme y correr"))
	print("RESULTADO COPA: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Prueba de habilidad por la interfaz: elegirla, hacerla, medalla, repetir sin recargar y volver
func _skill_flow() -> void:
	SaveGame.new_game()
	Settings.data.quality = 0
	m.cups.tab = 0
	m.stack = [m.page_home, m.cups.page_cups]
	m._rebuild()
	await _click("Pruebas")
	_ok("se puede hacer una prueba sin tener coche", Career.garage().is_empty() and await _row("Cuatrocientos metros"))
	await _wait_game()
	var g: Game = m.game
	_ok("coche prestado y cuenta atrás", g.player.spec.id == "hoshiro_sori" and g.skill.state == Skill.READY and g.cars.size() == 1)
	g.skill.pilot = func(_dt: float) -> void:
		g.player.input.throttle = 1.0
		g.player.input.steer = 0.0
	while m.stack.is_empty(): await get_tree().process_frame
	_layout("resultado de prueba")
	print("     ", m.cups._last.get("why", ""), " ", m.cups._last.value)
	_ok("medalla y premio en pantalla", Skill.medal("recta") > 0 and _has("Medalla de") and Career.money() > 25000)
	var cash := Career.money()
	await _click("Otra vez")
	_ok("repite sin volver a cargar", m.game == g and g.skill.state == Skill.READY and g.player.speed < 0.5 and m.stack.is_empty())
	while m.stack.is_empty(): await get_tree().process_frame
	_ok("la misma medalla no se paga dos veces", Career.money() == cash)
	await _click("Más pruebas")
	for i in 4: await get_tree().process_frame
	_ok("vuelve a la lista de pruebas", m.game == null and m.stack[-1].get_method() == "page_cups" and _has("Tu marca"))
	print("RESULTADO PRUEBA: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Pulsa el botón que lleva ese texto (o empieza por él) en la página abierta
func _click(t: String) -> bool:
	for c in _controls(m.layer):
		if c is Button and not c.disabled and (c.text.begins_with(t) or (_lang != "" and _half(c.text).begins_with(_half(_say(t))))):
			c.pressed.emit()
			for i in 2: await get_tree().process_frame
			return true
	print("    no hay botón «%s» entre %s" % [t, _controls(m.layer).map(func(c: Control) -> String: return c.text if c is Button else "·")])
	return false


## Pulsa la fila de una lista que contiene ese texto
func _row(t: String) -> bool:
	for c in _controls(m.layer):
		if c is Button and c.text == "" and c.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return _hit(t, l.text)):
			c.pressed.emit()
			for i in 2: await get_tree().process_frame
			return true
	return false


## Coloca el coche a pocos metros de la meta con los parciales hechos y deja que llegue
func _near_end(t: float) -> void:
	var ses := m.game.session as RallySession
	while ses.state != RaceSession.State.RUNNING: await get_tree().process_frame
	await _run(1.0)
	var lt: StageTimer = ses.timers[ses.player]
	while lt.next < ses.sd.gates.size() - 1:
		lt.splits.append(t * (lt.next + 1) / 3.0)
		lt.next += 1
	lt.time = t
	var s := ses.sd.finish - 60.0
	ses.player.place(ses.sd.frame(s, 0.0, 0.1), 15.0)
	ses.player.track_s = s
	lt.moved(s)
	ses._give_ai(ses.player, 0.6, 0.3, 1.0, 3)


func _run(sec: float) -> void:
	var t: float = m.game._secs
	while m.game and m.game._secs - t < sec: await get_tree().process_frame


func _results_up(what: String) -> bool:
	var i := 0
	while i < 60 * 400 and not (m.stack.size() and m.stack[-1].get_method() == what):
		await get_tree().process_frame
		i += 1
	return m.stack.size() > 0 and m.stack[-1].get_method() == what


## Campeonato de rally de principio a fin: licencia, jaula, inscripción, tramo corrido, asistencia, abandono, podio
func _rally_flow() -> void:
	_seed()
	SaveGame.data.money = 160000
	var uid := Career.buy("hoshiro_kanna", 4)
	m.stack = [m.page_home]
	m._rebuild()
	var cash := Career.money()
	_ok("abre el rally desde la portada", await _click("Rally") and m.stack[-1].get_method() == "page_rally")
	_ok("compra la licencia con créditos", await _click("Licencia") and Rally.licence() == 1 and Career.money() == cash - 12000)
	_ok("empieza la temporada", await _click("Empezar temporada") and await _click("Empezar") and not Rally.season().is_empty())
	_ok("ficha de inscripción", await _click("Inscribirme en el") and m.stack[-1].get_method() == "page_enter")
	_ok("sin jaula no deja", not await _enabled("Inscribirme ·") and _has("Le falta la jaula"))
	_ok("lleva al taller", await _click("Prepararlo en el taller") and m.garage.tab == 3)
	var kit := RallyKit.price(VehicleSpec.peek("hoshiro_kanna"), "kit", 1)
	cash = Career.money()
	_ok("compra la jaula", await _click(Career.fmt(kit)) and RallyKit.has_kit(Career.car(uid)) and Career.money() == cash - kit)
	for q in [["susp", 2], ["guard", 1], ["spare", 1], ["flaps", 1]]: RallyKit.fit(uid, q[0], q[1])
	Career.buy_tyres(uid, "Tierra blanda")
	m.back()
	await get_tree().process_frame
	_ok("se inscribe", await _click("Inscribirme ·") and m.stack[-1].get_method() == "page_event" and Rally.season().field.size() == 9)
	_ok("los rivales no se pasan de clase", Rally.season().field.all(func(f: Dictionary) -> bool: return Rally.group_ok(0, int(RallyKit.table()[f.id][int(f.up)]))))
	_ok("no se puede vender el inscrito", Career.cannot_sell(Career.car(uid)) != "")
	print("    coches: ", Rally.season().field.map(func(f: Dictionary) -> String: return "%s+%d" % [f.id, f.up]))
	await _click("Salir al tramo")
	await _wait_game()
	var ses := m.game.session as RallySession
	var bare := Perf.tuned("hoshiro_kanna", {})
	_ok("sale en el tramo que toca", m.game.track is Stage and m.game.cfg.stage == Rally.event().stages[0].id and ses.rivals.size() == 9 and ses.rally)
	_ok("el coche lleva lo de rally", m.game.player.spec.compound == "Tierra blanda" and absf(m.game.player.spec.mass - bare.mass) > 40.0 and m.game.player.rough and m.game.player.visual.rparts != null and ses.spares == 1)
	ses.autopilot = {"skill": 0.9}
	_ok("llega a la meta por sí mismo", await _results_up("page_results"))
	var row: Array = Rally.event().times[0]
	print("    tramo: ", row.map(func(t: float) -> String: return LapTimer.fmt(t)), " premios ", ses.reward.lines)
	_ok("apunta el tiempo y los nueve rivales", row.size() == 10 and int(Rally.event().next) == 1 and absf(float(row[0]) - float(m._results.filter(func(r: Dictionary) -> bool: return r.player)[0].time)) < 0.01)
	var worn := 0.0
	for w in m.game.player.wheels: worn = maxf(worn, w.wear)
	_ok("vuelve a la asistencia", await _click("Continuar") and m.game == null and m.stack[-1].get_method() == "page_event" and _has("ASISTENCIA"))
	_ok("las ruedas vuelven gastadas", absf(Career.wear_of(Career.car(uid), "Tierra blanda") - worn) < 0.02 and worn > 0.0)
	Career.car(uid).dmg.engine = 0.2
	m._rebuild()
	await get_tree().process_frame
	var job := Rally.service_job("engine")
	cash = Career.money()
	var left := int(Rally.event().left)
	_ok("arregla lo que da tiempo", await _click("Arreglar") and float(Career.car(uid).dmg.engine) < 0.2 and Career.money() == cash - int(job[1]) and int(Rally.event().left) == left - int(job[0]))
	_ok("el taller está cerrado para él", not Career.repair(uid) and not Career.set_upgrade(uid, "engine", 1) and not RallyKit.fit(uid, "pods", 1))
	m.go(m.garage.page_workshop.bind(uid))
	_ok("y lo dice", _has("En parque cerrado"))
	m.back()
	await get_tree().process_frame
	await _click("Salir al tramo")
	await _wait_game()
	m.pause()
	await get_tree().process_frame
	_ok("en la pausa no se puede repetir", await _enabled("Abandonar el tramo") and not await _enabled("Volver a empezar"))
	_ok("abandona", await _click("Abandonar el tramo") and await _click("Abandonar el tramo") and int(Rally.event().next) == 2 and m.stack[-1].get_method() == "page_event")
	var r2: Array = Rally.event().times[1]
	_ok("con el peor tiempo más dos minutos", absf(float(r2[0]) - float(r2.slice(1).max()) - 120.0) < 0.01)
	SaveGame.save_game()
	SaveGame.load_game()
	_ok("el rally a medias se conserva al recargar", int(Rally.event().next) == 2 and Rally.event().times.size() == 2)
	m._rebuild()
	await get_tree().process_frame
	await _click("Salir al tramo")
	await _wait_game()
	await _near_end(150.0)
	_ok("acaba el último tramo", await _results_up("page_results"))
	cash = Career.money()
	_ok("va al podio", await _click("Continuar") and m.stack[-1].get_method() == "page_podium" and _has("GENERAL DEL RALLY") and Rally.event().is_empty())
	print("    general: %dº, +%d puntos, %s" % [int(m.rally._last.rally_pos), int(m.rally._last.points), str(m.rally._last.lines)])
	var tot := 0
	for w in Rally.season().points: tot += int(Rally.season().points[w])
	_ok("reparte los puntos de un rally", tot <= 101 + 15 and tot >= 80)
	_ok("vuelve a la temporada", await _click("Continuar") and _has("CALENDARIO") and int(Rally.season().round) == 1)
	print("RESULTADO RALLY: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Tramo suelto: medalla, récord, pinchazo, rueda de repuesto y coche de la escuela
func _stage_flow() -> void:
	_seed()
	SaveGame.data.money = 160000
	var uid := Career.buy("hoshiro_kanna", 4)
	for q in [["kit", 1], ["susp", 2], ["spare", 1]]: RallyKit.fit(uid, q[0], q[1])
	Career.buy_tyres(uid, "Tierra blanda")
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Rally")
	_ok("abre un tramo suelto", await _click("Tramos sueltos") and await _row("Cortijo Viejo") and m.stack[-1].get_method() == "page_stage")
	await _click("Salir al tramo")
	await _wait_game()
	var ses := m.game.session as RallySession
	var car: Car = m.game.player
	while ses.state != RaceSession.State.RUNNING: await get_tree().process_frame
	ses._give_ai(car, 0.8, 0.3, 1.0, 3)
	await _run(14.0)
	var v0 := car.speed
	ses.puncture(0)
	ses.puncture(2)
	_ok("pincha en marcha", ses.has_flat() and v0 > 10.0)
	ses.ai.erase(car)
	var i := 0
	while car.speed > 1.0 and i < 900:
		car.input.brake = 0.6
		m.game.held = true
		await get_tree().process_frame
		i += 1
	m.game.held = false
	var pen := float(ses.penalties[car])
	var res0 := ses.resets
	PlayerInput.reset_pressed.emit()
	await get_tree().process_frame
	_ok("cambia una rueda con el repuesto", ses.changes == 1 and ses.spares == 0 and float(ses.penalties[car]) == pen + 25.0 and car.wheels.filter(func(w: WheelState) -> bool: return w.flat).size() == 1)
	PlayerInput.reset_pressed.emit()
	await get_tree().process_frame
	_ok("sin más repuestos, solo queda el rescate", ses.changes == 1 and ses.resets == res0 + 1 and ses.has_flat())
	print("    rescates %d → %d, velocidad %.1f" % [res0, ses.resets, car.speed])
	var cash := Career.money()
	await _near_end(105.0)
	_ok("llega a la meta", await _results_up("page_results"))
	print("    medalla %d, total %s, %s" % [ses.medal, LapTimer.fmt(float(m._results[0].time)), str(ses.reward)])
	print("    récords ", SaveGame.data.records.keys())
	_ok("cobra y guarda el récord", Career.money() > cash and not SaveGame.get_record("tramo_cortijo", "hoshiro_kanna", false).is_empty())
	_ok("sale a la ficha del tramo", await _click("Salir") and m.game == null and m.stack[-1].get_method() == "page_stage" and _has("Tu récord"))
	_ok("la rueda pinchada vuelve para tirar", Career.wear_of(Career.car(uid), "Tierra blanda") >= 0.99)
	cash = Career.money()
	await _click("Probar con el coche de la escuela")
	await _wait_game()
	ses = m.game.session as RallySession
	_ok("coche de la escuela preparado", m.game.player.spec.id == Rally.SCHOOL and m.game.player.spec.compound == "Tierra blanda" and not ses.official)
	await _near_end(100.0)
	await _results_up("page_results")
	_ok("no cuenta para nada", Career.money() == cash and SaveGame.get_record("tramo_cortijo", Rally.SCHOOL, false).is_empty())
	_ok("repite el tramo", await _click("Repetir el tramo"))
	await _wait_game()
	m.pause()
	await get_tree().process_frame
	_ok("y sale desde la pausa", await _click("Salir") and m.game == null and m.stack[-1].get_method() == "page_stage")
	print("RESULTADO TRAMO: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Primera sesión de un jugador nuevo, solo con botones: probar, comprar, taller y volver a cargar la partida
func _buy_flow() -> void:
	SaveGame.new_game()
	Settings.data.quality = 0
	m.stack = [m.page_home]
	m._rebuild()
	_ok("sin coche no se ofrece correr", not _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text in ["Carrera", "Contrarreloj"]))
	_ok("entra al concesionario", await _click("Elegir mi primer coche"))
	_ok("elige el Pico en la lista y sale en el expositor", await _row("Pico") and m.show3d.shown == "solenne_pico")
	await _click("Probar")
	while m.game == null or not m.game.ready_to_run: await get_tree().process_frame
	var g: Game = m.game
	_ok("la prueba arranca con el Pico, solo y sin premios", g.player.spec.id == "solenne_pico" and g.cars.size() == 1 and not g.session.official)
	g.player.input.throttle = 1.0
	g.session._give_ai(g.player, 0.9, 0.5, 1.0, 3)
	g.player.damage.engine = 0.5
	for i in 900: await get_tree().process_frame
	var v := g.player.speed
	m.quit_to_menu()
	for i in 3: await get_tree().process_frame
	_ok("se ha conducido de verdad (%.0f km/h) y no cuenta nada" % (v * 3.6), v > 15.0 and Career.garage().is_empty() and Career.money() == 25000 and float(SaveGame.data.stats.km) == 0.0)
	_ok("al salir vuelve a la ficha del coche probado", m.stack.size() == 3 and m.stack[-1].get_method() == "page_car" and m.show3d.shown == "solenne_pico")
	await _click("Comprar")
	await _click("Comprar por")
	_ok("comprado: queda en el garaje, en uso, y se cobra", Career.garage().size() == 1 and Career.current().id == "solenne_pico" and Career.money() == 15500 and m.stack[-1].get_method() == "page_garage")
	await _click("Taller")
	await _click("Ruedas")
	var cost := Career.tyre_price(VehicleSpec.load_id("solenne_pico"), "Deportivo")
	var before := Career.money()
	await _click(Career.fmt(cost))
	_ok("compra y monta neumáticos deportivos (%s)" % Career.fmt(cost), Career.current().compound == "Deportivo" and Career.money() == before - cost)
	await _click("Reglajes")
	await _click("Reglaje 1")
	for c in _controls(m.layer):
		if c is HSlider:
			c.value = 3
			break
	m.back()
	SaveGame.load_game()
	_ok("todo sigue ahí al volver a cargar la partida", Career.current().compound == "Deportivo" and int(Career.current().setup) == 0 and int(Career.current().setups[0].get("spring_f", 0)) == 3 and Career.money() == before - cost)
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Carrera")
	_ok("con licencia D se puede salir a correr", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Salir a pista"))
	SaveGame.data.money = 90000
	Career.buy("hoshiro_sori", 5)
	m._rebuild()
	_ok("con un coche de clase A sin licencia, ofrece sacarla", await _click("Sacar la licencia A") and m.stack[-1].get_method() == "page_progress")
	print("RESULTADO COMPRA: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Modo libre por la interfaz: entrar, mapa, destino, viajar, ruta, pausa, reparar y salir
func _world_flow() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 90000
	Career.buy("hoshiro_kanna", 5)
	Settings.data.quality = 0
	Settings.data.touch_force = true
	m.stack = [m.page_home]
	m._rebuild()
	_ok("la portada ofrece el mundo abierto", await _click("Mundo abierto"))
	await _click("Salir a la carretera")
	while m.game == null or not m.game.ready_to_run: await get_tree().process_frame
	var g: Roam = m.game
	for i in 30: await get_tree().process_frame
	_ok("aparece en %s con %d coches de tráfico" % [g.place, g.traffic.cars.size()], g.traffic.cars.size() >= 6 and g.player.on_track_wheels == 4)
	# tocar el minimapa abre el mapa
	var r: Rect2 = g.hud.map_rect()
	for down in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.index = 7
		tap.pressed = down
		tap.position = get_window().get_final_transform() * g.hud.get_global_transform_with_canvas() * r.get_center()
		Input.parse_input_event(tap)
		for i in 2: await get_tree().process_frame
	_ok("tocar el minimapa abre el mapa y para la partida", get_tree().paused and m.stack.size() == 2 and m.stack[-1].get_method() == "page_map")
	_layout("mapa")
	var mp: RoadMap = m.roam._map
	var z0 := mp.zoom
	m.roam._zoom(1.5, mp.size * 0.6)
	_ok("el mapa se amplía sin moverse bajo el dedo", mp.zoom > z0 and mp.to_screen(mp.to_world(mp.size * 0.6)).distance_to(mp.size * 0.6) < 0.1)
	var a0 := mp.at
	m.roam._shift(Vector2(120, 0))
	_ok("el mapa se arrastra", mp.at.x < a0.x)
	for q: String in ["travel", "radar", "zone", "drift", "route", "limit"]:
		var l: Array = Goals.list(g.net).filter(func(x: Dictionary) -> bool: return x.kind == q)
		if q != "travel": m.roam.pick(l[0], true)
		else: await _click("  " + g.net.meta.travel[2].name)
		await get_tree().process_frame
		_layout("mapa " + q)
		_ok("ficha de %s con «Guiarme»" % m.roam._sel.name, _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Guiarme"))
	m.roam.pick(Goals.list(g.net)[3], true)
	await _click("Guiarme")
	for i in 40: await get_tree().process_frame
	_ok("«Guiarme» vuelve al juego con ruta de %.1f km" % (g.gps_left / 1000.0), not get_tree().paused and g.gps.size() > 5 and g.gps_left > 50.0)
	PlayerInput.map_pressed.emit()
	for i in 3: await get_tree().process_frame
	var p0 := g.player.global_position
	await _click("  " + g.net.meta.travel[3].name)
	await _click("Viajar")
	while not g.ready_to_run: await get_tree().process_frame
	for i in 20: await get_tree().process_frame
	_ok("«Viajar» lleva a %s (%.1f km) y sigue la partida" % [g.net.meta.travel[3].name, p0.distance_to(g.player.global_position) / 1000.0], g.player.global_position.distance_to(Vector3(g.net.meta.travel[3].pos[0], g.net.meta.travel[3].pos[1], g.net.meta.travel[3].pos[2])) < 6.0 and not get_tree().paused and m._loading == null)
	PlayerInput.map_pressed.emit()
	for i in 3: await get_tree().process_frame
	m.roam.pick(Goals.list(g.net).filter(func(x: Dictionary) -> bool: return x.kind == "route")[0], true)
	await get_tree().process_frame
	await _click("Empezar")
	while not g.ready_to_run: await get_tree().process_frame
	for i in 10: await get_tree().process_frame
	_ok("la ruta empieza con cuenta atrás (%s)" % g.goals.active.get("text", ""), not g.goals.route.is_empty())
	g.player.damage.engine = 0.4
	m.pause()
	for i in 3: await get_tree().process_frame
	_layout("pausa del mundo")
	var before := Career.money()
	_ok("en pausa se puede reparar", await _click("Reparar el coche"))
	_ok("reparar cobra %s y arregla" % Career.fmt(before - Career.money()), Career.money() < before and float(g.player.damage.engine) == 0.0)
	_ok("abandonar la ruta", await _click("Abandonar la ruta") and g.goals.route.is_empty() and not get_tree().paused)
	PlayerInput.map_pressed.emit()
	for i in 3: await get_tree().process_frame
	m.roam.pick(Goals.list(g.net).filter(func(x: Dictionary) -> bool: return x.kind == "limit")[0], true)
	await get_tree().process_frame
	await _click("Empezar")
	while not g.ready_to_run: await get_tree().process_frame
	for i in 10: await get_tree().process_frame
	_ok("«Tráfico al límite» empieza en hora punta: %d coches" % g.traffic.cars.size(), g.goals.route.has("limit") and g.goals.active.kind == "limit" and g.traffic.cars.size() >= 10)
	_layout("tráfico al límite")
	m.pause()
	for i in 3: await get_tree().process_frame
	_layout("pausa del tráfico al límite")
	_ok("abandonar la prueba", await _click("Abandonar la prueba") and g.goals.route.is_empty() and g.traffic.rush.is_empty() and not get_tree().paused)
	g.player.input.throttle = 1.0
	for i in 200: await get_tree().process_frame
	var last := g.player.global_position
	m.pause()
	await get_tree().process_frame
	await _click("Salir al menú")
	for i in 5: await get_tree().process_frame
	SaveGame.load_game()
	var sp: Array = Goals.state().pos
	_ok("se guarda dónde lo dejas", m.game == null and sp.size() == 4 and Vector2(sp[0] - last.x, sp[2] - last.z).length() < 8.0)
	await _click("Mundo abierto")
	_ok("y ofrece volver ahí", _controls(m.layer).any(func(c: Control) -> bool: return c is OptionButton and c.get_item_text(0) == "Donde lo dejaste"))
	print("RESULTADO MUNDO: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Carreras de calle desde los menús: mapa, ficha, carrera entera, premio, nivel siguiente, repetir y abandonar
func _street_flow() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 90000
	Career.buy("kessin_340c", 5)
	Settings.data.quality = 0
	Settings.data.touch_force = true
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Mundo abierto")
	await _click("Salir a la carretera")
	while m.game == null or not m.game.ready_to_run: await get_tree().process_frame
	var g: Roam = m.game
	for i in 20: await get_tree().process_frame
	# entrar en el círculo rojo y parar abre la ficha
	var q: Dictionary = Goals.list(g.net).filter(func(x: Dictionary) -> bool: return x.get("id", "") == "cuarto")[0]
	m.roam_travel(Transform3D(Basis(Vector3.UP, 0.0), q.pos + Vector3(0, 0.3, 0)))
	while not g.ready_to_run: await get_tree().process_frame
	for i in 240:
		await get_tree().process_frame
		if get_tree().paused: break
	_ok("pararse en el círculo abre la ficha", get_tree().paused and m.stack.size() > 0 and m.stack[-1].get_method() == "page_race")
	_layout("ficha de carrera")
	_ok("el segundo nivel está cerrado", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.disabled and c.text == "Gana antes en Aficionados"))
	await _click("Volver")
	m.resume()
	for i in 200: await get_tree().process_frame
	_ok("no insiste mientras no salgas del círculo", not get_tree().paused)
	PlayerInput.map_pressed.emit()
	for i in 3: await get_tree().process_frame
	m.roam.pick(q, true)
	await get_tree().process_frame
	_layout("mapa race")
	await _click("Ver carrera")
	var money := Career.money()
	var hour := g.atmo.hour
	var goal0 := g.traffic.goal
	await _click("Correr")
	while not g.ready_to_run: await get_tree().process_frame
	for i in 5: await get_tree().process_frame
	var s: StreetSession = g.session
	_ok("parrilla montada: %d coches, de noche (%.1f h)" % [g.cars.size(), g.atmo.hour], g.cars.size() == 2 and g.atmo.hour > 21.0 and m._loading == null and not get_tree().paused)
	_ok("los rivales llevan las luces", g.cars.all(func(c: Car) -> bool: return c.visual.lights_on))
	PlayerInput.map_pressed.emit()
	for i in 3: await get_tree().process_frame
	_ok("en carrera no hay mapa ni viajes", not get_tree().paused)
	m.pause()
	for i in 3: await get_tree().process_frame
	_layout("pausa en carrera")
	_ok("la pausa ofrece abandonar y no el mapa", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Abandonar la carrera") and not _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Mapa"))
	await _click("Volver a empezar la carrera")
	while not g.ready_to_run: await get_tree().process_frame
	for i in 5: await get_tree().process_frame
	_ok("volver a empezar monta otra sesión", g.session != s and g.cars.size() == 2 and not get_tree().paused)
	s = g.session
	s._give_ai(g.player, 1.0, 0.6, 0.95, 3)
	s.ai[g.player].home_bias = s.road.lane_of(s.cars.find(g.player))
	s.ai[s.cars[1 - s.cars.find(g.player)]].skill = 0.2
	for i in 3600:
		await get_tree().process_frame
		if not m.stack.is_empty(): break
	_ok("la carrera acaba y salen los resultados", not m.stack.is_empty() and m.stack[-1].get_method() == "page_results")
	_layout("resultados")
	_ok("ganada en %s" % LapTimer.fmt(m._results[0].time), m._results[0].player)
	_ok("ganancias: %s" % Career.fmt(Career.money() - money), Career.money() - money > StreetSession.FIRST[0] and StreetSession.won("cuarto") == 1 and Goals.best("race", q.name) > 5.0)
	m.back()
	for i in 3: await get_tree().process_frame
	_ok("atrás no deja la carrera a medias", m.stack.size() == 1 and m.stack[0].get_method() == "page_results")
	if m.stack.is_empty() or m.stack[-1].get_method() != "page_results": print("    pila ", m.stack.map(func(c: Callable) -> String: return c.get_method()))
	await _click("Ver premios")
	_layout("premios")
	_ok("ofrece el nivel siguiente", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Correr en nivel Expertos"))
	await _click("Correr en nivel Expertos")
	while not g.ready_to_run: await get_tree().process_frame
	for i in 5: await get_tree().process_frame
	_ok("nivel Expertos en marcha", (g.session as StreetSession).level == 1)
	m.pause()
	for i in 3: await get_tree().process_frame
	await _click("Abandonar la carrera")
	for i in 5: await get_tree().process_frame
	_ok("abandonar deja la ciudad como estaba (%.1f h, antes %.1f)" % [g.atmo.hour, hour], g.session == null and g.cars.size() == 1 and absf(g.atmo.hour - hour) < 0.3 and not get_tree().paused and not g.player.frozen_controls)
	_ok("vuelve el tráfico (hasta %d coches)" % g.traffic.goal, g.traffic.goal == goal0)
	SaveGame.load_game()
	_ok("la victoria queda guardada", StreetSession.won("cuarto") == 1)
	m.pause()
	await get_tree().process_frame
	await _click("Salir al menú")
	print("RESULTADO CALLE: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Repeticiones por la interfaz. que: circuito, calle o tramo
func _replay_flow(que: String) -> void:
	SaveGame.new_game()
	SaveGame.data.money = 90000
	Career.buy("kessin_340c", 5)
	Settings.data.quality = int(Settings.data.quality) if _pics != "" else 0
	for q in ReplayStore.list(): ReplayStore.erase(q[0])
	m.stack = [m.page_home, m.replays.page_list]
	m._rebuild()
	await get_tree().process_frame
	_layout("repeticiones vacía")
	_ok("sin ninguna, la lista explica cómo se guardan", _has("Aquí se guardan"))
	var cfg: Dictionary = Game.default_config()
	if que == "calle":
		cfg = Roam.default_roam()
		cfg.traffic = 0.6
	elif que == "tramo":
		Career.buy("hoshiro_kanna", 5)
		cfg = Rally.loose_cfg("cortijo", 0, 12.0, Career.garage()[-1])
	else: cfg.merge({"track": "valdoria", "rivals": 3, "laps": 1, "weather": 0}, true)
	m.start(cfg)
	await get_tree().process_frame
	await _wait_game()
	var g: Game = m.game
	if que == "calle":
		(g as Roam).start_race("cuarto", 0)
		await _wait_game()
		var s: StreetSession = g.session
		s._give_ai(g.player, 1.0, 0.6, 0.95, 3)
		s.ai[g.player].home_bias = s.road.lane_of(s.cars.find(g.player))
	elif que == "tramo": await _near_end(120.0)
	else:
		g.session._give_ai(g.player, 0.97, 0.4, 1.0, 3)
		await _run(12.0)
		m.pause()
		for i in 3: await get_tree().process_frame
		_layout("pausa")
		var at := g.player.global_transform
		_ok("desde la pausa también se puede ver", await _click("Ver la repetición") and m.replays.up() and not get_tree().paused)
		_layout("repetición desde la pausa")
		for i in 40: await get_tree().process_frame
		await _click("Salir")
		for i in 3: await get_tree().process_frame
		_ok("y al volver sigue la pausa, con el coche en su sitio", not m.replays.up() and get_tree().paused and m.stack[-1].get_method() == "page_pause" and g.player.global_transform.is_equal_approx(at) and not g.ui.visible)
		await _click("Continuar")
		_ok("y se sigue conduciendo", not get_tree().paused and g.ui.visible and g.rig.cam.current)
	_ok("acaba la carrera", await _results_up("page_results"))
	_layout("resultados")
	if que != "tramo" and _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text.begins_with("Ver premios")):
		_ok("se puede ver antes que los premios", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Ver la repetición" and not c.disabled))
	_ok("se abre desde los resultados", await _click("Ver la repetición") and m.replays.up() and m.stack[-1].get_method() == "page")
	for i in 3: await get_tree().process_frame
	_layout("repetición")
	await _replay_controls(g)
	_ok("se guarda", await _click("Guardar") and ReplayStore.count() == 1 and _has("Guardada"))
	await _click("Salir")
	for i in 3: await get_tree().process_frame
	_ok("salir vuelve a los resultados", m.stack[-1].get_method() == "page_results" and not m.replays.up() and not g.ui.visible)
	m.leave_game([m.page_home, m.replays.page_list])
	for i in 4: await get_tree().process_frame
	_layout("repeticiones")
	var h: Dictionary = ReplayStore.list()[0][1]
	_ok("en la lista con su sitio, coche y duración: %s, %s, %.0f s, %d KB" % [h.title, h.car, float(h.secs), FileAccess.open(ReplayStore.DIR + ReplayStore.list()[0][0], FileAccess.READ).get_length() / 1024], _has(h.title) and _has(h.car))
	_ok("se abre la guardada", await _row(h.title))
	while not m.replays.up():
		await get_tree().process_frame
	g = m.game
	for i in 30: await get_tree().process_frame
	_layout("repetición guardada")
	_ok("con su coche y %d más" % (g.replay._nodes.size() - 1), g.replay.alone and g.replay._nodes.size() == g.replay.tape.actors.size() and g.replay.car_of(g.replay.who) == g.player and g.player.visible)
	_ok("ya no ofrece guardarla", not _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Guardar"))
	if que == "calle": _ok("con el decorado de la carrera", (g as Roam).props != null)
	await _replay_controls(g)
	var money := Career.money()
	await _click("Salir")
	for i in 5: await get_tree().process_frame
	_ok("salir vuelve a la lista, sin cobrar nada", m.game == null and m.stack[-1].get_method() == "page_list" and Career.money() == money and Engine.time_scale == 1.0)
	await _click("Borrar")
	_ok("borrar pide confirmación", ReplayStore.count() == 1 and await _click("¿Borrar?") and ReplayStore.count() == 0)
	print("RESULTADO REPETICION %s: %s" % [que, "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails])


func _replay_controls(g: Game) -> void:
	var r := g.replay
	var p: ReplayPage = m.replays
	r.seek(lerpf(r.a, r.b, 0.4))
	if r.rate == 0.0: r.play(true)
	var t0 := r.t
	for i in 30: await get_tree().process_frame
	_ok("se mueve (%.2f s) y la línea la sigue" % (r.t - t0), r.t > t0 + 0.4 and absf(p._line.value - r.t) < 0.1)
	await _click("Pausa")
	t0 = r.t
	for i in 10: await get_tree().process_frame
	_ok("pausa", r.t == t0 and p._play.text == "Reproducir")
	p._line.value = lerpf(r.a, r.b, 0.6)
	await get_tree().process_frame
	_ok("arrastrar la línea salta a ese momento", absf(r.t - lerpf(r.a, r.b, 0.6)) < 0.05)
	for i in ReplayCam.NAMES.size():
		p._cam.selected = i
		p._cam.item_selected.emit(i)
		for k in 2: await get_tree().process_frame
		if r.cam.mode != i or not r.cam.cam.current: _ok("cámara %s" % ReplayCam.NAMES[i], false)
	for i in ReplayPage.SPEEDS.size():
		p._speed.item_selected.emit(i)
		if r.speed != Replay.RATES[i]: _ok("velocidad", false)
	p._speed.item_selected.emit(3)
	if p._cars:
		var other := (p._cars.selected + 1) % p._cars.item_count
		p._cars.item_selected.emit(other)
		await get_tree().process_frame
		_ok("se sigue a otro coche: %s" % p._tag.text, r.who == p._ids[other])
		p._cars.item_selected.emit(p._ids.find(r._ids[g.player]) if r._ids.has(g.player) else 0)
	await _click("Reproducir")
	await _click("Rebobinar")
	t0 = r.t
	for i in 20: await get_tree().process_frame
	_ok("rebobina", r.t < t0 and p._back.text == "Adelante")
	await _click("Adelante")
	_ok("y sigue adelante", r.rate > 0.0)
	await _click("Mejores momentos")
	_ok("mejores momentos: %d" % r.reel.size(), r.reel.size() > 0 and r.rate > 0.0)
	# girar con el dedo o el ratón pasa a la cámara libre; tocar quita la barra
	r.cam.set_mode(ReplayCam.CHASE)
	for i in 3: await get_tree().process_frame
	var at := Vector2(m.size.x * 0.5, m.size.y * 0.4)
	for k in 2:
		if touch:
			for q in [[true, 0.0], [false, 0.0]] if k == 1 else [[true, 0.0], [null, 60.0], [null, 60.0], [false, 120.0]]:
				var e: InputEvent
				if q[0] == null:
					e = InputEventScreenDrag.new()
					e.relative = Vector2(q[1], 0)
				else:
					e = InputEventScreenTouch.new()
					e.pressed = q[0]
				e.position = at + Vector2(q[1], 0)
				p._input(e)
		elif k == 0:
			var e := InputEventMouseMotion.new()
			e.relative = Vector2(80, 0)
			e.button_mask = MOUSE_BUTTON_MASK_LEFT
			p._input(e)
		for i in 2: await get_tree().process_frame
		if k == 0: _ok("arrastrar gira la cámara", r.cam.mode == ReplayCam.FREE and p._bar.visible)
		elif touch: _ok("tocar quita la barra", not p._bar.visible)
	p._wake()
	r.play(true)
	r.seek(r.a)
	for i in 60 * 5: await get_tree().process_frame
	_ok("quieta, la barra se aparta sola", not p._bar.visible)
	_joy(JOY_BUTTON_Y, 2)
	for i in 4: await get_tree().process_frame
	p._wake()
	_ok("y vuelve", p._bar.visible)
	await _click("Foto")
	for i in 3: await get_tree().process_frame
	_layout("foto en repetición")
	_ok("modo foto sobre la repetición", m.photo.cam != null and m.photo.cam.current and r.on and r.rate == 0.0)
	var before := r.t
	await _click("Volver")
	for i in 3: await get_tree().process_frame
	_ok("y vuelve al mismo instante", r.on and r.t == before and r.cam.cam.current and m.photo.cam == null)


func _play() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 90000
	SaveGame.data.licences = Career.CLASSES.duplicate()
	Career.buy("hoshiro_kanna", 5)
	var m0 := Career.money()
	Settings.data.laps = 1
	Settings.data.rivals = 3
	Settings.data.quality = 0
	Settings.data.touch_force = true
	Settings.data.weather = 0
	Settings.data.touch_mode = "wheel"
	Settings.data.touch_layout = {}
	_open(m.page_setup.bind(RaceSession.Mode.RACE)).call()
	await get_tree().process_frame
	for c in _controls(m.layer):
		if c is Button and c.text == "Salir a pista": c.pressed.emit()
	while m.game == null or not m.game.ready_to_run: await get_tree().process_frame
	var g: Game = m.game
	_ok("el circuito es el elegido (%s)" % m.track_info.name, g.track.data.id == String(Settings.data.track))
	_ok("carga la carrera con 4 coches", g.cars.size() == 4)
	_ok("los mandos están bloqueados antes de la salida", g.player.frozen_controls)
	while g.session.state != RaceSession.State.RUNNING: await get_tree().process_frame
	# acelerador táctil real, con eventos de pantalla
	var tc := g.touch
	_touch(1, tc, "gas", Vector2(0, -90), true)
	for i in 180: await get_tree().process_frame
	if g.player.speed < 8.0: print('    dedos ', tc._fing, ' táctil ', PlayerInput.touch, ' gas ', g.player.input.throttle, ' marcha ', g.player.gear, ' tam ', tc.size, ' centro ', tc.center('gas'), ' visible ', tc.is_visible_in_tree(), ' pausa ', get_tree().paused, ' motor ', g.player.rpm(), ' v ', g.player.speed)
	_ok("el acelerador táctil mueve el coche (%.0f km/h)" % (g.player.speed * 3.6), g.player.speed > 8.0)
	_touch(2, tc, "wheel", Vector2(0, -150), true)
	var e := InputEventScreenDrag.new()
	e.index = 2
	e.position = get_window().get_final_transform() * tc.get_global_transform_with_canvas() * (tc.center("wheel") + Vector2(110, -100))
	Input.parse_input_event(e)
	for i in 6: await get_tree().process_frame
	_ok("el volante virtual gira a la derecha (%.2f)" % g.player.input.steer, g.player.input.steer > 0.2 and g.player.input.throttle > 0.3)
	_touch(2, tc, "wheel", Vector2.ZERO, false)
	_touch(1, tc, "gas", Vector2.ZERO, false)
	_touch(3, tc, "brake", Vector2(0, -80), true)
	var v0 := g.player.speed
	for i in 40: await get_tree().process_frame
	_ok("el freno táctil frena (%.0f → %.0f km/h)" % [v0 * 3.6, g.player.speed * 3.6], g.player.speed < v0 - 1.0)
	_touch(3, tc, "brake", Vector2.ZERO, false)
	var cm := g.rig.mode
	_touch(4, tc, "cam", Vector2.ZERO, true)
	_touch(4, tc, "cam", Vector2.ZERO, false)
	for i in 3: await get_tree().process_frame
	_ok("el botón de cámara cambia la cámara", g.rig.mode != cm)
	_touch(5, tc, "pause", Vector2.ZERO, true)
	_touch(5, tc, "pause", Vector2.ZERO, false)
	for i in 3: await get_tree().process_frame
	_ok("el botón de pausa detiene la partida", get_tree().paused and m.stack.size() == 1)
	var p0 := g.player.global_position
	for i in 20: await get_tree().process_frame
	_ok("en pausa el coche no se mueve", g.player.global_position.distance_to(p0) < 0.001)
	_ok("con el menú abierto se ocultan el HUD y los mandos", not g.hud.is_visible_in_tree() and not tc.is_visible_in_tree())
	var cb: Button = _controls(m.layer).filter(func(c: Control) -> bool: return c is Button and c.text == "Continuar")[0]
	for down in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = get_window().get_final_transform() * cb.get_global_transform_with_canvas() * (cb.size * 0.5)
		Input.parse_input_event(tap)
		for i in 2: await get_tree().process_frame
	_ok("tocar «Continuar» reanuda y vuelven el HUD y los mandos", not get_tree().paused and g.hud.is_visible_in_tree() and tc.is_visible_in_tree())
	# el jugador pasa a conducirse solo para acabar la vuelta y llegar a los resultados
	g.session._give_ai(g.player, 0.95, 0.5, 1.0, 3)
	var t := 0
	while m._results.is_empty() and t < 60 * 230:
		t += 1
		await get_tree().process_frame
	_ok("la carrera termina y aparecen los resultados", not m._results.is_empty() and m.stack.size() == 1 and not g.hud.is_visible_in_tree())
	for r in m._results: print("     %-12s %-26s %s  mejor %s  final=%s" % [r.name, r.model, LapTimer.fmt(r.time), LapTimer.fmt(r.best), r.finished])
	_ok("los rivales no llevan todos el mismo coche", m._results.any(func(r: Dictionary) -> bool: return r.model != m._results[0].model))
	var rw: Dictionary = g.session.reward
	_ok("la carrera paga %s y el saldo cuadra" % Career.fmt(int(rw.total)), int(rw.total) > 0 and Career.money() > m0 and int(SaveGame.data.stats.races) == 1)
	await _click("Ver premios")
	_ok("se abre la liquidación", m.stack[-1].get_method() == "page_rewards")
	var wear := g.player.wheels[0].wear
	_ok("todos tienen tiempo final", m._results.all(func(r: Dictionary) -> bool: return r.finished and r.time > 40.0))
	m.quit_to_menu()
	for i in 5: await get_tree().process_frame
	_ok("vuelve al menú", m.game == null and m.show3d != null)
	SaveGame.load_game()
	_ok("el coche vuelve con %.1f km y %.1f %% de desgaste" % [float(Career.current().km), Career.wear_of(Career.current(), Career.current().compound) * 100.0], float(Career.current().km) > m.track_info.length / 1200.0 and float(Career.current().sets[Career.current().compound][0]) >= snappedf(wear, 0.001) - 0.0006 and wear > 0.0003)
	_ok("la partida guardada conserva la carrera (%d)" % int(SaveGame.data.stats.races), int(SaveGame.data.stats.races) >= 1)
	print("RESULTADO PARTIDA: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _ok(t: String, v: bool) -> void:
	print("%s %s" % ["OK  " if v else "MAL ", t])
	if not v: fails += 1


func _touch(i: int, tc: TouchControls, k: String, off: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = down
	e.position = get_window().get_final_transform() * tc.get_global_transform_with_canvas() * (tc.center(k) + off)
	Input.parse_input_event(e)


## Partida en red con los demás coches movidos por la prueba
func _net_photo(dir: String, free: bool) -> void:
	_seed()
	_room("salapaseo" if free else "sala").call()
	Net.room.merge({"track": "puerto", "hour": 17.0, "start": 4}, true)
	get_viewport().disable_3d = true
	Net.start_game()
	while m.game == null or not m.game.ready_to_run: await get_tree().process_frame
	var g: Game = m.game
	Settings.data.camera = 1
	g.rig.mode = 1
	for id in g.mates.keys() + [2, 3, 4]: Net._mark(id, int(Net.cfg.seed))
	if not free: Net._launch()
	Engine.max_physics_steps_per_frame = 60
	var base := g.player.global_transform
	for f in 200:
		for id in g.mates:
			var b := RemoteCar.pack(g.player, Net.tick())
			var k := int(Net.players[id].slot)
			var xf: Transform3D = base.translated_local(Vector3(-3.4 if k % 2 else 0.4, 0, -9.0 * k)) if free else g.track.data.grid_frame(int(g.cfg.order.find(id)))
			if not free: xf.origin.y = g.player.global_position.y
			for i in 3: b.encode_float(4 + i * 4, xf.origin[i])
			g.mates[id].push(b, 0)
		await get_tree().process_frame
	get_viewport().disable_3d = false
	for w in 6:
		for id in g.mates: g.mates[id].fresh = 0.0
		await get_tree().process_frame
	await _snap(dir, "ui_redpaseo" if free else "ui_redcarrera", 3)
	m.pause()
	await _snap(dir, "ui_redpausa" if free else "ui_redpausac", 3)
	if free:
		m.go(m.roam.page_map)
		await _snap(dir, "ui_redmapa", 3)


func _dim_later() -> void:
	(func() -> void: RenderingServer.render_loop_enabled = false).call_deferred()


var _dark := false      ## sin dibujar mientras se juega: solo los últimos fotogramas antes de cada foto (necesita --fixed-fps)
func _snap(dir: String, nm: String, frames := 5) -> void:
	for i in frames - 6: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in maxi(mini(frames, 6), 4 if _dark else 0): await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if _dark: _dim_later()
	var im := get_viewport().get_texture().get_image()
	im.save_png("%s/%s.png" % [dir, nm])
	# Mitad inferior central, sin el HUD: ahí van el suelo y los coches. Casi toda negra o blanca delata un fallo de iluminación.
	var cut := im.get_region(Rect2i(im.get_width() * 3 / 10, im.get_height() * 4 / 10, im.get_width() * 4 / 10, im.get_height() * 4 / 10))
	cut.convert(Image.FORMAT_RGB8)
	cut.resize(48, 27, Image.INTERPOLATE_BILINEAR)
	var black := 0
	var white := 0
	for y in 27:
		for x in 48:
			var l := cut.get_pixel(x, y).get_luminance()
			if l < 0.012: black += 1
			if l > 0.985: white += 1
	var bad := maxi(black, white) > 48 * 27 * 7 / 10
	print("captura %s %s (negro %d %%, quemado %d %%)" % [nm, "MAL" if bad else "OK", black * 100 / 1296, white * 100 / 1296])


func _photos(dir: String, a: PackedStringArray) -> void:
	if "tactil" in a: Settings.data.touch_force = true
	else: Settings.data.touch_force = false
	m._scale_ui()
	Settings.data.gfx = Settings.PRESETS["pc"][0 if "minima" in a else (1 if "rapido" in a else 2)].duplicate()
	if "menus" in a:
		var k := a.find("menus")
		var want := a[k + 1].split(",") if a.size() > k + 1 and not a[k + 1].begins_with("-") else PackedStringArray()
		_seed()
		var pages := {"nuevo": m.page_home, "inicio": m.page_home, "carrera": m.page_setup.bind(RaceSession.Mode.RACE), "crono": m.page_setup.bind(RaceSession.Mode.TIME_TRIAL), "mundo": m.roam.page_setup, "personaje": m.avatar.page, "escuela": m.school.page_school, "leccion": m.school.page_lesson.bind("e_umbral"), "ajustes": m.page_settings, "ediciones": m.page_editions, "estreno": m.page_editions, "circuitos": m.circuits.page,
			"concesionario": m.dealer.page_dealer, "filtros": m.dealer.page_filters, "ficha": m.dealer.page_car.bind("kessin_540"), "comparador": m.dealer.page_compare, "compra": m.dealer.page_buy.bind("hoshiro_kanna"),
			"garaje": m.garage.page_garage, "taller0": m.garage.page_workshop.bind(1), "taller1": m.garage.page_workshop.bind(1), "taller2": m.garage.page_workshop.bind(1), "taller3": m.garage.page_workshop.bind(1), "taller4": m.garage.page_workshop.bind(1), "color0": m.custom.page.bind(1), "color1": m.custom.page.bind(1), "color2": m.custom.page.bind(1), "color3": m.custom.page.bind(1), "color4": m.custom.page.bind(1), "venta": m.garage.page_sell.bind(1),
			"progreso0": m.career.page_progress, "progreso1": m.career.page_progress, "progreso2": m.career.page_progress, "progreso4": m.career.page_progress,
			"guardar": m.saves.page_saves, "teclas": m.controls.page_binds, "pruebamando": m.controls.page_test, "qr": m.saves.page_qr, "clave": m.saves.page_cloud, "enlace": m.saves.page_link, "aviso": m.saves.page_ask, "ajustes2": m.page_settings,
			"copas0": m.cups.page_cups, "copas1": m.cups.page_cups, "copas2": m.cups.page_cups, "copas3": m.cups.page_cups, "copas4": m.cups.page_cups, "copamodelo": m.cups.page_cup.bind("modelo_kessin_k90s"), "copacv": m.cups.page_cup.bind("cv_cv110"), "copa": m.cups.page_cup.bind("mundial"), "copamedias": m.cups.page_cup.bind("primer_volante"), "resistencia": m.cups.page_cup.bind("res_landas"), "duelo": m.cups.page_cup.bind("duelo_imp")}
		if "conmoto" in a:
			seed_bike = true
			pages.merge({"ficha": m.dealer.page_car.bind("haneul_jebi"), "compra": m.dealer.page_buy.bind("haneul_jebi"), "copa": m.cups.page_cup.bind("moto_super")}, true)
			for i in 5:
				pages["taller%d" % i] = m.garage.page_workshop.bind(3)
				pages["color%d" % i] = m.custom.page.bind(3)
		for q in ["salatramo", "salaentreno", "salaentrenando", "sala"]: pages[q] = null
		for q in TEAMS: pages[q.replace(" ", "_")] = null
		for q in DRILLS: pages[q.replace(" ", "_")] = null
		for q in ONLINE + ["retos premio0", "retos premio1", "retos premio2", "retos premio3"]: pages[q.replace(" ", "_")] = null
		for p: String in pages:
			if want.size() and not p in want: continue
			if p == "nuevo": SaveGame.data = SaveGame._defaults()
			else: _seed()
			if p == "estreno": Settings.data.edition_seen = false
			if p in ["escuela", "leccion", "inicio"]: SaveGame.data.school = {"e_pedales": 96.0, "e_marcha": 78.0, "e_umbral": 61.5}
			Cloud.key = "ABCDEFGHJKLMNPQR" if p in ["qr", "clave"] else ""
			Cloud.state = Cloud.IDLE if p in ["qr", "clave"] else Cloud.OFF
			if "conmando" in a: PlayerInput.last_device = "mando"
			if p.begins_with("ajustes"): m._tab = int(p.right(1))
			if p.begins_with("taller"): m.garage.tab = int(p.right(1))
			if p.begins_with("progreso"): m.career.tab = int(p.right(1))
			if p.begins_with("copas"):
				m.cups.tab = int(p.right(1))
				SaveGame.data.cups = {"active": {}, "best": {"primer_volante": 1, "delantera": 3, "duelo_imp": 1}, "skill": {"recta": {"best": 15.2, "medal": 2}, "frenada": {"best": 14.9, "medal": 3}, "primera": {"best": 18.2, "medal": 1}}}
			if p == "copamedias":
				Cups.enter("primer_volante", 1)
				Cups.round_done("primer_volante", [2, 0, 1, 3, 4, 5], 2)
				Career.select(1)
			m.dealer.flt = DealerPages.NO_FILTER.duplicate()
			if pages[p] == null: (_room(p) if p.begins_with("sala") else _crew(p.replace("_", " ")) if p.begins_with("equipo") else _online(p.replace("_", " ")) if p.replace("_", " ") in ONLINE or p.begins_with("retos") else _drill(p.replace("_", " "))).call()
			elif p != "inicio" and p != "nuevo": _open(pages[p]).call()
			else: m._rebuild()
			if p.begins_with("color"):
				m.custom.tab = int(p.right(1))
				m._rebuild()
			if p in ["inicio", "nuevo"]:
				m.stack = [m.page_home]
				m._rebuild()
			await _snap(dir, "ui_" + p, 8)
	if "escenas" in a:
		var want := a[a.find("escenas") + 1].split(",")
		for k in SCENES:
			if not k.replace(" ", "_") in want and want[0] != "todas": continue
			_seed()
			_scene(k).call()
			await _snap(dir, "ui_" + k.replace(" ", "_"), 10)
	if "yard" in a:
		var want := a[a.find("yard") + 1].split(",")
		for q: String in want:
			_seed()
			_work_seed("hoshiro_kanna", "frontal", 3, q.contains("+"))
			var pg := {"desguace": m.yard.page_yard, "lote": m.yard.page_lot, "transporte": m.yard.page_buy, "sueltas": m.yard.page_parts, "tienda": m.shop.page_shop, "papeles": m.shop.page_papers, "lotes": m.shop.page_bulk, "color": m.shop.page_color, "util": m.shop.page_tools, "almacen": m.shop.page_store}
			if q == "lote":
				m.yard.tried = {}
				m.yard.sel = 2
				Scrap.inspect(2)
				m.yard.said = "Con eso no pago ni la grúa."
				m.yard.tried[Scrap.lots()[2].seed] = Scrap.start(Scrap.lots()[2], true)
			if q == "papeles": m.shop.faults = Scrap.itv_faults(Scrap.projects()[0])
			var act := q.split(":")
			if pg.has(q):
				m.stack = [m.page_home, pg[q]]
				m._rebuild()
			else:      # puesto:pieza[:tornillos]
				m.shop.st = act[0].trim_suffix("+")
				m.shop.part = act[1]
				m.stack = [m.page_home, m.shop.page_shop, m.shop.page_work]
				m._rebuild()
				m.stage.go(m.shop.st, true)
				m.stage.select(act[1])
				if act.size() > 2 and act[2] == "tornillos":
					m.shop._begin(false)
					m.stage.hold(true)
				elif act.size() > 2:
					m.stage.set_tool(act[2])
					m.shop._fill_card()
			await _snap(dir, "ui_" + q.replace(":", "_"), 24)
	for k in ["red", "conectando", "sala", "salapaseo", "salainvitado", "salaenmarcha"]: if k in a:
		_seed()
		_room(k).call()
		await _snap(dir, "ui_" + k, 8)
	if "redcarrera" in a or "redpaseo" in a: await _net_photo(dir, "redpaseo" in a)
	if "editor" in a:
		_open(m.page_touch_editor).call(); await _snap(dir, "ui_editor")
	if "final" in a:
		_seed()
		SaveGame.data.licences = Career.CLASSES.duplicate()
		var cfg := Game.default_config()
		cfg.merge({"mode": RaceSession.Mode.RACE, "laps": 3, "rivals": 7, "difficulty": 2, "weather": 0, "hour": 17.0, "grid": 1, "seed": 5}, true)
		get_viewport().disable_3d = true
		await m.start(cfg)
		get_viewport().disable_3d = false
		var g: Game = m.game
		var res := []
		for i in g.cars.size():
			var c: Car = g.cars[i]
			res.append({"name": c.driver_name, "model": c.spec.display_name(), "player": c == g.player, "time": 412.3 + i * 1.7, "best": 135.2 + absf(i - 2) * 0.4, "finished": true, "laps": 3, "penalty": 5.0 if i == 4 else 0.0})
		g.player.damage.aero = 0.35
		g.session.pit_bill = 640
		g.session.reward = g.session._settle(res)
		m._results = res
		m.stack = [m.page_results]
		m._rebuild()
		await _snap(dir, "ui_resultados", 4)
		m.go(m.career.page_rewards)
		await _snap(dir, "ui_premios", 4)
	for x in a: if x.begins_with("prueba="):      # una prueba de habilidad en marcha: prueba=<id>:<segundos>
		get_viewport().disable_3d = true
		await m.start(Skill.config(x.get_slice("=", 1).get_slice(":", 0)))
		var gk: Game = m.game
		var until := float(x.get_slice(":", 1))
		gk.skill.pilot = func(_dt: float) -> void:
			gk.player.input.throttle = 1.0 if gk.player.speed < 15.0 else 0.0
			gk.player.input.steer = 0.0
		while gk.skill.state == Skill.READY or gk.skill.clock < until: await get_tree().process_frame
		get_viewport().disable_3d = false
		await _snap(dir, "prueba_" + gk.skill.def.id, 2)
	for x in a: if x.begins_with("reglas="):      # una competición en marcha: reglas=<id>:<segundos de carrera>
		_seed()
		SaveGame.data.licences = Career.CLASSES.duplicate()
		var id := x.get_slice("=", 1).get_slice(":", 0)
		Cups.enter(id, 1)
		get_viewport().disable_3d = true
		await m.start(Cups.config(id))
		var gc: Game = m.game
		gc.session._give_ai(gc.player, 0.9, 0.5, 1.0, 3)
		while gc.session.clock < float(x.get_slice(":", 1)): await get_tree().process_frame
		get_viewport().disable_3d = false
		await _snap(dir, "reglas_" + id, 2)
	if "mapa" in a:
		_seed()
		for k in ["Puerto de Aldamar", "Gran Vía"]: Goals.state().medals["radar:" + k] = 3
		get_viewport().disable_3d = true
		var rc := Roam.default_roam()
		rc.merge({"start": 0, "hour": 17.0}, true)
		await m.start(rc)
		get_viewport().disable_3d = false
		m.open_map()
		await _snap(dir, "ui_mapa1", 4)
		m.roam.pick(Goals.list(m.game.net).filter(func(x: Dictionary) -> bool: return x.kind == "route")[3], true)
		m.roam._zoom(0.6, m.size * 0.5)
		await _snap(dir, "ui_mapa2", 4)
		m.back()
		await _snap(dir, "ui_mapa3", 4)
	if "juego" in a:
		var i := a.find("juego")
		for x in a:
			if x.begins_with("con="):
				SaveGame.data = SaveGame._defaults()
				SaveGame.data.money = 9000000
				Career.buy(x.trim_prefix("con="), VehicleSpec.load_id(x.trim_prefix("con=")).default_paint)
		var cfg := Game.default_config()
		cfg.merge({"mode": RaceSession.Mode.RACE, "laps": 2, "rivals": 7, "difficulty": 2, "weather": int(a[i + 3]), "hour": float(a[i + 2]), "grid": 1, "seed": 5}, true)
		Settings.data.camera = int(a[i + 4])
		get_viewport().disable_3d = true      # sin GPU, dibujar la carga y la simulación cuesta un minuto
		await m.start(cfg)
		var g: Game = m.game
		g.session._give_ai(g.player, 0.9, 0.5, 1.0, 3)
		# Avanza la simulación sin dibujar hasta el segundo pedido.
		Engine.max_physics_steps_per_frame = 240
		var t := 0.0
		while g.session.clock < float(a[i + 1]):
			await get_tree().process_frame
		get_viewport().disable_3d = false
		print("simulado en %.1f s" % (Time.get_ticks_msec() / 1000.0))
		if "limpio" in a:
			g.ui.visible = false
			g.track.line_mesh.visible = false
			for n in m.get_children(): if n is CanvasItem: n.visible = false
		await _snap(dir, "ui_juego_%s" % a[i + 5], 10)


# --- Desguace y taller -------------------------------------------------------------------------------------------------------
var _w := {}

## Un proyecto a medias en el taller, siempre igual
func _work_seed(id := "hoshiro_kanna", story := "frontal", sd := 3, strip_ := false) -> Dictionary:
	SaveGame.data.scrap = {}
	Scrap._lots = {}
	SaveGame.data.money = 60000
	m.yard.sel = 0
	m.yard.said = ""
	m.yard.tried = {}
	var key := "%s%s%d%s" % [id, story, sd, strip_]
	var u := Scrap._adopt(Scrap.make(sd, 0, [], id, story), 1000, 0, "urgente")
	var p := Scrap.project(u)
	p.where = "taller"
	if strip_: for x in Scrap.engine_chain(p):
		if x == "#motor": Scrap.lift_engine(p)
		else: Scrap.remove(p, x)
	m.shop._fresh()
	m.shop.todo = false
	return p


func _yard_pages() -> void:
	var lot := func(p: Callable) -> Callable: return func() -> void:
		_work_seed()
		m.stack = [m.page_home, p]
		m._rebuild()
	var work := func(st: String, part: String, strip_ := false) -> Callable: return func() -> void:
		_work_seed("hoshiro_kanna", "frontal", 3, strip_)
		m.shop.st = st
		m.shop.part = part
		m.stack = [m.page_home, m.shop.page_shop, m.shop.page_work]
		m._rebuild()
		m.stage._shake = 0.0
	var sub := func(p: Callable, itv := false) -> Callable: return func() -> void:
		var q := _work_seed()
		q.itv = itv
		SaveGame.data.scrap.inv = [{"k": "bateria", "id": "hoshiro_kanna", "c": 0.3, "q": 0}, {"k": "pinza_di", "id": "hoshiro_kanna", "c": 0.7, "q": 1}]
		m.stack = [m.page_home, m.shop.page_shop, m.shop.page_work, p]
		m._rebuild()
		m.stage._shake = 0.0
	await _page("desguace", lot.call(m.yard.page_yard))
	await _page("lote", lot.call(m.yard.page_lot))
	await _page("compra del lote", lot.call(m.yard.page_buy))
	await _page("piezas sueltas", lot.call(m.yard.page_parts))
	await _page("mi taller", lot.call(m.shop.page_shop))
	await _page("puesto chapa", work.call("chapa", ""))
	await _page("puesto chapa, panel", work.call("chapa", "z3"))
	await _page("puesto chapa, techo", work.call("chapa", "z13"))
	await _page("puesto vano", work.call("vano", "radiador"))
	await _page("puesto bajos", work.call("elevador", "disco_di"))
	await _page("puesto motor", work.call("motor", "alternador"))
	await _page("puesto motor fuera", work.call("motor", "culata", true))
	await _page("puesto motor, pistón", work.call("motor", "piston_1", true))
	await _page("puesto interior", work.call("interior", "aro"))
	await _page("color", sub.call(m.shop.page_color))
	await _page("por lotes", sub.call(m.shop.page_bulk))
	await _page("papeles", sub.call(m.shop.page_papers))
	await _page("papeles con ITV", sub.call(m.shop.page_papers, true))
	await _page("subasta", sub.call(m.shop.page_sell, true))
	await _page("a la prensa", sub.call(m.shop.page_sure.bind("press")))
	await _page("como está", sub.call(m.shop.page_sure.bind("as_is")))
	await _page("herramientas", sub.call(m.shop.page_tools))
	await _page("almacén", sub.call(m.shop.page_store))
	print("Total: %d acciones, %d sin efecto" % [n, fails])
	print("RESULTADO PÁGINAS DEL DESGUACE: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _wait(cond: Callable, secs := 20.0) -> bool:
	for i in int(secs * 60.0):
		if cond.call(): return true
		await get_tree().process_frame
	return cond.call()


## Quita o monta la pieza elegida apretando de verdad el botón de los tornillos
func _screws() -> bool:
	var s: ShopScene = m.stage
	var k: String = s.job.get("key", "")
	if k == "": return false
	var b: Button = _controls(m.layer).filter(func(c: Control) -> bool: return c is Button and c.text.begins_with("Mantén")).front()
	b.button_down.emit()
	var r := await _wait(func() -> bool: return not s.job.has("key"), 40.0)
	if is_instance_valid(b): b.button_up.emit()
	s.hold(false)
	return r


func _calm() -> bool:
	return await _wait(func() -> bool: return m.stage is ShopScene and not m.stage.busy, 90.0)


## Un jugador que restaura su primer coche por la interfaz, de la compra a la subasta
## Taller abierto, con un coche de cada clase dentro, un mecánico trabajando y reseñas. Devuelve los coches.
func _biz_seed(lv := 3) -> Array:
	SaveGame.data.scrap = {}
	SaveGame.data.business = {}
	Scrap._lots = {}
	SaveGame.data.money = 200000
	Settings.data.cloud_asked = true
	var d := Business.data()
	d.lv = lv
	d.rep = 45
	d.n = 12
	d.sum = 52
	d.done = 12
	d.earned = 61200
	d.name = "Motores Ría"
	d.rev = [{"st": 5, "who": "Lucía", "id": "hoshiro_kanna", "tx": "Lo recogí como nuevo."}, {"st": 2, "who": "Iker", "id": "kessin_340c", "tx": "Tardaron más de lo que dijeron."}]
	var l := []
	for k in ["averia", "prep", "golpe"].slice(0, Business.room()):
		var u := Business.adopt(Business.make(7 + l.size() * 5, 2, [], "hoshiro_kanna" if k != "golpe" else "kessin_340c", k))
		var p := Scrap.project(u)
		p.where = "taller"
		l.append(p)
	for x in ["motor", "chapa"].slice(0, Business.staff_max()):
		Business.staff().append({"id": 10 + Business.staff().size(), "n": "Nora Vidal" if x == "motor" else "Teo Luna", "spec": x, "lv": 2, "xp": 3, "jobs": 4, "uid": 0, "say": "", "t": 0})
	Scrap.data().sel = int(l[0].uid)
	m.shop._fresh()
	m.shop.todo = false
	m.shop.run = {}
	return l


## Pone en la tanda de clientes un encargo conocido, para poder seguirlo de principio a fin
func _customer(id: String, kind: String, what := "", sd := 11) -> Dictionary:
	var b := Business.board()
	var i := 0
	while i < b.size() and b[i] == null: i += 1
	if i >= b.size():      # atendidos todos: entra otra tanda
		Business.data().taken = {}
		i = 0
	Business._board[i] = Business.make(sd, Business.fame(), [], id, kind, what)
	m._rebuild()
	for k in 2: await get_tree().process_frame
	return Business._board[i]


func _business_flow() -> void:
	SaveGame.new_game()
	Settings.data.edition_seen = true
	Settings.data.cloud_asked = true
	SaveGame.data.money = 60000
	Career.buy("solenne_pico", 5)
	m.stack = [m.page_home]
	m._rebuild()
	_ok("la portada lleva a los clientes", await _click("Clientes"))
	_ok("cerrado: se ofrece abrir", _top() == "page_desk" and _has("Abre tu taller"))
	_layout("abrir el taller")
	var e: LineEdit = m.layer.find_children("*", "LineEdit", true, false)[0]
	e.text = "Motores Ría"
	var had := Career.money()
	await _click("Abrir al público")
	_ok("se abre y se paga el local", Business.open_() and Career.money() == had - 9000 and Business.title() == "Motores Ría")
	_ok("el rótulo de la pared lleva el nombre", m.stage._sign.text == "MOTORES RÍA")
	# un cliente con una avería que no se sabe
	var l: Dictionary = await _customer("hoshiro_kanna", "averia", "frena")
	var who: String = l.client.who
	await _row(who)
	_ok("cuenta lo que le pasa", _top() == "page_client" and _has(l.client.say))
	_layout("cliente")
	await _click("Aceptar el encargo")
	_ok("el coche entra solo en el taller", await _wait(func() -> bool: return _top() == "page_order", 25.0))
	var p := Scrap.project(int(Scrap.data().sel))
	_ok("es el coche del cliente", p.client.who == who and p.where == "taller" and m.stage.car.spec.id == p.id)
	_ok("aún no se sabe qué tiene", not Business.known(p) and _has("Encuentra la avería") and not _enabled("Entregar"))
	for i in 3: await get_tree().process_frame
	_layout("encargo sin diagnóstico")
	await _click("Girar la llave")
	_ok("la llave da pistas", m.shop.run.size() > 0 and _has(m.shop.run.say))
	await _click("Mirar por debajo")
	_ok("sube al elevador", m.stage.station == "elevador")
	if not Business.known(p): await _click("Mirar bajo el capó")
	_ok("se ve la avería (%s)" % [p.client.keys], Business.known(p) and _has("Cambia"))
	for k: String in p.client.keys.duplicate():
		m.stack = m.shop.base(p)
		m._rebuild()
		_ok("la lista lleva a la pieza", await _row(CarParts.of(p.id)[k].n) and _top() == "page_work" and m.shop.part == k)
		if k == p.client.keys[0]: _layout("puesto con coche de cliente")
		if _enabled("Quitar lo que estorba"):
			await _click("Quitar lo que estorba")
			await _calm()
			m.shop._go_part(CarParts.of(p.id)[k].st, k)
			for i in 2: await get_tree().process_frame
		await _click("Quitar")
		_ok("fuera la vieja", await _screws() and not Scrap.on(p, k))
		await _click("Nueva ·")
		await _click("Montar")
		await _screws()
		_ok("puesta la nueva", Scrap.on(p, k) and Business.good(p, k))
	for i in 12:      # y lo que hubo que quitar para llegar
		var r := Business.left(p)
		if r.is_empty(): break
		m.shop._go_part(r[0][2], r[0][0])
		for j in 2: await get_tree().process_frame
		await _click("Montar")
		await _screws()
	_ok("no falta nada", Business.left(p).is_empty())
	await _click("Encargo")
	_ok("se puede entregar", _top() == "page_papers" and _enabled("Entregar"))
	_layout("encargo acabado")
	had = Career.money()
	var d := Business.data()
	await _click("Entregar")
	_ok("factura en pantalla", _top() == "page_bill" and _has("Ganas") and Scrap.project(int(p.uid)).is_empty())
	_layout("factura")
	_ok("cobrado: %s, %d estrellas" % [Career.fmt(Career.money() - had), int(m.business.bill.stars)], Career.money() == had + int(m.business.bill.pay) + int(m.business.bill.tip) - int(m.business.bill.adv) + 2000 and _has("Persiana arriba") and int(d.n) == 1 and int(d.rep) > 0)
	await _click("Siguiente cliente")
	await _click("Reseñas")
	_ok("la reseña está colgada", _top() == "page_desk" and _has(m.business.bill.text))
	# contratar y dejar que trabaje
	await _click("Equipo")
	_layout("equipo")
	had = Career.money()
	_ok("se contrata a alguien", await _click("Contratar") and Business.staff().size() == 1 and Career.money() < had)
	await _click("Clientes")
	l = await _customer("hoshiro_kanna", "revision", "", 21)
	await _row(l.client.who)
	await _click("Aceptar el encargo")
	await _wait(func() -> bool: return _top() == "page_order", 25.0)
	p = Scrap.project(int(Scrap.data().sel))
	await _click("Que lo haga…")
	var s: Dictionary = Business.staff()[0]
	await _row(s.n)
	_ok("el mecánico se pone con ello", int(s.uid) == int(p.uid) and _top() == "page_order")
	var seen := false
	var f0 := Business.progress(p)
	for i in 60:
		Scrap.clock_offset += 30
		for j in 62: await get_tree().process_frame
		if Business.progress(p) > f0 and not Business.left(p).is_empty(): seen = true
		if String(s.say).begins_with("Terminado"): break
	_ok("avanza a la vista y termina", seen and String(s.say).begins_with("Terminado") and Business.left(p).is_empty() and _enabled("Entregar"))
	await _click("Entregar")
	_ok("se lleva su parte (%s)" % Career.fmt(int(m.business.bill.cut)), int(m.business.bill.cut) > 0 and int(s.jobs) == 1)
	# prueba de carretera de más: devolver un coche sin tocar
	await _click("Siguiente cliente")
	l = await _customer("kessin_340c", "golpe", "", 31)
	await _row(l.client.who)
	await _click("Aceptar el encargo")
	await _wait(func() -> bool: return _top() == "page_order", 25.0)
	p = Scrap.project(int(Scrap.data().sel))
	_ok("un golpe no necesita diagnóstico", Business.known(p) and Business.left(p).size() > 0)
	m.back()
	await get_tree().process_frame
	await _click("Taller")
	await _row(l.client.who)
	_ok("desde «Taller» se vuelve al encargo", _top() == "page_order")
	var rep := int(d.rep)
	await _click("Devolvérselo")
	await _click("Devolverlo")
	_ok("devuelto: se va y baja la fama", Business.cars().is_empty() and int(d.rep) < rep and _top() == "page_desk")
	# mudanza
	d.rep = 200
	Business._key = [-1, -1, -1]
	SaveGame.data.money = 90000
	await _click("Local")
	_layout("local")
	await _click("Mudarse")
	_ok("nave nueva con más sitio", int(d.lv) == 2 and Business.room() == 3)
	# el coche propio del desguace sigue teniendo su sitio y sus papeles
	m.stack = [m.page_home, m.shop.page_shop]
	m._rebuild()
	await get_tree().process_frame
	_ok("en «Mi taller» no salen los coches de clientes", _has("Mi taller") and _enabled("Clientes"))
	SaveGame.save_game()
	var txt := var_to_str(SaveGame.data.business)
	SaveGame.load_game()
	_ok("la partida guarda el negocio", int(Business.data().lv) == 2 and Business.staff().size() == 1 and txt.length() > 100)
	print("RESULTADO NEGOCIO: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _business_pages() -> void:
	Settings.data.edition_seen = true
	var b: BusinessPages = m.business
	var desk := func(t: int, lv := 3) -> Callable: return func() -> void:
		_biz_seed(lv)
		b.tab = t
		b._sig = ""
		m.stack = [m.page_home, b.page_desk]
		m._rebuild()
	var order := func(i: int, pg: Callable, how := "") -> Callable: return func() -> void:
		var l := _biz_seed()
		Scrap.data().sel = int(l[i].uid)
		if how == "mecánico": Business.assign(Business.staff()[0], l[i])
		if how == "hecho":
			for k in 400:
				if Business.left(l[i]).is_empty(): break
				var o: Array = Business.next_op(l[i])
				if o.is_empty(): break
				Business.do_op(l[i], o)
		if how == "aviso": l[i].client.extra = {"keys": ["pastilla_di"], "yes": true, "told": 0, "pay": 400, "lab": 120, "n": 1}
		m.stack = [m.page_home, b.page_desk, pg]
		m._rebuild()
	if _pics != "":
		for q in [["mostrador", desk.call(0)], ["dentro", desk.call(1)], ["equipo", desk.call(2)], ["local", desk.call(3)], ["resenas", desk.call(4)], ["averia", order.call(0, b.page_order)], ["mecanico", order.call(1, b.page_order, "mecánico")], ["hecho", order.call(1, b.page_order, "hecho")], ["puesto", order.call(1, m.shop.page_work)], ["taller", func() -> void:
			_biz_seed()
			_open(m.shop.page_shop).call()]]:
			_seed()
			q[1].call()
			await _snap(_pics, "neg_" + q[0], 24)
		return
	await _page("negocio cerrado", func() -> void:
		SaveGame.data.scrap = {}
		SaveGame.data.business = {}
		SaveGame.data.money = 30000
		m.stack = [m.page_home, b.page_desk]
		m._rebuild())
	for t in 5: await _page("negocio, " + b.TABS[t][1], desk.call(t))
	await _page("negocio, barrio", desk.call(3, 1))
	await _page("cliente", func() -> void:
		desk.call(0).call()
		m.stack.append(b.page_client.bind(0, int(Business.board()[0].seed)))
		m._rebuild())
	await _page("encargo sin diagnóstico", order.call(0, b.page_order))
	await _page("encargo, preparación", order.call(1, b.page_order))
	await _page("encargo, golpe", order.call(2, b.page_order))
	await _page("encargo con mecánico", order.call(1, b.page_order, "mecánico"))
	await _page("encargo acabado", order.call(1, b.page_order, "hecho"))
	await _page("quién lo hace", order.call(1, b.page_who))
	await _page("devolver", order.call(1, b.page_return))
	await _page("ficha del mecánico", order.call(1, b.page_mate.bind(10)))
	await _page("ficha del mecánico ocupado", order.call(1, b.page_mate.bind(10), "mecánico"))
	await _page("factura", func() -> void:
		b.bill = {"pay": 3200, "adv": 0, "tip": 150, "cut": 300, "spent": 1240, "net": 1810, "stars": 5, "text": "Lo recogí como nuevo.", "why": ["+ Entregado antes de tiempo", "Volvió sin lavar"], "rep": 3, "up": 2, "who": "Lucía", "car": "Hoshiro Kanna"}
		order.call(1, b.page_bill).call())
	await _page("puesto de cliente", func() -> void:
		order.call(1, m.shop.page_work).call())
	await _page("mi taller con clientes", func() -> void:
		_biz_seed()
		_open(m.shop.page_shop).call())
	print("Total: %d acciones, %d sin efecto" % [n, fails])
	print("RESULTADO PÁGINAS DEL NEGOCIO: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _yard_flow() -> void:
	SaveGame.new_game()
	Settings.data.edition_seen = true
	SaveGame.data.money = 90000
	Career.buy("solenne_pico", 5)
	m.stack = [m.page_home]
	m._rebuild()
	_ok("la portada ofrece el desguace", await _click("Desguace"))
	_ok("se abre el patio en 3D", m.stage is YardScene and m.show3d == null)
	_ok("hay ocho coches", m.layer.find_children("*", "ScrollContainer", true, false)[0].find_children("*", "Button", true, false).size() == 8)
	await _click("Mirarlo bien")
	_ok("girar la llave da un diagnóstico", await _click("Girar la llave") and _has("La llave:"))
	_ok("regatear tiene respuesta", await _click("−5 %") and _has("«"))
	_ok("el mecánico revisa todo", await _click("Que lo mire un mecánico") and _has("Arreglarlo costaría"))
	await _click("Llevármelo por")
	var id: String = m.yard.lot().id
	var before := Career.money()
	_ok("se pide la grúa", await _click("Grúa ·") and Scrap.projects().size() == 1)
	_ok("se cobra el coche y la grúa (%s)" % Career.fmt(before - Career.money()), Career.money() < before)
	_ok("se ve la cuenta atrás", _has("Llega en"))
	Scrap.clock_offset += 200
	_ok("al cumplirse el tiempo llega la grúa", await _wait(func() -> bool: return m.shop._arriving, 3.0))
	_ok("entra en el taller", await _wait(func() -> bool: return m.stack[-1].get_method() == "page_work", 20.0))
	var s: ShopScene = m.stage
	var p := Scrap.project(int(Scrap.data().sel))
	_ok("es el mismo coche y está en el taller", p.id == id and p.where == "taller" and s.car.spec.id == id)
	print("coche: ", id, " · ", p.story)
	# otro coche conocido para el resto, con motor delantero y de todo por hacer
	p = _work_seed("hoshiro_kanna", "frontal", 3)
	SaveGame.data.money = 90000
	m.stack = [m.page_home, m.shop.page_shop, m.shop.page_work]
	m._rebuild()
	await get_tree().process_frame
	_ok("bajos: el elevador sube el coche", await _click("Bajos") and await _wait(func() -> bool: return m.stage.lift > 0.99, 4.0))
	var d0: float = m.stage.dist
	var y0: float = m.stage.yaw
	var c := get_viewport().get_visible_rect().size * 0.5
	for i in 2:      # dos dedos que se separan
		var dn := InputEventScreenTouch.new()
		dn.index = i
		dn.pressed = true
		dn.position = c + Vector2(-60 + 120 * i, -200)
		m._unhandled_input(dn)
	for k in 6:
		var dr := InputEventScreenDrag.new()
		dr.index = 1
		dr.position = c + Vector2(60 + 20 * (k + 1), -200)
		m._unhandled_input(dr)
		var mo := InputEventMouseMotion.new()
		mo.button_mask = MOUSE_BUTTON_MASK_LEFT
		mo.relative = Vector2(20, 0)
		m._unhandled_input(mo)
	_ok("pellizco: acerca la vista (%.2f → %.2f) y no la gira" % [d0, m.stage.dist], m.stage.dist < d0 * 0.6 and is_equal_approx(m.stage.yaw, y0))
	for i in 2:
		var up := InputEventScreenTouch.new()
		up.index = i
		m._unhandled_input(up)
	_ok("al soltar no queda ningún dedo", m._fingers.is_empty())
	m.shop._go_part("elevador", "llanta_di")
	await get_tree().process_frame
	await _click("Quitar")
	_ok("se afloja la rueda tornillo a tornillo", await _screws() and not Scrap.on(p, "llanta_di"))
	m.shop._go_part("elevador", "disco_di")
	await get_tree().process_frame
	_ok("el disco pide quitar antes lo que estorba", await _click("Quitar lo que estorba"))
	await _calm()
	_ok("y queda fuera", not Scrap.on(p, "disco_di"))
	await get_tree().process_frame
	before = Career.money()
	_ok("se compra uno nuevo", await _click("Nueva ·") and float(p.parts.disco_di[0]) == 1.0 and Career.money() < before)
	await _click("Montar")
	_ok("se monta apretando los tornillos", await _screws() and Scrap.on(p, "disco_di"))
	await _click("Motor")
	_ok("se saca el motor con la grúa", await _click("Sacar el motor"))
	await _calm()
	_ok("el motor está en el soporte", p.engine == "banco")
	m.shop._go_part("motor", "piston_1")
	await get_tree().process_frame
	await _click("Quitar lo que estorba")
	await _calm()
	_ok("el motor se abre hasta los pistones", not Scrap.on(p, "piston_1"))
	_ok("las piezas quedan en el suelo del taller", await _wait(func() -> bool: return m.stage.items.piston_1.n.get_parent() == m.stage.floor_, 3.0))
	# desmontar lo malo de cada puesto, pedir y montar, por lotes
	for st in ["motor", "vano", "elevador", "interior", "chapa"]:
		for k in 2:
			m.shop._go_part(st, "")
			await _click("Por lotes")
			if k == 0 and _enabled("Desmontar lo malo"):
				await _click("Desmontar lo malo")
				await _calm()
	# lo que no estaba a la vista: el escáner y el compresímetro no lo cubren todo, así que se revisa el resto
	Scrap.reveal(p, func(_k: String) -> bool: return true)
	for st in ["elevador", "vano", "interior", "chapa", "motor"]:
		m.shop._go_part(st, "")
		await _click("Por lotes")
		if _enabled("Desmontar lo malo"):
			await _click("Desmontar lo malo")
			await _calm()
	m.shop._go_part("motor", "")
	m.shop.bulk_q = CarParts.NEW
	await _click("Por lotes")
	_ok("se pide todo lo que falta de una vez", await _click("Pedir") and Scrap.to_order(p).is_empty())
	if _enabled("Montar lo que está listo"):
		await _click("Montar lo que está listo")
		await _calm()
	await _click("Por lotes") if m.stack[-1].get_method() == "page_work" else null
	_ok("el motor vuelve al coche", await _click("Meter el motor"))
	await _calm()
	for r in 2:
		for st in ["motor", "vano", "elevador", "interior", "chapa"]:
			m.shop._go_part(st, "")
			await _click("Por lotes")
			if _enabled("Montar lo que está listo"):
				await _click("Montar lo que está listo")
				await _calm()
	var left: Array = p.parts.keys().filter(func(k: String) -> bool: return not Scrap.on(p, k))
	_ok("todo montado (%s)" % [left], left.is_empty())
	# chapa y pintura a mano en un panel, con el ratón
	m.shop._go_part("chapa", "z13")
	if not p.aligned: await _click("Enderezar")
	_ok("chasis recto", p.aligned)
	m.shop._go_part("chapa", "z3")
	await get_tree().process_frame
	await _paint_zone(p, 3)
	_ok("un capó pintado a mano queda acabado", Scrap.zone_state(p, 3).ok)
	for z in range(1, 15):
		if not p.parts.has("z%d" % z) or Scrap.zone_state(p, z).ok: continue
		m.shop._go_part("chapa", "z%d" % z)
		await get_tree().process_frame
		if not await _click("Que lo haga el chapista"): print("    panel ", z, " ", Scrap.zone_state(p, z))
	await _click("Papeles")
	_ok("arranca", await _click("Girar la llave") and m.shop.run.ok)
	_ok("se puede probar en el circuito", await _click("Probarlo en el circuito"))
	await _wait_game()
	_ok("sale a pista con el coche del taller", m.game.cfg.vehicle == p.id and m.game.player.find_children("*", "", true, false).any(func(x: Node) -> bool: return x is WreckVisual) and m.stage == null)
	for i in 120: await get_tree().process_frame
	m.pause()
	await get_tree().process_frame
	_ok("vuelve al taller", await _click("Volver al taller") and m.stage is ShopScene and m.stack[-1].get_method() == "page_papers")
	p = Scrap.project(int(p.uid))
	await _click("Pasar la ITV")
	for x in m.shop.faults: print("    defecto: ", x[1])
	_ok("pasa la ITV", p.itv)
	before = Career.money()
	await _click("Subastarlo")
	_ok("se vende en la subasta", await _click("Vender por") and Scrap.projects().is_empty() and Career.money() > before)
	_ok("el taller queda vacío", _has("El taller está vacío"))
	await _click("Volver")
	_ok("al volver a la portada está el expositor", m.stage == null and m.show3d != null)
	print("RESULTADO DESGUACE: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _enabled(t: String) -> bool:
	return _controls(m.layer).any(func(c: Control) -> bool: return c is Button and not c.disabled and c.text.begins_with(t))


## Trabaja un panel pasando el ratón por toda la pantalla con cada herramienta que haga falta
func _paint_zone(p: Dictionary, z: int) -> void:
	var s: ShopScene = m.stage
	s.yaw = 0.0
	s.pitch = 0.95
	s.dist = 4.0
	for i in 60: await get_tree().process_frame
	for t in ["agua", "masilla", "soldar", "lija", "imprimacion", "pintura"]:
		var e := Scrap.zone_state(p, z)
		if t == "masilla" and e.dents == 0 or t == "soldar" and e.hole <= 0.0: continue
		if t == "soldar": Scrap.buy_tool("soldadora")
		s.set_tool(t)
		if t == "masilla":
			for g in 12:
				var ds: Array = p.body.dents.filter(func(d: Array) -> bool: return int(d[8]) == z)
				if ds.is_empty(): break
				await _stroke([s.cam.unproject_position(s.car.global_transform * Vector3(ds[0][0], ds[0][1], ds[0][2]))], 75)
			continue
		var pts := []
		var i := 0
		for q in range(0, s.wreck.zm.zones.size(), 29):
			if s.wreck.zm.zones[q] != z: continue
			var w: Array = s.wreck.zm.point(q)
			if w.size() == 2: pts.append(s.cam.unproject_position(s.car.global_transform * (w[0] as Vector3)))
		if t == "soldar": pts = [pts[pts.size() / 2]]
		await _stroke(pts, 150 if t == "soldar" else 2)
	s.set_tool("")
	m.shop._fill()


func _stroke(pts: Array, hold: int) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = pts[0]
	m.stage.input(b)
	for q in pts:
		var mv := InputEventMouseMotion.new()
		mv.position = q
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		m.stage.input(mv)
		for i in hold: await get_tree().process_frame
	b = b.duplicate()
	b.pressed = false
	m.stage.input(b)
	await get_tree().process_frame


# --- Quedadas ------------------------------------------------------------------------------------------------------------------
## Una quedada entera desde los menús. Partes: fichas (cada botón de cada página), tratos (comprar, cambiar, vender) y pique
func _meet_flow(what: String) -> void:
	SaveGame.new_game()
	SaveGame.data.money = 900000
	SaveGame.data.money = 9000000 if what == "pique" else 900000
	if Career.buy("tarvos_furia" if what == "pique" else "hoshiro_kanna", 5) == 0: Career.garage().append(Career.new_car("tarvos_furia", 5).merged({"uid": 77}, true))
	if what == "pique": Career.select(int(Career.garage()[0].uid))
	if what == "fotos":
		RenderingServer.render_loop_enabled = false
		Settings.data.hour = 21.5
	else: Settings.data.quality = 0
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Mundo abierto")
	var now := Meets.open_at(Meets.edition(), 0)
	_ok("la portada del mundo ofrece las quedadas de ahora", _controls(m.layer).any(func(c: Control) -> bool: return c is OptionButton and c.item_count == 4 and Meets.title(now[0]) in c.get_item_text(1)))
	_layout("mundo abierto con quedadas")
	m.roam._meet = now[0].place
	await _click("Salir a la carretera")
	var g := await _in_meet_game()
	var x: Meet = g.meets.live.values()[0] if g.meets.live.size() else null
	_ok("se empieza en la puerta de la quedada, a %.0f m" % (x.near() if x else -1.0), x != null and x.near() < 90.0 and x.built)
	if x == null: return
	await _park_in(g, x)
	_ok("al aparcar en el círculo se abre la ficha", _top() == "page_list" and not get_tree().paused and g.held and x.quiet and m.meets.cam.current)
	match what:
		"fichas": await _meet_pages(g, x)
		"tratos": await _meet_deals(g, x)
		"pique": await _meet_duel(g, x)
		"fotos": await _meet_photos(x)
	print("RESULTADO QUEDADA %s: " % what, "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _meet_photos(x: Meet) -> void:
	var a := OS.get_cmdline_user_args()
	var only := Array(a).filter(func(q: String) -> bool: return q.begins_with("vistas="))
	var pre := a[a.find("fotos") + 1]
	var i := 0
	for k in x.guests.size(): if x.guests[k].sells and HoodKit.cannot(x.guests[k].car.id, Look.of_car(x.guests[k].car)) == "": i = k
	var l := {"lista": func() -> void: _reopen(x), "coche": func() -> void: _reopen(x, i), "capo": func() -> void:
		_reopen(x, i)
		m.meets._hood(x.cars[i]), "mio": func() -> void:
		_reopen(x)
		m.go(m.meets.page_mine), "precio": func() -> void:
		_reopen(x, i)
		m.go(m.meets.page_deal), "votos": func() -> void:
		_reopen(x)
		m.meets._res = Meets.enter(x.o, x.guests, m.meets.mine())
		m.go(m.meets.page_contest), "pique": func() -> void:
		_reopen(x, i)
		m.go(m.meets.page_duel)}
	for k in l:
		if only.is_empty() or "vistas=" + k in only:
			l[k].call()
			for j in 110: await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for j in 3: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, k])
			RenderingServer.render_loop_enabled = false


## Derrape por los menús: lista, ficha, coche prestado y propio, bajada, juez, repetir y salir
## Cambio de motor de principio a fin: elegir, escuchar, montar, correr, guardar, devolver y vender; al final, con el mando
func _swap_flow() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 900000
	SaveGame.data.slots = 6
	Career.buy("hoshiro_sori", 5)
	Career.buy("solenne_pico", 3)
	Career.buy("arrizu_espiral", 3)
	SaveGame.data.money = 60000
	Settings.data.quality = 0
	m.stack = [m.page_home, m.garage.page_garage, m.garage.page_workshop.bind(1)]
	m.garage.tab = 0
	m._rebuild()
	await _click("Motor")
	_ok("la pestaña dice el motor de serie y su hueco", _reads("Motor de serie") and _reads("Hueco: 74 cm de largo"))
	for i in 20: await get_tree().process_frame
	_ok("el coche está con el capó levantado", HoodKit.on(m.show3d.visual) != null and HoodKit.on(m.show3d.visual).open > 0.0)
	for c in _controls(m.layer):
		if c is OptionButton:
			c.item_selected.emit(9)
			break
	for i in 2: await get_tree().process_frame
	_ok("el filtro deja solo los V8", _reads("Dunmore 6.2 de aluminio") and not _reads("Hoshiro K2-S 360"))
	await _row("Dunmore 6.2 de aluminio")
	_ok("se abre su ficha con el motor en el soporte", _top() == "page_engine" and m.show3d.stand != null)
	await _click("Escucharlo")
	var peak := 0.0
	var loud := -80.0
	for i in 60 * 5:
		await get_tree().process_frame
		for q in m.get_children():
			if q is EngineDemo and not q.is_queued_for_deletion():
				peak = maxf(peak, q._rpm)
				for p in q._l: loud = maxf(loud, p[0].volume_db)
	_ok("suena su banco y sube hasta el corte (%d rpm, %.0f dB)" % [peak, loud], peak > 6300.0 and loud > -12.0)
	await _click("Verlo en el coche")
	for i in 20: await get_tree().process_frame
	_ok("se ve dentro del coche", m.show3d.stand == null and HoodKit.on(m.show3d.visual) != null)
	var idx := Career.spec_of(Career.car(1)).index
	var cost := Engines.cost(Career.car(1), "v8_62", -1)
	await _click("Comprar y montar")
	var c1 := Career.car(1)
	_ok("montado y cobrado (%s, y un logro de %s)" % [Career.fmt(cost), Career.fmt(Career.money() - 60000 + cost)], c1.get("eng", "") == "v8_62" and Career.money() - 60000 + cost in [0, 2500] and _top() == "page_workshop")
	_ok("sube de índice (%d → %d) y de caballos (%d)" % [idx, Career.spec_of(c1).index, Career.spec_of(c1).peak_power().x], Career.spec_of(c1).index > idx and roundi(Career.spec_of(c1).peak_power().x) == 460)
	_ok("se calla al salir de la ficha", _demo() == 0)
	await _click("Mejoras")
	_ok("las mejoras cuentan con el motor nuevo", _reads("460 CV"))
	await _click("Motor")
	SaveGame.load_game()
	_ok("sigue puesto al volver a cargar la partida", Career.car(1).get("eng", "") == "v8_62")
	# a correr con él
	m.stack = [m.page_home]
	Career.select(1)
	m._rebuild()
	await _click("Contrarreloj")
	await _click("Salir a pista")
	while m.game == null or not m.game.ready_to_run: await get_tree().process_frame
	var g: Game = m.game
	_ok("en pista lleva el V8 y su sonido", g.player.spec.id == "hoshiro_sori" and g.player.spec.swapped and roundi(g.player.spec.peak_power().x) == 460 and g.player.spec.sound_bank == "v8_americano")
	g.session._give_ai(g.player, 0.9, 0.5, 1.0, 3)
	var top := 0.0
	for i in 60 * 14:
		await get_tree().process_frame
		top = maxf(top, g.player.speed * 3.6)
	_ok("anda de verdad (%d km/h)" % top, top > 110.0)
	m.quit_to_menu()
	for i in 3: await get_tree().process_frame
	# no cabe, eléctrico, y vuelta al de serie
	m.stack = [m.page_home, m.garage.page_garage, m.garage.page_workshop.bind(2)]
	m.garage.tab = 5
	m._rebuild()
	await _row("Dunmore 6.2 de aluminio")
	_ok("en el Pico no cabe y dice cuánto falta", _top() == "page_engine" and _reads("No cabe: le faltan") and _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.disabled and "Faltan" in (c.text + str(c.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)))))
	m.stack = [m.page_home, m.garage.page_garage, m.garage.page_workshop.bind(3)]
	m._rebuild()
	_ok("el eléctrico explica por qué no", _reads("Es eléctrico"))
	m.stack = [m.page_home, m.garage.page_garage, m.garage.page_workshop.bind(1)]
	m._rebuild()
	await _click("Volver a poner el de serie")
	_ok("vuelve el de serie y el V8 queda en el almacén", String(Career.car(1).get("eng", "")) == "" and Engines.store().size() == 1 and _reads("EN TU ALMACÉN"))
	var before := Career.money()
	await _click("Vender")
	_ok("pregunta antes de vender", _top() == "page_sell")
	await _click("Venderlo")
	_ok("vendido por %s" % Career.fmt(Career.money() - before), Engines.store().is_empty() and Career.money() > before and _top() == "page_workshop")
	# lo mismo sin tocar la pantalla
	m.garage.tab = 1
	m._rebuild()
	await _joy(12)
	await _joy(10)
	_ok("RB pasa de Mejoras a Motor", m.garage.tab == 5)
	await _joy(10)
	_ok("y de Motor a Ruedas", m.garage.tab == 2)
	await _joy(9)
	_ok("LB vuelve a Motor", m.garage.tab == 5)
	var seen := false
	for i in 40:
		var o := get_viewport().gui_get_focus_owner()
		if o and o.has_meta("engine"):
			seen = true
			break
		await _joy(11 if _at() == "Volver" else 12)      # la lista queda encima de «Volver»
	_ok("con la cruceta se llega a un motor", seen)
	await _joy(0)
	for i in 3: await get_tree().process_frame
	_ok("A abre su ficha", _top() == "page_engine")
	await _joy_to("Escucharlo")
	await _joy(0)
	_ok("A lo hace sonar", _demo() != 0)
	await _joy(1)
	for i in 3: await get_tree().process_frame
	_ok("B vuelve al taller con el mismo motor elegido", _top() == "page_workshop" and get_viewport().gui_get_focus_owner() != null and get_viewport().gui_get_focus_owner().has_meta("engine"))
	print("RESULTADO MOTORES: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _mouse(p: Vector2, b := 0, down := true, rel := Vector2.ZERO, shift := false) -> void:
	var e: InputEventMouse
	if b > 0:
		e = InputEventMouseButton.new()
		e.button_index = b
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down and b == 1 else 0
	else:
		e = InputEventMouseMotion.new()
		e.relative = rel
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.shift_pressed = shift
	e.position = p
	m._unhandled_input(e)


## Arrastra de un punto a otro de la pantalla en pasos cortos
func _drag_to(a: Vector2, b: Vector2) -> void:
	_mouse(a, 1)
	var was := a
	for i in range(1, 21):
		var p := a.lerp(b, i / 20.0)
		_mouse(p, 0, true, p - was)
		was = p
	_mouse(b, 1, false)


## Dónde se ve en pantalla el centro de una capa
func _seen_at(l: Dictionary) -> Vector2:
	var b: Vector4 = m.vinyls.box
	var L := b.w - b.z
	var p := Vector3(-b.x * 0.94, (1.0 - l.y) * b.y, b.z + l.x * L)
	if l.z == Vinyl.RIGHT: p = Vector3(b.x * 0.94, p.y, b.w - l.x * L)
	if l.z == Vinyl.TOP: p = Vector3((0.5 - l.y) * b.x * 2.0, b.y * 0.78, b.z + l.x * L)
	if l.z == Vinyl.FRONT: p = Vector3((0.5 - l.x) * b.x * 2.0, p.y, b.z * 0.95)
	if l.z == Vinyl.REAR: p = Vector3((l.x - 0.5) * b.x * 2.0, p.y, b.w * 0.95)
	return m.show3d.cam.unproject_position(p)


func _vinyl_rules() -> void:
	var bad := 0
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for t in 200:
		var l := []
		for i in 1 + g.randi() % Vinyl.MAX:
			var q := Vinyl.layer([g.randi() % VinylShapes.ALL.size(), Vinyl.FADE, Vinyl.GLOW, Vinyl.TEXT][g.randi() % 4], g.randi() % 5)
			q.merge({"x": g.randf_range(-0.2, 1.2), "y": g.randf_range(-0.2, 1.2), "w": g.randf_range(0.01, 1.6), "h": g.randf_range(0.01, 1.6), "r": g.randf_range(0, 359.9), "c": Color(g.randf(), g.randf(), g.randf()), "a": g.randf(),
				"sym": g.randf() < 0.5, "flip": g.randf() < 0.5, "o": g.randi() % 61, "oc": Color(g.randf(), g.randf(), g.randf()), "f": g.randi() % Vinyl.FONTS.size() if q.s == Vinyl.TEXT else 0, "t": "ÑÁ %d!" % i if q.s == Vinyl.TEXT else ""}, true)
			if q.o == 0: q.oc = Vinyl.layer(0).oc
			l.append(q)
		var c := Vinyl.encode(l)
		var d := Vinyl.decode(c)
		if d.size() != l.size() or Vinyl.encode(d) != c: bad += 1
		else: for i in l.size(): for k in l[i]:
			if l[i][k] is float and absf(l[i][k] - d[i][k]) > (0.006 if k in ["r", "a"] else 0.0001) or l[i][k] is Color and absf(l[i][k].r - d[i][k].r) > 0.003 or (l[i][k] is int or l[i][k] is String or l[i][k] is bool) and l[i][k] != d[i][k]: bad += 1
	_ok("200 diseños al azar van y vuelven en su código sin cambiar", bad == 0)
	var code := VinylHouse.code(0)
	var passed := 0
	for i in range(5, code.length()):
		for ch in ["A", "z", "7"]:
			if code[i] == ch: continue
			var q := Vinyl.checked(code.left(i) + ch + code.substr(i + 1))
			if q != "" and q != code: passed += 1      # la última letra tiene bits de sobra: cambiarlos da el mismo diseño
		if Vinyl.decode(code.left(i)).size(): passed += 1
	_ok("un código cambiado o cortado se rechaza (%d de %d colados)" % [passed, (code.length() - 5) * 4], passed == 0)
	_ok("se encuentra dentro de un mensaje", Vinyl.find("mira qué chulo: https://ejemplo.es/#vinilo=%s ¿te gusta?" % code) == code and Vinyl.find("hola") == "" and Vinyl.find("VTX1-") == "")
	var worst := 0
	for i in VinylHouse.NAMES.size():
		worst = maxi(worst, VinylHouse.code(i).length())
		if Vinyl.count(VinylHouse.code(i)) < 4: bad += 1
	_ok("los %d diseños de la casa valen (el código más largo, %d letras)" % [VinylHouse.NAMES.size(), worst], bad == 0)
	var l := Look.checked({"art": code + "x", "paint": 3})
	_ok("de otro ordenador no entra un diseño roto", l.art == "" and Look.checked({"art": code}).art == code and Look.of({"art": 5}).art == "")


func _vinyl_flow() -> void:
	if _pics != "":
		Settings.data.edition_seen = true
		for k in ["vinilos vacío", "vinilos, izquierda", "vinilos, forma", "vinilos, letras", "vinilos, reflejo", "vinilos, arriba", "vinilos, frente", "vinilos, girando", "formas 2", "texto escrito", "diseños"]:
			_seed()
			_vinyl(k).call()
			await _snap(_pics, "vi_" + k.replace(", ", "_").replace(" ", "_").replace("í", "i").replace("ñ", "n"), 70 if k != "texto escrito" else 20)
		return
	_vinyl_rules()
	SaveGame.new_game()
	SaveGame.data.money = 90000
	Career.buy("hoshiro_kanna", 5)
	SaveGame.data.money = 20000
	m.stack = [m.page_home, m.garage.page_garage]
	m.custom.tab = 0
	m.go(m.custom.page.bind(1))
	await _click("Vinilos")
	await _click("Crear un diseño")
	var v: VinylPages = m.vinyls
	_ok("se abre el editor con el coche de lado", _top() == "page" and v.up() and v.layers.is_empty())
	for i in 90: await get_tree().process_frame
	await _click("+ Forma")
	await _click("Fuego y tribales")
	for b in _controls(m.layer): if b.tooltip_text == "Lenguas de fuego":
		b.pressed.emit()
		break
	for i in 3: await get_tree().process_frame
	var pm: ShaderMaterial = m.show3d.visual.paint_mat
	_ok("el coche enseña la lámina en directo", pm.has_meta("live") and pm.get_shader_parameter("art") == v._sheet.get_texture() and bool(pm.get_shader_parameter("art_on")))
	_ok("la forma queda puesta y elegida", v.layers.size() == 1 and v.sel == 0 and v.layers[0].s == 33 and v.layers[0].sym and _reads("Lenguas de fuego"))
	# moverla con el ratón: tiene que quedar bajo el cursor
	var worst := 0.0
	for z in [0, 2, 3, 4, 1]:
		v.zone = z
		v.layers[0].z = z
		v.layers[0].x = 0.5
		v.layers[0].y = 0.5
		m._rebuild()
		for i in 100: await get_tree().process_frame
		var a := _seen_at(v.layers[0])
		var b := a + Vector2(90, -28)
		_drag_to(a, b)
		print("     lado %d: %s -> %s, queda en %s" % [z, a.round(), b.round(), _seen_at(v.layers[0]).round()])
		worst = maxf(worst, _seen_at(v.layers[0]).distance_to(b))
	_ok("al arrastrarla sigue al cursor en los cinco lados (%.1f px de error)" % worst, worst < 4.0)
	v.zone = 0
	v.layers[0].z = 0
	v.layers[0].x = 0.5
	v.layers[0].y = 0.6
	m._rebuild()
	for i in 100: await get_tree().process_frame
	var at := _seen_at(v.layers[0])
	var w: float = v.layers[0].w
	for i in 5: _mouse(at, MOUSE_BUTTON_WHEEL_UP)
	_ok("la rueda la agranda (%.2f -> %.2f)" % [w, v.layers[0].w], v.layers[0].w > w * 1.3)
	for i in 4: _mouse(at, MOUSE_BUTTON_WHEEL_UP, true, Vector2.ZERO, true)
	_ok("con mayúsculas la gira", absf(v.layers[0].r - 20.0) < 0.1)
	# dos dedos: abrirlos al doble y girarlos un cuarto de vuelta
	v.layers[0].r = 0.0
	w = v.layers[0].w
	for i in 2:
		var e := InputEventScreenTouch.new()
		e.index = i
		e.pressed = true
		e.position = at + Vector2(-60 if i == 0 else 60, 0)
		m._unhandled_input(e)
	for i in range(1, 31):
		var e := InputEventScreenDrag.new()
		e.index = 1
		e.position = at + Vector2(-60, 0) + Vector2(120 + i * 2, 0).rotated(PI / 2 * i / 30.0)
		m._unhandled_input(e)
	for i in 2:
		var e := InputEventScreenTouch.new()
		e.index = i
		e.position = at
		m._unhandled_input(e)
	_ok("con dos dedos se agranda x%.2f y gira %.0f°" % [v.layers[0].w / w, v.layers[0].r], absf(v.layers[0].w / w - 1.5) < 0.02 and absf(v.layers[0].r - 90.0) < 1.0)
	v.layers[0].r = 0.0
	v.layers[0].w = 0.3
	v.layers[0].h = 0.1
	m._rebuild()
	await _click("Listo con esta capa")
	_ok("se deja la capa", v.sel == -1)
	_mouse(at, 1)
	_mouse(at, 1, false)
	for i in 2: await get_tree().process_frame
	_ok("tocándola en el coche se vuelve a elegir", v.sel == 0)
	_mouse(at + Vector2(0, -260), 1)
	_mouse(at + Vector2(0, -260), 1, false)
	for i in 2: await get_tree().process_frame
	_ok("tocando fuera se suelta", v.sel == -1)
	# texto
	await _click("+ Texto")
	v.word = "Trueno 7"
	v.face = 1
	m._rebuild()
	await get_tree().process_frame
	await _click("Poner en el coche")
	_ok("el texto queda puesto encima", v.layers.size() == 2 and v.sel == 1 and v.layers[1].t == "Trueno 7" and absf(v.layers[1].w / v.layers[1].h - Vinyl.aspect(v.layers[1])) < 0.05)
	await _click("Llevar detrás")
	_ok("se puede llevar detrás", v.sel == 0 and v.layers[0].s == Vinyl.TEXT)
	await _click("Duplicar")
	_ok("y duplicar", v.layers.size() == 3 and v.sel == 1)
	await _click("Quitar")
	_ok("y quitar", v.layers.size() == 2 and v.sel == -1)
	await _click("Deshacer")
	_ok("deshacer la devuelve", v.layers.size() == 3)
	await _click("Deshacer")
	await _click("Deshacer")
	_ok("y sigue hacia atrás", v.layers.size() == 2 and v.layers[1].s == Vinyl.TEXT)
	await _click("Rehacer")
	_ok("rehacer va hacia delante", v.layers.size() == 2 and v.layers[0].s == Vinyl.TEXT)
	await _click("Derecha")
	_ok("en el otro lado se ven sus reflejos", v.zone == 1 and _reads("Lenguas de fuego") and _reads("«Trueno 7»"))
	await _click("Arriba")
	_ok("arriba no hay nada", _reads("Este lado está limpio."))
	await _click("Girar el coche")
	var y0: float = m.show3d.yaw
	_mouse(Vector2(300, 400), 0, true, Vector2(120, 0))
	_ok("girar el coche no toca las capas", m.show3d.yaw != y0 and v.sel == -1)
	await _click("Volver a colocar")
	# compartir
	await _click("Diseños y código para compartir")
	v.naming = "Trueno"
	await _click("Guardar este")
	_ok("se guarda en la lista", VinylBook.all().size() == 1 and VinylBook.all()[0].n == "Trueno")
	var mine := Vinyl.encode(v.layers)
	await _click("Calavera")
	_ok("uno de la casa entra entero", _top() == "page" and Vinyl.encode(v.layers) == VinylHouse.code(6))
	v._receive("toma: " + VinylPages.link(mine))
	for i in 2: await get_tree().process_frame
	_ok("y el que llega por un enlace, también", Vinyl.encode(v.layers) == mine)
	var had := v.layers.size()
	v._receive(VinylPages.link(mine).left(70))
	_ok("uno cortado no toca nada", v.layers.size() == had)
	# ponerlo en el coche
	m.stack = [m.page_home, m.garage.page_garage, m.custom.page.bind(1), v.page]
	m._rebuild()
	v.sel = 0
	m.back()
	_ok("atrás suelta primero la capa", _top() == "page" and v.sel == -1 and v.up())
	m.back()
	for i in 2: await get_tree().process_frame
	var cost := Vinyl.price(mine)
	_ok("de vuelta en personalizar, con su precio (%s)" % Career.fmt(cost), _reads("Editar el diseño · 2 capas") and _enabled("Aplicar · " + Career.fmt(cost)))
	await _click("Aplicar · " + Career.fmt(cost))
	_ok("se cobra y queda en el coche", Career.money() == 20000 - cost and Career.car(1).look.art == mine)
	SaveGame.load_game()
	_ok("sigue al volver a cargar la partida", Look.of_car(Career.car(1)).art == mine and VinylBook.all().size() == 1)
	_ok("los materiales del coche lo llevan", m.show3d.visual.paint_mat.has_meta("art") and not m.show3d.visual.paint_mat.has_meta("live") and String(m.show3d.visual.paint_mat.get_meta("art")).begins_with(mine))
	# salir sin aplicar no pierde el trabajo
	await _click("Editar el diseño · 2 capas")
	v._use(VinylHouse.code(5))
	m.stack = [m.page_home, m.garage.page_garage, m.custom.page.bind(1), v.page]
	v.layers.append(Vinyl.layer(46))
	m._rebuild()
	await _click("Terminar")
	m.custom._leave()
	await get_tree().process_frame
	_ok("al salir sin aplicar se guarda aparte", VinylBook.all().size() == 2 and VinylBook.all()[1].n == VinylBook.LAST and Look.of_car(Career.car(1)).art == mine)
	# correr con él, y que los demás lo reciban
	var card := Net.card()
	_ok("los demás jugadores reciben el diseño", Net._clean(JSON.parse_string(JSON.stringify(card)), 5).look.art == mine)
	Settings.data.quality = 0
	var cfg := Game.default_config()
	cfg.merge({"mode": RaceSession.Mode.TIME_TRIAL, "laps": 1, "rivals": 0}, true)
	await m.start(cfg)
	for i in 30: await get_tree().process_frame
	_ok("en la pista el coche lo lleva puesto", String(m.game.player.visual.look.art) == mine and v._sheet == null)
	print("RESULTADO VINILOS: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _drift_flow() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 900000
	SaveGame.data.slots = 6
	Career.buy("hoshiro_kanna", 5)
	Career.buy("hoshiro_oni", 3)
	SaveGame.data.money = 20000
	Settings.data.quality = 0
	Settings.data.esc = true
	Settings.data.tc = 1.0
	m.cups.tab = 0
	m.stack = [m.page_home, m.cups.page_cups]
	m._rebuild()
	await get_tree().process_frame
	await _click("Derrape")
	_layout("lista de derrape")
	_ok("las nueve pruebas", Drift.LIST.all(func(d: Dictionary) -> bool: return _reads(d.name)))
	await _row("Tres seguidas")
	_ok("ficha de la prueba", _top() == "page_drift")
	_layout("ficha de derrape")
	_ok("el de tracción delantera no se puede elegir", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.disabled and _inner(c, "La tracción delantera no derrapa")))
	await _row("Hoshiro Oni D-Spec")
	_ok("eliges tu coche", m.cups.ride == int(Career.garage()[-1].uid))
	_layout("ficha con coche propio")
	await _click("Empezar")
	while m.game == null or not m.game.ready_to_run: await get_tree().process_frame
	var g: Game = m.game
	_ok("sale tu coche, con el kit y sin ayudas que estorben", g.player.spec.id == "hoshiro_oni" and g.skill is DriftRun and not g.player.esc_on and g.player.tc_level == 0.0 and g.player.drift_aid == 1.0)
	Settings.setv("esc", true)
	_ok("tocar los ajustes no las devuelve", not g.player.esc_on)
	var u := str(Career.garage()[-1])
	g.skill.pilot = func(_dt: float) -> void:      # lo justo para derrapar un poco: tirón, gas y volante hacia la curva
		var td := g.track.data
		var k := td.sample(td.curv, g.player.track_s + 14.0)
		var at: Vector3 = g.player.to_local(td.point(g.player.track_s + 16.0, 0.0))
		var side := signf(k) if absf(k) > 0.006 else 0.0
		g.player.input.analog_steer = true
		g.player.input.steer = clampf(side * 0.55 + atan2(at.x, -at.z) * 1.2, -1.0, 1.0)
		g.player.input.handbrake = 1.0 if side != 0.0 and fmod(g.skill.clock, 2.0) < 0.3 else 0.0
		g.player.input.throttle = 1.0 if g.player.speed < 15.0 else 0.0
		g.player.input.brake = 0.5 if g.player.speed > 19.0 else 0.0
	for i in 60 * 130:
		await get_tree().process_frame
		if _top() == "page_skill_result": break
	_ok("acaba y sale el juez", _top() == "page_skill_result" and (_reads("El juez") or _reads("Demasiado tiempo")))
	_layout("resultado de derrape")
	_ok("puntuó (%s)" % DriftRun.points(Skill.best("d_tres")), Skill.best("d_tres") > 0.0 and Drift.record("d_tres").car == "hoshiro_oni")
	_ok("tu coche ni se gasta ni suma kilómetros", str(Career.garage()[-1]) == u)
	await _click("Otra vez")
	_ok("repite sin volver a cargar", m.game == g and g.skill.state == Skill.READY and g.skill.score.total == 0.0 and g.skill.zones.all(func(z: Dictionary) -> bool: return not z.hit))
	m.quit_to_menu()
	for i in 10: await get_tree().process_frame
	_ok("al salir vuelve a su ficha, con la marca", _top() == "page_drift" and _reads("Tu marca"))
	_layout("ficha con marca")
	m.stack = [m.page_home, m.page_settings]
	m._rebuild()
	print("RESULTADO DERRAPE: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _inner(c: Node, t: String) -> bool:
	return c.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return t in l.text)


## La subasta por los menús: sesión, folleto, revisión, pujar, puja máxima, ganar, irse a media puja, vender y volver
func _auction_flow() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 900000
	SaveGame.data.slots = 6
	Career.buy("hoshiro_kanna", 5)
	Career.buy("kessin_340c", 3)
	SaveGame.data.money = 300000
	Settings.data.quality = 0
	m.stack = [m.page_home]
	m._rebuild()
	await get_tree().process_frame
	_layout("inicio con subastas")
	await _click("Subastas")
	var A: AuctionPages = m.auction
	_ok("se entra en la sala", _top() == "page_hall" and m.stage is AuctionScene)
	_layout("sesión de subastas")
	var l := Auction.lots()
	_ok("ocho lotes en la lista", l.all(func(o: Dictionary) -> bool: return _reads(VehicleSpec.peek(o.car.id).display_name())))
	await _row(VehicleSpec.peek(l[2].car.id).display_name())
	_ok("al elegir uno sale a la tarima", m.stage.car.spec.id == l[2].car.id)
	await _click("Folleto")
	_layout("folleto de un lote")
	var had := Career.money()
	await _click("Que lo mire un mecánico")
	_ok("el mecánico cobra e informa", Career.money() < had and Auction.checked(l[2]))
	_layout("folleto revisado")
	await _click("Entrar a pujar")
	_ok("empieza la puja", _top() == "page_live" and A.live != null)
	await _ticks(func() -> bool: return A.live.price > 0 and A.live.leader >= 0, 900)
	_layout("puja en vivo")
	await _click("Pujar")
	_ok("tu puja manda", A.live.leader == Bidding.ME and _reads("Tu puja manda"))
	_layout("vas ganando")
	await _ticks(func() -> bool: return A.live.leader >= 0, 1200)
	await _click("Fuerte:")
	_ok("la puja fuerte salta escalones", A.live.leader == Bidding.ME)
	await _click("Puja máxima")
	_ok("se elige una puja máxima", _top() == "page_max")
	_layout("puja máxima")
	await _click(Career.fmt(A.live.after(A.live.ask, 4)))
	_ok("queda encargada", _top() == "page_live" and A.live.limit > 0)
	A.live.auto(200000)
	had = int(SaveGame.data.stats.spent)      # el dinero puede subir en el mismo momento: el primer coche de subasta da un logro
	var n := Career.garage().size()
	await _ticks(func() -> bool: return _top() == "page_result", 9000)
	_ok("acaba y sale el recibo", _top() == "page_result" and A.end.kind in ["tuyo", "reserva"])
	_layout("recibo de la subasta")
	if A.end.kind == "reserva": await _click("Pagarle la reserva")
	_ok("pagado y en el garaje", Career.garage().size() == n + 1 and int(SaveGame.data.stats.spent) - had == int(Career.garage()[-1].paid))
	await _click("Volver a la sala")
	_ok("vuelta a la sala, con el lote marcado", _top() == "page_hall" and Auction.gone(2)[0] == "" and _reads("Tuyo"))
	# irse a media puja
	await _row(VehicleSpec.peek(l[1].car.id).display_name())
	await _click("Entrar a pujar")
	await _ticks(func() -> bool: return A.live.price > 0, 900)
	await _click("Irme")
	_ok("si te vas, el lote acaba sin ti", A.live == null and Auction.gone(1).size() == 2 and Auction.gone(1)[0] != "")
	_ok("un lote vendido ya no se puja", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.disabled and c.text == "Ya se ha vendido"))
	# vender
	m.stack = [m.page_home, A.page_hall]
	m._rebuild()
	await _click("Vender un coche mío")
	_layout("vender en la sala")
	await _row("Kessin 340 C")
	await _click("Sin reserva")
	_layout("vender sin reserva")
	had = Career.money()
	n = Career.garage().size()
	await _click("Sacarlo a la tarima")
	_ok("sale tu coche", _top() == "page_live" and m.stage.car.spec.id == "kessin_340c")
	_layout("la puja por tu coche")
	await _ticks(func() -> bool: return _top() == "page_result", 9000)
	_ok("vendido y cobrado", A.end.kind == "cobro" and Career.garage().size() == n - 1 and Career.money() > had)
	_layout("recibo de la venta")
	await _click("Volver a la sala")
	_ok("solo uno por sesión", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.disabled and c.text.begins_with("Ya has vendido uno")))
	await _click("Volver")
	_ok("de vuelta al inicio, con su expositor", _top() == "page_home" and m.stage == null and m.show3d != null)
	print("RESULTADO SUBASTA: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _reads(t: String) -> bool:
	return m.layer.find_children("*", "", true, false).any(func(c: Node) -> bool: return (c is Button or c is Label) and _hit(t, c.text))


func _ticks(until: Callable, n: int) -> void:
	for i in n:
		if until.call(): return
		await get_tree().process_frame


## Encargos por los menús: tablón, ficha, aceptar, dejar, el mapa, y un traslado con el coche del cliente y vuelta al propio
func _jobs_flow() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 900000
	Career.buy("hoshiro_kanna", 5)
	SaveGame.data.money = 50000
	Settings.data.quality = 0
	Settings.data.free_police = 0
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Mundo abierto")
	await _click("Salir a la carretera")
	var g := await _in_meet_game()
	_ok("hay una tanda de encargos", g.jobs != null and g.jobs.offers.size() == Jobs.PLAN.size())
	m.pause()
	await _click("Encargos")
	_ok("se abre el tablón", _top() == "page_board")
	_layout("tablón de encargos")
	var easy: Dictionary = g.jobs.offers.filter(func(o: Dictionary) -> bool: return o.kind == "carga" and Jobs.cannot(o, g.player.spec) == "")[0]
	var hard: Array = g.jobs.offers.filter(func(o: Dictionary) -> bool: return int(o.rank) > 0)
	_ok("se pulsa una fila y sale su ficha", await _row(easy.name) and _top() == "page_job")
	_layout("ficha de un encargo")
	await _click("Aceptar")
	_ok("aceptado: el menú se quita y te guía", m.stack.is_empty() and g.jobs.phase == JobKeeper.FETCH and g.dest != null)
	for i in 30: await get_tree().physics_frame
	m.pause()
	await _click("Encargo en marcha")
	_layout("encargo en marcha")
	_ok("con uno entre manos se ve ese", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Dejar el encargo"))
	m.back()
	await get_tree().process_frame
	m.go(m.roam.page_map)
	await get_tree().process_frame
	var t: Dictionary = g.net.meta.travel[2]
	m.roam.pick({"kind": "travel", "name": t.name, "pos": Vector3(t.pos[0], t.pos[1], t.pos[2]), "yaw": float(t.yaw)}, true)
	await get_tree().process_frame
	_ok("no se viaja con un encargo", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.disabled and c.text == "Termina antes el encargo"))
	m.back()
	await get_tree().process_frame
	await _click("Encargo en marcha")
	await _click("Dejar el encargo")
	_ok("dejado", not g.jobs.on() and m.stack.is_empty() and g.dest == null)
	if hard.size():
		m.go(m.jobs.page_job.bind(hard[0]))
		await get_tree().process_frame
		_ok("el que pide más rango lo dice y no deja", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.disabled and c.text.begins_with("Pide rango")))
		m.resume()
	# en el mapa
	m.pause()
	m.go(m.roam.page_map)
	await get_tree().process_frame
	var l := g.jobs.list()
	_ok("el que ya se ha cogido no sale en el mapa", l.size() == Jobs.PLAN.size() - 1)
	m.roam.pick(l[1], true)
	await get_tree().process_frame
	_layout("mapa con un encargo elegido")
	await _click("Ver encargo")
	_ok("del mapa a la ficha", _top() == "page_job")
	m.resume()
	# parar en su círculo
	var o: Dictionary = l[0].o
	await m.roam_travel(Jobs.pose(g.net, o.from))
	for i in 200: await get_tree().physics_frame
	_ok("al parar en su círculo se abre la ficha", _top() == "page_job" and get_tree().paused)
	m.resume()
	# traslado
	Jobs.state().rep = 300
	var car: Dictionary = g.jobs.offers.filter(func(x: Dictionary) -> bool: return x.kind == "traslado")[0]
	var mine := String(Career.current().id)
	m.pause()
	await _click("Encargos")
	await _row(car.name)
	_layout("ficha de un traslado")
	await _click("Aceptar")
	for i in 5: await get_tree().process_frame
	g = await _in_meet_game()
	_ok("sales con el coche del cliente", g.player.spec.id == car.car and g.jobs.loan and g.jobs.phase == JobKeeper.CARRY)
	m.pause()
	await get_tree().process_frame
	_layout("pausa en un traslado")
	m.resume()
	var had := Career.money()
	g.player.place(Jobs.pose(g.net, car.to[-1]))
	m._show_loading("prueba")
	await g.world.fill(car.to[-1].pos)
	m._loading.queue_free()
	m._loading = null
	for i in 400:
		await get_tree().physics_frame
		if _top() == "page_done": break
	_ok("entregado: sale el recibo y se cobra (%d)" % (Career.money() - had), _top() == "page_done" and Career.money() > had)
	_layout("recibo del traslado")
	await _click("Seguir con mi coche")
	for i in 5: await get_tree().process_frame
	g = await _in_meet_game()
	_ok("vuelves a tu coche, allí mismo", g.player.spec.id == mine and not g.cfg.trial and not g.jobs.on() and g.player.global_position.distance_to(car.to[-1].pos) < 40.0)
	print("RESULTADO ENCARGOS: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## La policía por los menús: elegir cuánta, pausa con ella detrás, entregarse, la ficha de la detención y seguir
func _police_flow() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 900000
	Career.buy("hoshiro_kanna", 5)
	SaveGame.data.money = 50000
	Settings.data.quality = 0
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Mundo abierto")
	var opt: Array = _controls(m.layer).filter(func(c: Control) -> bool: return c is OptionButton and c.item_count == 3 and c.get_item_text(0) == "Sin policía")
	_ok("la portada del mundo deja elegir la policía", opt.size() == 1 and opt[0].selected == 2)
	if opt.is_empty(): return
	for k in [0, 1]:
		opt[0].selected = k
		opt[0].item_selected.emit(k)
		_ok("«%s» se guarda" % opt[0].get_item_text(k), int(Settings.data.free_police) == k)
	Settings.data.free_police = 0
	await _click("Salir a la carretera")
	var g := await _in_meet_game()
	_ok("sin policía no hay patrullas", g.police == null and not g.wanted())
	m.pause()
	await _click("Salir al menú")
	for i in 20: await get_tree().process_frame
	Settings.data.free_police = 2
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Mundo abierto")
	await _click("Salir a la carretera")
	g = await _in_meet_game()
	_ok("con policía sí", g.police != null and g.police.phase == Police.CALM)
	m.pause()
	await get_tree().process_frame
	_ok("en calma la pausa no ofrece entregarse", not _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text.begins_with("Entregarte")))
	m.resume()
	g.police.hunt(2.3, "prueba")
	for i in 60: await get_tree().physics_frame
	_ok("te persiguen", g.wanted() and g.police.level() == 2)
	g.player.damage.body = 0.3
	m.pause()
	await get_tree().process_frame
	_layout("pausa con la policía detrás")
	var b: Array = _controls(m.layer).filter(func(c: Control) -> bool: return c is Button)
	_ok("la pausa ofrece entregarse", b.any(func(c: Button) -> bool: return c.text.begins_with("Entregarte") and not c.disabled))
	_ok("no se puede reparar en plena persecución", b.any(func(c: Button) -> bool: return c.text.begins_with("Reparar") and c.disabled) or g.repair_price() == 0)
	m.go(m.roam.page_map)
	for i in 3: await get_tree().process_frame
	_layout("mapa con la policía detrás")
	m.back()
	await get_tree().process_frame
	var had := Career.money()
	await _click("Entregarte a la policía")
	for i in 10: await get_tree().process_frame
	_ok("se abre la ficha de la detención", _top() == "page_caught" and g.police.phase == Police.CAUGHT)
	_ok("la multa se cobra (%d)" % (had - Career.money()), had - Career.money() == Police.FINE[2])
	_layout("te han detenido")
	m.back()
	await get_tree().process_frame
	_ok("con «atrás» no se queda a medias", g.police.phase != Police.CAUGHT or _top() == "page_caught")
	if _top() == "page_caught": await _click("Seguir conduciendo")
	for i in 30: await get_tree().physics_frame
	_ok("se sigue conduciendo", not get_tree().paused and not g.held and g.police.phase == Police.CALM and not g.wanted())
	m.pause()
	g.police.hunt(3.2, "prueba")
	had = Career.money()
	await _click("Salir al menú")
	for i in 20: await get_tree().process_frame
	_ok("salir con ella detrás cuesta la multa (%d)" % (had - Career.money()), had - Career.money() == Police.FINE[3])
	print("RESULTADO POLICÍA: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Carreras ilegales por los menús: apostar, abandonar, que te cojan y las cuatro salidas con el coche en el depósito
func _outlaw_flow(pics: String) -> void:
	RenderingServer.render_loop_enabled = false      # solo se dibuja lo que se fotografía (con --fixed-fps)
	var shot := func(nm: String) -> void:
		if pics == "": return
		RenderingServer.render_loop_enabled = true
		await _snap(pics, "ile_" + nm, 6)
		RenderingServer.render_loop_enabled = false
	Outlaw.rng.seed = 4
	Outlaw.rng.set_meta("on", true)
	SaveGame.new_game()
	Settings.data.cloud_asked = true
	SaveGame.data.money = 190000
	Career.buy("kessin_340c", 5)
	Career.buy("solenne_pico", 2)
	Career.select(1)
	Settings.data.quality = 0 if pics == "" else 1
	Settings.data.free_police = 0
	Outlaw.data().rep = 40
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Mundo abierto")
	await _click("Salir a la carretera")
	var g := await _in_meet_game()
	# el mapa
	m.pause()
	m.go(m.roam.page_map)
	for i in 3: await get_tree().process_frame
	var l := Goals.outlaws()
	_ok("las diez y la pista de aceleración están en el mapa", l.size() == 11 and m.roam._map.icons.size() >= Goals.list(g.net).size() + 10)
	var q: Dictionary = l.filter(func(x: Dictionary) -> bool: return x.id == "naves")[0]
	m.roam.pick(q, true)
	for i in 3: await get_tree().process_frame
	_layout("mapa, carrera ilegal")
	await shot.call("mapa")
	await _click("Ver carrera")
	_ok("se abre la apuesta", _top() == "page_race" and m.stack[-1].get_object() == m.outlaw)
	m.stack.clear()
	m.resume()
	# entrar en el círculo
	m.roam_travel(Transform3D(Basis(Vector3.UP, 0.0), q.pos + Vector3(0, 0.3, 0)))
	while not g.ready_to_run: await get_tree().process_frame
	for i in 240:
		await get_tree().process_frame
		if get_tree().paused: break
	_ok("pararse en el círculo abre la apuesta", get_tree().paused and _top() == "page_race" and m.stack[-1].get_object() == m.outlaw)
	_layout("apuesta")
	await shot.call("apuesta")
	var b: Array = _controls(m.layer).filter(func(c: Control) -> bool: return c is Button)
	_ok("las apuestas grandes piden respeto", b.filter(func(c: Button) -> bool: return c.disabled and c.text.begins_with("Hace falta")).size() == 2)
	await _click("5.000 Cr")
	_ok("se elige la de 5.000", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Apostar 5.000 Cr y correr"))
	# correr y abandonar
	var had := Career.money()
	Outlaw.rig = {"cop": ""}
	await _click("Apostar 5.000 Cr y correr")
	while not g.ready_to_run or m._loading: await get_tree().process_frame
	for i in 5: await get_tree().process_frame
	_ok("en la parrilla con la apuesta pagada: %d coches" % g.cars.size(), g.session is OutlawSession and g.cars.size() == 5 and Career.money() == had - 5000 and not get_tree().paused)
	await shot.call("parrilla")
	for i in 30: await get_tree().physics_frame
	m.pause()
	for i in 3: await get_tree().process_frame
	_layout("pausa en una ilegal")
	b = _controls(m.layer).filter(func(c: Control) -> bool: return c is Button)
	_ok("no se puede volver a empezar gratis", not b.any(func(c: Button) -> bool: return c.text.begins_with("Volver a empezar")) and b.any(func(c: Button) -> bool: return c.text == "Abandonar y perder la apuesta"))
	await shot.call("pausa")
	await _click("Abandonar y perder la apuesta")
	for i in 20: await get_tree().process_frame
	_ok("abandonar: a la calle, sin la apuesta", g.session == null and g.bet.is_empty() and not get_tree().paused and Career.money() == had - 5000)
	# que te cojan: las cuatro salidas
	for way in ["Pagar", "Sacarlo a plazos", "Seguir con tu", "Dejarlo allí"]:
		for c in Outlaw.held().duplicate(): Outlaw.held().erase(c); Career.garage().append(c.car)
		Outlaw.data().debt = 0
		SaveGame.data.money = 30000 if way == "Sacarlo a plazos" else 100000
		Outlaw.rig = {"cop": "me", "at": 9.0, "seize": 1.0}
		_ok("se puede apostar otra vez", Outlaw.cannot(0, int(g.cfg.uid)) == "")
		m.pause()
		m.outlaw._k = 0
		m.go(m.outlaw.page_race.bind("callejones"))
		await _click("Apostar 1.000 Cr y correr")
		while not g.ready_to_run or m._loading: await get_tree().process_frame
		for i in 30: await get_tree().physics_frame
		g.police.hunt(2.3, "Carrera ilegal")
		for i in 60: await get_tree().physics_frame
		m.pause()
		for i in 2: await get_tree().process_frame
		if way == "Pagar":
			_layout("pausa con la policía detrás")
			await shot.call("pausa_policia")
		had = Career.money()
		await _click("Entregarte a la policía")
		for i in 10: await get_tree().process_frame
		_ok("ficha de la detención, sin coche", _top() == "page_caught" and Outlaw.held().size() == 1 and Career.garage().size() == 1)
		_layout("incautado: " + way)
		await shot.call("incautado" + ("_pobre" if way == "Sacarlo a plazos" else ""))
		m.back()
		await get_tree().process_frame
		_ok("con «atrás» no se escapa", _top() == "page_caught" and get_tree().paused)
		if way == "Sacarlo a plazos": _ok("sin dinero no se puede pagar", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.disabled and c.text.begins_with("Te faltan")))
		await _click(way)
		if way == "Sacarlo a plazos":
			_layout("a plazos")
			await shot.call("plazos")
			await _click("Volver")
			_ok("«Volver» regresa a la ficha", _top() == "page_caught")
			await _click(way)
			await _click(way)
		for i in 30: await get_tree().process_frame
		match way:
			"Pagar": _ok("pagado y conduciendo", Outlaw.held().is_empty() and Career.garage().size() == 2 and not get_tree().paused and g.session == null and not g.wanted() and Career.money() >= had - 50000 and Career.money() < had)
			"Sacarlo a plazos": _ok("a plazos y conduciendo (debes %d)" % Outlaw.debt(), Outlaw.debt() > 45000 and Outlaw.held().is_empty() and not get_tree().paused and g.session == null and not g.wanted())
			"Seguir con tu":
				g = await _in_meet_game()
				_ok("en la calle con el otro coche: %s" % g.player.spec.id, g.player.spec.id == "solenne_pico" and int(g.cfg.uid) == 2 and not get_tree().paused and Outlaw.held().size() == 1)
			"Dejarlo allí":
				_ok("en el menú", m.game == null and _top() == "page_home" and Outlaw.held().size() == 1)
	# el depósito, desde el garaje
	await _click("Garaje")
	_layout("garaje con depósito")
	await shot.call("garaje")
	await _click("Depósito municipal")
	_ok("se abre el depósito", _top() == "page_depot")
	_layout("depósito")
	await shot.call("deposito")
	had = Career.money()
	await _click("Sacar por 50.000 Cr")
	for i in 3: await get_tree().process_frame
	_ok("y sale", Outlaw.held().is_empty() and Career.garage().size() == 2 and Career.money() >= had - 50000 and _top() == "page_garage")
	# cerrar con la policía detrás
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Mundo abierto")
	await _click("Salir a la carretera")
	g = await _in_meet_game()
	m.pause()
	m.go(m.outlaw.page_race.bind("callejones"))
	await _click("Apostar 1.000 Cr y correr")
	while not g.ready_to_run or m._loading: await get_tree().process_frame
	g.police.hunt(2.3, "Carrera ilegal")
	for i in 30: await get_tree().physics_frame
	m.pause()
	await _click("Salir al menú")
	for i in 10: await get_tree().process_frame
	_ok("salir con ellos detrás: incautado, y se avisa", Outlaw.held().size() == 1 and _controls(m.layer).size() > 0 and m.find_children("*", "Label", true, false).any(func(x: Label) -> bool: return x.text.begins_with("Te han incautado el coche")))
	Outlaw.rig = {}
	print("RESULTADO ILEGALES: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


func _top() -> String: return "" if m.stack.is_empty() else String(m.stack[-1].get_method())


func _in_meet_game() -> Roam:
	while m.game == null or not m.game.ready_to_run or m._loading: await get_tree().process_frame
	for i in 10: await get_tree().process_frame
	return m.game


func _park_in(g: Roam, x: Meet) -> void:
	x._done = false
	g.player.place(x.hub.translated(Vector3(0, 0.05, 0)))
	await _wait(func() -> bool: return m.stack.size() > 0, 8.0)
	for i in 3: await get_tree().process_frame


func _reopen(x: Meet, i := -1) -> void:
	m.stack = [m.meets.page_list]
	m._rebuild()
	if i >= 0:
		m.meets._look(i)
		m.go(m.meets.page_car)
	await get_tree().process_frame


func _meet_state(g: Roam) -> int:
	var h := HoodKit.of(m.meets.target() as Car) if m.meets.cam and m.meets.target() is Car else null
	return hash([m.stack.map(func(c: Callable) -> String: return c.get_method()), m.meets.sel, m.meets._say, m.meets._asked, m.meets._rev >= 0.0, h != null and h.target > 0.5, m.meets._up.keys(), var_to_str(Goals.state()), Career.money(), g.held, m.game == null, m._loading != null])


func _meet_pages(g: Roam, x: Meet) -> void:
	var w := {}      # uno que venda, uno que cambie, uno que corra y uno que nada
	for i in x.guests.size():
		for k in ["sells", "swaps", "races"]: if x.guests[i][k] and not w.has(k): w[k] = i
	print("  ", x.title(), ": ", x.guests.size(), " coches, ", w)
	var pages := [["quedada", func() -> void: _reopen(x)], ["tu coche", func() -> void:
		_reopen(x)
		m.go(m.meets.page_mine)], ["concurso", func() -> void:
		_reopen(x)
		m.go(m.meets.page_contest)]]
	for k in w: pages.append(["coche " + k, func() -> void: _reopen(x, w[k])])
	if w.has("sells"): pages.append(["precio", func() -> void:
		_reopen(x, w.sells)
		m.go(m.meets.page_deal)])
	if w.has("swaps"): pages.append(["cambio", func() -> void:
		_reopen(x, w.swaps)
		m.go(m.meets.page_swap)])
	if w.has("races"): pages.append(["pique", func() -> void:
		_reopen(x, w.races)
		m.go(m.meets.page_duel)])
	for p in pages:
		p[1].call()
		for i in 3: await get_tree().process_frame
		_layout(p[0])
		_clipped(p[0])
		var cnt := _controls(m.layer).size()
		var off := 0
		for i in cnt:
			p[1].call()
			await get_tree().process_frame
			var cs := _controls(m.layer)
			if i >= cs.size(): continue
			var c: Control = cs[i]
			var nm := _name(c)
			if nm in ["Ir a la recta", "Volver a conducir", "Modo foto"] or nm.begins_with("Comprar por") or nm.begins_with("Cerrar el cambio") or nm.begins_with("Participar"): continue      # se prueban aparte
			if c is Button and _current_topic(c): continue
			if c.disabled:
				off += 1
				if nm == "": _ok("botón apagado sin motivo en " + p[0], false)
				continue
			var before := _meet_state(g)
			c.pressed.emit()
			for j in 2: await get_tree().process_frame
			n += 1
			if _meet_state(g) == before: _ok("sin efecto: %s / %s" % [p[0], nm], false)
		print("%-14s %d controles, %d apagados con su motivo" % [p[0], cnt, off])
	# concurso de verdad
	_reopen(x)
	var money := Career.money()
	await _click("Concurso de estilo")
	await _click("Participar con tu")
	_ok("concurso votado: quedas %dº y cobras %d" % [int(m.meets._res.pos) + 1, Career.money() - money], _has("VOTOS") and _has("%dº  Tú" % (int(m.meets._res.pos) + 1)) and Career.money() - money >= int(m.meets._res.money))
	_layout("votos")
	_clipped("votos")
	await _click("Volver")
	_ok("solo se concursa una vez", _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text.begins_with("Concurso de estilo: quedaste")))
	# foto desde la quedada y vuelta
	await _click("Modo foto")
	_ok("modo foto en la quedada", _top() == "page" and m.photo.cam != null and m.photo.cam.current)
	m.back()
	for i in 3: await get_tree().process_frame
	_ok("al cerrar la foto vuelve la cámara de la quedada", _top() == "page_list" and m.meets.cam.current)
	# un acelerón
	_reopen(x, w.get("races", 0))
	await _click("Que lo haga sonar")
	var top := 0.0
	var c0: Car = x.cars[m.meets.sel]
	for i in 420:
		await get_tree().process_frame
		top = maxf(top, c0.rpm() if x.cars[m.meets.sel].audio else 0.0)
	_ok("sube a %d vueltas y se apaga solo" % roundi(top), top > c0.spec.redline * 0.6 and c0.audio == null)
	# salir
	_reopen(x)
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	Input.parse_input_event(ev)
	for i in 5: await get_tree().process_frame
	_ok("con atrás se vuelve a conducir", m.stack.is_empty() and not g.held and m.meets.cam == null and g.rig.cam.current and not x.quiet)
	for i in 60: await get_tree().process_frame
	_ok("no se vuelve a abrir sola", m.stack.is_empty())
	m.pause()
	for i in 3: await get_tree().process_frame
	_layout("pausa con quedada")
	await _click("Quedada: ")
	_ok("se entra desde la pausa", _top() == "page_list" and not get_tree().paused and m.meets.cam.current)
	m.resume()
	for i in 3: await get_tree().process_frame
	# mapa
	m.open_map()
	for i in 3: await get_tree().process_frame
	var l := g.meets.list()
	_ok("el mapa enseña %d quedadas" % l.size(), l.size() == 3 and m.roam._map.icons.filter(func(q: Array) -> bool: return q[1] == "meet").size() == 3)
	m.roam.pick(l[1], true)
	await get_tree().process_frame
	_layout("mapa meet")
	await _click("Viajar")
	await _in_meet_game()
	_ok("viajar lleva a la puerta de la otra", g.meets.live.values().any(func(q: Meet) -> bool: return q.o.key == l[1].o.key and q.near() < 90.0))


func _current_topic(c: Button) -> bool:
	return {"¿Qué le has hecho?": "hecho", "¿Corre mucho?": "corre", "¿Lo vendes?": "venta"}.get(c.text, "-") == m.meets._asked


## Textos de botones que no caben en su botón
func _clipped(title: String) -> void:
	for c in _controls(m.layer):
		if c is Button and c.text != "" and not c.clip_text:
			var w: float = c.get_theme_font("font").get_string_size(c.text, 0, -1, c.get_theme_font_size("font_size")).x
			if w > c.size.x + 1.0: _ok("no cabe en %s: %s" % [title, c.text], false)
	for p in m.layer.get_children(): if p is PanelContainer:
		for l in p.find_children("*", "Label", true, false):
			var r: Rect2 = l.get_global_rect()
			if r.size.x > 0.0 and (r.end.x > p.get_global_rect().end.x + 1.0): _ok("se sale en %s: %s" % [title, l.text], false)


func _meet_deals(g: Roam, x: Meet) -> void:
	var o := x.o
	var i := -1
	for k in x.guests.size(): if x.guests[k].sells and i < 0 and Meets.cannot_buy(x.guests[k], o) == "": i = k
	if i < 0:
		x.guests[0].sells = true
		i = 0
	var w: Dictionary = x.guests[i]
	_reopen(x, i)
	await _click("Hablar del precio")
	_layout("precio")
	for k in 3: await _click("−5 %") if Meets.haggles(w, o) == k and Meets.price(w, o) == int(w.ask) else null
	_ok("regateo: pedía %d, queda en %d tras %d intentos" % [w.ask, Meets.price(w, o), Meets.haggles(w, o)], Meets.haggles(w, o) > 0 and not (Meets.haggles(w, o) == 3 and _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "−5 %")))
	var money := Career.money()
	var n0 := Career.garage().size()
	await _click("Comprar por")
	_ok("comprado por %d" % (money - Career.money()), Career.garage().size() == n0 + 1 and money - Career.money() == Meets.price(w, o) and _top() == "page_closed")
	_layout("trato hecho")
	await _click("Mandarlo al garaje")
	_ok("el sitio queda vacío y sale como tuyo", x.cars[i] == null and _top() == "page_list" and _has("Ya es tuyo"))
	_reopen(x, i)
	await get_tree().process_frame
	_ok("la ficha del que ya no está no rompe nada", _top() == "page_car" and not _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text.begins_with("Hablar")))
	# cambio: se va el tuyo y sales con el otro
	var s := -1
	for k in x.guests.size(): if k != i and x.cars[k] and s < 0: s = k
	var q: Dictionary = x.guests[s]
	q.swaps = true
	var me := m.meets.mine() as Dictionary
	SaveGame.data.money = 5000000
	q.ask = roundi(Career.sell_value(me) * 1.3)
	_ok("cambio posible: %s" % Meets.cannot_swap(q, o, me), Meets.cannot_swap(q, o, me) == "")
	_reopen(x, s)
	await _click("Ofrecer mi coche a cambio")
	_layout("cambio")
	await _click("Cerrar el cambio")
	var got := int(m.meets._bought)
	_ok("cambiado: el tuyo ya no está y el nuevo sí", Career.car(int(me.uid)).is_empty() and not Career.car(got).is_empty() and _top() == "page_closed")
	_ok("solo se puede salir con el nuevo", not _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text.begins_with("Mandarlo")))
	await _click("Salir conduciéndolo")
	for k in 3: await get_tree().process_frame
	g = await _in_meet_game()
	_ok("sales con el %s, en la misma quedada" % g.player.spec.model, g.player.spec.id == q.car.id and int(g.cfg.uid) == got and g.meets.here(120.0) != null and m.meets.cam == null)
	x = g.meets.here(120.0)
	_ok("los dos sitios siguen vacíos", x.cars.filter(func(c: Variant) -> bool: return c == null).size() == 2)
	# venta: se fuerza un pretendiente buscando uno entre todas las noches
	await _park_in(g, x)
	var mine: Dictionary = m.meets.mine()
	for k in 4000:
		if not Meets.suitor(x.o, mine).is_empty(): break
		x.o.seed = int(x.o.seed) + 1
	if Meets.suitor(x.o, mine).is_empty(): print("  (este coche no tiene quien lo quiera)")
	else:
		var offer := int(Meets.suitor(x.o, mine).offer)
		_reopen(x)
		await _row("puntos de estilo")
		_ok("la oferta sale en tu ficha", _top() == "page_mine" and _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text == "Aceptar la oferta"))
		money = Career.money()
		await _click("Aceptar la oferta")
		_layout("vender")
		await _click("Vender por")
		for k in 3: await get_tree().process_frame
		g = await _in_meet_game()
		_ok("vendido por %d y sigues con el otro (%s)" % [Career.money() - money, g.player.spec.model], Career.money() - money == offer and Career.car(int(mine.uid)).is_empty() and int(g.cfg.uid) == int(Career.current().uid))


func _meet_duel(g: Roam, x: Meet) -> void:
	var i := -1
	for k in x.guests.size(): if x.guests[k].races and i < 0: i = k
	if i < 0:
		x.guests[0].races = true
		i = 0
	var w: Dictionary = x.guests[i]
	var o := x.o
	var prize := Meets.duel_prize(w, g.player.spec)
	for round_ in 2:
		if round_ == 0:
			_reopen(x, i)
			await _click("Picarse en la recta")
			_layout("ficha del pique")
			await _click("Ir a la recta")
		else: await _click("Revancha")
		for k in 3: await get_tree().process_frame
		g = await _in_meet_game()
		var s := g.session as MeetDrag
		_ok("en la recta con %s y su %s" % [s.rival.who, s.cars[1].spec.model if s.cars[0] == g.player else s.cars[0].spec.model], g.cars.size() == 2 and g.cars.any(func(c: Car) -> bool: return c != g.player and c.spec.id == w.car.id and c.driver_name == w.who) and not g.held and m.stack.is_empty())
		_ok("frente a frente: %.1f m" % g.cars[0].global_position.distance_to(g.cars[1].global_position), g.cars[0].global_position.distance_to(g.cars[1].global_position) < 9.0)
		if round_ == 0:      # volver a empezar desde la pausa
			m.pause()
			for k in 3: await get_tree().process_frame
			await _click("Volver a empezar")
			for k in 3: await get_tree().process_frame
			g = await _in_meet_game()
			_ok("volver a empezar monta otro pique", g.session is MeetDrag and g.session != s)
			s = g.session
		s._give_ai(g.player, 1.0, 0.6, 0.95, 3)
		s.ai[g.player].home_bias = s.road.lane_of(s.cars.find(g.player))
		s.ai[s.cars[1 - s.cars.find(g.player)]].skill = 0.2
		var fame := Meets.fame()
		var money := Career.money()
		await _wait(func() -> bool: return m.stack.size() > 0, 90.0)
		for k in 3: await get_tree().process_frame
		_ok("resultado: %s" % s.result, m.stack.size() == 1 and _top() == "page_results" and _has("402 metros") and _has("Fama") != (round_ == 1))
		_layout("resultado del pique")
		_clipped("resultado del pique")
		if round_ == 0: _ok("se paga lo prometido y sube la fama", (Career.money() - money >= prize if s.result.won else Career.money() == money) and Meets.fame() > fame)
		else: _ok("la revancha no paga", Career.money() == money and Meets.fame() == fame)
	await _click("Volver a la quedada")
	for k in 3: await get_tree().process_frame
	g = await _in_meet_game()
	_ok("de vuelta en la quedada, sin carrera", g.session == null and g.meets.live.has(o.key) and g.meets.here(120.0) != null and m.stack.is_empty())


## La pista de aceleración por los menús: banco, pasada desde Competiciones, papel, torneo, abandonar y el círculo del mapa
func _drag_flow(pics: String) -> void:
	RenderingServer.render_loop_enabled = false
	var shot := func(nm: String) -> void:
		if pics == "": return
		RenderingServer.render_loop_enabled = true
		await _snap(pics, "drag_" + nm, 6)
		RenderingServer.render_loop_enabled = false
	var has := func(t: String) -> bool: return _controls(m.layer).any(func(c: Control) -> bool: return c is Button and c.text.begins_with(t)) or m.find_children("*", "Label", true, false).any(func(x: Label) -> bool: return x.is_visible_in_tree() and x.text.begins_with(t))
	SaveGame.new_game()
	Settings.data.cloud_asked = true
	Settings.data.quality = 0 if pics == "" else 1
	Settings.data.drag_pedal = 0
	Settings.data.free_police = 0
	SaveGame.data.money = 300000
	var uid := Career.buy("kessin_340c", 5)
	m.stack = [m.page_home]
	m._rebuild()
	# banco de potencia, desde el taller
	m.garage.tab = 1
	m.go(m.garage.page_workshop.bind(uid))
	await _click("Banco de potencia")
	_ok("se abre el banco", _top() == "page_dyno")
	await _click("Medir en los rodillos")
	for i in 200: await get_tree().process_frame
	await shot.call("midiendo")
	_ok("mientras mide, gira y dibuja", m.drag._busy and m.drag._spin > 10.0)
	for i in 260: await get_tree().process_frame
	_ok("resultado en pantalla", not m.drag._busy and has.call("Llega a las ruedas") and DynoGraph.last.has(uid))
	var had := Career.money()
	await _click("Montar centralita programable")
	for i in 3: await get_tree().process_frame
	_ok("centralita pagada y con mandos", Career.money() < had and has.call("CENTRALITA") and Career.upgrade_level(Career.car(uid), "ecu") == 1)
	Career.set_upgrade(uid, "nitro", 2)
	for q in VehicleSpec.MAP: Drag.set_map(uid, q[0], int(q[2]))
	m._rebuild()
	for i in 3: await get_tree().process_frame
	_ok("avisa de que va pasado de rosca", has.call("Pasado de rosca"))
	await _click("Medir en los rodillos")
	for i in 440: await get_tree().process_frame
	_layout("banco con dos mediciones")
	await shot.call("banco")
	_ok("se compara con la anterior", DynoGraph.last[uid].size() == 2 and DynoGraph.last[uid][0].cv > DynoGraph.last[uid][1].cv + 3.0)
	Career.car(uid).map = {}
	# desde Competiciones
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Competiciones")
	await _click("Aceleración")
	for i in 3: await get_tree().process_frame
	_layout("competiciones, aceleración")
	await shot.call("competiciones")
	await _click("201 metros")
	var g := await _in_meet_game()
	while not g.ready_to_run or m._loading: await get_tree().process_frame
	var s := g.session as DragSession
	_ok("en la pista, sin rival y con cronómetro", s != null and s.to == 2 and s.foe == null and m.stack.is_empty() and not get_tree().paused)
	for i in 100: await get_tree().physics_frame
	Input.action_press("gas")
	for i in 50: await get_tree().physics_frame
	await shot.call("quemando")
	m.pause()
	for i in 2: await get_tree().process_frame
	_ok("la pausa deja repetir y salir", has.call("Repetir la pasada") and has.call("Salir de la pista"))
	_layout("pausa en la pista")
	m.resume()
	await _strip_run(g, 0.0, shot)
	for i in 5: await get_tree().process_frame
	_ok("sale el papel con los tiempos", _top() == "page_results" and has.call("Reacción") and has.call("Otra pasada"))
	_layout("papel de una pasada")
	await shot.call("papel")
	_ok("y la marca se apunta", Drag.best_of(Career.car(uid), 2).size() == 2 and int(Drag.data().runs) == 1)
	await _click("Otra pasada")
	for i in 5: await get_tree().process_frame
	while not g.ready_to_run or m._loading: await get_tree().process_frame
	_ok("otra pasada, otra vez en la zona de ruedas", g.session is DragSession and g.session != s and (g.session as DragSession).step == DragSession.Step.BURN and not get_tree().paused)
	m.pause()
	await _click("Salir de la pista")
	for i in 5: await get_tree().process_frame
	_ok("salir deja el coche en la calle", g.session == null and not get_tree().paused)
	# torneo
	m.pause()
	m.go(m.drag.page_strip)
	for i in 3: await get_tree().process_frame
	_layout("pista, desde el mundo abierto")
	had = Career.money()
	var k := Drag.class_for(Drag.guess(Career.car(uid)))
	await _click("Entrar\n" + Career.fmt(int(Drag.CLASSES[k][2])))
	var ms := Time.get_ticks_msec()
	while Drag.cup().is_empty() and Time.get_ticks_msec() - ms < 20000: await get_tree().process_frame
	print("     cuadro en %d ms, ocupado %s" % [Time.get_ticks_msec() - ms, m.drag._busy])
	for i in 3: await get_tree().process_frame
	_ok("inscrito y con cuadro", not Drag.cup().is_empty() and Career.money() == had - int(Drag.CLASSES[k][2]) and has.call("Correr: cuartos"))
	_layout("torneo en marcha")
	await shot.call("torneo")
	await _click("Correr: cuartos")
	for i in 5: await get_tree().process_frame
	while not g.ready_to_run or m._loading: await get_tree().process_frame
	s = g.session as DragSession
	_ok("contra su rival", s.foe != null and s.match_ and s.foe.driver_name == Drag.foe().name)
	await _strip_run(g, 0.0, shot)
	for i in 5: await get_tree().process_frame
	_ok("papel del duelo: %s" % s.why, _top() == "page_results" and has.call("Gana" if not s.victory else "¡Has ganado!"))
	_layout("papel de un duelo")
	await shot.call("duelo")
	# en marcha otra eliminatoria: si se abandona con el semáforo puesto, se pierde
	if Drag.cup().is_empty(): Drag.enter(k, uid, 5)
	m.go(m.drag.page_strip)
	for i in 2: await get_tree().process_frame
	await _click("Correr: %s" % Drag.ROUNDS[int(Drag.cup().round)].to_lower())
	for i in 5: await get_tree().process_frame
	while not g.ready_to_run or m._loading: await get_tree().process_frame
	s = g.session as DragSession
	m.pause()
	for i in 2: await get_tree().process_frame
	_ok("antes del semáforo se puede salir sin perder", has.call("Salir de la pista") and not has.call("Repetir la pasada"))
	m.resume()
	Input.action_press("gas")
	while s.step < DragSession.Step.TREE and s.clock < 60.0:
		await get_tree().physics_frame
		if s.step != DragSession.Step.BURN: Input.action_release("gas")
	m.pause()
	for i in 2: await get_tree().process_frame
	_ok("con el semáforo, avisa", has.call("Abandonar y perder la eliminatoria"))
	await _click("Abandonar y perder la eliminatoria")
	for i in 5: await get_tree().process_frame
	_ok("abandonar es perderla", Drag.cup().is_empty() and g.session == null)
	# el mapa y el círculo
	m.pause()
	m.go(m.roam.page_map)
	for i in 3: await get_tree().process_frame
	m.roam.pick(Drag.place(), true)
	for i in 3: await get_tree().process_frame
	_layout("mapa, pista de aceleración")
	await shot.call("mapa")
	_ok("está en el mapa", has.call("Entrar"))
	m.stack.clear()
	m.resume()
	var away: Transform3D = g._lane_pose(g.net.edges[210], 900.0)
	for x: Transform3D in [away, Drag.spot().translated(Vector3(0, 0.2, 0))]:
		m.roam_travel(x)
		for i in 3: await get_tree().process_frame
		while not g.ready_to_run or m._loading: await get_tree().process_frame
	for i in 240:
		await get_tree().process_frame
		if get_tree().paused: break
	_ok("pararse en el círculo abre la pista", get_tree().paused and _top() == "page_strip")
	print("RESULTADO PASADA: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)


## Lleva una pasada con el pedal del gas, como un jugador: quema ruedas, espera y sale «late» segundos después del verde
func _strip_run(g: Roam, late: float, shot: Callable) -> void:
	var s := g.session as DragSession
	var t := 0.0
	var seen := {}
	while s.state != RaceSession.State.FINISHED and s.clock < 90.0:
		await get_tree().physics_frame
		if s.step >= DragSession.Step.TREE and s.green: t += 1.0 / Engine.physics_ticks_per_second
		if s.step == DragSession.Step.BURN or (s.step >= DragSession.Step.TREE and s.green and t >= late): Input.action_press("gas")
		else: Input.action_release("gas")
		if s.amber == 2 and not seen.has("a"):
			seen.a = 1
			await shot.call("arbol" + ("_duelo" if s.foe else ""))
		if g.player.speed > 30.0 and not seen.has("v"):
			seen.v = 1
			await shot.call("lanzado" + ("_duelo" if s.foe else ""))
	Input.action_release("gas")


# --- Hablar con la gente ---------------------------------------------------------------------------------------------------
## Partes: gente, cuentos (personajes), retos, recta (el reto de 402 metros entero) y fotos
func _talk_flow(what: String) -> void:
	SaveGame.new_game()
	SaveGame.data.money = 90000
	Career.buy("hoshiro_kanna", 5)
	Settings.data.quality = 0 if what != "fotos" else 1
	if what == "fotos": RenderingServer.render_loop_enabled = false      # hace falta --fixed-fps
	m.stack = [m.page_home]
	m._rebuild()
	await _click("Mundo abierto")
	await _click("Salir a la carretera")
	var g := await _in_meet_game()
	var s := g.street
	var on_foot := func(p: Vector3) -> void:
		if p.distance_to(g.me()) > 120.0:
			g.foot.home()
			await g.travel(Transform3D(Basis(), p + Vector3(6, 0.6, 5)))
			g.player.input.handbrake = 1.0
			for i in 70: await get_tree().physics_frame
		if not g.foot.on:
			g.player.linear_velocity = Vector3.ZERO
			g.foot.toggle()
			for i in 130: await get_tree().physics_frame
		g.foot.body.place(s._ground(p + Vector3(1.6, 0, 0.6)), 0.0)
		s.step(true)
		for i in 20: await get_tree().physics_frame
	var folk := func(want: String, n: int) -> People.Person:
		var p := g.me() + Vector3(0, 0, -2.0)
		var w := s._stand(Vector3(p.x, s._ground(p).y, p.z), 0.0, Avatar.random(g.people._rng))
		w.block = 0
		w.who = StreetTalk.person(n)
		for i in 4000:
			if StreetTalk.person(n + i).want == want:
				w.who = StreetTalk.person(n + i)
				break
		return w
	var pages := []
	if what in ["gente", "fotos"]:
		await on_foot.call(Vector3(60, g.people.ground_y(1019.0), 1019.0))
		_ok("a pie en la acera", g.foot.state == OnFoot.WALK)
		for want in ["reto", "correr", "perdido", "llevar", "foto", "consejo"]: pages.append([want, func() -> void:
			s.drop()
			if g.jobs.on(): g.jobs.fail("", true)
			s._greet(folk.call(want, 5), {})])
		pages.append(["quiosco", func() -> void:
			var w: People.Person = folk.call("consejo", 9)
			w.who = {"shop": true, "who": "Olalla"}
			s._greet(w, {})])
		pages.append(["pausa", func() -> void:
			m.talk.close()
			m.pause()])
		pages.append(["vestirse", func() -> void:
			m.pause()
			m.go(m.avatar.page)])
		if what == "fotos": pages.append(["fotografía", func() -> void:
			m.pause()
			m.go(m.photo.page)])
		pages.append(["banco", func() -> void:
			g.foot.sit(g.foot.pos(), 0.0)
			m.talk.enter({"kind": "bench"})])
		var f: Dictionary = s.finds[0]
		s._cover(f)
		while f.node == null:
			await get_tree().process_frame
			s._cover(f)
		pages.append(["hallazgo", func() -> void:
			g.foot.begin_talk(g.me() + Vector3(0, 0.6, -4), true)
			m.talk.enter({"kind": "find", "find": f})])
		pages.append(["encargo", func() -> void:
			var w: People.Person = folk.call("consejo", 11)
			s._greet(w, g.jobs.offers.filter(func(o: Dictionary) -> bool: return o.kind == "viaje")[0])])
	if what in ["cuentos", "fotos"]:
		for c in StreetTalk.CAST:
			for st in ["nuevo", "en marcha", "hecho", "fin"] if what == "cuentos" else ["nuevo"]: pages.append(["%s %s" % [c.id, st], func() -> void:
				var q := StreetTalk.step_of(c.id)
				q.step = 3 if st == "fin" else 0
				q.on = st in ["en marcha", "hecho"]
				q.base = 0
				if st == "hecho":
					for k in 6: StreetTalk.state().met["x%d" % k] = 1
				var w: People.Person = folk.call("consejo", 3)
				s._dress(w, c.look)
				w.who = {"cast": c.id, "who": c.who}
				s._greet(w, {})])
	if what in ["retos", "recta", "fotos"]:
		for k in ["meta", "sigue", "recta"]:
			var f: Dictionary = s.foes.filter(func(q: Dictionary) -> bool: return q.kind == k)[0]
			pages.append(["reto " + k, func() -> void:
				var w: People.Person = folk.call("consejo", 4)
				w.who = {"foe": f.i, "who": f.who}
				s._greet(w, {})])
		await on_foot.call(s.foes[0].pos)
	if what == "recta":
		var f: Dictionary = s.foes.filter(func(q: Dictionary) -> bool: return q.kind == "recta")[0]
		pages[2][1].call()
		await _wait(func() -> bool: return m.stack.size() > 0)
		var stakes := StreetTalk.stakes(g.player.spec)
		var before := Career.money()
		await _click("Me juego %s" % Career.fmt(stakes[1]))
		_ok("la apuesta se paga al aceptar", Career.money() == before - int(stakes[1]))
		await _wait(func() -> bool: return m._loading == null and g.session is StreetDrag and g.ready_to_run, 40.0)
		_ok("en la recta contra %s" % f.who, g.session is StreetDrag and g.cars.size() == 2 and g.foot.state == OnFoot.CAR)
		var c := g.session as StreetDrag
		c._give_ai(g.player, 1.0, 0.6, 0.95, 3)
		c.ai[g.player].home_bias = c.road.lane_of(c.cars.find(g.player))
		c.ai[c.cars[1 - c.cars.find(g.player)]].skill = 0.2
		await _wait(func() -> bool: return m.stack.size() > 0, 90.0)
		for i in 3: await get_tree().process_frame
		_ok("sale el resultado: %s" % str(c.result), _top() == "page_results" and c.result.size() > 0)
		_layout("resultado")
		_clipped("resultado")
		_ok("ese retador ya no está", StreetTalk.beaten(int(f.ed), int(f.i)))
		await _click("Seguir conduciendo")
		_ok("de vuelta en la carretera", g.session == null and m.stack.is_empty())
		print("RESULTADO CHARLA recta: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)
		return
	var state := func() -> int: return hash([m.stack.map(func(c: Callable) -> String: return c.get_method()), m.talk._say, m.talk._fact.size(), m.talk.q.get("kind", ""), str(g.dest), s.bet.get("kind", ""), Career.money(), s.wake > 100.0, g.foot.state, roundi(g.atmo.hour * 4.0), g.held, g.jobs.phase, m.talk._busy, str(StreetTalk.state().cast), str(SaveGame.data.get("avatar")), str(g.player.global_position.snappedf(1.0))])
	var reset := func(p: Array) -> void:
		await _wait(func() -> bool: return not m.talk._busy and not m._loading, 10.0)
		if g.session: g.end_race()
		if g.replay and g.replay.on: g.replay.close()      # la repetición abierta desde la pausa
		s.clear()
		m.stack.clear()
		m.talk.q = {}
		g.held = false
		get_tree().paused = false
		for f in s.foes: f.beat = false
		StreetTalk.state().beat = [-1, []]
		if g.foot.state == OnFoot.CAR:
			g.player.input.handbrake = 1.0
			g.player.linear_velocity = Vector3.ZERO
			g.foot.toggle()
			await _wait(func() -> bool: return g.foot.state == OnFoot.WALK, 3.0)
		if g.foot.state in [OnFoot.TALK, OnFoot.SIT]:
			g.foot.end_talk()
			g.foot.stand_up()
		for w in g.people.folk.duplicate(): if w.tag == StreetLife.TAG or w.tag == 5: g.people.folk.erase(w)
		for q in s.cast: q.who = null
		p[1].call()
		for i in 3: await get_tree().process_frame
	if _only != "": pages = pages.filter(func(p: Array) -> bool: return _only in p[0])
	for p in pages:
		await reset.call(p)
		if m.stack.is_empty():
			_ok("no se abre " + p[0], false)
			continue
		_layout(p[0])
		_clipped(p[0])
		if what == "fotos":
			for i in 50: await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for i in 4: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_pics, String(p[0]).replace(" ", "_")])
			RenderingServer.render_loop_enabled = false
			continue
		var cnt := _controls(m.layer).size()
		var off := 0
		for i in cnt:
			if i: await reset.call(p)
			var cs := _controls(m.layer)
			if i >= cs.size():
				_ok("la página cambia de botones: " + p[0], false)
				continue
			var c: Control = cs[i]
			var nm := _name(c)
			if c.disabled:
				off += 1
				if nm == "": _ok("botón apagado sin motivo en " + p[0], false)
				continue
			var before: int = state.call()
			if nm == "Salir al menú" or c is Button and _is_current(c, p[0]): continue      # salir se prueba en los demás recorridos
			if c is OptionButton: c.item_selected.emit(1 - mini(1, c.selected))
			else: c.pressed.emit()
			for j in 3: await get_tree().process_frame
			n += 1
			if state.call() == before: _ok("sin efecto: %s / %s" % [p[0], nm], false)
			elif m.stack.size():
				_layout("%s / %s" % [p[0], nm])
				_clipped("%s / %s" % [p[0], nm])
				# lo que ofrece también se pulsa: aceptar cada apuesta
				if m.talk._fact.size():
					var more := _controls(m.layer).filter(func(z: Control) -> bool: return z is Button and not z.disabled and (z.text.begins_with("Me juego") or z.text.begins_with("Venga") or z.text.begins_with("Acepto")))
					if more.is_empty(): _ok("nada que aceptar en %s" % p[0], false)
					else:
						more[-1].pressed.emit()
						await _wait(func() -> bool: return not m.talk._busy and m.stack.is_empty(), 4.0)
						for j in 6: await get_tree().process_frame
						_ok("%s: en marcha «%s»" % [p[0], s.bet.get("kind", "encargo" if g.jobs.on() else "")], m.stack.is_empty() and not g.held and (s.bet.size() > 0 or g.jobs.on()) and g.foot.state != OnFoot.TALK)
		print("%-18s %d controles, %d apagados con su motivo" % [p[0], cnt, off])
	print("RESULTADO CHARLA %s: " % what, "TODO CORRECTO, %d botones" % n if fails == 0 else "%d FALLOS" % fails)
