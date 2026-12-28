class_name TouchControls
extends Control
## Mandos táctiles nativos con multitoque real. Posición, tamaño, opacidad y sensibilidad se personalizan.

## clave -> [centro relativo (0..1), radio en px de diseño, etiqueta]
const DEF := {
	"wheel": [Vector2(0.135, 0.70), 190.0, ""], "left": [Vector2(0.085, 0.78), 98.0, "◀"], "right": [Vector2(0.215, 0.78), 98.0, "▶"],
	"gas": [Vector2(0.925, 0.70), 112.0, "GAS"], "brake": [Vector2(0.805, 0.80), 98.0, "FRENO"], "hand": [Vector2(0.725, 0.62), 62.0, "F. MANO"],
	"up": [Vector2(0.945, 0.40), 60.0, "+"], "down": [Vector2(0.865, 0.45), 60.0, "−"],
	"cam": [Vector2(0.33, 0.085), 46.0, "CÁM"], "reset": [Vector2(0.395, 0.085), 46.0, "PISTA"], "pause": [Vector2(0.965, 0.075), 46.0, "II"],
	"light": [Vector2(0.27, 0.085), 46.0, "LUZ"], "nos": [Vector2(0.785, 0.50), 58.0, "NITRO"],
}
var editing := false
var nitro := false          ## el coche lleva botella y aquí se puede usar
var selected := ""
var _fing := {}          # dedo -> mando
var _wheel_a := 0.0
var _wheel_ref := {}
var _val := {}
var _font: Font
signal layout_changed


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = Kit.font("Bold")
	Settings.changed.connect(queue_redraw)


func keys() -> Array:
	var k := ["gas", "brake", "hand", "cam", "reset", "pause", "light"]
	match str(Settings.data.touch_mode):
		"wheel": k.append("wheel")
		"buttons": k.append_array(["left", "right"])
	if not Settings.data.auto_gears: k.append_array(["up", "down"])
	if nitro or editing: k.append("nos")
	return k


func center(k: String) -> Vector2:
	var lay: Dictionary = Settings.data.touch_layout
	var c: Vector2 = DEF[k][0]
	if lay.has(k): c = Vector2(lay[k][0], lay[k][1])
	return c * size


func radius(k: String) -> float:
	var lay: Dictionary = Settings.data.touch_layout
	return float(DEF[k][1]) * (float(lay[k][2]) if lay.has(k) else 1.0)


func _hit(p: Vector2) -> String:
	var best := ""
	var bd := 1.0
	for k in keys():
		var d := p.distance_to(center(k)) / (radius(k) * 1.22)
		if d < bd:
			bd = d
			best = k
	return best


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if not (ev is InputEventScreenTouch or ev is InputEventScreenDrag): return
	var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * ev.position
	if editing:
		_edit(ev, p)
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			var k := _hit(p)
			if k == "": return
			_fing[ev.index] = k
			if k == "wheel": _wheel_ref = {"a": (p - center(k)).angle(), "s": _wheel_a}
			_press(k)
			_analog(ev.index, p)
			get_viewport().set_input_as_handled()
		elif _fing.has(ev.index):
			_fing.erase(ev.index)
	elif _fing.has(ev.index):
		var k: String = _fing[ev.index]
		if k == "wheel":
			var a := (p - center(k)).angle()
			_wheel_ref.s = clampf(float(_wheel_ref.s) + wrapf(a - float(_wheel_ref.a), -PI, PI), -2.1, 2.1)
			_wheel_ref.a = a
			_wheel_a = _wheel_ref.s
		_analog(ev.index, p)
	_commit()


func _press(k: String) -> void:
	match k:
		"cam": PlayerInput.camera_pressed.emit()
		"pause": PlayerInput.pause_pressed.emit()
		"reset": PlayerInput.reset_pressed.emit()
		"light": PlayerInput.lights_pressed.emit()
		"up": Input.action_press("subir_marcha")
		"down": Input.action_press("bajar_marcha")
	if k in ["up", "down"]:
		get_tree().create_timer(0.06).timeout.connect(func() -> void:
			Input.action_release("subir_marcha")
			Input.action_release("bajar_marcha"))


## Los pedales son analógicos: cuanto más arriba se apoya el dedo, más se pisan.
func _analog(i: int, p: Vector2) -> void:
	if not _fing.has(i): return      # la pulsación pudo abrir la pausa y soltar todos los dedos
	var k: String = _fing[i]
	if k in ["gas", "brake"]:
		_val[k] = clampf(0.72 - (p.y - center(k).y) / (radius(k) * 1.6), 0.25, 1.0)


