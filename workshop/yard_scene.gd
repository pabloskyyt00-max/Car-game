class_name YardScene
extends Node3D
## El desguace: pilas de coches prensados, el pórtico del imán, la prensa… y en medio, el coche que se está mirando, tal como está.
var car: VehicleBody
var visual: CarVisual
var wreck: WreckVisual
var lot := {}
var cam: Camera3D
var yaw := 0.72
var pitch := 0.16
var dist := 7.4
var shift := 0.0
var up := 0.0
var _y := 0.72
var _p := 0.16
var _d := 9.0
var _shift := 0.0
var _up := 0.0
var _idle := 0.0
var _shot: AudioStreamPlayer
var _smoke: CPUParticles3D
var _shake := 0.0
var _magnet: Node3D
var _row: Node3D


func _ready() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.47, 0.68)
	sm.sky_horizon_color = Color(0.86, 0.78, 0.68)
	sm.ground_bottom_color = Color(0.20, 0.17, 0.13)
	sm.ground_horizon_color = Color(0.72, 0.63, 0.52)
	sm.sun_angle_max = 6.0
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if Lite.on() else Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.05
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.45
	env.glow_enabled = not Lite.on()
	env.glow_intensity = 0.15
	env.ssao_enabled = bool(Settings.gfx("ssao"))
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.80, 0.72, 0.62)
	env.fog_depth_begin = 25.0
	env.fog_depth_end = 120.0
	env.fog_density = 0.7
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-33, 28, 0)
	sun.light_energy = 2.3
	sun.light_color = Color(1.0, 0.89, 0.74)
	sun.shadow_enabled = not Lite.on()
	sun.directional_shadow_max_distance = 45.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	_ground()
	_props()
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.far = 260.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	_shot = AudioStreamPlayer.new()
	add_child(_shot)
	_smoke = ShopScene.puff(50, 2.2, 0.30)
	add_child(_smoke)
	_row = Node3D.new()
	add_child(_row)
	Packs.arrived.connect(func(k: String) -> void: if car and k == Packs.car(lot.id) and visual.solid_far: show_lot(lot, true))


func _ground() -> void:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	var mt := ShaderMaterial.new()
	mt.shader = load("res://shaders/dirt.gdshader")
	mt.set_shader_parameter("noise", load("res://assets/tex/noise.png"))
	pm.material = mt
	m.mesh = pm
	add_child(m)


func _put(n: String, at: Vector3, deg := 0.0) -> Node3D:
	var q := ShopProps.piece("desguace", n)
	q.position = at
	q.rotation.y = deg_to_rad(deg)
	add_child(q)
	return q


func _props() -> void:
	for i in 13: _put("valla", Vector3(-24 + 4 * i, 0, 19), 0)
	for i in 13: _put("valla", Vector3(-24 + 4 * i, 0, -24), 180)
	for i in 11: for x in [-26.0, 26.0]: _put("valla", Vector3(x, 0, 17 - 4 * i), 90)
	_put("oficina", Vector3(-15.5, 0, 9.5), 150)
	_put("cartel", Vector3(-9.5, 4.6, 17.8), 0)
	add_child(ShopScene.sign_text("DESGUACE ALDAMAR", Vector3(-9.5, 4.6, 17.72), 0.0056, Color(0.05, 0.045, 0.04)))
	_put("portico", Vector3(4.5, 0, 13.0), 0)
	_put("iman_carro", Vector3(3.2, 0, 13.0))
	_magnet = _put("iman", Vector3(3.2, 3.4, 13.0))
	_put("prensa", Vector3(15.5, 0, 6.0), -55)
	for q in [[Vector3(-9, 0, -18), 40], [Vector3(6, 0, -19.5), 200], [Vector3(17, 0, -16), 100]]: _put("chatarra", q[0], q[1])
	_put("farol", Vector3(-7.5, 0, 9.0), 200)
	_put("farol", Vector3(13.0, 0, -9.0), 20)
	for q in [[Vector3(-12, 0, -5), 20], [Vector3(20, 0, -3), 70], [Vector3(-20, 0, -9), 130]]: _put("chatarra", q[0], q[1])
	for q in [[Vector3(-6.2, 0, 7.6), 0], [Vector3(-17, 0, 3), 60], [Vector3(11.5, 0, 11), 140]]: _put("pila_rued", q[0], q[1])
	# pilas de coches prensados: cada uno, de un modelo distinto del catálogo
	var ids := Array(VehicleSpec.list_ids()).filter(func(id: String) -> bool: return VehicleSpec.peek(id).scrappable())
	var g := RandomNumberGenerator.new()
	g.seed = Scrap.slot()
	var n := 0
	for q in [[Vector3(0.5, 0, 14.5), 88, 4], [Vector3(7.6, 0, 14.2), 92, 3], [Vector3(-3.8, 0, 13.2), 60, 2], [Vector3(19.5, 0, 12.5), 20, 4], [Vector3(-21, 0, 14), 100, 3], [Vector3(-20.5, 0, -2.5), 5, 2], [Vector3(-2, 0, -20), 86, 3]]:
		var y := 0.0
		for i in q[2] if not Lite.on() else mini(2, q[2]):
			var h := _junk(ids[(n * 17 + g.randi() % 7) % ids.size()], q[0] + Vector3(g.randf_range(-0.2, 0.2), y - 0.12, g.randf_range(-0.2, 0.2)), float(q[1]) + g.randf_range(-6, 6), g.randf_range(0.42, 0.55), g, self)
			y += h
			n += 1


