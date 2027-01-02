class_name Meet
extends Node3D
## Una quedada montada en su sitio: los coches de la gente aparcados, sus dueños y los curiosos, la música, las luces y el puesto de comida.
## Se monta por partes, un poco en cada fotograma, y se desmonta al alejarse.
signal asked(m: Meet)
const COL := Color(0.72, 0.38, 1.0)
const LAYER := 16
var o := {}                        ## convocatoria (ver Meets.open_at)
var place := {}
var roam: Roam
var guests: Array = []             ## gente y coches (ver Meets.cars_of)
var cars: Array = []               ## Car de cada uno, o null si aún no ha llegado
var slots: Array = []              ## [x, z, grados] de cada uno
var hub := Transform3D()           ## tu sitio
var built := false
var quiet := false                 ## con la ficha abierta no se ve el círculo
var touched := {}                  ## coches a los que has dado un golpe
var ring: MeshInstance3D
var music: AudioStreamPlayer3D
var hype := 0.0
var _todo: Array[Callable] = []
var _mats := {}
var _spots: Array = []
var _cones: Array = []             ## [transformación, cuerpo]
var _bulbs: MultiMeshInstance3D
var _bulb_mat: StandardMaterial3D
var _crowd: Array = []             ## las personas que ha puesto esta quedada
var _rows: Array = []              ## gente: [sitio, mirada, cota, postura]
var _arm := 0.0
var _told := false                 ## ya se ha avisado de la llegada
var _done := false                 ## ya se ha abierto la ficha en esta parada
var _night := -1.0
var _t := 0.0
var _hurry := false
var _held: Array = []              ## motores cargados, para no volver a leerlos
var _rng := RandomNumberGenerator.new()


static func room() -> int:
	return ([6, 9, 12] if Settings.is_mobile() or Settings.is_web() else [8, 13, Meets.FULL])[clampi(int(Settings.data.quality), 0, 2)]


const FOOD := ["solenne_fourgon", "kessin_wanderer", "dunmore_wayfarer"]      ## furgonetas del puesto de comida


## En el navegador, lo que tiene que haber llegado para poder montarla
static func needs(q: Dictionary) -> Array:
	var l := ["quedada"]
	for id: String in Meets.cars_of(q, room()).map(func(w: Dictionary) -> String: return w.car.id) + FOOD: if not Packs.light(id) in l: l.append(Packs.light(id))
	return l


static func spot(a: Array, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(a[2]))), Vector3(a[0], y, a[1]))


func setup(q: Dictionary, r: Roam) -> void:
	o = q
	roam = r
	place = Meets.PLACES[o.place]
	_rng.seed = o.seed
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	guests = Meets.cars_of(o, room())
	var all := []
	for w in place.rows: for i in int(w[3]): all.append([w[0] + w[4] * i, w[1] + w[5] * i, w[2]])
	# si caben menos coches de los que hay sitio, se juntan alrededor del tuyo
	for s in all: s.append(Vector2(s[0] - place.bay[0], s[1] - place.bay[1]).length() * _rng.randf_range(0.75, 1.25))
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	slots = all.slice(0, guests.size())
	for i in guests.size(): cars.append(null)
	hub = _on_ground(spot(place.bay))
	_todo.append_array([_stage, _food, _gate, _lights, _garlands, _cone_line])
	for i in guests.size(): if not Meets.done(o, "v%d" % guests[i].seed): _todo.append(_park.bind(i))      # el que has comprado ya no está
	if HoodKit.shows():
		var up := 0
		for i in guests.size():
			if up < (4 if int(Settings.data.quality) == 2 else 2) and guests[i].hood and HoodKit.cannot(guests[i].car.id, Look.of_car(guests[i].car)) == "":
				up += 1
				_todo.append(_raise.bind(i))
	_todo.append_array([_folk, func() -> void: built = true])
	ring = Goals.ring_mesh(COL, 2.7, 1.8)
	ring.position = hub.origin + Vector3(0, 0.8, 0)
	add_child(ring)
	Packs.arrived.connect(_on_pack)
	if place.has("walk"): roam.people.close(Vector2(place.bay[0], place.bay[1]), true)


func _exit_tree() -> void:
	if roam and is_instance_valid(roam.meets) and roam.meets.live.size() < 2: ShopProps.forget()
	if roam and is_instance_valid(roam.people):
		roam.people.dismiss(_crowd)      # solo los suyos: puede haber otra quedada montándose
		if place.has("walk"): roam.people.close(Vector2(place.bay[0], place.bay[1]), false)


