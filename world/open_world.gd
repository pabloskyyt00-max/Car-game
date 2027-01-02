class_name OpenWorld
extends Node3D
## Mundo abierto: carga alrededor del coche las losetas detalladas (terreno, firmes, arbolado, mobiliario y colisiones)
## y mantiene siempre los edificios y una vista lejana ligera que se hunde bajo lo ya cargado.
signal progress(text: String, frac: float)

const DIR := "res://assets/world/%s/"
var net: RoadNet
var id := ""
var lite := Lite.on()
var mats := {}
var clock := 0.0
var night := 0.0
var wet := 0.0
var road_snow := 0.0
var season := -1                       ## con nieve, los prados y la grava pisan como nieve
var radius := 2                        ## losetas alrededor del coche
var chunks := {}                       ## Vector2i -> Chunk
var _far: Array[ShaderMaterial] = []
var _build_mats: Array = []
var _meshes := {}                      ## tipo de objeto -> malla
var _queue: Array[Vector2i] = []
var _center := Vector2i(-99, -99)
var _lamp_mat: StandardMaterial3D
var _glow: StandardMaterial3D
var _signal_mat: ShaderMaterial
var _pool: Array[SpotLight3D] = []
var _lamp_t := 0.0
var _lamp_map := LampMap.new()
var _lamp_made := 0
var _rotors: Array[Node3D] = []
var _ceiling := []            ## [centro del túnel, luces de su techo]
var _n := 20
var _ch := 320.0
var _half := 3200.0
var _bld: Array[MeshInstance3D] = []


class Chunk:
	var key := Vector2i.ZERO
	var node: Node3D
	var raw := {}                      # lo leído y todavía sin montar
	var bodies: Array[Node] = []
	var cols: Array = []
	var lamps := PackedVector3Array()
	var inst: Array = []               # [tipo, MultiMeshInstance3D]
	var cover := Cover.new()           # sus árboles
	var ready := false


func load_world(world_id: String, at: Vector3) -> void:
	id = world_id
	progress.emit("Leyendo el mapa", 0.05)
	await get_tree().process_frame
	net = RoadNet.load_id(id)
	_ch = net.meta.chunk
	_half = net.meta.half
	_n = int(2.0 * _half / _ch)
	_make_materials()
	_make_objects()
	progress.emit("Levantando la ciudad", 0.2)
	await get_tree().process_frame
	for q in _parse("edificios.bin").meshes:
		var mi := _mesh(self, q)
		mi.visibility_range_end_margin = 0.0
		_bld.append(mi)
	progress.emit("Dibujando el horizonte", 0.35)
	await get_tree().process_frame
	for q in _parse("lejos.bin").meshes:
		var mi := _mesh(self, q)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 70.0
	_turbines()
	_tunnels()
	_limits()
	Settings.changed.connect(apply_quality)
	apply_quality()
	await fill(at)


## Carga de una vez todo lo que rodea a un punto (al empezar y al viajar)
func fill(at: Vector3) -> void:
	update(at)
	var total := maxi(1, _queue.size())
	while not _queue.is_empty():
		progress.emit("Preparando los alrededores", 0.4 + 0.6 * (1.0 - float(_queue.size()) / total))
		_step(99)
		await get_tree().process_frame
	for c: Chunk in chunks.values(): _collide(c)
	_near_rect()
	progress.emit("Listo", 1.0)


