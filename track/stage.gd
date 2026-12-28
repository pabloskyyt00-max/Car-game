class_name Stage
extends Track
## Un tramo de rally: levanta la carretera, las cunetas, el monte y todo lo que hay al lado a partir de los números de data/rally.
const Q_TREE := 0.1
var sd: StageData
var clock_label: Label3D
var clock_mat: StandardMaterial3D
var _ey := {}                ## lado -> alturas de las columnas de la cuneta respecto al borde (cm)
var _cols: Array = []
var _bodies := {}            ## clase de piso -> caras para la colisión
var _solid := PackedVector3Array()


func load_track(sid: String) -> void:
	progress.emit("Leyendo las notas del tramo", 0.05)
	await get_tree().process_frame
	data = StageData.load_stage(sid, true)
	sd = data
	_cols = sd.head.cols
	_ey = {-1: _blob("edge_l"), 1: _blob("edge_r")}
	if sd.reverse: _turn_edges()
	_make_materials()
	_model = Node3D.new()
	add_child(_model)
	progress.emit("Abriendo el camino", 0.15)
	await get_tree().process_frame
	_road()
	await get_tree().process_frame
	for side in [-1, 1]:
		_verge(side)
		await get_tree().process_frame
	progress.emit("Levantando el monte", 0.35)
	await get_tree().process_frame
	_land()
	await get_tree().process_frame
	_far()
	progress.emit("Muros, guardarraíles y casas", 0.5)
	await get_tree().process_frame
	_runs()
	_houses()
	_tapes()
	_props()
	_arches()
	progress.emit("Preparando el piso", 0.6)
	await get_tree().process_frame
	for k in _bodies: _solidify(_bodies[k], k)
	if _solid.size() > 0: _solidify(_solid, 100)
	_bodies.clear()
	_solid = PackedVector3Array()
	progress.emit("Plantando el bosque y llamando al público", 0.75)
	await get_tree().process_frame
	_nature()
	_make_line()
	sd.body = PackedByteArray()
	_ey.clear()
	apply_quality()
	Settings.changed.connect(apply_quality)
	progress.emit("Listo", 1.0)


# --- Datos --------------------------------------------------------------------------------------------------------------
func _blob(k: String) -> PackedInt32Array:
	var b: Array = sd.head.blobs[k]
	var o := PackedInt32Array()
	var n := int(b[1])
	o.resize(n)
	var at := int(b[0])
	var raw := sd.body
	for i in n: o[i] = raw.decode_s16(at + i * 2)
	return o


## Al revés, la cuneta izquierda es la que era derecha y empieza por el final
func _turn_edges() -> void:
	var nc := _cols.size()
	var out := {}
	for side in [-1, 1]:
		var a: PackedInt32Array = _ey[-side]
		var o := PackedInt32Array()
		o.resize(a.size())
		for i in sd.n: for c in nc: o[i * nc + c] = a[(sd.n - 1 - i) * nc + c]
		out[side] = o
	_ey = out


func _row(i: int) -> int:      # punto del eje de un dato guardado en el sentido original
	return sd.n - 1 - i if sd.reverse else i


func _make_materials() -> void:
	var th := data.theme
	var tx := {"gravel_a": _tex("gravel_a"), "gravel_n": _tex("gravel_n"), "grass_a": _tex("grass_a"), "grass_n": _tex("grass_n"), "tex_a": _tex("asphalt_a"), "tex_n": _tex("asphalt_n"), "noise": _tex("noise")}
	var d: Array = th.dirt
	var earth := (Color(d[0], d[1], d[2]).srgb_to_linear() * 0.19).linear_to_srgb()
	var base := {"dirt": earth, "tint": _v3(th.get("grass", [1, 1, 1])), "rock_tint": _v3(th.get("rock", [1, 1, 1])), "dryness": float(th.get("dry", 0.0)), "sand": float(th.get("sand", 0.0)), "white": float(th.get("white", 0.0))}
	for k in [["tierra", 0], ["asfalto", 1], ["nieve", 2], ["cuneta", 3], ["monte", 4]]: mats[k[0]] = _shader("rally", tx.merged(base).merged({"kind": k[1]}))
	mats.mountain = _shader("ground", {"grass_a": tx.grass_a, "grass_n": tx.grass_n, "gravel_a": tx.gravel_a, "gravel_n": tx.gravel_n, "noise": tx.noise, "kind": 3, "tint": base.tint, "rock_tint": base.rock_tint, "sand": base.sand, "dryness": base.dryness,
		"snow_line": 420.0 * (1.0 - float(th.snow)) - (900.0 if float(th.get("white", 0.0)) > 0.0 else 0.0) if th.has("snow") else 100000.0})
	mats.water = _shader("water", {"noise": tx.noise})
	mats.armco = _std(Color(0.55, 0.57, 0.59), 0.38, 0.9)
	mats.metal = _std(Color(0.36, 0.37, 0.39), 0.45, 0.85)
	mats.white = _std(Color(0.80, 0.80, 0.79), 0.55)
	mats.black = _std(Color(0.018, 0.018, 0.02), 0.6)
	var rk: Array = th.get("rock", [1, 1, 1])
	mats.stone = _std(Color(1.35 * rk[0], 1.32 * rk[1], 1.42 * rk[2]) * (0.9 if th.get("white", 0.0) == 0.0 else 1.3), 0.95, 0.0, "gravel_a", 0.55, "gravel_n")
	mats.stone.vertex_color_use_as_albedo = true
	mats.wood = _std(Color(1.5, 1.3, 1.15), 0.9, 0.0, "bark_a", 1.0)
	mats.straw = _std(Color(2.3, 1.75, 1.6), 0.95, 0.0, "grass_a", 1.2)
	mats.plaster = _std(Color.WHITE, 0.9, 0.0, "concrete_a", 0.35)
	mats.plaster.vertex_color_use_as_albedo = true
	mats.roof = _std(Color(0.62, 0.30, 0.19) if float(th.get("white", 0.0)) == 0.0 else Color(1.25, 1.3, 1.4), 0.85, 0.0, "concrete_a", 0.9)
	mats.roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats.window = _std(Color(0.03, 0.04, 0.05), 0.1, 0.2)
	mats.chevron = _std(Color(0.95, 0.95, 0.95), 0.5, 0.0, "chevron")
	mats.chevron.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats.tape = _std(Color.WHITE, 0.6)
	mats.tape.vertex_color_use_as_albedo = true
	mats.tape.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats.red = _std(Color(0.62, 0.04, 0.03), 0.5)
	mats.arch = _std(Color(0.80, 0.16, 0.03), 0.42)
	mats.cloth = _std(Color(0.80, 0.80, 0.78), 0.8)
	mats.cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lamp_mat = _std(Color(0.8, 0.8, 0.78), 0.4)
	_lamp_mat.emission = Color(1.0, 0.93, 0.80)
	_garage_mat = _lamp_mat


