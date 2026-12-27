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


func show_car(id: String, look: Variant) -> void:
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
	visual = CarVisual.new()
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
	pitch = clampf(pitch + rel.y * 0.003, 0.02, 0.85)
	_idle = 0.0


func zoom(k: float) -> void:
	dist = clampf(dist * k, 4.6, 10.0)


func _process(dt: float) -> void:
	_idle += dt
	_yaw_v = lerpf(_yaw_v, 0.10 if _idle > 5.0 else 0.0, 1.0 - exp(-dt * 2.5))
	if _idle > 0.05: yaw += _yaw_v * dt
	_shift = lerpf(_shift, shift, 1.0 - exp(-dt * 7.0))
	_back = lerpf(_back, back, 1.0 - exp(-dt * 7.0))
	var o := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * dist * _back
	var t := Vector3(0, car.spec.dimensions.y * 0.48, (float(car.spec.vis.z_front) + float(car.spec.vis.z_rear)) * 0.5)
	cam.position = t + o
	cam.look_at(t, Vector3.UP)
	cam.h_offset = -_shift * dist * _back * 0.62
	_lift = lerpf(_lift, lift, 1.0 - exp(-dt * 7.0))
	cam.v_offset = -_lift * dist * _back * 0.62
