class_name Track
extends Node3D
## Carga la geometría de un circuito, sus materiales, colisiones y objetos (público, árboles, farolas, semáforo).

signal progress(text: String, frac: float)

const TX := "res://assets/tex/"
var data: TrackData
var mats := {}
var light_mats: Array[StandardMaterial3D] = []
var crowd_mat: ShaderMaterial
var _lamp_mat: StandardMaterial3D
var _garage_mat: StandardMaterial3D
var _lamps: Array = []
var _lamp_pool: Array[SpotLight3D] = []
var cover := Cover.new()      ## árboles, arbustos y gente
var _trees: Array[MultiMeshInstance3D] = []
var _tree_far: Array[MultiMeshInstance3D] = []
var _grass: Array[MultiMeshInstance3D] = []
var _crowd: Array[MultiMeshInstance3D] = []
var _small: Array[MultiMeshInstance3D] = []
var _model: Node3D
var line_mesh: MeshInstance3D
var night := 0.0
var lite := Lite.on()


func load_track(track_id: String) -> void:
	progress.emit("Leyendo datos del circuito", 0.05)
	await get_tree().process_frame
	data = TrackData.load_id(track_id)
	_make_materials()
	progress.emit("Construyendo el circuito", 0.15)
	await get_tree().process_frame
	_model = (load("res://assets/track/%s/%s.glb" % [track_id, track_id]) as PackedScene).instantiate()
	add_child(_model)
	_assign(_model)
	progress.emit("Preparando superficies y barreras", 0.45)
	await get_tree().process_frame
	_load_collision("res://assets/track/%s/%s.col.bin" % [track_id, track_id])
	progress.emit("Plantando el bosque y llenando las gradas", 0.65)
	await get_tree().process_frame
	_load_instances("res://assets/track/%s/%s.inst.bin" % [track_id, track_id])
	_make_start_lights()
	_make_lamps()
	_make_line()
	apply_quality()
	Settings.changed.connect(apply_quality)
	progress.emit("Listo", 1.0)


static func _tex(n: String) -> Texture2D:
	return load(TX + n + ".png")


