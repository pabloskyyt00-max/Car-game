class_name HoodKit
extends WreckVisual
## Un capó que se abre en un coche cualquiera, con su motor dentro: el mismo desmontable del taller, armado.
## Recorta la tapa en el sombreador (la chapa y sus vinilos no cambian) y la cuelga de una bisagra. Al cerrarla, el coche vuelve a sus materiales de siempre.
const HIDDEN := ["ciguenal", "cojinetes", "piston", "junta", "valvulas", "arboles", "distribucion", "bomba_aceite", "volante", "embrague", "sellos", "rotor", "excentrica"]
const NONE := {"rourke_dingo": "Lleva el motor al aire", "moravik_aero": "El motor va detrás, sin tapa"}
const ZONES := {3: 1.05, 4: -1.45}      ## panel y cuánto gira al abrirse
var sp: VehicleSpec
var zone := 3
var hinge: Node3D
var rig: Node3D
var rod: MeshInstance3D
var open := 0.0
var target := 0.0
var _was: Array = []            ## [malla, superficie, material] de antes
var _far := 0.0
var bare := false               ## se ha caído la tapa: solo queda el vano con su motor


# --- Medidas (también las usa el taller) ------------------------------------------------------------------------------------
## Dónde está el motor a lo largo del coche
static func engine_at(s: VehicleSpec, pn: Dictionary) -> float:
	var z := float(s.vis.get("engine_z", -1.2))
	if z > 0.0 or s.drivetrain != "FWD" or not pn.get("h"): return z
	var back := -INF      # atravesado delante: entre la base del capó y el morro (en una furgoneta va muy adelantado)
	for i in range(1, pn.h.size(), 2): back = maxf(back, pn.h[i])
	return minf(z, maxf(back - 0.30, (back + float(pn.bz[0])) * 0.5))


## Dónde va el motor cuando está en el coche. box: [alto, bajo, fondo] de sus piezas.
static func seat(s: VehicleSpec, pn: Dictionary, box: Array) -> Transform3D:
	var ez := engine_at(s, pn)
	var hy := float(pn.get("hy", 0.75)) if ez < 0.0 else float((pn.get("b", {}) as Dictionary).get("y", s.dimensions.y * 0.62))
	var k := minf(0.96, (hy - 0.05 - 0.13) / maxf(0.1, box[0] - box[1]))
	var zr: float = pn.bz[1]
	var mid := ez > 0.0 and ez < s.rear_z - 0.05
	if mid: k = clampf(k, 0.55, 0.82)
	var y: float = 0.13 - box[1] * k
	var b := Basis().scaled(Vector3.ONE * k)
	if s.is_electric(): return Transform3D(b, Vector3(0, y, (s.front_z + s.rear_z) * 0.5))
	if s.drivetrain == "FWD": return Transform3D(Basis(Vector3.UP, PI * 0.5) * b, Vector3(-0.28 * k, y, ez))
	if mid: return Transform3D(b, Vector3(0, y, zr - 0.22 - box[2] * k))      # central: la caja queda detrás del eje
	if ez > 0.0: return Transform3D(Basis(Vector3.UP, PI) * b, Vector3(0, y, minf(ez, zr - 0.16 - 0.32 * k)))
	return Transform3D(b, Vector3(0, y, ez - 0.12))


## Hasta dónde llega un panel por detrás (el capó) o por delante (la tapa trasera): ahí va la bisagra
static func hinge_z(pn: Dictionary, z: int) -> float:
	if z != 3: return float((pn.get("b", {}) as Dictionary).get("z", pn.get("tz", 1.0)))
	var r := -INF
	for i in range(1, pn.h.size(), 2): r = maxf(r, pn.h[i])
	return r


# --- Capó en la calle -----------------------------------------------------------------------------------------------------------
static func zone_of(s: VehicleSpec) -> int: return 3 if s.is_electric() or engine_at(s, ZoneMap.panels(s.id)) < 0.0 else 4


## Por qué no se le puede levantar la tapa a este coche, o nada
static func cannot(id: String, l: Dictionary) -> String:
	var s := VehicleSpec.peek(id)
	var pn := ZoneMap.panels(id)
	if NONE.has(id): return NONE[id]
	if zone_of(s) == 3 and int(Crash.state(l.get("hits", []), id).hood) > 0: return "El capó está destrozado" if CrashVisual.on() else ""
	if pn.is_empty(): return "No tiene capó"
	if zone_of(s) == 3:
		if not pn.get("h"): return "No tiene capó"
		if int((l.get("rally", {}) as Dictionary).get("pods", 0)) > 0: return "Los focos lo tapan"
		return ""
	if not pn.has("b") or pn.get("t", []).size() > 0: return "El motor va detrás, sin tapa"
	if AeroKit.mount(id).stock_wing or int(l.get("wing", 0)) > 0: return "El alerón no deja abrirlo"
	return ""


