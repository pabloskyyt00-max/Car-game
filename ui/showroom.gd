class_name Showroom
extends Node3D
## Expositor 3D del menú: el coche real, con su suspensión y sus materiales, que se gira arrastrando.
var car: VehicleBody
var visual: CarVisual
var cam: Camera3D
var yaw := 0.62
var pitch := 0.13
var dist := 7.2
var shift := 0.30          ## desplaza el coche en pantalla para dejar sitio al menú
var back := 1.0            ## aleja la cámara cuando el menú ocupa mucho
var _yaw_v := 0.0
var _shift := 0.30
var _back := 1.0
var _idle := 0.0
var _drag := false
var shown := ""
var pose := []               ## [giro, altura] fijos: el editor de vinilos mira cada lado de frente
var lift := 0.0            ## sube el coche en pantalla para dejar sitio a la ficha de abajo
var _lift := 0.0


func _ready() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/studio.gdshader")
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if Lite.on() else Sky.RADIANCE_SIZE_512
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.7
	env.glow_enabled = not Lite.on()
	env.glow_intensity = 0.22
	env.ssr_enabled = bool(Settings.gfx("ssr"))
	env.ssao_enabled = bool(Settings.gfx("ssao"))
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": env.ssr_enabled = false
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH      # el suelo se funde con el fondo: sin línea de horizonte
	env.fog_light_color = Color(0.030, 0.034, 0.042).linear_to_srgb()
	env.fog_density = 1.0
	env.fog_depth_begin = 6.0
	env.fog_depth_end = 24.0
	env.fog_depth_curve = 0.8
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for l in [[Vector3(-58, 30, 0), 1.6, Color(1, 0.96, 0.9)], [Vector3(-35, 200, 0), 0.7, Color(0.7, 0.82, 1.0)]]:
		var s := DirectionalLight3D.new()
		s.rotation_degrees = l[0]
		s.light_energy = l[1]
		s.light_color = l[2]
		s.light_angular_distance = 4.0
		s.shadow_enabled = l[1] > 1.0 and not Lite.on()
		s.directional_shadow_max_distance = 22.0
		add_child(s)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	fl.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.045, 0.048, 0.054)
	m.roughness = 0.38
	m.metallic_specular = 0.35
	pm.material = m
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		env.fog_enabled = false
		var fm := ShaderMaterial.new()
		fm.shader = load("res://shaders/studio_floor.gdshader")
		pm.material = fm
	add_child(fl)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	sb.add_child(cs)
	add_child(sb)
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	Packs.arrived.connect(_on_pack)
	show_current()


## El coche en uso o, si aún no hay ninguno, el Seren GT del cartel
func show_current() -> void:
	var c := Career.current()
	show_car(c.get("id", "tarvos_seren_gt"), Look.of_car(c))


var _stance := 0


var stand: Node3D            ## motor suelto en su soporte
var person: MultiMeshInstance3D      ## tu personaje, cuando se viste
var _ph := 0.0
var _eng := ""
var _look_at := Vector3.ZERO      ## centro del motor cuando el capó está levantado
var _near := 0.0             ## 0: el coche entero; 1: encima del motor
var _lamp: OmniLight3D
func show_car(id: String, look: Variant) -> void:
	_put_away()
	var stance := int(Look.of(look).rally.get("susp", 0))
	if car and shown == id and stance == _stance:
		visual.set_look(Look.of(look))
		return
	shown = id
	_stance = stance
	if car: car.queue_free()
	car = VehicleBody.new()
	var sp := VehicleSpec.load_id(id)
	if stance > 0: RallyKit.apply(sp, {"susp": stance})      # la altura con la que queda
	car.setup(sp)
	add_child(car)
	visual = CarVisual.make(sp)
	car.add_child(visual)
	visual.setup(car, look, true)
	visual.set_lights(true)
	for l in visual.headlights: l.visible = false
	if visual.head_mat: visual.head_mat.emission_energy_multiplier = 3.0
	car.place(Transform3D(Basis(), Vector3(0, 0.02, 0)), 0.0)
	car.frozen_controls = true
	visual.showroom = true
	visual._brake_glow.visible = false
	Packs.ask(Packs.car(id))


