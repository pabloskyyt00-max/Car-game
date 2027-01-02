class_name OnFoot
extends Node3D
## Bajar del coche y andar por el mundo: el cuerpo, la cámara, los mandos y lo que se puede hacer con lo que haya cerca.
enum { CAR, OUT, WALK, IN, SIT, TALK }
const VIEWS := ["Al hombro", "Más lejos", "En primera persona"]
const EYE := 1.63
signal left_car
signal back_in
var roam: Roam
var state := CAR
var body: Walker
var yaw := 0.0
var pitch := -0.08
var view_now := 0
var spot := {}                         ## lo que hay al alcance: {at, r, text, act}
var sources: Array[Callable] = []      ## cada una devuelve las cosas que ofrece cerca de un punto: [{at, r, text, act}]
var chat := {}                         ## con quién se habla: {at (cabeza), cb}
var lamp: SpotLight3D
var pilot := {}                        ## la autoprueba manda aquí: {want, fast, hop}
var _t := 0.0
var _scan := 0.0
var _dist := 2.6
var _blend := 1.0
var _from := Transform3D()
var _fov := 62.0
var _seat := {}                        ## por dónde se entra y se sale: {at, dir}
var _to := Vector3.INF
var _dry := Vector3.ZERO
var _dry_t := 0.0
var _cap := false
var _seen_cap := false
var _idle := 0.0
var _mouse := Vector2.ZERO
var _seat_bench := {}
var _lamp_on := false
var _glass: Node3D                     ## el catalejo por el que se mira
var zoom := 14.0
var _wide := false
var _bob := 0.0
var _wave := 0.0
var walked := 0.0                      ## segundos a pie en esta salida (para la ayuda)

var on: bool:
	get: return state != CAR


func setup(r: Roam) -> void:
	roam = r
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view_now = clampi(int(Settings.data.foot_view), 0, 2)


func pos() -> Vector3: return body.global_position if on else roam.player.global_position


# --- Bajar y subir ---------------------------------------------------------------------------------------------------------
## Por qué no puedes bajarte ahora ("" si puedes)
func why_not() -> String:
	var c := roam.player
	if not roam.ready_to_run or roam.replay.on: return "Ahora no"
	if roam.session: return "En plena carrera no puedes bajarte"
	if roam.wanted(): return "Con la policía detrás no puedes bajarte"
	if roam.goals.route.size() > 0: return "Termina antes la ruta"
	if c is Moto and (c as Moto).down: return "Espera a levantarte"
	if absf(c.speed) > 1.5 or c.linear_velocity.length() > 2.0: return Loc.f("Para %s para bajarte", ("la moto" if c.spec.bike else "el coche"))
	if c.global_position.y < -0.2: return "Aquí hay demasiada agua"
	_seat = _door(c.global_position + c.global_basis.x * (-1.0 if c.spec.bike else float(signf(c.spec.cam_cockpit.x))))      # de una moto se baja por el lado de la pata
	return "" if _seat.size() else "No hay sitio para bajarse" if c.spec.bike else "No hay sitio para abrir la puerta"


## La puerta más cercana a un punto que tenga sitio delante: {at (suelo), dir (hacia fuera), y (rumbo)}
func _door(near: Vector3) -> Dictionary:
	var c := roam.player
	var hw := c.spec.dimensions.x * 0.5
	var z: float = c.spec.cam_cockpit.z - 0.15 if not c.spec.bike else 0.15
	var l := c.to_local(near)
	var s := 1.0 if l.x >= 0.0 else -1.0
	for q in [[s, z, 0.42], [-s, z, 0.42], [s, z, 0.75], [-s, z, 0.75], [0.0, float(c.spec.vis.z_rear) + 0.55, 0.0], [0.0, float(c.spec.vis.z_front) - 0.55, 0.0]]:
		var p := c.to_global(Vector3(float(q[0]) * (hw + float(q[2])), 0.4, float(q[1])))
		var f := floor_at(p)
		if f == Vector3.INF or absf(f.y - c.global_position.y) > 0.9 or not _free(f): continue
		var d := (c.global_basis.x * float(q[0])) if q[0] != 0.0 else c.global_basis.z * signf(float(q[1]))
		d.y = 0.0
		return {"at": f, "dir": d.normalized()}
	return {}


