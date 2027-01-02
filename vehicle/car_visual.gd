class_name CarVisual
extends Node3D
## Aspecto del coche: materiales, ruedas con suspensión y giro, volante, pedales, luces, instrumentación y suciedad.

## nombre, color, color a contraluz, metalizado, rugosidad, copos
const PAINTS := [
	["Rojo Carmín metalizado", Color(0.52, 0.006, 0.010), Color(0.10, 0.0, 0.006), 0.62, 0.30, 0.75],
	["Azul Abismo perlado", Color(0.010, 0.075, 0.36), Color(0.05, 0.004, 0.13), 0.70, 0.30, 0.85],
	["Plata Mercurio", Color(0.60, 0.62, 0.64), Color(0.22, 0.24, 0.27), 0.88, 0.32, 0.9],
	["Amarillo Doral", Color(0.82, 0.60, 0.012), Color(0.62, 0.38, 0.0), 0.0, 0.40, 0.0],
	["Verde Valdoria metalizado", Color(0.008, 0.13, 0.062), Color(0.001, 0.022, 0.022), 0.68, 0.30, 0.8],
	["Blanco Calima", Color(0.80, 0.79, 0.76), Color(0.60, 0.59, 0.58), 0.0, 0.42, 0.0],
	["Naranja Forja metalizado", Color(0.76, 0.22, 0.008), Color(0.34, 0.055, 0.0), 0.58, 0.30, 0.8],
	["Negro Obsidiana", Color(0.010, 0.010, 0.012), Color(0.004, 0.004, 0.006), 0.4, 0.28, 0.5],
	["Gris Grafito mate", Color(0.085, 0.09, 0.095), Color(0.05, 0.05, 0.055), 0.6, 0.62, 0.2],
	["Violeta Ocaso perlado", Color(0.15, 0.010, 0.23), Color(0.018, 0.02, 0.19), 0.72, 0.30, 0.85],
	["Crema Alborada", Color(0.70, 0.60, 0.42), Color(0.50, 0.40, 0.26), 0.0, 0.42, 0.0],
	["Verde Oliva clásico", Color(0.095, 0.115, 0.040), Color(0.040, 0.050, 0.016), 0.0, 0.42, 0.0],
	["Azul Cobalto", Color(0.012, 0.10, 0.50), Color(0.005, 0.030, 0.22), 0.20, 0.36, 0.3],
	["Bronce Otoño metalizado", Color(0.26, 0.125, 0.045), Color(0.085, 0.030, 0.010), 0.75, 0.32, 0.9],
	["Turquesa Laguna", Color(0.018, 0.29, 0.29), Color(0.006, 0.10, 0.13), 0.35, 0.34, 0.5],
	["Rojo Señal", Color(0.62, 0.012, 0.008), Color(0.34, 0.004, 0.004), 0.0, 0.42, 0.0],
	["Azul Celeste", Color(0.24, 0.43, 0.56), Color(0.14, 0.28, 0.40), 0.0, 0.42, 0.0],
	["Gris Paloma", Color(0.35, 0.37, 0.37), Color(0.22, 0.24, 0.25), 0.0, 0.42, 0.0],
	["Burdeos metalizado", Color(0.17, 0.007, 0.022), Color(0.05, 0.001, 0.012), 0.64, 0.30, 0.8],
	["Verde Menta", Color(0.34, 0.56, 0.43), Color(0.21, 0.38, 0.29), 0.0, 0.42, 0.0],
	["Gris Tormenta metalizado", Color(0.10, 0.135, 0.175), Color(0.025, 0.035, 0.055), 0.80, 0.31, 0.9],
	["Mostaza", Color(0.58, 0.34, 0.018), Color(0.38, 0.20, 0.006), 0.0, 0.42, 0.0],
	["Champán metalizado", Color(0.50, 0.42, 0.30), Color(0.20, 0.15, 0.09), 0.84, 0.32, 0.9],
	["Fucsia perlado", Color(0.52, 0.012, 0.17), Color(0.20, 0.01, 0.16), 0.55, 0.30, 0.8],
]
const A := "res://assets/car/"

