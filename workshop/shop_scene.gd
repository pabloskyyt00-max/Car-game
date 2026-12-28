class_name ShopScene
extends Node3D
## El taller en 3D: el coche del proyecto, el elevador, la grúa de motores, el motor en su soporte y las piezas desmontadas en el suelo.
## Aquí se afloja, se saca, se monta, se lava, se lija y se pinta. Las reglas y el dinero están en Scrap; la interfaz, en ui/shop_pages.gd.
signal tapped(key: String)                ## se ha tocado una pieza o un panel
signal done(key: String, res: Dictionary) ## pieza quitada o puesta
signal changed()                          ## ha avanzado la chapa o la pintura
signal say(t: String)
signal arrived()
const STAND := Vector3(3.9, 0.92, -1.27)
const LIFT_H := 1.70
const MATS := {"motor": Rect2(2.25, -5.75, 2.9, 3.0), "bajos": Rect2(-4.95, -3.7, 2.5, 5.6)}
const HEAT := Color(1.0, 0.42, 0.10)
const TOOLS := {"agua": [0, 0.17, 4.2, "agua_l", Color(0.8, 0.9, 1.0, 0.35)], "lija": [1, 0.10, 2.6, "lija_l", Color(0.5, 0.35, 0.25, 0.5)], "imprimacion": [2, 0.15, 3.4, "pistola_l", Color(0.5, 0.5, 0.52, 0.4)], "pintura": [3, 0.15, 3.0, "pistola_l", Color.WHITE], "masilla": [-1], "soldar": [-2]}
var p := {}
var sp: VehicleSpec
var car: VehicleBody
var visual: CarVisual
var wreck: WreckVisual
var cam: Camera3D
var items := {}               ## clave -> {n nodo, home padre, x sitio, d dirección de salida, b tornillos, s medidas, set, wear, at}
var rig: Node3D               ## motor
var spin_: Node3D             ## eje del soporte: gira el motor boca abajo
var under: Node3D             ## piezas de los bajos: van con el coche
var floor_: Node3D            ## piezas desmontadas
var station := ""
var lift := 0.0
var tool := ""
var job := {}
var busy := false             ## animación larga en marcha (grúa, llegada…)
var sel := ""
var _lift_to := 0.0
var _flip := 0.0
var _flip_to := 0.0
var _hood: Node3D
var _hood_z := 0
var _hood_a := 0.0
var _hood_to := 0.0
var _arms: Array[Node3D] = []
var _crane: Node3D
var _boom: Node3D
var _slats: Node3D
var _sign: Label3D
var _crew: Array[MultiMesh] = []
var _truck: Node3D
var _bed: Node3D
var _stand: Node3D
var _lamp: OmniLight3D
var _pan: Node3D              ## chapa del suelo del coche, vista desde abajo
var _wheels: Array[Node3D] = []
var _bolts: Array[Node3D] = []
var _rings: Array[Node3D] = []
var _hold := false
var _press := Vector2.ZERO
var _drag := false
var _moved := 0.0
var _last := {}
var _fill_t := 0.0
var _emit_t := 0.0
var _spray: CPUParticles3D
var _smoke: CPUParticles3D
var _loop: AudioStreamPlayer
var _loop_n := ""
var _shot: AudioStreamPlayer
var _skip := false
var _gen := 0                 ## cambia al abrir otro coche: las animaciones del anterior se abandonan
var _shake := 0.0
# cámara
var target := Vector3(0, 0.6, 0)
var yaw := 0.7
var pitch := 0.18
var dist := 4.4
var fov := 50.0
var _c := [Vector3(0, 0.8, 0), 0.7, 0.2, 5.0, 50.0]      ## valores suavizados
var _shift := 0.0
var _up := 0.0
var shift := 0.0
var up := 0.0
static var _ring_tex: ImageTexture


func _ready() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/studio.gdshader")
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if Lite.on() else Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.90, 1.0)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.35
	env.glow_enabled = not Lite.on()
	env.glow_intensity = 0.18
	env.ssao_enabled = bool(Settings.gfx("ssao"))
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_room()
	floor_ = Node3D.new()
	add_child(floor_)
	cam = Camera3D.new()
	cam.near = 0.04
	cam.far = 80.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	_loop = AudioStreamPlayer.new()
	_shot = AudioStreamPlayer.new()
	_shot.max_polyphony = 6
	for a in [_loop, _shot]: add_child(a)
	_spray = _particles(60, 0.35, 0.05)
	_smoke = _particles(50, 2.2, 0.30)
	Packs.arrived.connect(_on_pack)


func _room() -> void:
	for n in ["nave", "fachada"]: add_child(ShopProps.piece("taller", n))
	(get_child(-1) as Node3D).position.z = -6.44
	_sign = sign_text("TALLER VÉRTICE", Vector3(0, 4.30, -6.56), 0.0052, Color(1.0, 0.62, 0.28))
	add_child(_sign)
	_slats = ShopProps.piece("taller", "persiana")
	_slats.position.z = -6.4
	add_child(_slats)
	var lay: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/taller.json"))
	for q in lay:
		var n := ShopProps.piece("taller", q[0])
		n.position = Vector3(q[1], q[2], q[3])
		n.rotation.y = deg_to_rad(q[4])
		add_child(n)
		if q[0] == "soporte": _stand = n
	for x in [1.0, -1.0]:
		var a := ShopProps.piece("taller", "carro")
		a.position = Vector3(1.62 * x, 0.24, 0.1)
		if x < 0.0: a.rotation.y = PI
		add_child(a)
		_arms.append(a)
	_crane = ShopProps.piece("taller", "grua")
	add_child(_crane)
	_boom = Node3D.new()
	_boom.position = Vector3(0, 1.5, 0.50)
	_crane.add_child(_boom)
	_boom.add_child(ShopProps.piece("taller", "grua_brazo"))
	_park()
	for k in MATS:      # alfombras de goma para las piezas desmontadas
		var r: Rect2 = MATS[k]
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(r.size.x, 0.012, r.size.y)
		b.material = ShopProps.mat("SDark")
		m.mesh = b
		m.position = Vector3(r.get_center().x, 0.006, r.get_center().y)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	var out := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 40)
	pm.material = ShopProps.mat("SGray")
	out.mesh = pm
	out.position = Vector3(0, -0.006, -26.4)
	add_child(out)
	for l in [[Vector3(-1.9, 4.0, -1.6), 1.0], [Vector3(1.9, 4.0, 2.2), 1.0], [Vector3(3.6, 3.6, -2.8), 0.8]]:
		var s := SpotLight3D.new()
		s.position = l[0]
		s.rotation_degrees.x = -90
		s.spot_angle = 74
		s.spot_angle_attenuation = 0.6
		s.spot_range = 8.5
		s.spot_attenuation = 0.8
		s.light_energy = 5.5 * l[1]
		s.light_color = Color(1.0, 0.96, 0.89)
		s.light_size = 0.25
		s.shadow_enabled = not Lite.on() and l[1] == 1.0
		s.shadow_bias = 0.04
		add_child(s)
	_lamp = OmniLight3D.new()      # lámpara de mano: bajo el coche o dentro del vano
	_lamp.omni_range = 6.0
	_lamp.light_energy = 0.0
	_lamp.light_color = Color(1.0, 0.95, 0.86)
	add_child(_lamp)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 155, 0)
	sun.light_energy = 1.5
	sun.light_cull_mask = 4
	add_child(sun)
	for n in [out, get_child(2)]: (n as VisualInstance3D).layers = 5


## Rótulo de la fachada: el nombre del taller, encogido si no cabe
func set_sign(t: String) -> void:
	_sign.text = t.to_upper()
	_sign.pixel_size = 0.0052 * minf(1.0, 15.0 / maxf(1.0, t.length()))