static func _shader(path: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Lite.shader(path)
	for k in params: m.set_shader_parameter(k, params[k])
	return m


static func _std(col: Color, rough: float, metal := 0.0, tex := "", uv := 1.0, nrm := "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if tex != "": m.albedo_texture = _tex(tex)
	if nrm != "":
		m.normal_enabled = true
		m.normal_texture = _tex(nrm)
	m.uv1_scale = Vector3(uv, uv, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if Lite.on(): Lite.cheapen(m)
	return m


func _make_materials() -> void:
	var road := {"tex_a": _tex("asphalt_a"), "tex_n": _tex("asphalt_n"), "noise": _tex("noise"), "ripples": _tex("ripples"), "start_s": data.start_s, "track_len": data.length}
	mats.asphalt = _shader("road", road)
	mats.pitlane = _shader("road", road.merged({"is_pit": true}))
	mats.runoff = _shader("road", road.merged({"is_runoff": true}))
	var gr := {"grass_a": _tex("grass_a"), "grass_n": _tex("grass_n"), "gravel_a": _tex("gravel_a"), "gravel_n": _tex("gravel_n"), "noise": _tex("noise")}
	var th := data.theme
	var land := {"tint": _v3(th.get("grass", [1, 1, 1])), "rock_tint": _v3(th.get("rock", [1, 1, 1])), "sand": float(th.get("sand", 0.0)), "dryness": float(th.get("dry", 0.0))}
	if th.has("snow"): land.snow_line = 420.0 * (1.0 - float(th.snow))
	gr.merge(land)
	var city := {"gravel_a": _tex("concrete_a"), "gravel_n": _tex("concrete_n"), "noise": gr.noise}
	mats.plaza = _shader("ground", city.merged({"kind": 4}))
	mats.pavement = _shader("ground", city.merged({"kind": 5}))
	mats.facade = _shader("facade", {"noise": gr.noise})
	mats.water = _shader("water", {"noise": gr.noise})
	mats.grass = _shader("ground", gr.merged({"kind": 0}))
	mats.terrain = _shader("ground", gr.merged({"kind": 1}))
	mats.gravel = _shader("ground", gr.merged({"kind": 2}))
	mats.mountain = _shader("ground", gr.merged({"kind": 3}))
	mats.kerb = _shader("kerb", {"concrete": _tex("concrete_a"), "concrete_n": _tex("concrete_n"), "noise": _tex("noise")})
	mats.concrete = _std(Color(0.78, 0.77, 0.74), 0.88, 0.0, "concrete_a", 1.0, "concrete_n")
	mats.white = _std(Color(0.80, 0.80, 0.79), 0.55)
	mats.armco = _std(Color(0.55, 0.57, 0.59), 0.38, 0.9)
	mats.metal = _std(Color(0.36, 0.37, 0.39), 0.45, 0.85)
	mats.rail = _std(Color(0.7, 0.71, 0.72), 0.25, 1.0)
	mats.black = _std(Color(0.018, 0.018, 0.02), 0.6)
	mats.garage = _std(Color(0.42, 0.43, 0.45), 0.75)
	mats.toolbox = _std(Color(0.42, 0.045, 0.02), 0.35)
	mats.roof = _std(Color(0.74, 0.75, 0.77), 0.5, 0.3)
	mats.roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats.fascia = _std(Color(0.55, 0.10, 0.03), 0.45)
	mats.marshal = _std(Color(0.80, 0.30, 0.02), 0.6)
	mats.seat = _std(Color.WHITE, 0.55)
	mats.seat.vertex_color_use_as_albedo = true
	mats.seat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats.tyrestack = _std(Color(0.55, 0.55, 0.55), 0.85)
	mats.tyrestack.vertex_color_use_as_albedo = true
	mats.glassdark = _std(Color(0.03, 0.045, 0.055), 0.04, 0.35)
	mats.screen = _std(Color(0.02, 0.03, 0.04), 0.2)
	mats.screen.emission_enabled = true
	mats.screen.emission = Color(0.12, 0.35, 0.5)
	for t in ["adboard", "adbridge", "gantry", "pitsign", "distance"]:
		mats[t] = _std(Color(0.92, 0.92, 0.92), 0.5, 0.0, t if t != "gantry" else "gantry_" + data.id)
	var fe := _std(Color(1, 1, 1), 0.45, 0.6, "fence", 1.8)
	fe.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if lite else BaseMaterial3D.TRANSPARENCY_ALPHA
	fe.alpha_scissor_threshold = 0.35
	fe.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats.fence = fe
	_garage_mat = _std(Color(0.9, 0.95, 1.0), 0.5)
	_garage_mat.emission_enabled = true
	_garage_mat.emission = Color(0.9, 0.95, 1.0)
	_garage_mat.emission_energy_multiplier = 2.5
	mats.garagelight = _garage_mat
	_lamp_mat = _std(Color(0.8, 0.8, 0.78), 0.4)
	_lamp_mat.emission = Color(1.0, 0.93, 0.80)
	mats.lampface = _lamp_mat


func _assign(node: Node) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			var nm := String(c.name)
			for i in c.mesh.get_surface_count():
				var src: Material = c.mesh.surface_get_material(i)
				var key := src.resource_name if src else ""
				if mats.has(key): c.set_surface_override_material(i, mats[key])
				else: push_warning("Material sin definir: %s en %s" % [key, nm])
			if nm.begins_with("road") or nm.begins_with("verge") or nm.begins_with("mountains") or nm == "sea":
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if nm == "mountains" or nm == "sea": c.extra_cull_margin = 2000.0
			c.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		_assign(c)


func _load_collision(path: String) -> void:
	var f := StreamPeerBuffer.new()
	f.data_array = _unzip(path)
	var count := f.get_32()
	for i in count:
		var surf := f.get_32()
		var nv := f.get_32()
		var ni := f.get_32()
		var vs: PackedVector3Array = (f.get_data(nv * 12)[1] as PackedByteArray).to_vector3_array()
		var ix: PackedInt32Array = (f.get_data(ni * 4)[1] as PackedByteArray).to_int32_array()
		var pts := PackedVector3Array()
		pts.resize(ni)
		for j in ni: pts[j] = vs[ix[j]]
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = surf >= 100
		sh.set_faces(pts)
		var b := StaticBody3D.new()
		b.collision_layer = 2 if surf >= 100 else 1
		b.collision_mask = 0
		b.set_meta("surface", 0 if surf >= 100 else surf)
		if surf >= 100:
			var pm := PhysicsMaterial.new()
			pm.friction = 0.25
			pm.bounce = 0.1
			b.physics_material_override = pm
		var cs := CollisionShape3D.new()
		cs.shape = sh
		b.add_child(cs)
		add_child(b)


static func _unzip(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)


func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _instance_mesh(scene_node: String) -> ArrayMesh:
	var s: Node = (load("res://assets/track/props.glb") as PackedScene).instantiate()
	var m: ArrayMesh = (s.find_child(scene_node, true, false) as MeshInstance3D).mesh
	s.free()
	return m.duplicate()


func _load_instances(path: String) -> void:
	var raw := _unzip(path)
	var inst: Dictionary = data.objects.inst
	_plant(_floats(raw, inst.trees), int(inst.trees[1]), inst.trees[2])
	_seat(_floats(raw, inst.crowd), int(inst.crowd[1]), inst.crowd[2])
	_repeat(raw, inst.posts, _post_mesh(), false)
	_repeat(raw, inst.tyres, _tyre_mesh(Color(0.62, 0.62, 0.60)), true, 1)
	_repeat(raw, inst.tyres, _tyre_mesh(Color(0.55, 0.03, 0.02)), true, 0)
	_grow(_floats(raw, inst.grass), int(inst.grass[1]), inst.grass[2])


## Árboles: malla cercana + impostor lejano, en celdas de 160 m
func _plant(a: PackedFloat32Array, count: int, st: int) -> void:
	var bark := _std(Color(0.9, 0.86, 0.8), 0.95, 0.0, "bark_a", 0.6)
	var kinds := []
	var tb: Array = data.theme.get("broad", [0.86, 0.90, 0.74])
	var tp: Array = data.theme.get("pine", [0.9, 1.0, 0.86])
	for k in [["tree_broad", "leaf_broad", Color(tb[0], tb[1], tb[2]), float(data.theme.get("bloom", 0.0))], ["tree_pine", "leaf_pine", Color(tp[0], tp[1], tp[2]), 0.0]]:
		var m := _instance_mesh(k[0])
		for i in m.get_surface_count():
			var leaf := m.surface_get_material(i).resource_name.begins_with("leaf")
			m.surface_set_material(i, _shader("foliage", {"tex": _tex(k[1]), "tint": k[2], "bloom": k[3], "snow": float(data.theme.get("white", 0.0)), "sway": 1.0, "cut": 0.36, "height": 11.0}) if leaf else bark)
		var q := QuadMesh.new()
		q.size = Vector2(15, 15)
		q.center_offset = Vector3(0, 7.1, 0)
		q.material = _shader("foliage", {"tex": _tex("imp_" + k[0]), "tint": k[2], "billboard": true, "bloom": k[3], "snow": float(data.theme.get("white", 0.0)), "sway": 0.3, "cut": 0.45, "height": 14.0})
		kinds.append([m, q])
	var cells := {}
	for i in count:
		var o := i * st
		var key := Vector3i(int(floorf(a[o] / 160.0)), int(floorf(a[o + 2] / 160.0)), int(a[o + 5]))
		if not cells.has(key): cells[key] = []
		cells[key].append(o)
	for key in cells:
		var xs: Array[Transform3D] = []
		for o in cells[key]:
			var sc: float = a[o + 3]
			xs.append(Transform3D(Basis(Vector3.UP, a[o + 4]).scaled(Vector3(sc, sc * 1.05, sc)), Vector3(a[o], a[o + 1], a[o + 2])))
		_trees.append(_mm(kinds[key.z][0], xs))
		var far := _mm(kinds[key.z][1], xs)
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		far.extra_cull_margin = 16.0
		_tree_far.append(far)


## Público, por grupos cercanos
func _seat(a: PackedFloat32Array, count: int, st: int) -> void:
	var pm := _instance_mesh("person")
	crowd_mat = _shader("crowd", {})
	pm.surface_set_material(0, crowd_mat)
	var groups := {}
	for i in count:
		var o := i * st
		var key := Vector2i(int(a[o + 5]), int(floorf(a[o] / 30.0)) * 1000 + int(floorf(a[o + 2] / 30.0)))
		if not groups.has(key): groups[key] = []
		groups[key].append(o)
	for key in groups:
		var xs: Array[Transform3D] = []
		var cd := PackedColorArray()
		for o in groups[key]:
			xs.append(Transform3D(Basis(Vector3.UP, a[o + 3] + PI + (a[o + 4] - 0.5) * 0.7), Vector3(a[o], a[o + 1], a[o + 2])))
			cd.append(Color(a[o + 4], 0, 0))
		var mi := _mm(pm, xs, cd)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_crowd.append(mi)


## Matas de hierba, en celdas de 45 m
func _grow(a: PackedFloat32Array, count: int, st: int) -> void:
	var gm := _grass_mesh()
	var cells := {}
	for i in count:
		var o := i * st
		var key := Vector2i(int(floorf(a[o] / 45.0)), int(floorf(a[o + 2] / 45.0)))
		if not cells.has(key): cells[key] = []
		cells[key].append(o)
	for key in cells:
		var xs: Array[Transform3D] = []
		for o in cells[key]:
			xs.append(Transform3D(Basis(Vector3.UP, a[o + 4]).scaled(Vector3.ONE * a[o + 3]), Vector3(a[o], a[o + 1], a[o + 2])))
		var mi := _mm(gm, xs)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_grass.append(mi)


## Postes de barrera y pilas de neumáticos: una sola malla repetida, agrupada por zonas
func _repeat(raw: PackedByteArray, info: Array, mesh: Mesh, by_kind: bool, kind := 0) -> void:
	var a := _floats(raw, info)
	var cells := {}
	for i in int(info[1]):
		var o := i * 4
		if by_kind and int(a[o + 3]) != kind: continue
		var key := Vector2i(int(floorf(a[o] / 120.0)), int(floorf(a[o + 2] / 120.0)))
		if not cells.has(key): cells[key] = [] as Array[Transform3D]
		cells[key].append(Transform3D(Basis() if by_kind else Basis(Vector3.UP, a[o + 3]), Vector3(a[o], a[o + 1], a[o + 2])))
	for key in cells: _small.append(_mm(mesh, cells[key]))


func _post_mesh() -> Mesh:
	var st := SurfaceTool.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.09, 1.15, 0.12)
	st.append_from(b, 0, Transform3D(Basis(), Vector3(0, 0.5, 0)))
	var m := st.commit()
	m.surface_set_material(0, mats.metal)
	return m


func _tyre_mesh(col: Color) -> Mesh:
	var st := SurfaceTool.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.29
	c.bottom_radius = 0.31
	c.height = 0.225
	c.radial_segments = 8
	c.rings = 0
	c.cap_bottom = false
	for i in 4: st.append_from(c, 0, Transform3D(Basis(), Vector3(0, 0.112 + i * 0.24, 0)))
	var m := st.commit()
	m.surface_set_material(0, _std(col, 0.85))
	return m


func _grass_mesh() -> ArrayMesh:
	var stt := SurfaceTool.new()
	stt.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var d := Vector3.RIGHT.rotated(Vector3.UP, k * PI / 3.0) * 0.42
		var c := Vector3(0, 0, 0.1).rotated(Vector3.UP, k * 2.0)
		var v := [c - d, c + d, c + d + Vector3(0, 0.30, 0), c - d + Vector3(0, 0.30, 0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 2, 1, 0, 3, 2]:
			stt.set_color(Color.WHITE)
			stt.set_normal(Vector3.UP)
			stt.set_uv(uv[i])
			stt.add_vertex(v[i])
	var m := stt.commit()
	var gt: Array = data.theme.get("grass", [1, 1, 1])
	m.surface_set_material(0, _shader("foliage", {"tex": _tex("grass_blade"), "tint": Color(0.80, 0.82, 0.72) * Color(gt[0], gt[1], gt[2]), "grass": true, "cut": 0.4, "height": 0.3}))
	return m


func _floats(raw: PackedByteArray, info: Array) -> PackedFloat32Array:
	return raw.slice(int(info[0]), int(info[0]) + int(info[1]) * int(info[2]) * 4).to_float32_array()


func _mm(mesh: Mesh, xs: Array[Transform3D], custom := PackedColorArray()) -> MultiMeshInstance3D:
	var c := Vector3.ZERO
	for t in xs: c += t.origin
	c /= xs.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom.size() > 0
	mm.mesh = mesh
	mm.instance_count = xs.size()
	var box := mesh.get_aabb()
	for i in xs.size():
		cover.add(xs[i], box)
		mm.set_instance_transform(i, Transform3D(xs[i].basis, xs[i].origin - c))
		if custom.size() > 0: mm.set_instance_custom_data(i, custom[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = c
	add_child(mi)
	return mi


func _make_start_lights() -> void:
	var L: Dictionary = data.objects.lights
	var p := Vector3(L.pos[0], L.pos[1], L.pos[2])
	var r := Vector3(L.right[0], L.right[1], L.right[2])
	var f := Vector3(L.fwd[0], L.fwd[1], L.fwd[2])
	for i in 5:
		var m := _std(Color(0.05, 0.004, 0.004), 0.25)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.03, 0.01)
		m.emission_energy_multiplier = 0.0
		light_mats.append(m)
		for row in 2:
			var c := CylinderMesh.new()
			c.top_radius = 0.17
			c.bottom_radius = 0.17
			c.height = 0.08
			c.material = m
			var mi := MeshInstance3D.new()
			mi.mesh = c
			add_child(mi)
			mi.global_transform = Transform3D(Basis(r, f, r.cross(f)), p + r * (i - 2) * 1.0 + Vector3(0, 0.23 - row * 0.46, 0) - f * 0.05)


## Enciende "count" columnas del semáforo (0 = apagado: ¡salida!)
func set_start_lights(count: int) -> void:
	for i in 5: light_mats[i].emission_energy_multiplier = 9.0 if i < count else 0.0


func _make_lamps() -> void:
	for l in data.objects.lamps:
		_lamps.append([Vector3(l[0], l[1], l[2]), Vector3(l[3], l[4], l[5]), float(l[6])])


func set_night(v: float) -> void:
	night = v
	_lamp_mat.emission_enabled = v > 0.05
	_lamp_mat.emission_energy_multiplier = 14.0 * v
	_garage_mat.emission_energy_multiplier = 1.4 + 1.6 * v


## Reparte un número limitado de focos reales entre las farolas más cercanas a la cámara.
func update_lamps(s: float) -> void:
	var want := int(Settings.gfx("lamps")) if night > 0.05 and not lite else 0
	while _lamp_pool.size() < want:
		var sp := SpotLight3D.new()
		sp.spot_range = 62.0
		sp.spot_angle = 58.0
		sp.spot_attenuation = 0.55
		sp.spot_angle_attenuation = 0.7
		sp.light_color = Color(1.0, 0.93, 0.80)
		sp.light_volumetric_fog_energy = 0.6
		add_child(sp)
		_lamp_pool.append(sp)
	for i in _lamp_pool.size():
		var sp := _lamp_pool[i]
		sp.visible = i < want
		if i >= want or _lamps.is_empty(): continue
		var base := int(round((s - 20.0) / 62.0)) - want / 3
		var L: Array = _lamps[posmod(base + i, _lamps.size())]
		if sp.position.distance_squared_to(L[0]) > 1.0:
			sp.position = L[0]
			sp.look_at(L[1], Vector3(0.01, 1, 0))
		sp.light_energy = (33.0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 26.0) * night


func _make_line() -> void:
	line_mesh = MeshInstance3D.new()
	line_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line_mesh.mesh = ArrayMesh.new()
	line_mesh.material_override = _shader("line", {})
	add_child(line_mesh)


## Trazada orientativa: verde si sobra velocidad, ámbar para levantar, roja para frenar.
## prof: velocidad de referencia del coche del jugador
func update_line(s: float, speed: float, grip: float, prof: PackedFloat64Array, decel: float) -> void:
	line_mesh.visible = Settings.data.racing_line
	if not line_mesh.visible: return
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var ind := PackedInt32Array()
	var i0 := data.idx(s) + 2
	var k := sqrt(grip)
	for j in range(0, 84):
		var i := (i0 + j) % data.n
		var ss := i * data.step
		var lat := data.line[i]
		var c := Vector3(data.x[i], data.y[i] - data.bank[i] * lat, data.z[i])
		var r := data.right(ss)
		c += r * lat + Vector3(0, 0.035, 0)
		var dist := j * data.step
		var reach := sqrt(maxf(0.0, speed * speed - 2.0 * decel * grip * dist))   # velocidad posible frenando a fondo desde ya
		var tgt := prof[i] * k * 0.97
		var over := maxf(speed - tgt, 0.0) if dist < 1.0 else maxf(reach + (speed - reach) * 0.35 - tgt, 0.0)
		var col := Color(0.05, 0.75, 0.25).lerp(Color(1.0, 0.62, 0.02), clampf(over / 5.0, 0, 1)).lerp(Color(0.95, 0.04, 0.02), clampf((over - 4.0) / 6.0, 0, 1))
		col.a = 0.62
		for e in [-0.32, 0.32]:
			pts.append(c + r * e)
			cols.append(col)
			uvs.append(Vector2(e + 0.5, ss))
		if j > 0:
			var b := j * 2
			ind.append_array([b - 2, b, b - 1, b - 1, b, b + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = ind
	var m := line_mesh.mesh as ArrayMesh
	m.clear_surfaces()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	line_mesh.extra_cull_margin = 50.0


func apply_quality() -> void:
	var fo: float = Settings.gfx("foliage")
	var cr: float = Settings.gfx("crowd")
	var dd: float = Settings.gfx("draw_dist")
	var near := lerpf(45.0, 230.0, fo)
	for t in _trees:
		t.visible = not lite
		t.visibility_range_end = near + 80.0
		t.visibility_range_end_margin = 0.0
	for t in _tree_far:
		t.visibility_range_begin = 0.0 if lite else near + 80.0
		t.visibility_range_end = maxf(dd, 400.0)
	for g in _grass:
		g.visible = fo > 0.2
		g.visibility_range_end = lerpf(30.0, 130.0, fo)
		g.multimesh.visible_instance_count = int(g.multimesh.instance_count * clampf(fo * 1.1, 0.0, 1.0))
	for p in _small: p.visibility_range_end = 160.0 if lite else minf(dd, 420.0)
	for c in _crowd:
		c.visible = cr > 0.02
		c.multimesh.visible_instance_count = int(c.multimesh.instance_count * clampf(cr, 0.05, 1.0))
		c.visibility_range_end = lerpf(140.0, 520.0, cr)
	for c in _model.get_children():
		var nm := String(c.name)
		if nm.begins_with("terrain"): c.visibility_range_end = maxf(dd, 900.0) + 200.0
		elif nm.begins_with("barrier") or nm.begins_with("boards") or nm.begins_with("lamp") or nm.begins_with("kerb"): c.visibility_range_end = minf(dd, 1400.0) if not lite else 300.0