# --- Materiales ----------------------------------------------------------------------------------------------------------
func _make_materials() -> void:
	var nz := Track._tex("noise")
	mats.street = Track._shader("street", {"tex_a": Track._tex("asphalt_a"), "tex_n": Track._tex("asphalt_n"), "noise": nz, "ripples": Track._tex("ripples")})
	var gr := {"grass_a": Track._tex("grass_a"), "grass_n": Track._tex("grass_n"), "gravel_a": Track._tex("gravel_a"), "gravel_n": Track._tex("gravel_n"), "noise": nz}
	mats.verge = Track._shader("ground", gr.merged({"kind": 0}))
	mats.pavement = Track._shader("ground", {"gravel_a": Track._tex("concrete_a"), "gravel_n": Track._tex("concrete_n"), "noise": nz, "kind": 5})
	mats.terrain = Track._shader("land", gr)
	mats.farground = Track._shader("land", gr.merged({"far": true}))
	mats.farroad = Track._shader("land", gr.merged({"far": true, "kind": 1}))
	mats.farblock = Track._shader("land", gr.merged({"far": true, "kind": 2}))
	_far.assign([mats.farground, mats.farroad, mats.farblock])
	mats.facade = Track._shader("facade", {"noise": nz})
	mats.water = Track._shader("water", {"noise": nz})
	mats.concrete = Track._std(Color(0.78, 0.77, 0.74), 0.88, 0.0, "concrete_a", 1.0, "concrete_n")
	mats.stone = Track._std(Color(0.86, 0.80, 0.70), 0.85, 0.0, "concrete_a", 1.0, "concrete_n")
	mats.armco = Track._std(Color(0.55, 0.57, 0.59), 0.38, 0.9)
	mats.armco.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats.metal = Track._std(Color(0.36, 0.37, 0.39), 0.45, 0.85)
	mats.white = Track._std(Color(0.80, 0.80, 0.79), 0.55)
	mats.glassdark = Track._std(Color(0.03, 0.045, 0.055), 0.04, 0.35)
	mats.paintbox = Track._std(Color.WHITE, 0.55, 0.1)
	mats.paintbox.vertex_color_use_as_albedo = true
	mats.roadsign = Track._std(Color(0.95, 0.95, 0.95), 0.45, 0.0, "roadsigns")
	mats.chevron = Track._std(Color(0.95, 0.95, 0.95), 0.45, 0.0, "chevron")
	for k in ["roadsign", "chevron"]:      # reflectantes: se leen de noche
		mats[k].emission_enabled = true
		mats[k].emission_texture = mats[k].albedo_texture
		mats[k].emission_energy_multiplier = 0.0
	_glow = Track._std(Color(0.95, 0.93, 0.85), 0.5)
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.9, 0.7)
	mats.garagelight = _glow
	_lamp_mat = Track._std(Color(0.8, 0.8, 0.78), 0.4)
	_lamp_mat.emission = Color(1.0, 0.80, 0.52)


func _make_objects() -> void:
	var bark := Track._std(Color(0.9, 0.86, 0.8), 0.95, 0.0, "bark_a", 0.6)
	var kinds := [["tree_broad", "leaf_broad", Color(0.86, 0.90, 0.74)], ["tree_pine", "leaf_pine", Color(0.9, 1.0, 0.86)]]
	for i in 2:
		var k: Array = kinds[i]
		var m := Track._instance_mesh(k[0])
		for s in m.get_surface_count():
			var leaf := m.surface_get_material(s).resource_name.begins_with("leaf")
			m.surface_set_material(s, Track._shader("foliage", {"tex": Track._tex(k[1]), "tint": k[2], "bloom": 0.0, "sway": 1.0, "cut": 0.36, "height": 11.0, "leafy": 1.0 - i}) if leaf else bark)
		var q := QuadMesh.new()
		q.size = Vector2(15, 15)
		q.center_offset = Vector3(0, 7.1, 0)
		q.material = Track._shader("foliage", {"tex": Track._tex("imp_" + k[0]), "bare": Track._tex("imp_tree_bare"), "tint": k[2], "billboard": true, "bloom": 0.0, "sway": 0.3, "cut": 0.45, "height": 14.0, "leafy": 1.0 - i})
		_meshes["tree%d" % i] = m
		_meshes["far%d" % i] = q
	_meshes.grass = _grass()
	var st := SurfaceTool.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.09, 1.25, 0.12)
	st.append_from(b, 0, Transform3D(Basis(), Vector3(0, 0.55, 0)))
	var post := st.commit()
	post.surface_set_material(0, mats.metal)
	_meshes.post = post
	_meshes.lamp = _lamp_mesh()
	_signal_mat = Track._shader("signal", {"ciclo": float(net.meta.cycle)})
	_meshes.signal = _signal_mesh()


func _grass() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var d := Vector3.RIGHT.rotated(Vector3.UP, k * PI / 3.0) * 0.46
		var v := [-d, d, d + Vector3(0, 0.42, 0), -d + Vector3(0, 0.42, 0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_color(Color.WHITE)
			st.set_normal(Vector3.UP)
			st.set_uv(uv[i])
			st.add_vertex(v[i])
	var m := st.commit()
	m.surface_set_material(0, Track._shader("foliage", {"tex": Track._tex("grass_blade"), "tint": Color(0.86, 0.84, 0.66), "grass": true, "cut": 0.4, "height": 0.42}))
	return m


func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, sides := 7) -> void:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = a.distance_to(b)
	c.radial_segments = sides
	c.rings = 0
	c.cap_bottom = false
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	st.append_from(c, 0, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))