## De un coche se sale agachado y pegado a la puerta; de una moto, de pie y pasando la pierna
func _low() -> float: return 0.72 if roam.player.spec.bike else 0.1
func _step() -> float: return 0.42 if roam.player.spec.bike else 0.18


func floor_at(p: Vector3, up := 1.6, down := 3.0) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * up, p + Vector3.DOWN * down, 1 | 2)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() and h.normal.y > 0.5 else Vector3.INF


## ¿Cabe una persona de pie aquí?
func _free(f: Vector3) -> bool:
	var sh := CapsuleShape3D.new()
	sh.radius = 0.25
	sh.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), f + Vector3(0, 1.05, 0))
	q.collision_mask = 2 | 4 | 8 | 16
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## La acción de bajar y subir: la tecla, el botón del mando y el de la pantalla
func toggle() -> void:
	if roam.stopped(): return
	if state == CAR:
		var no := why_not()
		if no == "": leave()
		else: roam.hud.show_message(no, "warn")
	elif state == WALK:
		if _near_car(4.5): enter()
		else: roam.hud.show_message(Loc.f("Acércate a tu %s para subir", roam.player.spec.noun()), "info")


func leave() -> void:
	var c := roam.player
	_make()
	_from = roam.rig.cam.global_transform
	_fov = roam.rig.cam.fov
	_blend = 0.0
	c.input = DriverInput.new()
	c.visual.set_inside(false)
	CarAudio.set_inside(false)
	state = OUT
	_t = 0.0
	var d: Vector3 = _seat.dir
	body.process_mode = Node.PROCESS_MODE_INHERIT
	body.visible = true
	body.still = true
	body.stand = _low()
	body.pose = 0
	body.place(_seat.at - d * _step(), atan2(-d.x, -d.z))
	yaw = atan2(c.global_basis.z.x, c.global_basis.z.z) if view_now < 2 else body.yaw
	pitch = -0.10
	_dry = _seat.at
	_noise("t_clac" if c.spec.bike else "puerta_abre", _seat.at)
	c.asleep = true
	roam._more.foot = body
	walked = minf(walked, 9.0) if walked > 0.0 else 0.0
	roam.goals.pause(true)
	_center(body)
	if roam.touch: roam.touch.mode(true)
	left_car.emit()


func enter() -> void:
	if state != WALK: return
	_seat = _door(body.global_position)
	if _seat.is_empty():
		var c := roam.player      # coche contra una pared por todas partes: se entra igualmente
		_seat = {"at": body.global_position, "dir": (body.global_position - c.global_position).normalized()}
	state = IN
	_t = 0.0
	spot = {}
	body.still = true


## De vuelta al volante, sin más: al viajar, al entrar en una carrera o al acabar la partida
func home() -> void:
	if state == CAR: return
	state = CAR
	spot = {}
	chat = {}
	_blend = 1.0
	body.visible = false
	body.process_mode = Node.PROCESS_MODE_DISABLED
	if lamp: lamp.visible = false
	var c := roam.player
	c.asleep = false
	roam._more.erase("foot")
	roam.goals.pause(roam.session != null)
	_center(null)
	_grab(false)
	roam.rig.set_mode(roam.rig.mode)
	roam.rig.follow_reset()
	if roam.touch: roam.touch.mode(false)
	back_in.emit()


func _make() -> void:
	if body: return
	body = Walker.new()
	body.dress(Avatar.mine())
	add_child(body)
	body.fell.connect(func(v: float) -> void: PlayerInput.rumble(clampf(v / 12.0, 0.0, 1.0), clampf(v / 14.0, 0.0, 1.0), 0.15))
	lamp = SpotLight3D.new()
	lamp.spot_range = 22.0
	lamp.spot_angle = 30.0
	lamp.light_energy = 11.0
	lamp.light_color = Color(1.0, 0.96, 0.88)
	lamp.shadow_enabled = false
	lamp.visible = false
	add_child(lamp)


## Quién marca el centro del mundo: a pie, tú; al volante, el coche
func _center(n: Node3D) -> void:
	roam.people.me = n
	roam.traffic.me = n


func dress() -> void:
	if body: body.dress(Avatar.mine())


func _noise(n: String, at: Vector3) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/audio/%s.wav" % n)
	p.bus = "Efectos"
	p.unit_size = 5.0
	add_child(p)
	p.global_position = at + Vector3.UP
	p.finished.connect(p.queue_free)
	p.play()


