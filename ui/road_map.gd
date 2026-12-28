class_name RoadMap
extends Control
## Plano del mundo abierto. Lo usan el minimapa (gira con el coche) y la página del mapa (se arrastra y se amplía).
## Las carreteras se dibujan una vez y después solo se mueve el dibujo.
const W := {1: 11.0, 2: 19.0, 3: 24.0, 4: 13.0, 5: 12.0, 8: 34.0}
const ICON := {"job": Color(0.10, 0.90, 0.62), "meet": Color(0.72, 0.38, 1.0), "radar": Color(0.35, 0.78, 1.0), "zone": Color(0.75, 0.55, 1.0), "drift": Color(1.0, 0.80, 0.25), "route": Color(1.0, 0.42, 0.10), "travel": Color(0.92, 0.95, 1.0), "board": Color(1.0, 0.30, 0.62), "race": Color(1.0, 0.16, 0.18), "outlaw": Color(0.74, 1.0, 0.05), "drag": Color(0.20, 0.62, 1.0)}
var net: RoadNet
var at := Vector2.ZERO            ## punto del mundo en el centro
var zoom := 0.3                   ## píxeles por metro
var rot := 0.0
var icons: Array = []             ## [posición, tipo, medalla, elegido]
var me := Vector2.INF
var heading := 0.0
var dest := Vector2.INF
var others: Array = []            ## [posición, color, nombre]
var ring: Array = []              ## zona de búsqueda de la policía: [centro, radio]
var offset := Vector2(0.5, 0.5)
var _base: Node2D
var _route: Line2D


func setup(n: RoadNet, picture: bool) -> void:
	net = n
	clip_contents = true
	_base = Node2D.new()
	add_child(_base)
	if picture:
		var sp := Sprite2D.new()
		sp.texture = load("res://assets/tex/world_map.png")
		sp.scale = Vector2.ONE * 6400.0 / sp.texture.get_width()
		_base.add_child(sp)
	var roads := MeshInstance2D.new()
	roads.mesh = _roads_mesh()
	_base.add_child(roads)
	_route = Line2D.new()
	_route.default_color = Color(0.25, 0.70, 1.0, 0.95)
	_route.joint_mode = Line2D.LINE_JOINT_ROUND
	_base.add_child(_route)
	var top := Control.new()
	top.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.draw.connect(_marks.bind(top))
	add_child(top)
	top.name = "marcas"


## Todas las carreteras en una sola malla: borde oscuro debajo y color encima
func _roads_mesh() -> ArrayMesh:
	var v := PackedVector2Array()
	var col := PackedColorArray()
	var quad := func(a: Vector2, b: Vector2, w: float, c: Color) -> void:
		var n := (b - a).normalized().orthogonal() * w * 0.5
		v.append_array([a + n, b + n, b - n, a + n, b - n, a - n])
		for i in 6: col.append(c)
	var disc := func(p: Vector2, r: float, c: Color) -> void:
		for i in 8:
			v.append_array([p, p + Vector2.from_angle(i * TAU / 8.0) * r, p + Vector2.from_angle((i + 1) * TAU / 8.0) * r])
			for k in 3: col.append(c)
	var dark := Color(0.02, 0.025, 0.03)
	for pass_ in 2:
		for e in net.edges:
			var c := dark if pass_ == 0 else (Color(1.0, 0.80, 0.45) if e.type == 3 else (Color(0.55, 0.57, 0.60) if e.type == 8 else Color(0.93, 0.94, 0.95)))
			var w: float = W[e.type] + (10.0 if pass_ == 0 else 0.0)
			var step := 1 if e.pts.size() < 60 else 3
			var last := Vector2(e.pts[0].x, e.pts[0].z)
			disc.call(last, w * 0.5, c)
			for i in range(step, e.pts.size() + step - 1, step):
				var q := e.pts[mini(i, e.pts.size() - 1)]
				var p := Vector2(q.x, q.z)
				quad.call(last, p, w, c)
				disc.call(p, w * 0.5, c)
				last = p
		for k in net.meta.round:
			var m := Vector2(net.nodes[k].x, net.nodes[k].z)
			for i in 32: quad.call(m + Vector2.from_angle(i * TAU / 32.0) * 23.0, m + Vector2.from_angle((i + 1.1) * TAU / 32.0) * 23.0, 26.0 if pass_ == 0 else 16.0, dark if pass_ == 0 else Color(0.93, 0.94, 0.95))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = col
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func set_route(p: PackedVector3Array) -> void:
	var q := PackedVector2Array()
	for v in p: q.append(Vector2(v.x, v.z))
	_route.points = q


