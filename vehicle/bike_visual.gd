class_name BikeVisual
extends CarVisual
## Aspecto de una moto: horquilla que gira y se hunde por su eje, basculante, ruedas distintas delante y detrás, piloto, luces y cuadro.
const RIDER_FAR := 45.0
var rider: RiderVisual
var parked := false          ## aparcada, con la pata puesta y sin nadie encima
var alone := false           ## sin piloto (se ha bajado)
var lean := 0.0
var pitch := 0.0
var steer := 0.0             ## giro de la rueda delantera, en radianes, positivo a la derecha
var squat := 0.0             ## hundimiento de la suspensión trasera, en metros
var fork_at := Vector3.ZERO
var wear := {}               ## la ropa de quien la lleva
var down := false
var _axis := Vector3.UP
var _fork: Node3D
var _low: Node3D
var _swing: Node3D
var _spin := [null, null]
var _low0 := Vector3.ZERO
var _arm := Vector3.ZERO
var _stand: Node3D
var _turn := 0.0             ## ángulo acumulado de la rueda delantera: es de otro tamaño que la de atrás
var _last := 0.0
var _posed := false
var _bike_lite: BikeLite


func setup(car: VehicleBody, look_: Variant, player: bool) -> void:
	body = car
	_is_player = player
	look = Look.of(look_)
	_gen = true
	var sp := car.spec
	var vis: Dictionary = sp.vis
	var rk := deg_to_rad(float(vis.rake))
	_axis = Vector3(0, cos(rk), sin(rk))
	fork_at = _v(vis.piv.Fork)
	if wear.is_empty(): wear = Avatar.mine() if player else _some_wear()
	var full := Packs.has(Packs.car(sp.id))      # en el navegador puede no haber llegado todavía
	if not player or not full:
		_bike_lite = BikeLite.new()
		far = _bike_lite
		add_child(far)
		far.setup(sp, look, [])
		solid_far = lite or not full
		RiderVisual.dye(_bike_lite.rider_mat, look, wear)
	if solid_far:
		_build_contact()
		_build_lights()
		_seat_check()
		return
	model = (load(sp.scene_path) as PackedScene).instantiate()
	add_child(model)
	_mats = _bike_materials()
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var key: String = m.mesh.surface_get_material(i).resource_name
			if _mats.has(key): m.set_surface_override_material(i, _mats[key])
			else: push_warning("Pieza sin material: " + key)
		m.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	_rig()
	_build_contact()
	_build_lights()
	rider = RiderVisual.new()
	add_child(rider)
	rider.setup(self)
	set_look(look, true)
	if far:
		var d := far_dist()
		far.set_range(d)
		for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			if m != contact and not far.is_ancestor_of(m): m.visibility_range_end = d
	if player:
		for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false): m.layers |= 2
		dash = CarDash.new()
		(_fork if String(vis.dash_node) == "Fork" else self).add_child(dash)
		if String(vis.dash_node) == "Fork": dash.position = -fork_at
		dash.setup(self)
	_seat_check()


static func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])


## Los rivales llevan cada uno su mono
func _some_wear() -> Dictionary:
	var h := hash([body.spec.id, look.paint, look.number, look.c2, body.get_instance_id()])
	return {"top": h % Avatar.TOPS.size(), "acc": (h / 16) % Avatar.TOPS.size()}


func _bike_materials() -> Dictionary:
	var d := _materials()
	var cl: Dictionary = body.spec.vis.colors
	var tint := func(k: String, def: Color) -> Color: return Color(cl[k][0], cl[k][1], cl[k][2]) if cl.has(k) else def
	d["Chrome"] = _mat(Color(0.78, 0.78, 0.80), 0.10, 1.0)
	d["Gold"] = _mat(tint.call("gold", Color(0.78, 0.52, 0.14)), 0.24, 1.0)
	d["Frame"] = _mat(tint.call("frame", Color(0.035, 0.036, 0.038)), 0.42, 0.55)
	for k in ["Chrome", "Gold", "Frame"]: if lite: Lite.cheapen(d[k])
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/bike_mirror.gdshader")
	d["Mirror"] = sm
	d["Exhaust"].albedo_color = tint.call("exhaust", Color(0.46, 0.42, 0.39))
	return d


