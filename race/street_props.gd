class_name StreetProps
extends Node3D
## Lo que se monta en la calle para una carrera: balizas de luz en los controles, arco de meta y paneles de flechas en las
## esquinas. Los paneles son cuerpos ligeros: si te los llevas por delante, vuelan.
const LAYER := 16
const COL := Color(1.0, 0.42, 0.10)
var road: StreetData
var ses: StreetSession
var _posts: Array = []        ## [baliza izquierda, baliza derecha] del próximo control y del siguiente
var _spots: Array = []        ## [posición, cuerpo o null, ya golpeado]
var _shown := -99
var _mat: Array = []
var _panel: Mesh
var _t := 0.0


func setup(s: StreetSession) -> void:
	ses = s
	road = s.road
	for k in 2: _mat.append(_glow(Color(_tint(), 0.85 if k == 0 else 0.30)))
	for k in 2:
		var pair := []
		for i in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = _column(_tall())
			mi.material_override = _mat[k]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			add_child(mi)
			pair.append(mi)
		_posts.append(pair)
	_arch(road.start_s, "META" if road.loop else "SALIDA")
	if not road.loop: _arch(road.finish, "META")
	_corners()


static func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.set_color(1, Color(1, 1, 1, 1.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 0.5)
	gt.width = 4
	gt.height = 64
	m.albedo_texture = gt
	return m


func _tint() -> Color: return COL
func _tall() -> float: return 7.0


static func _column(h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.42
	c.bottom_radius = 0.42
	c.height = h
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 14
	c.rings = 1
	return c


static func _checker(w: int, h: int, a: Color, b: Color) -> ImageTexture:
	var im := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h: for x in w: im.set_pixel(x, y, a if (x + y) % 2 == 0 else b)
	return ImageTexture.create_from_image(im)


## Arco sobre la calzada con la banda a cuadros y el rótulo por las dos caras
func _arch(s: float, text: String) -> void:
	var hw := road.sample(road.half_width, s) + 1.1
	var n := Node3D.new()
	add_child(n)
	var f := road.forward(s)
	n.transform = Transform3D(Basis.looking_at(Vector3(f.x, 0, f.z).normalized()), road.center(s))
	var dark := Track._std(Color(0.05, 0.055, 0.065), 0.5, 0.3)
	var box := func(size_: Vector3, at: Vector3, m: Material) -> void:
		var b := BoxMesh.new()
		b.size = size_
		var mi := MeshInstance3D.new()
		mi.mesh = b
		mi.material_override = m
		mi.position = at
		n.add_child(mi)
	for x in [-hw, hw]: box.call(Vector3(0.36, 7.0, 0.36), Vector3(x, 3.0, 0), dark)
	box.call(Vector3(hw * 2.0 + 0.36, 1.25, 0.42), Vector3(0, 5.95, 0), dark)
	for z in [-0.225, 0.225]:
		for y in [5.47, 6.43]:
			var q := QuadMesh.new()
			q.size = Vector2(hw * 2.0 + 0.3, 0.26)
			var m := StandardMaterial3D.new()
			m.albedo_texture = _checker(2, 2, Color.WHITE, Color(0.02, 0.02, 0.02))
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			m.uv1_scale = Vector3(roundf(hw * 2.0 / 0.52), 1, 1)
			m.emission_enabled = true
			m.emission_texture = m.albedo_texture
			m.emission_energy_multiplier = 0.45
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.material_override = m
			mi.position = Vector3(0, y, z)
			mi.rotation.y = 0.0 if z > 0.0 else PI
			n.add_child(mi)
		var l := Label3D.new()
		l.text = text
		l.font = Kit.font("Black")
		l.font_size = 96
		l.pixel_size = 0.0088
		l.outline_size = 0
		l.modulate = Color(1.0, 0.55, 0.22)
		l.double_sided = false
		l.position = Vector3(0, 5.95, z)
		l.rotation.y = 0.0 if z > 0.0 else PI
		n.add_child(l)


## En cada esquina de la ciudad, una fila de paneles por fuera de la curva
func _corners() -> void:
	var i := 0
	while i < road.n:
		if absf(road.curv[i]) < 0.03 or road.z[i] < 540.0:
			i += 1
			continue
		var a := i
		while i < road.n and absf(road.curv[i]) >= 0.02: i += 1
		var k := road.curv[(a + i) / 2]
		var side := -signf(k)
		var s := a * road.step - 1.0
		while s < i * road.step + 1.0:
			var lat := side * (road.sample(road.half_width, s) + 0.9)
			var p := road.point(s, lat)
			var r := road.right(s) * -side      # mirando a la calzada
			_spots.append([Transform3D(Basis.looking_at(-r), p), null, false, signf(k)])
			s += 2.7 / (1.0 + absf(lat) * absf(k)) if absf(k) > 0.0 else 2.7


## Panel con flechas: amarillo y negro, 2,3 m por 0,9 m, con dos patas
func _make_panel(dir: float) -> RigidBody3D:
	if _panel == null: _panel = _panel_mesh()
	var rb := RigidBody3D.new()
	rb.mass = 14.0
	rb.collision_layer = LAYER
	rb.collision_mask = 1 | 2 | 4 | TrafficCar.LAYER
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.3, 1.05, 0.5)
	cs.shape = sh
	cs.position.y = 0.53
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = _panel
	if dir < 0.0: mi.set_surface_override_material(0, _arrows(true))
	rb.add_child(mi)
	rb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	rb.freeze = true
	rb.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	rb.center_of_mass = Vector3(0, 0.25, 0)
	return rb


static var _arrow_mats := {}
static func _arrows(flip: bool) -> StandardMaterial3D:
	if _arrow_mats.has(flip): return _arrow_mats[flip]
	var w := 192
	var h := 72
	var im := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var u := fposmod((w - 1 - x if flip else x) + absf(y - h * 0.5), 64.0)      # galones apuntando a la derecha
			var edge := y < 4 or y > h - 5 or x < 4 or x > w - 5
			im.set_pixel(x, y, Color(0.02, 0.02, 0.02) if u < 32.0 or edge else Color(1.0, 0.72, 0.02))
	im.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(im)
	m.roughness = 0.6
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = 0.30
	_arrow_mats[flip] = m
	return m


func _panel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.3, 0.86)
	st.append_from(q, 0, Transform3D(Basis(), Vector3(0, 0.62, 0.05)))
	var m := st.commit()
	m.surface_set_material(0, _arrows(false))
	st = SurfaceTool.new()
	var b := BoxMesh.new()
	b.size = Vector3(2.3, 0.86, 0.08)
	st.append_from(b, 0, Transform3D(Basis(), Vector3(0, 0.62, 0)))
	b = BoxMesh.new()
	b.size = Vector3(0.08, 0.20, 0.5)
	for x in [-0.9, 0.9]: st.append_from(b, 0, Transform3D(Basis(), Vector3(x, 0.10, 0)))
	st.commit(m)
	m.surface_set_material(1, Track._std(Color(0.12, 0.125, 0.135), 0.6, 0.2))
	return m