## Si este equipo puede con varios motores a la vista: en el teléfono y en el navegador solo se enseña el que tú abres
static func shows() -> bool: return not Lite.on() and not Settings.is_mobile() and not Settings.is_web()


## Lo que tiene que haber llegado antes (en el navegador)
static func packs(id: String, l := {}) -> Array:
	var s := Engines.base(id, String(l.get("eng", "")))
	return ["taller"] + ([] if s.is_electric() else [Packs.engine(CarParts.kind(s))])


static func of(c: Car) -> HoodKit: return on(c.visual)


static func on(v: CarVisual) -> HoodKit:
	for q in v.get_children(): if q is HoodKit: return q
	return null


## Abre (o cierra) el capó de un coche. now: sin animación.
static func lift(c: Car, up: bool, now := false) -> HoodKit: return raise(c.visual, c.spec, up, now)


static func raise(v: CarVisual, s: VehicleSpec, up: bool, now := false) -> HoodKit:
	var k := on(v)
	if k == null:
		if not up or v.solid_far or cannot(s.id, v.look) != "": return null
		k = HoodKit.new()
		v.add_child(k)
		k.fit(v, s)
	if k.bare: return k
	k.target = 1.0 if up else 0.0
	if now: k.open = k.target
	k._pose()
	k.set_process(not now)
	return k


## El vano a la vista de un coche que ha perdido el capó en un golpe
static func lay(v: CarVisual, s: VehicleSpec) -> HoodKit:
	var k := HoodKit.new()
	k.bare = true
	v.add_child(k)
	k.vis = v
	k.sp = s
	k.p = {"id": s.id, "old_paint": int(v.look.paint), "parts": {}}
	k.pan = ZoneMap.panels(s.id)
	k.zone = 3
	k._far = 0.0 if v.far == null else CarVisual.far_dist()
	k._build_bay()
	for b in k.beams: b.visible = false
	if engine_at(s, k.pan) < 0.0 and packs(s.id, v.look).all(Packs.has): k._motor()
	k.set_process(false)
	k.tree_exiting.connect(func() -> void: for n in [k.bay, k.rig]: if n: n.queue_free())
	return k


func fit(v: CarVisual, s: VehicleSpec) -> void:
	vis = v
	sp = s
	p = {"id": sp.id, "old_paint": int(vis.look.paint), "parts": {}}
	pan = ZoneMap.panels(sp.id)
	zm = ZoneMap.new()
	zm.frame = [-2.2, 2.2, 1.5, 1.1]
	zone = zone_of(sp)
	_far = 0.0 if vis.far == null else CarVisual.far_dist()
	_noise = load("res://assets/tex/noise.png")
	hinge = Node3D.new()
	var hz := hinge_z(pan, zone)
	var lid := Node3D.new()
	hinge.add_child(lid)
	var hy := 0.0
	var hd := 9.0
	var sc: Node3D = vis.get_child(1 if vis.far else 0)
	for m: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		if m.get_parent() in vis.spins or m.is_queued_for_deletion() or not m.is_visible_in_tree(): continue
		if String(m.get_meta("part", m.name)) in ["Interior", "SteeringWheel", "PedalAccel", "PedalBrake", "Wipers"]: continue
		var tr := _to_car(m, vis)
		if not _near(tr * m.mesh.get_aabb()): continue
		for i in m.mesh.get_surface_count():
			var src := m.get_surface_override_material(i)
			var body: bool = src is ShaderMaterial and (src as ShaderMaterial).shader == vis.paint_mat.shader
			var key := m.mesh.surface_get_material(i).resource_name if m.mesh.surface_get_material(i) else ""
			if not body and not (src is StandardMaterial3D and key in ["Material_2", "Hardware", "Mechanical", "Panel Sides"]): continue
			var cut := _slice(m.mesh.surface_get_arrays(i), tr)
			if cut.is_empty(): continue
			if cut[2] < hd or cut[2] == hd and cut[1] > hy:
				hy = cut[1]
				hd = cut[2]
			var mat := _paint(src, tr) if body else _std(src, 0, tr)
			if not body:
				mat.set_shader_parameter("dirty", 0.0)
				mat.set_shader_parameter("noise", _noise)
			_was.append([m, i, src])
			m.set_surface_override_material(i, mat)
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cut[0])
			var q := MeshInstance3D.new()
			q.mesh = am
			q.transform = tr
			q.visibility_range_end = _far
			var alone: ShaderMaterial = mat.duplicate()
			q.material_override = alone
			lid.add_child(q)
			_was.append([q, -1, alone])
	mats = []
	for q in _was: mats.append(q[2] if q[1] == -1 else (q[0] as MeshInstance3D).get_surface_override_material(q[1]))
	_static_params()
	each("hide_mask", 1 << zone)
	for q in _was: if q[1] == -1: (q[2] as ShaderMaterial).set_shader_parameter("only", zone)
	if hy <= 0.0: hy = float(pan.get("hy", 0.8))
	hinge.position = Vector3(0, hy, hz)
	lid.position = -hinge.position
	vis.add_child(hinge)
	_build_bay()
	for b in beams: b.visible = false
	for q: MeshInstance3D in bay.get_children(): if q.material_override: (q.material_override as StandardMaterial3D).albedo_color = Color(0.012, 0.012, 0.013)
	_motor()
	_prop_rod()