## Lo termina todo de una vez (al viajar hasta aquí, con la pantalla de carga delante)
func finish() -> void:
	_hurry = true
	while _todo.size(): (_todo.pop_front() as Callable).call()
	_hurry = false
	if near() < 3.6: _done = true      # se aparece ya aparcado: no hace falta abrir la ficha otra vez
	roam.people.folk = roam.people.folk.filter(func(w: People.Person) -> bool: return not roam.people.shut.has(w.block))
	_set_night(roam.atmo.lamps)


func title() -> String: return Meets.title(o)


## Suelo de verdad bajo un punto: [altura, normal]
func _floor(x: float, z: float) -> Array:
	var y0 := roam.player.global_position.y
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y0 + 60.0, z), Vector3(x, y0 - 60.0, z), 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q) if is_inside_tree() else roam.get_world_3d().direct_space_state.intersect_ray(q)
	return [h.position.y, h.normal] if not h.is_empty() else [y0, Vector3.UP]


func _on_ground(xf: Transform3D, lean := true) -> Transform3D:
	var h := _floor(xf.origin.x, xf.origin.z)
	xf.origin.y = h[0]
	if lean:
		var f := -xf.basis.z
		var n: Vector3 = h[1]
		xf.basis = Basis.looking_at((f - n * f.dot(n)).normalized(), n)
	return xf


## Apoya un coche en sus cuatro ruedas, aunque el suelo no sea llano
func _rest(c: Car, xf: Transform3D) -> Transform3D:
	var p := []
	for w in c.wheels:
		var q := xf * Vector3(w.anchor.x, 0, w.anchor.z)
		p.append(Vector3(q.x, _floor(q.x, q.z)[0], q.z))
	var f: Vector3 = ((p[0] + p[1]) - (p[2] + p[3])).normalized()
	var s: Vector3 = ((p[1] + p[3]) - (p[0] + p[2])).normalized()
	var n := s.cross(f).normalized()
	var b := Basis.looking_at(f, n)
	var mid: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
	return Transform3D(b, mid - b * Vector3(0, 0, (c.wheels[0].anchor.z + c.wheels[2].anchor.z) * 0.5))


# --- Montaje ---------------------------------------------------------------------------------------------------------------
func _mat(n: String) -> Material:
	if not n.begins_with("M"): return ShopProps.mat(n)
	if not _mats.has(n):
		var m: ShaderMaterial = ShopProps.mat(n).duplicate()
		var c: Color = Meets.MOOD[o.theme][1]
		if n in ["MLed", "MInflate2", "MTent2", "MCloth2"]: m.set_shader_parameter("albedo", c)
		if n == "MLed": m.set_shader_parameter("glow", c.lightened(0.15))
		_mats[n] = m
	return _mats[n]


func _prop(n: String, xf: Transform3D, far := 260.0, solid := Vector3.ZERO) -> Node3D:
	var r := StaticBody3D.new() if solid != Vector3.ZERO else Node3D.new()
	var mi := ShopProps.piece("quedada", n)
	if mi.mesh:
		for i in mi.mesh.get_surface_count(): mi.set_surface_override_material(i, _mat(mi.mesh.surface_get_material(i).resource_name))
	mi.visibility_range_end = far
	r.add_child(mi)
	add_child(r)
	r.global_transform = xf
	if solid != Vector3.ZERO:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = solid
		cs.shape = b
		cs.position.y = solid.y * 0.5
		r.add_child(cs)
		(r as StaticBody3D).collision_layer = 2
		(r as StaticBody3D).collision_mask = 0
	return r


func _sign(t: String, xf: Transform3D, h: float, col: Color, far := 200.0) -> void:
	var l := Label3D.new()
	l.text = t
	l.font = Kit.font("Black")
	l.font_size = 128
	l.pixel_size = h / 128.0
	l.outline_size = 0
	l.modulate = col
	l.double_sided = false
	l.visibility_range_end = far
	add_child(l)
	l.global_transform = xf * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)      # los letreros se leen desde delante (-Z)


