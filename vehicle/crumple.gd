class_name Crumple
extends RefCounted
## Chapa que se deforma de verdad: se mueven los vértices de la malla, así que vale con cualquier material y en cualquier equipo.
## Las cuentas van en otro hilo; donde no hay hilos (el navegador) se reparten entre fotogramas.
const CELL := 0.20
const FLAGS := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES


## Un trozo de malla con su propio material
class Sheet:
	var from: MeshInstance3D          ## la pieza original (se esconde al primer golpe); nada si es un recorte
	var surface := 0
	var node: MeshInstance3D          ## la que se ve abollada
	var key := ""
	var kind := 0                     ## 0 chapa y plásticos, 1 faros y pilotos, 2 malla ligera
	var paint := false                ## lleva pintura: se araña
	var mat: Material
	var part := ""                    ## pieza que cuelga ("" si sigue en su sitio)
	var to := Transform3D.IDENTITY    ## de la pieza al coche
	var back := Transform3D.IDENTITY
	var box := AABB()                 ## en coordenadas del coche
	var arrays: Array = []
	var v0 := PackedVector3Array()    ## como salió de fábrica
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	var order := PackedInt32Array()   ## vértices ordenados por rebanadas a lo largo del coche
	var first := PackedInt32Array([0])     ## dónde empieza cada rebanada
	var z0 := 0.0
	var src := {}                     ## lo leído del modelo, compartido con los coches iguales
	var ready := false
	var dirty := false


## Un golpe listo para aplicar
class Blow:
	var at: Vector3
	var dir: Vector3
	var ax: Vector3
	var ay: Vector3
	var wide := 0.0
	var r := 0.3
	var rd := 0.3
	var deep := 0.0
	var scuff := 0.0
	var k1: Vector3
	var k2: Vector3
	var ph := 0.0
	var rip := 0.0
	var box: AABB

	static func of(h: Array) -> Blow:
		var b := Blow.new()
		b.at = Crash.at(h)
		b.dir = Crash.push(h).normalized()
		b.deep = h[6]
		b.r = h[7]
		b.wide = h[8]
		b.scuff = h[10]
		b.rd = maxf(0.30, b.deep * 2.5)
		b.ax = Vector3.UP.cross(b.dir) if absf(b.dir.y) < 0.9 else Vector3.RIGHT
		b.ax = b.ax.normalized()
		b.ay = b.dir.cross(b.ax).normalized()
		var s := absf(sin(b.at.x * 37.0 + b.at.z * 91.0 + b.at.y * 17.0))
		b.ph = s * 6.28
		b.rip = clampf((b.deep - 0.02) * 5.0, 0.0, 0.55)
		b.k1 = b.ax * (13.0 + 7.0 * s) + b.ay * (6.0 - 11.0 * s)
		b.k2 = b.ay * (15.0 + 6.0 * s) + b.ax * (5.0 + 5.0 * s) + b.dir * 9.0
		var e := b.ax.abs() * (b.wide + b.r) + b.ay.abs() * b.r + b.dir.abs() * b.rd
		b.box = AABB(b.at - e, e * 2.0)
		return b


static var _bank := {}      ## mallas ya leídas, compartidas entre coches del mismo modelo
static var _lock := Mutex.new()


static func forget() -> void: _bank.clear()


## Lee una superficie. Se llama en el hilo principal: hay que pedírsela a la tarjeta gráfica.
static func read(mesh: Mesh, i: int) -> Dictionary:
	var k := "%d/%d" % [mesh.get_instance_id(), i]
	if not _bank.has(k): _bank[k] = {"mesh": mesh, "a": mesh.surface_get_arrays(i), "cells": {}}
	return _bank[k]


static func sheet(mi: MeshInstance3D, i: int, to: Transform3D, key: String) -> Sheet:
	var s := Sheet.new()
	s.from = mi
	s.surface = i
	s.key = key
	s.to = to
	s.back = to.affine_inverse()
	s.box = to * mi.mesh.get_aabb()
	s.src = read(mi.mesh, i)
	return s