# --- Mallas -------------------------------------------------------------------------------------------------------------
func _mesh(nm: String, v: PackedVector3Array, nr: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, col: PackedColorArray, ix: PackedInt32Array, mat: Material, shadow := false) -> MeshInstance3D:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nr
	a[Mesh.ARRAY_TEX_UV] = uv
	if uv2.size() > 0: a[Mesh.ARRAY_TEX_UV2] = uv2
	if col.size() > 0: a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_model.add_child(mi)
	return mi


## Índices de una rejilla de a × b puntos vista desde arriba
static func _quads(a: int, b: int, flip: bool) -> PackedInt32Array:
	var ix := PackedInt32Array()
	ix.resize((a - 1) * (b - 1) * 6)
	var o := 0
	for i in a - 1:
		for j in b - 1:
			var p := i * b + j
			if flip:
				ix[o] = p; ix[o + 1] = p + b; ix[o + 2] = p + b + 1; ix[o + 3] = p; ix[o + 4] = p + b + 1; ix[o + 5] = p + 1
			else:
				ix[o] = p; ix[o + 1] = p + b + 1; ix[o + 2] = p + b; ix[o + 3] = p; ix[o + 4] = p + 1; ix[o + 5] = p + b + 1
			o += 6
	return ix


func _faces(surf: int) -> PackedVector3Array:
	if not _bodies.has(surf): _bodies[surf] = PackedVector3Array()
	return _bodies[surf]


func road_h(i: int, d: float) -> float:
	return sd.y[i] - sd.bank[i] * d - float(sd.head.crown) * pow(absf(d), 1.5) / sqrt(maxf(sd.half_width[i], 1.0))


func _road() -> void:
	const C := 9
	var n := sd.n
	var P := PackedVector3Array()
	P.resize(n * C)
	var rt := PackedVector3Array()
	rt.resize(n)
	for i in n:
		var r := sd.right(clampf(i * sd.step, sd.step * 2.0, sd.length - sd.step * 3.0))
		rt[i] = r
		var hw := sd.half_width[i]
		for j in C:
			var d := (j * 0.25 - 1.0) * hw
			P[i * C + j] = Vector3(sd.x[i] + r.x * d, road_h(i, d), sd.z[i] + r.z * d)
	_rt = rt
	_edge_n = {-1: PackedVector3Array(), 1: PackedVector3Array()}
	for k in _edge_n: _edge_n[k].resize(n)
	var N := PackedVector3Array()
	N.resize(n * C)
	for i in n:
		var a := maxi(i - 1, 0) * C
		var b := mini(i + 1, n - 1) * C
		for j in C:
			var q := i * C + j
			N[q] = (P[i * C + mini(j + 1, C - 1)] - P[i * C + maxi(j - 1, 0)]).cross(P[b + j] - P[a + j]).normalized()
		_edge_n[-1][i] = N[i * C]
		_edge_n[1][i] = N[i * C + C - 1]
	var from := 0
	var part := 0
	while from < n - 1:
		var to := mini(from + 50, n - 1)
		for i in range(from + 1, to): if sd.surf[i] != sd.surf[from]:
			to = i
			break
		var m := to - from + 1
		var uv := PackedVector2Array()
		var u2 := PackedVector2Array()
		var cl := PackedColorArray()
		uv.resize(m * C)
		u2.resize(m * C)
		cl.resize(m * C)
		for i in m:
			var k := from + i
			var col := Color(sd.half_width[k] / 16.0, 0.0, clampf(absf(sd.curv[k]) * 22.0, 0.0, 1.0))
			for j in C:
				uv[i * C + j] = Vector2((j * 0.25 - 1.0) * sd.half_width[k], k * sd.step)
				u2[i * C + j] = Vector2(sd.line[k], sd.half_width[k])
				cl[i * C + j] = col
		var ix := _quads(m, C, true)
		var su: int = sd.surf[from]
		var v := P.slice(from * C, (to + 1) * C)
		_mesh("road_%02d" % part, v, N.slice(from * C, (to + 1) * C), uv, u2, cl, ix, mats[{Surfaces.DIRT: "tierra", Surfaces.SNOW: "nieve"}.get(su, "asfalto")])
		_soup(su, v, ix)
		part += 1
		from = to


var _rt := PackedVector3Array()
var _edge_n := {}


func _soup(su: int, v: PackedVector3Array, ix: PackedInt32Array) -> void:
	var f := _faces(su)
	var o := f.size()
	f.resize(o + ix.size())
	for i in ix.size(): f[o + i] = v[ix[i]]
	_bodies[su] = f


## Distancia al borde de la columna c en el punto i, y altura
func _col_d(side: int, i: int, c: int) -> float:
	var vs: float = sd.vs_l[i] if side < 0 else sd.vs_r[i]
	var last := _cols.size() - 2
	return float(_cols[c]) * vs if c < last else float(_cols[last - 1]) * vs + float(_cols[c]) * maxf(vs, 0.25)


func verge_y(side: int, i: int, d: float) -> float:
	var nc := _cols.size()
	var base := road_h(i, side * sd.half_width[i])
	var e: PackedInt32Array = _ey[side]
	var a := 0.0
	for c in range(1, nc):
		var b := _col_d(side, i, c)
		if d <= b or c == nc - 1: return base + 0.01 * lerpf(e[i * nc + c - 1], e[i * nc + c], clampf((d - a) / maxf(b - a, 0.01), 0.0, 1.0))
		a = b
	return base


