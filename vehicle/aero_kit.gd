class_name AeroKit
extends RefCounted
## Alerones, labio, faldones y difusor a la medida de cada coche. Se construyen sobre los anclajes medidos en su carrocería (assets/car/lite/<id>.json).
static var _mounts := {}


static func mount(id: String) -> Dictionary:
	if not _mounts.has(id): _mounts[id] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/car/lite/%s.json" % id))
	return _mounts[id]


## Si en este coche hay dónde sujetar la pieza: las pick-up y los buggies van demasiado altos para un labio o un difusor
static func fits(id: String, part: String) -> bool:
	match part:
		"wing": return not mount(id).stock_wing
		"split": return mount(id).front.size() > 1
		"diff": return mount(id).rear.size() > 1
	return true


static func build(sp: VehicleSpec, l: Dictionary, body_mat: Material, carbon: Material) -> Node3D:
	var root := Node3D.new()
	if not sp.takes_kit(): return root
	var m := mount(sp.id)
	if l.wing > 0 and not m.stock_wing: _wing(root, sp, m, l.wing, body_mat if l.wingm == 1 else carbon)
	for w in root.get_children(): w.set_meta("wing", true)
	if l.split > 0 and fits(sp.id, "split"): _add(root, _splitter(m, l.split), carbon)
	if l.skirt > 0: _add(root, _skirts(m), carbon)
	if l.diff > 0 and fits(sp.id, "diff"): _add(root, _diffuser(m), carbon)
	return root


static func _add(root: Node3D, st: SurfaceTool, mat: Material) -> void:
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	root.add_child(mi)


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	return st


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, g: int) -> void:
	for p in [a, b, c]:
		st.set_smooth_group(g)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(p.z + 0.5 * p.x, p.y - p.x))
		st.set_uv2(Vector2(0.5, 0.5))
		st.add_vertex(p)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, g := -1) -> void:
	_tri(st, a, b, c, g)
	_tri(st, a, c, d, g)


static func _box(st: SurfaceTool, c: Vector3, h: Vector3, shear := 0.0) -> void:
	var p := func(x: float, y: float, z: float) -> Vector3: return c + Vector3(x * h.x, y * h.y, z * h.z + shear * y)
	for f in [[[-1, -1, 1], [-1, 1, 1], [1, 1, 1], [1, -1, 1]], [[1, -1, -1], [1, 1, -1], [-1, 1, -1], [-1, -1, -1]], [[1, -1, 1], [1, 1, 1], [1, 1, -1], [1, -1, -1]], [[-1, -1, -1], [-1, 1, -1], [-1, 1, 1], [-1, -1, 1]], [[-1, 1, 1], [-1, 1, -1], [1, 1, -1], [1, 1, 1]], [[-1, -1, -1], [-1, -1, 1], [1, -1, 1], [1, -1, -1]]]:
		_quad(st, p.call(f[0][0], f[0][1], f[0][2]), p.call(f[1][0], f[1][1], f[1][2]), p.call(f[2][0], f[2][1], f[2][2]), p.call(f[3][0], f[3][1], f[3][2]))


static func _deck_y(deck: Array, x: float) -> float:
	x = absf(x)
	for i in range(1, deck.size()):
		if x <= float(deck[i][0]): return lerpf(deck[i - 1][1], deck[i][1], (x - float(deck[i - 1][0])) / (float(deck[i][0]) - float(deck[i - 1][0])))
	return float(deck[-1][1])