func _paint(src: ShaderMaterial, tr: Transform3D) -> ShaderMaterial:
	var m: ShaderMaterial = src.duplicate()
	m.shader = load("res://shaders/paint_lid.gdshader")
	m.set_shader_parameter("to_car", Projection(tr))
	return m


## Caja que ocupa la tapa, con un margen
func _box() -> AABB:
	var x := 0.0
	var a := INF
	var b := -INF
	if zone == 3:
		for i in range(0, pan.h.size(), 2):
			x = maxf(x, pan.h[i])
			a = minf(a, pan.h[i + 1])
			b = maxf(b, pan.h[i + 1])
		return AABB(Vector3(-x - 0.12, float(pan.hy) - 0.02, a - 0.12), Vector3(x * 2.0 + 0.24, 1.6, b - a + 0.24))
	x = float(pan.b.x)
	a = float(pan.b.z)
	b = float(pan.bz[1]) + 0.1
	return AABB(Vector3(-x - 0.12, float(pan.b.y) - 0.05, a - 0.12), Vector3(x * 2.0 + 0.24, 1.6, b - a + 0.24))


func _near(b: AABB) -> bool: return _box().intersects(b)


## Los triángulos de una superficie que caen en la tapa: [superficie nueva, altura junto a la bisagra, a qué distancia de ella], o vacío si no hay ninguno
func _slice(a: Array, tr: Transform3D) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var box := _box()
	var hz := hinge_z(pan, zone)
	var w := tr * v
	var inside := PackedByteArray()
	inside.resize(v.size())
	var top := 0.0
	var near := 9.0      # la chapa de la bisagra: el punto más alto entre los más cercanos (hay coches con muy pocos vértices ahí)
	for i in w.size():
		if not box.has_point(w[i]): continue
		inside[i] = 1
		if absf(w[i].x) > 0.45: continue
		var d := maxf(0.14, absf(w[i].z - hz))
		if d < near or d == near and w[i].y > top:
			near = d
			top = w[i].y
	var keep := PackedInt32Array()
	for i in range(0, ix.size(), 3):
		if inside[ix[i]] or inside[ix[i + 1]] or inside[ix[i + 2]]: keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
	if keep.is_empty(): return []
	var o := a.duplicate()
	o[Mesh.ARRAY_INDEX] = keep
	return [_compact(o), top, near]


## Deja solo los vértices que se usan
static func _compact(a: Array) -> Array:
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var to := {}
	var from := PackedInt32Array()
	var ni := PackedInt32Array()
	for i in ix:
		if not to.has(i):
			to[i] = from.size()
			from.append(i)
		ni.append(to[i])
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if a[k] == null or a[k].size() == 0: continue
		var st: int = a[k].size() / n
		var r: Variant = a[k].duplicate()
		r.resize(from.size() * st)
		for i in from.size(): for j in st: r[i * st + j] = a[k][from[i] * st + j]
		o[k] = r
	o[Mesh.ARRAY_INDEX] = ni
	return o


