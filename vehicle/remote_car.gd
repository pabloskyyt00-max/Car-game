class_name RemoteCar
extends Car
## Coche de otra persona. No simula motor ni neumáticos: sigue los datos que manda su dueño, adelantados lo que ha tardado en
## llegar el aviso. Al chocar se comporta un instante como un cuerpo con su masa, y luego vuelve a donde dice su dueño.
const BYTES := 68
var id := 0
var solid := true            ## se puede chocar con él
var lap := 0
var veiled := false          ## en la cola de un tramo: ni se ve ni estorba
var ground := Surfaces.ASPHALT
var fresh := 99.0            ## segundos desde el último dato
var _t := -1.0
var _com := Vector3.ZERO
var _q := Quaternion.IDENTITY
var _v := Vector3.ZERO
var _w := Vector3.ZERO
var _rpm := 900.0
var _slip := 0.0
var _hold := 1.0             ## 1 sigue a su dueño; baja al chocar
var _ghost := true           ## recién aparecido: no choca hasta que haya sitio
var _jump := false
var _tag: Label3D
var walker: MultiMeshInstance3D      ## su cuerpo, cuando se ha bajado del coche
var on_foot := false
var toots := -1                      ## bocinazos que lleva dados
var hits := -1                       ## golpes que lleva dados
var _me := {}
var _fp := Vector3.ZERO
var _fv := Vector3.ZERO
var _fyaw := 0.0
var _gait := 0.0
var _phase := 0.0
var _ft := 0.0
var _posture := 0
var _stand := 1.0
signal tooted
signal struck(at: Vector3, strength: float)


## more: {foot: Walker (si va a pie), toots, hits, at, hard (el último golpe)}
static func pack(c: VehicleBody, t: float, more := {}) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(BYTES)
	b.encode_u32(0, int(t * 1000.0) & 0xffffffff)
	var p := c.global_position
	var q := c.global_basis.get_rotation_quaternion()
	for i in 3: b.encode_float(4 + i * 4, p[i])
	b.encode_s16(16, int(q.x * 32767.0))
	b.encode_s16(18, int(q.y * 32767.0))
	b.encode_s16(20, int(q.z * 32767.0))
	b.encode_s16(22, int(q.w * 32767.0))
	for i in 3:
		b.encode_half(24 + i * 2, c.linear_velocity[i])
		b.encode_half(30 + i * 2, c.angular_velocity[i])
	b.encode_s8(36, int(c.steer_state * 127.0))
	b.encode_u8(37, int(clampf(c.throttle_eff, 0.0, 1.0) * 255.0))
	b.encode_u8(38, int(clampf(c.input.brake, 0.0, 1.0) * 255.0))
	b.encode_u16(39, clampi(int(c.rpm()), 0, 65535))
	b.encode_s8(41, c.gear)
	var s := 0.0
	for w in c.wheels: s = maxf(s, w.slip if w.contact else 0.0)
	b.encode_u8(42, (1 if c is Car and c.visual.lights_on else 0) | (2 if c.frozen_controls else 0) | (4 if c.fuel_cut else 0) | c.on_track_wheels << 3)
	b.encode_u8(43, int(clampf(s, 0.0, 4.0) * 60.0))
	var f: Walker = more.get("foot")
	b.encode_u8(44, (1 if f else 0) | (int(more.get("toots", 0)) & 15) << 1)
	b.encode_u8(45, int(c.total_damage() * 255.0))
	if f:
		for i in 3: b.encode_float(46 + i * 4, f.global_position[i])
		b.encode_s16(58, int(wrapf(f.yaw, -PI, PI) * 10000.0))
		b.encode_u8(60, int(clampf(f.gait, 0.0, 2.0) * 100.0))
		b.encode_u8(61, f.pose)
		b.encode_u8(62, int(f.stand * 255.0))
	b.encode_u8(63, int(more.get("hits", 0)) & 255)
	var h: Vector3 = more.get("at", Vector3.ZERO)
	for i in 3: b.encode_s8(64 + i, clampi(roundi(h[i] * 40.0), -127, 127))
	b.encode_u8(67, clampi(roundi(float(more.get("hard", 0.0)) * 8.0), 0, 255))
	return b


