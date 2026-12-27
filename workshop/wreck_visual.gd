class_name WreckVisual
extends Node3D
## Viste un coche como lo dejó el desguace: abolladuras, óxido, paneles que faltan, cristales rotos… y lo actualiza según se arregla.
## Se cuelga del coche; cambia los materiales de su CarVisual por los del desguace y guarda la máscara de lavado, lijado, imprimación y pintura.
const LAMPS := ["faro_i", "faro_d", "piloto_i", "piloto_d"]
const PANES := ["parabrisas", "luneta", "ventana_i", "ventana_d"]
const SEATS := ["asiento_i", "asiento_d", "asiento_t", "cuadro"]
var vis: CarVisual
var p: Dictionary
var zm: ZoneMap
var pan: Dictionary
var mats: Array[ShaderMaterial] = []       ## todos: comparten geometría, golpes y abolladuras
var paints: Array[ShaderMaterial] = []
var stds: Array[ShaderMaterial] = []
var glass: ShaderMaterial
var img: Image
var bytes: PackedByteArray
var tex: ImageTexture
var cov := {}                              ## suma de cada capa en cada panel
var meshes: Array[MeshInstance3D] = []     ## piezas del coche con sus materiales, para dibujar un panel suelto
var tri: TriangleMesh
var bay: Node3D
var beams: Array[MeshInstance3D] = []      ## traviesas que se ven cuando falta un parachoques
var extra_hide := 0                        ## paneles que se dibujan aparte (el capó abierto)
var _hide := 0
var _dirty := false
var _mask_t := 0.0
static var _noise: Texture2D


func setup(v: CarVisual, project: Dictionary) -> void:
	vis = v
	p = project
	pan = ZoneMap.panels(p.id)
	zm = ZoneMap.load_id(p.id)
	if vis.solid_far: return
	_noise = load("res://assets/tex/noise.png")
	_load_mask()
	var sc: Node3D = vis.get_child(1 if vis.far else 0)
	for m: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		if m.get_parent() in vis.spins or m.is_queued_for_deletion(): continue
		var role := 2 if String(m.name) in ["Interior", "SteeringWheel", "PedalAccel", "PedalBrake"] else 0
		_flatten(m)
		var tr := _to_car(m, vis)
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			var key := src.resource_name if src else ""
			m.set_surface_override_material(i, _make(key, role, tr, vis._mats.get(key)))
		meshes.append(m)
	for s in vis.spins:
		for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			for i in m.mesh.get_surface_count():
				var o: Material = m.get_surface_override_material(i)
				if o is StandardMaterial3D: m.set_surface_override_material(i, _std(o, 3, Transform3D.IDENTITY))
	_static_params()
	_build_bay()
	refresh()


## El Seren GT trae la chapa en piezas con su propio origen: se pasan a coordenadas del coche para que se laven, lijen y pinten como las demás
func _flatten(m: MeshInstance3D) -> void:
	var tr := _to_car(m, vis)
	if tr.is_equal_approx(Transform3D.IDENTITY) or m.get_child_count() > 0: return
	var keys := []
	for i in m.mesh.get_surface_count(): keys.append(m.mesh.surface_get_material(i).resource_name if m.mesh.surface_get_material(i) else "")
	if not keys.has("Paint 1 Carmine") and not keys.has("Paint 2 Carmine"): return
	var out := ArrayMesh.new()
	for i in m.mesh.get_surface_count():
		var t := SurfaceTool.new()
		t.append_from(m.mesh, i, tr)
		t.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, m.mesh.surface_get_material(i))
	m.mesh = out
	m.transform = _to_car(m.get_parent(), vis).affine_inverse()


