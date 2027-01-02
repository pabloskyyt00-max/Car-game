class_name PadNav
extends Control
## Los menús con mando: mueve la selección (repite al mantener), cambia de pestaña, gira y acerca la vista 3D, maneja el mapa,
## lleva un cursor por la chapa en el taller y enseña abajo qué hace cada botón.
const WAIT := 0.36
const EVERY := 0.085
const DIRS := {"UP": [Vector2.UP, "ui_up"], "DOWN": [Vector2.DOWN, "ui_down"], "LEFT": [Vector2.LEFT, "ui_left"], "RIGHT": [Vector2.RIGHT, "ui_right"]}
var m: Control
var osk: Osk
var cursor := Vector2.ZERO
var _was := {}
var _next := {}                    ## dirección -> segundos hasta la siguiente repetición
var _hints := []
var _sig := ""
var _tooling := false
var _accept := false
var _bye := 0.0


func _init(main: Control) -> void:
	m = main


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 50
	PlayerInput.pad_plugged.connect(_plugged)
	PlayerInput.device_changed.connect(func(k: String) -> void:
		if k == "mando" and active(): _wake()
		queue_redraw())


func _plugged(n: String, on: bool) -> void:
	if on:
		m.toast(Loc.t("Mando conectado · ") + n)
		return
	m.toast("Se ha desconectado el mando")
	if m.game and m.game.ready_to_run and m.stack.is_empty() and not m.game.online: m.pause()


func active() -> bool:
	return m.layer != null and m.stack.size() > 0 and m._loading == null


func _btn(b: int) -> bool:
	return PlayerInput.pads().any(func(d: int) -> bool: return Input.is_joy_button_pressed(d, b as JoyButton))


func _axis(a: int) -> float:
	var v := 0.0
	for d in PlayerInput.pads():
		var x := Input.get_joy_axis(d, a as JoyAxis)
		if absf(x) > absf(v): v = x
	return v


func _stick(a: int) -> Vector2:
	var v := Vector2(_axis(a), _axis(a + 1))
	var l := v.length()
	return Vector2.ZERO if l < 0.18 else v / l * minf(1.0, (l - 0.18) / 0.78)


## Solo el instante en que se pulsa. Se lleva la cuenta también fuera de los menús, para que un botón ya pulsado no cuente al abrirlos.
func _edge(k: String, on: bool) -> bool:
	var e: bool = on and not _was.get(k, false)
	_was[k] = on
	return e


func _process(dt: float) -> void:
	var e := {}
	for q in [["A", 0], ["B", 1], ["X", 2], ["Y", 3], ["LB", 9], ["RB", 10], ["START", 6]]: e[q[0]] = _edge(q[0], _btn(q[1]))
	var ls := _stick(0)
	var dirs := {"UP": _btn(11), "DOWN": _btn(12), "LEFT": _btn(13), "RIGHT": _btn(14)}
	var tool_ := _tool_mode()
	if not tool_ and ls.length() > (0.35 if _was.get("LS", false) else 0.5):      # la palanca vale como la cruceta, hacia donde más se incline
		dirs["RIGHT" if ls.x > 0.0 else "LEFT"] = dirs["RIGHT" if ls.x > 0.0 else "LEFT"] or absf(ls.x) > absf(ls.y)
		dirs["DOWN" if ls.y > 0.0 else "UP"] = dirs["DOWN" if ls.y > 0.0 else "UP"] or absf(ls.y) >= absf(ls.x)
		_was["LS"] = true
	else: _was["LS"] = false
	var step := {}
	for k in dirs:
		if _edge(k, dirs[k]):
			step[k] = true
			_next[k] = WAIT
		elif dirs[k]:
			_next[k] = float(_next.get(k, WAIT)) - dt
			if _next[k] <= 0.0:
				_next[k] = EVERY
				step[k] = true
	if _accept and not _btn(0):
		_accept = false
		_send("ui_accept", false)
	if PlayerInput.last_device != "mando" or PlayerInput.capture.is_valid() or not (active() or osk):
		_drop_tool()
		_show([])
		return
	if osk:
		for k in step: osk.move(DIRS[k][0])
		if e.A: osk.press()
		if e.B: osk.close(false)
		if e.X: osk.erase()
		if e.Y: osk.type(" ")
		if e.START: osk.close(true)
		_show([["DPAD", "Mover"], ["A", "Escribir"], ["X", "Borrar"], ["START", "Aceptar"], ["B", "Cancelar"]])
		return
	if m.stack.size() and m.stack[-1] == m.controls.page_test:      # aquí se prueban los botones: ninguno hace nada, salvo B mantenido
		_bye = _bye + dt if _btn(1) else 0.0
		if _bye > 0.8:
			_bye = 0.0
			_send("ui_cancel", true)
		_show([["B", "Mantén pulsado para salir"]])
		return
	for k in step: _move(k)
	if e.A: _press()
	if e.B: _send("ui_cancel", true)
	if e.LB: _tab(-1)
	if e.RB: _tab(1)
	_view(dt, _stick(2), _axis(JOY_AXIS_TRIGGER_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT), e, ls, tool_)
	_legend(tool_)