static func _wing(root: Node3D, sp: VehicleSpec, m: Dictionary, k: int, mat: Material) -> void:
	var deck: Array = m.deck
	var ze: float = m.deck_z
	var w := minf(float(deck[-1][0]) + 0.06, sp.dimensions.x * 0.5 - 0.10)
	var st := _st()
	if k <= 2:      # labio y cola de pato: siguen la curva del maletero
		var h: float = [0.0, 0.035, 0.085][k]
		var ch: float = [0.0, 0.075, 0.17][k]
		var n := 20
		var rows := []
		for i in n + 1:
			var x := lerpf(-w, w, float(i) / n)
			var e := pow(1.0 - pow(absf(x) / w, 4.0), 0.5)
			var y := _deck_y(deck, x) - 0.012
			var bow := 0.05 * pow(absf(x) / w, 2.0)
			rows.append([Vector3(x, y, ze - ch - bow), Vector3(x, y + h * 0.42 * e + 0.004, ze - ch * 0.45 - bow), Vector3(x, y + h * e + 0.012, ze + 0.012 - bow), Vector3(x, y + h * e * 0.86, ze + 0.018 - bow), Vector3(x, y - 0.01, ze - 0.004 - bow)])
		for i in n:
			for j in 4: _quad(st, rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j], 1 if j < 2 else 2)
		_add(root, st, mat)
		return
	var big := k == 4
	var chord := 0.30 if big else 0.21
	var lift := (0.13 if m.roof else 0.27) if big else (0.07 if m.roof else 0.13)
	var span := minf(sp.dimensions.x * 0.5 - 0.06, w + 0.14) if big else w
	var y0 := _deck_y(deck, 0.0) + lift
	var z0 := ze - chord * (0.55 if big else 0.85)
	var ang := deg_to_rad(9.0 if big else 6.0)
	var prof := PackedVector2Array()
	for i in 9:      # extradós de proa a popa y vuelta por el intradós: perfil invertido, empuja hacia abajo
		var t := i / 8.0
		prof.append(Vector2(t, 0.045 * sin(PI * pow(t, 0.7)) - 0.05 * sin(PI * t)))
	for i in range(7, 0, -1):
		var t := i / 8.0
		prof.append(Vector2(t, -0.052 * sin(PI * pow(t, 0.6)) - 0.05 * sin(PI * t)))
	var secs := []
	var n := 14
	for i in n + 1:
		var x := lerpf(-span, span, float(i) / n)
		var s := pow(absf(x) / span, 2.0)
		var r := PackedVector3Array()
		for q in prof:
			var p := q * chord
			r.append(Vector3(x, y0 - 0.02 * s + p.y * cos(ang) + p.x * sin(ang), z0 - 0.03 * s + p.x * cos(ang) - p.y * sin(ang)))
		secs.append(r)
	var np := prof.size()
	for i in n:
		for j in np: _quad(st, secs[i][j], secs[i][(j + 1) % np], secs[i + 1][(j + 1) % np], secs[i + 1][j], 1 if j < 8 else 2)
	for e in [0, n]:
		for j in range(1, np - 1):
			if e == 0: _tri(st, secs[e][0], secs[e][j + 1], secs[e][j], -1)
			else: _tri(st, secs[e][0], secs[e][j], secs[e][j + 1], -1)
	_add(root, st, mat)
	var st2 := _st()
	for sx in [-1.0, 1.0]:
		if big: _box(st2, Vector3(sx * (span + 0.004), y0 - 0.015, z0 + chord * 0.52 - 0.03), Vector3(0.004, 0.085, chord * 0.60))
		var px: float = sx * minf(0.42, w * 0.62)
		var yb := _deck_y(deck, px) - 0.02
		_box(st2, Vector3(px, (yb + y0) * 0.5, z0 + chord * 0.42), Vector3(0.007, (y0 - yb) * 0.5 + 0.012, 0.055 if big else 0.04), 0.02)
	_add(root, st2, _black())


static func _black() -> Material:
	var b := StandardMaterial3D.new()
	b.albedo_color = Color(0.014, 0.014, 0.015)
	b.roughness = 0.5
	return b


