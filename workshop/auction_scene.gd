class_name AuctionScene
extends Node3D
## La sala de subastas: el coche en la tarima que gira, la pantalla con la puja, el subastador en su atril, la mesa de los teléfonos y el
## público, que levanta la paleta cuando puja. La cámara mira desde las butacas.
const SEATS := [[5.6, 13], [6.7, 15], [7.8, 17], [8.9, 19]]      ## filas: radio y butacas
const DESK := Vector3(4.5, 0.0, 5.3)
const PODIUM := Vector3(-5.5, 0.0, 1.5)
var car: VehicleBody
var visual: CarVisual
var lot := {}
var cam: Camera3D
var yaw := 0.10
var pitch := 0.13
var dist := 10.4
var shift := 0.0
var up := 0.0
var _y := 0.10
var _p := 0.13
var _d := 11.5
var _shift := 0.0
var _up := 0.0
var _turn := 0.6                ## giro de la tarima
var _table: MeshInstance3D
var _folk: Array[People.Person] = []
var _mm: Array[MultiMesh] = []
var _seat := {}                 ## nombre -> quién es en la sala
var _hold := {}                 ## persona -> segundos que le quedan con el brazo en alto
var _clap := 0.0
var _host: People.Person
var _paddles: Array[Node3D] = []
var _mine: Node3D
var _lift := -1.1
var _tag: Label3D
var _tag_t := 0.0
var _head: Label3D
var _num: Label3D
var _sub: Label3D
var _lights: Array[Light3D] = []
var _dim := 0.0
var _talk: AudioStreamPlayer
var _hit: AudioStreamPlayer
var _hum: AudioStreamPlayer
var _queue := []                ## lo que le queda por decir
var _t := 0.0


func _ready() -> void:
	var low := Lite.on()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/studio.gdshader")
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if low else Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.004, 0.004, 0.006)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.55, 0.52)
	env.ambient_light_energy = 0.62 if not low else 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.6
	env.glow_enabled = not low
	env.glow_intensity = 0.35
	env.ssao_enabled = bool(Settings.gfx("ssao"))
	env.ssr_enabled = bool(Settings.gfx("ssr")) and RenderingServer.get_current_rendering_method() != "gl_compatibility"
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_room()
	_spots()
	_people()
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.1
	cam.far = 60.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	_mine = _paddle("27")
	_mine.rotation = Vector3(-0.10, 0.0, -0.10)
	_mine.scale = Vector3.ONE * 0.8
	cam.add_child(_mine)
	for i in 3:
		var a := AudioStreamPlayer.new()
		add_child(a)
		if i == 0: _talk = a
		elif i == 1: _hit = a
		else: _hum = a
	_hum.stream = load("res://assets/auction/murmullo.ogg")
	(_hum.stream as AudioStreamOggVorbis).loop = true
	_hum.volume_db = -19.0
	_hum.play()
	_talk.finished.connect(_next_word)
	Packs.arrived.connect(func(k: String) -> void: if car and k == Packs.car(car.spec.id) and visual.solid_far: show_lot(lot, true))


