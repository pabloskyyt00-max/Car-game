class_name VinylSheet
extends SubViewport
## Lámina donde se pintan las capas de un diseño: los cinco lados del coche repartidos en una imagen. El sombreador de la pintura la lee de ahí.

## Sitio de cada lado en la lámina. Los mismos números están en shaders/livery.gdshaderinc.
const RECTS := [Rect2(0, 0, 1, 0.23), Rect2(0, 0.23, 1, 0.23), Rect2(0, 0.46, 1, 0.32), Rect2(0, 0.78, 0.5, 0.22), Rect2(0.5, 0.78, 0.5, 0.22)]
static var _shader: Shader
static var _plain := {}      ## materiales sin borde, compartidos
var _next: Array = []
var _mark := -1
var _dirty := false
var box := Vector4(0.9, 1.3, -2.1, 2.1)
var _zones: Array[Control] = []


func _init(px := 1024) -> void:
	size = Vector2i(px, px)
	transparent_bg = true
	disable_3d = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	for r in RECTS:
		var c := Control.new()
		c.clip_contents = true
		c.position = (r as Rect2).position * px
		c.size = (r as Rect2).size * px
		add_child(c)
		_zones.append(c)


## En el editor: se pinta una vez por fotograma como mucho. mark: capa que lleva el recuadro de elegida.
func later(layers: Array, mark: int) -> void:
	_next = layers
	_mark = mark
	_dirty = true


func _process(_dt: float) -> void:
	if not _dirty: return
	_dirty = false
	fill(_next)
	if _mark < 0 or _mark >= _next.size(): return
	for q in Vinyl.copies(_next[_mark]):
		var f := Frame.new()
		f.l = q
		f.setup(box, _zones[q.z].size)
		_zones[q.z].add_child(f)


## Vuelve a pintar todo
func fill(layers: Array) -> void:
	for z in _zones: for k in z.get_children():
		z.remove_child(k)
		k.queue_free()
	for l in layers:
		for q in Vinyl.copies(l):
			var c := Cut.new()
			c.setup(q, box, _zones[q.z].size)
			_zones[q.z].add_child(c)
	render_target_update_mode = SubViewport.UPDATE_ONCE


static func material(l: Dictionary) -> ShaderMaterial:
	var mode := 0 if l.s < Vinyl.FADE else (1 if l.s == Vinyl.FADE else 2)
	if mode != 0 and _plain.has(mode): return _plain[mode]
	if l.o == 0 and _plain.has(mode): return _plain[mode]
	if _shader == null: _shader = load("res://shaders/vinyl.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("mode", mode)
	if l.o == 0 or mode != 0: _plain[mode] = m
	else: m.set_shader_parameter("edge_color", l.oc)
	return m


## Recuadro de la capa elegida: blanco con filo negro, para que se vea sobre cualquier color
class Frame extends Node2D:
	var l: Dictionary
	var c := PackedVector2Array()
	var u := 1.0      ## puntos por centímetro

	func setup(box: Vector4, room: Vector2) -> void:
		var k := room / Vinyl.area(l.z, box)
		var L := box.w - box.z
		u = k.x * 0.01
		var h := Vector2(l.w, l.h) * L * 0.5 + Vector2(0.02, 0.02)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
			c.append((q * h).rotated(deg_to_rad(l.r)) * k + Vector2(l.x, l.y) * room)

	func _draw() -> void:
		draw_polyline(c, Color.BLACK, u * 2.6)
		draw_polyline(c, Color.WHITE, u * 1.2)
		for i in 4:
			draw_circle(c[i], u * 2.7, Color.BLACK)
			draw_circle(c[i], u * 1.9, Color.WHITE)


## Una capa. También se usa para las miniaturas de la lista.
class Cut extends Node2D:
	var l: Dictionary
	var px := 1.0            ## píxeles que mide el alto de la capa
	var thick := 0.0         ## borde, en píxeles
	static var _tex: Texture2D

	func setup(d: Dictionary, box: Vector4, room: Vector2) -> void:
		l = d
		var area := Vinyl.area(d.z, box)
		var k := room / area
		var L := box.w - box.z
		var c := cos(deg_to_rad(d.r))
		var s := sin(deg_to_rad(d.r))
		var w: float = d.w * L * (-1.0 if d.flip else 1.0)
		var h: float = d.h * L
		transform = Transform2D(Vector2(c, s) * w * k, Vector2(-s, c) * h * k, Vector2(d.x, d.y) * room)
		px = absf(h) * k.y
		thick = float(d.o) * 0.00030 * L * (k.x + k.y) * 0.5
		_dress()

	## Dentro de un recuadro de la interfaz, sin deformar
	func thumb(d: Dictionary, r: Vector2) -> void:
		l = d
		var a := Vinyl.aspect(d)
		var s := Vector2(r.x, r.x / a) if a > r.x / r.y else Vector2(r.y * a, r.y)
		transform = Transform2D(Vector2(s.x * (-1.0 if d.flip else 1.0), 0), Vector2(0, s.y), r * 0.5)
		px = s.y
		thick = 1.5 if d.o > 0 else 0.0
		_dress()

	func _dress() -> void:
		if l.s == Vinyl.TEXT: return
		material = VinylSheet.material(l)
		if l.o > 0 and l.s < Vinyl.FADE: (material as ShaderMaterial).set_shader_parameter("edge", thick)

	func _draw() -> void:
		var c := Color(l.c, l.a)
		if l.s == Vinyl.TEXT:
			var f: Array = Vinyl.FONTS[l.f]
			var fo := Vinyl.font(l.f)
			var fs := 40
			for q in [64, 96, 144, 200]: if px > fs * 0.62: fs = q
			var tall: float = fs * (f[3] - f[2])
			var wide := maxf(1.0, fo.get_string_size(l.t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0 / wide, 1.0 / tall))
			var at := Vector2(-wide * 0.5, tall * 0.5 + fs * f[2])
			if l.o > 0: draw_string_outline(fo, at, l.t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(1, roundi(thick * 2.0 * tall / maxf(px, 1.0))), Color(l.oc, l.a))
			draw_string(fo, at, l.t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
			return
		if _tex == null: _tex = load("res://assets/tex/vinyl.png")
		if l.s >= Vinyl.FADE:
			draw_texture_rect_region(_tex, Rect2(-0.5, -0.5, 1, 1), Rect2(Vector2.ZERO, _tex.get_size()), c)
			return
		var q: Array = VinylShapes.ALL[l.s]
		var cell := _tex.get_size() / Vector2(VinylShapes.COLS, VinylShapes.ROWS)
		@warning_ignore("integer_division")
		draw_texture_rect_region(_tex, Rect2(-0.5 / q[2], -0.5 / q[3], 1.0 / q[2], 1.0 / q[3]), Rect2(Vector2(l.s % VinylShapes.COLS, l.s / VinylShapes.COLS) * cell, cell), c)