## El motor, armado y en su sitio, y lo que lo rodea
func _motor() -> void:
	rig = Node3D.new()
	vis.add_child(rig)
	if sp.is_electric(): return      # delante solo hay un maletero
	var kind := CarParts.kind(sp)
	var e: Dictionary = CarParts.engines()[kind]
	var box := [0.0, 0.0, 0.0]
	var m := Node3D.new()
	for k in CarParts.motor(sp):
		var s: Array = e[k].s
		var q := ShopProps.piece("motor_" + kind, k)
		box[0] = maxf(box[0], q.position.y + float(s[4]) * 0.5)
		box[1] = minf(box[1], q.position.y - float(s[4]) * 0.5)
		box[2] = maxf(box[2], q.position.z + float(s[5]) * 0.5)
		if HIDDEN.any(func(h: String) -> bool: return k.begins_with(h)):
			q.free()
			continue
		_show(q, m)
	m.transform = seat(sp, pan, box)
	rig.add_child(m)
	var ez := engine_at(sp, pan)
	var hy := float(pan.get("hy", 0.75))
	# con la tapa abierta el motor se enseña: se sube hasta casi tocarla y se centra en el vano
	if zone == 3: m.basis = m.basis.scaled(Vector3.ONE * 1.12)
	var size_ := m.scale.y
	var lift_ := clampf((hy if zone == 3 else float(pan.b.y)) - 0.06 - (m.position.y + float(box[0]) * size_), 0.0, 0.24)
	m.position.y += lift_
	if zone == 3 and sp.drivetrain != "FWD":
		var box_ := _box()
		m.position.z = maxf(m.position.z, box_.position.z + box_.size.z * 0.5 + 0.16)
	if zone == 3:      # agrandado para lucirlo, que no se salga por el morro
		var nose := INF
		for q: MeshInstance3D in m.get_children(): if q.mesh: nose = minf(nose, (m.transform * q.transform * q.mesh.get_aabb()).position.z)
		m.position.z += maxf(0.0, float(pan.bz[0]) + 0.06 - nose)
	ez = m.position.z if ez < 0.0 else ez
	var at := {"bateria": Vector3(0.46, hy - 0.20, ez + 0.16), "filtro_aire": Vector3(-0.50, hy - 0.16, ez - 0.12), "centralita": Vector3(0.50, hy - 0.14, ez - 0.22), "radiador": Vector3(0, minf(0.46, hy - 0.27), float(pan.bz[0]) + 0.30)}
	if ez > 0.0: at = {}
	for k in at:
		var q := ShopProps.piece("chasis", k)
		q.position += at[k]
		if k == "radiador": q.scale.x = 1.3
		_show(q, rig)


func _show(q: MeshInstance3D, home: Node3D) -> void:
	q.visibility_range_end = minf(26.0, _far) if _far > 0.0 else 26.0
	q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	home.add_child(q)


## Varilla que sostiene el capó
func _prop_rod() -> void:
	if zone != 3: return
	var x := 0.0
	var a := INF
	for i in range(0, pan.h.size(), 2):
		x = maxf(x, pan.h[i])
		a = minf(a, pan.h[i + 1])
	var foot := Vector3(x * 0.82, float(pan.hy) - 0.02, lerpf(a, hinge.position.z, 0.45))
	var tip := hinge.position + Basis(Vector3.RIGHT, ZONES[3]) * (Vector3(x * 0.76, hinge.position.y - 0.06, lerpf(a, hinge.position.z, 0.50)) - hinge.position)
	var c := CylinderMesh.new()
	c.top_radius = 0.006
	c.bottom_radius = 0.006
	c.height = foot.distance_to(tip)
	c.radial_segments = 6
	c.material = ShopProps.mat("EngSteel")
	rod = MeshInstance3D.new()
	rod.mesh = c
	rod.visibility_range_end = 20.0
	vis.add_child(rod)
	var y := (tip - foot).normalized()
	var side := y.cross(Vector3.FORWARD).normalized()
	rod.transform = Transform3D(Basis(side, y, side.cross(y)), (foot + tip) * 0.5)


func _pose() -> void:
	hinge.rotation.x = smoothstep(0.0, 1.0, open) * float(ZONES[zone])
	if rod: rod.visible = open > 0.98


func _process(dt: float) -> void:
	if bare:      # sin capó no hay nada que mover
		set_process(false)
		return
	open = move_toward(open, target, dt * 1.5)
	_pose()
	if open != target: return
	set_process(false)
	if target == 0.0: drop()


## Cerrado del todo: fuera el recorte, el motor y la bisagra
func drop() -> void:
	for q in _was: if q[1] >= 0 and is_instance_valid(q[0]): (q[0] as MeshInstance3D).set_surface_override_material(q[1], q[2])
	for n in [hinge, bay, rig, rod]: if n: n.queue_free()
	vis.remove_child(self)
	queue_free()
