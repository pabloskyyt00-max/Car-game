class_name Osk
extends Control
## Teclado en pantalla para escribir con el mando.
const ROWS := ["1234567890", "QWERTYUIOP", "ASDFGHJKLÑ", "ZXCVBNM-_."]
const LAST := [["MAYÚS", 2], ["ESPACIO", 4], ["BORRAR", 2], ["OK", 2]]
var target: LineEdit
var nav: PadNav
var text := ""
var at := Vector2i(0, 1)
var upper := true
var _back: Control


func _init(e: LineEdit, n: PadNav) -> void:
	target = e
	nav = n
	text = e.text


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_back = nav.m.layer
	_back.modulate.a = 0.25


func _key(p: Vector2i) -> String:
	if p.y < 4: return ROWS[p.y][p.x] if upper else ROWS[p.y][p.x].to_lower()
	var x := 0
	for q in LAST:
		x += q[1]
		if p.x < x: return q[0]
	return "OK"


func move(d: Vector2) -> void:
	if at.y == 4 and d.x != 0.0:      # en la fila de abajo se salta de tecla en tecla
		var k := _key(at)
		for i in 10:
			at.x = posmod(at.x + int(d.x), 10)
			if _key(at) != k: break
	else: at = Vector2i(posmod(at.x + int(d.x), 10), posmod(at.y + int(d.y), 5))
	Kit.sound("ui_move")
	queue_redraw()


func press() -> void:
	match _key(at):
		"MAYÚS": upper = not upper
		"ESPACIO": type(" ")
		"BORRAR": erase()
		"OK": close(true)
		_: type(_key(at))
	Kit.sound("ui_ok")
	queue_redraw()


func type(c: String) -> void:
	if target.max_length <= 0 or text.length() < target.max_length: text += c
	queue_redraw()


func erase() -> void:
	text = text.left(-1)
	queue_redraw()


func close(ok: bool) -> void:
	_back.modulate.a = 1.0
	nav.osk = null
	queue_free()
	if not ok or not is_instance_valid(target): return
	target.text = text
	target.text_changed.emit(text)
	target.text_submitted.emit(text)


func _exit_tree() -> void:
	if is_instance_valid(_back): _back.modulate.a = 1.0
	if nav.osk == self: nav.osk = null


func _draw() -> void:
	var k := 1.35 if Kit.big() else 1.0
	var c := Vector2(74, 64) * k
	var o := Vector2((size.x - c.x * 10.0) * 0.5, size.y * 0.5 - c.y * 2.2)
	draw_style_box(Kit.dbox(Color(0.045, 0.054, 0.068, 0.98), 12, Color(1, 1, 1, 0.16)), Rect2(o - Vector2(28, 118) * k, Vector2(c.x * 10.0 + 56.0 * k, c.y * 5.0 + 146.0 * k)))
	draw_style_box(Kit.dbox(Color(1, 1, 1, 0.09), 6), Rect2(o + Vector2(0, -92) * k, Vector2(c.x * 10.0, 70.0 * k)))
	var f := Kit.font("Bold")
	var shown := text if text != "" else target.placeholder_text
	draw_string(f, o + Vector2(18, -44) * k, shown + ("_" if text != "" else ""), HORIZONTAL_ALIGNMENT_LEFT, c.x * 10.0 - 36.0, int(34 * k), Kit.TXT if text != "" else Kit.DIM)
	for y in 5:
		var x := 0
		while x < 10:
			var t := _key(Vector2i(x, y))
			var n := 1
			if y == 4: for q in LAST: if q[0] == t: n = q[1]
			var r := Rect2(o + Vector2(x, y) * c + Vector2(3, 3), Vector2(c.x * n, c.y) - Vector2(6, 6))
			var on := at.y == y and _key(at) == t if y == 4 else at == Vector2i(x, y)
			draw_style_box(Kit.dbox(Kit.ACC if on else Color(1, 1, 1, 0.08), 6), r)
			draw_string(f, r.position + Vector2(0, r.size.y * 0.5 + 10.0 * k), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int((28 if n == 1 else 22) * k), Color(0.06, 0.03, 0.01) if on else Kit.TXT)
			x += n
