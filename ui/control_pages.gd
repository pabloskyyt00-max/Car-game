class_name ControlPages
extends RefCounted
## Ajustes de los mandos: cambiar teclas y botones y ver en directo lo que manda el mando.
const KEYS_ES := {"Space": "Espacio", "Up": "↑", "Down": "↓", "Left": "←", "Right": "→", "Shift": "Mayús", "Ctrl": "Control", "Escape": "Esc", "Enter": "Intro", "Backspace": "Retroceso", "Tab": "Tabulador", "CapsLock": "Bloq Mayús", "PageUp": "Re Pág", "PageDown": "Av Pág", "Home": "Inicio", "End": "Fin", "Delete": "Supr", "Insert": "Insert"}
var m: Control
var _wait: Control


func _init(main: Control) -> void:
	m = main


func connected() -> String:
	var l := Input.get_connected_joypads()
	if l.is_empty(): return "No hay ningún mando conectado. Pulsa cualquier botón del tuyo." if Settings.is_web() else "No hay ningún mando conectado"
	return Loc.t("Conectado: ") + Loc.list(l.map(func(d: int) -> String: return PlayerInput.nice_name(d)))


static func key_name(k: int) -> String:
	# solo Windows, Linux y macOS saben qué letra hay en cada sitio del teclado; en los demás vale la del teclado estándar
	var q := DisplayServer.keyboard_get_keycode_from_physical(k as Key) if DisplayServer.get_name() in ["Windows", "X11", "Wayland", "macOS"] else k
	var s := OS.get_keycode_string(q if q != 0 else k)
	return KEYS_ES.get(s, s)


func page_binds() -> void:
	var v: VBoxContainer = m._panel(minf(1000.0, m.size.x - 2.0 * m.margin()), "Teclas y botones")
	v.add_child(Kit.flow(Kit.label("Elige una acción y pulsa la tecla, el botón, la palanca o el pedal que quieras. Si ya se usaba para otra cosa, se intercambian.", 21, Kit.DIM)))
	var c: VBoxContainer = m._scroll(v)
	for q in PlayerInput.ACTIONS:
		var lb := Kit.list_button(false, ask.bind(q[0]), 76.0 if Kit.big() else 58.0)
		var n := Kit.label(q[1], 25)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lb[1].add_child(n)
		var k := Kit.label(Loc.list(PlayerInput.keys_of(q[0]).map(key_name), "  /  "), 23, Kit.DIM, "Bold")
		k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lb[1].add_child(k)
		var box := CenterContainer.new()
		box.custom_minimum_size.x = 76
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(PadGlyph.make(PadGlyph.code_of(PlayerInput.pad_of(q[0])), 38.0))
		lb[1].add_child(box)
		c.add_child(lb[0])
	v.add_child(Kit.button("Dejarlo como venía", func() -> void:
		PlayerInput.restore()
		m.toast("Teclas y botones de fábrica")
		m._rebuild(), 25))
	v.add_child(Kit.button("Volver", m.back))


## Espera a que se pulse algo para la acción a
func ask(a: String) -> void:
	_wait = ColorRect.new()
	_wait.color = Color(0, 0, 0, 0.78)
	_wait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.layer.add_child(_wait)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	_wait.add_child(v)
	for q in [["Pulsa lo que quieras usar para", 28, Kit.DIM], [PlayerInput.def_of(a)[1], 48, Kit.TXT]]:
		var l := Kit.label(q[0], q[1], q[2], "Black")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	v.add_child(Kit.button("Cancelar", _stop, 26))
	var me := _wait
	PlayerInput.listen(func(kind: String, x: Variant) -> void:
		if not is_instance_valid(me) or me != _wait: return
		if kind != "":
			var other := PlayerInput.assign(a, kind, x)
			if other != "": m.toast(Loc.f("Se ha cambiado con «%s»", other))
		_wait = null
		m._rebuild())
	await m.get_tree().create_timer(8.0).timeout      # con solo un mando no hay tecla de cancelar: se cancela solo
	if is_instance_valid(me) and me == _wait: _stop()


func _stop() -> void:
	PlayerInput.capture = Callable()
	_wait = null
	m._rebuild()


