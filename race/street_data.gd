class_name StreetData
extends TrackData
## Recorrido de una carrera urbana sobre las calles del mundo abierto (lo calcula tools/gen_races.py).
## Puede ser un circuito cerrado o ir de un punto a otro: en ese caso los dos extremos no se tocan.
const DIR := "res://data/world/"
var loop := true
var kind := "loop"                 ## loop, sprint, duel o drag
var finish := 0.0                  ## avance de la meta si no es circuito
var gates := PackedFloat64Array()  ## controles de paso; el último es la meta
static var _index: Array = []


## Todas las carreras: id, nombre, clase, vueltas, rivales, noche, tráfico, texto, km, posición y rumbo de la salida, dibujo
static func index() -> Array:
	if _index.is_empty(): _index = JSON.parse_string(FileAccess.get_file_as_string(DIR + "carreras.json"))
	return _index


static func find(rid: String) -> Dictionary:
	for r in index(): if r.id == rid: return r
	return {}


static func load_race(rid: String) -> StreetData:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "carreras/%s.json" % rid))
	var t := StreetData.new()
	t.id = "calle_" + rid; t.name = d.name; t.kind = d.kind; t.loop = d.loop
	t.length = d.length; t.step = d.step; t.start_s = d.start_s; t.finish = d.finish
	for k in ["x", "y", "z", "half_width", "curv", "line", "line_curv", "gates"]: t.set(k, PackedFloat64Array(d[k]))
	t.n = t.x.size()
	t.bank.resize(t.n)
	t.lim_l.resize(t.n)
	t.lim_l.fill(2.0)
	t.lim_r = t.lim_l
	t.sectors = PackedFloat64Array([t.start_s, t.start_s + t.lap_len() / 3.0, t.start_s + t.lap_len() * 2.0 / 3.0])
	return t


## Metros que se corren en cada vuelta (o de la salida a la meta)
func lap_len() -> float:
	return length if loop else finish - start_s


func _line_geometry() -> void:
	super()
	if loop: return
	for k in 2:
		_geo[k][0] = _geo[k][1]
		_geo[k][n - 1] = _geo[k][n - 2]
	for i in 8:
		_geo[2][i] = 0.0
		_geo[2][n - 1 - i] = 0.0


## Las esquinas son demasiado cerradas para quitar dos de cada tres puntos; en los recorridos largos basta con la mitad
func coarse() -> TrackData:
	if n < 1200: return self
	if _coarse: return _coarse
	var t := StreetData.new()
	t.id = id; t.name = name; t.length = length; t.start_s = start_s; t.loop = loop; t.kind = kind; t.finish = finish
	t.n = n / 2
	t.step = length / t.n
	for k in ["x", "y", "z", "bank", "line", "line_curv"]:
		var a: PackedFloat64Array = get(k)
		var o := PackedFloat64Array()
		o.resize(t.n)
		for i in t.n: o[i] = a[i * 2] if k != "line_curv" else a[i * 2] * 0.5 + (a[(i * 2 - 1 + n) % n] + a[(i * 2 + 1) % n]) * 0.25
		t.set(k, o)
	t._coarse = t
	_coarse = t
	return t


func forward(s: float) -> Vector3:
	if not loop: s = clampf(s, 2.0, length - step * 2.0)
	return super(s)


func project(p: Vector3, hint := -1.0) -> Vector2:
	var q := super(p, hint)
	if not loop and (q.x > length - step * 1.5 or q.x < step * 0.5): q.x = 0.0 if hint >= 0.0 and hint < length * 0.5 else length - step * 1.5
	return q


func in_pit(_s: float, _lat: float) -> bool:
	return false


## Parrilla. En la recta de aceleración, los dos coches a la par en la línea.
func grid_frame(slot: int) -> Transform3D:
	if kind == "drag": return frame(start_s - 3.2, lane_of(slot), 0.02)
	return super(slot)


func lane_of(slot: int) -> float:
	return -3.4 if slot % 2 == 0 else 3.4


## Dibujo del recorrido en el mundo
func path(every := 4) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in range(0, n, every): o.append(Vector3(x[i], y[i], z[i]))
	if loop: o.append(o[0])
	return o
