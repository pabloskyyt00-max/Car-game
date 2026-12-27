class_name RoadNet
extends RefCounted
## Red de carreteras del mundo abierto: tramos con sus carriles, cruces, búsqueda del tramo más cercano y cálculo de rutas.
enum { STREET = 1, AVENUE = 2, HIGHWAY = 3, RURAL = 4, PASS = 5, RUNWAY = 8 }
const CELL := 60.0


class Edge:
	var i := 0
	var a := ""
	var b := ""
	var type := 1
	var name := ""
	var hw := 5.0
	var lanes: Array = []
	var limit := 14.0          ## m/s
	var ia := 0.0              ## metros que ocupa el cruce en cada extremo
	var ib := 0.0
	var quiet := false         ## sin tráfico
	var pts := PackedVector3Array()
	var cum := PackedFloat32Array()
	var length := 0.0
	var vmax := PackedFloat32Array()      ## velocidad prudente en cada punto

	func seg(s: float) -> int:
		if pts.size() == 2: return 0
		return clampi(cum.bsearch(s, false) - 1, 0, pts.size() - 2)

	func point(s: float) -> Vector3:
		var k := seg(s)
		return pts[k].lerp(pts[k + 1], clampf((s - cum[k]) / maxf(cum[k + 1] - cum[k], 0.001), 0.0, 1.0))

	func dir(s: float) -> Vector3:
		if pts.size() == 2: return (pts[1] - pts[0]).normalized()
		return (point(minf(s + 3.0, length)) - point(maxf(s - 3.0, 0.0))).normalized()

	## Punto a «lat» metros a la derecha del eje según el avance
	func side(s: float, lat: float) -> Vector3:
		var d := dir(s)
		return point(s) + Vector3(-d.z, 0, d.x).normalized() * lat

	func speed_at(s: float) -> float:
		return limit if vmax.is_empty() else vmax[seg(s)]


var meta := {}
var nodes := {}                ## nombre -> Vector3
var edges: Array[Edge] = []
var out := {}                  ## nombre -> [[tramo, sentido (+1 sale de «a», -1 sale de «b»)]]
var _grid := {}


static func load_id(id: String) -> RoadNet:
	var r := RoadNet.new()
	r.meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/%s.json" % id))
	for k in r.meta.nodes:
		var v: Array = r.meta.nodes[k]
		r.nodes[k] = Vector3(v[0], v[1], v[2])
		r.out[k] = []
	for d in r.meta.edges:
		var e := Edge.new()
		e.i = r.edges.size()
		e.a = d.a; e.b = d.b; e.type = int(d.type); e.name = d.name; e.hw = d.hw; e.lanes = d.lanes; e.limit = float(d.limit) / 3.6
		e.ia = d.ia; e.ib = d.ib; e.quiet = bool(d.get("quiet", false))
		var q: Array = d.pts
		e.pts.resize(q.size() / 3)
		e.cum.resize(q.size() / 3)
		for i in e.pts.size():
			e.pts[i] = Vector3(q[i * 3], q[i * 3 + 1], q[i * 3 + 2])
			if i > 0: e.cum[i] = e.cum[i - 1] + e.pts[i].distance_to(e.pts[i - 1])
		e.length = e.cum[-1]
		if e.pts.size() > 3: r._prudent(e)
		r.edges.append(e)
		r.out[e.a].append([e, 1])
		r.out[e.b].append([e, -1])
		for i in e.pts.size() - 1:
			var n := maxi(1, int(e.pts[i].distance_to(e.pts[i + 1]) / 30.0))
			var last := Vector2i(99999, 0)
			for j in n + 1:
				var c := r._cell(e.pts[i].lerp(e.pts[i + 1], float(j) / n))
				if c == last: continue
				last = c
				if not r._grid.has(c): r._grid[c] = []
				r._grid[c].append(Vector2i(e.i, i))
	return r


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floorf(p.x / CELL)), int(floorf(p.z / CELL)))