var body: VehicleBody
var paint_mat: ShaderMaterial
var glass_mat: ShaderMaterial
var brake_mat: StandardMaterial3D
var head_mat: StandardMaterial3D
var tyre_mats: Array[ShaderMaterial] = []
var disc_mats: Array[StandardMaterial3D] = []
var hubs: Array[Node3D] = []
var spins: Array[Node3D] = []
var steering: Node3D
var pedal_t: Node3D
var pedal_b: Node3D
var headlights: Array[SpotLight3D] = []
var rparts: Node3D         ## piezas de rally
var pod_mat: StandardMaterial3D
var pod_light: SpotLight3D
var lights_on := false
var dirt := 0.0
var dash: CarDash
var wipers: Node3D
var contact: MeshInstance3D
var cabin_light: OmniLight3D
var cabin_gain := 1.0
var _sb := Basis()
var _pt := Basis()
var _pb := Basis()
var _brake_glow: OmniLight3D
var _is_player := false
var _column := Vector3(0, 0.3694, 0.9293)
var _gen := false          ## modelo del generador: oclusión en los vértices y texturas en metros
var showroom := false      ## en el expositor las luces de freno quedan en posición
var look := {}             ## aspecto completo (ver Look)
var far: CarLite           ## versión de dos mallas: de lejos, o siempre en los rivales del modo ligero
var lite := Lite.on()
var solid_far := false     ## este coche solo tiene la versión ligera
var rims: Array[MeshInstance3D] = []
var kit: Node3D
var _carbon: ShaderMaterial
var _mats := {}
var model: Node3D          ## la escena del coche completo
var crash: CrashVisual     ## golpes de la carrocería, si tiene
var _lamp_out := [0, 0, 0, 0]
var _rim0 := {}            ## llanta de serie: malla y materiales


static func make(sp: VehicleSpec) -> CarVisual: return BikeVisual.new() if sp.bike else CarVisual.new()


## Distancia a la que un rival pasa a la versión de dos mallas
static func far_dist() -> float:
	return [0.0, 16.0, 30.0, 60.0, 95.0][clampi(int(Settings.data.quality), 0, 4)]


func setup(car: VehicleBody, look_: Variant, player: bool) -> void:
	body = car
	_is_player = player
	look = Look.of(look_)
	var vis: Dictionary = car.spec.vis
	var full := Packs.has(Packs.car(car.spec.id))      # en el navegador puede no haber llegado todavía
	if not player or not full:
		far = CarLite.new()
		add_child(far)
		far.setup(car.spec, look, car.wheels.map(func(w: WheelState) -> Vector3: return Vector3(w.anchor.x, w.anchor.y + w.preload_comp, w.anchor.z)))
		solid_far = lite or not full
	if solid_far:
		_build_contact()
		_build_lights()
		_worn()
		return
	_gen = vis.gen
	_column = Vector3(vis.column[0], vis.column[1], vis.column[2])
	var sc: Node3D = (load(car.spec.scene_path) as PackedScene).instantiate()
	add_child(sc)
	model = sc
	var mats := _materials()
	_mats = mats
	for m in sc.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var src: Material = m.mesh.surface_get_material(i)
			var key := src.resource_name if src else ""
			if not mats.has(key):
				push_warning("Pieza sin material: " + key)
				continue
			m.set_surface_override_material(i, mats[key])
			if _gen and String(m.name) == "SteeringWheel" and key in ["Interior 1", "Interior 2"]:      # cuero liso: el grano del salpicadero es demasiado grueso aquí
				var lm: StandardMaterial3D = mats[key].duplicate()
				lm.uv1_scale = Vector3(260, 260, 1)
				lm.normal_scale = 0.22
				lm.roughness = 0.55
				m.set_surface_override_material(i, lm)
		m.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		if not player and String(m.name) in ["Interior", "SteeringWheel", "PedalAccel", "PedalBrake"]:
			m.visibility_range_end = 45.0
	steering = sc.find_child("SteeringWheel", true, false)
	pedal_t = sc.find_child("PedalAccel", true, false)
	pedal_b = sc.find_child("PedalBrake", true, false)
	_sb = steering.basis
	_pt = pedal_t.basis
	_pb = pedal_b.basis
	_build_wheels(sc)
	_build_contact()
	_build_lights()
	wipers = sc.find_child("Wipers", true, false)
	set_look(look, true)
	if far: _split_ranges(sc)
	if player:
		# Luz de relleno del habitáculo: la claridad del cielo que rebota dentro y que el cielo ambiental no alcanza a dar.
		cabin_light = OmniLight3D.new()
		cabin_light.position = car.spec.cam_cockpit * Vector3(0.6, 1, 1) + Vector3(0, -0.04, -0.31)
		cabin_light.omni_range = 1.5
		cabin_light.omni_attenuation = 0.8
		cabin_light.light_specular = 0.1
		if lite:      # con la luz calculada en los vértices, una lámpara tan cerca dejaba manchas blancas en la consola
			cabin_light.position += Vector3(0, 0.10, 0.25)
			cabin_light.omni_range = 4.0
			cabin_light.omni_attenuation = 0.25
			cabin_light.light_specular = 0.0
			cabin_gain = 0.6
		cabin_light.light_cull_mask = 2
		cabin_light.visible = false
		add_child(cabin_light)
		for m: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
			m.layers |= 2
			if lite and m.name == &"Body": m.lod_bias = 0.22      # rejillas y marcos con la mitad de triángulos: a la resolución de la Baja no se distinguen
			# Sin sombras el sol atravesaría el techo: en el modo ligero el interior solo recibe la luz del habitáculo.
			if lite and String(m.name) in ["Interior", "SteeringWheel", "PedalAccel", "PedalBrake"] and car.spec.body_roof(): m.layers = 2
		dash = CarDash.new()
		add_child(dash)
		dash.setup(self)
	_worn()


