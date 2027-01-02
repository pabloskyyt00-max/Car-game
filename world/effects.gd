class_name TyreEffects
extends Node3D
## Humo, polvo, agua pulverizada y marcas de goma de todos los coches.
const MAX_MARKS := 3000
var cars: Array = []
var marks: MultiMesh
var _next := 0
var _last := {}          # id de rueda -> [posición, activo]
var dust := Color(0.46, 0.37, 0.25)      ## color del polvo de este sitio (lo pone el tramo de rally)
var _emit := {}          # coche -> [humo, polvo, agua]


func _ready() -> void:
	marks = MultiMesh.new()
	marks.transform_format = MultiMesh.TRANSFORM_3D
	marks.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.75
	m.render_priority = 1
	q.material = m
	marks.mesh = q
	marks.instance_count = MAX_MARKS
	marks.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = marks
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 600, 8000))
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)


func add_car(c: Car) -> void:
	cars.append(c)
	var set_ := []
	for k in 3: set_.append([_puffs(k, c.is_player), _puffs(k, c.is_player)])
	for pr in set_:
		for p in pr: add_child(p)
	_emit[c] = set_


func remove_car(c: Car) -> void:
	cars.erase(c)
	for pr in _emit.get(c, []): for p in pr: p.queue_free()
	_emit.erase(c)
	for i in 4: _last.erase(c.get_instance_id() * 4 + i)


func _puffs(kind: int, player: bool) -> GPUParticles3D:
	return puffs(kind, [Color(0.86, 0.87, 0.89), dust, Color(0.80, 0.84, 0.88)][kind], [0.50, 0.42, 0.16][kind], (104 if player else 44) if kind == 0 and not Settings.is_mobile() else 70 if player else 34)


static func puffs(kind: int, col: Color, al: float, n: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.16
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 60.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = [1.6, 2.6, 2.4][kind]
	pm.gravity = Vector3(0.3, [0.7, -1.2, -0.6][kind], 0.1)
	pm.scale_min = [0.7, 0.5, 0.6][kind]
	pm.scale_max = [1.3, 1.1, 1.2][kind]
	pm.angle_max = 360.0
	pm.angular_velocity_max = 40.0
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	var c := Curve.new()
	c.add_point(Vector2(0, 0.30 if kind == 0 else 0.22))
	if kind == 0: c.add_point(Vector2(0.3, 0.72))      # la goma quemada se hincha enseguida
	c.add_point(Vector2(1, 1))
	var ct := CurveTexture.new()
	ct.curve = c
	pm.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, Color(col, 0.0))
	g.add_point(0.08, Color(col, al))
	if kind == 0: g.add_point(0.5, Color(col, al * 0.7))
	g.set_color(g.get_point_count() - 1, Color(col, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * [3.6, 2.2, 2.6][kind]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = load("res://assets/tex/smoke.png")
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.backlight_enabled = true
	m.backlight = Color(0.5, 0.5, 0.5)
	if not Settings.is_mobile():
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 0.7
	q.material = m
	p.draw_pass_1 = q
	p.lifetime = [1.7, 1.3, 0.8][kind]
	p.amount = maxi(8, int(n * float(Settings.gfx("particles"))))
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 25, 80))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.fixed_fps = 0
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return p


## Deja de echar humo, polvo y agua
func quiet() -> void:
	for c in _emit: for pr in _emit[c]: for p: GPUParticles3D in pr: p.emitting = false


## Marcas que deja un coche en el suelo tal como están ahora sus ruedas
func trace(c: Car) -> void:
	for i in 4:
		var w := c.wheels[i]
		var hard: bool = w.contact and w.surface in [Surfaces.ASPHALT, Surfaces.RUNOFF, Surfaces.CONCRETE]
		var strength := clampf((w.slip - 1.02) * 0.55, 0.0, 1.0) * clampf(w.slide_v / 3.0, 0.0, 1.0) if hard else 0.0
		var soft: bool = w.contact and (w.surface in [Surfaces.GRASS, Surfaces.GRAVEL] or Surfaces.loose(w.surface)) and absf(c.speed) > 2.0
		if soft: strength = 0.55 if not Surfaces.loose(w.surface) else clampf(0.22 + w.slip * 0.30, 0.0, 0.8)
		elif hard and c.snow_road > 0.3:      # calzada nevada: rodada en la nieve, no goma
			soft = true
			strength = clampf(0.10 + w.slip * 0.30, 0.0, 0.8) * c.snow_road
		if not soft: strength *= 1.0 - 0.75 * c.wetness if hard else 1.0
		_mark(c.get_instance_id() * 4 + i, w, strength, soft, soft and c.snow_road > 0.3)