## Coche de adorno, prensado (sq > 0) o entero. Devuelve lo que ocupa de alto.
func _junk(id: String, at: Vector3, deg: float, sq: float, g: RandomNumberGenerator, to: Node3D) -> float:
	var sp := VehicleSpec.load_id(id)
	var c := CarLite.new()
	c.position = at
	c.rotation.y = deg_to_rad(deg)
	to.add_child(c)
	var wh := []
	if sq <= 0.0: for x: float in [-1.0, 1.0]: for z: float in [sp.front_z, sp.rear_z]: wh.append(Vector3(x * sp.track_half, sp.wheel_radius, z))
	c.setup(sp, Look.of(0), wh)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/junk_lite.gdshader")
	m.set_shader_parameter("noise", load("res://assets/tex/noise.png"))
	m.set_shader_parameter("color", CarVisual.PAINTS[g.randi() % CarVisual.PAINTS.size()][1])
	m.set_shader_parameter("squash", sq)
	m.set_shader_parameter("rust", g.randf_range(0.25, 0.75))
	m.set_shader_parameter("dust", g.randf_range(0.35, 0.8))
	m.set_shader_parameter("sd", g.randf())
	m.set_shader_parameter("high", sp.dimensions.y)
	c.body_mesh.material_override = m
	for w in c.wheels: w.material_override = m
	c.single = false
	c.set_range(0.0, 0.0)
	return sp.dimensions.y * (1.0 - sq) * 0.93


## Los demás lotes de la tanda, aparcados detrás
func show_row(lots: Array, cur: Dictionary) -> void:
	for c in _row.get_children(): c.queue_free()
	if Lite.on(): return
	var spots := [Vector3(-7.4, 0, 1.2), Vector3(7.6, 0, 2.4), Vector3(-7.2, 0, -5.4), Vector3(8.2, 0, -4.2), Vector3(4.3, 0, 7.2), Vector3(-1.4, 0, 7.8), Vector3(12.6, 0, 0.6), Vector3(-12.6, 0, 3.4)]
	var n := 0
	for l in lots:
		if l == null or l == cur: continue
		var g := RandomNumberGenerator.new()
		g.seed = int(l.seed)
		_junk(l.id, spots[n], g.randf_range(-24, 24) + (90 if n in [4, 5] else 0), 0.0, g, _row)
		n += 1


func show_lot(l: Dictionary, force := false) -> void:
	if car and lot.get("seed", 0) == l.seed and not force:
		lot = l
		wreck.p = l
		return
	lot = l
	if car: car.queue_free()
	var sp := VehicleSpec.load_id(l.id)
	car = VehicleBody.new()
	car.setup(sp)
	car.freeze = true
	add_child(car)
	visual = CarVisual.new()
	car.add_child(visual)
	visual.setup(car, Look.of(int(l.old_paint)), true)
	visual.set_lights(false)
	for q in visual.headlights: q.visible = false
	visual._brake_glow.visible = false
	visual.showroom = true
	car.place(Transform3D(Basis(), Vector3.ZERO), 0.0)
	car.set_physics_process(false)
	wreck = WreckVisual.new()
	car.add_child(wreck)
	wreck.setup(visual, l)
	Packs.ask(Packs.car(l.id))


func sound(n: String) -> void:
	_shot.stream = load("res://assets/audio/t_%s.wav" % n)
	_shot.play()


func crank(r: Dictionary) -> void:
	sound(r.snd)
	_shake = 2.4 if r.ok else (0.9 if r.crank else 0.0)
	if r.ok and not car.spec.is_electric(): ShopScene.exhaust(_smoke, r, car.global_position + Vector3(0.4, 0.28, float(wreck.pan.bz[1])))


func frame(f: float, u := 0.0, _far := 0.0) -> void:
	shift = f
	up = u


func input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= ev.relative.x * 0.0052
		pitch = clampf(pitch + ev.relative.y * 0.003, 0.03, 0.85)
		_idle = 0.0
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP: dist *= 0.94
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: dist *= 1.06
	elif ev is InputEventMagnifyGesture: dist /= ev.factor
	dist = clampf(dist, 4.4, 12.0)


func snap() -> void:
	_y = yaw
	_p = pitch
	_d = dist
	_shift = shift
	_up = up


func _process(dt: float) -> void:
	_idle += dt
	if _idle > 6.0: yaw += 0.06 * dt
	_magnet.position.y = 3.4 + 0.10 * sin(Time.get_ticks_msec() * 0.0006)
	_magnet.rotation.y += dt * 0.05
	var k := 1.0 - exp(-7.0 * dt)
	_y = lerpf(_y, yaw, k)
	_p = lerpf(_p, pitch, k)
	_d = lerpf(_d, dist, k)
	_shift = lerpf(_shift, shift, k)
	_up = lerpf(_up, up, k)
	if car and _shake > 0.0:
		_shake -= dt
		car.position.y = sin(Time.get_ticks_msec() * 0.09) * 0.0018 if _shake > 0.0 else 0.0
	var t := Vector3(0, 0.62, 0)
	cam.position = t + Vector3(sin(_y) * cos(_p), sin(_p), -cos(_y) * cos(_p)) * _d
	cam.look_at(t, Vector3.UP)
	var span := tan(deg_to_rad(cam.fov * 0.5)) * _d
	cam.h_offset = -_shift * 0.5 * span * get_viewport().get_visible_rect().size.aspect() * 0.98
	cam.v_offset = -_up * 0.5 * span