## Guarda el motor y baja el capó antes de enseñar otra cosa
func _put_away() -> void:
	if stand:
		stand.queue_free()
		stand = null
		_eng = ""
	if person:
		person.queue_free()
		person = null
	if car == null: return
	car.visible = true
	if _lamp: _lamp.visible = false
	var k := HoodKit.on(visual)
	if k: k.drop()


## Tu personaje, en el sitio del coche
func show_person(a: Dictionary) -> void:
	if person:
		Avatar.dress(person, a)
		return
	_put_away()
	car.visible = false
	person = Avatar.figure(a)
	add_child(person)
	for q in [[Vector3(-1.5, 2.3, -2.3), 3.0, Color(1.0, 0.95, 0.88)], [Vector3(1.9, 1.5, -1.6), 1.1, Color(0.75, 0.85, 1.0)]]:
		var l := OmniLight3D.new()
		l.omni_range = 6.0
		l.light_energy = q[1]
		l.light_color = q[2]
		l.shadow_enabled = false
		l.position = q[0]
		person.add_child(l)
	yaw = 0.35
	pitch = 0.06
	_yaw_v = 0.0
	_idle = -30.0


## Levanta el capó del coche expuesto con el motor de esa ficha dentro
func show_hood(sp: VehicleSpec) -> void:
	if car == null or shown != sp.id or HoodKit.raise(visual, sp, true) == null: return
	var front := HoodKit.zone_of(sp) == 3
	var pn := ZoneMap.panels(sp.id)
	_look_at = Vector3(0, float(pn.get("hy", 0.75)) if front else float(pn.b.y), HoodKit.engine_at(sp, pn))
	if _lamp == null:      # la lámpara del mecánico
		_lamp = OmniLight3D.new()
		_lamp.omni_range = 1.9
		_lamp.light_energy = 1.5
		_lamp.light_color = Color(1.0, 0.95, 0.88)
		_lamp.shadow_enabled = false
		add_child(_lamp)
	_lamp.visible = true
	_lamp.position = _look_at + Vector3(0.25, 0.62, -0.35 if front else 0.35)
	yaw = 0.50 if front else PI - 0.50
	pitch = 0.60
	_yaw_v = 0.0
	_idle = -20.0      # que dé tiempo a mirarlo antes de girar


## Un motor de los que se venden sueltos, armado y en su soporte. El tamaño es el de su ficha.
func show_engine(e: String) -> void:
	if _eng == e: return
	_put_away()
	car.visible = false
	_eng = e
	var d := Engines.of(e)
	var asp := String(d.asp)
	stand = Node3D.new()
	add_child(stand)
	var box := AABB()
	var g := Node3D.new()
	stand.add_child(g)
	for k in CarParts.pieces(d.kind, 2 if asp.begins_with("Biturbo") else (1 if "Turbo" in asp else 0), asp.begins_with("Carburador")):
		if CarParts.split(k)[0] == "caja": continue
		var q := ShopProps.piece("motor_" + String(d.kind), k)
		g.add_child(q)
		if q.mesh: box = q.transform * q.mesh.get_aabb() if box.size == Vector3.ZERO else box.merge(q.transform * q.mesh.get_aabb())
	var s := float(d.size[2]) / box.size.y
	g.scale = Vector3.ONE * s
	g.position = Vector3(-box.get_center().x * s, 0.34 - box.position.y * s, -box.get_center().z * s)
	var steel := ShopProps.mat("SBlue")
	var hold := 0.34 + box.size.y * s * 0.36
	var wx := box.size.x * s * 0.5 + 0.05
	var beams := [[Vector3(wx * 2.0 + 0.10, 0.045, 0.06), Vector3(0, 0.06, 0.30)], [Vector3(wx * 2.0 + 0.10, 0.045, 0.06), Vector3(0, 0.06, -0.30)]]
	for x: float in [-wx, wx]:
		beams.append([Vector3(0.05, 0.045, 0.74), Vector3(x, 0.105, 0)])
		beams.append([Vector3(0.045, hold - 0.12, 0.045), Vector3(x, 0.06 + hold * 0.5, 0)])
		beams.append([Vector3(wx * 0.62, 0.04, 0.04), Vector3(x * 0.69, hold, 0)])
	for q in beams:
		var b := BoxMesh.new()
		b.size = q[0]
		b.material = steel
		var i := MeshInstance3D.new()
		i.mesh = b
		i.position = q[1]
		stand.add_child(i)