## Los golpes con los que sale del garaje
func _worn() -> void:
	if look.hits.size() > 0 and CrashVisual.on(): CrashVisual.of(self).restore(look.hits)


## Faros y pilotos rotos: [delantero izq., dcho., trasero izq., dcho.]
func dim(l: Array) -> void:
	_lamp_out = l
	set_lights(lights_on)


## De cerca se ve el modelo completo y de lejos el de dos mallas
func _split_ranges(sc: Node3D) -> void:
	var d := far_dist()
	far.set_range(d)
	for r in [sc, kit] + hubs:
		if r == null: continue
		for m: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
			m.visibility_range_end = minf(d, m.visibility_range_end) if m.visibility_range_end > 0.0 else d


func _build_contact() -> void:
	var car := body
	contact = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(car.spec.dimensions.x + 0.47, car.spec.dimensions.z + 0.61)
	q.orientation = PlaneMesh.FACE_Y
	q.material = ShaderMaterial.new()
	(q.material as ShaderMaterial).shader = load("res://shaders/contact.gdshader")
	contact.mesh = q
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact)


## Cambia el aspecto en vivo. Solo rehace las piezas que de verdad cambian.
func set_look(l: Dictionary, first := false) -> void:
	var old := look
	look = l
	var sp := body.spec
	var kit0 := kit
	if far: far.set_look(sp, l)
	if solid_far: return
	Look.apply(paint_mat, l, sp)
	glass_mat.set_shader_parameter("tintv", [0.0, 0.45, 0.75, 1.0][l.tint])
	var stock := func(k: String, m: String, c: int) -> void:
		if not _mats.has(m): return
		if not _mats[m].has_meta("stock"): _mats[m].set_meta("stock", _mats[m].albedo_color)
		_mats[m].albedo_color = Look.COLORS[c][1] if c >= 0 else _mats[m].get_meta("stock")
	stock.call("caliper", "Brake", l.caliper)
	stock.call("accent", "Interior 3 Carmine", l.accent)
	if _mats.has("Livery"):      # las zonas que vienen de otro color de fábrica siguen al vinilo: si no, desentonan con él
		var lv: ShaderMaterial = _mats["Livery"]
		if not lv.has_meta("stock"): lv.set_meta("stock", lv.get_shader_parameter("color"))
		var c: Color = Look.COLORS[l.c2][1] if l.pattern > 0 else lv.get_meta("stock")
		lv.set_shader_parameter("color", c)
		lv.set_shader_parameter("color_edge", c * 0.75)
		lv.set_shader_parameter("box", paint_mat.get_shader_parameter("box"))
		VinylPress.dress(lv, l.art, sp)
	var hc: Color = Look.HEADS[l.head][1]
	head_mat.emission = Color(0.75, 0.86, 1.0) if l.head == 0 else hc
	for h in headlights: h.light_color = hc
	(contact.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("neon", Color(Look.COLORS[l.neon][1].linear_to_srgb(), 1.0) if l.neon >= 0 else Color(0, 0, 0, 0))
	if first or old.rim != l.rim or old.rimc != l.rimc: _fit_rims()
	if first or old.wing != l.wing or old.wingm != l.wingm or old.split != l.split or old.skirt != l.skirt or old.diff != l.diff:
		if kit: kit.queue_free()
		kit = null
		if l.wing + l.split + l.skirt + l.diff > 0:
			kit = AeroKit.build(sp, l, paint_mat, _carbon)
			add_child(kit)
	if (first and not l.rally.is_empty()) or (not first and old.rally != l.rally): _fit_rally()
	if first or old.plate != l.plate: _write_plate(l.plate)
	if not first and CrashVisual.on():
		if old.hits != l.hits: CrashVisual.of(self).restore(l.hits)
		elif crash and crash.hits.size() > 0 and (kit != kit0 or old.rally != l.rally): crash.refit()


## Coches que ya traen su jaula en el modelo
const CAGED := ["norrland_rask", "norrland_storm", "hoshiro_oni"]


func _fit_rally() -> void:
	if rparts: rparts.queue_free()
	if pod_light: pod_light.queue_free()
	rparts = null
	pod_light = null
	if look.rally.is_empty(): return
	if pod_mat == null: pod_mat = RallyParts.lens()
	rparts = RallyParts.build(body.spec, look.rally, paint_mat, pod_mat, body.spec.id in CAGED)
	add_child(rparts)
	for m: MeshInstance3D in rparts.find_children("*", "MeshInstance3D", true, false):
		m.layers |= 2 if _is_player else 0
		if not _is_player: m.visibility_range_end = 60.0
	var k := int(look.rally.get("pods", 0))
	if k > 0 and _is_player:
		pod_light = SpotLight3D.new()
		var at := Vector3.ZERO
		var L := RallyParts.lamps(body.spec, k)
		for q in L: at += (q[0] as Vector3) / L.size()
		pod_light.position = at + Vector3(0, 0, -0.10)
		pod_light.rotation.x = deg_to_rad(-1.6)
		pod_light.spot_range = [0.0, 165.0, 215.0, 260.0][k]
		pod_light.spot_angle = [0.0, 30.0, 34.0, 40.0][k]
		pod_light.spot_angle_attenuation = 1.3
		pod_light.spot_attenuation = 0.85
		pod_light.light_color = Color(1.0, 0.95, 0.84)
		pod_light.light_energy = [0.0, 26.0, 48.0, 72.0][k]
		pod_light.shadow_enabled = false
		add_child(pod_light)
	set_lights(lights_on)


static var _rim_lib: Node


## Al cerrar el juego: lo que nadie suelta hace que el motor se caiga mientras se apaga
static func close() -> void:
	if is_instance_valid(_rim_lib): _rim_lib.free()
	_rim_lib = null


func _fit_rims() -> void:
	if rims.is_empty(): return
	var mesh: Mesh = _rim0.mesh
	var k := Vector3.ONE
	if look.rim != "":
		if _rim_lib == null: _rim_lib = (load("res://assets/car/rims.glb") as PackedScene).instantiate()
		var src: MeshInstance3D = _rim_lib.find_child(look.rim, true, false)
		if src:
			var a: AABB = _rim0.mesh.get_aabb()
			mesh = src.mesh
			var b := mesh.get_aabb()
			k = Vector3(a.size.x / b.size.x, a.size.y / b.size.y, a.size.z / b.size.z)
	var tint: StandardMaterial3D = null
	if look.rimc >= 0:
		tint = _mat(Look.COLORS[look.rimc][1], 0.26, 0.55)
	for r in rims:
		r.mesh = mesh
		r.scale = k
		for i in mesh.get_surface_count():
			var mt: Material = _mats.get(mesh.surface_get_material(i).resource_name)
			if tint and mesh.surface_get_material(i).resource_name != "Hardware": mt = tint
			r.set_surface_override_material(i, mt)


## Matrícula personalizada: se dibuja una vez en una textura
func _write_plate(t: String) -> void:
	if not _mats.has("Plate"): return
	var m: StandardMaterial3D = _mats["Plate"]
	if t == "":
		m.albedo_texture = _t("Plate_C")
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 112)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.disable_3d = true
	var bg := ColorRect.new()
	bg.color = Color(0.93, 0.93, 0.92)
	bg.size = Vector2(512, 112)
	vp.add_child(bg)
	var eu := ColorRect.new()
	eu.color = Color(0.04, 0.14, 0.52)
	eu.size = Vector2(46, 112)
	vp.add_child(eu)
	var lb := Label.new()
	lb.text = t
	lb.position = Vector2(50, 0)
	lb.size = Vector2(456, 112)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.add_theme_font_override("font", load("res://assets/fonts/InterDisplay-Bold.otf"))
	lb.add_theme_font_size_override("font_size", 86 if t.length() <= 7 else 68)
	lb.add_theme_color_override("font_color", Color(0.02, 0.02, 0.03))
	vp.add_child(lb)
	add_child(vp)
	m.albedo_texture = vp.get_texture()