## Lámina que sigue el contorno: pts = [x, z] del centro hacia fuera; se copia al otro lado
static func _blade(st: SurfaceTool, pts: Array, y: float, th: float, out_: float, in_: float, dir: float) -> void:
	var l := []
	for i in range(pts.size() - 1, 0, -1): l.append(Vector2(-float(pts[i][0]), float(pts[i][1])))
	for q in pts: l.append(Vector2(float(q[0]), float(q[1])))
	var o := []
	for i in l.size():
		var t: Vector2 = (l[mini(i + 1, l.size() - 1)] - l[maxi(i - 1, 0)]).normalized()
		var nn := Vector2(-t.y, t.x)
		if nn.y * dir < 0.0: nn = -nn
		var end := smoothstep(0.0, 0.16, minf(float(i), float(l.size() - 1 - i)) / l.size() * 1.6)
		o.append([l[i] + nn * out_ * lerpf(0.35, 1.0, end), l[i] - Vector2(0, dir) * in_])
	for i in l.size() - 1:
		var a: Vector2 = o[i][0]
		var b: Vector2 = o[i + 1][0]
		var c: Vector2 = o[i + 1][1]
		var d: Vector2 = o[i][1]
		var v := func(p: Vector2, h: float) -> Vector3: return Vector3(p.x, h, p.y)
		if dir < 0.0:
			_quad(st, v.call(d, y + th), v.call(a, y + th), v.call(b, y + th), v.call(c, y + th), 1)
			_quad(st, v.call(a, y), v.call(d, y), v.call(c, y), v.call(b, y), 2)
			_quad(st, v.call(a, y + th), v.call(a, y), v.call(b, y), v.call(b, y + th), 3)
		else:
			_quad(st, v.call(a, y + th), v.call(d, y + th), v.call(c, y + th), v.call(b, y + th), 1)
			_quad(st, v.call(d, y), v.call(a, y), v.call(b, y), v.call(c, y), 2)
			_quad(st, v.call(a, y), v.call(a, y + th), v.call(b, y + th), v.call(b, y), 3)


static func _splitter(m: Dictionary, k: int) -> SurfaceTool:
	var st := _st()
	var y := float(m.low[0]) - 0.012
	_blade(st, m.front, y, 0.014, 0.045 if k == 1 else 0.095, 0.25, -1.0)
	if k == 2:
		var q: Array = m.front[int(m.front.size() * 0.72)]
		for sx in [-1.0, 1.0]: _box(st, Vector3(sx * float(q[0]), y + 0.05, float(q[1]) - 0.035), Vector3(0.004, 0.045, 0.06))
	return st


static func _skirts(m: Dictionary) -> SurfaceTool:
	var st := _st()
	var y := minf(float(m.low[0]), float(m.low[1])) - 0.005
	for sx in [-1.0, 1.0]:
		for i in m.side.size() - 1:
			var a: Array = m.side[i]
			var b: Array = m.side[i + 1]
			var x0 := float(a[1]) + 0.035
			var x1 := float(b[1]) + 0.035
			var p := func(x: float, yy: float, z: float) -> Vector3: return Vector3(sx * x, yy, z)
			var f := [p.call(x0 - 0.14, y + 0.055, a[0]), p.call(x0, y + 0.016, a[0]), p.call(x0, y, a[0]), p.call(x0 - 0.16, y, a[0])]
			var g := [p.call(x1 - 0.14, y + 0.055, b[0]), p.call(x1, y + 0.016, b[0]), p.call(x1, y, b[0]), p.call(x1 - 0.16, y, b[0])]
			for j in 3:
				if sx > 0.0: _quad(st, f[j], f[j + 1], g[j + 1], g[j], 1 + j)
				else: _quad(st, g[j], g[j + 1], f[j + 1], f[j], 1 + j)
	return st


static func _diffuser(m: Dictionary) -> SurfaceTool:
	var st := _st()
	var pts := []
	for q in m.rear:
		if float(q[0]) < 0.62: pts.append(q)
	var y := float(m.low[1]) - 0.03
	_blade(st, pts, y, 0.012, 0.045, 0.32, 1.0)
	for x in [-0.42, -0.21, 0.0, 0.21, 0.42]:
		_box(st, Vector3(x, y - 0.018, float(m.rear[0][1]) - 0.14), Vector3(0.004, 0.024, 0.15), 0.012)
	return st