func _stage() -> void:
	var a := _on_ground(spot(place.dj))
	_prop("mesa_dj", a, 260.0, Vector3(2.3, 1.0, 0.85))
	for s in [-1.0, 1.0]: _prop("altavoz", _on_ground(a * Transform3D(Basis(Vector3.UP, -0.22 * s), Vector3(2.35 * s, 0, 0.1))), 260.0, Vector3(1.0, 2.05, 0.8))
	_prop("premios", _on_ground(a * Transform3D(Basis(Vector3.UP, -0.35), Vector3(4.6, 0, -0.6))), 160.0, Vector3(1.8, 0.8, 0.7))
	for t in place.tents: _prop("carpa", _on_ground(spot(t)))
	music = AudioStreamPlayer3D.new()
	var st: AudioStreamOggVorbis = load("res://assets/shop/musica_%s.ogg" % Meets.MOOD[o.theme][0])
	st.loop = true
	music.stream = st
	music.bus = "Musica"
	music.unit_size = 13.0
	music.max_distance = 260.0
	music.max_db = 0.0
	music.attenuation_filter_cutoff_hz = 3200.0      # de lejos solo llega el bombo
	add_child(music)
	music.global_position = a.origin + Vector3(0, 1.6, 0)
	music.play(fposmod(Net.now() if roam.online else Time.get_ticks_msec() * 0.001, st.get_length()))
	# quien pincha y quien baila
	var up := a.basis * Vector3.FORWARD
	_rows.append([a * Vector3(0.1, 0, 0.75), up, a.origin.y, 3])
	for i in _n(7):
		var p := a * Vector3(_rng.randf_range(-3.6, 3.6), 0, -_rng.randf_range(3.0, 6.5))
		_rows.append([p, a.origin - p, a.origin.y, 3 if _rng.randf() < 0.75 else 0])


func _food() -> void:
	var a := _on_ground(spot(place.truck))
	_prop("puesto", a, 260.0, Vector3(3.0, 1.1, 0.8))
	var id: String = FOOD[_rng.randi() % 3]
	var c := Car.still(id, Look.of({"paint": 0}))
	add_child(c)
	c.place(_rest(c, a * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0, 0.42 + c.spec.dimensions.x * 0.5))))
	c.pose_still()
	_sign(["LA BIELA CALIENTE", "BOCATAS EL CÁRTER", "RALENTÍ · CAFÉ Y CHURROS", "PARRILLA CIGÜEÑAL"][_rng.randi() % 4], a * Transform3D(Basis(), Vector3(0, 2.12, -0.806)), 0.10, Color(0.05, 0.03, 0.02), 90.0)
	_rows.append([a * Vector3(-0.5, 0, 0.36), a.basis * Vector3.FORWARD, a.origin.y, 0])
	for i in _n(4):
		var p := a * Vector3(-1.0 + 0.95 * i + _rng.randf_range(-0.2, 0.2), 0, -1.15 - _rng.randf() * 0.7)
		_rows.append([p, a.origin - p, a.origin.y, 0])


func _gate() -> void:
	var a := _on_ground(spot(place.arch), false)
	_prop("arco", a, 400.0)
	for s in [-1.0, 1.0]:      # solo las patas estorban
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var k := CylinderShape3D.new()
		k.radius = 0.5
		k.height = 3.5
		cs.shape = k
		b.add_child(cs)
		b.collision_layer = 2
		b.collision_mask = 0
		add_child(b)
		b.global_transform = a * Transform3D(Basis(), Vector3(5.0 * s, 1.75, 0))
	for q in [0.0, PI]:
		_sign(Loc.up(title()), a * Transform3D(Basis(Vector3.UP, q), Vector3(0, 4.90, 0)) * Transform3D(Basis(), Vector3(0, 0.12, -0.312)), minf(0.62, 7.6 / maxf(8.0, title().length())), Color(1, 1, 1), 300.0)
		_sign("VÉRTICE", a * Transform3D(Basis(Vector3.UP, q), Vector3(0, 4.90, 0)) * Transform3D(Basis(), Vector3(0, -0.38, -0.312)), 0.24, Color(1, 1, 1, 0.8), 160.0)


func _lights() -> void:
	for t in place.towers:
		var to := Vector3(hub.origin.x - t[0], 0, hub.origin.z - t[1])
		var a := _on_ground(Transform3D(Basis.looking_at(to.normalized()), Vector3(t[0], 0, t[1])), false)
		_prop("torre", a, 400.0, Vector3(1.2, 1.1, 1.8))
		if _spots.size() >= (1 if Lite.on() else 2): continue
		var s := SpotLight3D.new()
		s.spot_range = 58.0
		s.spot_angle = 56.0
		s.spot_attenuation = 0.7
		s.spot_angle_attenuation = 0.5      # alumbra el recinto y se apaga poco a poco: con más, deja un disco recortado en el monte
		s.light_color = Color(1.0, 0.95, 0.86)
		s.light_energy = 0.0
		s.visible = false
		add_child(s)
		s.global_transform = a * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-44.0)), Vector3(0, 6.4, -0.1))
		_spots.append(s)