func _verge(side: int) -> void:
	var nc := _cols.size()
	var n := sd.n
	var e: PackedInt32Array = _ey[side]
	var P := PackedVector3Array()
	P.resize(n * nc)
	for i in n:
		var r := _rt[i] * side
		var hw := sd.half_width[i]
		var base := road_h(i, side * hw)
		for c in nc:
			var d := hw + _col_d(side, i, c)
			P[i * nc + c] = Vector3(sd.x[i] + r.x * d, base + e[i * nc + c] * 0.01, sd.z[i] + r.z * d)
	var N := PackedVector3Array()
	N.resize(n * nc)
	for i in n:
		var a := maxi(i - 1, 0) * nc
		var b := mini(i + 1, n - 1) * nc
		for c in nc:
			var q := (P[i * nc + mini(c + 1, nc - 1)] - P[i * nc + maxi(c - 1, 0)]).cross(P[b + c] - P[a + c]) * side
			N[i * nc + c] = q.normalized() if c > 0 else (q.normalized() + _edge_n[side][i]).normalized()
	var snow := float(sd.theme.get("white", 0.0)) > 0.0
	var from := 0
	var part := 0
	while from < n - 1:
		var to := mini(from + 50, n - 1)
		var m := to - from + 1
		var uv := PackedVector2Array()
		var u2 := PackedVector2Array()
		uv.resize(m * nc)
		u2.resize(m * nc)
		for i in m:
			for c in nc:
				var d := _col_d(side, from + i, c)
				uv[i * nc + c] = Vector2(side * (sd.half_width[from + i] + d), (from + i) * sd.step)
				u2[i * nc + c] = Vector2(d, side)
		var ix := _quads(m, nc, side > 0)
		var v := P.slice(from * nc, (to + 1) * nc)
		_mesh("verge_%s_%02d" % ["l" if side < 0 else "r", part], v, N.slice(from * nc, (to + 1) * nc), uv, u2, PackedColorArray(), ix, mats.cuneta)
		# la cuneta de tierra agarra casi como el camino; más allá, hierba
		var inner := PackedInt32Array()
		var outer := PackedInt32Array()
		for i in m - 1:
			for c in nc - 1:
				var k := (i * (nc - 1) + c) * 6
				(inner if c < 3 else outer).append_array(ix.slice(k, k + 6))
		_soup(Surfaces.SNOW if snow else Surfaces.DIRT, v, inner)
		_soup(Surfaces.SNOW if snow else Surfaces.GRASS, v, outer)
		part += 1
		from = to


## Monte: losetas de 96 m, finas junto al camino y gruesas a lo lejos (estas, agrupadas de cuatro en cuatro)
func _land() -> void:
	var ts := float(sd.head.tile)
	var o0: Array = sd.head.origin
	var su := Surfaces.SNOW if float(sd.theme.get("white", 0.0)) > 0.0 else Surfaces.GRASS
	for lv in [["near", 6.0, 1], ["mid", 24.0, 4]]:
		var tl := _blob(lv[0])
		var hh := _blob(lv[0] + "_h")
		var st: float = lv[1]
		var m := int(ts / st) + 1
		var at := {}
		for t in tl.size() / 2: at[Vector2i(tl[t * 2], tl[t * 2 + 1])] = t * m * m
		var sets := {}
		for k in at:
			var g: Vector2i = k / int(lv[2])
			if not sets.has(g): sets[g] = []
			sets[g].append(k)
		var ring := m + 2      # con un faldón alrededor que tapa las grietas entre losetas
		var one := _quads(ring, ring, true)
		for g in sets:
			var v := PackedVector3Array()
			var nr := PackedVector3Array()
			var uv := PackedVector2Array()
			var ix := PackedInt32Array()
			for k: Vector2i in sets[g]:
				var b: int = at[k]
				var bx := float(o0[0]) + k.x * ts
				var bz := float(o0[1]) + k.y * ts
				var L: int = at.get(k + Vector2i(-1, 0), -1)
				var R: int = at.get(k + Vector2i(1, 0), -1)
				var U: int = at.get(k + Vector2i(0, -1), -1)
				var D: int = at.get(k + Vector2i(0, 1), -1)
				var v0 := v.size()
				v.resize(v0 + ring * ring)
				nr.resize(v0 + ring * ring)
				uv.resize(v0 + ring * ring)
				for a in ring:
					var i := clampi(a - 1, 0, m - 1)
					for c in ring:
						var j := clampi(c - 1, 0, m - 1)
						var q := b + i * m + j
						var hx0 := hh[q - m] if i > 0 else (hh[L + (m - 2) * m + j] if L >= 0 else hh[q])
						var hx1 := hh[q + m] if i < m - 1 else (hh[R + m + j] if R >= 0 else hh[q])
						var hz0 := hh[q - 1] if j > 0 else (hh[U + i * m + m - 2] if U >= 0 else hh[q])
						var hz1 := hh[q + 1] if j < m - 1 else (hh[D + i * m + 1] if D >= 0 else hh[q])
						var w := v0 + a * ring + c
						var skirt := a == 0 or c == 0 or a == ring - 1 or c == ring - 1
						v[w] = Vector3(bx + i * st, hh[q] * 0.05 - (3.0 if skirt else 0.0), bz + j * st)
						nr[w] = Vector3((hx0 - hx1) * 0.05, 2.0 * st, (hz0 - hz1) * 0.05).normalized()
						uv[w] = Vector2(v[w].x, v[w].z)
				var i0 := ix.size()
				ix.append_array(one)
				if v0 > 0: for z in range(i0, ix.size()): ix[z] += v0
				if st < 10.0 and _close(bx + ts * 0.5, bz + ts * 0.5, 112.0): _soup_from(su, v, one, v0)
			_mesh("terrain_%s_%d_%d" % [lv[0], g.x, g.y], v, nr, uv, PackedVector2Array(), PackedColorArray(), ix, mats.monte, st < 10.0 and not lite)


func _soup_from(su: int, v: PackedVector3Array, ix: PackedInt32Array, v0: int) -> void:
	var f := _faces(su)
	var o := f.size()
	f.resize(o + ix.size())
	for i in ix.size(): f[o + i] = v[v0 + ix[i]]
	_bodies[su] = f