static func _to_car(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var q: Node = n
	while q != root and q is Node3D:
		t = (q as Node3D).transform * t
		q = q.get_parent()
	return t


func _make(key: String, role: int, tr: Transform3D, src: Material) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if key in ["Paint 1 Carmine", "Paint 2 Carmine", "Livery"] and tr.is_equal_approx(Transform3D.IDENTITY):
		m.shader = load("res://shaders/wreck_paint.gdshader")
		m.set_shader_parameter("mask", tex)
		m.set_shader_parameter("flakes", load("res://assets/tex/flakes_n.png"))
		m.set_shader_parameter("ao_tex", load(CarVisual.A + "Occlusion.png"))
		m.set_shader_parameter("ao_uv2", 0.0 if vis._gen else 1.0)
		m.set_shader_parameter("carbon", 1.0 if key == "Paint 2 Carmine" else 0.0)
		m.set_meta("livery", key == "Livery")
		paints.append(m)
	elif key == "Glass":
		if glass: return glass
		m.shader = load("res://shaders/wreck_glass.gdshader")
		glass = m
	else:
		if src == null: src = vis._mats.get("Material_2")
		if src is ShaderMaterial:      # paneles sueltos del Seren GT, con su propio origen: se pintan como pieza normal
			var q := StandardMaterial3D.new()
			q.albedo_color = Color(0.03, 0.03, 0.032) if key == "Paint 2 Carmine" else CarVisual.PAINTS[int(p.old_paint)][1]
			q.roughness = 0.45
			q.vertex_color_use_as_albedo = vis._gen
			q.set_meta("body", key != "Paint 2 Carmine")
			src = q
		return _std(src, 1 if key in ["Headlight", "Brakelight", "Signallight", "Lens", "LensRed"] else role, tr, key in ["Lens", "LensRed"])
	m.set_shader_parameter("noise", _noise)
	mats.append(m)
	return m


func _std(o: StandardMaterial3D, role: int, tr: Transform3D, lens := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wreck_lens.gdshader" if lens else "res://shaders/wreck_std.gdshader")
	m.set_shader_parameter("albedo", o.albedo_color)
	m.set_shader_parameter("alpha", o.albedo_color.a)
	m.set_shader_parameter("rmn", Vector4(o.roughness, o.metallic, o.normal_scale if o.normal_enabled else 0.0, 1.0 if o.vertex_color_use_as_albedo else 0.0))
	m.set_shader_parameter("uvs", Vector2(o.uv1_scale.x, o.uv1_scale.y))
	if o.normal_enabled: m.set_shader_parameter("nrm", o.normal_texture)
	if o.albedo_texture:
		m.set_shader_parameter("tex", o.albedo_texture)
		m.set_shader_parameter("has_tex", 1.0)
	if o.emission_enabled and role != 3: m.set_shader_parameter("glow", Vector3(o.emission.r, o.emission.g, o.emission.b))
	m.set_shader_parameter("role", role)
	m.set_shader_parameter("to_car", Projection(tr))
	m.set_shader_parameter("noise", _noise)
	m.set_meta("role", role)
	m.set_meta("body", o.has_meta("body") and o.get_meta("body"))
	mats.append(m)
	stds.append(m)
	return m


static func _poly(a: Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in range(0, mini(a.size(), 28), 2): r.append(Vector2(a[i], a[i + 1]))
	while r.size() < 14: r.append(Vector2.ZERO)
	return r


func each(k: String, v: Variant) -> void:
	for m in mats: m.set_shader_parameter(k, v)


## Contornos de los paneles: no cambian mientras dura el coche
func _static_params() -> void:
	var d: Array = pan.d
	each("door1", _poly(d[0] if d.size() else []))
	each("door2", _poly(d[1] if d.size() > 1 else []))
	each("hoodp", _poly(pan.get("h", [])))
	each("hatchp", _poly(pan.get("t", [])))
	each("polyn", Vector4i(d[0].size() / 2 if d.size() else 0, d[1].size() / 2 if d.size() > 1 else 0, (pan.get("h", []) as Array).size() / 2, (pan.get("t", []) as Array).size() / 2))
	if pan.has("b"): each("boot", Vector3(pan.b.x, pan.b.z, pan.b.y))
	if pan.has("tz"): each("hatchq", Vector2(pan.tz, pan.ty))
	each("bump", Vector4(pan.fb[0], pan.fb[1], pan.rb[0], pan.rb[1]))
	each("mirr", Vector3(pan.mir[0], pan.mir[1], 1.0) if pan.mir.size() else Vector3(0, 0, -1))
	each("geo", Vector4(pan.W, pan.bz[0], pan.bz[1], pan.get("hy", 0.5)))
	var z0 := float(pan.ws[0])
	var z1 := maxf(z0 + 0.9, float(pan.ws[1]) - 0.1)
	var y0 := 0.25
	if d.size():
		z0 = INF
		z1 = -INF
		y0 = INF
		for q in d: for i in range(0, q.size(), 2): y0 = minf(y0, q[i + 1])
		for i in range(0, d[0].size(), 2): z0 = minf(z0, d[0][i])
		for i in range(0, d[-1].size(), 2): z1 = maxf(z1, d[-1][i])
	each("geo2", Vector4(z0, z1, y0, pan.ws[0]))
	each("beltv", PackedFloat32Array(pan.belt))
	each("atl", Vector4(zm.frame[0], zm.frame[1], zm.frame[2], zm.frame[3]))
	var c: Array = pan.cab
	for m in stds:
		if m.get_meta("role") != 2: continue
		m.set_shader_parameter("cab1", Vector4(c[0], c[1], c[2], c[3]))
		m.set_shader_parameter("cab2", Vector4(c[4], c[5], c[6], c[7]))
		m.set_shader_parameter("cab3", Vector2(c[8], c[9]))


## Vuelve a leer el proyecto entero: golpes, piezas que faltan, estado de cada una
func refresh() -> void:
	if vis.solid_far: return
	var b: Dictionary = p.body
	var hide_ := 0
	for z in range(1, 11): if p.parts.has("z%d" % z) and not Scrap.on(p, "z%d" % z): hide_ |= 1 << z
	_hide = hide_
	apply_hide()
	for i in beams.size():
		beams[i].visible = hide_ & (2 << i) != 0
		beams[i].position.z = pushed(float(pan.bz[i]) + (0.17 if i == 0 else -0.17))
	var dc := PackedVector4Array()
	var dn := PackedVector4Array()
	for d in b.dents:
		dc.append(Vector4(d[0], d[1], d[2], d[3]))
		dn.append(Vector4(d[4], d[5], d[6], d[7]))
	while dc.size() < 24:
		dc.append(Vector4.ZERO)
		dn.append(Vector4.ZERO)
	each("dent", dc)
	each("dentn", dn)
	each("dents", mini(24, b.dents.size()))
	each("crush", Vector4(b.crush[0], b.crush[1], b.crush[2], b.crush[3]))
	each("roof_in", b.roof)
	var burn := Vector4(b.burn[0], b.burn[1], b.burn[2], b.burn[3])
	if b.get("clean", false): burn = Vector4.ZERO
	var op: Array = CarVisual.PAINTS[int(p.old_paint)]
	var np: Array = CarVisual.PAINTS[int(p.paint)]
	var zr := PackedFloat32Array(b.zr)
	var zh := PackedFloat32Array(b.zh)
	var zb := PackedVector4Array()
	for i in 16:
		var q: Array = b.zb.get(str(i), [])
		zb.append(Vector4(q[0], q[1], q[2], q[3]) if q.size() == 4 else Vector4.ZERO)
		if i > 0 and i < 15 and b.pro.has(str(i)): zr[i] = 0.0
	for m in paints:
		for k in [["color", np[1]], ["color_edge", np[2]], ["metallic", np[3]], ["roughness", np[4]], ["flake", np[5]], ["old_color", op[1]], ["old_metallic", op[3] * 0.8], ["age", b.age], ["moss", b.moss], ["burn", burn], ["zrust", zr], ["zhole", zh], ["zbase", zb], ["grime", Color(b.grime[0], b.grime[1], b.grime[2], b.grime[3]).linear_to_srgb()]]: m.set_shader_parameter(k[0], k[1])
		if m.get_meta("livery"):
			var lc: Array = VehicleSpec.peek(p.id).vis.colors.get("livery", [0.75, 0.74, 0.70])
			m.set_shader_parameter("old_color", Color(lc[0], lc[1], lc[2]))
			m.set_shader_parameter("color", Color(lc[0], lc[1], lc[2]))
			m.set_shader_parameter("color_edge", Color(lc[0], lc[1], lc[2]) * 0.75)
			m.set_shader_parameter("metallic", 0.0)
	var wash := washed()
	var gd: float = float(b.grime[3]) * (1.0 - wash)
	var gc := Color(b.grime[0], b.grime[1], b.grime[2]).linear_to_srgb()
	var lamps := Vector4i.ZERO
	for i in 4: lamps[i] = _state(LAMPS[i], 0.35, 0.0, 1, 1, 2)
	var seats := Vector4i.ZERO
	var torn := Vector4.ZERO
	for i in 4:
		if not p.parts.has(SEATS[i]): continue
		seats[i] = 0 if Scrap.on(p, SEATS[i]) else 1
		torn[i] = clampf(1.0 - Scrap.cond(p, SEATS[i]) * 1.25, 0.0, 1.0)
	var mud := 1.0 - minf(1.0, Scrap.cond(p, "moqueta") * 1.2)
	for m in stds:
		var r: int = m.get_meta("role")
		m.set_shader_parameter("dirt_c", gc)
		m.set_shader_parameter("burn", burn if r != 3 else Vector4.ZERO)
		match r:
			0:
				m.set_shader_parameter("dirty", float(b.grime[3]) * 0.9)
				m.set_shader_parameter("rusty", clampf(float(b.zr[14]), 0.0, 1.0))
				if m.get_meta("body"): m.set_shader_parameter("albedo", np[1] if done_all() else op[1])
			1:
				m.set_shader_parameter("lamps", lamps)
				m.set_shader_parameter("dirty", float(b.grime[3]) * 0.6)
			2:
				m.set_shader_parameter("cabs", seats)
				m.set_shader_parameter("cabq", torn)
				m.set_shader_parameter("dirty", (0.55 if p.story == "inundado" else 0.30) * mud)
				m.set_shader_parameter("torn", clampf(1.0 - Scrap.cond(p, "guarnecido") * 1.3, 0.0, 0.8))
			3:
				m.set_shader_parameter("dirty", gd * 0.7)
				m.set_shader_parameter("rusty", 0.6 * (1.0 - wash) if p.story in ["abandonado", "inundado"] else 0.15)
	if vis.steering: vis.steering.visible = Scrap.on(p, "aro")
	if vis.dash:      # sin corriente no se enciende nada: una pantalla queda negra; unos relojes de aguja se ven, pero sin luz
		var live: bool = Scrap.on(p, "bateria") and Scrap.cond(p, "bateria") > 0.15 and Scrap.cond(p, "mazo") >= 0.2
		vis.dash.visible = Scrap.on(p, "cuadro")
		for q in vis.dash.get_children():
			if not q is MeshInstance3D: continue
			var dm: StandardMaterial3D = (q as MeshInstance3D).mesh.material
			var classic := dm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			var k := (0.85 if classic else 1.25) if live else (0.16 if classic else 0.012)
			dm.albedo_color = Color(k, k, k)
	if glass:
		var pn := Vector4i.ZERO
		for i in 4: pn[i] = _state(PANES[i], 0.45, 0.22, 1, 2, 3)
		glass.set_shader_parameter("panes", pn)
		glass.set_shader_parameter("dirt_c", gc)
		glass.set_shader_parameter("dirty", gd * 0.75)
		var sd := int(p.seed)
		glass.set_shader_parameter("seedv", Vector4(sd % 97 / 97.0, sd % 89 / 89.0, sd % 83 / 83.0, sd % 79 / 79.0))
	for i in 4:
		var c: String = CarParts.C4[i]
		var w := Scrap.on(p, "llanta_" + c)
		for q: MeshInstance3D in vis.spins[i].find_children("*", "MeshInstance3D", true, false):
			var n := String(q.name)
			q.visible = Scrap.on(p, "disco_" + c) if n.begins_with("Disc") else w
			if n.begins_with("Disc") and q.get_surface_override_material(0) is ShaderMaterial: (q.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("rusty", clampf(1.1 - Scrap.cond(p, "disco_" + c) * 1.4, 0.0, 1.0))
			if n.begins_with("Rim"): for s in q.mesh.get_surface_count(): (q.get_surface_override_material(s) as ShaderMaterial).set_shader_parameter("rusty", clampf(0.8 - Scrap.cond(p, "llanta_" + c), 0.0, 0.7))
			if n.begins_with("Tyre"): for s in q.mesh.get_surface_count(): (q.get_surface_override_material(s) as ShaderMaterial).set_shader_parameter("dirt", clampf(1.0 - Scrap.cond(p, "neum_" + c), 0.0, 0.8))
		if vis.hubs[i].get_child_count() > 1: vis.hubs[i].get_child(1).visible = Scrap.on(p, "pinza_" + c)
	if vis.contact: vis.contact.visible = true


func _state(k: String, crack: float, broke: float, a: int, b: int, none: int) -> int:
	if not p.parts.has(k): return 0
	if not Scrap.on(p, k): return none
	var c := Scrap.cond(p, k)
	return b if c < broke else (a if c < crack else 0)


func done_all() -> bool:
	return range(1, 15).all(func(z: int) -> bool: return not p.parts.has("z%d" % z) or Scrap.zone_state(p, z).ok)


## Parte de la carrocería ya lavada
func washed() -> float:
	var s := 0.0
	var n := 0.0
	for z in zm.list():
		s += float(cov[z][0])
		n += float(zm.count[z]) * 255.0
	return s / n if n > 0.0 else 0.0


# --- Máscara ------------------------------------------------------------------------------------
func _load_mask() -> void:
	bytes = PackedByteArray()
	var m := String(p.body.mask)
	if m != "":
		var raw := Marshalls.base64_to_raw(m).decompress(ZoneMap.W * ZoneMap.H * 4, FileAccess.COMPRESSION_ZSTD)
		if raw.size() == ZoneMap.W * ZoneMap.H * 4: bytes = raw
	if bytes.is_empty(): bytes.resize(ZoneMap.W * ZoneMap.H * 4)
	for z in p.body.pro: _fill(int(z), 15)
	img = Image.create_from_data(ZoneMap.W, ZoneMap.H, false, Image.FORMAT_RGBA8, bytes)
	tex = ImageTexture.create_from_image(img)
	_count()


func _count() -> void:
	cov = {}
	for z in 15: cov[z] = [0.0, 0.0, 0.0, 0.0]
	for i in zm.zones.size():
		var z := zm.zones[i]
		if z == 0: continue
		var c: Array = cov[z]
		var j := i * 4
		if bytes[j] == 0: continue
		c[0] += bytes[j]
		c[1] += bytes[j + 1]
		c[2] += bytes[j + 2]
		c[3] += bytes[j + 3]
	var zw := PackedFloat32Array()
	zw.resize(16)
	for z in range(1, 15): if int(zm.count[z]) > 0: zw[z] = clampf(cov[z][0] / 255.0 / float(zm.count[z]) * 1.1, 0.0, 1.0)
	for m in stds: if m.get_meta("role") < 2: m.set_shader_parameter("zwash", zw)
	for m in paints: if m.get_shader_parameter("carbon"): m.set_shader_parameter("zwash", zw)


func save_mask() -> void:
	p.body.mask = Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_ZSTD))


## Rellena un panel entero en las capas indicadas (bits)
func _fill(z: int, layers: int) -> void:
	for i in zm.zones.size():
		if zm.zones[i] != z: continue
		for l in 4: if layers & (1 << l): bytes[i * 4 + l] = 255
	# los bordes que no pertenecen a ningún panel también se cubren, para que no quede un reborde sin pintar
	for i in range(ZoneMap.W + 1, zm.zones.size() - ZoneMap.W - 1):
		if zm.zones[i] == 0 and (zm.zones[i - 1] == z or zm.zones[i + 1] == z or zm.zones[i - ZoneMap.W] == z or zm.zones[i + ZoneMap.W] == z):
			for l in 4: if layers & (1 << l): bytes[i * 4 + l] = 255


func fill(z: int, layers: int) -> void:
	_fill(z, layers)
	_count()
	upload()


func clear_zone(z: int) -> void:
	for i in zm.zones.size(): if zm.zones[i] == z: for l in 4: bytes[i * 4 + l] = 0
	_count()
	upload()


## Dónde queda, a lo largo del coche, algo que iba en z cuando el chasis está encogido por un golpe (como wreck_push en el shader)
func pushed(z: float) -> float:
	var c: Array = p.body.crush
	var a := clampf((float(pan.bz[0]) + 1.05 - z) / 1.05, 0.0, 1.0)
	var b := clampf((z - float(pan.bz[1]) + 0.95) / 0.95, 0.0, 1.0)
	return z + 0.42 * float(c[0]) * a * a * (1.0 - 0.5 * absf(float(c[1]))) - 0.38 * float(c[2]) * b * b * (1.0 - 0.5 * absf(float(c[3])))


## Pone la máscara de acuerdo con el proyecto: un panel recién comprado no trae lo pintado en el viejo, y un cambio de color borra la pintura
func sync() -> void:
	var ch := false
	for z in zm.list():
		if p.body.pro.has(str(z)): continue
		var c: Array = p.body.cov.get(str(z), [0.0, 0.0, 0.0, 0.0])
		for l in 4:
			var s := share(z, l)
			if float(c[l]) <= 0.0 and s > 0.0:
				for i in zm.zones.size(): if zm.zones[i] == z: bytes[i * 4 + l] = 0
				ch = true
			elif float(c[l]) >= 0.9 and s < 0.86:
				_fill(z, 1 << l)
				ch = true
	if ch:
		_count()
		upload()


func upload() -> void:
	img.set_data(ZoneMap.W, ZoneMap.H, false, Image.FORMAT_RGBA8, bytes)
	tex.update(img)


## Pasada de herramienta: capa 0 lavado, 1 lijado, 2 imprimación, 3 pintura. Cada capa solo agarra sobre la anterior.
## Devuelve cuánto ha avanzado (0 = ya estaba hecho o falta el paso anterior).
func stroke(at: Vector3, n: Vector3, layer: int, radius: float, power: float, only_zone := 0) -> int:
	var f := zm.frame
	var tiles := []
	var a := n.abs()
	var u := (at.z - float(f[0])) / (float(f[1]) - float(f[0])) * 256.0
	var ru := radius / (float(f[1]) - float(f[0])) * 256.0
	var vy := at.y / float(f[2]) * 80.0
	var ry := radius / float(f[2]) * 80.0
	var wx := at.x / float(f[3]) * 0.5 + 0.5
	var rw := radius / float(f[3]) * 0.5
	if a.y > 0.25: tiles.append([u, 160.0 + wx * 112.0, ru, rw * 112.0, 0, 160, 256, 272])
	if a.x > 0.25: tiles.append([u, vy + (80.0 if at.x > 0.0 else 0.0), ru, ry, 0, 80 if at.x > 0.0 else 0, 256, 160 if at.x > 0.0 else 80])
	if a.z > 0.25: tiles.append([wx * 128.0 + (128.0 if n.z > 0.0 else 0.0), 272.0 + vy, rw * 128.0, ry, 128 if n.z > 0.0 else 0, 272, 256 if n.z > 0.0 else 128, 352])
	var gain := 0
	for t in tiles:
		for y in range(maxi(t[5], int(t[1] - t[3])), mini(t[7], int(t[1] + t[3]) + 1)):
			for x in range(maxi(t[4], int(t[0] - t[2])), mini(t[6], int(t[0] + t[2]) + 1)):
				var dx: float = (x + 0.5 - t[0]) / t[2]
				var dy: float = (y + 0.5 - t[1]) / t[3]
				var d := dx * dx + dy * dy
				if d >= 1.0: continue
				var i := y * 256 + x
				var z := zm.zones[i]
				if only_zone > 0 and z != 0 and z != only_zone: continue
				var j := i * 4 + layer
				var old := bytes[j]
				var top := 255
				if layer > 0:
					top = bytes[j - 1]
					if layer == 2 and int((p.body.zb.get(str(z), [0, 0, 0, 0]) as Array)[3]) == 1: top = bytes[i * 4]
				var v := mini(top, old + int(power * (1.0 - d) * (1.0 - d) * 255.0 + 1.0))
				if v <= old: continue
				bytes[j] = v
				if z > 0:
					cov[z][layer] += v - old
					gain += v - old
	if gain > 0: _dirty = true
	return gain


## Parte de un panel cubierta por una capa, de 0 a 1
func share(z: int, layer: int) -> float:
	return clampf(float(cov[z][layer]) / maxf(1.0, float(zm.count[z]) * 255.0), 0.0, 1.0)


## Pasa lo pintado al proyecto; si a un panel le queda muy poco, lo da por acabado
func commit() -> Array:
	var done := []
	for z in zm.list():
		var c := [0.0, 0.0, 0.0, 0.0]
		for l in 4:
			c[l] = share(z, l)
			if c[l] > 0.86 and c[l] < 0.9999 and (l == 0 or c[l - 1] >= 0.86):
				_fill(z, 1 << l)
				c[l] = 1.0
				done.append([z, l])
		if c[0] > 0.0: p.body.cov[str(z)] = c.map(func(x: float) -> float: return snappedf(x, 0.001))
	if done.size():
		_count()
		upload()
	return done


func _process(dt: float) -> void:
	_mask_t -= dt
	if _dirty and _mask_t <= 0.0:
		_dirty = false
		_mask_t = 0.033
		upload()


# --- Tocar el coche --------------------------------------------------------------------------------
## Rayo contra la carrocería (en coordenadas del mundo): {pos, normal, zone} en coordenadas del coche, o vacío
func pick(from: Vector3, dir: Vector3) -> Dictionary:
	if tri == null:
		var f := PackedVector3Array()
		for m in meshes:
			if String(m.name) in ["Interior", "SteeringWheel", "PedalAccel", "PedalBrake", "Wipers"]: continue
			var t := _to_car(m, vis)
			var g := m.mesh.get_faces()
			f.append_array(t * g if not t.is_equal_approx(Transform3D.IDENTITY) else g)
		tri = TriangleMesh.new()
		tri.create_from_faces(f)
	var inv := vis.global_transform.affine_inverse()
	var o := inv * from
	var d := (inv.basis * dir).normalized()
	for i in 4:      # atraviesa los huecos de los paneles que faltan
		var h := tri.intersect_ray(o, d)
		if h.is_empty(): return {}
		var n: Vector3 = h.normal
		if n.dot(d) > 0.0: n = -n
		var z := zm.zone_at(h.position, n)
		if z > 0 and z <= 10 and p.parts.has("z%d" % z) and not Scrap.on(p, "z%d" % z) and i < 3:
			o = h.position + d * 0.01
			continue
		return {"pos": h.position, "normal": n, "zone": z}
	return {}


# --- Panel suelto y vano -------------------------------------------------------------------------------
## Copia del panel z (chapa, cristales, embellecedores) para animarlo mientras se quita o se pone
func ghost_panel(z: int) -> Node3D:
	var root := Node3D.new()
	for m in meshes:
		if String(m.name) in ["SteeringWheel", "PedalAccel", "PedalBrake", "Wipers"]: continue
		var q := MeshInstance3D.new()
		q.mesh = m.mesh
		q.transform = _to_car(m, vis)
		for i in m.mesh.get_surface_count():
			var s: ShaderMaterial = m.get_surface_override_material(i).duplicate()
			s.set_shader_parameter("only", z)
			q.set_surface_override_material(i, s)
		root.add_child(q)
	return root


## Interior del vano y del maletero: lo que se ve al faltar la tapa
func _build_bay() -> void:
	bay = Node3D.new()
	vis.add_child(bay)
	var m := StandardMaterial3D.new()
	m.albedo_color = (CarVisual.PAINTS[int(p.old_paint)][1] as Color).lerp(Color(0.02, 0.02, 0.02), 0.9)
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if pan.has("h"):
		var pts := []
		for i in range(0, pan.h.size(), 2): pts.append(Vector2(maxf(0.0, pan.h[i]), pan.h[i + 1]))
		var zf := INF
		var zb := -INF
		var wx := 0.0
		for q in pts:
			zf = minf(zf, q.y)
			zb = maxf(zb, q.y)
			wx = maxf(wx, q.x)
		bay.add_child(_tub(Vector3(-wx * 0.92, 0.24, zf + 0.42), Vector3(wx * 0.97, float(pan.hy) - 0.03, zb - 0.02), m))
	if pan.has("b"): bay.add_child(_tub(Vector3(-float(pan.b.x) * 0.94, 0.26, float(pan.b.z) + 0.02), Vector3(float(pan.b.x) * 0.94, float(pan.b.y) - 0.02, float(pan.bz[1]) - 0.30), m))
	for z in [float(pan.bz[0]) + 0.17, float(pan.bz[1]) - 0.17]:      # traviesas de los parachoques
		var bm := BoxMesh.new()
		bm.size = Vector3(float(pan.W) * 1.25, 0.13, 0.07)
		bm.material = ShopProps.mat("EngIron", 2)
		var q := MeshInstance3D.new()
		q.mesh = bm
		q.position = Vector3(0, 0.44, z)
		bay.add_child(q)
		beams.append(q)


## Caja abierta por arriba, con refuerzos
func _tub(a: Vector3, b: Vector3, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
		for v in [p0, p1, p2, p0, p2, p3]: st.add_vertex(v)
	if b.y - a.y < 0.05 or b.z - a.z < 0.05: b = a + Vector3(maxf(b.x - a.x, 0.1), maxf(b.y - a.y, 0.05), maxf(b.z - a.z, 0.05))
	quad.call(Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z))
	for x in [a.x, b.x]: quad.call(Vector3(x, a.y, a.z), Vector3(x, a.y, b.z), Vector3(x, b.y, b.z), Vector3(x, b.y, a.z))
	for z in [a.z, b.z]: quad.call(Vector3(a.x, a.y, z), Vector3(b.x, a.y, z), Vector3(b.x, b.y, z), Vector3(a.x, b.y, z))
	st.generate_normals()
	var r := MeshInstance3D.new()
	r.mesh = st.commit()
	r.material_override = m
	return r


func apply_hide() -> void:
	each("hide_mask", _hide | extra_hide)


func open_floor(v: bool) -> void:
	for m in stds: if m.get_meta("role") == 0: m.set_shader_parameter("nofloor", 1.0 if v else 0.0)


## Perfila el panel elegido
func outline(z: int) -> void:
	for m in paints: m.set_shader_parameter("sel_zone", z)


## Resalta un panel y lo que le falta (paso 0 a 3), y dibuja el cerco de la herramienta
func mark(z: int, step: int, k := 1.0) -> void:
	for m in paints:
		m.set_shader_parameter("mark", k if step >= 0 else 0.0)
		m.set_shader_parameter("mark_zone", z)
		m.set_shader_parameter("mark_step", maxi(0, step))


func aim(at: Vector3, r: float) -> void:
	for m in paints:
		m.set_shader_parameter("aim", at)
		m.set_shader_parameter("aim_r", r)