## Farola: fuste, brazo hacia +Z y luminaria
func _lamp_mesh() -> Mesh:
	var st := SurfaceTool.new()
	_tube(st, Vector3(0, -0.4, 0), Vector3(0, 8.2, 0), 0.10, 0.06)
	_tube(st, Vector3(0, 8.1, 0), Vector3(0, 8.7, 2.2), 0.05, 0.04, 5)
	var b := BoxMesh.new()
	b.size = Vector3(0.34, 0.12, 0.95)
	st.append_from(b, 0, Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 8.75, 2.5)))
	var m := st.commit()
	m.surface_set_material(0, mats.metal)
	st = SurfaceTool.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.28, 0.80)
	st.append_from(q, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.12), Vector3(0, 8.68, 2.5)))
	st.commit(m)
	m.surface_set_material(1, _lamp_mat)
	return m


## Semáforo mirando a +Z; la cara de las luces lleva UV propias
func _signal_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add := func(p: Array, n: Vector3, uv: Array, col: Color) -> void:
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_color(col)
			st.set_normal(n)
			st.set_uv(uv[i])
			st.add_vertex(p[i])
	var none := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var box := func(c: Vector3, h: Vector3, col: Color, front: bool) -> void:
		for ax in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP]:
			var u := Vector3.UP if ax.y == 0.0 else Vector3.BACK
			var r: Vector3 = u.cross(ax)
			var hr := absf(r.dot(h))
			var hu := absf(u.dot(h))
			var o: Vector3 = c + ax * absf(ax.dot(h))
			add.call([o - r * hr - u * hu, o + r * hr - u * hu, o + r * hr + u * hu, o - r * hr + u * hu], ax, [Vector2(0.001, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0.001, 0)] if front and ax == Vector3.BACK else none, col)
	box.call(Vector3(0, 1.5, 0), Vector3(0.06, 1.9, 0.06), Color(0.10, 0.11, 0.11), false)
	box.call(Vector3(0, 3.35, 0.14), Vector3(0.18, 0.48, 0.12), Color(0.03, 0.03, 0.032), true)
	var m := st.commit()
	m.surface_set_material(0, _signal_mat)
	return m


# --- Lectura -------------------------------------------------------------------------------------------------------------
func _parse(file: String) -> Dictionary:
	var b := Track._unzip(DIR % id + file)
	var o := 0
	var out := {"meshes": [], "cols": [], "inst": []}
	var n := b.decode_u32(0)
	o = 4
	for i in n:
		var mat := b.decode_u32(o)
		var fl := b.decode_u32(o + 4)
		var nv := b.decode_u32(o + 8)
		var ni := b.decode_u32(o + 12)
		o += 16
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = b.slice(o, o + nv * 12).to_vector3_array()
		o += nv * 12
		a[Mesh.ARRAY_NORMAL] = b.slice(o, o + nv * 12).to_vector3_array()
		o += nv * 12
		a[Mesh.ARRAY_TEX_UV] = b.slice(o, o + nv * 8).to_vector2_array()
		o += nv * 8
		if fl & 1:
			a[Mesh.ARRAY_TEX_UV2] = b.slice(o, o + nv * 8).to_vector2_array()
			o += nv * 8
		if fl & 2:
			a[Mesh.ARRAY_COLOR] = b.slice(o, o + nv * 16).to_color_array()
			o += nv * 16
		var ix := b.slice(o, o + ni * 4).to_int32_array()
		o += ni * 4
		a[Mesh.ARRAY_INDEX] = ix
		out.meshes.append([net.meta.mats[mat], a])
	n = b.decode_u32(o)
	o += 4
	for i in n:
		var surf := b.decode_u32(o)
		var nv := b.decode_u32(o + 4)
		o += 8
		out.cols.append([surf, b.slice(o, o + nv * 12).to_vector3_array()])
		o += nv * 12
	n = b.decode_u32(o)
	o += 4
	for i in n:
		var kind := b.decode_u32(o)
		var cnt := b.decode_u32(o + 4)
		var st := b.decode_u32(o + 8)
		o += 12
		out.inst.append([net.meta.kinds[kind], cnt, st, b.slice(o, o + cnt * st * 4).to_float32_array()])
		o += cnt * st * 4
	return out


## Lo que alumbran las farolas a través de su mapa de luz (shaders/lamp.gdshaderinc)
const MAPPED := ["street", "verge", "pavement", "terrain", "facade"]
const GROUND := 1 << 10


