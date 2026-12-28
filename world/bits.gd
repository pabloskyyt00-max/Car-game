class_name Bits
extends Node3D
## Lo que salta en los golpes: cristales, astillas de plástico, chispas y las piezas enteras que se desprenden. Uno por partida, compartido.
const SHARDS := 180
const SPARKS := 90
const PARTS := 12
const TTL := 60.0
var _sh: MultiMesh
var _sp: MultiMesh
var _a: Array = []           ## trocitos: [posición, velocidad, giro, eje, vida, suelo, tamaño]
var _b: Array = []           ## chispas: [posición, velocidad, vida, suelo]
var _i := 0
var _j := 0
var _alive := 0.0
var _parts: Array = []       ## [cuerpo, vida]


static func of(c: Node3D) -> Bits:
	var home := c.get_parent()
	if home == null or not c.is_inside_tree(): return null
	if is_instance_valid(_now) and _now.is_inside_tree() and _now.get_world_3d() == c.get_world_3d(): return _now
	_now = Bits.new()
	home.add_child(_now)
	return _now


static var _now: Bits


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var tri := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, -0.3), Vector3(0.5, 0, -0.42), Vector3(0.06, 0, 0.6)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	tri.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.18
	m.metallic_specular = 0.8
	_sh = _multi(tri, m, SHARDS)
	var q := BoxMesh.new()
	q.size = Vector3(0.012, 0.012, 1.0)
	var e := StandardMaterial3D.new()
	e.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	e.vertex_color_use_as_albedo = true
	e.albedo_color = Color(5.0, 2.6, 0.9)
	_sp = _multi(q, e, SPARKS)
	for i in SHARDS: _a.append([Vector3.ZERO, Vector3.ZERO, 0.0, Vector3.UP, 0.0, 0.0, 0.0])
	for i in SPARKS: _b.append([Vector3.ZERO, Vector3.ZERO, 0.0, 0.0])
	set_process(false)


func _multi(mesh: Mesh, m: Material, n: int) -> MultiMesh:
	mesh.surface_set_material(0, m)
	var q := MultiMesh.new()
	q.transform_format = MultiMesh.TRANSFORM_3D
	q.use_colors = true
	q.mesh = mesh
	q.instance_count = n
	for i in n:
		q.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -500, 0)))
		q.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-20000, -2000, -20000), Vector3(40000, 6000, 40000))
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	return q


## Altura del suelo bajo un punto
func _floor(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.4, 0), p + Vector3(0, -6, 0), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if r else p.y - 0.5


func _throw(at: Vector3, out: Vector3, vel: Vector3, n: int, spread: float, col: Callable, big: float) -> void:
	var y := _floor(at)
	for k in n:
		var o: Array = _a[_i]
		o[0] = at + Vector3(randf_range(-0.25, 0.25), randf_range(-0.12, 0.18), randf_range(-0.25, 0.25))
		o[1] = vel * randf_range(0.45, 0.85) + (out + Vector3(randf_range(-1, 1), randf_range(0.1, 1.1), randf_range(-1, 1))) * randf_range(0.6, spread)
		o[2] = randf_range(-22, 22)
		o[3] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		o[4] = randf_range(9.0, 16.0)
		o[5] = y + 0.012
		o[6] = big * randf_range(0.5, 1.5)
		_sh.set_instance_color(_i, col.call())
		_i = (_i + 1) % SHARDS
	_wake(16.0)


## Astillas: del color del coche y de plástico negro
func shards(at: Vector3, out: Vector3, vel: Vector3, n: int, look: Dictionary) -> void:
	var c: Color = Look.paint_of(look)[0]
	c = c.linear_to_srgb()
	_throw(at, out, vel, n, 4.0, func() -> Color: return c if randf() < 0.4 else Color(0.05, 0.05, 0.055), 0.055)


func glass(at: Vector3, out: Vector3, vel: Vector3, n: int) -> void:
	_throw(at, out, vel, n, 3.0, func() -> Color: return Color(0.72, 0.84, 0.82).lerp(Color.WHITE, randf()), 0.026)


func sparks(at: Vector3, out: Vector3, vel: Vector3, n: int) -> void:
	var y := _floor(at)
	for k in n:
		var o: Array = _b[_j]
		o[0] = at
		o[1] = vel * randf_range(0.35, 0.8) + (out + Vector3(randf_range(-0.7, 0.7), randf_range(0.0, 1.2), randf_range(-0.7, 0.7))) * randf_range(1.0, 4.5)
		o[2] = randf_range(0.15, 0.55)
		o[3] = y + 0.01
		_j = (_j + 1) % SPARKS
	_wake(0.8)


