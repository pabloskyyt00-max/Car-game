class_name PowerGraph
extends Control
## Curvas de potencia y par del motor, dibujadas a partir de la misma tabla que usa la física.
var spec: VehicleSpec
var old: VehicleSpec          ## el motor de antes, en gris, para comparar


func _init(s: VehicleSpec, was: VehicleSpec = null) -> void:
	spec = s
	old = was
	custom_minimum_size.y = 210
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var f := Kit.font("Medium")
	var pk := spec.peak_power()
	var pt := spec.peak_torque()
	var r := Rect2(6, 30, size.x - 12, size.y - 62)
	draw_style_box(Kit.dbox(Color(1, 1, 1, 0.04), 6), r)
	var top := ceilf((maxf(spec.limiter, old.limiter) if old else spec.limiter) / 1000.0) * 1000.0
	var p0 := maxf(pk.x, old.peak_power().x) if old else pk.x
	var t0 := maxf(pt.x, old.peak_torque().x) if old else pt.x
	for k in range(1, int(top / 1000.0) + 1):
		var x := r.position.x + r.size.x * k * 1000.0 / top
		if top > 11000.0 and k % 2: continue
		if k < int(top / 1000.0): draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 1, 1, 0.07), 1.0)
		draw_string(f, Vector2(x - 20, r.end.y + 22), str(k), HORIZONTAL_ALIGNMENT_CENTER, 40, 17, Kit.DIM)
	var red := r.position.x + r.size.x * spec.redline / top
	draw_rect(Rect2(red, r.position.y, r.end.x - red, r.size.y), Color(1.0, 0.15, 0.1, 0.12))
	for s: VehicleSpec in ([old, spec] if old else [spec]):
		var a := PackedVector2Array()
		var b := PackedVector2Array()
		for i in 61:
			var n := lerpf(s.idle_rpm, s.limiter, i / 60.0)
			var t := s.torque_at(n)
			var x := r.position.x + r.size.x * n / top
			a.append(Vector2(x, r.end.y - r.size.y * 0.92 * t * n * TAU / 60.0 / 735.5 / p0))
			b.append(Vector2(x, r.end.y - r.size.y * 0.72 * t / t0))
		var dim := s == old
		draw_polyline(b, Color(0.45, 0.70, 1.0, 0.35) if dim else Color(0.45, 0.70, 1.0), 2.0 if dim else 3.0, true)
		draw_polyline(a, Color(Kit.ACC, 0.35) if dim else Kit.ACC, 2.0 if dim else 3.5, true)
	draw_string(f, Vector2(8, 20), Loc.t("Potencia (CV)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Kit.ACC)
	draw_string(f, Vector2(140, 20), Loc.t("Par (Nm)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.45, 0.70, 1.0))
	if old: draw_string(f, Vector2(236, 20), Loc.t("Apagado, el de ahora"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Kit.DIM)
	draw_string(f, Vector2(size.x - 130, 20), Loc.t("rpm × 1000"), HORIZONTAL_ALIGNMENT_RIGHT, 124, 17, Kit.DIM)