## Salvo con el motor de PC, una malla admite muy pocos focos, y una loseta de calle se quedaría sin la mitad de sus farolas: el suelo y las
## fachadas las toman del mapa, y los focos de verdad son solo para coches y personas
func _ground() -> int: return 1 if lite or RenderingServer.get_current_rendering_method() == "forward_plus" else GROUND


func _mesh(parent: Node, q: Array) -> MeshInstance3D:
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[1])
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mats[q[0]]
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	if q[0] in MAPPED: mi.layers = _ground()
	parent.add_child(mi)
	return mi


# --- Carga por zonas -----------------------------------------------------------------------------------------------------
func key_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int((p.x + _half) / _ch), 0, _n - 1), clampi(int((p.z + _half) / _ch), 0, _n - 1))


func update(p: Vector3) -> void:
	var c := key_of(p)
	if c != _center:
		_center = c
		for k: Vector2i in chunks.keys():
			if maxi(absi(k.x - c.x), absi(k.y - c.y)) > radius + 1: _drop(k)
		_queue.clear()
		for x in range(-radius, radius + 1):
			for z in range(-radius, radius + 1):
				var k := c + Vector2i(x, z)
				if k.x < 0 or k.y < 0 or k.x >= _n or k.y >= _n: continue
				if not chunks.has(k) or not chunks[k].ready: _queue.append(k)
		_near_rect()
	if _queue.size() > 1:
		var fx := func(k: Vector2i) -> float: return Vector2((k.x + 0.5) * _ch - _half - p.x, (k.y + 0.5) * _ch - _half - p.z).length_squared()
		_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return fx.call(a) < fx.call(b))


## ¿Hay un árbol en medio?
func covered(from: Vector3, to: Vector3, margin := 0.0) -> bool:
	for k in chunks: if (chunks[k].cover as Cover).blocks(from, to, margin): return true
	return false


func _drop(k: Vector2i) -> void:
	_lamp_made += 1
	chunks[k].node.queue_free()
	chunks.erase(k)


