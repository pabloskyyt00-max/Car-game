class_name MapView
extends Control
## Plano del circuito con la salida, las curvas numeradas y los boxes.
var data: TrackData


func _draw() -> void:
	if data == null: return
	var lo := Vector2(INF, INF)
	var hi := -lo
	var raw := PackedVector2Array()
	for i in range(0, data.n, 10):
		var p := Vector2(data.x[i], data.z[i])
		raw.append(p)
		lo = lo.min(p)
		hi = hi.max(p)
	raw.append(raw[0])
	var k := minf((size.x - 60) / (hi.x - lo.x), (size.y - 60) / (hi.y - lo.y))
	var f := func(p: Vector2) -> Vector2: return size * 0.5 + (p - (lo + hi) * 0.5) * k
	var pts := PackedVector2Array()
	for p in raw: pts.append(f.call(p))
	draw_polyline(pts, Color(1, 1, 1, 0.18), 13.0, true)
	draw_polyline(pts, Color(1, 1, 1, 0.95), 5.0, true)
	var font := Kit.font("Bold")
	for i in data.corners.size() if size.y > 380.0 else 0:      # en pequeño los números se pisan
		var c: Array = data.corners[i]
		var s := float(c[0]) + fposmod(float(c[1]) - float(c[0]), data.length) * 0.5
		var q: Vector3 = data.point(s, -signf(float(c[2])) * 62.0)
		draw_string(font, f.call(Vector2(q.x, q.z)) + Vector2(-20, 7), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 40, 20, Kit.DIM)
	var a := data.point(data.start_s, -16.0)
	var b := data.point(data.start_s, 16.0)
	draw_line(f.call(Vector2(a.x, a.z)), f.call(Vector2(b.x, b.z)), Kit.ACC, 6.0, true)
	var d := data.forward(data.start_s)
	var o: Vector2 = f.call(Vector2(a.x, a.z)) + (f.call(Vector2(a.x, a.z)) - f.call(Vector2(b.x, b.z))).normalized() * 20.0
	var v := Vector2(d.x, d.z).normalized()
	draw_colored_polygon(PackedVector2Array([o + v * 16, o - v * 6 + v.orthogonal() * 8, o - v * 6 - v.orthogonal() * 8]), Kit.ACC)
