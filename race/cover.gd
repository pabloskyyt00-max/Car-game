class_name Cover
extends RefCounted
## Dónde hay árboles, arbustos y público, que no tienen colisión: las cámaras de las repeticiones lo consultan para no plantarse dentro ni
## detrás. Cada uno es un elipsoide, repartidos en casillas.
const CELL := 24.0
var cells := {}               ## casilla -> PackedVector3Array: centro y (radio, semialtura, 0), alternados
var lo := Vector2(INF, INF)
var hi := Vector2(-INF, -INF)


func add(xf: Transform3D, box: AABB) -> void:
	var h := box.size.y * xf.basis.y.length()
	if h < 0.9: return
	var r := maxf(box.size.x * xf.basis.x.length(), box.size.z * xf.basis.z.length()) * 0.5 * 0.92
	var c := xf * (box.position + box.size * Vector3(0.5, 0.5, 0.5))
	var k := Vector2i(int(floorf(c.x / CELL)), int(floorf(c.z / CELL)))
	if not cells.has(k): cells[k] = PackedVector3Array()
	var l: PackedVector3Array = cells[k]
	l.append(c)
	l.append(Vector3(r, h * 0.5, 0))
	cells[k] = l
	lo = lo.min(Vector2(c.x - r, c.z - r))
	hi = hi.max(Vector2(c.x + r, c.z + r))


## Los datos crudos de una malla múltiple: doce números por copia y los que haya de más
func add_buffer(b: PackedFloat32Array, n: int, stride: int, at: Vector3, box: AABB) -> void:
	for i in n:
		var o := i * stride
		add(Transform3D(Vector3(b[o], b[o + 4], b[o + 8]), Vector3(b[o + 1], b[o + 5], b[o + 9]), Vector3(b[o + 2], b[o + 6], b[o + 10]), Vector3(b[o + 3], b[o + 7], b[o + 11]) + at), box)


## ¿Algo tapa el camino de una a otra? Con las dos iguales, si se está dentro de algo.
func blocks(from: Vector3, to: Vector3, margin := 0.0) -> bool:
	var a := Vector2(minf(from.x, to.x), minf(from.z, to.z))
	var b := Vector2(maxf(from.x, to.x), maxf(from.z, to.z))
	if a.x > hi.x + margin or a.y > hi.y + margin or b.x < lo.x - margin or b.y < lo.y - margin: return false
	var d := to - from
	var n := int(Vector2(d.x, d.z).length() / (CELL * 0.5)) + 1
	var seen := {}
	for i in n + 1:
		var p := from + d * (float(i) / n)
		for x in [-6.0, 6.0]: for z in [-6.0, 6.0]:
			var k := Vector2i(int(floorf((p.x + x) / CELL)), int(floorf((p.z + z) / CELL)))
			if seen.has(k): continue
			seen[k] = true
			if not cells.has(k): continue
			var l: PackedVector3Array = cells[k]
			var j := 0
			while j < l.size():
				var s := l[j + 1]
				var q := Vector3(1.0 / (s.x + margin), 1.0 / (s.y + margin), 1.0 / (s.x + margin))      # en estas medidas es una bola de radio uno
				var o := (from - l[j]) * q
				var e := d * q
				var t := clampf(-o.dot(e) / maxf(e.length_squared(), 1e-9), 0.0, 1.0)
				if (o + e * t).length_squared() < 1.0: return true
				j += 2
	return false
