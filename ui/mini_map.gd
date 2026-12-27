class_name MiniMap
extends Control
## Silueta de un circuito a partir de los puntos del resumen (data/circuits.json).
var info := {}
var col := Color(1, 1, 1, 0.95)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	if info.is_empty(): return
	var lo := Vector2(INF, INF)
	var hi := -lo
	for q in info.pts:
		lo = lo.min(Vector2(q[0], q[1]))
		hi = hi.max(Vector2(q[0], q[1]))
	var span := hi - lo
	var turn := span.y > span.x * 1.15 and size.x > size.y * 1.3      # los alargados se tumban para aprovechar la tarjeta
	if turn: span = Vector2(span.y, span.x)
	var k := minf((size.x - 26.0) / span.x, (size.y - 26.0) / span.y)
	var mid := (lo + hi) * 0.5
	var pts := PackedVector2Array()
	for q in info.pts:
		var p := (Vector2(q[0], q[1]) - mid) * k
		pts.append(size * 0.5 + (Vector2(-p.y, p.x) if turn else p))
	pts.append(pts[0])
	draw_polyline(pts, Color(1, 1, 1, 0.16), 9.0, true)
	draw_polyline(pts, col, 3.5, true)
	var a := pts[int(info.start) % info.pts.size()]
	draw_circle(a, 7.0, Kit.ACC)