## Monta la dirección, la suspensión y las ruedas como se mueven de verdad
func _rig() -> void:
	var pv: Dictionary = body.spec.vis.piv
	_fork = model.find_child("Fork", true, false)
	_low = model.find_child("ForkLow", true, false)
	_swing = model.find_child("Swing", true, false)
	_stand = model.find_child("Stand", true, false)
	_low0 = _v(pv.ForkLow) - fork_at
	_move(_low, _fork, _low0)
	_arm = Vector3(0, body.spec.wheel_radius, body.spec.rear_z) - _v(pv.Swing)
	for k in 2:
		var s := Node3D.new()
		(_low if k == 0 else _swing).add_child(s)
		s.position = Vector3.ZERO if k == 0 else _arm
		for n in ["Tyre", "Rim", "Disc"]:
			var m: MeshInstance3D = model.find_child(n + ("F" if k == 0 else "R"), true, false)
			_move(m, s, Vector3.ZERO)
			if n == "Rim": rims.append(m)
			elif n == "Tyre":
				for i in m.mesh.get_surface_count():
					var tm: ShaderMaterial = m.get_surface_override_material(i).duplicate()
					m.set_surface_override_material(i, tm)
					tyre_mats.append(tm)
			else:
				for i in m.mesh.get_surface_count():
					if m.mesh.surface_get_material(i).resource_name != "Disc": continue
					var dm: StandardMaterial3D = m.get_surface_override_material(i).duplicate()
					m.set_surface_override_material(i, dm)
					disc_mats.append(dm)
		_spin[k] = s


func _move(n: Node3D, to: Node3D, at: Vector3) -> void:
	n.get_parent().remove_child(n)
	n.owner = null
	to.add_child(n)
	n.position = at


## Giro de la horquilla alrededor de su eje inclinado
func fork_basis(a: float) -> Basis: return Basis(_axis, -a)


func set_look(l: Dictionary, first := false) -> void:
	var old := look
	look = l
	var sp := body.spec
	if far:
		far.set_look(sp, l)
		RiderVisual.dye(_bike_lite.rider_mat, l, wear)
	if solid_far: return
	Look.apply(paint_mat, l, sp)
	glass_mat.set_shader_parameter("tintv", [0.0, 0.45, 0.75, 1.0][l.tint])
	for q in [["Brake", l.caliper], ["Interior 3 Carmine", l.accent], ["Rim1" if "Rim1" in sp.vis.get("mats", []) else "Rim2", l.rimc]]:
		var m: StandardMaterial3D = _mats[q[0]]
		if not m.has_meta("stock"): m.set_meta("stock", m.albedo_color)
		m.albedo_color = Look.COLORS[q[1]][1] if int(q[1]) >= 0 else m.get_meta("stock")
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
	rider.set_look(l, wear)
	if first or old.plate != l.plate: _write_plate(l.plate)


## Cambia la ropa del piloto
func set_wear(w: Dictionary) -> void:
	wear = w
	if _bike_lite: RiderVisual.dye(_bike_lite.rider_mat, look, wear)
	if rider: rider.set_look(look, wear)


## Una sola luz delante (dos, si el faro es doble)
func _build_lights() -> void:
	super()
	if _is_player and absf(float(body.spec.vis.lamp[0])) < 0.04:
		headlights[1].queue_free()
		headlights.resize(1)
		headlights[0].spot_angle = 36.0


func _build_contact() -> void:
	super()
	(contact.mesh as QuadMesh).size = Vector2(0.72, body.spec.dimensions.z + 0.10)


func _worn() -> void: pass


func set_inside(v: bool) -> void:
	inside = v
	if solid_far: return
	glass_mat.set_shader_parameter("inside", 1.0 if v else 0.0)
	if not rider.fallen: rider.set_inside(v)


var inside := false


## Los ojos del piloto, respecto a la moto
func eye() -> Vector3: return rider.eye() if rider and not rider.fallen else body.spec.cam_cockpit
func gaze() -> float: return rider.gaze() if rider and not rider.fallen else -10.0


## Con la pata puesta: en exposición, aparcada o porque su dueño se ha bajado
func resting() -> bool: return parked or showroom or body.asleep


## ¿Va alguien encima?
func _seat_check() -> void:
	var on := not (alone or resting())
	if rider and not rider.fallen: rider.visible = on
	if _bike_lite: _bike_lite.rider.visible = on and not down
	if _stand: _stand.visible = resting() and not down
	var tip := float(body.spec.vis.get("stand", -0.12)) if resting() and not down else 0.0
	if tip != _tip:
		_tip = tip
		for n: Node3D in [model, far, dash if dash and dash.get_parent() == self else null]: if n: n.rotation.z = -tip


var _tip := 0.0