## Gente del taller: [semilla, si está trabajando, sitio]. Quien trabaja mira al coche.
func crew(l: Array) -> void:
	if _crew.is_empty():
		if l.is_empty(): return
		for k in 4:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = People._body(k)
			mm.mesh.surface_set_material(0, Track._shader("person", {"shoulder": (0.172 if k == 1 else 0.198) * 1.02}))
			mm.instance_count = 6
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.custom_aabb = AABB(Vector3(-6, 0, -7), Vector3(12, 3, 14))
			add_child(mi)
			_crew.append(mm)
	var n := [0, 0, 0, 0]
	for q in l:
		var g := RandomNumberGenerator.new()
		g.seed = q[0]
		var k: int = [0, 1, 3][g.randi() % 3]
		var at: Vector3 = q[2]
		var z := g.randf_range(0.95, 1.04) * (0.96 if k == 1 else 1.0)
		var to := Vector3(0, 0, at.z * 0.6) - at
		var yaw_ := atan2(-to.x, -to.z)
		_crew[k].set_instance_transform(n[k], Transform3D(Basis(Vector3.UP, yaw_).scaled(Vector3.ONE * z), at))
		_crew[k].set_instance_color(n[k], Color(0.10, 0.17, 0.34, g.randf()))      # mono azul
		_crew[k].set_instance_custom_data(n[k], Color(g.randf() * TAU, 0.0, float(g.randi() % 6) + 8.0 * float(g.randi() % 5), 2.0 if q[1] else 0.0))
		n[k] += 1
	for k in 4: _crew[k].visible_instance_count = n[k]


static func sign_text(t: String, at: Vector3, px: float, c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = load("res://assets/fonts/InterDisplay-Black.otf") if ResourceLoader.exists("res://assets/fonts/InterDisplay-Black.otf") else load("res://assets/fonts/InterDisplay-Bold.otf")
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = px
	l.modulate = c
	l.position = at
	l.rotation.y = PI
	return l


func _particles(n: int, life: float, sz: float) -> CPUParticles3D:
	var c := puff(n, life, sz)
	add_child(c)
	return c


static func puff(n: int, life: float, sz: float) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = n
	c.lifetime = life
	c.emitting = false
	c.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(sz, sz)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _soft()
	q.material = m
	c.mesh = q
	c.spread = 24.0
	c.gravity = Vector3(0, -1.5, 0)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c


static var _soft_tex: ImageTexture
static func _soft() -> ImageTexture:
	if _soft_tex == null:
		var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32: for x in 32: im.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - Vector2(x - 15.5, y - 15.5).length() / 15.5, 0, 1), 1.5)))
		_soft_tex = ImageTexture.create_from_image(im)
	return _soft_tex


static func _ring() -> ImageTexture:
	if _ring_tex == null:
		var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64: for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length()
			im.set_pixel(x, y, Color(1, 1, 1, clampf(3.5 - absf(d - 26.0), 0, 1) + 0.18 * clampf(26.0 - d, 0, 1)))
		_ring_tex = ImageTexture.create_from_image(im)
	return _ring_tex


# --- El coche ------------------------------------------------------------------------------------------
func open(project: Dictionary) -> void:
	if project.is_empty() and car == null: return
	save()
	p = project
	_stop_job()
	set_tool("")
	_clear()
	if p.is_empty(): return
	sp = VehicleSpec.load_id(p.id)
	car = VehicleBody.new()
	car.setup(sp)
	car.freeze = true
	add_child(car)
	visual = CarVisual.new()
	car.add_child(visual)
	visual.setup(car, Look.of(int(p.old_paint)), true)
	visual.set_lights(false)
	for l in visual.headlights: l.visible = false
	if visual.cabin_light: visual.cabin_light.light_energy = 0.8
	car.place(Transform3D(Basis(), Vector3(0, 0.0, 0)), 0.0)
	car.set_physics_process(false)
	visual.showroom = true
	visual._brake_glow.visible = false
	for c in car.find_children("*", "AudioStreamPlayer*", true, false): c.stop()
	wreck = WreckVisual.new()
	car.add_child(wreck)
	wreck.setup(visual, p)
	_engine()
	_chassis()
	_copy_wheels()
	refresh()
	Packs.ask(Packs.car(p.id))


func _clear() -> void:
	_gen += 1
	busy = false
	_park()
	_loop_sound("")
	if _truck:
		_truck.queue_free()
		_truck = null
	for n in [spin_, car]: if n: n.queue_free()
	spin_ = null
	visual = null
	sel = ""
	station = ""
	_hood_a = 0.0
	_flip = 0.0
	_flip_to = 0.0
	for c in floor_.get_children(): c.queue_free()
	items = {}
	_wheels = []
	car = null
	wreck = null
	rig = null
	under = null
	_hood = null
	_hood_z = 0


## Ha llegado el modelo completo del coche: se vuelve a montar todo
func _on_pack(key: String) -> void:
	if car == null: return
	if key == Packs.car(p.id) and visual.solid_far or key == Packs.engine(CarParts.kind(sp)):
		var s := station
		save()
		open(p)
		go(s, true)
		done.emit("", {"ok": true})


func save() -> void:
	if wreck and visual and not visual.solid_far and p.has("body"): wreck.save_mask()


func _exit_tree() -> void:
	save()
	ShopProps.forget()


# --- Motor y bajos ---------------------------------------------------------------------------------------
func engine_z() -> float: return HoodKit.engine_at(sp, wreck.pan if wreck else {})


func bay_zone() -> int:
	return 3 if engine_z() < 0.0 else 4


func _add(k: String, node: MeshInstance3D, home: Node3D, x: Transform3D, d: Vector3, bolts: Array, s: Array, set_: String, mid: Vector3) -> void:
	home.add_child(node)
	node.transform = x
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	items[k] = {"n": node, "home": home, "x": x, "d": d.normalized(), "b": bolts, "s": Vector3(s[3], s[4], s[5]), "mid": mid, "set": set_, "wear": -1, "at": ""}


func _engine() -> void:
	spin_ = Node3D.new()
	add_child(spin_)
	rig = Node3D.new()
	spin_.add_child(rig)
	var kind := CarParts.kind(sp)
	if not Packs.has(Packs.engine(kind)):
		Packs.ask(Packs.engine(kind))
		return
	var e: Dictionary = CarParts.engines()[kind]
	for k in e:
		if not p.parts.has(k): continue
		var q: Dictionary = e[k]
		var n := ShopProps.piece("motor_" + kind, k)
		_add(k, n, rig, n.transform, Vector3(q.d[0], q.d[1], q.d[2]), q.b, q.s, "motor", n.position)


## Dónde va el motor cuando está en el coche
func engine_seat() -> Transform3D:
	var box := [0.0, 0.0, 0.0]
	for k in items:
		if items[k].set != "motor": continue
		box[0] = maxf(box[0], items[k].mid.y + items[k].s.y * 0.5)
		box[1] = minf(box[1], items[k].mid.y - items[k].s.y * 0.5)
		box[2] = maxf(box[2], items[k].mid.z + items[k].s.z * 0.5)
	return HoodKit.seat(sp, wreck.pan, box)