## Velocidad de un conductor normal: 3 m/s² en curva y frenadas de 2,2 m/s² en los dos sentidos
func _prudent(e: Edge) -> void:
	var n := e.pts.size()
	e.vmax.resize(n)
	for i in n:
		var a := e.pts[maxi(i - 2, 0)]
		var b := e.pts[i]
		var c := e.pts[mini(i + 2, n - 1)]
		var u := Vector2(b.x - a.x, b.z - a.z)
		var v := Vector2(c.x - b.x, c.z - b.z)
		var k := absf(u.angle_to(v)) / maxf(1.0, (u.length() + v.length()) * 0.5)
		e.vmax[i] = minf(e.limit, sqrt(3.0 / maxf(k, 1e-4)))
	for i in range(1, n): e.vmax[i] = minf(e.vmax[i], sqrt(e.vmax[i - 1] * e.vmax[i - 1] + 4.4 * (e.cum[i] - e.cum[i - 1])))
	for i in range(n - 2, -1, -1): e.vmax[i] = minf(e.vmax[i], sqrt(e.vmax[i + 1] * e.vmax[i + 1] + 4.4 * (e.cum[i + 1] - e.cum[i])))


## Tramo más cercano: [Edge, avance, lateral (derecha +), distancia]; [] si no hay ninguno a menos de «reach» metros
func locate(p: Vector3, reach := 60.0) -> Array:
	var best := reach * reach
	var hit := []
	var c := _cell(p)
	var r := int(ceilf(reach / CELL))
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			for q: Vector2i in _grid.get(c + Vector2i(x, z), []):
				var e := edges[q.x]
				var a := e.pts[q.y]
				var ab := e.pts[q.y + 1] - a
				var l2 := ab.x * ab.x + ab.z * ab.z
				var t := clampf(((p.x - a.x) * ab.x + (p.z - a.z) * ab.z) / maxf(l2, 0.001), 0.0, 1.0)
				var dx := p.x - a.x - ab.x * t
				var dz := p.z - a.z - ab.z * t
				var d := dx * dx + dz * dz + absf(p.y - a.y - ab.y * t) * 2.0
				if d < best:
					best = d
					hit = [e, e.cum[q.y] + sqrt(l2) * t, (dz * ab.x - dx * ab.z) / maxf(sqrt(l2), 0.001), sqrt(dx * dx + dz * dz)]
	return hit


## Ruta más rápida entre dos puntos: lista de [tramo, desde, hasta]
## heading: hacia dónde mira el coche; dar la vuelta cuesta unos segundos
func route(from: Vector3, to: Vector3, heading := Vector3.ZERO, turn := 9.0) -> Array:
	var a := locate(from, 400.0)
	var b := locate(to, 400.0)
	if a.is_empty() or b.is_empty(): return []
	var d: float = a[0].dir(a[1]).dot(heading)
	if a[0] == b[0] and d * (b[1] - a[1]) >= 0.0: return [[a[0], a[1], b[1]]]
	return _search(a[0], a[1], b[0], b[1], turn if d > 0.3 else 0.0, turn if d < -0.3 else 0.0)


func _cost(e: Edge, l: float) -> float:
	return l / maxf(5.0, e.limit * (0.55 if e.type == PASS else 0.8)) + (3.0 if e.type <= AVENUE else 0.0)


func _search(ea: Edge, sa: float, eb: Edge, sb: float, back_a := 0.0, back_b := 0.0) -> Array:
	if ea == eb: return [[ea, sa, sb]]
	var cost := {ea.a: _cost(ea, sa) + back_a, ea.b: _cost(ea, ea.length - sa) + back_b}
	var from := {ea.a: [null, 0], ea.b: [null, 0]}
	var open := [ea.a, ea.b]
	var done := {}
	while not open.is_empty():
		var bi := 0
		for i in range(1, open.size()):
			if cost[open[i]] < cost[open[bi]]: bi = i
		var n: String = open[bi]
		open.remove_at(bi)
		if done.has(n): continue
		done[n] = true
		for q in out[n]:
			var e: Edge = q[0]
			var m := e.b if q[1] > 0 else e.a
			var c: float = cost[n] + _cost(e, e.length)
			if not cost.has(m) or c < cost[m]:
				cost[m] = c
				from[m] = q
				open.append(m)
	var ca: float = cost.get(eb.a, INF) + _cost(eb, sb)
	var cb: float = cost.get(eb.b, INF) + _cost(eb, eb.length - sb)
	if minf(ca, cb) == INF: return []
	var end := eb.a if ca <= cb else eb.b
	var l := [[eb, 0.0 if ca <= cb else eb.length, sb]]
	var n := end
	while from[n][0] != null:
		var e: Edge = from[n][0]
		if from[n][1] > 0:
			l.push_front([e, 0.0, e.length])
			n = e.a
		else:
			l.push_front([e, e.length, 0.0])
			n = e.b
	l.push_front([ea, sa, 0.0 if n == ea.a else ea.length])
	return l