func _physics_process(dt: float) -> void:
	if body == null: return
	_seat_check()
	var w0 := body.wheels[0]
	var w2 := body.wheels[2]
	var bs := global_basis
	var fwd := -bs.z
	var flat := Vector3(fwd.x, 0, fwd.z)
	if flat.length_squared() > 0.02:
		var right := flat.normalized().cross(Vector3.UP)
		lean = atan2(bs.y.dot(right), bs.y.y)
	pitch = asin(clampf(fwd.y, -1.0, 1.0))
	steer = w0.steer if not resting() else -0.42 * signf(absf(_tip))
	_fall_check()
	var f := w0.compression - w0.preload_comp
	var r := w2.compression - w2.preload_comp
	if resting():
		f = 0.0
		r = 0.0
	squat = r
	var d := wrapf(w0.angle - _last, -PI, PI)
	_last = w0.angle
	_turn = fposmod(_turn + d * body.spec.wheel_radius / body.spec.radius_f, TAU)
	_ground(w0, w2)
	var now_far := solid_far or (far != null and _far_now())
	if now_far:
		far.pose_wheel(0, f, -steer, -_turn)
		far.pose_wheel(2, r, 0.0, -w2.angle)
	if not solid_far and (not now_far or not _posed):
		_posed = true
		_fork.basis = fork_basis(steer)
		_low.position = _low0 + _axis * f / _axis.y
		(_spin[0] as Node3D).rotation.x = -_turn
		var l := _arm.length()
		_swing.rotation.x = -(asin(clampf((_arm.y + r) / l, -1.0, 1.0)) - asin(_arm.y / l))
		(_spin[1] as Node3D).rotation.x = -w2.angle - _swing.rotation.x
		var grit := 0.0
		for w in [w0, w2]: if w.contact and w.surface in [Surfaces.GRASS, Surfaces.GRAVEL, Surfaces.DIRT]: grit += absf(body.speed) * (0.7 if w.surface == Surfaces.DIRT else 2.0)
		dirt = clampf(dirt + grit * dt * 0.0012 - (0.02 * dt if body.wetness > 0.6 else 0.0), 0.0, 0.9)
	if rider and rider.fallen: rider.pose(dt)


## Cuando la moto se va al suelo el piloto sale despedido, sea quien sea quien la lleve (también en las repeticiones y por la red)
func _fall_check() -> void:
	var on_floor := (body as Moto).down if body is Moto and not (body as Moto).ghostly else absf(lean) > 1.22
	if on_floor == down: return
	down = on_floor
	if rider == null or not rider.visible: return
	if down: rider.throw(body.linear_velocity)
	else:
		rider.get_up()
		rider.set_inside(inside)


## La sombra de contacto se queda en el suelo aunque la moto tumbe
func _ground(w0: WheelState, w2: WheelState) -> void:
	if resting() or down or not (w0.contact or w2.contact):
		contact.visible = resting() and not down
		contact.transform = Transform3D(Basis(), Vector3(0, 0.02, 0))
		return
	contact.visible = true
	var a := w0.point if w0.contact else w2.point - global_basis.z * (body.spec.rear_z - body.spec.front_z)
	var b := w2.point if w2.contact else w0.point + global_basis.z * (body.spec.rear_z - body.spec.front_z)
	var n := ((w0.normal if w0.contact else w2.normal) + (w2.normal if w2.contact else w0.normal)).normalized()
	var z := (b - a - n * (b - a).dot(n)).normalized()
	var t := Transform3D(Basis(n.cross(z), n, z), (a + b) * 0.5 + n * 0.02)
	contact.transform = global_transform.affine_inverse() * t


func _process(dt: float) -> void:
	if body == null: return
	var braking := (body.input.brake > 0.05 or body.frozen_controls) and not resting()
	if far: far.set_lights(5.0 if lights_on else 0.25, 6.0 if braking else (1.2 if lights_on else 0.0))
	if solid_far:
		_brake_glow.light_energy = 0.0
		return
	brake_mat.emission_energy_multiplier = 11.0 if braking else (2.2 if lights_on else 0.12)
	_brake_glow.light_energy = 0.55 if braking else (0.12 if lights_on else 0.0)
	if rider.visible and not rider.fallen and (far == null or not _far_now()): rider.pose(minf(dt, 0.1))
	if body.wetness > 0.25:
		_slide = fposmod(_slide + dt * (0.02 + absf(body.speed) * 0.012), 1.0)
		glass_mat.set_shader_parameter("slide", _slide)
	_slow -= dt
	if _slow > 0.0: return
	_slow = 0.1
	paint_mat.set_shader_parameter("dirt", dirt)
	for i in 2:
		var w := body.wheels[i * 2]
		for k in 2:
			var tm := tyre_mats[i * 2 + k]
			tm.set_shader_parameter("worn", w.wear)
			tm.set_shader_parameter("dirt", dirt if w.surface in [Surfaces.GRASS, Surfaces.GRAVEL, Surfaces.DIRT] else dirt * 0.4)
		if i < disc_mats.size(): disc_mats[i].emission_energy_multiplier = clampf((float(body.brake_temp[i * 2]) - 420.0) / 260.0, 0.0, 1.0) * 5.0