func _close(px: float, pz: float, r: float) -> bool:
	for i in range(0, sd.n, 8): if absf(sd.x[i] - px) < r and absf(sd.z[i] - pz) < r: return true
	return false


func _far() -> void:
	var M: Dictionary = sd.head.mount
	var h := _blob("mount")
	var rr: Array = M.r
	var b: Array = M.b
	var nr_ := rr.size()
	var na := b.size()
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in na:
		var a := TAU * i / (na - 1)
		for j in nr_:
			var r := float(b[i]) + float(rr[j]) - 10.0
			v.append(Vector3(float(M.c[0]) + cos(a) * r, h[i * nr_ + j] * 0.05, float(M.c[1]) + sin(a) * r))
			uv.append(Vector2(v[-1].x, v[-1].z))
	var nr := PackedVector3Array()
	for i in na:
		for j in nr_:
			var d1 := v[i * nr_ + mini(j + 1, nr_ - 1)] - v[i * nr_ + maxi(j - 1, 0)]
			var d2 := v[posmod(i + 1, na - 1) * nr_ + j] - v[posmod(i - 1, na - 1) * nr_ + j]
			var q := d1.cross(d2).normalized()
			nr.append(q if q.y > 0.0 else -q)
	var mi := _mesh("mountains", v, nr, uv, PackedVector2Array(), PackedColorArray(), _quads(na, nr_, false), mats.mountain)
	mi.extra_cull_margin = 2000.0
	if sd.head.sea:
		var pm := PlaneMesh.new()
		pm.size = Vector2(14000, 14000)
		pm.subdivide_width = 6
		pm.subdivide_depth = 6
		pm.material = mats.water
		var w := MeshInstance3D.new()
		w.name = "sea"
		w.mesh = pm
		w.position = Vector3(float(M.c[0]), -2.2, float(M.c[1]))
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.extra_cull_margin = 2000.0
		_model.add_child(w)


## Colisión. Los muros van en la capa de los sólidos: las ruedas no se suben a ellos.
func _solidify(f: PackedVector3Array, su: int) -> void:
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = su >= 100
	sh.set_faces(f)
	var b := _static(su >= 100)
	b.set_meta("surface", 0 if su >= 100 else su)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	b.add_child(cs)


func _static(hard: bool) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 2 if hard else 1
	b.collision_mask = 0
	b.set_meta("surface", 0)
	if hard:
		var pm := PhysicsMaterial.new()
		pm.friction = 0.3
		pm.bounce = 0.08
		b.physics_material_override = pm
	add_child(b)
	return b


## Prisma a lo largo del camino: perfil de puntos [separación, altura] desde el borde
func _extrude(nm: String, side: int, a: int, b: int, prof: Array, mat: Material, jitter := 0.0, solid_h := 0.0) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var c := prof.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = a * 7919 + b * 31 + side
	var wallv := PackedVector3Array()
	for i in range(a, b + 1):
		var r := _rt[i] * side
		var hw := sd.half_width[i]
		var d0 := float(prof[0][0])
		var y0 := verge_y(side, i, d0)
		var t := 0.82 + 0.36 * rng.randf()
		for q in prof:
			var d := hw + float(q[0]) + (rng.randf_range(-jitter, jitter) * 0.5 if float(q[1]) > 0.1 else 0.0)
			v.append(Vector3(sd.x[i] + r.x * d, y0 + float(q[1]) + (rng.randf_range(-jitter, jitter) if float(q[1]) > 0.3 else 0.0), sd.z[i] + r.z * d))
			uv.append(Vector2(i * sd.step, float(q[1]) + float(q[0]) - d0))
			col.append(Color(t, t, t))
		if solid_h > 0.0:
			var d := hw + d0
			var p := Vector3(sd.x[i] + r.x * d, y0, sd.z[i] + r.z * d)
			wallv.append(p - Vector3(0, 0.8, 0))
			wallv.append(p + Vector3(0, solid_h, 0))
	var m := b - a + 1
	var ix := _quads(m, c, side > 0)
	var nr := PackedVector3Array()
	nr.resize(v.size())
	for k in range(0, ix.size(), 3):
		var q := (v[ix[k + 2]] - v[ix[k]]).cross(v[ix[k + 1]] - v[ix[k]])
		for z in 3: nr[ix[k + z]] += q
	for k in nr.size(): nr[k] = nr[k].normalized()
	_mesh(nm, v, nr, uv, PackedVector2Array(), col, ix, mat, not lite)
	if solid_h > 0.0:
		var wi := _quads(m, 2, false)
		var o := _solid.size()
		_solid.resize(o + wi.size())
		for k in wi.size(): _solid[o + k] = wallv[wi[k]]


var _posts: Array[Transform3D] = []


func _runs() -> void:
	var k := 0
	for r in sd.head.runs:
		var a := int(r[1])
		var b := int(r[2])
		var side := int(r[3])
		if sd.reverse:
			var t := a
			a = _row(b)
			b = _row(t)
			side = -side
		var off := float(r[4])
		var from := a
		while from < b:      # por trozos de 60 m, que se dejan de dibujar lejos
			var to := mini(from + 30, b)
			var nm := "barrier_%03d" % k
			if r[0] == "muro": _extrude(nm, side, from, to, [[off, -0.5], [off + 0.03, 0.45], [off + 0.05, 0.92], [off + 0.42, 0.95], [off + 0.5, -0.8]], mats.stone, 0.05, 1.0)
			else: _extrude(nm, side, from, to, [[off, 0.42], [off - 0.05, 0.48], [off - 0.05, 0.54], [off, 0.59], [off - 0.05, 0.64], [off - 0.05, 0.70], [off, 0.76], [off + 0.02, 0.76], [off + 0.02, 0.42]], mats.armco, 0.0, 0.95)
			k += 1
			from = to
		if r[0] == "rail":
			for i in range(a, b + 1):
				var rr := _rt[i] * side
				var d := sd.half_width[i] + off + 0.08
				_posts.append(Transform3D(Basis(Vector3.UP, atan2(rr.x, rr.z)), Vector3(sd.x[i] + rr.x * d, verge_y(side, i, off) - 0.22, sd.z[i] + rr.z * d)))