static func make(info: Dictionary, contact_: bool) -> RemoteCar:
	var c := RemoteCar.new()
	c.id = int(info.id)
	c._me = Avatar.checked(info.get("ava"))
	c.solid = contact_
	var eng: String = Look.of(info.look).eng      # suena con el motor que lleva de verdad
	Car.fill(c, String(info.car), info.look, false, String(info.name), {} if eng == "" else {"eng": eng})
	c.custom_integrator = true
	c.collision_mask = 0
	c.collision_layer = 0
	c.continuous_cd = false
	c.damage_enabled = false
	c.frozen_controls = false
	c._tag = Label3D.new()
	c._tag.text = c.driver_name
	c._tag.font = Kit.font("Bold")
	c._tag.font_size = 44
	c._tag.outline_size = 12
	c._tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	c._tag.fixed_size = true
	c._tag.pixel_size = 0.0007
	c._tag.shaded = false
	c._tag.position = Vector3(0, c.spec.dimensions.y + 0.45, 0)
	c.add_child(c._tag)
	c.visible = false
	return c


func push(b: PackedByteArray, at: int) -> void:
	var t := b.decode_u32(at) / 1000.0
	if t <= _t and _t - t < 60.0: return      # ha llegado tarde
	var p := Vector3(b.decode_float(at + 4), b.decode_float(at + 8), b.decode_float(at + 12))
	var q := Quaternion(b.decode_s16(at + 16), b.decode_s16(at + 18), b.decode_s16(at + 20), b.decode_s16(at + 22))
	var v := Vector3(b.decode_half(at + 24), b.decode_half(at + 26), b.decode_half(at + 28))
	var w := Vector3(b.decode_half(at + 30), b.decode_half(at + 32), b.decode_half(at + 34))
	if not (p.is_finite() and v.is_finite() and w.is_finite()) or q.length_squared() < 1e6 or p.length() > 30000.0 or v.length() > 200.0: return
	_t = t
	fresh = 0.0
	_q = q.normalized()
	_com = p + _q * _cg
	_v = v
	_w = w.limit_length(20.0)
	steer_state = b.decode_s8(at + 36) / 127.0
	throttle_eff = b.decode_u8(at + 37) / 255.0
	input.throttle = throttle_eff
	input.brake = b.decode_u8(at + 38) / 255.0
	_rpm = b.decode_u16(at + 39)
	var g := b.decode_s8(at + 41)
	if g != gear:
		gear = g
		gear_changed.emit(g)
	var fl := b.decode_u8(at + 42)
	if visual.lights_on != bool(fl & 1): visual.set_lights(bool(fl & 1))
	frozen_controls = bool(fl & 2)
	fuel_cut = bool(fl & 4)
	on_track_wheels = (fl >> 3) & 7
	_slip = b.decode_u8(at + 43) / 60.0
	var x := b.decode_u8(at + 44)
	var n := (x >> 1) & 15
	if toots >= 0 and n != toots: tooted.emit()
	toots = n
	n = b.decode_u8(at + 63)
	if hits >= 0 and n != hits: struck.emit(Vector3(b.decode_s8(at + 64), b.decode_s8(at + 65), b.decode_s8(at + 66)) / 40.0, b.decode_u8(at + 67) / 8.0)
	hits = n
	_take_foot(b, at, bool(x & 1), t)


func _take_foot(b: PackedByteArray, at: int, out: bool, t: float) -> void:
	if not out:
		if on_foot: _step_in()
		return
	var p := Vector3(b.decode_float(at + 46), b.decode_float(at + 50), b.decode_float(at + 54))
	if not p.is_finite() or p.length() > 30000.0: return
	var dt := t - _ft
	_fv = ((p - _fp) / dt).limit_length(9.0) if on_foot and dt > 0.01 and dt < 1.0 else Vector3.ZERO
	_ft = t
	_fp = p
	_fyaw = b.decode_s16(at + 58) / 10000.0
	_gait = b.decode_u8(at + 60) / 100.0
	_posture = b.decode_u8(at + 61)
	_stand = b.decode_u8(at + 62) / 255.0
	if on_foot: return
	on_foot = true
	asleep = true
	if walker == null:
		walker = Avatar.figure(_me)
		walker.top_level = true
		walker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(walker)
	walker.visible = true
	walker.global_position = p
	walker.rotation = Vector3(0, _fyaw, 0)


func _step_in() -> void:
	on_foot = false
	asleep = false
	walker.visible = false
	_tag.position = Vector3(0, spec.dimensions.y + 0.45, 0)


## Dónde está la persona: en su coche o andando
func spot() -> Vector3: return walker.global_position if on_foot else global_position