## Prepara las copias que se van a tocar
static func open(s: Sheet) -> void:
	if s.ready: return
	var b := s.src
	s.arrays = (b.a as Array).duplicate()
	var same := s.to.is_equal_approx(Transform3D.IDENTITY)
	# copias de todo lo que luego crece o cambia: lo leído del modelo lo comparten los coches iguales
	for u in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]: if s.arrays[u] != null: s.arrays[u] = (s.arrays[u] as PackedVector2Array).duplicate()
	s.v0 = (s.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate() if same else s.to * (s.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	s.v = s.v0.duplicate()
	s.n = (s.arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	if not same: s.n = Transform3D(s.to.basis.inverse().transposed(), Vector3.ZERO) * s.n
	s.t = (s.arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).duplicate() if s.arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	if s.arrays[Mesh.ARRAY_COLOR] != null: s.c = (s.arrays[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
	else:
		s.c.resize(s.v.size())
		s.c.fill(Color.WHITE)
	s.ix = (s.arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate() if s.arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(s.v.size()))
	s.ready = true
	_lock.lock()
	var k: Dictionary = b.cells
	_lock.unlock()
	if same and k.has("l"):
		s.order = k.l
		s.first = k.f
		s.z0 = k.z
	else:
		_sort(s)
		if same:
			_lock.lock()
			b.cells = {"l": s.order, "f": s.first, "z": s.z0}
			_lock.unlock()


## La versión ligera guarda en el alfa del color qué es cada punto: se apaga un faro o se rompe un cristal cambiándolo.
## a, b: entre qué valores; planes: de qué lado; to: el color que pasa a tener
static func tint(s: Sheet, a: float, b: float, planes: Array, to: Color) -> void:
	# por triángulos enteros y con vértices propios: el alfa dice de qué es la chapa, y a medias entre dos valores sería otra cosa
	var twin := {}
	for i in range(0, s.ix.size(), 3):
		var g := Vector3.ZERO
		var ok := true
		for k in 3:
			var o := s.c[s.ix[i + k]].a
			if o < a or o > b:
				ok = false
				break
			g += s.v0[s.ix[i + k]] / 3.0
		if not ok: continue
		for q: Plane in planes: if q.normal.dot(g) > q.d: ok = false
		if not ok: continue
		for k in 3:
			var w := s.ix[i + k]
			if not twin.has(w):
				twin[w] = s.v0.size()
				s.v0.append(s.v0[w])
				s.v.append(s.v[w])
				s.n.append(s.n[w])
				if s.t.size() > 0: for j in 4: s.t.append(s.t[w * 4 + j])
				s.c.append(to)
				for u in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]: if s.arrays[u] != null:
					var l: PackedVector2Array = s.arrays[u]
					l.append(l[w])
					s.arrays[u] = l
			s.ix[i + k] = twin[w]
	if twin.is_empty(): return
	s.dirty = true
	_sort(s)


## Reparte los vértices en rebanadas a lo largo del coche: un golpe solo mira las suyas
static func _sort(s: Sheet) -> void:
	var a := INF
	var b := -INF
	for p in s.v0:
		if p.z < a: a = p.z
		if p.z > b: b = p.z
	s.z0 = a
	var m := maxi(1, int((b - a) / CELL) + 1)
	var who := PackedInt32Array()
	who.resize(s.v0.size())
	var f := PackedInt32Array()
	f.resize(m + 1)
	f.fill(0)
	var i := 0
	for p in s.v0:
		var k := int((p.z - a) / CELL)
		who[i] = k
		f[k + 1] += 1
		i += 1
	for k in m: f[k + 1] += f[k]
	var l := PackedInt32Array()
	l.resize(s.v0.size())
	var next := f.duplicate()
	for j in who.size():
		var k := who[j]
		l[next[k]] = j
		next[k] += 1
	s.order = l
	s.first = f


## Rebanadas que alcanza un golpe: [primera, última]
static func reach(s: Sheet, b: Blow) -> Vector2i:
	return Vector2i(clampi(int((b.box.position.z - s.z0) / CELL), 0, s.first.size() - 1), clampi(int((b.box.end.z - s.z0) / CELL) + 1, 0, s.first.size() - 1))


static func touches(s: Sheet, b: Blow) -> bool: return s.box.grow(0.05).intersects(b.box)


## Hasta dónde puede hundirse un punto: el morro y la cola ceden mucho más que el habitáculo
static func cap(p: Vector3, axles: Vector2, half: float) -> float:
	var e := maxf(axles.x - p.z, p.z - axles.y)
	return 0.15 if e <= 0.0 else lerpf(0.15, 0.46, minf(1.0, e / half))


## Hunde una rebanada. axles: ejes delantero y trasero; half: vuelo del coche más allá de ellos.
static func press(s: Sheet, b: Blow, cell: int, axles: Vector2, half: float) -> void:
	var at := b.at
	var dir := b.dir
	var ax := b.ax
	var ay := b.ay
	var ir := 1.0 / b.r
	var id := 1.0 / b.rd
	var wide := b.wide
	var deep := b.deep
	var rip := b.rip
	var k1 := b.k1
	var k2 := b.k2
	var ph := b.ph
	var scuff := b.scuff if s.paint else 0.0
	var v := s.v
	var n := s.n
	var c := s.c
	var t := s.t
	var v0 := s.v0
	var has_t := t.size() > 0
	var lite := s.kind == 2
	var order := s.order
	for j0 in range(s.first[cell], s.first[cell + 1]):
		var i := order[j0]
		var p := v0[i]
		var d := p - at
		var qx := d.dot(ax)
		var over := absf(qx) - wide
		var qa := 0.0 if over < 0.0 else over * signf(qx) * ir
		if absf(qa) >= 1.0: continue
		var qb := d.dot(ay) * ir
		if absf(qb) >= 1.0: continue
		var qd := d.dot(dir) * id
		var w := 1.0 - qa * qa - qb * qb - qd * qd
		if w <= 0.0: continue
		s.dirty = true
		if scuff > 0.0:
			var m := scuff * clampf(w * 1.7 - 0.55, 0.0, 1.0)
			var o := c[i]
			if m > o.r - o.g and (not lite or o.a > 0.9):
				o.g = maxf(0.0, o.r - m)
				c[i] = o
		if deep < 0.002: continue
		var a1 := p.dot(k1) + ph
		var a2 := p.dot(k2) - ph
		var wave := 1.0 - rip * (0.5 + 0.30 * sin(a1) + 0.20 * sin(a2))
		var ww := w * w
		var h := deep * ww * wave
		var q := v[i] + dir * h
		var off := q - p
		var top := cap(p, axles, half)
		var len2 := off.length_squared()
		if len2 > top * top: q = p + off * (top / sqrt(len2))
		v[i] = q
		# la normal gira con la pendiente del hundido: n' = n - g (d·n) / (1 + d·g)
		var g := (ax * (qa * ir) + ay * (qb * ir) + dir * (qd * id)) * (-4.0 * deep * w * wave) - (k1 * (0.30 * cos(a1)) + k2 * (0.20 * cos(a2))) * (deep * ww * rip)
		var e := maxf(0.35, 1.0 + dir.dot(g))
		var m0 := n[i]
		var m1 := (m0 - g * (dir.dot(m0) / e)).normalized()
		n[i] = m1
		if has_t:
			var j := i * 4
			var tn := Vector3(t[j], t[j + 1], t[j + 2])
			tn += dir * g.dot(tn)
			tn = (tn - m1 * tn.dot(m1)).normalized()
			t[j] = tn.x
			t[j + 1] = tn.y
			t[j + 2] = tn.z


## Parte una superficie en dos por una región convexa (planos: un punto está dentro si normal·p <= d). Mira la forma de fábrica.
## Devuelve lo que queda dentro como otra pieza, o nada.
static func cut(s: Sheet, planes: Array) -> Sheet:
	var box := s.box.grow(0.02)
	for q: Plane in planes:
		if q.normal.dot(box.get_support(-q.normal)) > q.d: return null
	# de cada vértice, por qué planos se queda fuera; los que caen lejos a lo largo del coche ni se miran
	var v0 := s.v0
	var ix := s.ix
	var from := -INF
	var till := INF
	for q: Plane in planes:
		if q.normal.z > 0.999: till = minf(till, q.d)
		elif q.normal.z < -0.999: from = maxf(from, -q.d)
	var last := s.first.size() - 1
	var b0 := clampi(int((from - s.z0) / CELL) - 1, 0, last) if from > -INF else 0
	var b1 := clampi(int((till - s.z0) / CELL) + 2, 0, last) if till < INF else last
	var code := PackedInt32Array()
	code.resize(v0.size())
	code.fill(1 << 30)
	for i in s.first[b0]: code[s.order[i]] = 1 << 29
	var order := s.order
	for i in range(s.first[b0], s.first[b1]):
		var w := order[i]
		var p := v0[w]
		var k := 0
		var bit := 1
		for q: Plane in planes:
			if q.normal.dot(p) > q.d: k |= bit
			bit <<= 1
		code[w] = k
	var keep := PackedInt32Array()
	var take := PackedInt32Array()
	var out := [s.v0.duplicate(), s.v.duplicate(), s.n.duplicate(), s.t.duplicate(), s.c.duplicate(), s.arrays[Mesh.ARRAY_TEX_UV].duplicate() if s.arrays[Mesh.ARRAY_TEX_UV] != null else null, s.arrays[Mesh.ARRAY_TEX_UV2].duplicate() if s.arrays[Mesh.ARRAY_TEX_UV2] != null else null]
	for i in range(0, ix.size(), 3):
		var a := ix[i]
		var b := ix[i + 1]
		var c := ix[i + 2]
		if code[a] & code[b] & code[c]:
			keep.append(a)
			keep.append(b)
			keep.append(c)
			continue
		if code[a] | code[b] | code[c] == 0:
			take.append(a)
			take.append(b)
			take.append(c)
			continue
		var poly := PackedInt32Array([a, b, c])
		for q: Plane in planes:
			var ins := PackedInt32Array()
			var outs := PackedInt32Array()
			for k in poly.size():
				var e0 := poly[k]
				var e1 := poly[(k + 1) % poly.size()]
				var d0: float = q.normal.dot(out[0][e0]) - q.d
				var d1: float = q.normal.dot(out[0][e1]) - q.d
				if d0 <= 0.0: ins.append(e0)
				else: outs.append(e0)
				if (d0 <= 0.0) != (d1 <= 0.0):
					var x := _between(out, e0, e1, d0 / (d0 - d1))
					ins.append(x)
					outs.append(x)
			for k in range(1, outs.size() - 1): keep.append_array([outs[0], outs[k], outs[k + 1]])
			poly = ins
			if poly.size() < 3: break
		for k in range(1, poly.size() - 1): take.append_array([poly[0], poly[k], poly[k + 1]])
	if take.is_empty(): return null
	var piece := _pack(out, take)
	# lo que queda no se compacta: los vértices que sobran no se pintan, y rehacer la lista entera costaba más que el corte
	var bx := s.box
	_take(s, out + [keep], false)
	s.box = bx
	var r := Sheet.new()
	for k in ["from", "surface", "key", "kind", "paint", "mat", "to", "back", "part"]: r.set(k, s.get(k))
	r.arrays = s.arrays.duplicate()
	_take(r, piece)
	r.ready = true
	return r


static func _take(s: Sheet, o: Array, fit := true) -> void:
	s.v0 = o[0]
	s.v = o[1]
	s.n = o[2]
	s.t = o[3]
	s.c = o[4]
	s.arrays[Mesh.ARRAY_TEX_UV] = o[5]
	s.arrays[Mesh.ARRAY_TEX_UV2] = o[6]
	s.ix = o[7]
	s.dirty = true
	if s.v0.is_empty() or s.ix.is_empty():
		s.first = PackedInt32Array([0])
		return
	_sort(s)
	if not fit: return
	s.box = AABB(s.v0[0], Vector3.ZERO)
	for p in s.v0: s.box = s.box.expand(p)


static func _between(o: Array, a: int, b: int, k: float) -> int:
	var i: int = o[0].size()
	o[0].append(o[0][a].lerp(o[0][b], k))
	o[1].append(o[1][a].lerp(o[1][b], k))
	o[2].append(o[2][a].lerp(o[2][b], k).normalized())
	if o[3].size() > 0:
		for j in 4: o[3].append(lerpf(o[3][a * 4 + j], o[3][b * 4 + j], k) if j < 3 else o[3][a * 4 + 3])
	o[4].append(o[4][a].lerp(o[4][b], k))
	if o[5] != null: o[5].append(o[5][a].lerp(o[5][b], k))
	if o[6] != null: o[6].append(o[6][a].lerp(o[6][b], k))
	return i


## Deja solo los vértices que usa esa lista de triángulos
static func _pack(o: Array, ix: PackedInt32Array) -> Array:
	var to := PackedInt32Array()
	to.resize(o[0].size())
	to.fill(-1)
	var ni := PackedInt32Array()
	ni.resize(ix.size())
	var v0 := PackedVector3Array()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var a0: PackedVector3Array = o[0]
	var a1: PackedVector3Array = o[1]
	var a2: PackedVector3Array = o[2]
	var a3: PackedFloat32Array = o[3]
	var a4: PackedColorArray = o[4]
	var has_t := a3.size() > 0
	var has_u: bool = o[5] != null
	var has_u2: bool = o[6] != null
	for k in ix.size():
		var i := ix[k]
		if to[i] < 0:
			to[i] = v0.size()
			v0.append(a0[i])
			v.append(a1[i])
			n.append(a2[i])
			if has_t:
				t.append(a3[i * 4])
				t.append(a3[i * 4 + 1])
				t.append(a3[i * 4 + 2])
				t.append(a3[i * 4 + 3])
			c.append(a4[i])
			if has_u: u.append(o[5][i])
			if has_u2: u2.append(o[6][i])
		ni[k] = to[i]
	return [v0, v, n, t, c, u if has_u else null, u2 if has_u2 else null, ni]


## Una superficie intacta de una pieza que sí se ha tocado: tal cual, y la misma para todos los coches iguales
static func plain(s: Sheet) -> ArrayMesh:
	if not s.src.has("one"):
		var a: Array = (s.src.a as Array).duplicate()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, FLAGS if a[Mesh.ARRAY_TANGENT] != null else 0)
		m.surface_set_material(0, s.from.mesh.surface_get_material(s.surface))
		s.src.one = m
	return s.src.one


## La malla abollada, en coordenadas de la pieza
static func build(s: Sheet) -> ArrayMesh:
	var m := ArrayMesh.new()
	s.dirty = false
	if s.ix.size() < 3: return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var same := s.back.is_equal_approx(Transform3D.IDENTITY)
	a[Mesh.ARRAY_VERTEX] = s.v if same else s.back * s.v
	a[Mesh.ARRAY_NORMAL] = s.n if same else Transform3D(s.back.basis.inverse().transposed(), Vector3.ZERO) * s.n
	if s.t.size() > 0: a[Mesh.ARRAY_TANGENT] = s.t
	a[Mesh.ARRAY_COLOR] = s.c
	for k in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]: if s.arrays[k] != null: a[k] = s.arrays[k]
	a[Mesh.ARRAY_INDEX] = s.ix
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, FLAGS if s.t.size() > 0 else 0)
	if s.from: m.surface_set_material(0, s.from.mesh.surface_get_material(s.surface))
	return m