## Trabajo de un fotograma: leer una loseta o montar una de sus partes
func _step(parts := 1) -> void:
	if _queue.is_empty(): return
	var k := _queue[0]
	var c: Chunk = chunks.get(k)
	if c == null:
		c = Chunk.new()
		c.key = k
		c.node = Node3D.new()
		add_child(c.node)
		chunks[k] = c
		c.raw = _parse("c_%02d_%02d.bin" % [k.x, k.y])
		c.cols = c.raw.cols
		if parts == 1: return
	for i in parts:
		if not c.raw.meshes.is_empty():
			var q: Array = c.raw.meshes.pop_back()
			var mi := _mesh(c.node, q)
			if q[0] in ["street", "terrain", "verge", "pavement"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif q[0] in ["armco", "metal", "chevron"]: mi.visibility_range_end = 700.0
		elif not c.raw.inst.is_empty(): _plant(c, c.raw.inst.pop_back())
		else:
			c.raw = {}
			c.ready = true
			_queue.pop_front()
			_near_rect()
			return


func _plant(c: Chunk, q: Array) -> void:
	var kind: String = q[0]
	var at := Vector3((c.key.x + 0.5) * _ch - _half, 0, (c.key.y + 0.5) * _ch - _half)
	var list := [[kind, _meshes[kind]]]
	if kind.begins_with("tree"): list.append(["far" + kind.right(1), _meshes["far" + kind.right(1)]])
	for l in list:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = int(q[2]) == 16
		mm.mesh = l[1]
		mm.instance_count = int(q[1])
		mm.buffer = q[3]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = at
		c.node.add_child(mi)
		c.inst.append([l[0], mi])
		_tune(l[0], mi)
	if kind.begins_with("tree"): c.cover.add_buffer(q[3], int(q[1]), int(q[2]), at, (_meshes[kind] as Mesh).get_aabb())
	if kind == "lamp":
		_lamp_made += 1
		var b: PackedFloat32Array = q[3]
		for i in int(q[1]):
			var o := i * 12
			c.lamps.append(at + Vector3(b[o + 3] + b[o + 2] * 2.5, b[o + 7] + 8.6, b[o + 11] + b[o + 10] * 2.5))


## Alcance de cada cosa según la calidad elegida
func _tune(kind: String, mi: MultiMeshInstance3D) -> void:
	var fo: float = Settings.gfx("foliage")
	var near := lerpf(40.0, 190.0, fo)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if lite or kind in ["grass", "far0", "far1", "post"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	match kind:
		"tree0", "tree1":
			mi.visible = not lite
			mi.visibility_range_end = near + 170.0      # el centro de la loseta puede quedar a 226 m
		"far0", "far1":
			mi.visibility_range_begin = 0.0 if lite else near + 170.0
			mi.extra_cull_margin = 16.0
		"grass":
			mi.visible = fo > 0.2
			mi.visibility_range_end = 260.0
			mi.multimesh.visible_instance_count = int(mi.multimesh.instance_count * clampf(fo * 1.1, 0.0, 1.0))
		"post": mi.visibility_range_end = 300.0 if lite else 480.0


func apply_quality() -> void:
	var r := 1 if lite else 2
	if r != radius:
		radius = r
		_center = Vector2i(-99, -99)
	for c: Chunk in chunks.values():
		for q in c.inst: _tune(q[0], q[1])
	var lit := MAPPED.map(func(k: String) -> Material: return mats[k])
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false): if mi.material_override in lit: mi.layers = _ground()


## Hasta dónde llega lo ya montado: ahí dentro no se dibuja el mapa lejano, que asomaría por encima de la calle. Crece hacia cada lado
## mientras la fila entera esté lista; así, al cambiar de loseta, sigue contando lo que queda detrás aunque falte lo de delante
func _near_rect() -> void:
	var r := Rect2()
	var q := Rect2i(_center, Vector2i.ONE)
	if _mounted(q):
		var grown := true
		while grown:
			grown = false
			for side in 4:
				var g := q.grow_side(side, 1)
				var far := maxi(maxi(_center.x - g.position.x, _center.y - g.position.y), maxi(g.end.x - 1 - _center.x, g.end.y - 1 - _center.y))
				if far <= radius + 1 and _mounted(g):
					q = g
					grown = true
		r = Rect2(Vector2(q.position) * _ch - Vector2.ONE * _half, Vector2(q.size) * _ch)
	for m in _far: m.set_shader_parameter("cerca", Vector4(r.position.x, r.position.y, r.end.x, r.end.y))


func _mounted(q: Rect2i) -> bool:
	for x in range(q.position.x, q.end.x):
		for z in range(q.position.y, q.end.y):
			var k := Vector2i(x, z)
			if k.x < 0 or k.y < 0 or k.x >= _n or k.y >= _n: continue
			if not chunks.has(k) or not chunks[k].ready: return false
	return true


func _collide(c: Chunk) -> void:
	var want := maxi(absi(c.key.x - _center.x), absi(c.key.y - _center.y)) <= 1
	if want == not c.bodies.is_empty() or c.cols.is_empty(): return
	if not want:
		for b in c.bodies: b.queue_free()
		c.bodies.clear()
		return
	for q in c.cols:
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = int(q[0]) >= 100
		sh.set_faces(q[1])
		var b := StaticBody3D.new()
		b.collision_layer = 2 if int(q[0]) >= 100 else 1
		b.collision_mask = 0
		b.set_meta("surface", 0 if int(q[0]) >= 100 else Surfaces.SNOW if season == Season.WINTER and int(q[0]) in [Surfaces.GRASS, Surfaces.GRAVEL] else int(q[0]))
		if int(q[0]) >= 100:
			var pm := PhysicsMaterial.new()
			pm.friction = 0.25
			pm.bounce = 0.1
			b.physics_material_override = pm
		var cs := CollisionShape3D.new()
		cs.shape = sh
		b.add_child(cs)
		c.node.add_child(b)
		c.bodies.append(b)


## Hay suelo bajo ese punto (para no soltar el coche en el vacío)
func solid_at(p: Vector3) -> bool:
	var c: Chunk = chunks.get(key_of(p))
	return c != null and not c.bodies.is_empty()


func _process(dt: float) -> void:
	clock += dt
	if _signal_mat: _signal_mat.set_shader_parameter("reloj", clock)
	_step()
	for c: Chunk in chunks.values():      # una loseta por fotograma como mucho
		var want := maxi(absi(c.key.x - _center.x), absi(c.key.y - _center.y)) <= 1
		if want == c.bodies.is_empty() and not c.cols.is_empty():
			_collide(c)
			break
	for r in _rotors: r.rotate_object_local(Vector3.BACK, dt * 1.1)


func _exit_tree() -> void: _lamp_map.close()


# --- Noche ---------------------------------------------------------------------------------------------------------------
func set_night(v: float) -> void:
	night = v
	_lamp_mat.emission_enabled = v > 0.05
	_lamp_mat.emission_energy_multiplier = 9.0 * v
	_glow.emission_energy_multiplier = 0.4 + 2.4 * v
	for k in ["roadsign", "chevron"]: mats[k].emission_energy_multiplier = 0.25 * v


## Las luces del techo de cada túnel, encendidas día y noche
func _tunnels() -> void:
	for q in net.meta.get("spans", []):
		if q.kind != "tunnel": continue
		var e := net.edges[int(q.edge)]
		var l := []
		var s := ceilf(float(q.s0) / 12.0) * 12.0
		while s < q.s1:
			for k in [-5.3, 5.3]: l.append(e.side(s, k) + Vector3(0, 6.3, 0))
			s += 12.0
		_ceiling.append([e.point((q.s0 + q.s1) * 0.5), l])


## Unos pocos focos reales, siempre en las farolas más próximas por delante de la cámara
func update_lamps(p: Vector3, fwd: Vector3) -> void:
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var roof := false
	for q in _ceiling: if (q[0] as Vector3).distance_squared_to(p) < 90000.0: roof = true
	var want := int(Settings.gfx("lamps")) if (night > 0.05 or roof) and not lite else 0
	while _pool.size() < want:
		var sp := SpotLight3D.new()
		sp.spot_range = 34.0      # el mismo reparto que LampMap
		sp.spot_angle = 76.0
		sp.spot_attenuation = 0.6
		sp.spot_angle_attenuation = 3.0
		sp.light_color = Color(1.0, 0.82, 0.58)
		sp.light_cull_mask = 0xFFFFF & ~GROUND
		sp.rotation.x = -PI * 0.5
		add_child(sp)
		_pool.append(sp)
	for i in _pool.size(): _pool[i].visible = i < want
	if want == 0:
		_lamp_map.update(p, chunks, _lamp_made, night, [])
		return
	var l := []
	var c := key_of(p)
	if night > 0.05:
		for x in range(-1, 2):
			for z in range(-1, 2):
				var ch: Chunk = chunks.get(c + Vector2i(x, z))
				if ch == null: continue
				for q in ch.lamps:
					var d := (q - p).length_squared()
					if d < 14000.0: l.append([d * (1.0 if (q - p).dot(fwd) > -6.0 else 4.0), q, night])
	if roof:
		for e in _ceiling:
			for q in e[1]:
				var d: float = (q - p).length_squared()
				if d < 9000.0: l.append([d * (1.0 if (q - p).dot(fwd) > -6.0 else 4.0), q, 0.6])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in want:
		_pool[i].visible = i < l.size()
		if i < l.size():
			_pool[i].position = l[i][1]
			_pool[i].light_energy = (13.0 if gl else 7.2) * float(l[i][2])
	_lamp_map.update(p, chunks, _lamp_made, night, [] if _ground() == GROUND else l.slice(0, want).map(func(q: Array) -> Vector3: return q[1]))


# --- Detalles fijos ------------------------------------------------------------------------------------------------------
func _turbines() -> void:
	for t in net.meta.turbines:
		var n := Node3D.new()
		n.position = Vector3(t[0], t[1], t[2])
		n.rotation.y = 0.5
		add_child(n)
		var st := SurfaceTool.new()
		_tube(st, Vector3(0, -3, 0), Vector3(0, 74, 0), 2.3, 1.3, 14)
		_tube(st, Vector3(0, 75, -4), Vector3(0, 75, 3.4), 1.5, 1.2, 10)
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.material_override = mats.white
		n.add_child(m)
		st = SurfaceTool.new()
		for k in 3:
			var d := Vector3.UP.rotated(Vector3.BACK, k * TAU / 3.0)
			var c := CylinderMesh.new()
			c.bottom_radius = 1.2
			c.top_radius = 0.15
			c.height = 36.0
			c.radial_segments = 8
			c.rings = 0
			st.append_from(c, 0, Transform3D(Basis(d.cross(Vector3.BACK), d, Vector3.BACK * 0.28), d * 18.0))
		var r := MeshInstance3D.new()
		r.mesh = st.commit()
		r.material_override = mats.white
		r.position = Vector3(0, 75, 4)
		n.add_child(r)
		_rotors.append(r)


## Borde del mapa: cuatro paredes invisibles
func _limits() -> void:
	for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var b := StaticBody3D.new()
		b.collision_layer = 2
		var cs := CollisionShape3D.new()
		var w := WorldBoundaryShape3D.new()
		w.plane = Plane(-d, -(_half - 30.0))
		cs.shape = w
		b.add_child(cs)
		add_child(b)
