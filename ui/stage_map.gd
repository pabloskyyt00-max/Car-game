class_name StageMap
extends Control
## Dibujo de un tramo visto desde arriba, con salida y meta, y debajo su perfil de alturas.
var info := {}
var profile := true
const TINT := {"tierra": Color(0.93, 0.66, 0.36), "asfalto": Color(0.80, 0.84, 0.90), "nieve": Color(0.62, 0.86, 1.0)}


func _init(i := {}, prof := true) -> void:
	info = i
	profile = prof
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	if info.is_empty() or size.x < 40.0 or size.y < 40.0: return      # aún sin colocar
	var h := size.y * (0.70 if profile else 1.0)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for q in info.map:
		lo = lo.min(Vector2(q[0], q[1]))
		hi = hi.max(Vector2(q[0], q[1]))
	var span := hi - lo
	var turn := span.y > span.x * 1.15 and size.x > h * 1.3
	if turn: span = Vector2(span.y, span.x)
	var k := minf((size.x - 28.0) / maxf(span.x, 1.0), (h - 28.0) / maxf(span.y, 1.0))
	var mid := (lo + hi) * 0.5
	var pts := PackedVector2Array()
	for q in info.map:
		var p := (Vector2(q[0], q[1]) - mid) * k
		pts.append(Vector2(size.x, h) * 0.5 + (Vector2(-p.y, p.x) if turn else p))
	var c: Color = TINT.get(info.surface, Color.WHITE)
	draw_polyline(pts, Color(1, 1, 1, 0.14), 9.0, true)
	draw_polyline(pts, c, 3.5, true)
	draw_circle(pts[0], 7.0, Kit.OK)
	draw_circle(pts[-1], 7.0, Kit.ACC)
	if not profile or size.y - h < 20.0: return
	var a := INF
	var b := -INF
	for y in info.prof:
		a = minf(a, y)
		b = maxf(b, y)
	var n: int = info.prof.size()
	var poly := PackedVector2Array([Vector2(size.x - 6.0, size.y), Vector2(6.0, size.y)])
	var top := PackedVector2Array()
	for i in n: top.append(Vector2(6.0 + (size.x - 12.0) * i / (n - 1.0), size.y - 4.0 - (size.y - h - 14.0) * (float(info.prof[i]) - a) / maxf(b - a, 40.0)))
	poly.append_array(top)
	draw_colored_polygon(poly, Color(c, 0.16))
	draw_polyline(top, Color(c, 0.7), 2.0, true)