func _chassis() -> void:
	under = Node3D.new()
	car.add_child(under)
	var e: Dictionary = CarParts.engines().chasis
	var ez := engine_z()
	var r := sp.wheel_radius
	var zr: float = wreck.pan.bz[1]
	var zf: float = wreck.pan.bz[0]
	var elec := sp.is_electric()
	var rear_e := ez > 0.0
	var ax := sp.front_z if sp.drivetrain == "FWD" else sp.rear_z      # eje del diferencial
	var bay := ez if not elec else sp.front_z + 0.1
	var hy := float(wreck.pan.get("hy", 0.75))
	var at := {
		"direccion": [Vector3(0, r * 0.95, sp.front_z + 0.14), Vector3(sp.track_half / 0.78, 1, 1)], "radiador": [Vector3(0, 0.46, zf + 0.30), Vector3(1.3, 1, 1)],
		"bateria": [Vector3(0.46, hy - 0.20, bay + 0.16), Vector3.ONE], "filtro_aire": [Vector3(-0.50, hy - 0.16, bay - 0.12), Vector3.ONE], "centralita": [Vector3(0.50, hy - 0.14, bay - 0.22), Vector3.ONE],
		"diferencial": [Vector3(0, r, ax), Vector3(sp.track_half * 1.56 / 1.25, 1, 1)], "deposito": [Vector3(-0.1, r * 0.85, sp.rear_z - 0.52) if not rear_e else Vector3(-0.1, 0.36, sp.front_z + 0.55), Vector3.ONE],
	}
	at.bomba_comb = [at.deposito[0] + Vector3(0.1, 0.14, 0), Vector3.ONE]
	if not elec:
		var a := (ez + 0.55) if not rear_e else ez
		var b := zr - 0.14
		var cat := sp.year >= 1988
		var l := maxf(0.5, b - a - (0.5 if cat else 0.0))
		at.linea = [Vector3(0.0 if not rear_e else 0.12, 0.17, b - l * 0.777), Vector3(1, 1, l / 2.51)]
		at.catalizador = [Vector3(0.13, 0.19, a + 0.25), Vector3.ONE]
		if p.parts.has("transmision"):
			var t0 := ez + 0.86
			var t1 := sp.rear_z - 0.16
			at.transmision = [Vector3(0, r + 0.02, (t0 + t1) * 0.5), Vector3(1, 1, maxf(0.2, t1 - t0) / 1.136)]
	for k: String in at:
		if not p.parts.has(k): continue
		var src := "escape_sis" if k == "linea" else k
		var q: Dictionary = e[src]
		var n := ShopProps.piece("chasis", src)
		var s: Vector3 = at[k][1]
		_add(k, n, under, Transform3D(Basis().scaled(s), at[k][0] + n.position * s), Vector3(q.d[0], q.d[1], q.d[2]), q.b, q.s, "bajos", n.position)
	_pan = Node3D.new()
	under.add_child(_pan)
	var p0 := (ez + 0.62) if not rear_e and not elec else zf + 0.45
	var p1 := (zr - 0.35) if not rear_e else ez - 0.45
	for q: Array in [[0.0, 0.40, 1.50, 0.02], [0.62, 0.36, 0.10, 0.09], [-0.62, 0.36, 0.10, 0.09]]:
		var bm := BoxMesh.new()
		bm.size = Vector3(q[2] * sp.track_half / 0.78, q[3], maxf(0.3, p1 - p0))
		bm.material = ShopProps.mat("EngIron", 3 if float(p.body.zr[14]) > 0.4 else 1)
		var m := MeshInstance3D.new()
		m.mesh = bm
		m.position = Vector3(q[0] * sp.track_half / 0.78, q[1], (p0 + p1) * 0.5)
		_pan.add_child(m)
	for i in 4:
		var c: String = CarParts.C4[i]
		var h := visual.hubs[i].position if visual.hubs.size() > 3 else Vector3.ZERO
		for k: String in ["amort", "brazo", "buje"]:
			var q: Dictionary = e[k]
			var n := ShopProps.piece("chasis", k)
			var b := Basis() if h.x > 0.0 else Basis(Vector3.UP, PI)
			_add("%s_%s" % [k, c], n, under, Transform3D(b, Vector3(h.x, 0, h.z) + b * (n.position + Vector3(-0.05, 0, 0))), b * Vector3(q.d[0], q.d[1], q.d[2]), q.b, q.s, "bajos", n.position)
			items["%s_%s" % [k, c]].hub = i


## Ruedas desmontadas: copias apiladas en el suelo
func _copy_wheels() -> void:
	if visual.solid_far: return
	for i in 4:
		var w := visual.spins[i].duplicate(0) as Node3D
		w.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-4.35, 0.12 + 0.235 * i, 2.75))
		for m: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false): m.visible = not String(m.name).begins_with("Disc")
		floor_.add_child(w)
		_wheels.append(w)


# --- Estado -------------------------------------------------------------------------------------------------
## Pone cada pieza donde dice el proyecto
func refresh() -> void:
	if car == null: return
	if wreck:
		if not visual.solid_far: wreck.sync()
		wreck.refresh()
	_apply_hood()
	for k in items:
		var it: Dictionary = items[k]
		if it.set == "bajos" and not it.has("hub"):      # con el morro o la zaga hundidos, lo que lleva dentro se ha ido con la chapa
			if not it.has("z0"): it.z0 = it.x.origin.z
			it.x.origin.z = wreck.pushed(it.z0)
			if it.at == "home" and not it.get("fly", false): it.n.transform = it.x
		var w := ShopProps.wear_of(float(p.parts[k][Scrap.C]))
		if w != it.wear:
			it.wear = w
			ShopProps.dress(it.n, w)
		var at: String = ["none", "home", "floor"][int(p.parts[k][Scrap.M])]
		if at != it.at and not (job.has("key") and job.key == k):
			it.at = at
			it.n.visible = at != "none"
			if at == "home": _to(it, it.home, it.x)
	_layout()
	for i in _wheels.size(): _wheels[i].visible = int(p.parts["llanta_" + CarParts.C4[i]][Scrap.M]) == Scrap.ST_OFF
	_seat_engine()
	_paint_sel()


func _to(it: Dictionary, home: Node3D, x: Transform3D) -> void:
	if it.n.get_parent() != home: it.n.reparent(home, false)
	it.n.transform = x


## Coloca en filas, sobre las alfombras, lo que está desmontado
func _layout() -> void:
	for s in MATS:
		var r: Rect2 = MATS[s]
		var x := r.position.x + 0.08
		var z := r.position.y + 0.08
		var row := 0.0
		var ks: Array = items.keys().filter(func(k: String) -> bool: return items[k].set == s and items[k].at == "floor")
		ks.sort_custom(func(a: String, b: String) -> bool: return items[a].s.z > items[b].s.z)
		for k in ks:
			var it: Dictionary = items[k]
			var v: Vector3 = it.s
			if x + v.x > r.end.x - 0.04:
				x = r.position.x + 0.08
				z += row + 0.05
				row = 0.0
			if z + v.z > r.end.y: z = r.position.y + 0.08      # no cabe más: se amontona
			it.spot = Transform3D(Basis(), Vector3(x + v.x * 0.5, 0.012 + v.y * 0.5, z + v.z * 0.5))
			x += v.x + 0.05
			row = maxf(row, v.z)
			if not it.get("fly", false): _to(it, floor_, it.spot)
	for k: String in items:      # las válvulas viajan con su culata
		if not k.begins_with("valvulas") or items[k].at != "home": continue
		var h := "culata" + k.substr(8)
		if not items.has(h): continue
		if items[h].at == "floor": _to(items[k], floor_, (items[h].spot as Transform3D).translated(items[k].mid - items[h].mid))
		elif items[k].n.get_parent() != items[k].home and not items[h].get("fly", false): _to(items[k], items[k].home, items[k].x)


## Motor en su sitio: dentro del coche o colgado del soporte, con lo que quede montado
func _seat_engine() -> void:
	if rig == null or busy: return
	if p.engine == "coche":
		spin_.reparent(car, false)
		spin_.transform = Transform3D()
		rig.transform = engine_seat()
	else:
		spin_.reparent(self, false)
		spin_.transform = Transform3D(Basis(Vector3.BACK, _flip), _stand_at())
		rig.transform = _rig_out()
	var see: bool = p.engine != "coche" or station in ["vano", "elevador", "motor"]
	rig.visible = see
	under.visible = station in ["vano", "elevador"]