func _near_car(r: float) -> bool:
	return _gap_to(roam.player, pos()) < r


## Distancia a la carrocería de un coche
static func _gap_to(c: Car, p: Vector3) -> float:
	var l := c.to_local(p)
	var h := c.spec.dimensions * 0.5
	var dz := maxf(maxf(float(c.spec.vis.z_front) - l.z, l.z - float(c.spec.vis.z_rear)), 0.0)
	return Vector3(maxf(absf(l.x) - h.x, 0.0), maxf(absf(l.y - 0.7) - 1.2, 0.0), dz).length()


## Te trae el coche a la calzada más cercana
func bring_car() -> bool:
	var h := roam.net.locate(pos(), 400.0)
	if h.is_empty() or h[0].lanes.is_empty(): return false
	var e: RoadNet.Edge = h[0]
	var s := clampf(float(h[1]) + 6.0, minf(e.ia + 8.0, e.length * 0.5), maxf(e.length - e.ib - 8.0, e.length * 0.5))
	var way := 1.0
	var side: Vector3 = e.side(s, e.hw - 1.15)
	if side.distance_to(pos()) > e.side(s, -e.hw + 1.15).distance_to(pos()): way = -1.0
	roam._drop(Transform3D(Basis.looking_at(e.dir(s) * way), RoadNet.level(e, e.side(s, (e.hw - 1.15) * way))))
	return true


# --- Cada paso ---------------------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if state == CAR or not roam.ready_to_run: return
	_t += dt
	walked += dt
	match state:
		OUT:
			var k := smoothstep(0.0, 0.62, _t)
			body.stand = lerpf(_low(), 1.0, k)
			body.global_position = (_seat.at as Vector3) - (_seat.dir as Vector3) * _step() * (1.0 - k)
			if not roam.player.spec.bike and _t > 0.55 and _t - dt <= 0.55: _noise("puerta_cierra", _seat.at)
			if _t > 0.75:
				state = WALK
				body.still = false
		IN: _get_in(dt)
		WALK: _walk(dt)
		SIT:
			if _glass:
				zoom = clampf(zoom + _wish().rotated(yaw).y * dt * 14.0, 5.0, 26.0)
				if body.hop or pilot.get("hop", false): stand_up()
			elif _wish().length() > 0.4 or body.hop or pilot.get("hop", false): stand_up()
		TALK: body.still = true
	if state == CAR: return
	if _wave > 0.0:
		_wave -= dt
		if state == WALK: body.pose = 9 if _wave > 0.0 else 0
		elif state == SIT and _glass == null: body.pose = 5 if _wave > 0.0 else 4
		else: _wave = 0.0
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.12
		_look_for()


func _get_in(dt: float) -> void:
	var to: Vector3 = _seat.at - body.global_position
	to.y = 0.0
	if _to != Vector3.INF or to.length() > 0.12 and _t < 1.6:
		body.global_position += to.limit_length(dt * 3.2)
		body.global_position.y = lerpf(body.global_position.y, _seat.at.y, 0.2)
		body.yaw = rotate_toward(body.yaw, atan2(-to.x, -to.z), dt * 12.0)
		body.fig.rotation.y = body.yaw
		body._animate(dt, 2.4)
		if to.length() < 0.14: _to = Vector3.INF
		return
	var bike := roam.player.spec.bike
	if body.stand > 0.99: _noise("t_clac" if bike else "puerta_abre", _seat.at)
	body.stand = move_toward(body.stand, _low(), dt * (1.0 if bike else 2.6))
	body.yaw = rotate_toward(body.yaw, atan2(-_seat.dir.x, -_seat.dir.z), dt * 12.0)
	body.fig.rotation.y = body.yaw
	body.global_position += (-(_seat.dir as Vector3)) * dt * (1.2 if bike else 0.45)
	if body.stand <= _low() + 0.01:
		if not bike: _noise("puerta_cierra", _seat.at)
		home()