## Altura del firme a un lado del eje: las calles de la ciudad siguen el plano inclinado, las demás carreteras son llanas de lado a lado
static func level(e: Edge, p: Vector3) -> Vector3:
	return Vector3(p.x, plane(p.x, p.z), p.z) if e.type <= AVENUE else p


## El plano de la ciudad: baja hacia el mar y, en el polígono, sube hacia poniente
static func plane(x: float, z: float) -> float:
	return 6.0 + (1480.0 - z) * 0.022 + 0.035 * maxf(0.0, -732.0 - x)


## Carril de un tramo entre dos avances, en el sentido de la marcha (dir +1 de «a» a «b»)
func lane_points(e: Edge, dir: int, lane: float, from: float, to: float, step := 10.0) -> PackedVector3Array:
	var o := PackedVector3Array()
	var n := maxi(1, int(ceilf(absf(to - from) / step)))
	for i in n + 1: o.append(level(e, e.side(lerpf(from, to, float(i) / n), lane * dir)))
	return o


## Tiempo de referencia de un coche en un recorrido que empieza parado: el mismo cálculo que en los circuitos, en un solo sentido
static func par(pts: PackedVector3Array, sp: VehicleSpec) -> float:
	var n := pts.size()
	if n < 5: return 0.0
	var m := sp.mass + 70.0
	var f0 := 1.0 - (sp.load_sens - 0.10) * 0.35 - maxf(0.0, sp.cg_height - 0.44) * 0.22
	var mu := sp.mu_lat * (sp.grip_front + sp.grip_rear) * 0.5 * 0.90 * f0
	var ka := 0.6 * (sp.cla_front + sp.cla_rear) / m
	var kd := 0.6 * sp.cda / m
	var pw := sp.peak_power().x * 735.5 * 0.907 / m
	var tr := 0.80
	if sp.drivetrain == "FWD": tr = sp.weight_front * 0.80
	elif sp.drivetrain == "AWD": tr = 0.95
	else: tr = minf(0.92, (1.0 - sp.weight_front) * 1.39)
	var top := minf(95.0, sp.redline * TAU / 60.0 / (sp.ratios[-1] * sp.final_drive) * sp.wheel_radius)
	var v := PackedFloat64Array()
	var ds := PackedFloat64Array()
	v.resize(n)
	ds.resize(n)
	for i in n:
		ds[i] = pts[i].distance_to(pts[mini(i + 1, n - 1)])
		var a := pts[maxi(i - 2, 0)]
		var c := pts[mini(i + 2, n - 1)]
		var u := Vector2(pts[i].x - a.x, pts[i].z - a.z)
		var w := Vector2(c.x - pts[i].x, c.z - pts[i].z)
		var k := absf(u.angle_to(w)) / maxf(1.0, (u.length() + w.length()) * 0.5)
		k /= 1.0 + 3.0 * k      # se abre un poco la curva
		v[i] = minf(top, sqrt(mu * 9.81 / maxf(k, 1e-5)))
	v[0] = 3.0
	for i in range(1, n):
		var q := v[i - 1]
		var gr := (pts[i].y - pts[i - 1].y) / maxf(ds[i - 1], 0.1)
		var ax := minf(tr * mu * 9.81, pw / maxf(q, 8.0)) - kd * q * q - 9.81 * gr - 0.12
		v[i] = minf(v[i], sqrt(maxf(q * q + 2.0 * ax * ds[i - 1], 9.0)))
	for i in range(n - 2, -1, -1): v[i] = minf(v[i], sqrt(v[i + 1] * v[i + 1] + 1.8 * mu * (9.81 + ka * v[i + 1] * v[i + 1]) * ds[i]))
	var t := 0.0
	for i in n - 1: t += ds[i] / maxf(2.0, (v[i] + v[i + 1]) * 0.5)
	return t