# --- Lo de los lados ----------------------------------------------------------------------------------------------------
func _houses() -> void:
	if (sd.head.houses as Array).is_empty(): return
	var body := _static(true)
	var walls := [Color(1.32, 1.30, 1.24), Color(1.25, 1.10, 0.86), Color(0.92, 0.86, 0.80)]
	for h in sd.head.houses:
		var w := float(h[4])
		var l := float(h[5])
		var hh := float(h[6]) + float(h[7])
		var xf := Transform3D(Basis(Vector3.UP, float(h[3])), Vector3(h[0], float(h[1]) - 0.3, h[2]))
		var wl := SurfaceTool.new()
		var rf := SurfaceTool.new()
		var gl := SurfaceTool.new()
		for s in [wl, rf, gl]: s.begin(Mesh.PRIMITIVE_TRIANGLES)
		wl.set_color(walls[int(h[8])])
		var hx := w * 0.5
		var hz := l * 0.5
		var top := hh + 0.3
		var ridge := top + w * 0.30
		for sx in [-1.0, 1.0]: _quad(wl, Vector3(sx * hx, 0, -hz * sx), Vector3(sx * hx, 0, hz * sx), Vector3(sx * hx, top, hz * sx), Vector3(sx * hx, top, -hz * sx))
		for sz in [-1.0, 1.0]:
			_quad(wl, Vector3(hx * sz, 0, sz * hz), Vector3(-hx * sz, 0, sz * hz), Vector3(-hx * sz, top, sz * hz), Vector3(hx * sz, top, sz * hz))
			_tri(wl, Vector3(hx * sz, top, sz * hz), Vector3(-hx * sz, top, sz * hz), Vector3(0, ridge, sz * hz))
		for sx in [-1.0, 1.0]: _quad(rf, Vector3(sx * (hx + 0.35), top - 0.21, -(hz + 0.3) * sx), Vector3(sx * (hx + 0.35), top - 0.21, (hz + 0.3) * sx), Vector3(0, ridge + 0.06, (hz + 0.3) * sx), Vector3(0, ridge + 0.06, -(hz + 0.3) * sx))
		var floors := 1 if float(h[6]) < 4.0 else 2
		for f in floors:
			var y := float(h[7]) + 1.4 + f * 2.7
			for sx in [-1.0, 1.0]:
				for k in maxi(1, int(l / 3.2)):
					var z := (k + 0.5) / maxi(1, int(l / 3.2)) * l - hz
					_quad(gl, Vector3(sx * (hx + 0.02), y, z - 0.45 * sx), Vector3(sx * (hx + 0.02), y, z + 0.45 * sx), Vector3(sx * (hx + 0.02), y + 1.15, z + 0.45 * sx), Vector3(sx * (hx + 0.02), y + 1.15, z - 0.45 * sx))
			for sz in [-1.0, 1.0]:
				var y0 := y if f > 0 else float(h[7]) + 0.3
				_quad(gl, Vector3(0.5 * sz, y0, sz * (hz + 0.02)), Vector3(-0.5 * sz, y0, sz * (hz + 0.02)), Vector3(-0.5 * sz, y0 + (1.15 if f > 0 else 2.1), sz * (hz + 0.02)), Vector3(0.5 * sz, y0 + (1.15 if f > 0 else 2.1), sz * (hz + 0.02)))
		var m := ArrayMesh.new()
		for s in [[wl, mats.plaster], [rf, mats.roof], [gl, mats.window]]:
			s[0].generate_normals()
			s[0].set_material(s[1])
			s[0].commit(m)
		var mi := MeshInstance3D.new()
		mi.name = "barrier_casa"
		mi.mesh = m
		mi.transform = xf
		_model.add_child(mi)
		var bx := BoxShape3D.new()
		bx.size = Vector3(w, top, l)
		var cs := CollisionShape3D.new()
		cs.shape = bx
		cs.transform = xf * Transform3D(Basis(), Vector3(0, top * 0.5, 0))
		body.add_child(cs)


static func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var w := a.distance_to(b)
	var h := b.distance_to(c)
	for q in [[a, 0, h], [c, w, 0], [b, w, h], [a, 0, h], [d, 0, 0], [c, w, 0]]:
		s.set_uv(Vector2(q[1], q[2]))
		s.add_vertex(q[0])


static func _tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	for p in [a, c, b]:
		s.set_uv(Vector2(p.x, p.y))
		s.add_vertex(p)


## Punto a "o" metros del borde, sobre lo que haya allí
func beside(s: float, side: int, o: float) -> Vector3:
	var i := clampi(roundi(s / sd.step), 0, sd.n - 1)
	var r := _rt[i] * side
	var d := sd.half_width[i] + o
	return Vector3(sd.x[i] + r.x * d, verge_y(side, i, o), sd.z[i] + r.z * d)


## Cinta de público
func _tapes() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var some := false
	for t in sd.head.tape:
		var s0 := float(t[0])
		var s1 := float(t[1])
		var side := int(t[2])
		if sd.reverse:
			var last := (sd.n - 1) * sd.step
			var q := s0
			s0 = last - s1
			s1 = last - q
			side = -side
		var n := maxi(2, int((s1 - s0) / 3.0))
		var prev := Vector3.INF
		for i in n + 1:
			var p := beside(lerpf(s0, s1, float(i) / n), side, float(t[3]))
			_sticks.append(Transform3D(Basis(), p))
			if prev != Vector3.INF:
				some = true
				for j in 4:
					var a := prev.lerp(p, j * 0.25) + Vector3(0, 0.95 - 0.10 * sin(PI * j * 0.25), 0)
					var b := prev.lerp(p, (j + 1) * 0.25) + Vector3(0, 0.95 - 0.10 * sin(PI * (j + 1) * 0.25), 0)
					st.set_color(Color(0.75, 0.04, 0.03) if j % 2 == 0 else Color(0.85, 0.85, 0.85))
					st.set_normal(Vector3.UP)
					for v: Vector3 in [a, b, b + Vector3(0, 0.08, 0), a, b + Vector3(0, 0.08, 0), a + Vector3(0, 0.08, 0)]: st.add_vertex(v)
			prev = p
	if not some: return
	var m := st.commit()
	m.surface_set_material(0, mats.tape)
	var mi := MeshInstance3D.new()
	mi.name = "barrier_cinta"
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.add_child(mi)