func _physics_process(_dt: float) -> void:
	for c: Car in cars:
		if not is_instance_valid(c): continue
		var em: Array = _emit[c]
		var v := absf(c.speed)
		for i in 4:
			var w := c.wheels[i]
			var hard: bool = w.contact and w.surface in [Surfaces.ASPHALT, Surfaces.RUNOFF, Surfaces.CONCRETE]
			if i >= 2:
				var k := i - 2
				var sm := clampf((w.slide_v - 3.2) / 9.0, 0.0, 1.0) * float(w.slip > 1.35) * (1.0 - c.wetness)
				_drive(em[0][k], hard and sm > 0.03 and c.snow_road < 0.3, sm, w.point, c.linear_velocity * 0.25)
				var ds := clampf(v / 18.0, 0.0, 1.0) * (1.0 - 0.8 * c.wetness)
				var road := w.contact and (Surfaces.loose(w.surface) or (hard and c.snow_road > 0.3))
				if road: ds = clampf(v / 24.0 + maxf(0.0, w.slip - 0.8) * 0.25, 0.0, 1.0) * (1.0 - 0.85 * c.wetness if w.surface == Surfaces.DIRT else 0.75)
				_drive(em[1][k], (road and ds > 0.06) or (w.contact and w.surface in [Surfaces.GRASS, Surfaces.GRAVEL] and v > 3.0), ds * (0.45 if w.surface == Surfaces.GRASS else 1.0), w.point, c.linear_velocity * 0.3)
				var wa := clampf((v - 8.0) / 35.0, 0.0, 1.0) * clampf(c.wetness * 1.4 - 0.2, 0.0, 1.0)
				_drive(em[2][k], w.contact and wa > 0.04, wa, w.point, c.linear_velocity * 0.55)
		trace(c)


func _drive(p: GPUParticles3D, on: bool, amt: float, pos: Vector3, vel: Vector3) -> void:
	p.emitting = on
	if not on: return
	p.amount_ratio = clampf(amt, 0.05, 1.0)
	p.global_position = pos + Vector3(0, 0.12, 0)
	var pm: ParticleProcessMaterial = p.process_material
	var d := vel + Vector3(0, 0.8, 0)
	pm.direction = d.normalized()
	pm.initial_velocity_max = d.length() + 0.8
	pm.initial_velocity_min = d.length() * 0.6


func _mark(key: int, w: WheelState, s: float, soft: bool, snowy := false) -> void:
	if s < 0.04:
		_last.erase(key)
		return
	var p := w.point + w.normal * 0.012
	if not _last.has(key):
		_last[key] = p
		return
	var a: Vector3 = _last[key]
	var d := p - a
	var L := d.length()
	if L < 0.22: return
	_last[key] = p
	if L > 4.0: return
	var z := d / L
	var x := z.cross(w.normal).normalized()
	marks.set_instance_transform(_next, Transform3D(Basis(x * 0.24, w.normal, -z * (L * 1.04)), (a + p) * 0.5))
	var col := Color(dust * 0.42, 0.5 * s) if soft and (snowy or Surfaces.loose(w.surface)) else Color(0.10, 0.075, 0.045, 0.5 * s) if soft else Color(0.012, 0.012, 0.013, 0.72 * s)
	marks.set_instance_color(_next, col)
	_next = (_next + 1) % MAX_MARKS
	marks.visible_instance_count = maxi(marks.visible_instance_count, _next)


func clear() -> void:
	marks.visible_instance_count = 0
	_next = 0
	_last.clear()