func _stand_at() -> Vector3:
	return STAND + (Vector3(0, -0.12, 0) if sp.is_electric() else Vector3.ZERO)


func _rig_out() -> Transform3D:
	var back := 0.1
	for k in items: if items[k].set == "motor" and items[k].at == "home": back = maxf(back, items[k].mid.z + items[k].s.z * 0.5)
	return Transform3D(Basis(), Vector3(0, 0, -back - 0.01))


# --- Capó abierto ------------------------------------------------------------------------------------------------
## Con el motor detrás y sin tapa, con portón o con un alerón encima, se levanta la concha trasera entera, como en los de carreras
func whole_tail() -> bool:
	if engine_z() < 0.0: return false
	return not p.parts.has("z4") or wreck.pan.get("t", []).size() > 0 or bool(AeroKit.mount(p.id).stock_wing)


func _apply_hood() -> void:
	var z := bay_zone()
	var inside: bool = station == "vano" or busy or station == "motor" and p.engine == "coche"
	var shell := whole_tail()
	var want: bool = inside and not shell and Scrap.on(p, "z%d" % z) and not visual.solid_far
	wreck.extra_hide = (1 << z) if want or _hood_a > 0.01 else 0
	wreck.each("cut_z", float(wreck.pan.bz[1]) - 1.36 if shell and inside else 99.0)      # sin tapa: se levanta la concha trasera entera
	wreck.apply_hide()
	wreck.bay.visible = station != "elevador"
	wreck.open_floor(station == "elevador")
	_hood_to = 1.0 if want else 0.0
	if want and _hood == null:
		_hood = Node3D.new()
		car.add_child(_hood)
		_hood_z = z
		var hz := HoodKit.hinge_z(wreck.pan, z)
		wreck.pick(Vector3(0, 9, 0), Vector3.DOWN)
		var h := wreck.tri.intersect_ray(Vector3(0.12, 3.0, hz + (-0.04 if z == 3 else 0.04)), Vector3.DOWN)
		_hood.position = Vector3(0, h.position.y if not h.is_empty() else 0.9, hz)
		var g := wreck.ghost_panel(z)
		g.position = -_hood.position
		_hood.add_child(g)
	if _hood: _hood.visible = want or _hood_a > 0.01


# --- Puestos de trabajo -----------------------------------------------------------------------------------------------
func go(s: String, now := false) -> void:
	station = s
	_stop_job()
	set_tool("")
	var z := engine_z()
	var side := 1.0 if z < 0.0 else -1.0
	var mid := (float(wreck.pan.bz[0]) + float(wreck.pan.bz[1])) * 0.5
	_lift_to = 1.0 if s == "elevador" else 0.0
	match s:
		"vano": _bay_view(z, 0.72)
		"elevador": _view(Vector3(0, LIFT_H + 0.30, mid * 0.5 - 0.1), 0.95, -0.36, 2.9, 58.0)
		"motor":
			if p.engine == "coche": _bay_view(z, 0.62)
			else: _view(STAND + Vector3(0, 0.08, -0.42), -0.75, 0.30, 1.75, 44.0)
		"interior": _view(sp.cam_cockpit + Vector3(0.10 if sp.cam_cockpit.x < 0.0 else -0.10, -0.16, -0.50), PI + (0.22 if sp.cam_cockpit.x < 0.0 else -0.22), 0.16, 0.60, 76.0)
		_: _view(Vector3(0, 0.62, mid), 0.72, 0.17, 4.5, 50.0)
	_lamp.light_energy = {"elevador": 5.0, "vano": 1.5, "interior": 0.9}.get(s, 0.0)
	_lamp.position = {"elevador": Vector3(0.5, 0.75, -0.6), "vano": Vector3(0.5, 1.9, z - 0.9 * side), "interior": Vector3(0, 1.0, 0.1)}.get(s, Vector3.ZERO)
	if visual.cabin_light: visual.cabin_light.visible = s == "interior"
	if now:
		lift = _lift_to
		_hood_a = 0.0
		_snap()
	refresh()


## El vano visto desde el morro, o desde un lado y más alto si el motor va detrás (el alerón taparía)
func _bay_view(z: float, pt: float) -> void:
	if z < 0.0:
		var h: Array = wreck.pan.get("h", [])
		var a := INF
		var b := -INF
		for i in range(1, h.size(), 2):
			a = minf(a, h[i])
			b = maxf(b, h[i])
		var hy := float(wreck.pan.get("hy", 0.67))
		if h: pt += 0.9 * clampf(0.75 - (b - a), 0.0, 0.4) + 1.1 * clampf(hy - 0.72, 0.0, 0.3)      # capó corto o alto: se mira más desde arriba
		_view(Vector3(0, clampf(hy - 0.05, 0.62, 1.0), z if h.is_empty() else (a + b) * 0.5 if b - a < 0.75 else z), 0.55, pt, 2.0, 48.0)
	else: _view(Vector3(0, 0.60, z + 0.15), PI - 0.45, 0.82, 2.35, 48.0)


func _view(t: Vector3, y: float, pi_: float, d: float, f: float) -> void:
	target = t
	yaw = _c[1] + angle_difference(_c[1], y)
	pitch = pi_
	dist = d
	fov = f


func _snap() -> void:
	_c = [target, yaw, pitch, dist, fov]
	_shift = shift
	_up = up


## Parte de la pantalla que tapa la interfaz (como en Showroom)
func frame(f: float, u := 0.0, _far := 0.0) -> void:
	shift = f
	up = u


func turn(a: float) -> void:
	yaw += a


func flip() -> void:
	_flip_to = PI if _flip_to < 1.0 else 0.0
	sound("elevador_l", 0.6)


# --- Sonido ----------------------------------------------------------------------------------------------------------------
func sound(n: String, cut := 0.0) -> void:
	_shot.stream = load("res://assets/audio/t_%s.wav" % n)
	_shot.play()
	if cut > 0.0: get_tree().create_timer(cut).timeout.connect(_shot.stop)


func _loop_sound(n: String) -> void:
	if n == _loop_n: return
	_loop_n = n
	if n == "": _loop.stop()
	else:
		_loop.stream = CarAudio.looped("res://assets/audio/t_%s.wav" % n)
		_loop.play()


# --- Faena: aflojar y sacar, presentar y apretar --------------------------------------------------------------------------------
## Prepara una pieza para quitarla (o ponerla). Después hay que aflojar cada tornillo manteniendo pulsado.
func begin(k: String, mounting: bool) -> void:
	_stop_job()
	set_tool("")
	var d: Dictionary = CarParts.of(p.id)[k]
	job = {"key": k, "on": mounting, "i": 0, "t": 0.0, "n": int(d.bolts), "wait": 0.0}
	sel = k
	var pts := _bolt_points(k)
	if pts.size(): job.n = pts.size()
	var host: Node3D = car
	if items.has(k):
		var it: Dictionary = items[k]
		host = it.n
		if it.set == "motor" and p.engine != "coche" and absf(it.d.y) > 0.5 and it.b.size(): _flip_to = PI if float(it.b[0][4]) < -0.5 else 0.0      # se gira el motor para llegar a los tornillos
		if mounting:
			it.fly = true
			_glide(it, it.home, it.x, 0.55)
			job.wait = 0.6
	elif mounting and k.begins_with("z") and not visual.solid_far: _panel_fly(int(k.substr(1)), true)
	var rust := float(p.parts[k][Scrap.C]) < 0.25 and not mounting
	for i in pts.size():
		var b := MeshInstance3D.new()
		b.mesh = ShopProps.bolt_mesh()
		b.material_override = ShopProps.mat("EngSteel", 4 if rust else 1)
		host.add_child(b)
		var nn: Vector3 = pts[i][1]
		var t := nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT).normalized()
		b.transform = Transform3D(Basis(t, nn, t.cross(nn)), pts[i][0] + nn * (0.045 if mounting else 0.004))
		var r := Sprite3D.new()
		r.texture = _ring()
		r.pixel_size = 0.0017
		r.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		r.no_depth_test = true
		r.render_priority = 5
		r.modulate = HEAT
		b.add_child(r)
		_bolts.append(b)
		_rings.append(r)
	_paint_sel()


