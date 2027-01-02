class_name LampMap
extends RefCounted
## El charco de luz de cada farola, pintado en un mapa visto desde arriba que leen los sombreadores de calles, campo, fachadas y coches.
## En la edición Baja es la única luz de las farolas; en las demás alumbra las que quedan lejos de los pocos focos de verdad.

const N := 320           ## lado del mapa, en puntos
const M := 2.0           ## metros por punto
const R := 34.0          ## hasta dónde llega una farola
const WIDE := 13.0       ## una farola de calle reparte la luz a lo largo, no en un charco: a esta distancia queda la mitad
const OUT := R / M + 2.0 ## margen alrededor del mapa: la de fuera también alumbra dentro
const GLOW := 1.9        ## lo mismo que da el foco de verdad justo debajo

static var _drops: Array[Image] = []      ## un charco por cada medio punto de desplazamiento

var _img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
var _tex: ImageTexture
var _at := Vector2(1e9, 1e9)
var _skip: Array = []
var _shown := Vector2.ZERO      ## la esquina del mapa que se está viendo
var _ready := -1
var _task := -1


static func drops() -> Array[Image]:
	if _drops.size(): return _drops
	var n := int(ceilf(R / M)) * 2 + 2
	for v in 4:
		var q := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		var c := Vector2(n * 0.5 + 0.5 * (v % 2), n * 0.5 + 0.5 * (v >> 1))
		for y in n:
			for x in n:
				var d := (Vector2(x + 0.5, y + 0.5) - c).length() * M
				var k := clampf(1.0 - d * d / (R * R), 0.0, 1.0)
				q.set_pixel(x, y, Color(1, 1, 1, k * k / (1.0 + d * d / (WIDE * WIDE))))
		_drops.append(q)
	return _drops


## «lit»: farolas que ya tienen un foco de verdad. «made»: cambia cuando aparecen o se van losetas
func update(p: Vector3, chunks: Dictionary, made: int, night: float, lit: Array) -> void:
	if night <= 0.05:
		off()
		return
	RenderingServer.global_shader_parameter_set("lamp_at", Vector4(_shown.x, _shown.y, 1.0 / (N * M), GLOW * night if _tex else 0.0))
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_show()
	var mid := Vector2(p.x, p.z)
	if (_at + Vector2.ONE * N * M * 0.5).distance_to(mid) < 90.0 and made == _ready and lit == _skip: return
	_ready = made
	_skip = lit.duplicate()
	_at = (mid / 32.0).round() * 32.0 - Vector2.ONE * N * M * 0.5
	var l := PackedVector2Array()
	for c: Variant in chunks.values():
		for q: Vector3 in c.lamps:
			var u := (Vector2(q.x, q.z) - _at) / M
			if u.x > -OUT and u.y > -OUT and u.x < N + OUT and u.y < N + OUT and not lit.has(q): l.append(u)
	drops()
	if _tex == null:
		_paint(l)
		_show()
	else: _task = WorkerThreadPool.add_task(_paint.bind(l))


func _paint(l: PackedVector2Array) -> void:
	_img.fill(Color(1, 1, 1, 0))
	var n := _drops[0].get_width()
	for u in l:
		var h := (u * 2.0).round() * 0.5
		var i := Vector2i(h.floor())
		_img.blend_rect(_drops[(1 if h.x > i.x else 0) + (2 if h.y > i.y else 0)], Rect2i(0, 0, n, n), i - Vector2i(n >> 1, n >> 1))


func _show() -> void:
	if _tex == null: _tex = ImageTexture.create_from_image(_img)
	else: _tex.update(_img)
	_shown = _at
	RenderingServer.global_shader_parameter_set("lamp_map", _tex)


func off() -> void:
	RenderingServer.global_shader_parameter_set("lamp_at", Vector4.ZERO)


func close() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	off()