func to_screen(p: Vector2) -> Vector2:
	return size * offset + ((p - at) * zoom).rotated(rot)


func to_world(p: Vector2) -> Vector2:
	return at + (p - size * offset).rotated(-rot) / zoom


func refresh() -> void:
	_base.transform = Transform2D(rot, Vector2.ONE * zoom, 0.0, size * offset - (at * zoom).rotated(rot))
	_route.width = clampf(7.0 / zoom, 16.0, 60.0)
	(get_node("marcas") as Control).queue_redraw()


func _marks(c: Control) -> void:
	var f := Kit.font("Bold")
	if ring.size() == 2:
		c.draw_circle(to_screen(ring[0]), float(ring[1]) * zoom, Color(0.20, 0.45, 1.0, 0.20), true, -1.0, true)
		c.draw_arc(to_screen(ring[0]), float(ring[1]) * zoom, 0.0, TAU, 48, Color(0.35, 0.60, 1.0, 0.9), 2.5, true)
	for q in icons:
		var p := to_screen(q[0])
		if not Rect2(Vector2(-20, -20), size + Vector2(40, 40)).has_point(p): continue
		var r := 13.0 if q[3] else (9.0 if zoom > 0.13 else 7.0)
		c.draw_circle(p, r + 3.0, Color.WHITE if q[3] else Color(0.02, 0.025, 0.03, 0.85), true, -1.0, true)
		c.draw_circle(p, r, ICON[q[1]], true, -1.0, true)
		if int(q[2]) > 0: c.draw_circle(p, r * 0.52, [Color.BLACK, Color(0.72, 0.42, 0.20), Color(0.80, 0.83, 0.88), Color(1.0, 0.82, 0.20)][int(q[2])], true, -1.0, true)
	if dest != Vector2.INF:
		var p := to_screen(dest)
		var lim := Rect2(Vector2(14, 14), size - Vector2(28, 28))
		p = p.clamp(lim.position, lim.end)
		c.draw_colored_polygon(PackedVector2Array([p, p + Vector2(-9, -20), p + Vector2(9, -20)]), Kit.ACC)
		c.draw_circle(p + Vector2(0, -23), 11.0, Kit.ACC, true, -1.0, true)
		c.draw_circle(p + Vector2(0, -23), 4.5, Color.WHITE, true, -1.0, true)
	for o in others:
		var p := to_screen(o[0])
		c.draw_circle(p, 8.0, Color(0, 0, 0, 0.7), true, -1.0, true)
		c.draw_circle(p, 6.0, o[1], true, -1.0, true)
		if size.x > 400.0: c.draw_string(f, p + Vector2(12, 7), o[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	if me != Vector2.INF:
		var p := to_screen(me)
		var d := Vector2(0, -1).rotated(rot - heading)
		var s := d.orthogonal()
		c.draw_colored_polygon(PackedVector2Array([p + d * 18, p - d * 13 + s * 13, p - d * 7, p - d * 13 - s * 13]), Color(0, 0, 0, 0.75))
		c.draw_colored_polygon(PackedVector2Array([p + d * 14, p - d * 10 + s * 9.5, p - d * 5.5, p - d * 10 - s * 9.5]), Kit.ACC)