## Convierte una ruta en puntos cada «step» metros. En las glorietas sigue el arco que hay que recorrer.
## Hueco en el carril a cierta distancia por detrás de un punto (way: sentido de la marcha), aunque haya que pasar de tramo
func behind(e: Edge, s: float, way: float, dist: float) -> Transform3D:
	for hop in 8:
		var lo := minf(e.ia + 8.0, e.length * 0.5)
		var hi := maxf(e.length - e.ib - 8.0, e.length * 0.5)
		s = clampf(s, lo, hi)
		var room := s - lo if way > 0.0 else hi - s
		if dist <= room:
			s -= way * dist
			break
		dist -= room
		s = lo if way > 0.0 else hi
		var back := -e.dir(s) * way
		var best := []
		var top := -2.0
		for q in out[e.a if way > 0.0 else e.b]:
			var f: Edge = q[0]
			if f == e or f.lanes.is_empty(): continue
			var k: float = (f.dir(0.0 if q[1] > 0 else f.length) * float(q[1])).dot(back)
			if k > top:
				top = k
				best = q
		if best.is_empty(): break
		e = best[0]
		way = -float(best[1])
		s = e.length if way > 0.0 else 0.0
	return Transform3D(Basis.looking_at(e.dir(s) * way), level(e, e.side(s, float(e.lanes[0]) * way)))


func trace(r: Array, step := 10.0) -> PackedVector3Array:
	var o := PackedVector3Array()
	for q in r:
		var e: Edge = q[0]
		var l := absf(q[2] - q[1])
		if l < 0.5: continue
		var n := maxi(1, int(l / step))
		var p := PackedVector3Array()
		for i in n + 1: p.append(e.point(lerpf(q[1], q[2], float(i) / n)))
		_join(o, p)
	return o


## Une dos tramos; si se encuentran en una glorieta, la rodea en sentido antihorario
func _join(o: PackedVector3Array, p: PackedVector3Array) -> void:
	var ro := float(meta.ro)
	var a := 0
	if o.size() > 1 and p.size() > 1:
		for c in meta.round:
			var m: Vector3 = nodes[c]
			if m.distance_to(p[0]) > ro + 3.0 or m.distance_to(o[-1]) > ro + 3.0: continue
			while o.size() > 2 and o[-1].distance_to(m) < ro + 12.0: o.remove_at(o.size() - 1)
			while a < p.size() - 2 and p[a].distance_to(m) < ro + 12.0: a += 1
			o.append_array(around(m, o[-1], (o[-1] - o[-2]).normalized(), p[a], (p[a + 1] - p[a]).normalized()))
			break
	for i in range(a, p.size()): if o.is_empty() or o[-1].distance_squared_to(p[i]) > 1.0: o.append(p[i])


## Paso por una glorieta desde un punto y una dirección hasta otros
func around(c: Vector3, p0: Vector3, d0: Vector3, p1: Vector3, d1: Vector3) -> PackedVector3Array:
	var r := (float(meta.ro) + float(meta.ri)) * 0.5
	var a0 := atan2(p0.z - c.z, p0.x - c.x) - 0.50
	var sweep := fposmod(a0 - atan2(p1.z - c.z, p1.x - c.x) - 0.50, TAU)
	if sweep > TAU - 1.0 or sweep < 0.12: return curve(p0, d0, p1, d1, 0.40)      # salida inmediata a la derecha
	var o := curve(p0, d0, Vector3(c.x + cos(a0) * r, c.y, c.z + sin(a0) * r), Vector3(sin(a0), 0, -cos(a0)))
	var n := maxi(1, int(sweep * r / 3.5))
	for i in range(1, n + 1): o.append(Vector3(c.x + cos(a0 - sweep * i / n) * r, c.y, c.z + sin(a0 - sweep * i / n) * r))
	var a1 := a0 - sweep
	o.append_array(curve(o[-1], Vector3(sin(a1), 0, -cos(a1)), p1, d1))
	return o


## Curva suave entre dos puntos con sus direcciones (sin el primero)
static func curve(a: Vector3, da: Vector3, b: Vector3, db: Vector3, h := 0.42) -> PackedVector3Array:
	var o := PackedVector3Array()
	var l := a.distance_to(b)
	var n := clampi(int(l / 2.5), 3, 12)
	for i in range(1, n + 1): o.append(a.bezier_interpolate(a + da * l * h, b - db * l * h, b, float(i) / n))
	return o