## Guirnaldas de bombillas por detrás de cada fila
func _garlands() -> void:
	var at := []
	for w in place.rows:
		var way := Vector3(w[4], 0, w[5]).normalized()
		var back := Basis(Vector3.UP, deg_to_rad(w[2])) * Vector3(0, 0, 1)
		var a := Vector3(w[0], 0, w[1]) - way * 2.6 + back * 3.2
		var len_ := Vector2(w[4], w[5]).length() * (int(w[3]) - 1) + 5.2
		var n := maxi(1, ceili(len_ / 11.0))
		var prev := Vector3.INF
		for i in n + 1:
			var p := _on_ground(Transform3D(Basis(), a + way * (len_ * i / n)), false)
			_prop("poste", p, 180.0)
			var top := p.origin + Vector3(0, 3.56, 0)
			if prev != Vector3.INF:
				for k in 13:
					var f := (k + 0.5) / 13.0
					at.append(prev.lerp(top, f) - Vector3(0, 0.62 * 4.0 * f * (1.0 - f), 0))
			prev = top
	var s := SphereMesh.new()
	s.radius = 0.055
	s.height = 0.12
	s.radial_segments = 8
	s.rings = 4
	_bulb_mat = StandardMaterial3D.new()
	_bulb_mat.albedo_color = Color(0.9, 0.8, 0.6)
	_bulb_mat.emission_enabled = true
	_bulb_mat.emission = Color(1.0, 0.72, 0.34)
	_bulb_mat.vertex_color_use_as_albedo = true
	s.material = _bulb_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = s
	mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, Transform3D(Basis(), at[i]))
	_bulbs = MultiMeshInstance3D.new()
	_bulbs.multimesh = mm
	_bulbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bulbs)


## Conos a los lados de tu sitio: vuelan si te los llevas
func _cone_line() -> void:
	for s in [-1.0, 1.0]:
		for k in 3:
			var xf := _on_ground(hub * Transform3D(Basis(), Vector3(2.35 * s, 0, 2.4 - 2.4 * k)))
			var rb := RigidBody3D.new()
			rb.mass = 2.2
			rb.collision_layer = LAYER
			rb.collision_mask = 1 | 2 | 4
			var cs := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = 0.15
			sh.height = 0.62
			cs.shape = sh
			cs.position.y = 0.31
			rb.add_child(cs)
			var mi := ShopProps.piece("quedada", "cono")
			mi.visibility_range_end = 120.0
			rb.add_child(mi)
			rb.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
			rb.center_of_mass = Vector3(0, 0.14, 0)
			rb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			rb.freeze = true
			add_child(rb)
			rb.global_transform = xf
			_cones.append([xf, rb])


func _park(i: int) -> void:
	var w: Dictionary = guests[i]
	var old: Car = cars[i]
	var c := Car.still(w.car.id, Look.of_car(w.car), w.who, Career.tune_of(w.car))
	add_child(c)
	if old:
		c.place(old.global_transform)
		old.queue_free()
	else:
		var a := spot(slots[i]).translated_local(Vector3(_rng.randf_range(-0.12, 0.12), 0, _rng.randf_range(-0.3, 0.3)))
		c.place(_rest(c, a.rotated_local(Vector3.UP, _rng.randf_range(-0.035, 0.035))))
	var g := RandomNumberGenerator.new()
	g.seed = int(w.seed)
	var st := g.randf_range(-0.42, 0.42) if g.randf() < 0.45 else 0.0
	for k in 2: c.wheels[k].steer = st
	for k in 4: c.wheels[k].angle = g.randf() * TAU
	cars[i] = c
	_shine(i)
	if old: return
	# su dueño, al lado, y a veces una silla y una nevera detrás
	var side := -1.0 if g.randf() < 0.5 else 1.0
	var hx := c.spec.dimensions.x * 0.5
	var at := c.global_transform * Vector3(side * (hx + 0.55), 0, float(c.spec.vis.z_front) * g.randf_range(0.3, 0.7))
	_rows.append([at, (c.global_position if g.randf() < 0.4 else c.global_transform * Vector3(side * 1.2, 0, -9.0)) - at, at.y, 0])
	if g.randf() < 0.45 and not Lite.on():
		var b := float(c.spec.vis.z_rear) + 0.75
		_prop("silla", _on_ground(c.global_transform * Transform3D(Basis(Vector3.UP, g.randf_range(-0.4, 0.4)), Vector3(-0.45, 0, b))), 70.0)
		if g.randf() < 0.7: _prop("nevera", _on_ground(c.global_transform * Transform3D(Basis(Vector3.UP, g.randf_range(-0.3, 0.3)), Vector3(0.45, 0, b))), 70.0)
	if g.randf() < 0.75:      # curiosos delante del coche
		var n := 1 + int(g.randf() < 0.55) + int(g.randf() < 0.3)
		for k in n:
			var p := c.global_transform * Vector3((k - (n - 1) * 0.5) * 0.95 + g.randf_range(-0.15, 0.15), 0, float(c.spec.vis.z_front) - g.randf_range(1.3, 2.1))
			_rows.append([p, c.global_position - p, p.y, 2 if g.randf() < 0.4 else 0])