var _sticks: Array[Transform3D] = []


static func _box_mesh(parts: Array) -> ArrayMesh:      # [tamaño, posición, material]
	var by := {}
	for p in parts:
		if not by.has(p[2]): by[p[2]] = SurfaceTool.new()
		var b := BoxMesh.new()
		b.size = p[0]
		by[p[2]].append_from(b, 0, Transform3D(Basis(), p[1]))
	var m := ArrayMesh.new()
	for k in by:
		by[k].set_material(k)
		by[k].commit(m)
	return m


## Copias repartidas en celdas para que solo se dibujen las cercanas
func _scatter(mesh: Mesh, xs: Array, cell := 120.0) -> void:
	var cells := {}
	for t: Transform3D in xs:
		var key := Vector2i(int(floorf(t.origin.x / cell)), int(floorf(t.origin.z / cell)))
		if not cells.has(key): cells[key] = [] as Array[Transform3D]
		cells[key].append(t)
	for key in cells: _small.append(_mm(mesh, cells[key]))


## Un cuerpo sólido por celda con muchas formas iguales
func _solid_many(shape: Shape3D, xs: Array, cell := 180.0) -> void:
	var cells := {}
	for t: Transform3D in xs:
		var key := Vector2i(int(floorf(t.origin.x / cell)), int(floorf(t.origin.z / cell)))
		if not cells.has(key): cells[key] = _static(true)
		var b: StaticBody3D = cells[key]
		var o := b.create_shape_owner(b)
		b.shape_owner_add_shape(o, shape)
		b.shape_owner_set_transform(o, t)


func _props() -> void:
	var white := float(sd.theme.get("white", 0.0)) > 0.0
	if not _posts.is_empty(): _scatter(_box_mesh([[Vector3(0.10, 1.0, 0.14), Vector3(0, 0.45, 0), mats.metal]]), _posts)
	if not _sticks.is_empty(): _scatter(_box_mesh([[Vector3(0.05, 1.15, 0.05), Vector3(0, 0.5, 0), mats.wood]]), _sticks)
	# carteles de curva
	var sg := []
	for s in sd.head.signs:
		var dir := int(s[4]) * (-1 if sd.reverse else 1)
		var i := idx_near(Vector3(s[0], s[1], s[2]))
		var back := Vector3(sd.x[maxi(0, i - 6)], 0, sd.z[maxi(0, i - 6)])
		var yaw := atan2(back.x - float(s[0]), back.z - float(s[2]))
		sg.append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(dir, 1, 1)), Vector3(s[0], s[1], s[2])))
	if not sg.is_empty():
		var m := _box_mesh([[Vector3(0.07, 1.2, 0.05), Vector3(-0.35, 0.45, -0.05), mats.metal], [Vector3(0.07, 1.2, 0.05), Vector3(0.35, 0.45, -0.05), mats.metal]])
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 0.8)
		var q := SurfaceTool.new()
		q.append_from(qm, 0, Transform3D(Basis(), Vector3(0, 1.0, 0.0)))
		q.set_material(mats.chevron)
		q.commit(m)
		_scatter(m, sg)
	# pacas de paja
	var bl := []
	for b in sd.head.bales: bl.append(Transform3D(Basis(Vector3.UP, float(b[3])), Vector3(b[0], b[1], b[2])))
	if not bl.is_empty():
		_scatter(_box_mesh([[Vector3(0.6, 0.55, 1.7), Vector3(0, 0.27, 0), mats.straw], [Vector3(0.55, 0.5, 1.5), Vector3(0, 0.79, 0.08), mats.straw]]), bl)
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.6, 1.1, 1.7)
		_solid_many(bx, bl.map(func(t: Transform3D) -> Transform3D: return t * Transform3D(Basis(), Vector3(0, 0.5, 0))))
	# postes de la luz, o balizas en la nieve
	var po := _blob("poles")
	var ps := []
	for i in po.size() / 3:
		var p := Vector3(po[i * 3] * 0.1, po[i * 3 + 1] * 0.05, po[i * 3 + 2] * 0.1)
		var j := idx_near(p)
		ps.append(Transform3D(Basis(Vector3.UP, atan2(_rt[j].x, _rt[j].z) + PI * 0.5), p))
	if not ps.is_empty():
		if white: _scatter(_box_mesh([[Vector3(0.045, 1.5, 0.045), Vector3(0, 0.7, 0), mats.red], [Vector3(0.05, 0.16, 0.05), Vector3(0, 1.36, 0), mats.white]]), ps)
		else:
			_scatter(_box_mesh([[Vector3(0.20, 7.6, 0.20), Vector3(0, 3.5, 0), mats.wood], [Vector3(0.10, 0.12, 1.7), Vector3(0, 6.7, 0), mats.wood], [Vector3(0.08, 0.16, 0.08), Vector3(0, 6.85, -0.7), mats.white], [Vector3(0.08, 0.16, 0.08), Vector3(0, 6.85, 0.7), mats.white]]), ps, 200.0)
			var cy := CylinderShape3D.new()
			cy.radius = 0.13
			cy.height = 6.0
			_solid_many(cy, ps.map(func(t: Transform3D) -> Transform3D: return Transform3D(Basis(), t.origin + Vector3(0, 2.6, 0))))
	# piedras
	var rk := _blob("rocks")
	var by := [[], [], []]
	var hard := []
	for i in rk.size() / 6:
		var o := i * 6
		var sc := rk[o + 3] * 0.001
		var p := Vector3(rk[o] * 0.1, rk[o + 1] * 0.02, rk[o + 2] * 0.1)
		by[rk[o + 5]].append(Transform3D(Basis(Vector3.UP, rk[o + 4] * 0.001).scaled(Vector3.ONE * sc), p))
		if sc > 0.42: hard.append(Transform3D(Basis().scaled(Vector3.ONE * sc), p + Vector3(0, 0.12 * sc, 0)))
	for k in 3: if not by[k].is_empty(): _scatter(_rock(k), by[k])
	if not hard.is_empty():
		var sizes := {}      # Jolt no admite escalar formas: una esfera por tamaño
		for t: Transform3D in hard:
			var r := snappedf(t.basis.get_scale().x * 0.5, 0.1)
			if not sizes.has(r): sizes[r] = []
			sizes[r].append(Transform3D(Basis(), t.origin))
		for r in sizes:
			var sp := SphereShape3D.new()
			sp.radius = r
			_solid_many(sp, sizes[r], 400.0)