# --- La sala -----------------------------------------------------------------------------------------------------------------
static func _mat(c: Color, rough := 0.8, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


func _box(sz: Vector3, at: Vector3, m: Material, deg := 0.0, to: Node = null) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	b.material = m
	return _mesh(b, at, deg, to)


func _mesh(b: Mesh, at: Vector3, deg := 0.0, to: Node = null) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = b
	i.position = at
	i.rotation.y = deg_to_rad(deg)
	(to if to else self).add_child(i)
	return i


func _disc(r: float, h: float, at: Vector3, m: Material, r2 := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r if r2 < 0.0 else r2
	c.height = h
	c.radial_segments = 40 if Lite.on() else 96
	c.rings = 1
	c.material = m
	return _mesh(c, at)


func _room() -> void:
	var wood := _mat(Color(0.115, 0.062, 0.036), 0.42)
	var dark := _mat(Color(0.030, 0.028, 0.032), 0.55)
	var gold := _mat(Color(0.78, 0.56, 0.26), 0.32, 0.9)
	var wall := _mat(Color(0.085, 0.040, 0.044), 0.9)
	# suelo de moqueta
	var carpet := _mat(Color(0.16, 0.030, 0.040), 0.96)
	var nz := load("res://assets/tex/noise.png") as Texture2D
	carpet.albedo_texture = nz
	carpet.uv1_triplanar = true
	carpet.uv1_scale = Vector3.ONE * 0.9
	carpet.albedo_color = Color(0.30, 0.052, 0.070)
	_box(Vector3(34, 0.1, 34), Vector3(0, -0.05, -5), carpet)
	# paredes con paneles, zócalo y listón dorado
	for q in [[Vector3(0, 4.2, 8.6), 34.0, 0.0], [Vector3(-15.0, 4.2, -5), 34.0, 90.0], [Vector3(15.0, 4.2, -5), 34.0, 90.0], [Vector3(0, 4.2, -21.0), 34.0, 0.0]]:
		_box(Vector3(q[1], 8.6, 0.3), q[0], wall, q[2])
	for x: float in [-14.80, 14.80]:
		_box(Vector3(0.10, 1.15, 34), Vector3(x, 0.57, -5), wood)
		_box(Vector3(0.14, 0.05, 34), Vector3(x, 1.17, -5), gold)
		for k in 6:
			var z := 5.6 - k * 4.4
			_box(Vector3(0.08, 4.4, 2.6), Vector3(x, 3.9, z), dark)
			_box(Vector3(0.12, 0.42, 0.16), Vector3(x * 0.99, 3.3, z), _mat(Color(1.0, 0.70, 0.40), 0.5, 0.0, 5.0))
			_box(Vector3(0.16, 0.06, 0.24), Vector3(x * 0.99, 3.06, z), gold)
	_box(Vector3(34, 0.2, 34), Vector3(0, 8.4, -5), dark)
	# telón en pliegues
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 90 if Lite.on() else 300
	for i in n + 1:
		var x := lerpf(-14.6, 14.6, float(i) / n)
		var z := 7.55 + 0.17 * sin(x * 7.3) + 0.07 * sin(x * 17.1 + 1.0)
		var nr := Vector3(0.17 * 7.3 * cos(x * 7.3) + 0.07 * 17.1 * cos(x * 17.1 + 1.0), 0, -1).normalized()
		for y in [0.0, 7.4]:
			st.set_normal(nr)
			st.add_vertex(Vector3(x, y, z))
	for i in n:
		var a := i * 2
		for k in [a, a + 1, a + 2, a + 2, a + 1, a + 3]: st.add_index(k)
	var cloth := _mat(Color(0.30, 0.018, 0.034), 0.82)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cm := st.commit()
	cm.surface_set_material(0, cloth)
	_mesh(cm, Vector3.ZERO)
	_box(Vector3(29.6, 0.9, 0.5), Vector3(0, 7.4, 7.3), cloth)
	# escenario y tarima giratoria
	_box(Vector3(21, 0.34, 9.0), Vector3(0, 0.17, 3.9), wood)
	_box(Vector3(21.06, 0.05, 9.06), Vector3(0, 0.34, 3.9), dark)
	_disc(4.15, 0.34, Vector3(0, 0.17, 0), wood)
	_disc(4.18, 0.03, Vector3(0, 0.355, 0), gold)
	_disc(3.95, 0.10, Vector3(0, 0.40, 0), _mat(Color(1.0, 0.72, 0.38), 0.5, 0.0, 2.6), 3.95)
	var top := _mat(Color(0.055, 0.056, 0.062), 0.22, 0.1)
	_table = _disc(3.9, 0.10, Vector3(0, 0.43, 0), top)
	for k in 24:      # rayos en el borde: que se vea girar
		var a := TAU * k / 24.0
		_box(Vector3(0.05, 0.012, 0.34), Vector3(sin(a) * 3.62, 0.052, cos(a) * 3.62), gold, rad_to_deg(a), _table)
	# pantalla
	_box(Vector3(9.4, 3.7, 0.22), Vector3(0, 4.35, 7.0), dark)
	_box(Vector3(9.1, 3.4, 0.06), Vector3(0, 4.35, 6.88), _mat(Color(0.020, 0.040, 0.085), 0.4, 0.0, 1.3))
	_box(Vector3(9.1, 0.07, 0.08), Vector3(0, 2.72, 6.85), _mat(Kit.ACC, 0.4, 0.0, 2.5))
	_head = ShopScene.sign_text("", Vector3(0, 5.45, 6.80), 0.0046, Color(0.86, 0.90, 0.96))
	_num = ShopScene.sign_text("", Vector3(0, 4.35, 6.80), 0.0118, Color(1.3, 1.25, 1.15))
	_sub = ShopScene.sign_text("", Vector3(0, 3.25, 6.80), 0.0046, Kit.ACC * 1.3)
	for l: Label3D in [_head, _num, _sub]: add_child(l)
	# atril
	_box(Vector3(0.95, 1.12, 0.55), PODIUM + Vector3(0, 0.90, -0.62), wood)
	_box(Vector3(1.10, 0.06, 0.70), PODIUM + Vector3(0, 1.48, -0.62), gold)
	_box(Vector3(0.62, 0.40, 0.03), PODIUM + Vector3(0, 0.98, -0.91), _mat(Kit.ACC, 0.4, 0.0, 0.9))
	add_child(ShopScene.sign_text("V", PODIUM + Vector3(0, 0.98, -0.94), 0.0032, Color(0.05, 0.04, 0.04)))
	# mesa de los teléfonos
	_box(Vector3(4.4, 0.08, 0.8), DESK + Vector3(0, 1.10, -0.55), wood)
	_box(Vector3(4.4, 0.72, 0.05), DESK + Vector3(0, 0.71, -0.92), dark)
	for k in 3: _box(Vector3(0.26, 0.07, 0.20), DESK + Vector3(-1.4 + 1.4 * k, 1.17, -0.62), dark)
	# vigas de los focos
	for z: float in [-5.2, 1.8]:
		for y: float in [7.35, 7.75]: _box(Vector3(26, 0.05, 0.05), Vector3(0, y, z), dark)
		for k in 26: _box(Vector3(0.03, 0.55, 0.03), Vector3(-12.5 + k, 7.55, z), dark).rotation.z = 0.8 if k % 2 == 0 else -0.8
	# butacas
	var xf := _seats()
	for q in [[Vector3(0.50, 0.09, 0.46), Vector3(0, 0.44, 0.0), 0.0], [Vector3(0.50, 0.52, 0.08), Vector3(0, 0.74, 0.25), 0.16], [Vector3(0.40, 0.40, 0.34), Vector3(0, 0.20, 0.02), 0.0]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var b := BoxMesh.new()
		b.size = q[0]
		b.material = _mat(Color(0.065, 0.060, 0.070) if q[0].y > 0.3 and q[0].y < 0.45 else Color(0.20, 0.028, 0.040), 0.85)
		mm.mesh = b
		mm.instance_count = xf.size()
		for i in xf.size(): mm.set_instance_transform(i, xf[i] * Transform3D(Basis(Vector3.RIGHT, q[2]), q[1]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)


## Butacas en arco, mirando a la tarima, con un pasillo en medio
func _seats() -> Array:
	var l := []
	for r in SEATS:
		var n: int = r[1]
		for k in n:
			var a := (k - (n - 1) * 0.5) * 0.66 / float(r[0])
			if absf(a) * float(r[0]) < 0.55: continue
			l.append(Transform3D(Basis(Vector3.UP, a + PI), Vector3(sin(a) * r[0], 0, -cos(a) * r[0])))
	return l


func _spots() -> void:
	var low := Lite.on()
	for q in [[Vector3(-4.6, 7.4, -5.2), Vector3(0, 0.7, 0), 95.0, 21.0, Color(1.0, 0.91, 0.78), true], [Vector3(4.6, 7.4, -5.2), Vector3(0, 0.7, 0), 80.0, 21.0, Color(0.84, 0.91, 1.0), false], [Vector3(0, 7.4, 1.8), Vector3(0, 0.6, 0.2), 60.0, 30.0, Color(1.0, 0.95, 0.88), false],
			[Vector3(-7.4, 7.4, -5.2), PODIUM + Vector3(0, 1.4, 0), 42.0, 13.0, Color(1.0, 0.88, 0.70), false], [Vector3(6.2, 7.4, -5.2), DESK + Vector3(0, 1.2, 0), 60.0, 13.0, Color(1.0, 0.88, 0.70), false]]:
		var s := SpotLight3D.new()
		s.position = q[0]
		add_child(s)
		s.look_at(q[1], Vector3.UP if absf(q[0].x) > 0.1 else Vector3.RIGHT)
		s.light_energy = q[2]
		s.set_meta("e", q[2])
		s.spot_range = 15.0
		s.spot_angle = q[3]
		s.spot_angle_attenuation = 0.7
		s.light_color = q[4]
		s.shadow_enabled = q[5] and not low
		s.shadow_blur = 1.6
		s.light_size = 0.12 if int(Settings.data.quality) >= 2 else 0.0
		_lights.append(s)
		var b := _box(Vector3(0.30, 0.42, 0.30), q[0], _mat(Color(0.02, 0.02, 0.022), 0.5))
		b.rotation = s.rotation + Vector3(PI * 0.5, 0, 0)
		if low: continue
		var len_: float = (q[1] - q[0]).length() * 0.85
		var c := CylinderMesh.new()
		c.top_radius = 0.12
		c.bottom_radius = tan(deg_to_rad(float(q[3]) * 0.8)) * len_
		c.height = len_
		c.radial_segments = 40
		c.cap_top = false
		c.cap_bottom = false
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/beam.gdshader")
		m.set_shader_parameter("color", Vector3(q[4].r, q[4].g, q[4].b))
		m.set_shader_parameter("power", 0.055)
		c.material = m
		var i := MeshInstance3D.new()
		i.mesh = c
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(i)
		i.rotation.x = PI * 0.5
		i.position.z = -len_ * 0.5


	for q in [[Vector3(-1.0, 3.0, -5.0), 2.6, 9.0, Color(1.0, 0.95, 0.90)], [Vector3(3.5, 6.2, -10.5), 3.2, 11.0, Color(1.0, 0.80, 0.60)], [Vector3(-4.5, 6.2, -9.5), 3.2, 11.0, Color(1.0, 0.80, 0.60)]]:
		var f := OmniLight3D.new()      # relleno para los costados del coche, y las lámparas de sala
		f.position = q[0]
		f.light_energy = q[1]
		f.omni_range = q[2]
		f.light_color = q[3]
		f.light_specular = 0.2
		add_child(f)


# --- El público ----------------------------------------------------------------------------------------------------------------
func _people() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = Auction.edition() + 5
	for k in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = People._body(k)
		mm.mesh.surface_set_material(0, Track._shader("person", {"shoulder": (0.172 if k == 1 else 0.198) * 1.02}))
		mm.instance_count = 48
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-15, 0, -14), Vector3(30, 3, 20))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Lite.on() else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
		_mm.append(mm)
	var seats := _seats()
	var full := 0.42 if Lite.on() else 0.80
	var cast := Auction.CAST.filter(func(c: Array) -> bool: return c[1] == "sala").map(func(c: Array) -> String: return c[0])
	# los que pujan, repartidos por las dos primeras filas, donde se les ve
	var near := range(seats.size())
	near.sort_custom(func(a: int, b: int) -> bool: return _far(seats[a].origin) < _far(seats[b].origin))
	for i in seats.size():
		var who := ""
		if near.find(i) < cast.size(): who = cast[(near.find(i) * 5) % cast.size()]
		if who == "" and g.randf() > full: continue
		var w := _person(g, seats[i].origin, seats[i].basis.get_euler().y, 4)
		if who != "": _seat[who] = w
		if who in ["Doña Remedios", "La baronesa de Lirio", "Kenia Duarte", "Ingrid"]: w.kind = 1
		elif who != "" and w.kind == 1: w.kind = 0
	_host = _person(g, PODIUM + Vector3(0, 0.36, 0.05), 0.0, 0)
	_host.kind = 0
	_host.col = Color(0.07, 0.08, 0.12, 0.25)
	_host.look = 3.0 + 8.0 * 4
	for k in 3:
		var w := _person(g, DESK + Vector3(-1.4 + 1.4 * k, 0.36, 0.0), g.randf_range(-0.2, 0.2), 7)
		w.kind = [1, 0, 1][k]
		w.col = Color(0.09, 0.10, 0.14, g.randf())
		if k < 2: _seat[["Teléfono 2", "Teléfono 4"][k]] = w
	_tag = ShopScene.sign_text("", Vector3.ZERO, 0.00125, Color.WHITE)
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.outline_size = 26
	_tag.outline_modulate = Color(0, 0, 0, 0.8)
	add_child(_tag)
	for i in 4:
		var p := _paddle(str(11 + i * 17))
		p.hide()
		add_child(p)
		_paddles.append(p)


## Qué butacas quedan mejor a la vista, con el panel tapando la izquierda
static func _far(p: Vector3) -> float: return absf(p.x + 0.3) * (1.0 if p.z > -6.2 else 1.35) + (0.0 if p.z > -6.0 else 0.8 if p.z > -6.9 else 9.0)


func _person(g: RandomNumberGenerator, at: Vector3, yaw_: float, pose: int) -> People.Person:
	var w := People.Person.new()
	w.kind = [0, 1, 2, 0, 1][g.randi() % 5]      # aquí nadie viene con gorra y mochila
	w.size = g.randf_range(0.95, 1.04) * (0.96 if w.kind == 1 else 1.0)
	w.col = People.TOPS[g.randi() % People.TOPS.size()].darkened(0.25)
	w.col.a = g.randf()
	w.look = float(g.randi() % 6) + 8.0 * float(g.randi() % 5)
	w.pos = at
	w.yaw = yaw_
	w.pose = pose
	w.usual = pose
	w.phase = g.randf() * TAU
	_folk.append(w)
	return w


## Paleta numerada; el origen está en la mano
func _paddle(n: String) -> Node3D:
	var p := Node3D.new()
	_box(Vector3(0.025, 0.20, 0.012), Vector3(0, 0.06, 0), _mat(Color(0.35, 0.24, 0.14), 0.6), 0.0, p)
	_box(Vector3(0.24, 0.24, 0.012), Vector3(0, 0.27, 0), _mat(Color(0.93, 0.91, 0.86), 0.7), 0.0, p)
	for s in [-1.0, 1.0]:
		var l := ShopScene.sign_text(n, Vector3(0, 0.27, 0.009 * s), 0.0014, Color(0.10, 0.09, 0.09))
		l.rotation.y = 0.0 if s > 0.0 else PI
		p.add_child(l)
	return p


func _paint() -> void:
	var buf: Array = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for w in _folk:
		var c := cos(w.yaw) * w.size
		var s := sin(w.yaw) * w.size
		buf[w.kind].append_array([c, 0.0, s, w.pos.x, 0.0, w.size, 0.0, w.pos.y, -s, 0.0, c, w.pos.z, w.col.r, w.col.g, w.col.b, w.col.a, w.phase, 0.0, w.look, float(w.pose)])
	for k in 4:
		var n: int = mini(buf[k].size() / 20, _mm[k].instance_count)
		buf[k].resize(_mm[k].instance_count * 20)
		_mm[k].buffer = buf[k]
		_mm[k].visible_instance_count = n


# --- El lote ---------------------------------------------------------------------------------------------------------------------
func show_lot(o: Dictionary, force := false) -> void:
	if car and not force and lot.get("seed", 0) == o.seed and lot.get("i", 0) == o.i:
		lot = o
		return
	lot = o
	_dim = 0.0
	_hold.clear()
	_tag_t = 0.0
	_clap = 0.0
	if car: car.queue_free()
	var sp := VehicleSpec.load_id(o.car.id)
	car = VehicleBody.new()
	car.setup(sp)
	car.freeze = true
	add_child(car)
	visual = CarVisual.new()
	car.add_child(visual)
	visual.setup(car, Look.of_car(o.car), true)
	visual.set_lights(true)
	for q in visual.headlights: q.visible = false
	if visual.head_mat: visual.head_mat.emission_energy_multiplier = 2.0
	visual._brake_glow.visible = false
	visual.showroom = true
	car.place(Transform3D(Basis(), Vector3(0, 0.485, 0)), 0.0)
	car.set_physics_process(false)
	Packs.ask(Packs.car(o.car.id))


func board(head: String, num: String, sub: String, col := Color.WHITE) -> void:
	_head.text = head
	_head.pixel_size = 0.0046 * clampf(34.0 / maxf(head.length(), 1.0), 0.55, 1.0)
	_num.text = num
	_num.modulate = Color(col.r * 1.3, col.g * 1.25, col.b * 1.15)
	_sub.text = sub
	_sub.pixel_size = 0.0046 * clampf(38.0 / maxf(sub.length(), 1.0), 0.55, 1.0)


## Alguien puja: brazo arriba, paleta y su nombre encima
func raise(who: String, n: int) -> void:
	if who == "Tú":
		_mine.set_meta("t", 1.3)
		return
	var w: People.Person = _seat.get(who)
	if w == null: return
	_hold[w] = 1.5
	_tag.text = Loc.f("%s\n%s", [who, Career.fmt(n)])
	_tag.position = w.pos + Vector3(0, 2.28 if w.usual == 4 else 2.75, 0)
	_tag.pixel_size = 0.00125 if w.usual == 4 else 0.0026
	_tag_t = 1.7


func clap() -> void:
	_clap = 2.6
	_hit.stream = load("res://assets/auction/aplauso.ogg")
	_hit.volume_db = -9.0
	_hit.play()


func hammer() -> void:
	_hold[_host] = 0.35
	_hit.stream = load("res://assets/auction/martillo.ogg")
	_hit.volume_db = -3.0
	_hit.play()


# --- La voz ----------------------------------------------------------------------------------------------------------------------
## Un número hasta mil millones, en las piezas grabadas
static func words(n: int) -> Array:
	var tri := func(k: int, short: bool) -> Array:      # short: delante de «mil» y de «millones»
		var r := []
		if k == 100: return ["cien"]
		if k > 100: r.append("ciento" if k < 200 else str(k / 100 * 100))
		k %= 100
		if k == 0: return r
		if k < 30: return r + ["un" if short and k == 1 else "21m" if short and k == 21 else str(k)]
		r.append(str(k / 10 * 10))
		if k % 10: r += ["y", "un" if short and k % 10 == 1 else str(k % 10)]
		return r
	var o := []
	var m := n / 1000000
	if m > 0: o += ["un", "millon"] if m == 1 else (tri.call(m, true) as Array) + ["millones"]
	var k := n / 1000 % 1000
	if k > 0: o += ["mil"] if k == 1 else (tri.call(k, true) as Array) + ["mil"]
	return o + (tri.call(n % 1000, false) as Array)


## Dice algo; lo que estuviera diciendo se corta. Los números van por piezas.
func say(what: Array) -> void:
	_queue = []
	for x in what:
		if x is int: _queue += words(x).map(func(p: String) -> String: return "n_" + p)
		else: _queue.append("v_" + String(x))
	_next_word()


func speaking() -> bool: return _queue.size() > 0 or _talk.playing


func _next_word() -> void:
	if _queue.is_empty(): return
	var k: String = _queue.pop_front()
	_talk.stream = load("res://assets/auction/%s.ogg" % k)
	_talk.play()


# --- Cámara ------------------------------------------------------------------------------------------------------------------------
func frame(f: float, u := 0.0, _far := 0.0) -> void:
	shift = f
	up = u


func input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw = clampf(yaw - ev.relative.x * 0.004, -0.85, 0.85)
		pitch = clampf(pitch + ev.relative.y * 0.003, 0.05, 0.45)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP: dist *= 0.94
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: dist *= 1.06
	elif ev is InputEventMagnifyGesture: dist /= ev.factor
	dist = clampf(dist, 6.2, 13.0)


func snap() -> void:
	_y = yaw
	_p = pitch
	_d = dist
	_shift = shift
	_up = up
	_dim = 1.0


func _process(dt: float) -> void:
	_t += dt
	_turn += dt * 0.16
	_table.rotation.y = _turn
	if car: car.transform = Transform3D(Basis(Vector3.UP, _turn), Vector3(0, 0.485, 0))
	_dim = minf(1.0, _dim + dt * 1.6)
	for i in 3: _lights[i].light_energy = float(_lights[i].get_meta("e")) * smoothstep(0.0, 1.0, _dim)
	# gente
	_clap = maxf(0.0, _clap - dt)
	var n := 0
	for w in _folk:
		w.phase = fposmod(w.phase + dt * (4.6 if _clap > 0.0 and w.usual == 4 else 1.5), TAU * 4.0)
		var left: float = _hold.get(w, 0.0) - dt
		if left > 0.0: _hold[w] = left
		else: _hold.erase(w)
		w.pose = (5 if w.usual == 4 else 8) if left > 0.0 else (6 if _clap > 0.0 and w.usual == 4 else w.usual)
		if left > 0.0 and w != _host and n < _paddles.size():
			var hand := Vector3(0.24, 1.60 if w.usual == 4 else 2.02, -0.14) * w.size
			_paddles[n].transform = Transform3D(Basis(Vector3.UP, w.yaw), w.pos + Basis(Vector3.UP, w.yaw) * hand)
			_paddles[n].show()
			n += 1
	for i in range(n, _paddles.size()): _paddles[i].hide()
	_paint()
	_tag_t -= dt
	_tag.modulate.a = clampf(_tag_t * 3.0, 0.0, 1.0)
	_tag.outline_modulate.a = _tag.modulate.a * 0.8
	var my: float = _mine.get_meta("t", 0.0) - dt
	_mine.set_meta("t", my)
	_lift = lerpf(_lift, -0.60 if my > 0.0 else -1.1, 1.0 - exp(-12.0 * dt))
	_mine.position = Vector3(cam.h_offset + 0.34, cam.v_offset + _lift, -1.5)      # el desplazamiento de la cámara no mueve a sus hijos
	_mine.visible = _lift > -1.05
	var k := 1.0 - exp(-7.0 * dt)
	_y = lerpf(_y, yaw + 0.035 * sin(_t * 0.23), k)
	_p = lerpf(_p, pitch, k)
	_d = lerpf(_d, dist, k)
	_shift = lerpf(_shift, shift, k)
	_up = lerpf(_up, up, k)
	var to := Vector3(0, 1.45, 0)
	cam.position = to + Vector3(sin(_y) * cos(_p), sin(_p), -cos(_y) * cos(_p)) * _d
	cam.look_at(to, Vector3.UP)
	var span := tan(deg_to_rad(cam.fov * 0.5)) * _d
	cam.h_offset = -_shift * 0.5 * span * get_viewport().get_visible_rect().size.aspect() * 0.98
	cam.v_offset = -_up * 0.5 * span