## Capó levantado, para que se vea el motor. Las piezas se cargan aparte para no parar el juego.
func _raise(i: int) -> void:
	var c: Car = cars[i]
	if c == null: return
	var f := "" if c.spec.is_electric() else "res://assets/shop/motor_%s.glb" % CarParts.kind(c.spec)
	if f != "" and not ResourceLoader.has_cached(f):
		if ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE: ResourceLoader.load_threaded_request(f)
		if ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not _hurry:
			_todo.push_front(_raise.bind(i))
			return
		_held.append(ResourceLoader.load_threaded_get(f))
	HoodKit.lift(c, true, true)


## Luces de un coche aparcado: de noche muchos las dejan puestas
func _shine(i: int) -> void:
	var c: Car = cars[i]
	if c == null: return
	c.visual.set_beams(false)
	c.visual.set_lights(_night > 0.35 and int(guests[i].seed) % 5 < 3)
	c.pose_still()


func _n(k: int) -> int:
	return maxi(1, roundi(k * (0.45 if Lite.on() else (0.7 if Settings.is_mobile() or Settings.is_web() else 1.0)) * (1.0 - 0.45 * roam.atmo.rain)))


func _folk() -> void:
	var l := _rows
	if Lite.on(): l = l.filter(func(q: Array) -> bool: return l.find(q) % 2 == 0)
	if roam.people: _crowd = roam.people.crowd(l, 2)


## En el navegador, el modelo completo de cada coche llega cuando te acercas
func _on_pack(key: String) -> void:
	for i in guests.size():
		if key == Packs.car(guests[i].car.id) and cars[i] and cars[i].visual.solid_far and not Lite.on(): _todo.append(_park.bind(i))


func _set_night(v: float) -> void:
	_night = v
	var on := v > 0.05
	for s: SpotLight3D in _spots:
		s.visible = on
		s.light_energy = (30.0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 22.0) * v
	if _mats.has("MFlood"): (_mats.MFlood as ShaderMaterial).set_shader_parameter("glow_e", 0.2 + 7.0 * v)
	if _bulb_mat: _bulb_mat.emission_energy_multiplier = 0.5 + 6.0 * v
	for i in cars.size(): _shine(i)


## Por dónde se entra: de la puerta, por debajo del arco, al pasillo y a tu sitio
func way_in() -> PackedVector3Array:
	var l := PackedVector3Array()
	for a in [place.gate, place.arch] + place.get("path", []): l.append(Vector3(a[0], hub.origin.y, a[1]))
	l.append(hub * Vector3(0, 0, -7.0))      # se entra de morro desde el pasillo
	l.append(hub.origin)
	return l


# --- En marcha -------------------------------------------------------------------------------------------------------------
func near() -> float:
	var p := roam.me()
	return Vector2(p.x - hub.origin.x, p.z - hub.origin.z).length()


func _process(dt: float) -> void:
	if _todo.size() and Engine.get_process_frames() % 2 == 0: (_todo.pop_front() as Callable).call()
	if _mats.has("MLed"): (_mats.MLed as ShaderMaterial).set_shader_parameter("glow_e", 2.2 + 3.2 * absf(sin(music.get_playback_position() * PI * 2.0 if music else 0.0)))
	ring.visible = roam.session == null and not quiet and not (near() < 3.0 and absf(roam.player.speed) < 1.5)      # aparcado dentro ya no hace falta
	_t -= dt
	if _t > 0.0: return
	_t = 0.12
	if absf(roam.atmo.lamps - _night) > 0.08 or (roam.atmo.lamps > 0.35) != (_night > 0.35): _set_night(roam.atmo.lamps)
	var d := near()
	if roam.session or not roam.ready_to_run: return
	if d < float(place.r) and not _told and built:
		_told = true
		roam.hud.show_message(Loc.f("%s · %s", [place.name, title()]), "go")
	elif d > float(place.r) + 80.0: _told = false
	for q in _cones:
		if q[1].freeze and (q[1] as Node3D).global_position.distance_squared_to(roam.player.global_position + roam.player.linear_velocity * 0.2) < 16.0: q[1].freeze = false
	_ask(d)
	_noise(d)
	if Packs.index.size() and not Lite.on() and d < float(place.r) + 15.0:
		for i in cars.size():
			if cars[i] and cars[i].visual.solid_far and cars[i].global_position.distance_to(roam.me()) < 45.0:
				Packs.ask(Packs.car(guests[i].car.id))