## Una pieza entera: sale con la velocidad del coche y se queda en el suelo
func part(cv: CrashVisual, sheets: Array, pose: Transform3D, kg: float) -> void:
	var bx := AABB()
	for i in sheets.size():
		var b := AABB(sheets[i].v[0], Vector3.ZERO)
		for p: Vector3 in sheets[i].v: b = b.expand(p)
		bx = b if i == 0 else bx.merge(b)
	var rb := RigidBody3D.new()
	rb.mass = kg
	rb.collision_layer = 0
	rb.collision_mask = 1 | 2      # con los coches no: a ellos les contaría como un choque
	rb.continuous_cd = true
	rb.linear_damp = 0.12
	rb.angular_damp = 0.5
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = bx.size.max(Vector3.ONE * 0.06) * 0.9
	cs.shape = sh
	rb.add_child(cs)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	pm.bounce = 0.18
	rb.physics_material_override = pm
	var mid := bx.get_center()
	for s: Crumple.Sheet in sheets:
		if s.node == null: continue
		var q := MeshInstance3D.new()
		q.mesh = s.node.mesh
		if q.mesh.get_surface_count() == 0: continue
		q.set_surface_override_material(0, s.mat)
		q.visibility_range_end = 140.0
		q.transform = Transform3D(Basis.IDENTITY, -mid) * s.to
		rb.add_child(q)
	add_child(rb)
	rb.global_transform = cv.root.global_transform * pose * Transform3D(Basis.IDENTITY, mid)
	var c := cv.body
	rb.linear_velocity = c.linear_velocity * 0.82 + c.angular_velocity.cross(rb.global_position - c.global_position) + Vector3(randf_range(-0.8, 0.8), randf_range(0.6, 2.2), randf_range(-0.8, 0.8))
	rb.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	rb.reset_physics_interpolation()
	_parts.append([rb, TTL])
	if _parts.size() > PARTS: _parts.pop_front()[0].queue_free()
	_wake(TTL)


func _wake(t: float) -> void:
	_alive = maxf(_alive, t)
	set_process(true)


func _process(dt: float) -> void:
	_alive -= dt
	dt = minf(dt, 0.05)
	for i in SHARDS:
		var o: Array = _a[i]
		if o[4] <= 0.0: continue
		o[4] -= dt
		var p: Vector3 = o[0]
		var v: Vector3 = o[1]
		if v != Vector3.ZERO:
			v.y -= 9.8 * dt
			v *= 1.0 - 0.5 * dt
			p += v * dt
			if p.y < o[5]:
				p.y = o[5]
				v = Vector3(v.x * 0.55, -v.y * 0.25, v.z * 0.55)
				o[2] *= 0.4
				if v.length_squared() < 0.12: v = Vector3.ZERO
			o[0] = p
			o[1] = v
		var rest: bool = v == Vector3.ZERO
		var b := Basis(Vector3.UP, float(o[2]) + i) if rest else Basis(o[3], float(o[2]) * float(o[4]))
		_sh.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * (float(o[6]) if o[4] > 0.0 else 0.0001)), p))
	for i in SPARKS:
		var o: Array = _b[i]
		if o[2] <= 0.0: continue
		o[2] -= dt
		var v: Vector3 = o[1]
		v.y -= 9.8 * dt
		var p: Vector3 = o[0] + v * dt
		if p.y < o[3]:
			p.y = o[3]
			v = Vector3(v.x * 0.7, absf(v.y) * 0.4, v.z * 0.7)
		o[0] = p
		o[1] = v
		var l := v.length()
		if o[2] <= 0.0 or l < 0.2:
			o[2] = 0.0
			_sp.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), p))
			continue
		var z := v / l
		var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized()
		_sp.set_instance_transform(i, Transform3D(Basis(x, z.cross(x), z * clampf(l * 0.02, 0.03, 0.45)), p))
		_sp.set_instance_color(i, Color.WHITE * clampf(float(o[2]) * 5.0, 0.15, 1.0))
	_kick(dt)
	for q in _parts.duplicate():
		q[1] -= dt
		if q[1] <= 0.0 or not is_instance_valid(q[0]):
			_parts.erase(q)
			if is_instance_valid(q[0]): q[0].queue_free()
	if _alive <= 0.0: set_process(false)


var _kick_t := 0.0


## El coche que pasa por encima de una pieza se la lleva por delante
func _kick(dt: float) -> void:
	_kick_t -= dt
	if _kick_t > 0.0 or _parts.is_empty(): return
	_kick_t = 0.06
	var sp := get_world_3d().direct_space_state
	var ask := PhysicsPointQueryParameters3D.new()
	ask.collision_mask = 4 | TrafficCar.LAYER
	for q in _parts:
		if float(q[1]) > TTL - 0.8 or not is_instance_valid(q[0]): continue
		var rb: RigidBody3D = q[0]
		ask.position = rb.global_position + Vector3(0, 0.35, 0)
		for r in sp.intersect_point(ask, 1):
			var c := r.collider as RigidBody3D
			if c == null or c.linear_velocity.length() < 3.0 or rb.linear_velocity.length() > c.linear_velocity.length() * 0.6: continue
			var v := c.linear_velocity
			rb.sleeping = false
			rb.linear_velocity = v * randf_range(0.7, 1.05) + v.cross(Vector3.UP).normalized() * randf_range(-3.0, 3.0) + Vector3(0, randf_range(1.0, 3.0), 0)
			rb.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9))


## Al empezar de nuevo no queda nada por el suelo
func sweep() -> void:
	for q in _parts: if is_instance_valid(q[0]): q[0].queue_free()
	_parts = []
	for i in SHARDS:
		_a[i][4] = 0.0
		_sh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -500, 0)))
