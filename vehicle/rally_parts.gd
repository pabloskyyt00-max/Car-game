class_name RallyParts
extends RefCounted
## Piezas de rally en 3D, a la medida de cada coche: jaula, focos, faldillas, cubrecárter, toma de techo y antena.
## Se apoyan en lo medido sobre su carrocería (data/rally/mounts.json) y en los anclajes del kit aerodinámico.
static var _m := {}
static var _lens: StandardMaterial3D


static func mount(id: String) -> Dictionary:
	if _m.is_empty(): _m = JSON.parse_string(FileAccess.get_file_as_string("res://data/rally/mounts.json"))
	return _m.get(id, {})


## Material de los cristales de los focos: se comparte para encenderlos todos a la vez en cada coche
static func lens() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.80, 0.78, 0.66)
	m.roughness = 0.12
	m.emission_enabled = true
	m.emission = Color(1.0, 0.93, 0.74)
	m.emission_energy_multiplier = 0.25
	return m


static func _plain(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


## r: piezas montadas. Devuelve el nodo con todo; los focos usan lens_mat.
static func build(sp: VehicleSpec, r: Dictionary, body_mat: Material, lens_mat: Material, caged: bool) -> Node3D:
	var root := Node3D.new()
	var m := mount(sp.id)
	if m.is_empty(): return root
	var black := _plain(Color(0.016, 0.016, 0.017), 0.62)
	if int(r.get("kit", 0)) > 0:
		if not caged: _cage(root, sp, m)
		_antenna(root, sp, m, black)
		_hooks(root, sp, m)
	if int(r.get("guard", 0)) > 0: _guard(root, sp, int(r.guard))
	if int(r.get("flaps", 0)) > 0: _flaps(root, sp, int(r.get("flapc", 1)))
	if int(r.get("scoop", 0)) > 0: _scoop(root, sp, m, body_mat, black)
	if int(r.get("pods", 0)) > 0: _pods(root, sp, m, int(r.pods), black, lens_mat)
	return root


static func _add(root: Node3D, st: SurfaceTool, mat: Material, nm := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	if nm != "": mi.name = nm
	root.add_child(mi)
	return mi


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _put(st: SurfaceTool, mesh: Mesh, t: Transform3D) -> void: st.append_from(mesh, 0, t)


static func _box(st: SurfaceTool, size: Vector3, t: Transform3D) -> void:
	var b := BoxMesh.new()
	b.size = size
	_put(st, b, t)


static func _at(p: Vector3, rx := 0.0, ry := 0.0) -> Transform3D: return Transform3D(Basis.from_euler(Vector3(rx, ry, 0.0)), p)


## Altura medida a lo largo de una lista [z, y], con huecos
static func _y(l: Array, z: float) -> float:
	var a: Array = []
	for q in l: if q[1] != null: a.append(q)
	if a.is_empty(): return 0.0
	if z <= float(a[0][0]): return float(a[0][1])
	for i in range(1, a.size()): if z <= float(a[i][0]): return lerpf(a[i - 1][1], a[i][1], (z - float(a[i - 1][0])) / (float(a[i][0]) - float(a[i - 1][0])))
	return float(a[-1][1])


## Medio ancho del habitáculo a una altura (k: 0 bajo la ventanilla, 1 en ella, 2 hombro, 3 borde del techo)
static func _half(sp: VehicleSpec, m: Dictionary, z: float, k: int) -> float:
	var def: float = sp.dimensions.x * [0.49, 0.48, 0.405, 0.36][k]
	var best := def
	var bd := 1e9
	for q in m.cab:
		if q[k + 1] == null: continue
		var d := absf(float(q[0]) - z)
		if d < bd and float(q[k + 1]) > def * 0.72:
			bd = d
			best = float(q[k + 1])
	return minf(best, def * 1.08)


## Tubo de ocho caras que sigue una línea
static func _tube(st: SurfaceTool, pts: Array, r := 0.019) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := b - a
		if d.length() < 0.004: continue
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = d.length() + r * 0.7
		c.radial_segments = 8
		c.rings = 0
		var y := d.normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		_put(st, c, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))


static func _cage(root: Node3D, sp: VehicleSpec, m: Dictionary) -> void:
	var st := _st()
	var top := 0.0
	for q in m.roof: if q[1] != null: top = maxf(top, float(q[1]))
	var z0 := 9.0      # donde empieza el techo de verdad
	var z9 := -9.0
	for q in m.roof:
		if q[1] != null and float(q[1]) > top - 0.055:
			z0 = minf(z0, float(q[0]))
			z9 = maxf(z9, float(q[0]))
	var zr := clampf(sp.cam_cockpit.z + 0.40, z0 + 0.25, maxf(z0 + 0.3, z9 - 0.04))
	var zf: float = float(sp.vis.glass_front) + 0.34
	var roof := func(z: float) -> float: return _y(m.roof, z) - 0.075
	for s in [-1.0, 1.0]:
		var xb := _half(sp, m, zr, 0) - 0.15
		var xs := _half(sp, m, zr, 2) - 0.085
		var xt := _half(sp, m, zr, 3) - 0.10
		var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(s * x, y, z)
		var ys: float = sp.dimensions.y * 0.75
		var hoop := [P.call(xb, 0.30, zr), P.call(xb, ys * 0.72, zr), P.call(xs, ys, zr), P.call(xt, roof.call(zr) - 0.03, zr), P.call(xt - 0.06, roof.call(zr), zr), P.call(0.0, roof.call(zr) + 0.004, zr)]
		_tube(st, hoop)
		var leg := [P.call(xb, 0.34, zf), P.call(xb, minf(_y(m.roof, zf) - 0.10, sp.dimensions.y * 0.60), zf)]
		for t in [0.35, 0.7]:
			var z := lerpf(zf, z0 + 0.06, t)
			leg.append(P.call(lerpf(xb, xt, t), roof.call(z) - 0.02, z))
		leg += [P.call(xt, roof.call(z0 + 0.06) - 0.012, z0 + 0.06), P.call(xt, roof.call(zr) - 0.03, zr)]
		_tube(st, leg)
		_tube(st, [P.call(xb, 0.62, zr), P.call(xb + 0.015, 0.36, zf)], 0.017)
		_tube(st, [P.call(xb, 0.36, zr), P.call(xb + 0.015, 0.60, zf)], 0.017)
		var ze := minf(zr + 0.80, float(sp.vis.glass_rear) + 0.05)
		_tube(st, [P.call(xt - 0.04, roof.call(zr) - 0.02, zr), P.call(xt - 0.02, minf(_y(m.roof, ze) - 0.13, float(sp.vis.belt) - 0.08), ze)], 0.017)
	var xt2 := _half(sp, m, zr, 3) - 0.10
	var xb2 := _half(sp, m, zr, 0) - 0.15
	_tube(st, [Vector3(-xt2 + 0.05, roof.call(zr) - 0.02, zr), Vector3(xb2, 0.42, zr)], 0.017)
	_tube(st, [Vector3(-xb2, 0.52, zr), Vector3(xb2, 0.52, zr)], 0.017)
	_tube(st, [Vector3(-xt2, roof.call(z0 + 0.06) - 0.012, z0 + 0.06), Vector3(xt2, roof.call(z0 + 0.06) - 0.012, z0 + 0.06)], 0.017)
	_add(root, st, _plain(Color(0.20, 0.205, 0.215), 0.45, 0.2), "Jaula")


static func _antenna(root: Node3D, sp: VehicleSpec, m: Dictionary, black: Material) -> void:
	var st := _st()
	var z: float = lerpf(float(sp.vis.glass_front), float(sp.vis.glass_rear), 0.60)
	var y := _y(m.roof, z)
	_tube(st, [Vector3(0.22, y - 0.01, z), Vector3(0.22, y + 0.36, z + 0.11)], 0.0035)
	_tube(st, [Vector3(0.22, y - 0.01, z), Vector3(0.22, y + 0.03, z)], 0.013)
	_add(root, st, black)


## Cinta de remolque delante y detrás
static func _hooks(root: Node3D, sp: VehicleSpec, m: Dictionary) -> void:
	var st := _st()
	var a := AeroKit.mount(sp.id)
	for q in [[float(sp.vis.z_front) - 0.012, float(a.low[0]) + 0.07, 0.42], [float(sp.vis.z_rear) + 0.012, float(a.low[1]) + 0.07, -0.42]]:
		_box(st, Vector3(0.035, 0.11, 0.008), _at(Vector3(q[2], q[1], q[0])))
	_add(root, st, _plain(Color(0.62, 0.012, 0.010), 0.75))


static func _guard(root: Node3D, sp: VehicleSpec, k: int) -> void:
	var st := _st()
	var a := AeroKit.mount(sp.id)
	var y := minf(float(a.low[0]), sp.wheel_radius * 0.72) - 0.02
	var w := sp.track_half * 1.12
	var zf := float(sp.vis.z_front)
	var z1 := sp.front_z + 0.55
	_box(st, Vector3(w, 0.010, z1 - (zf + 0.40)), _at(Vector3(0, y, (z1 + zf + 0.40) * 0.5)))
	_box(st, Vector3(w, 0.010, 0.36), _at(Vector3(0, y + 0.050, zf + 0.245), deg_to_rad(16.5)))
	for x in [-0.30, -0.10, 0.10, 0.30]: _box(st, Vector3(0.014, 0.012, z1 - zf - 0.55), _at(Vector3(x * w * 1.3, y - 0.008, (z1 + zf + 0.45) * 0.5)))
	_add(root, st, _plain(Color(0.60, 0.61, 0.62), 0.36, 0.9) if k == 1 else _plain(Color(0.055, 0.052, 0.045), 0.42, 0.35))


static func _flaps(root: Node3D, sp: VehicleSpec, col: int) -> void:
	var st := _st()
	var low := 0.075
	var up := sp.wheel_radius * 0.98
	for z in [sp.front_z, sp.rear_z]:
		for s in [-1.0, 1.0]:
			_box(st, Vector3(0.25, up - low, 0.007), _at(Vector3(s * (sp.track_half + 0.02), (up + low) * 0.5, z + sp.wheel_radius + 0.085), deg_to_rad(-5.0)))
	_add(root, st, _plain(Look.COLORS[clampi(col, 0, Look.COLORS.size() - 1)][1], 0.7))


## Dónde apoya la toma de techo: (principio, largo). Busca el trozo más llano y alto; si el techo es corto, la pieza se acorta.
static func scoop_at(roof: Array) -> Vector2:
	var a := roof.filter(func(q: Array) -> bool: return q[1] != null)
	var top := 0.0
	for q in a: top = maxf(top, float(q[1]))
	var best := Vector2(float(a[0][0]) + 0.09, 0.40)
	var least := 1e9
	for L: float in [0.40, 0.30, 0.22]:
		var z := float(a[0][0])
		while z + L <= float(a[-1][0]):
			var y0 := _y(a, z)
			var y1 := _y(a, z + L)
			var bad := maxf(0.0, y0 - y1 - 0.02) * 3.0 + maxf(0.0, y1 - y0 - 0.05) * 2.0 + maxf(0.0, top - 0.06 - y0) * 2.0 + absf(_y(a, z + L * 0.5) - (y0 + y1) * 0.5) * 2.0
			if bad < least - 0.004:
				least = bad
				best = Vector2(z, L)
			z += 0.02
		if least < 0.06: break
	return best


static func _scoop(root: Node3D, sp: VehicleSpec, m: Dictionary, mat: Material, black: Material) -> void:
	var at := scoop_at(m.roof)
	var z0 := at.x
	var st := _st()
	var w := 0.15
	var h := 0.062
	var L := at.y
	var y0 := _y(m.roof, z0) - 0.012
	var y1 := _y(m.roof, z0 + L) - 0.006
	var a := [Vector3(-w, y0, z0), Vector3(-w * 0.94, y0 + h, z0 + 0.03), Vector3(w * 0.94, y0 + h, z0 + 0.03), Vector3(w, y0, z0)]
	var b := [Vector3(-w * 0.8, y1, z0 + L), Vector3(-w * 0.75, y1 + 0.004, z0 + L), Vector3(w * 0.75, y1 + 0.004, z0 + L), Vector3(w * 0.8, y1, z0 + L)]
	var mid := []
	for i in 4: mid.append((a[i] as Vector3).lerp(b[i], 0.5) + Vector3(0, 0.014 if i in [1, 2] else 0.0, 0))
	for seg in [[a, mid], [mid, b]]:
		for i in 3: AeroKit._quad(st, seg[0][i], seg[0][i + 1], seg[1][i + 1], seg[1][i], 1)
	st.generate_normals()
	st.generate_tangents()
	_add(root, st, mat)
	var st2 := _st()
	AeroKit._quad(st2, a[0] + Vector3(0.012, 0.012, 0.012), a[3] + Vector3(-0.012, 0.012, 0.012), a[2] + Vector3(-0.012, -0.010, 0.004), a[1] + Vector3(0.012, -0.010, 0.004))
	st2.generate_normals()
	var bk: StandardMaterial3D = black.duplicate()
	bk.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(root, st2, bk)


## Posición de cada foco: [centro, radio]
static func lamps(sp: VehicleSpec, k: int) -> Array:
	var m := mount(sp.id)
	if m.is_empty() or k <= 0: return []
	var ly := float(sp.vis.lamp[1])
	var nose := func(x: float, y: float) -> float:
		var best := float(sp.vis.z_front)
		var bd := 1e9
		for q in m.nose:
			var z: Variant = q[1 if x < 0.45 else 2]
			if z == null or float(z) > float(sp.vis.z_front) + 0.55: continue
			var d := absf(float(q[0]) - y)
			if d < bd:
				bd = d
				best = float(z)
		return best
	var out := []
	if k == 1:
		var y := ly - 0.17
		for s in [-1.0, 1.0]: out.append([Vector3(s * 0.33, y, nose.call(0.30, y) - 0.055), 0.088])
	else:
		var hz := float(m.hood[0][0]) + (0.02 if k == 2 else -0.04)
		for q in m.hood:
			if q[1] != null and float(q[1]) > ly - 0.10:
				hz = maxf(hz, float(q[0]) + (0.0 if k == 2 else -0.05))
				break
		var y := _y(m.hood, hz) + 0.105
		if k == 2: for x in [-0.36, -0.13, 0.13, 0.36]: out.append([Vector3(x, y - 0.012 * absf(x), hz), 0.092])
		else: for x in [-0.56, -0.335, -0.112, 0.112, 0.335, 0.56]: out.append([Vector3(x, y - 0.03 * absf(x), hz + 0.10 * absf(x)), 0.094])
	return out


static func _pods(root: Node3D, sp: VehicleSpec, m: Dictionary, k: int, black: Material, lens_mat: Material) -> void:
	var st := _st()
	var gl := _st()
	var ring := _st()
	var L := lamps(sp, k)
	for q in L:
		var p: Vector3 = q[0]
		var r: float = q[1]
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r * 0.62
		c.height = 0.085
		c.radial_segments = 20
		c.rings = 0
		var face := Basis(Vector3.RIGHT, -PI * 0.5)      # la boca mira hacia delante (-Z)
		_put(st, c, Transform3D(face, p + Vector3(0, 0, 0.03)))
		var d := SphereMesh.new()
		d.radius = r * 0.90
		d.height = 0.05
		d.radial_segments = 20
		d.rings = 6
		_put(gl, d, Transform3D(face, p - Vector3(0, 0, 0.010)))
		var t := TorusMesh.new()
		t.inner_radius = r * 0.88
		t.outer_radius = r * 1.03
		t.rings = 20
		t.ring_segments = 6
		_put(ring, t, Transform3D(face, p - Vector3(0, 0, 0.013)))
		if k > 1: _box(st, Vector3(0.022, 0.14, 0.03), _at(p + Vector3(0, -0.105, 0.04)))
		else: _box(st, Vector3(0.05, 0.03, 0.14), _at(p + Vector3(0, -0.02, 0.10)))
	if k > 1:
		var y := (L[0][0] as Vector3).y - 0.075
		var span: float = (L[-1][0] as Vector3).x * 2.0 + 0.10
		_box(st, Vector3(span, 0.022, 0.022), _at(Vector3(0, y, (L[int(L.size() * 0.5)][0] as Vector3).z + 0.055)))
	_add(root, st, black)
	_add(root, gl, lens_mat, "Lentes")
	_add(root, ring, _plain(Color(0.55, 0.55, 0.56), 0.22, 0.95))