## Al parar en el círculo se abre la quedada
func _ask(d: float) -> void:
	if d > 3.6 or roam.foot.on:      # a pie se entra hablando con quien organiza
		_done = _done and d < 6.0
		_arm = 0.0
		if not roam.goals.active.is_empty() and roam.goals.active.get("kind", "") == "meet": roam.goals.active = {}
		return
	if _done or roam.stopped(): return
	var slow := absf(roam.player.speed) < 1.5
	_arm = _arm + 0.12 if slow else 0.001
	roam.goals.active = {"kind": "meet", "name": place.name, "text": "Aparcando…" if slow else "Detente en el círculo para bajarte", "value": 0.0, "frac": clampf(_arm / 0.8, 0.0, 1.0)}
	if _arm > 0.8:
		_done = true
		_arm = 0.0
		roam.goals.active = {}
		asked.emit(self)


## Acelerones y quemadas: el público se anima
func _noise(d: float) -> void:
	var p := roam.player
	if d > float(place.r) or absf(p.speed) > 9.0:
		hype = maxf(0.0, hype - 0.1)
		return
	var smoke := 0.0
	for w in p.wheels: if w.contact and w.slide_v > 4.0: smoke = 1.0
	var loud := 1.0 if p.throttle_eff > 0.6 and p.rpm() > p.spec.redline * 0.6 else 0.0
	hype = clampf(hype + 0.12 * (loud * 0.6 + smoke * 1.2) - (0.05 if loud + smoke == 0.0 else 0.0), 0.0, 4.0)
	if hype < 2.4: return
	hype = 0.0
	if roam.people.cheer(p.global_position, 34.0, 6.0) == 0: return
	if Meets.done(o, "ruido"): return
	Meets.mark(o, "ruido")
	Meets.add_fame(o, 4)
	roam.hud.show_message(Loc.t("¡Cómo suena! La gente se anima") + Loc.t("" if roam.online else "  ·  +4 de fama"), "go")


## Tu coche ha dado contra algo: si era un coche de la quedada, su dueño no lo olvida
func bumped(at: Vector3, dv: float) -> void:
	for i in cars.size():
		var c: Car = cars[i]
		if c == null or touched.has(i): continue
		var l := c.to_local(at)
		if absf(l.x) > c.spec.dimensions.x * 0.5 + 0.5 or l.z < float(c.spec.vis.z_front) - 0.5 or l.z > float(c.spec.vis.z_rear) + 0.5 or absf(l.y) > 2.5: continue
		touched[i] = dv
		var who := String(guests[i].who).get_slice(" ", 0)
		if Meets.fame() > 0: Meets.add_fame(o, -3)
		roam.hud.show_message(Loc.f("¡Eh! Le has dado al %s de %s", [c.spec.model, who]), "warn")
		return


## Pone en marcha (o para) el motor de un coche aparcado, para oírlo
func rev(i: int, gas: float) -> void:
	var c: Car = cars[i]
	if c == null: return
	if c.audio == null:
		c.audio = CarAudio.new()
		c.add_child(c.audio)
		c.audio.setup(c, false)
		c.engine_omega = c.spec.idle_rpm * TAU / 60.0
	c.throttle_eff = gas
	c.engine_omega = lerpf(c.engine_omega, lerpf(c.spec.idle_rpm, c.spec.redline * 0.96, gas) * TAU / 60.0, 0.12 if gas > 0.0 else 0.06)


## El coche se va: lo has comprado
func leave(i: int) -> void:
	hush(i)
	if cars[i]: cars[i].queue_free()
	cars[i] = null


func hush(i: int) -> void:
	var c: Car = cars[i]
	if c and c.audio:
		c.audio.queue_free()
		c.audio = null