## Un punto de paso puede ser un cruce o el mirador
func via_point(v: String) -> Vector3:
	if nodes.has(v): return nodes[v]
	return edges[int(meta[v][0])].point(float(meta[v][1]))


## Recorrido que une varios puntos de paso, sin los primeros y últimos metros (que caen dentro de un cruce)
func via_trace(via: Array, only := 0.0) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in via.size() - 1:
		var a := _via_at(via[i], via_point(via[i + 1]))
		var b := _via_at(via[i + 1], via_point(via[i]))
		var t := trace(_search(a[0], a[1], b[0], b[1]), 6.0)
		_join(o, t)
		if only > 0.0 and i == 0: break
	var ro := float(meta.ro)
	var cut := 0
	while cut < o.size() - 4 and o[cut].distance_to(via_point(via[0])) < ro + 18.0: cut += 1
	var end := o.size()
	if only == 0.0:
		while end > cut + 4 and o[end - 1].distance_to(via_point(via[-1])) < ro + 6.0: end -= 1
	return o.slice(cut, end)


func _via_at(v: String, toward: Vector3) -> Array:
	if not nodes.has(v): return [edges[int(meta[v][0])], float(meta[v][1])]
	var best := []
	var bc := INF
	for q in out[v]:      # el tramo por el que se llega antes
		var e: Edge = q[0]
		var s := 0.0 if q[1] > 0 else e.length
		var h := locate(toward, 60.0)
		if h.is_empty(): continue
		var c := 0.0
		for w in _search(e, 1.0 if q[1] > 0 else e.length - 1.0, h[0], h[1]): c += _cost(w[0], absf(w[2] - w[1]))
		if c < bc:
			bc = c
			best = [e, s]
	return best


## Nombre del lugar o de la carretera
func place_name(p: Vector3) -> String:
	for c in meta.round:
		if nodes[c].distance_to(p) < float(meta.ro) + 6.0: return meta.round[c]
	var h := locate(p, 40.0)
	if not h.is_empty():
		var q := span_at(h[0], h[1])
		if not q.is_empty(): return q.name
	return "" if h.is_empty() else h[0].name


func region(p: Vector3) -> String:
	for z in meta.zones_names:
		if z[0] == "Aldamar":
			var c: Array = meta.city
			if p.x > c[0] and p.x < c[1] and p.z > c[2] and p.z < c[3] + 200.0: return z[0]
		elif Vector2(p.x - z[1], p.z - z[2]).length() < z[3]: return z[0]
	return ""


## Estado del semáforo de un cruce de la ciudad para quien llega circulando en horizontal (eje 0) o en vertical (1): 2 verde, 1 ámbar, 0 rojo
func signal_state(node: String, axis: int, clock: float) -> int:
	var q := node.substr(1).split("_")
	var cy := float(meta.cycle)
	var t := fposmod(clock + float((int(q[0]) * 5 + int(q[1]) * 3) % 8) / 8.0 * cy + (cy * 0.5 if axis == 1 else 0.0), cy)
	return 2 if t < 11.0 else (1 if t < 13.0 else 0)


## Túnel o puente en ese punto de un tramo
func span_at(e: Edge, s: float) -> Dictionary:
	for q in meta.get("spans", []): if int(q.edge) == e.i and s > q.s0 and s < q.s1: return q
	return {}


## Cuánto se está bajo techo: 0 al aire libre, 1 bien dentro de un túnel
func shelter(p: Vector3) -> float:
	for q in meta.get("spans", []):
		if q.kind != "tunnel": continue
		var e := edges[int(q.edge)]
		var mid := e.point((q.s0 + q.s1) * 0.5)
		if mid.distance_squared_to(p) > pow(q.s1 - q.s0, 2.0): continue
		var h := locate(p, 16.0)
		if h.is_empty() or h[0] != e or absf(p.y - e.point(h[1]).y) > 7.0: continue
		return clampf(minf(h[1] - q.s0, q.s1 - h[1]) / 14.0, 0.0, 1.0)
	return 0.0