func idx_near(p: Vector3) -> int:
	return data.idx(data.project(p).x)


func _rock(k: int) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 0.95
	sm.radial_segments = 9
	sm.rings = 5
	var a := sm.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var bend := func(p: Vector3) -> Vector3:
		var h := sin(p.x * 5.1 + k * 2.3) * cos(p.z * 4.3 + k) + 0.6 * sin(p.y * 7.0 + p.x * 3.0 + k * 1.7)
		return p * (1.0 + 0.20 * h) * Vector3(1.0 + 0.25 * (k % 2), 0.82 + 0.1 * k, 1.0) + Vector3(0, 0.12, 0)
	st.set_smooth_group(-1)
	for i in ix:
		var p: Vector3 = bend.call(v[i])
		st.set_uv(Vector2(p.x + p.y * 0.5, p.z + p.y))
		st.add_vertex(p)
	st.generate_normals()
	st.set_material(mats.stone)
	return st.commit()


## Arco de salida y de meta, reloj, carpas y control de parada
func _arches() -> void:
	var body := _static(true)
	for q in [[sd.start_s, "SALIDA", mats.arch], [sd.finish, "META", mats.black]]:
		var s: float = q[0]
		var i := clampi(roundi(s / sd.step), 0, sd.n - 1)
		var hw := sd.half_width[i]
		var f := sd.forward(s)
		f.y = 0.0
		f = f.normalized()
		var r := _rt[i]
		var c := Vector3(sd.x[i], 0, sd.z[i])
		var top := sd.y[i] + 5.1
		var st := SurfaceTool.new()
		for side in [-1, 1]:
			var y0 := verge_y(side, i, 1.0) - 0.3
			var cy := CylinderMesh.new()
			cy.top_radius = 0.42
			cy.bottom_radius = 0.50
			cy.height = top - y0
			cy.radial_segments = 14
			cy.rings = 1
			var p: Vector3 = c + r * side * (hw + 1.15)
			p.y = (top + y0) * 0.5
			st.append_from(cy, 0, Transform3D(Basis(), p))
			var sh := CylinderShape3D.new()
			sh.radius = 0.46
			sh.height = top - y0
			var cs := CollisionShape3D.new()
			cs.shape = sh
			cs.position = p
			body.add_child(cs)
		var bm := CylinderMesh.new()
		bm.top_radius = 0.42
		bm.bottom_radius = 0.42
		bm.height = 2.0 * hw + 3.1
		bm.radial_segments = 14
		st.append_from(bm, 0, Transform3D(Basis(f, r, f.cross(r)), Vector3(c.x, top - 0.05, c.z)))
		st.set_material(q[2])
		var mi := MeshInstance3D.new()
		mi.name = "barrier_arco"
		mi.mesh = st.commit()
		_model.add_child(mi)
		var face := Basis(-r, Vector3.UP, -f)      # de cara al que llega
		var board := _box_mesh([[Vector3(5.4, 1.05, 0.10), Vector3.ZERO, mats.white]])
		var bd := MeshInstance3D.new()
		bd.name = "barrier_cartel"
		bd.mesh = board
		bd.transform = Transform3D(face, Vector3(c.x, top + 0.05, c.z) - f * 0.48)
		_model.add_child(bd)
		_text(q[1], Transform3D(Basis(r, Vector3.UP, -f), bd.position + Vector3(0, 0.12, 0) - f * 0.07), 150, Color(0.03, 0.03, 0.03))
		_text(String(StageData.rally(sd.head.rally).name).to_upper(), Transform3D(Basis(r, Vector3.UP, -f), bd.position + Vector3(0, -0.34, 0) - f * 0.07), 46, Color(0.55, 0.05, 0.03))
	# reloj de la salida, a la izquierda del coche
	var i0 := clampi(roundi((sd.start_s + 5.0) / sd.step), 0, sd.n - 1)
	var cp := beside(sd.start_s + 5.0, -1, 0.7)
	var fw := sd.forward(sd.start_s)
	var bx := _box_mesh([[Vector3(0.10, 1.5, 0.10), Vector3(0, 0.6, 0), mats.metal], [Vector3(1.0, 0.72, 0.16), Vector3(0, 1.62, 0), mats.black]])
	var cl := MeshInstance3D.new()
	cl.name = "barrier_reloj"
	cl.mesh = bx
	var yaw := atan2(-fw.x, -fw.z) + 0.35
	cl.transform = Transform3D(Basis(Vector3.UP, yaw), cp)
	_model.add_child(cl)
	clock_label = _text("", cl.transform * Transform3D(Basis(), Vector3(0, 1.62, 0.09)), 190, Color(1.0, 0.12, 0.05))
	clock_label.shaded = false
	# carpas del control y del punto de parada tras la meta
	var spots := [[sd.start_s - 7.0, 1, 5.2], [sd.start_s - 15.0, 1, 5.2], [minf(sd.finish + 120.0, sd.length - 30.0), 1, 4.6]]
	for q in spots:
		var p := beside(q[0], q[1], q[2])
		var f := sd.forward(q[0])
		var tf := Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), p - Vector3(0, 0.15, 0))
		var legs := []
		for x in [-1.4, 1.4]: for z in [-1.4, 1.4]: legs.append([Vector3(0.06, 2.4, 0.06), Vector3(x, 1.2, z), mats.metal])
		legs.append([Vector3(1.8, 0.05, 0.7), Vector3(-0.4, 0.78, 0), mats.white])
		var m := _box_mesh(legs)
		var rf := SurfaceTool.new()
		rf.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a := [Vector3(-1.6, 2.3, -1.6), Vector3(1.6, 2.3, -1.6), Vector3(1.6, 2.3, 1.6), Vector3(-1.6, 2.3, 1.6)]
		for k in 4: _tri(rf, a[(k + 1) % 4], a[k], Vector3(0, 3.15, 0))
		rf.generate_normals()
		rf.set_material(mats.cloth)
		rf.commit(m)
		var mi := MeshInstance3D.new()
		mi.name = "barrier_carpa"
		mi.mesh = m
		mi.transform = tf
		_model.add_child(mi)
	var sp := beside(float(spots[2][0]) - 8.0, 1, 1.0)
	var fs := sd.forward(float(spots[2][0]))
	var stop := MeshInstance3D.new()
	stop.name = "barrier_stop"
	stop.mesh = _box_mesh([[Vector3(0.06, 1.5, 0.06), Vector3(0, 0.6, 0), mats.metal], [Vector3(1.0, 1.0, 0.05), Vector3(0, 1.7, 0), mats.red]])
	stop.transform = Transform3D(Basis(Vector3.UP, atan2(-fs.x, -fs.z)), sp)
	_model.add_child(stop)
	_text("STOP", stop.transform * Transform3D(Basis(), Vector3(0, 1.7, 0.04)), 110, Color.WHITE)
	if i0 >= 0: pass