## Hacia dónde se quiere ir, ya girado según la cámara
func _wish() -> Vector2:
	if roam.stopped(): return Vector2.ZERO
	if pilot.has("want"): return pilot.want
	var v := Vector2.ZERO
	if PlayerInput.last_device == "mando":
		for d in PlayerInput.pads():
			var l := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
			if l.length() > v.length(): v = l
		var dz := maxf(0.15, float(Settings.data.deadzone))
		v = v.normalized() * clampf((v.length() - dz) / (0.92 - dz), 0.0, 1.0) if v.length() > dz else Vector2.ZERO
	else: v = Vector2(Input.get_action_strength("der") - Input.get_action_strength("izq"), Input.get_action_strength("freno") - Input.get_action_strength("gas")).limit_length(1.0)
	if PlayerInput.touch.active and (PlayerInput.touch.walk as Vector2).length() > 0.05: v = PlayerInput.touch.walk
	return v.rotated(-yaw)


func _walk(dt: float) -> void:
	var ok := roam.world.solid_at(body.global_position)
	body.still = not ok
	if not ok: return
	var w := _wish()
	body.want = w
	var pad := PlayerInput.last_device == "mando"
	body.fast = w.length() > 0.5 and (pilot.get("fast", false) or Input.is_physical_key_pressed(KEY_SHIFT) or PlayerInput.touch.run or pad and PlayerInput.pads().any(func(d: int) -> bool: return Input.is_joy_button_pressed(d, JOY_BUTTON_X) or Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > 0.4))
	if pilot.get("hop", false):
		body.hop = true
		pilot.hop = false
	_dodge()
	var p := body.global_position
	_dry_t -= dt
	if _dry_t < 0.0 and body.is_on_floor() and p.y > -0.05:
		_dry_t = 0.5
		_dry = p
	if p.y < -0.75 or p.y < _dry.y - 60.0:
		body.place(_dry, body.yaw)
		roam.hud.show_message("Hasta aquí: el agua cubre" if p.y > -3.0 else "¡Uy! Por ahí no hay suelo", "warn")


## Un coche se te viene encima: te apartas de un salto. No se atropella a nadie.
func _dodge() -> void:
	if body.push != Vector3.ZERO: return
	var p := body.global_position
	for c: Node3D in roam.traffic.cars + roam.people.others:
		if not is_instance_valid(c): continue
		var rel := p - c.global_position
		if rel.length_squared() > 900.0: continue
		var v: Vector3 = c.forward() * c.v if c is TrafficCar and c.driving else c.linear_velocity
		v.y = 0.0
		rel.y = 0.0
		if v.length() < 3.0 or rel.dot(v) < 0.0: continue
		var t := rel.dot(v) / v.length_squared()
		var miss := rel - v * t
		if t > 0.55 or miss.length() > 1.45: continue
		var side := v.normalized().cross(Vector3.UP)
		if side.dot(miss) < 0.0: side = -side
		body.push = side * 7.5
		PlayerInput.rumble(0.6, 0.6, 0.2)
		roam.hud.show_message("¡Cuidado!", "warn")
		return


# --- Lo que hay cerca --------------------------------------------------------------------------------------------------------
func _look_for() -> void:
	if state == SIT: return
	spot = {}
	if state != WALK or roam.stopped(): return
	var p := body.global_position
	var l: Array = []
	if _near_car(1.7): l.append({"at": roam.player.global_position, "r": 9.0, "text": "Subir a la moto" if roam.player.spec.bike else "Subir al coche", "act": enter, "pri": 0.6, "car": true})
	for s in sources: l.append_array(s.call(p))
	var best := INF
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	for q in l:
		var to: Vector3 = q.at - p
		to.y = 0.0
		var d := to.length()
		if d > float(q.r): continue
		var k := (0.0 if q.get("car", false) else d) - 1.1 * f.dot(to.normalized()) + float(q.get("pri", 0.0))
		if k < best:
			best = k
			spot = q


func use() -> void:
	if roam.stopped(): return
	if not state in [WALK, SIT] or spot.is_empty(): return
	var act: Callable = spot.act
	act.call()


func sit(at: Vector3, face: float, act := Callable()) -> void:
	state = SIT
	_seat_bench = {"back": body.global_position}
	body.still = true
	body.pose = 4
	body.place(at, face)
	yaw = face + 2.6
	pitch = -0.12
	spot = {"at": at, "r": 5.0, "text": "Levantarte" if not act.is_valid() else "Esperar un rato", "act": act if act.is_valid() else stand_up}


## Mirar por un catalejo: la cámara se acerca; adelante y atrás cambian el aumento
func scope(n: Node3D) -> void:
	state = SIT
	_glass = n
	zoom = 14.0
	_seat_bench = {"back": body.global_position}
	body.still = true
	body.pose = 0
	yaw = n.global_rotation.y + PI
	pitch = 0.0
	spot = {"at": n.global_position, "r": 5.0, "text": "Dejar de mirar", "act": stand_up}