func page_test() -> void:
	var v: VBoxContainer = m._panel(minf(1000.0, m.size.x - 2.0 * m.margin()), "Probar el mando", "")
	v.add_child(Kit.label(connected(), 23, Kit.OK if Input.get_connected_joypads().size() else Kit.DIM, "Bold"))
	var t := Tester.new()
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(t)
	var h := HBoxContainer.new()
	v.add_child(h)
	var why := ""
	if Input.get_connected_joypads().is_empty(): why = "Vibrar: no hay mando"
	elif float(Settings.data.rumble) <= 0.01: why = "Vibrar: está a cero en los ajustes"
	h.add_child(Kit.expand(Kit.guarded("Vibrar", why, func() -> void:
		PlayerInput.last_device = "mando"
		PlayerInput.rumble(0.6, 0.8, 0.5)
		m.toast("Si no lo notas, este mando o este sistema no admite vibración"), 25, false)))
	h.add_child(Kit.expand(Kit.button("Volver", m.back, 25)))


## Palancas, gatillos y botones en directo, y lo que recibe el coche después de zonas muertas y curva
class Tester extends Control:
	var _inp := DriverInput.new()

	func _process(_dt: float) -> void: queue_redraw()

	func _draw() -> void:
		var d: int = PlayerInput.pads()[0]
		var k := minf(1.0, size.y / 420.0)
		var f := Kit.font("Bold")
		var dz: float = Settings.data.deadzone
		for i in 2:
			var o := Vector2(110 + i * 230, 112) * k
			var r := 92.0 * k
			draw_circle(o, r, Color(1, 1, 1, 0.07), true, -1.0, true)
			draw_circle(o, r, Color(1, 1, 1, 0.3), false, 2.0, true)
			draw_circle(o, maxf(2.0, r * (dz if i == 0 else maxf(dz, 0.15))), Color(Kit.BAD, 0.35), true, -1.0, true)
			var p := Vector2(Input.get_joy_axis(d, (i * 2) as JoyAxis), Input.get_joy_axis(d, (i * 2 + 1) as JoyAxis))
			draw_circle(o + p * r, 13.0 * k, Kit.ACC, true, -1.0, true)
			draw_string(f, o + Vector2(-90, 124) * k, Loc.t(["Palanca izquierda", "Palanca derecha"][i]), HORIZONTAL_ALIGNMENT_CENTER, 180 * k, int(20 * k), Kit.DIM)
		for i in 2:
			var b := Rect2(Vector2(470 + i * 70, 20) * k, Vector2(44, 184) * k)
			draw_rect(b, Color(1, 1, 1, 0.10))
			var x := clampf(Input.get_joy_axis(d, (4 + i) as JoyAxis), 0.0, 1.0)
			draw_rect(Rect2(b.position + Vector2(0, b.size.y * (1.0 - x)), Vector2(b.size.x, b.size.y * x)), Kit.ACC)
			PadGlyph.paint(self, b.get_center() + Vector2(0, b.size.y * 0.5 + 24 * k), 30 * k, ["LT", "RT"][i], PlayerInput.family())
		var x0 := 30.0 * k
		for i in 15:
			if i == 5: continue
			var c: String = PadGlyph.BTN[i]
			var w := PadGlyph.width(c, 40 * k)
			var on := Input.is_joy_button_pressed(d, i as JoyButton)
			if on: draw_style_box(Kit.dbox(Color(Kit.ACC, 0.55), 8), Rect2(x0 - 7 * k, 268 * k, w + 14 * k, 56 * k))
			PadGlyph.paint(self, Vector2(x0 + w * 0.5, 296 * k), 40 * k, c, PlayerInput.family())
			x0 += w + 20.0 * k
		PlayerInput.fill(_inp)
		_inp.shift_up = false
		_inp.shift_down = false
		var o2 := Vector2(640, 30) * k
		for q in [["Dirección", _inp.steer * 0.5 + 0.5, true], ["Acelerador", _inp.throttle, false], ["Freno", _inp.brake, false], ["Freno de mano", _inp.handbrake, false]]:
			draw_string(f, o2 + Vector2(0, 14) * k, Loc.t(q[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * k), Kit.DIM)
			var b := Rect2(o2 + Vector2(0, 22) * k, Vector2(maxf(120.0, size.x - o2.x - 10.0), 12 * k))
			draw_rect(b, Color(1, 1, 1, 0.12))
			if q[2]: draw_rect(Rect2(b.position + Vector2(b.size.x * minf(0.5, q[1]), 0), Vector2(b.size.x * absf(q[1] - 0.5) + 2.0, b.size.y)), Kit.ACC)
			else: draw_rect(Rect2(b.position, Vector2(b.size.x * q[1], b.size.y)), Kit.ACC)
			o2.y += 50.0 * k