func _text(t: String, xf: Transform3D, size_: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = Kit.font("Black")
	l.font_size = size_
	l.pixel_size = 0.0045
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.transform = xf
	l.visibility_range_end = 260.0
	add_child(l)
	return l


func set_clock(t: String, col := Color(1.0, 0.12, 0.05)) -> void:
	clock_label.text = t
	clock_label.modulate = col


## Bosque, público y hierba de las cunetas
func _nature() -> void:
	var tr := _blob("trees")
	var a := PackedFloat32Array()
	var n := tr.size() / 6
	a.resize(n * 6)
	var trunks := []
	for i in n:
		var o := i * 6
		var k := tr[o + 5]
		a[o] = tr[o] * 0.1
		a[o + 1] = tr[o + 1] * 0.05
		a[o + 2] = tr[o + 2] * 0.1
		a[o + 3] = tr[o + 3] * 0.001
		a[o + 4] = tr[o + 4] * 0.001
		a[o + 5] = k & 1
		if k & 2: trunks.append(Transform3D(Basis(), Vector3(a[o], a[o + 1] + 1.8, a[o + 2])))
	_plant(a, n, 6)
	var cy := CylinderShape3D.new()
	cy.radius = 0.19
	cy.height = 4.0
	_solid_many(cy, trunks, 200.0)
	_stand(_blob("crowd"))
	if float(sd.theme.get("white", 0.0)) > 0.0: return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + sd.n
	var g := PackedFloat32Array()
	var count := 0
	for i in range(8, sd.n - 8):
		for side in [-1, 1]:
			for k in 5:
				var i2 := i + rng.randf()
				var o := 0.7 + pow(rng.randf(), 1.5) * 7.5
				if rng.randf() < 0.25 * float(sd.theme.get("dry", 0.0)): continue
				var vs: float = sd.vs_l[i] if side < 0 else sd.vs_r[i]
				if o > 9.0 * vs: continue
				var r: Vector3 = _rt[i] * side
				var d := sd.half_width[i] + o
				var f: float = (i2 - i) * sd.step
				g.append_array([sd.x[i] + r.x * d - r.z * side * f, lerpf(verge_y(side, i, o), verge_y(side, i + 1, o), i2 - i) - 0.03, sd.z[i] + r.z * d + r.x * side * f, 0.7 + rng.randf() * 0.9, rng.randf() * TAU])
				count += 1
	_grow(g, count, 5)


## Público de pie en las curvas: las mismas personas que pasean por la ciudad, animando cuando pasa el coche
func _stand(cr: PackedInt32Array) -> void:
	_fans.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 + cr.size()
	var cells := {}
	for i in cr.size() / 4:
		var p := Vector3(cr[i * 4] * 0.1, cr[i * 4 + 1] * 0.02, cr[i * 4 + 2] * 0.1)
		var key := Vector3i(int(floorf(p.x / 60.0)), int(floorf(p.z / 60.0)), rng.randi() % 4)
		if not cells.has(key): cells[key] = [[], [], []]
		var sz := rng.randf_range(0.93, 1.05)
		cells[key][0].append(Transform3D(Basis(Vector3.UP, cr[i * 4 + 3] * 0.001 + PI + rng.randf_range(-0.3, 0.3)).scaled(Vector3.ONE * sz), p))
		cover.add(Transform3D(Basis(), p), AABB(Vector3(-0.35, 0, -0.35), Vector3(0.7, 1.8, 0.7)))
		var c: Color = People.TOPS[rng.randi() % People.TOPS.size()]
		c.a = rng.randf()
		cells[key][1].append(c)
		cells[key][2].append(Color(rng.randf() * TAU, 0.0, rng.randi() % 5 * 8 + rng.randi() % 6, 0.0))
	var mesh := []
	for k in 4:
		var m := People._body(k)
		var mt := _shader("person", {"shoulder": (0.172 if k == 1 else 0.198) * 1.02, "alive": 1.0})
		m.surface_set_material(0, mt)
		mesh.append(m)
		_fans.append(mt)
	for key: Vector3i in cells:
		var q: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh[key.z]
		mm.instance_count = q[0].size()
		var c := Vector3.ZERO
		for t: Transform3D in q[0]: c += t.origin
		c /= q[0].size()
		for i in q[0].size():
			mm.set_instance_transform(i, (q[0][i] as Transform3D).translated(-c))
			mm.set_instance_color(i, q[1][i])
			mm.set_instance_custom_data(i, q[2][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = c
		mi.visibility_range_end = 150.0 if lite else 260.0
		add_child(mi)


var _fans: Array[ShaderMaterial] = []


## Sitio del coche, para que el público lo anime al pasar
func cheer(p: Vector3) -> void:
	for m in _fans: m.set_shader_parameter("star", p)


# --- Lo que un circuito tiene y un tramo no -----------------------------------------------------------------------------
func set_start_lights(_count: int) -> void:
	pass


func set_night(v: float) -> void:
	night = v
	_lamp_mat.emission_enabled = v > 0.05


func update_lamps(_s: float) -> void:
	pass