func stand_up() -> void:
	if state != SIT: return
	_glass = null
	state = WALK
	pilot.erase("hop")
	body.hop = false
	body.pose = 0
	body.still = false
	body.place(_seat_bench.back, body.yaw)


## Se pone a hablar: la cámara encuadra a la otra persona. at es su cabeza.
func begin_talk(at: Vector3, wide := false) -> void:
	state = TALK
	_wide = wide
	spot = {}
	chat = {"at": at}
	body.still = true
	body.want = Vector2.ZERO
	var to := at - body.global_position
	body.yaw = atan2(-to.x, -to.z)
	body.fig.rotation.y = body.yaw
	body.reset_physics_interpolation()
	_from = roam.rig.cam.global_transform
	_blend = 0.0
	_grab(false)


func end_talk() -> void:
	if state != TALK: return
	state = WALK
	var to: Vector3 = chat.at - body.global_position
	yaw = atan2(-to.x, -to.z)
	pitch = -0.06
	chat = {}
	_from = roam.rig.cam.global_transform
	_blend = 0.0
	body.still = false


## Saludar con la mano. Quien te ve, contesta.
func wave() -> void:
	if not state in [WALK, SIT] or _glass or _wave > 0.0: return
	_wave = 1.9
	if state == WALK and body.pace() < 0.3: body.yaw = yaw if view_now < 2 else body.yaw
	if roam.street: roam.street.hail(pos(), Vector3(-sin(yaw), 0, -cos(yaw)))


## El botón de saltar de la pantalla
func jump() -> void:
	if state in [WALK, SIT]: body.hop = true


func torch() -> void:
	_lamp_on = not _lamp_on
	_noise("t_clac", pos())