func _send(a: String, on: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = a
	ev.pressed = on
	ev.strength = 1.0 if on else 0.0
	Input.parse_input_event(ev)
	if on and a != "ui_accept":
		var up := ev.duplicate()
		up.pressed = false
		up.strength = 0.0
		Input.parse_input_event(up)


func _owner() -> Control:
	var o := get_viewport().gui_get_focus_owner()
	return o if o and o.is_visible_in_tree() else null


## Con el mando siempre tiene que haber algo elegido
func _wake() -> void:
	if _owner() == null and m.layer: m.focus_page()


func _popup() -> bool:
	return get_tree().root.get_embedded_subwindows().any(func(w: Window) -> bool: return w.visible)


func _press() -> void:
	if m.stage and m.stage.get("busy") == true:      # hay una animación en marcha: se salta
		_click(true)
		_click(false)
		return
	var o := _owner()
	if o == null and not _popup():
		_wake()
		return
	if o is LineEdit:
		osk = Osk.new(o, self)
		add_child(osk)
		return
	_accept = true
	_send("ui_accept", true)


static func _box(c: Control) -> ScrollContainer:
	var p := c.get_parent()
	while p and not p is ScrollContainer: p = p.get_parent()
	return p


## A dónde se va desde un control en una dirección. El del motor confunde un botón ancho de abajo con lo que hay al lado.
static func neighbor(c: Control, l: Array[Control], d: Vector2) -> Control:
	var a := c.get_global_rect()
	var sc := _box(c)
	var best: Control = null
	var bs := INF
	var hor := d.x != 0.0
	var seen := a.intersection(sc.get_global_rect()) if sc else a      # para salir de una lista se mide desde su borde
	if sc and (seen.size.x < 2.0 or seen.size.y < 2.0): seen = Rect2(a.position.clamp(sc.get_global_rect().position, sc.get_global_rect().end), Vector2.ZERO)
	for q in l:
		if q == c: continue
		var r := q.get_global_rect()
		var s2 := _box(q)
		var same: bool = sc != null and s2 == sc
		if s2 and not same:      # de otra lista solo cuenta lo que se ve
			r = r.intersection(s2.get_global_rect())
			if r.size.x < 2.0 or r.size.y < 2.0: continue
		var f := a if same else seen
		var along: float
		var gap: float
		var off: float
		if hor:
			along = r.position.x - f.end.x if d.x > 0.0 else f.position.x - r.end.x
			gap = maxf(0.0, maxf(r.position.y - f.end.y, f.position.y - r.end.y))
			off = absf(r.get_center().y - f.get_center().y)
		else:
			along = r.position.y - f.end.y if d.y > 0.0 else f.position.y - r.end.y
			gap = maxf(0.0, maxf(r.position.x - f.end.x, f.position.x - r.end.x))
			off = absf(r.get_center().x - f.get_center().x)
		if along < -6.0: continue
		var score := maxf(0.0, along) + gap * (6.0 if hor else 2.0) + off * 0.12 + (0.0 if same or sc == null else 4000.0)
		if score < bs:
			bs = score
			best = q
	return best


func _move(k: String) -> void:
	if _popup():
		_send(DIRS[k][1], true)
		return
	var o := _owner()
	if o == null:
		_wake()
		return
	if o is HSlider and k in ["LEFT", "RIGHT"]:
		_send(DIRS[k][1], true)
		return
	var q := neighbor(o, m.focusables(m.layer), DIRS[k][0])
	if q: q.grab_focus()
	elif k in ["UP", "DOWN"]: _scroll(90.0 if k == "DOWN" else -90.0)      # no hay más botones: se desplaza el texto


## Las flechas del teclado se mueven con el mismo criterio
func _input(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed or not active() or osk or _popup() or PlayerInput.capture.is_valid(): return
	var o := _owner()
	if o == null: return
	for k in DIRS:
		if not ev.is_action_pressed(DIRS[k][1], true): continue
		if k in ["LEFT", "RIGHT"] and (o is LineEdit or o is HSlider): return
		_move(k)
		get_viewport().set_input_as_handled()
		return


func _scroller() -> ScrollContainer:
	var o := _owner()
	while o and o != m.layer:
		if o is ScrollContainer: return o
		o = o.get_parent() as Control
	for s: ScrollContainer in m.layer.find_children("*", "ScrollContainer", true, false): if s.is_visible_in_tree(): return s
	return null


func _scroll(d: float) -> void:
	var s := _scroller()
	if s: s.scroll_vertical += int(d)


## LB y RB cambian de pestaña; donde no hay, saltan varios elementos de la lista
func _tab(d: int) -> void:
	for t in m.layer.find_children("*", "Container", true, false):
		if not t.has_meta("tabs") or not t.is_visible_in_tree(): continue
		var bs: Array = t.get_children().filter(func(b: Node) -> bool: return b is Button and not b.disabled and not b.has_meta("notab"))
		if bs.is_empty(): continue
		var cur := 0
		for i in bs.size(): if bs[i].get_index() == int(t.get_meta("tabs")): cur = i
		bs[posmod(cur + d, bs.size())].pressed.emit()
		return
	for i in 6:
		var o := _owner()
		var q := neighbor(o, m.focusables(m.layer), Vector2.DOWN if d > 0 else Vector2.UP) if o else null
		if q == null: break
		q.grab_focus()


# --- Vista 3D, mapa y taller --------------------------------------------------------------------------
func _tool_mode() -> bool:
	return m.stage is ShopScene and m.game == null and String(m.stage.tool) != ""


func _click(on: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = on
	ev.position = cursor
	m.stage.input(ev)


func _drop_tool() -> void:
	if _tooling and m.stage:
		_click(false)
	_tooling = false


func _view(dt: float, rs: Vector2, lt: float, rt: float, e: Dictionary, ls: Vector2, tool_: bool) -> void:
	var map: Control = m.roam.map_open()
	if map:
		if rs != Vector2.ZERO: m.roam._shift(-rs * dt * 900.0)
		var z := rt - lt
		if absf(z) > 0.15: m.roam._zoom(exp(z * dt * 1.8), map.size * 0.5)
		if e.X: m.roam._tap(map.size * 0.5)
		return
	if m.vinyls.moving():
		if rs != Vector2.ZERO: m.vinyls.nudge(rs * dt * 1.1)
		return
	if m.photo.cam: return      # el modo foto lee las palancas por su cuenta
	if m.game:
		if rs.y != 0.0: _scroll(rs.y * dt * 1400.0)
		return
	if rs != Vector2.ZERO:
		var ev := InputEventMouseMotion.new()
		ev.relative = Vector2(-rs.x, rs.y) * dt * 620.0
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if not tool_ else MOUSE_BUTTON_MASK_RIGHT
		if m.stage and not _tooling: m.stage.input(ev)
		elif m.show3d: m.show3d.rotate_by(ev.relative)
	if tool_:
		if cursor == Vector2.ZERO: cursor = size * Vector2(0.62, 0.45)
		cursor = (cursor + ls * ls.length() * dt * 780.0).clamp(Vector2.ZERO, size)
		var on := rt > 0.35
		if on != _tooling:
			_tooling = on
			_click(on)
		if on:
			var ev := InputEventMouseMotion.new()
			ev.position = cursor
			ev.button_mask = MOUSE_BUTTON_MASK_LEFT
			m.stage.input(ev)
		if lt > 0.35 and not on: _zoom3(1.0 / exp(dt * 1.2) if _btn(JOY_BUTTON_RIGHT_STICK) else exp(dt * 1.2))
		queue_redraw()
		return
	_drop_tool()
	if absf(rt - lt) > 0.15: _zoom3(exp((lt - rt) * dt * 1.4))


func _zoom3(k: float) -> void:
	if m.stage:
		var ev := InputEventMagnifyGesture.new()
		ev.factor = 1.0 / k
		m.stage.input(ev)
	elif m.show3d: m.show3d.zoom(k)


# --- Leyenda ---------------------------------------------------------------------------------------------
func _legend(tool_: bool) -> void:
	var l := []
	if tool_: l = [["LS", "Mover la herramienta"], ["RT", "Usarla"], ["DPAD", "Menú"], ["RS", "Girar"], ["B", "Dejarla"]]
	else:
		l = [["A", "Elegir"]]
		if m.stack.size() > 1 or m.game: l.append(["B", "Volver"])
		if m.layer.find_children("*", "Container", true, false).any(func(c: Node) -> bool: return c.has_meta("tabs")): l.append(["LB", ""]); l.append(["RB", "Pestañas"])
		if m.roam.map_open(): l += [["RS", "Mover el mapa"], ["LT", ""], ["RT", "Acercar"], ["X", "Destino en la cruz"]]
		elif m.photo.cam: l += [["RS", "Girar la cámara"], ["LT", ""], ["RT", "Acercar"]]
		elif m.game == null and m.view3d() and not m.stack[-1] == m.page_editions: l += [["RS", "Girar el coche"], ["LT", ""], ["RT", "Acercar"]]
	_show(l)


func _show(l: Array) -> void:
	var s := str(l, PlayerInput.family() if l.size() else "", size)
	if s == _sig: return
	_sig = s
	_hints = l
	queue_redraw()


func _draw() -> void:
	if _hints.is_empty(): return
	var h := 22.0 if Kit.big() else 28.0
	var f := Kit.font("Bold")
	var fs := int(h * 0.68)
	var w := 0.0
	for q in _hints: w += PadGlyph.width(q[0], h) + (f.get_string_size(Loc.t(q[1]), 0, -1, fs).x + 32.0 if q[1] != "" else 4.0)
	var x := (size.x - w) * 0.5
	var y: float = size.y - m.margin() * 0.5
	draw_style_box(Kit.dbox(Color(0.02, 0.025, 0.033, 0.78), 8), Rect2(x - 16, y - h * 0.5 - 4, w + 14, h + 8))
	var fam := PlayerInput.family()
	for q in _hints:
		var gw := PadGlyph.width(q[0], h)
		PadGlyph.paint(self, Vector2(x + gw * 0.5, y), h, q[0], fam)
		x += gw + 4.0
		if q[1] == "": continue
		draw_string(f, Vector2(x + 4, y + fs * 0.36), Loc.t(q[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Kit.TXT)
		x += f.get_string_size(Loc.t(q[1]), 0, -1, fs).x + 28.0
	if _tool_mode() and PlayerInput.last_device == "mando":
		draw_circle(cursor, 24.0, Color(0, 0, 0, 0.55), false, 6.0, true)
		draw_circle(cursor, 24.0, Kit.ACC if _tooling else Color.WHITE, false, 3.0, true)
		draw_circle(cursor, 3.0, Kit.ACC if _tooling else Color.WHITE, true, -1.0, true)
	var map: Control = m.roam.map_open()
	if map:
		var c := get_global_transform().affine_inverse() * map.get_global_rect().get_center()
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * 7.0, c + d * 22.0, Color(0, 0, 0, 0.7), 6.0, true)
			draw_line(c + d * 7.0, c + d * 22.0, Color.WHITE, 3.0, true)