func _commit() -> void:
	var held := _fing.values()
	var t := PlayerInput.touch
	t.active = true
	t.throttle = _val.get("gas", 1.0) if "gas" in held else 0.0
	t.brake = _val.get("brake", 1.0) if "brake" in held else 0.0
	t.handbrake = 1.0 if "hand" in held else 0.0
	t.nitro = "nos" in held
	var sens := float(Settings.data.touch_sens)
	match str(Settings.data.touch_mode):
		"wheel": t.steer = clampf(_wheel_a / 1.75 * sens, -1.0, 1.0)
		"buttons": t.steer = (1.0 if "right" in held else 0.0) - (1.0 if "left" in held else 0.0)
		_: t.steer = 0.0


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if not "wheel" in _fing.values() and absf(_wheel_a) > 0.0:
		_wheel_a = move_toward(_wheel_a, 0.0, dt * 9.0)
		_commit()
	queue_redraw()


func release_all() -> void:
	_fing.clear()
	_wheel_a = 0.0
	var t := PlayerInput.touch
	t.steer = 0.0
	t.throttle = 0.0
	t.brake = 0.0
	t.handbrake = 0.0
	t.nitro = false


func _notification(w: int) -> void:
	if w == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree(): release_all()
	if w == NOTIFICATION_EXIT_TREE:
		release_all()
		PlayerInput.touch.active = false


func _edit(ev: InputEvent, p: Vector2) -> void:
	if ev is InputEventScreenTouch and ev.pressed:
		var k := _hit(p)
		if k != "":
			selected = k
			layout_changed.emit()
	elif ev is InputEventScreenDrag and selected != "" and p.distance_to(center(selected)) < radius(selected) * 1.8:
		var q: Vector2 = (center(selected) + ev.relative * get_global_transform_with_canvas().affine_inverse().get_scale()) / size
		_store(selected, q.clamp(Vector2(0.03, 0.05), Vector2(0.97, 0.95)), radius(selected) / float(DEF[selected][1]))
	queue_redraw()


func _store(k: String, c: Vector2, sc: float) -> void:
	var lay: Dictionary = Settings.data.touch_layout.duplicate(true)
	lay[k] = [c.x, c.y, sc]
	Settings.data.touch_layout = lay
	Settings.save_settings()


func set_scale_of(k: String, sc: float) -> void:
	_store(k, center(k) / size, sc)
	queue_redraw()


func scale_of(k: String) -> float:
	return radius(k) / float(DEF[k][1])


func _draw() -> void:
	var op := float(Settings.data.touch_opacity)
	var held := _fing.values()
	for k in keys():
		var c := center(k)
		var r := radius(k)
		var on: bool = k in held
		if editing and k == selected: draw_circle(c, r + 8.0, Color(Kit.ACC, 0.9), false, 5.0, true)
		if k == "wheel":
			draw_arc(c, r - 14, 0, TAU, 72, Color(0.05, 0.055, 0.065, op), 34.0, true)
			draw_arc(c, r - 14, 0, TAU, 72, Color(1, 1, 1, op * 0.35), 2.5, true)
			for a in [0.0, PI * 0.5, PI]:
				var d := Vector2.from_angle(a + _wheel_a)
				draw_line(c + d * 36.0, c + d * (r - 30), Color(0.12, 0.13, 0.15, op), 26.0, true)
			draw_circle(c, 46.0, Color(0.09, 0.10, 0.12, op), true, -1.0, true)
			var top := Vector2.from_angle(-PI * 0.5 + _wheel_a)
			draw_line(c + top * (r - 32), c + top * (r + 3), Color(Kit.ACC, minf(1.0, op + 0.3)), 14.0, true)
			continue
		var base := Color(0.06, 0.065, 0.075, op)
		if on: base = Color(Kit.ACC, minf(1.0, op + 0.25))
		if k in ["gas", "brake"]:
			var rr := Rect2(c - Vector2(r * 0.72, r * 1.15), Vector2(r * 1.44, r * 2.3))
			draw_style_box(Kit.dbox(Color(0.06, 0.065, 0.075, op), 22, Color(1, 1, 1, op * 0.35)), rr)
			if on:
				var h: float = rr.size.y * float(_val.get(k, 1.0))
				draw_style_box(Kit.dbox(Color(Kit.OK if k == "gas" else Kit.BAD, minf(1.0, op + 0.1)), 22), Rect2(rr.position + Vector2(0, rr.size.y - h), Vector2(rr.size.x, h)))
		else:
			draw_circle(c, r, base, true, -1.0, true)
			draw_circle(c, r, Color(1, 1, 1, op * 0.35), false, 2.5, true)
		var fs := 26 if r > 80.0 else (40 if DEF[k][2] in ["+", "−"] else 19)
		if k in ["left", "right"]:
			var s := -1.0 if k == "left" else 1.0
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * r * 0.42, 0), c + Vector2(-s * r * 0.28, -r * 0.42), c + Vector2(-s * r * 0.28, r * 0.42)]), Color(1, 1, 1, minf(1.0, op + 0.35)))
			continue
		draw_string(_font, c + Vector2(-r, fs * 0.36), DEF[k][2], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(1, 1, 1, minf(1.0, op + 0.35)))