# --- Mirar -------------------------------------------------------------------------------------------------------------------
func _unhandled_input(ev: InputEvent) -> void:
	if state == CAR or roam.stopped(): return
	if ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if _cap and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or ev.button_mask != 0: _mouse += ev.relative
	elif ev is InputEventMouseButton and ev.pressed and _cap and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var k: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		if k in [KEY_E, KEY_ENTER, KEY_KP_ENTER]: use()
		elif k == KEY_SPACE and state in [WALK, SIT]: body.hop = true
		else: return
		get_viewport().set_input_as_handled()
	elif ev is InputEventJoypadButton and ev.pressed:
		if ev.button_index == JOY_BUTTON_A: use()
		elif ev.button_index == JOY_BUTTON_B and state in [WALK, SIT]: body.hop = true
		else: return
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	_grab(state != CAR and state != TALK and not roam.stopped() and PlayerInput.last_device == "teclado" and not Settings.is_mobile() and not DisplayServer.is_touchscreen_available())
	if state == CAR: return
	if lamp:
		lamp.visible = _lamp_on and state != TALK
		if lamp.visible: lamp.global_transform = Transform3D(Basis.from_euler(Vector3(pitch - 0.02, yaw, 0)), body.get_global_transform_interpolated().origin + Vector3(0, 1.45, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.3)
	if roam.stopped(): return
	var s := float(Settings.data.foot_sens) * (1.0 if _glass == null else zoom / 60.0)
	var look := _mouse * 0.0023 * s
	_mouse = Vector2.ZERO
	if PlayerInput.last_device == "mando":
		for d in PlayerInput.pads():
			var l := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
			if l.length() > 0.16: look += l.normalized() * pow((l.length() - 0.16) / 0.84, 1.6) * Vector2(3.0, 2.0) * dt * s
	look += PlayerInput.touch.look * 0.0042 * s
	PlayerInput.touch.look = Vector2.ZERO
	if Settings.data.foot_invert: look.y = -look.y
	yaw = wrapf(yaw - look.x, -PI, PI)
	pitch = clampf(pitch - look.y, -1.25, 0.95)
	_idle = 0.0 if look != Vector2.ZERO else _idle + dt
	# con el dedo o el mando, la cámara se va poniendo detrás de ti
	if view_now < 2 and state == WALK and _idle > 0.9 and PlayerInput.last_device != "teclado" and body.pace() > 0.8:
		var off := wrapf(body.yaw - yaw, -PI, PI)
		if absf(off) < 2.4: yaw += off * (1.0 - exp(-dt * 0.9))


## Con teclado, el ratón se queda dentro de la ventana para mirar
func _grab(v: bool) -> void:
	if v and Settings.is_web():      # Escape suelta el ratón sin que el juego lo vea: se toma como una pausa
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: _seen_cap = true
		elif _seen_cap:
			_seen_cap = false
			_cap = false
			roam.pause_requested.emit()
			return
	if v == _cap: return
	_cap = v
	_seen_cap = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if v else Input.MOUSE_MODE_VISIBLE


func next_view() -> void:
	view_now = (view_now + 1) % VIEWS.size()
	Settings.data.foot_view = view_now
	Settings.save_settings()
	roam.hud.show_message(VIEWS[view_now], "info")


func _exit_tree() -> void:
	if _cap: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## La cámara, a pie. La llama CameraRig en cada fotograma.
func view(cam: Camera3D, dt: float) -> void:
	var h := Avatar.height(body.look)
	var at := body.get_global_transform_interpolated().origin
	var eye := at + Vector3(0, EYE * h * lerpf(0.62, 1.0, body.stand) - (0.43 if state == SIT else 0.0), 0)
	var xf := Transform3D()
	var fov: float = Settings.data.fov
	var show_me := true
	if _glass:
		xf = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), _glass.global_position + Vector3(0, 1.42, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.46)
		show_me = false
		fov = zoom
	elif state == TALK:
		var to: Vector3 = chat.at - eye
		var f := Vector3(to.x, 0, to.z).normalized()
		var r := f.cross(Vector3.UP)
		var from := eye - f * 0.62 - r * 0.42 + Vector3(0, 0.05, 0)
		from = _clear(eye, from, 0.12)
		xf = Transform3D(Basis(), from).looking_at((chat.at as Vector3) - r * from.distance_to(chat.at) * (0.28 if not _wide else 0.34) + Vector3(0, -0.05, 0))
		fov = 44.0 if not _wide else 62.0
		show_me = from.distance_to(eye) > 0.5
	else:
		var b := Basis.from_euler(Vector3(pitch, yaw, 0))
		if view_now == 2 and state != SIT:
			_bob += body.pace() * dt * 2.3
			xf = Transform3D(b, eye + Vector3(0, 0.05 + sin(_bob * 2.0) * 0.018 * minf(body.pace(), 3.0) * 0.6, 0) + Vector3(-sin(body.yaw), 0, -cos(body.yaw)) * 0.10)
			show_me = false
			fov += 6.0
		else:
			var want: float = 4.4 if state == SIT else [2.35, 4.6][mini(view_now, 1)]
			var pivot := _clear(eye, eye + b.x * (0.42 if view_now == 0 else 0.15) + Vector3(0, 0.08, 0), 0.15)
			var end := _clear(pivot, pivot + b.z * want, 0.22)
			var d := pivot.distance_to(end)
			_dist = d if d < _dist else lerpf(_dist, d, 1.0 - exp(-dt * 4.0))
			xf = Transform3D(b, pivot + b.z * _dist)
			show_me = _dist > 0.75
			fov += 5.0 * clampf((body.pace() - 2.5) / 3.0, 0.0, 1.0)
	body.fig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Lite.on() else (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if show_me else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	body.fig.visible = show_me or not Lite.on()
	if _blend < 1.0:
		_blend = minf(1.0, _blend + dt / (0.75 if state != TALK else 0.45))
		var k := smoothstep(0.0, 1.0, _blend)
		xf = Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(xf.basis.get_rotation_quaternion(), k)), _from.origin.lerp(xf.origin, k))
	_fov = lerpf(_fov, fov, 1.0 - exp(-dt * 7.0))
	cam.global_transform = xf
	cam.fov = clampf(_fov, 5.0, 100.0)


## Hasta dónde puede ir la cámara sin meterse en nada
func _clear(a: Vector3, b: Vector3, margin: float) -> Vector3:
	var d := b - a
	if d.length() < 0.01: return b
	var q := PhysicsRayQueryParameters3D.create(a, b + d.normalized() * margin, 1 | 2 | 4 | 8)
	q.hit_from_inside = false
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty(): return b
	return a + d.normalized() * maxf(0.0, a.distance_to(h.position) - margin)