## Dónde está ahora mismo según su último dato
func target(t: float) -> Transform3D:
	var dt := clampf(t - _t, 0.0, 0.45)
	var wl := _w.length()
	var half := Quaternion(_w / wl, wl * dt * 0.5) if wl > 0.001 else Quaternion.IDENTITY
	var q := (half * half * _q).normalized()
	return Transform3D(Basis(q), _com + half * _v * dt - q * _cg)


func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	if _t < 0.0: return
	var now: float = Net.tick()
	var xf := target(now)
	var here := st.transform
	var err := (xf * _cg) - (here * _cg)
	var dt := clampf(now - _t, 0.0, 0.45)
	var wl := _w.length()
	var v := Quaternion(_w / wl, wl * dt) * _v if wl > 0.001 else _v
	if fresh > 1.2: v = Vector3.ZERO
	if err.length() > 7.0 or _jump:
		_jump = false
		st.transform = xf
		st.linear_velocity = v
		st.angular_velocity = _w
		_ghost = true
		reset_physics_interpolation.call_deferred()
		return
	for i in st.get_contact_count():
		if st.get_contact_collider_object(i) is VehicleBody and st.get_contact_impulse(i).length() > mass * 0.15: _hold = 0.05
	_hold = minf(1.0, _hold + st.step / 0.45)
	var k := _hold * _hold
	var dq := (xf.basis.get_rotation_quaternion() * here.basis.get_rotation_quaternion().inverse()).normalized()
	if dq.w < 0.0: dq = -dq
	var ang := dq.get_angle()
	var turn := dq.get_axis() * ang if ang > 0.0005 else Vector3.ZERO
	st.linear_velocity = st.linear_velocity.lerp(v + err * 10.0, k)
	st.angular_velocity = st.angular_velocity.lerp((_w if fresh < 1.2 else Vector3.ZERO) + turn * 12.0, k)


func _physics_process(dt: float) -> void:
	if spec == null or _t < 0.0: return
	fresh += dt
	speed = linear_velocity.dot(-global_basis.z)
	engine_omega = lerpf(engine_omega, _rpm * TAU / 60.0, 1.0 - exp(-dt * 14.0))
	var hard := on_track_wheels > 0
	for w in wheels:
		w.omega = speed / spec.wheel_radius
		w.angle = fposmod(w.angle + w.omega * dt, TAU)
		w.steer = steer_state * spec.steer_lock if w.front else 0.0
		w.compression = w.preload_comp
		w.contact = true
		w.surface = ground if hard else Surfaces.GRASS
		w.slip = _slip if not w.front or input.brake > 0.5 else _slip * 0.6
		w.slide_v = maxf(0.0, w.slip - 0.9) * 5.0
		w.load_n = 4000.0
		w.normal = global_basis.y
		w.point = global_transform * Vector3(w.anchor.x, 0.0, w.anchor.z)


func _process(dt: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c == null: return
	if on_foot:
		var to := _fp + _fv * clampf(Net.tick() - _ft, 0.0, 0.3)
		var at := walker.global_position
		walker.global_position = to if at.distance_squared_to(to) > 36.0 else at.lerp(to, 1.0 - exp(-dt * 11.0))
		walker.rotation.y = lerp_angle(walker.rotation.y, _fyaw, 1.0 - exp(-dt * 11.0))
		var v := _fv.length()
		_phase = fposmod(_phase + dt * (v * TAU / lerpf(1.36, 2.35, clampf(_gait - 1.0, 0.0, 1.0)) if _gait > 0.1 and v > 0.15 else 1.4), TAU)
		Avatar.pose(walker, _phase, _gait, _posture, _stand)
		_tag.global_position = walker.global_position + Vector3(0, 2.15 * _stand + 0.2, 0)
	var d := c.global_position.distance_to(spot())
	visible = _t >= 0.0 and fresh < 6.0 and d < 900.0 and not veiled
	_tag.visible = d > 5.0 and d < 260.0
	_tag.modulate.a = clampf((260.0 - d) / 60.0, 0.0, 1.0) * (0.45 if fresh > 1.2 else 1.0)


## Decide si se puede chocar con él. mine: coche propio
func settle(mine: VehicleBody) -> void:
	var gone := fresh > 1.2 or not visible
	if gone: _ghost = true
	elif _ghost and global_position.distance_to(mine.global_position) > (spec.dimensions.z + mine.spec.dimensions.z) * 0.5 + 0.6: _ghost = false
	var on := solid and not _ghost
	collision_layer = 4 if on else 0
	collision_mask = 4 if on else 0


func touchless() -> void:
	_ghost = true