func _process(dt: float) -> void:
	var lt: StreetTimer = ses.timers[ses.player]
	if lt.next != _shown or ses.finish_order.has(ses.player): _mark(lt)
	_mat[0].albedo_color.a = 0.62 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
	_t -= dt
	if _t > 0.0: return
	_t = 0.12
	var p := ses.player.global_position
	for q in _spots:
		var at: Vector3 = q[0].origin
		var d := at.distance_squared_to(p)
		if q[1] == null:
			if d < 78400.0:
				q[1] = _make_panel(q[3])
				add_child(q[1])
				var xf := ses.ground(q[0])
				q[1].global_transform = Transform3D(q[0].basis, xf.origin - Vector3(0, 0.04, 0))
				q[2] = false
		elif d > 129600.0:
			q[1].queue_free()
			q[1] = null
		elif q[1].freeze:
			for c: Car in ses.cars:
				if not ses.asleep.has(c) and at.distance_squared_to(c.global_position + c.linear_velocity * 0.25) < 90.0:
					q[1].freeze = false
					q[2] = true
					break


## Coloca las balizas en los dos próximos controles
func _mark(lt: StreetTimer) -> void:
	_shown = lt.next
	for k in 2:
		var g := maxi(lt.next, 0) + k
		var ok := not ses.finish_order.has(ses.player)
		if g >= road.gates.size():
			g -= road.gates.size()
			ok = ok and road.loop and (lt.lap < ses.laps or g == 0 and k == 0)
		for i in 2:
			var mi: MeshInstance3D = _posts[k][i]
			mi.visible = ok
			if not ok: continue
			var s := road.gates[g]
			mi.position = road.point(s, (road.sample(road.half_width, s) + 0.8) * (-1.0 if i == 0 else 1.0)) + Vector3(0, _tall() * 0.5 - 0.1, 0)


## Público a los dos lados de la meta y de la salida: [sitio, hacia dónde mira]
func crowd_rows() -> Array:
	var l := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(road.id)
	var each := 5.5 if Lite.on() else (2.6 if Settings.is_mobile() or Settings.is_web() else 1.5)
	for mid in ([road.start_s] if road.loop else [road.start_s, road.finish]):
		for side in [-1.0, 1.0]:
			var d := -24.0
			while d < 24.0:
				d += each * rng.randf_range(0.7, 1.4)
				if absf(d) < 1.2: continue      # las patas del arco
				var s: float = mid + d
				if not road.loop and (s < 2.0 or s > road.length - 2.0): continue
				var c := road.center(s)
				var p := road.point(s, side * (road.sample(road.half_width, s) + rng.randf_range(1.5, 3.1)))
				l.append([p, road.point(s + rng.randf_range(-4, 4), 0.0) - p, c.y])
	return l