## Ha llegado el modelo completo del coche expuesto: sustituye a la versión ligera sin mover la cámara
func _on_pack(key: String) -> void:
	if car == null or key != Packs.car(shown) or not visual.solid_far: return
	var l := visual.look
	var id := shown
	shown = ""
	show_car(id, l)


## f: parte del ancho que tapa el menú (positiva a la izquierda, negativa a la derecha). Centra el coche en el resto.
## up: parte del alto que tapa la ficha inferior.
func frame(f: float, up := 0.0, far := 0.0) -> void:
	shift = f * 0.88
	lift = up * 0.5
	back = clampf(0.70 / maxf(1.0 - absf(f), 0.42), 1.0, 1.55) * (1.0 + up * 0.35)
	if far > 0.0: back = far


func rotate_by(rel: Vector2) -> void:
	_yaw_v = -rel.x * 0.26
	yaw -= rel.x * 0.0052
	pitch = clampf(pitch + rel.y * 0.003, 0.02, maxf(0.85, pitch))
	_idle = 0.0


func zoom(k: float) -> void:
	dist = clampf(dist * k, 4.6, 10.0)


func _process(dt: float) -> void:
	_idle += dt
	_yaw_v = lerpf(_yaw_v, 0.10 if _idle > 5.0 else 0.0, 1.0 - exp(-dt * 2.5))
	if pose.size() == 2:
		_idle = 0.0
		_yaw_v = 0.0
		yaw = lerp_angle(yaw, pose[0], 1.0 - exp(-dt * 7.0))
		pitch = lerpf(pitch, pose[1], 1.0 - exp(-dt * 7.0))
	elif pitch > 0.85: pitch = lerpf(pitch, 0.80, 1.0 - exp(-dt * 5.0))
	if _idle > 0.05: yaw += _yaw_v * dt
	_shift = lerpf(_shift, shift, 1.0 - exp(-dt * 7.0))
	_back = lerpf(_back, back, 1.0 - exp(-dt * 7.0))
	_near = lerpf(_near, 1.0 if _lamp and _lamp.visible and stand == null else 0.0, 1.0 - exp(-dt * 4.0))
	if person:
		_ph = fposmod(_ph + dt * 1.4, TAU)
		Avatar.pose(person, _ph, 0.0, 0)
	var away := dist * (0.30 if stand else 0.52 if person else lerpf(1.0, 0.56, _near) * (0.60 if car.spec.bike else 1.0)) * _back      # una moto es la mitad de grande
	var o := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * away
	var t := Vector3(0, 0.60, 0) if stand else Vector3(0, 0.90, 0) if person else Vector3(0, car.spec.dimensions.y * 0.48, (float(car.spec.vis.z_front) + float(car.spec.vis.z_rear)) * 0.5)
	if stand == null and person == null: t = t.lerp(_look_at, _near * 0.85)
	cam.position = t + o
	cam.look_at(t, Vector3.UP)
	cam.h_offset = -_shift * away * 0.62
	_lift = lerpf(_lift, lift, 1.0 - exp(-dt * 7.0))
	cam.v_offset = -_lift * away * 0.62