## Tornillos de una pieza: [posición, normal] respecto a la propia pieza, o al coche en los paneles y las ruedas
func _bolt_points(k: String) -> Array:
	var r := []
	if items.has(k):
		var it: Dictionary = items[k]
		for b in it.b.slice(0, 16): r.append([Vector3(b[0], b[1], b[2]) - it.mid, Vector3(b[3], b[4], b[5])])
		return r
	if visual.solid_far: return r
	if k.begins_with("llanta_"):
		var i := CarParts.C4.find(k.substr(7))
		var h := visual.hubs[i].position
		var s := signf(h.x)
		for j in 5: r.append([h + Vector3(s * 0.085, cos(j * TAU / 5.0) * 0.052, sin(j * TAU / 5.0) * 0.052), Vector3(s, 0, 0)])
	elif k.begins_with("z"):
		var z := int(k.substr(1))
		var best := [INF, INF, INF, INF]
		var at := [-1, -1, -1, -1]
		for i in range(0, wreck.zm.zones.size(), 3):
			if wreck.zm.zones[i] != z: continue
			var u := i % 256
			var v := i / 256
			for q in 4:
				var f: float = [u + v, u - v, -u + v, -u - v][q]
				if f < best[q]:
					best[q] = f
					at[q] = i
		for q in 4:
			if at[q] < 0: continue
			var pt := wreck.zm.point(at[q])
			if pt.size() == 2: r.append([pt[0] - pt[1] * 0.01, -(pt[1] as Vector3).normalized()])
	return r


func _stop_job() -> void:
	for b in _bolts: if is_instance_valid(b): b.queue_free()
	_bolts = []
	_rings = []
	if job.has("key") and items.has(job.key):
		items[job.key].fly = false
		items[job.key].at = ""
	job = {}
	_hold = false
	if _loop_n in ["carraca_l", "impacto_l"]: _loop_sound("")


func cancel() -> void:
	_stop_job()
	refresh()


func hold(on: bool) -> void:
	_hold = on


func bolt_progress() -> float:
	return (float(job.i) + float(job.t)) / maxf(1.0, float(job.n)) if job.has("key") else 0.0


func _work(dt: float) -> void:
	if not job.has("key"): return
	if job.wait > 0.0:
		job.wait -= dt
		return
	if job.get("end", false): return
	var run := _hold
	if run:
		var fast := Scrap.has_tool("impacto")
		var stuck: bool = not job.on and float(p.parts[job.key][Scrap.C]) < 0.25 and int(job.i) % 3 == 1
		job.stuck = stuck
		job.t += dt / (0.42 * (2.2 if stuck else 1.0)) * (3.0 if fast else 1.0)
		_loop_sound("impacto_l" if fast else "carraca_l")
		if int(job.i) < _bolts.size():
			var b := _bolts[job.i]
			var t: float = minf(1.0, job.t)
			b.rotate_object_local(Vector3.UP, dt * (-16.0 if job.on else 16.0) * (3.0 if fast else 1.0))
			if not b.has_meta("o"): b.set_meta("o", b.position)
			b.position = (b.get_meta("o") as Vector3) + b.basis.y * 0.041 * (-t if job.on else t)
		if job.t >= 1.0:
			job.t = 0.0
			if int(job.i) < _bolts.size():
				_rings[job.i].visible = false
				_bolts[job.i].visible = job.on
			sound("tornillo")
			job.i += 1
			if int(job.i) >= int(job.n): _finish()
	else: _loop_sound("" if _loop_n in ["carraca_l", "impacto_l"] else _loop_n)
	for i in _rings.size():
		if _rings[i].visible: _rings[i].modulate = Color(HEAT, 1.0 if i == int(job.i) else 0.45)


func _finish() -> void:
	var k: String = job.key
	var on: bool = job.on
	job.end = true
	_loop_sound("")
	var res := {"ok": Scrap.mount(p, k)} if on else Scrap.remove(p, k)
	_stop_job()
	if res.ok: _move(k, on, 1.0)
	refresh()
	done.emit(k, res)


## Animación de una pieza que sale o entra
func _move(k: String, on: bool, slow: float) -> void:
	sound("chapa" if k.begins_with("z") else ("encaje" if on else "pieza"))
	if items.has(k):
		var it: Dictionary = items[k]
		it.at = "home" if on else "floor"
		it.n.visible = true
		if on: _glide(it, it.home, it.x, 0.35 * slow)
		else:
			it.fly = true
			var len_: float = absf(it.s.dot(it.d.abs())) + 0.10
			var x: Transform3D = it.x
			x.origin += (it.x.basis.orthonormalized() if it.set == "bajos" else Basis()) * it.d * len_ if it.set == "motor" else it.d * len_
			var tw: Tween = it.n.create_tween()
			tw.tween_property(it.n, "transform", x, 0.42 * slow).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func() -> void:
				if it.at == "floor" and it.has("spot"): _glide(it, floor_, it.spot, 0.5 * slow)
				else: it.fly = false)
	elif k.begins_with("z") and not on and not visual.solid_far: _panel_fly(int(k.substr(1)), false)
	elif k.begins_with("llanta_") and not on and not visual.solid_far:
		var i := CarParts.C4.find(k.substr(7))
		var w := _wheels[i]
		var end := w.transform
		w.global_transform = visual.hubs[i].global_transform
		var tw := w.create_tween()
		tw.tween_property(w, "position", w.position + Vector3(signf(visual.hubs[i].position.x) * 0.55, 0, 0), 0.4 * slow).set_ease(Tween.EASE_OUT)
		tw.tween_property(w, "transform", end, 0.55 * slow).set_trans(Tween.TRANS_CUBIC)


func _glide(it: Dictionary, home: Node3D, x: Transform3D, t: float) -> void:
	if it.n.get_parent() != home: it.n.reparent(home, true)
	it.fly = true
	it.n.visible = true
	var a: Transform3D = it.n.transform
	var hop := clampf(a.origin.distance_to(x.origin) * 0.16, 0.0, 0.5)
	var tw: Tween = it.n.create_tween()
	tw.tween_method(func(f: float) -> void:
		if not is_instance_valid(it.n): return
		var q := a.interpolate_with(x, f)
		q.origin.y += sin(f * PI) * hop
		it.n.transform = q, 0.0, 1.0, t).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		it.fly = false
		if is_instance_valid(it.n): it.n.transform = x)


