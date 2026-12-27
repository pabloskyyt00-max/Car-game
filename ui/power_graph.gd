class_name PowerGraph
extends Control
## Curvas de potencia y par del motor, dibujadas a partir de la misma tabla que usa la física.
var spec: VehicleSpec


func _init(s: VehicleSpec) -> void:
	spec = s
	custom_minimum_size.y = 210
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var f := Kit.font("Medium")
	var pk := spec.peak_power()
	var pt := spec.peak_torque()
	var r := Rect2(6, 30, size.x - 12, size.y - 62)
	draw_style_box(Kit.dbox(Color(1, 1, 1, 0.04), 6), r)
	var top := ceilf(spec.limiter / 1000.0) * 1000.0
	for k in range(1, int(top / 1000.0) + 1):
		var x := r.position.x + r.size.x * k * 1000.0 / top
		if k < int(top / 1000.0): draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 1, 1, 0.07), 1.0)
		draw_string(f, Vector2(x - 20, r.end.y + 22), str(k), HORIZONTAL_ALIGNMENT_CENTER, 40, 17, Kit.DIM)
	var red := r.position.x + r.size.x * spec.redline / top
	draw_rect(Rect2(red, r.position.y, r.end.x - red, r.size.y), Color(1.0, 0.15, 0.1, 0.12))
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for i in 61:
		var n := lerpf(spec.idle_rpm, spec.limiter, i / 60.0)
		var t := spec.torque_at(n)
		var x := r.position.x + r.size.x * n / top
		a.append(Vector2(x, r.end.y - r.size.y * 0.92 * t * n * TAU / 60.0 / 735.5 / pk.x))
		b.append(Vector2(x, r.end.y - r.size.y * 0.72 * t / pt.x))
	draw_polyline(b, Color(0.45, 0.70, 1.0), 3.0, true)
	draw_polyline(a, Kit.ACC, 3.5, true)
	draw_string(f, Vector2(8, 20), "Potencia (CV)", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Kit.ACC)
	draw_string(f, Vector2(140, 20), "Par (Nm)", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.45, 0.70, 1.0))
	draw_string(f, Vector2(size.x - 130, 20), "rpm × 1000", HORIZONTAL_ALIGNMENT_RIGHT, 124, 17, Kit.DIM)