func _t(n: String) -> Texture2D:
	return load(A + n + ".png")


func _mat(col: Color, rough: float, metal := 0.0, nrm := "", scl := Vector2.ONE, depth := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if _gen:
		m.vertex_color_use_as_albedo = true
	else:
		_ao(m)
	m.uv1_scale = Vector3(70, 70, 1) if _gen and nrm in ["Hex_N", "Rib_N"] else Vector3(scl.x, scl.y, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if nrm != "":
		m.normal_enabled = true
		m.normal_texture = _t(nrm)
		m.normal_scale = depth
	return m


func _ao(m: StandardMaterial3D) -> void:
	m.vertex_color_use_as_albedo = false
	m.ao_enabled = true
	m.ao_texture = _t("Occlusion")
	m.ao_on_uv2 = true
	m.ao_light_affect = 0.35


func _materials() -> Dictionary:
	var d := {}
	paint_mat = ShaderMaterial.new()
	paint_mat.shader = Lite.shader("paint")
	if _is_player: paint_mat.set_meta("own", true)      # el duplicado de la librea también lo hereda
	for k in [["flakes", "res://assets/tex/flakes_n.png"], ["ao_tex", A + "Occlusion.png"], ["drops", "res://assets/tex/drops_n.png"], ["noise", "res://assets/tex/noise.png"]]:
		paint_mat.set_shader_parameter(k[0], load(k[1]))
	paint_mat.set_shader_parameter("ao_uv2", 0.0 if _gen else 1.0)
	d["Paint 1 Carmine"] = paint_mat
	# Piezas de carbono barnizado
	var carbon: ShaderMaterial = paint_mat.duplicate()
	carbon.set_shader_parameter("color", Color(0.022, 0.023, 0.025))
	carbon.set_shader_parameter("color_edge", Color(0.012, 0.012, 0.014))
	carbon.set_shader_parameter("metallic", 0.35)
	carbon.set_shader_parameter("roughness", 0.36)
	carbon.set_shader_parameter("clearcoat", 0.7)
	carbon.set_shader_parameter("flake", 0.25)
	d["Paint 2 Carmine"] = carbon
	_carbon = carbon
	glass_mat = ShaderMaterial.new()
	glass_mat.shader = Lite.shader("glass")
	glass_mat.set_shader_parameter("drops", load("res://assets/tex/drops_n.png"))
	d["Glass"] = glass_mat
	var mech := _mat(Color(0.10, 0.10, 0.105), 1.0, 1.0, "Mechanical_N")
	mech.roughness_texture = _t("Mechanical_ORM")
	mech.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mech.metallic_texture = _t("Mechanical_ORM")
	mech.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	d["Mechanical"] = mech
	var trim := _mat(Color(0.014, 0.014, 0.015), 0.62)
	trim.cull_mode = BaseMaterial3D.CULL_DISABLED
	d["Material_2"] = trim
	var well := _mat(Color(0.007, 0.007, 0.007), 1.0)      # interior de los pasos de rueda: mate del todo, que ahí dentro no llega el cielo
	well.metallic_specular = 0.0
	well.cull_mode = BaseMaterial3D.CULL_DISABLED
	d["Well"] = well
	d["Interior 1"] = _mat(Color(0.022, 0.022, 0.024), 0.62, 0.0, "Hex_N", Vector2(200, 400), 0.6)
	d["Interior 2"] = _mat(Color(0.020, 0.020, 0.022), 0.7, 0.0, "Rib_N", Vector2(100, 100), 0.8)
	var acc := _mat(Color(0.17, 0.018, 0.012), 0.66, 0.0, "Hex_N", Vector2(200, 400), 0.6)
	acc.cull_mode = BaseMaterial3D.CULL_DISABLED
	d["Interior 3 Carmine"] = acc
	d["Panel Sides"] = _mat(Color(0.020, 0.020, 0.022), 0.6, 0.0, "Hex_N", Vector2(200, 400), 0.5)
	d["Floormat"] = _mat(Color(0.012, 0.012, 0.012), 0.9, 0.0, "Hex_N", Vector2(4, 6))
	d["Hardware"] = _mat(Color(0.42, 0.42, 0.43), 0.35, 1.0)
	d["Mirror"] = _mat(Color(0.88, 0.89, 0.90), 0.01, 1.0)
	d["Dashboard"] = _mat(Color(0.004, 0.004, 0.004), 0.25)
	d["Brake"] = _mat(Color(0.52, 0.10, 0.012), 0.35, 0.1)
	var disc := _mat(Color(0.42, 0.41, 0.40), 0.42, 0.9, "Dot_N", Vector2(20, 10))
	disc.albedo_texture = _t("Dot_C")
	disc.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc.emission_enabled = true
	disc.emission = Color(1.0, 0.16, 0.02)
	disc.emission_energy_multiplier = 0.0
	_ao(disc)
	_ao(d["Brake"])
	d["Disc"] = disc
	d["Rim1"] = _mat(Color(0.030, 0.031, 0.034), 0.34, 0.85)
	d["Rim2"] = _mat(Color(0.62, 0.63, 0.65), 0.17, 1.0)
	if _gen:
		var cl: Dictionary = body.spec.vis.colors
		var tint := func(k: String, def: Color) -> Color: return Color(cl[k][0], cl[k][1], cl[k][2]) if cl.has(k) else def
		d["Interior 3 Carmine"].albedo_color = tint.call("accent", Color(0.17, 0.018, 0.012))
		d["Interior 4"] = _mat(Color(0.36, 0.34, 0.31), 0.85, 0.0, "Hex_N", Vector2.ONE, 0.3)
		d["Interior 1"].albedo_color = Color(0.030, 0.030, 0.032)
		d["Brake"].albedo_color = tint.call("caliper", Color(0.52, 0.10, 0.012))
		d["Rim1"].albedo_color = tint.call("rim", Color(0.030, 0.031, 0.034))
		if cl.get("glossrim", false): d["Rim1"].roughness = 0.24
		d["Rim2"].albedo_color = tint.call("rim2", Color(0.62, 0.63, 0.65))
		var wood := _mat(Color(0.115, 0.036, 0.010), 0.26)
		wood.clearcoat_enabled = true
		d["Wood"] = wood
		var lv: ShaderMaterial = paint_mat.duplicate()
		var lc: Color = tint.call("livery", Color(0.75, 0.74, 0.70))
		for k in [["color", lc], ["color_edge", lc * 0.75], ["metallic", 0.0], ["roughness", 0.42], ["flake", 0.0], ["clearcoat", 1.0]]: lv.set_shader_parameter(k[0], k[1])
		d["Livery"] = lv
		var lens := StandardMaterial3D.new()
		lens.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lens.albedo_color = Color(0.75, 0.80, 0.85, 0.10)
		lens.roughness = 0.03
		lens.metallic_specular = 0.7
		lens.cull_mode = BaseMaterial3D.CULL_DISABLED
		d["Lens"] = lens
		var red: StandardMaterial3D = lens.duplicate()
		red.albedo_color = Color(0.34, 0.004, 0.004, 0.62)
		d["LensRed"] = red
	for k in [["Tireside", Vector3.ONE, Vector3.ZERO, "Tireside_N", 0.0], ["Tiretread", Vector3(1, 4, 1), Vector3(0, 1.5, 0), "Tiretread_N", 1.0]]:
		var tm := ShaderMaterial.new()
		tm.shader = Lite.shader("tyre")
		tm.set_shader_parameter("nrm", _t(k[3]))
		tm.set_shader_parameter("ao_tex", _t("Occlusion"))
		tm.set_shader_parameter("uv_scale", k[1])
		tm.set_shader_parameter("uv_off", k[2])
		tm.set_shader_parameter("tread", k[4])
		d[k[0]] = tm
	var bezel := _mat(Color(0.006, 0.006, 0.007), 0.16)
	bezel.ao_enabled = false
	bezel.cull_mode = BaseMaterial3D.CULL_DISABLED
	d["Tail Bezel"] = bezel
	var plate := _mat(Color(0.86, 0.86, 0.86), 0.45)
	plate.ao_enabled = false
	plate.albedo_texture = _t("Plate_C")
	d["Plate"] = plate
	var ex := _mat(Color(0.34, 0.31, 0.29), 0.28, 1.0)
	ex.ao_enabled = false
	ex.cull_mode = BaseMaterial3D.CULL_DISABLED
	d["Exhaust"] = ex
	head_mat = _emissive(Color(0.75, 0.86, 1.0), Color(0.55, 0.57, 0.6))
	brake_mat = _emissive(Color(1.0, 0.02, 0.006), Color(0.16, 0.004, 0.004))
	d["Headlight"] = head_mat
	d["Brakelight"] = brake_mat
	d["Signallight"] = _emissive(Color(1.0, 0.35, 0.02), Color(0.35, 0.10, 0.01))
	if lite:
		for k in d:
			if d[k] is StandardMaterial3D: Lite.cheapen(d[k])
		if d.has("Mirror"):
			d["Mirror"] = ShaderMaterial.new()
			d["Mirror"].shader = load("res://shaders/lite/mirror.gdshader")
	return d


func _emissive(e: Color, base: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = base
	m.roughness = 0.12
	m.emission_enabled = true
	m.emission = e
	m.emission_energy_multiplier = 0.0
	return m


func _build_wheels(sc: Node3D) -> void:
	var parts := {}
	for n in ["Tyre", "Rim", "Disc", "Caliper"]: parts[n] = sc.find_child(n, true, false)
	var k := 1.0 if _gen else body.spec.wheel_radius / 0.384
	for i in 4:
		var w := body.wheels[i]
		var hub := Node3D.new()
		var spin := Node3D.new()
		var hold := Node3D.new()
		add_child(hub)
		hub.add_child(spin)
		spin.add_child(hold)
		var yaw := PI if w.side < 0.0 else 0.0      # la cara exterior de la llanta es +X
		hold.rotation.y = yaw
		hold.scale = Vector3.ONE * k
		for n in ["Tyre", "Rim", "Disc"]:
			var c: MeshInstance3D = parts[n].duplicate()
			c.transform = Transform3D.IDENTITY
			hold.add_child(c)
			if n == "Rim":
				rims.append(c)
				_rim0 = {"mesh": c.mesh}
			if n == "Tyre":
				for s in c.mesh.get_surface_count():
					var tm: ShaderMaterial = c.get_surface_override_material(s).duplicate()
					c.set_surface_override_material(s, tm)
					tyre_mats.append(tm)
			elif n == "Disc":
				var dm: StandardMaterial3D = c.get_surface_override_material(0).duplicate()
				c.set_surface_override_material(0, dm)
				disc_mats.append(dm)
		var cal: MeshInstance3D = parts["Caliper"].duplicate()
		var ch := Node3D.new()
		hub.add_child(ch)
		ch.rotation.y = yaw
		ch.scale = Vector3.ONE * k
		cal.transform = Transform3D.IDENTITY
		ch.add_child(cal)
		hub.position = Vector3(w.anchor.x, w.anchor.y + w.preload_comp, w.anchor.z)
		hubs.append(hub)
		spins.append(spin)
	for n in parts: parts[n].queue_free()


func _build_lights() -> void:
	for sx in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(float(body.spec.vis.lamp[0]) * sx, body.spec.vis.lamp[1], float(body.spec.vis.lamp[2]) - 0.06)
		l.rotation = Vector3(deg_to_rad(-7.0), deg_to_rad(-2.0 * sx), 0)
		l.spot_range = 130.0 if _is_player else 45.0
		l.spot_angle = 38.0
		l.spot_angle_attenuation = 0.55      # se apaga poco a poco hacia el borde: con más, deja un disco recortado en las laderas
		l.spot_attenuation = 1.05
		l.light_color = Color(0.88, 0.94, 1.0)
		l.light_energy = 0.0
		l.shadow_bias = 0.06
		l.shadow_normal_bias = 3.0
		l.visible = false
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 40.0
		add_child(l)
		headlights.append(l)
		if not _is_player and sx > 0.0: l.queue_free()
	if not _is_player: headlights.resize(1)
	_brake_glow = OmniLight3D.new()
	_brake_glow.position = Vector3(0, body.spec.vis.tail[1], float(body.spec.vis.z_rear) + 0.23)
	_brake_glow.omni_range = 4.0
	_brake_glow.light_color = Color(1, 0.05, 0.02)
	_brake_glow.light_energy = 0.0
	_brake_glow.distance_fade_enabled = true
	_brake_glow.distance_fade_begin = 40.0
	add_child(_brake_glow)


func set_inside(v: bool) -> void:
	if solid_far: return
	if wipers: wipers.visible = not v
	if cabin_light: cabin_light.visible = v
	glass_mat.set_shader_parameter("inside", 1.0 if v else 0.0)


## En WebGL cada objeto admite pocas luces: los rivales lejanos llevan el faro encendido pero no iluminan.
var beams := true


func set_beams(v: bool) -> void:
	if beams == v: return
	beams = v
	for i in headlights.size(): headlights[i].visible = lights_on and beams and not solid_far and not _broken(i)
	if pod_light: pod_light.visible = lights_on and beams


## Edición Ultra: los faros propios proyectan sombras de vallas, bolardos y coches
func set_beam_shadows(v: bool) -> void:
	for l in headlights:
		l.shadow_enabled = v
		l.shadow_caster_mask = 0xFFFFFFFF & ~(LiveMirror.OWN | 2) if v else 0xFFFFFFFF


## Los rivales llevan un solo foco: se apaga cuando no les queda ninguno
func _broken(i: int) -> bool: return _lamp_out[i] == 1 if headlights.size() > 1 else _lamp_out[0] + _lamp_out[1] == 2


func set_lights(v: bool) -> void:
	lights_on = v
	for i in headlights.size():
		var l := headlights[i]
		l.visible = v and beams and not solid_far and not _broken(i)
		l.light_energy = (34.0 if _is_player else 20.0) * (1.5 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0)      # WebGL: menos luces, algo más fuertes
	if head_mat: head_mat.emission_energy_multiplier = 9.0 if v else 0.6
	if pod_mat: pod_mat.emission_energy_multiplier = 11.0 if v else 0.25
	if pod_light: pod_light.visible = v and beams


func _physics_process(dt: float) -> void:
	if body == null: return
	var grit := 0.0
	if solid_far or (far and _far_now()):
		for i in 4:
			var w := body.wheels[i]
			far.pose_wheel(i, w.anchor.y + w.compression, -w.steer, -w.angle)
		if solid_far:
			var c := 0.0
			for w in body.wheels: c += w.anchor.y + w.compression
			contact.position = Vector3(0, c * 0.25 - body.spec.wheel_radius + 0.02, (body.spec.rear_z + body.spec.front_z) * 0.5)
		return
	for i in 4:
		var w := body.wheels[i]
		hubs[i].position.y = w.anchor.y + w.compression
		hubs[i].rotation = Vector3(0, -w.steer, signf(w.anchor.x) * w.damage * (0.15 + 0.035 * sin(w.angle)) if w.damage > 0.02 else 0.0)      # doblada, se cae hacia dentro y cabecea
		spins[i].rotation.x = -w.angle
		if w.contact and w.surface in [Surfaces.GRASS, Surfaces.GRAVEL, Surfaces.DIRT]: grit += absf(body.speed) * (0.35 if w.surface == Surfaces.DIRT else 1.0)
	# Plano que pasa por la base de las cuatro ruedas
	var yf := (hubs[0].position.y + hubs[1].position.y) * 0.5
	var yr := (hubs[2].position.y + hubs[3].position.y) * 0.5
	var yl := (hubs[0].position.y + hubs[2].position.y) * 0.5
	var yd := (hubs[1].position.y + hubs[3].position.y) * 0.5
	var wb := body.spec.rear_z - body.spec.front_z
	contact.position = Vector3(0, (yf + yr) * 0.5 - body.spec.wheel_radius + 0.02, (body.spec.rear_z + body.spec.front_z) * 0.5)
	contact.rotation = Vector3(atan2(yf - yr, wb), 0, atan2(yd - yl, absf(hubs[1].position.x - hubs[0].position.x)))
	contact.visible = body.wheels.any(func(w: WheelState) -> bool: return w.contact)
	steering.basis = Basis(_column, -body.steer_state * body.spec.wheel_turns * 0.42) * _sb
	pedal_t.basis = Basis(Vector3.RIGHT, -0.30 * body.throttle_eff) * _pt
	pedal_b.basis = Basis(Vector3.RIGHT, -0.22 * clampf(body.input.brake, 0, 1)) * _pb
	dirt = clampf(dirt + grit * dt * 0.0012 - (0.02 * dt if body.wetness > 0.6 else 0.0), 0.0, 0.9)


var _slow := 0.0
var _slide := 0.0

## Más allá del cambio de modelo solo se mueven las ruedas de la versión ligera
func _far_now() -> bool:
	var c := get_viewport().get_camera_3d()
	return c != null and c.global_position.distance_to(global_position) > far_dist() + 1.0


func _process(dt: float) -> void:
	if body == null: return
	var braking := (body.input.brake > 0.05 or body.frozen_controls) and not showroom
	if far: far.set_lights(5.0 if lights_on else 0.25, 6.0 if braking else (1.2 if lights_on else 0.0))
	if solid_far:
		_brake_glow.light_energy = 0.0
		return
	brake_mat.emission_energy_multiplier = 11.0 if braking else (2.2 if lights_on else 0.12)
	_brake_glow.light_energy = 0.55 if braking else (0.12 if lights_on else 0.0)
	if body.wetness > 0.25:
		_slide = fposmod(_slide + dt * (0.02 + absf(body.speed) * 0.012), 1.0)
		glass_mat.set_shader_parameter("slide", _slide)
	_slow -= dt
	if _slow > 0.0: return
	_slow = 0.1      # suciedad, desgaste y calor cambian despacio: con diez veces por segundo sobra
	paint_mat.set_shader_parameter("dirt", dirt)
	for i in 4:
		var w := body.wheels[i]
		var tm := tyre_mats[i * 2 + 1]
		tm.set_shader_parameter("worn", w.wear)
		tm.set_shader_parameter("dirt", dirt if w.surface in [Surfaces.GRASS, Surfaces.GRAVEL, Surfaces.DIRT] else dirt * 0.4)
		disc_mats[i].emission_energy_multiplier = clampf((float(body.brake_temp[i]) - 420.0) / 260.0, 0.0, 1.0) * 5.0
