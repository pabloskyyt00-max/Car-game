class_name OutlawProps
extends StreetProps
## Lo que hay en una carrera ilegal: ni arcos ni paneles. Bengalas en el suelo, una raya pintada con espray, coches aparcados con las luces dadas
## y la gente en la acera. En las esquinas, una bengala por fuera para que se vea por dónde sigue.
const FIRE := Color(1.0, 0.13, 0.06)
var roam: Roam
var _lamps: Array[OmniLight3D] = []
var _halo: StandardMaterial3D
var _stick: Mesh
var _guests: Array[TrafficCar] = []


func _tint() -> Color: return FIRE


func _tall() -> float: return 3.6


func _corners() -> void:
	var i := 0
	while i < road.n:
		if absf(road.curv[i]) < 0.025:
			i += 1
			continue
		var a := i
		while i < road.n and absf(road.curv[i]) >= 0.02: i += 1
		var k := road.curv[(a + i) / 2]
		var side := -signf(k)
		for s in [a * road.step + 1.0, (a + i) * 0.5 * road.step, i * road.step - 1.0]: _flare(road.point(s, side * (road.sample(road.half_width, s) + 0.55)), false)


## Salida o meta: raya de espray, cuatro bengalas y un par de coches mirando
func _arch(s: float, _text: String) -> void:
	var hw := road.sample(road.half_width, s)
	var f := road.forward(s)
	var paint := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(hw * 2.0 - 0.7, 0.9)
	paint.mesh = q
	paint.material_override = _spray()
	paint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(paint)
	paint.transform = Transform3D(Basis.looking_at(f), road.center(s) + Vector3(0, 0.03, 0))
	for side in [-1.0, 1.0]:
		for d in [-1.6, 1.6]: _flare(road.point(s + d, side * (hw + 0.45)), true)
	_marks.append([s, paint])


var _marks: Array = []         ## rayas por apoyar en el suelo de verdad: [avance, malla]


## Bengala: el tubo, el destello y, en la salida y la meta, su luz
func _flare(at: Vector3, big: bool) -> void:
	if _stick == null:
		var c := CapsuleMesh.new()
		c.radius = 0.035
		c.height = 0.34
		c.radial_segments = 6
		c.rings = 1
		_stick = c
		_halo = StandardMaterial3D.new()
		_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_halo.disable_receive_shadows = true
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.10, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1.0, 0.86, 0.75, 1.0), Color(1.0, 0.35, 0.22, 0.85), Color(1.0, 0.10, 0.04, 0.22), Color(1.0, 0.05, 0.02, 0.0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_halo.albedo_texture = t
	var n := Node3D.new()
	add_child(n)
	n.position = at + Vector3(0, 0.06, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = _stick
	mi.material_override = _hot()
	mi.rotation = Vector3(0, randf() * TAU, PI * 0.5)
	n.add_child(mi)
	var h := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * (1.5 if big else 1.0)
	h.mesh = q
	h.material_override = _halo
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.position.y = 0.12
	n.add_child(h)
	if big and int(Settings.gfx("lamps")) > 2:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.16, 0.08)
		l.light_energy = 2.6
		l.omni_range = 9.0
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 30.0
		l.position.y = 0.6
		n.add_child(l)
		_lamps.append(l)


static var _hot_mat: StandardMaterial3D
static func _hot() -> StandardMaterial3D:
	if _hot_mat == null:
		_hot_mat = StandardMaterial3D.new()
		_hot_mat.albedo_color = Color(0.9, 0.1, 0.06)
		_hot_mat.emission_enabled = true
		_hot_mat.emission = Color(1.0, 0.22, 0.12)
		_hot_mat.emission_energy_multiplier = 4.0
	return _hot_mat


## Raya blanca a brochazos, con los bordes comidos
static var _spray_mat: StandardMaterial3D
static func _spray() -> StandardMaterial3D:
	if _spray_mat: return _spray_mat
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.045
	var im := Image.create(512, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 512:
			var wav := n.get_noise_1d(x * 1.7) * 7.0
			var d := absf(y - 24.0 + wav) / 15.0
			var a := clampf((1.0 - d) * 4.0, 0.0, 1.0) * clampf(0.80 + n.get_noise_2d(x * 5.0, y * 5.0) * 0.9, 0.0, 1.0) * smoothstep(0.0, 14.0, minf(x, 511 - x))
			im.set_pixel(x, y, Color(0.86, 0.87, 0.85, a * 0.85))
	im.generate_mipmaps()
	_spray_mat = StandardMaterial3D.new()
	_spray_mat.albedo_texture = ImageTexture.create_from_image(im)
	_spray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spray_mat.roughness = 0.75
	_spray_mat.render_priority = 1
	return _spray_mat


## Coches de los que miran: en el arcén, donde haya sitio llano, cruzados y con las luces dadas
func invite(r: Roam, rng: RandomNumberGenerator) -> void:
	roam = r
	var ids := Traffic.models().filter(func(id: String) -> bool: return Packs.has(Packs.light(id)) and VehicleSpec.peek(id).category not in ["Furgoneta", "Autobús", "Camión"])
	if ids.is_empty(): return
	var space := r.world.get_world_3d().direct_space_state
	for mid in ([road.start_s] if road.loop else [road.start_s, road.finish]):
		var left := 1 if Lite.on() else 2
		for off in [9.0, 13.0, 17.0, -30.0, 24.0]:
			for side in [1.0, -1.0]:
				if left <= 0: break
				var s: float = mid + off
				if not road.loop and (s < 3.0 or s > road.length - 6.0): continue
				var hw := road.sample(road.half_width, s)
				var at := road.point(s, side * (hw + 2.9))
				var xf := ses.ground(Transform3D(Basis.looking_at((-road.right(s) * side * 0.75 + road.forward(s) * (-0.65 if off > 0.0 else 0.65)).normalized()), at))
				if absf(xf.origin.y - road.center(s).y) > 0.45 or xf.basis.y.y < 0.985: continue
				var q := PhysicsShapeQueryParameters3D.new()
				var b := BoxShape3D.new()
				b.size = Vector3(2.3, 1.2, 5.0)
				q.shape = b
				q.transform = xf.translated(Vector3(0, 1.0, 0))
				q.collision_mask = 0xffff
				if not space.intersect_shape(q, 1).is_empty(): continue
				var c := TrafficCar.new()
				c.setup(VehicleSpec.load_id(ids[rng.randi() % ids.size()]), Look.random(rng), r.net)
				add_child(c)
				c.global_transform = xf
				c.reset_physics_interpolation()
				c.crash(false)
				c.freeze = true
				_guests.append(c)
				left -= 1


func _process(dt: float) -> void:
	super(dt)
	var k := 0.80 + 0.20 * sin(Time.get_ticks_msec() * 0.031) * sin(Time.get_ticks_msec() * 0.0173)
	if _halo: _halo.albedo_color = Color(1, 1, 1, k)
	for l in _lamps: l.light_energy = 2.6 * k
	for c in _guests: c.view.set_lights(1.0, 0.0)
	for i in range(_marks.size() - 1, -1, -1):      # el asfalto de verdad no coincide al centímetro con la línea calculada
		var m: Array = _marks[i]
		if not ses.world.solid_at(road.center(float(m[0]))): continue
		var xf := ses.ground((m[1] as Node3D).global_transform)
		(m[1] as Node3D).global_transform = Transform3D(xf.basis, xf.origin - xf.basis.y * 0.022)
		_marks.remove_at(i)