func _panel_fly(z: int, on: bool) -> void:
	var g := wreck.ghost_panel(z)
	car.add_child(g)
	var dirs := {1: Vector3(0, 0, -1), 2: Vector3(0, 0, 1), 3: Vector3(0, 0.9, -0.3), 4: Vector3(0, 0.8, 0.5)}
	var d: Vector3 = dirs.get(z, Vector3(-1 if z % 2 == 1 else 1, 0, 0)) * 0.95
	if on: g.position = d
	var tw := g.create_tween()
	tw.tween_property(g, "position", Vector3.ZERO if on else d, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not on: tw.tween_property(g, "scale", Vector3.ONE * 0.01, 0.25)
	else: g.add_to_group("montaje")
	if not on: tw.tween_callback(g.queue_free)


## Desmonta o monta varias piezas seguidas (el ayudante), ya en orden. «#motor» saca o mete el motor.
func quick(keys: Array, on: bool) -> void:
	_stop_job()
	busy = true
	_skip = false
	var g := _gen
	for k in keys:
		if k == "#motor":
			busy = false
			if on: await drop_engine()
			else: await lift_engine()
			if g != _gen: return
			busy = true
			continue
		var res := {"ok": Scrap.mount(p, k)} if on else Scrap.remove(p, k)
		if not res.ok: continue
		if res.has("find"): done.emit(k, res)
		busy = false
		_move(k, on, 0.6)
		refresh()
		busy = true
		if not _skip: await get_tree().create_timer(0.16).timeout
		if g != _gen: return
	busy = false
	refresh()
	done.emit("", {"ok": true})


## Marca la pieza elegida; si falta, dibuja su hueco
func select(k: String) -> void:
	sel = k
	if job.has("key") and job.key != k: cancel()
	_paint_sel()


func _paint_sel() -> void:
	for k in items:
		var it: Dictionary = items[k]
		var o: Material = null
		if k == sel: o = ShopProps.veil(Color(1.0, 0.38, 0.05, 0.42))
		it.n.material_overlay = o
		var gone_ := int(p.parts[k][Scrap.M]) == Scrap.ST_NONE
		if gone_:      # hueco de una pieza que falta: silueta azul
			it.n.visible = k == sel
			it.n.material_overlay = null
			it.n.material_override = ShopProps.veil(Color(0.15, 0.55, 1.0, 0.35)) if k == sel else null
			if k == sel: _to(it, it.home, it.x)
		elif it.n.material_override: it.n.material_override = null
	if wreck and not visual.solid_far:
		var z := int(sel.substr(1)) if sel.begins_with("z") else 0
		wreck.outline(z)


## Meter el motor desde un botón: al acabar avisa como cualquier otra faena
func drop_engine_ui() -> void:
	await quick(["#motor"], true)


# --- Sacar y meter el motor --------------------------------------------------------------------------------------------------
func lift_engine() -> void:
	if not Scrap.lift_engine(p): return
	await _crane_ride(true)


func drop_engine() -> void:
	if not Scrap.drop_engine(p): return
	await _crane_ride(false)


func _crane_ride(out: bool) -> void:
	_stop_job()
	busy = true
	var gen := _gen
	_skip = false
	_flip_to = 0.0
	_flip = 0.0
	var was := station
	station = "vano"
	_lift_to = 0.0
	_apply_hood()
	under.visible = true
	rig.visible = true
	var z := engine_z()
	var s := 1.0 if z < 0.0 else -1.0      # de qué lado viene la grúa
	_crane.rotation.y = PI if s > 0.0 else 0.0
	var seat := engine_seat()
	var hook := z if not sp.is_electric() else seat.origin.z
	var near := Vector3(0, 0, hook - 0.78 * s)
	var far := near - Vector3(0, 0, 1.9 * s if s > 0.0 else -2.2)
	_view(Vector3(0, 0.95, z - 0.3 * s), 1.15 if s > 0.0 else PI - 1.15, 0.30, 4.0, 52.0)
	_loop_sound("elevador_l")
	spin_.reparent(self, false)
	spin_.transform = Transform3D()
	var stand := Transform3D(Basis(), _stand_at()) * _rig_out()
	var high := seat
	high.origin.y += maxf(0.75, sp.dimensions.y * 0.62)
	var away := high
	away.origin.z -= 1.9 * s if s > 0.0 else -2.2
	var set_boom := func(y: float) -> void: _boom.rotation.x = clampf((y - 1.05) * 0.75, -0.35, 0.5)
	var rise := func(f: float) -> void:
		rig.transform = seat.interpolate_with(high, f)
		set_boom.call(0.75 + f * 0.95)
	if out:
		rig.transform = seat
		set_boom.call(0.75)
		await _t([[func(f: float) -> void: _crane.position = far.lerp(near, f), 1.1]])
		if gen != _gen: return
		await _t([[rise, 1.7]])
		if gen != _gen: return
		await _t([[func(f: float) -> void:
			_crane.position = near.lerp(far, f)
			rig.transform = high.interpolate_with(away, f), 1.3]])
		if gen != _gen: return
		_view(Vector3(2.2, 0.95, -1.6), 0.25, 0.32, 4.2, 52.0)
		await _t([[func(f: float) -> void:
			var q := away.interpolate_with(stand, f)
			q.origin.y += sin(f * PI) * 0.35
			rig.transform = q, 1.4]])
		if gen != _gen: return
	else:
		rig.transform = stand
		_crane.position = far
		set_boom.call(1.7)
		await _t([[func(f: float) -> void:
			var q := stand.interpolate_with(away, f)
			q.origin.y += sin(f * PI) * 0.35
			rig.transform = q, 1.3]])
		if gen != _gen: return
		await _t([[func(f: float) -> void:
			_crane.position = far.lerp(near, f)
			rig.transform = away.interpolate_with(high, f), 1.2]])
		if gen != _gen: return
		await _t([[func(f: float) -> void: rise.call(1.0 - f), 1.6]])
		if gen != _gen: return
		await _t([[func(f: float) -> void: _crane.position = near.lerp(far, f), 0.8]])
		if gen != _gen: return
	_park()
	_loop_sound("")
	sound("encaje")
	busy = false
	go("motor" if out else was)


func _park() -> void:
	_crane.position = Vector3(-4.2, 0, -4.4)
	_crane.rotation = Vector3(0, PI * 0.5, 0)


## Tramo de animación que se puede saltar tocando la pantalla
func _t(l: Array) -> void:
	var g := _gen
	for q in l:
		var t := 0.0
		while t < q[1] and not _skip and g == _gen:
			var f: float = t / q[1]
			q[0].call(f * f * (3.0 - 2.0 * f))
			await get_tree().process_frame
			t += get_process_delta_time()
		if g == _gen: q[0].call(1.0)


# --- Llegada del coche ----------------------------------------------------------------------------------------------------------
func arrive() -> void:
	busy = true
	_skip = false
	station = ""
	var tow: bool = p.get("how", "grua") != "rodando"
	var rest := car.transform
	var q := p
	var h := 1.05
	car.visible = false
	_view(Vector3(0, 1.1, -9.0), 0.95, 0.12, 8.0, 46.0)
	_snap()
	if tow: _build_truck()
	car.visible = true
	sound("persiana")
	var gate := func(f: float) -> void:
		_slats.scale.y = lerpf(1.0, 0.03, f)
		_slats.position.y = 3.19 * (1.0 - _slats.scale.y)
	if tow:
		_loop_sound("marcha_atras_l")
		var on_bed := func(f: float, tilt: float, slide: float, along: float) -> void:
			_truck.position = Vector3(0, 0, lerpf(-24.0, -11.4, f))
			_bed.transform = Transform3D(Basis(Vector3.RIGHT, tilt * 0.20), Vector3(0, lerpf(h, 0.20, tilt), 3.05 + slide * 1.9))
			car.global_transform = _bed.global_transform * Transform3D(Basis(), Vector3(0, 0.12, -2.55 + along))
		await _t([[func(f: float) -> void:
			on_bed.call(f, 0.0, 0.0, 0.0)
			gate.call(clampf(f * 1.6, 0, 1)), 3.6]])
		_loop_sound("elevador_l")
		await _t([[func(f: float) -> void: on_bed.call(1.0, f, f, 0.0), 1.5]])
		_view(Vector3(0, 0.9, -5.0), 0.62, 0.20, 6.5, 50.0)
		await _t([[func(f: float) -> void: on_bed.call(1.0, 1.0, 1.0, f * 2.6), 1.3]])
		var a := car.global_transform
		_view(Vector3(0, 0.7, -1.5), 0.72, 0.17, 5.0, 50.0)
		await _t([[func(f: float) -> void: car.global_transform = a.interpolate_with(rest, f), 1.8]])
		_loop_sound("camion_l")
		await _t([[func(f: float) -> void:
			_truck.position.z = lerpf(-11.4, -24.0, f)
			gate.call(1.0 - f), 1.8]])
		_truck.queue_free()
		_truck = null
	else:
		_loop_sound("camion_l")
		visual.set_lights(true)
		await _t([[func(f: float) -> void:
			car.position.z = lerpf(-16.0, 0.0, f)
			gate.call(clampf(f * 3.0, 0, 1)), 3.6], [func(f: float) -> void: gate.call(1.0 - f), 1.2]])
		visual.set_lights(false)
	_loop_sound("")
	gate.call(0.0)
	car.transform = rest
	q.where = "taller"
	SaveGame.save_game()
	busy = false
	arrived.emit()


func _build_truck() -> void:
	_truck = Node3D.new()
	add_child(_truck)
	_truck.add_child(ShopProps.piece("taller", "camion"))
	_bed = Node3D.new()
	_truck.add_child(_bed)
	_bed.add_child(ShopProps.piece("taller", "plataforma"))
	var sh := MeshInstance3D.new()
	var qm := PlaneMesh.new()
	qm.size = Vector2(3.6, 9.4)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _soft()
	sm.albedo_color = Color(0, 0, 0, 0.75)
	qm.material = sm
	sh.mesh = qm
	sh.position = Vector3(0, 0.012, -0.4)
	_truck.add_child(sh)
	for z in [-3.05, 1.75]: for x in [-0.95, 0.95]:
		var w := ShopProps.piece("taller", "camion_rueda")
		w.position = Vector3(x, 0.485, z)
		_truck.add_child(w)


# --- Llave de contacto ---------------------------------------------------------------------------------------------------------------
func crank(r: Dictionary) -> void:
	sound(r.snd)
	_shake = 0.9 if r.crank else 0.0
	if not r.ok or sp.is_electric(): return
	_shake = 2.6
	exhaust(_smoke, r, car.global_position + Vector3(0.4, 0.28, float(wreck.pan.bz[1])))


## Humo del escape: el color delata la avería
static func exhaust(e: CPUParticles3D, r: Dictionary, at: Vector3) -> void:
	var c := Color(0.75, 0.75, 0.75, 0.10)
	for s in r.sym:
		if s[0] == "humo_azul": c = Color(0.45, 0.55, 0.85, 0.45)
		elif s[0] == "humo_blanco": c = Color(0.95, 0.95, 0.95, 0.5)
	e.color = c
	e.gravity = Vector3(0, 0.5, 0)
	e.direction = Vector3(0, 0.1, 1)
	e.initial_velocity_min = 0.5
	e.initial_velocity_max = 1.1
	e.scale_amount_min = 0.8
	e.scale_amount_max = 2.2
	e.global_position = at
	e.emitting = true
	e.get_tree().create_timer(2.4).timeout.connect(func() -> void: if is_instance_valid(e): e.emitting = false)


# --- Chapa y pintura ------------------------------------------------------------------------------------------------------------------
var only_zone := 0

func set_tool(t: String) -> void:
	if t != "" and job.has("key"): _stop_job()
	tool = t
	_fill_t = 0.0
	_loop_sound("")
	_spray.emitting = false
	if wreck == null or visual.solid_far: return
	wreck.aim(Vector3(0, -9, 0), 0.0)
	var st: int = TOOLS[t][0] if t != "" else -1
	wreck.mark(only_zone, st, 1.0 if st >= 0 else 0.0)
	_dent_marks()


func radius() -> float:
	var r: float = TOOLS[tool][1]
	if tool == "agua" and Scrap.has_tool("lavadora"): r *= 1.8
	elif tool == "lija" and Scrap.has_tool("lijadora"): r *= 1.8
	elif tool in ["imprimacion", "pintura"] and Scrap.has_tool("cabina"): r *= 1.7
	return r


func _dent_marks() -> void:
	for n in get_tree().get_nodes_in_group("bollos"): n.queue_free()
	if tool != "masilla" or car == null: return
	for d in p.body.dents:
		if not Scrap.zone_state(p, int(d[8])).here: continue
		var r := Sprite3D.new()
		r.texture = _ring()
		r.pixel_size = 0.0032
		r.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		r.modulate = HEAT
		r.no_depth_test = false
		r.position = Vector3(d[0], d[1], d[2]) - Vector3(d[4], d[5], d[6]).normalized() * 0.06
		r.add_to_group("bollos")
		car.add_child(r)


func _ray(at: Vector2) -> Dictionary:
	return wreck.pick(cam.project_ray_origin(at), cam.project_ray_normal(at)) if wreck and not visual.solid_far else {}


func _use(at: Vector2, dt: float) -> void:
	var h := _ray(at)
	if h.is_empty() or h.zone == 0:
		_spray.emitting = false
		_last = {}
		return
	var z: int = h.zone
	var st := Scrap.zone_state(p, z)
	if tool == "masilla" or tool == "soldar":
		_fix_at(h, dt, st)
		return
	var a: Array = TOOLS[tool]
	var layer: int = a[0]
	if layer >= 1 and not Scrap.pay_step(p, z, layer):
		say.emit("No te llega el dinero para el material")
		_drag = false
		return
	if layer >= 2 and (st.dents > 0 or st.hole > 0.0 or st.bent):
		_nag("Antes hay que quitar " + ("las abolladuras" if st.dents > 0 else ("la chapa picada" if st.hole > 0.0 else "el golpe en la bancada")))
		return
	if layer >= 1 and float(st.cov[layer - 1]) < 0.05 and not (layer == 3 and st.base == 1): _nag(["", "Primero lava la chapa", "Primero lija", "Primero da la imprimación"][layer])
	var r := radius()
	_loop_sound(a[3])
	var steps := 1
	var from: Vector3 = h.pos
	if not _last.is_empty() and _last.pos.distance_to(h.pos) < 0.9:
		from = _last.pos
		steps = clampi(int(from.distance_to(h.pos) / (r * 0.45)), 1, 10)
	var got := 0
	for i in steps: got += wreck.stroke(from.lerp(h.pos, float(i + 1) / steps), h.normal, layer, r, float(a[2]) * dt * 2.4 + 0.10, z)
	_last = h
	wreck.aim(h.pos, r)
	_spray.color = Color(CarVisual.PAINTS[int(p.paint)][1], 0.35) if tool == "pintura" else a[4]
	var w: Vector3 = car.global_transform * (h.pos + h.normal * 0.03)
	_spray.global_position = w
	_spray.direction = h.normal
	_spray.initial_velocity_min = 0.6
	_spray.initial_velocity_max = 1.6
	_spray.emitting = true
	_emit_t += dt
	if _emit_t > 0.25:
		_emit_t = 0.0
		_commit()


var _nag_t := 0.0
func _nag(t: String) -> void:
	if _nag_t > 0.0: return
	_nag_t = 2.0
	say.emit(t)


func _commit() -> void:
	var fin := wreck.commit()
	for f in fin:
		if f[1] == 3: Scrap.set_finish(p, f[0], 0.99 if Scrap.has_tool("cabina") else 0.93)
	if fin.size():
		p.itv = false
		wreck.refresh()
	changed.emit()


func _fix_at(h: Dictionary, dt: float, st: Dictionary) -> void:
	if tool == "soldar":
		if st.hole <= 0.0: return
		_fill_t += dt / 1.8
		_loop_sound("soldar_l")
		_spray.color = Color(1.0, 0.75, 0.3, 0.9)
		_spray.global_position = car.global_transform * (h.pos + h.normal * 0.02)
		_spray.emitting = true
		if _fill_t >= 1.0:
			_fill_t = 0.0
			_loop_sound("")
			_spray.emitting = false
			if not Scrap.weld(p, h.zone): say.emit("No te llega el dinero para la chapa")
			wreck.refresh()
			changed.emit()
		return
	var best := -1
	var bd := INF
	for i in p.body.dents.size():
		var d: Array = p.body.dents[i]
		var e: float = Vector3(d[0], d[1], d[2]).distance_to(h.pos) / float(d[3])
		if e < 1.25 and e < bd:
			bd = e
			best = i
	if best < 0:
		_fill_t = 0.0
		return
	var was := int(_fill_t * 3.0)
	_fill_t += dt / 0.9
	if int(_fill_t * 3.0) != was: sound("martillo")
	if _fill_t < 1.0: return
	_fill_t = 0.0
	if Scrap.fix_dent(p, best):
		wreck.refresh()
		_dent_marks()
	else: say.emit("No te llega el dinero para la masilla")
	changed.emit()


# --- Entrada ----------------------------------------------------------------------------------------------------------------------------
func input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP: dist *= 0.92
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: dist *= 1.08
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if busy:
				if ev.pressed: _skip = true
				return
			if ev.pressed:
				_press = ev.position
				_moved = 0.0
				if tool != "": _drag = not _ray(ev.position).is_empty()
				elif job.has("key"): _hold = _near_bolt(ev.position)
			else:
				if _drag:
					_drag = false
					_last = {}
					_loop_sound("")
					_spray.emitting = false
					_commit()
					wreck.save_mask()
					SaveGame.save_game()
				elif _hold: _hold = false
				elif _moved < 10.0: _tap(ev.position)
	elif ev is InputEventMouseMotion:
		if _drag: _press = ev.position
		elif not _hold and ev.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
			_moved += ev.relative.length()
			yaw -= ev.relative.x * 0.006 * (0.6 if station == "interior" else 1.0)
			pitch += ev.relative.y * 0.0042
			pitch = clampf(pitch, -0.95, 0.25) if station == "elevador" else clampf(pitch, -0.35 if station == "motor" or station == "interior" else 0.02, 1.25)
	elif ev is InputEventMagnifyGesture: dist /= ev.factor
	dist = clampf(dist, 0.5, 5.2)


func _near_bolt(at: Vector2) -> bool:
	for i in _bolts.size():
		if i == int(job.i) and cam.unproject_position(_bolts[i].global_position).distance_to(at) < 70.0: return true
	return false


## Qué pieza hay debajo del dedo
func _tap(at: Vector2) -> void:
	var o := cam.project_ray_origin(at)
	var d := cam.project_ray_normal(at)
	var best := INF
	var key := ""
	for k in items:
		var it: Dictionary = items[k]
		if not it.n.visible or not it.n.is_visible_in_tree() or it.n.mesh == null: continue
		var inv: Transform3D = it.n.global_transform.affine_inverse()
		var lo := inv * o
		var ld := inv.basis * d
		if not it.n.mesh.get_aabb().grow(0.01).intersects_ray(lo, ld): continue
		if not it.has("tri"): it.tri = it.n.mesh.generate_triangle_mesh()
		var h: Dictionary = it.tri.intersect_ray(lo, ld.normalized())
		if h.is_empty(): continue
		var e: float = (it.n.global_transform * (h.position as Vector3)).distance_to(o)
		if e < best:
			best = e
			key = k
	if station != "motor" or p.engine == "coche":
		for i in 4:
			if visual.solid_far: break
			var c: String = CarParts.C4[i]
			var hp: Vector3 = visual.hubs[i].global_position
			var t := (hp - o).dot(d)
			if t <= 0.0 or t > best or (o + d * t).distance_to(hp) > sp.wheel_radius * 0.95: continue
			if Scrap.on(p, "llanta_" + c):
				best = t
				key = "llanta_" + c
			elif (o + d * t).distance_to(hp) < 0.2: key = "pinza_" + c if Scrap.on(p, "pinza_" + c) else "disco_" + c
		var h := _ray(at)
		if not h.is_empty() and h.zone > 0 and not station in ["elevador", "interior"]:
			var e: float = (car.global_transform * (h.pos as Vector3)).distance_to(o)
			if e < best and not (station == "vano" and h.zone == bay_zone()): key = "z%d" % h.zone
	if key != "": tapped.emit(key)


# --- Fotograma ------------------------------------------------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	if car == null:
		_camera(dt)
		return
	_nag_t -= dt
	_work(dt)
	if _drag and tool != "": _use(_press, dt)
	var l0 := lift
	lift = move_toward(lift, _lift_to, dt * 0.75)
	if l0 != lift:
		if not _loop_n in ["carraca_l", "impacto_l"]: _loop_sound("elevador_l" if lift != _lift_to else "")
	if not busy:
		car.position.y = lift * LIFT_H
		if _shake > 0.0:
			_shake -= dt
			car.position.y += sin(Time.get_ticks_msec() * 0.09) * 0.0016
			car.rotation.z = sin(Time.get_ticks_msec() * 0.05) * 0.0012 if _shake > 0.0 else 0.0
	for a in _arms: a.position.y = 0.24 + lift * LIFT_H - (0.10 if lift < 0.01 else 0.0)
	if visual.hubs.size() == 4 and not busy:
		for i in 4:      # con el coche en alto las ruedas cuelgan
			var w := car.wheels[i]
			w.compression = lerpf(w.preload_comp, w.preload_comp - 0.075, clampf(lift * 6.0, 0, 1))
		for k in items:
			if items[k].has("hub") and items[k].at == "home" and not items[k].get("fly", false): items[k].n.position.y = items[k].x.origin.y + visual.hubs[items[k].hub].position.y
	if absf(_flip - _flip_to) > 0.001:
		_flip = move_toward(_flip, _flip_to, dt * 3.2)
		if p.engine != "coche" and not busy: spin_.transform = Transform3D(Basis(Vector3.BACK, _flip), _stand_at())
	elif p.engine != "coche" and not busy and rig:
		var t := _rig_out()
		rig.position.z = lerpf(rig.position.z, t.origin.z, 1.0 - exp(-5.0 * dt))
	var h0 := _hood_a
	_hood_a = move_toward(_hood_a, _hood_to, dt * 1.6)
	if _hood:
		_hood.rotation.x = smoothstep(0.0, 1.0, _hood_a) * (1.05 if _hood_z == 3 else -1.45)
		if h0 > 0.0 and _hood_a == 0.0: _apply_hood()
	_camera(dt)


func _camera(dt: float) -> void:
	var k := 1.0 - exp(-7.0 * dt) if dt > 0.0 else 1.0
	_c[0] = (_c[0] as Vector3).lerp(target, k)
	_c[1] = lerpf(_c[1], yaw, k)
	_c[2] = lerpf(_c[2], pitch, k)
	_c[3] = lerpf(_c[3], dist, k)
	_c[4] = lerpf(_c[4], fov, k)
	_shift = lerpf(_shift, shift, k)
	_up = lerpf(_up, up, k)
	var t: Vector3 = _c[0]
	var v := Vector3(sin(_c[1]) * cos(_c[2]), sin(_c[2]), -cos(_c[1]) * cos(_c[2]))
	var at := t + v * float(_c[3])
	if not busy:      # sin atravesar las paredes
		var f := 1.0
		for i in 3:
			var lo: float = [-5.2, 0.22, -6.1][i]
			var hi: float = [5.75, 4.05, 5.75][i]
			if at[i] < lo: f = minf(f, (lo - t[i]) / (at[i] - t[i]))
			elif at[i] > hi: f = minf(f, (hi - t[i]) / (at[i] - t[i]))
		at = t + (at - t) * clampf(f, 0.1, 1.0)
	cam.position = at
	cam.look_at(t, Vector3.UP)
	cam.fov = _c[4]
	var span := tan(deg_to_rad(cam.fov * 0.5)) * at.distance_to(t)
	var asp := get_viewport().get_visible_rect().size.aspect()
	cam.h_offset = -_shift * 0.5 * span * asp * 0.98
	cam.v_offset = -_up * 0.5 * span
