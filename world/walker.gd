class_name Walker
extends CharacterBody3D
## La persona que lleva el coche, a pie: anda, corre, salta, sube bordillos y escaleras y no atraviesa ni paredes ni coches.
const LAYER := 32
const WALK := 1.9
const RUN := 5.6
const STEP := 0.42            ## alto del escalón que se sube sin saltar
const JUMP := 4.1
signal trod(surface: int)     ## un pie toca el suelo
signal fell(v: float)
var want := Vector2.ZERO      ## hacia dónde quiere ir (x, z del mundo), de 0 a 1
var fast := false
var hop := false
var yaw := 0.0
var phase := 0.0
var gait := 0.0
var pose := 0
var stand := 1.0
var still := false            ## lo mueve otro: sentado, hablando, entrando en el coche
var push := Vector3.ZERO      ## apartón cuando se te echa un coche encima
var look := {}
var fig: MultiMeshInstance3D
var surface := 0
var pep := 1.0                ## con un café se corre un poco más
var race := false             ## corriendo contra alguien: ritmo de carrera y esprint con aliento
var breath := 1.0
var _gasp := false
var _air := 0.0
var _foot := 0
var _steps: Array[AudioStreamPlayer3D] = []


func _init() -> void:
	collision_layer = LAYER
	collision_mask = 1 | 2 | 4 | 8 | 16
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.3
	platform_floor_layers = 1
	platform_wall_layers = 0
	safe_margin = 0.02
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.27
	c.height = 1.72
	cs.shape = c
	cs.position.y = 0.87
	add_child(cs)


func dress(a: Dictionary) -> void:
	look = a
	if fig: Avatar.dress(fig, a)
	else:
		fig = Avatar.figure(a)
		add_child(fig)


func _ready() -> void:
	for i in 2:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Efectos"
		p.unit_size = 2.6
		p.max_distance = 40.0
		add_child(p)
		_steps.append(p)


func place(at: Vector3, y: float) -> void:
	global_position = at
	yaw = y
	velocity = Vector3.ZERO
	want = Vector2.ZERO
	fig.rotation.y = y
	reset_physics_interpolation()


func pace() -> float: return Vector2(velocity.x, velocity.z).length()


func _physics_process(dt: float) -> void:
	if still:
		velocity = Vector3.ZERO
		_animate(dt, 0.0)
		return
	var top := (RUN if fast else WALK) * pep
	if race:
		if breath <= 0.0: _gasp = true
		elif breath > 0.3: _gasp = false
		var burst := fast and not _gasp
		breath = clampf(breath + dt * (-0.11 if burst else 0.055), 0.0, 1.0)
		top = (6.7 if burst else 4.95) * pep
	var goal := want.limit_length(1.0) * top
	var v := Vector2(velocity.x, velocity.z)
	var floor_ := is_on_floor()
	v = v.move_toward(goal, dt * ((26.0 if goal.length() > v.length() else 34.0) if floor_ else 7.0))
	velocity.x = v.x + push.x
	velocity.z = v.y + push.z
	push = push.move_toward(Vector3.ZERO, dt * 22.0)
	if floor_:
		if _air > 0.35: fell.emit(-velocity.y)
		_air = 0.0
		if hop: velocity.y = JUMP
	else:
		_air += dt
		velocity.y -= 9.81 * dt
	hop = false
	if floor_ and v.length() > 0.2: _climb(Vector3(v.x, 0, v.y) * dt)
	move_and_slide()
	var real := Vector2(velocity.x, velocity.z).length()
	if want.length() > 0.08:
		yaw = rotate_toward(yaw, atan2(-want.x, -want.y), dt * (10.0 if fast else 8.0))
	fig.rotation.y = yaw
	_animate(dt, real)


## Bordillos y peldaños: si algo bajo corta el paso, se sube encima
func _climb(m: Vector3) -> void:
	var ahead := m.normalized() * maxf(m.length(), 0.03)
	if not test_move(global_transform, ahead): return
	var up := global_transform.translated(Vector3.UP * STEP)
	if test_move(global_transform, Vector3.UP * STEP): return
	var over := ahead.normalized() * (0.14 + m.length())
	if test_move(up, over): return
	var hit := KinematicCollision3D.new()
	if not test_move(up.translated(over), Vector3.DOWN * (STEP + 0.05), hit) or hit.get_normal().y < 0.7: return
	var rise := STEP + hit.get_travel().y
	if rise > 0.02 and rise <= STEP + 0.01: global_position.y += rise + 0.01


func _animate(dt: float, v: float) -> void:
	var g := 0.0
	if v > 0.15: g = clampf(v / 1.45, 0.0, 1.0) if v < 2.4 else 1.0 + clampf((v - 2.4) / 2.8, 0.0, 1.0)
	gait = move_toward(gait, g, dt * 6.0)
	var before := phase
	phase += dt * (v * TAU / lerpf(1.36, 2.35, clampf(gait - 1.0, 0.0, 1.0)) if v > 0.15 else 1.4)
	if v > 0.4 and is_on_floor() and int(before / PI) != int(phase / PI): _tread(v)
	phase = fposmod(phase, TAU)
	Avatar.pose(fig, phase, gait if _air < 0.12 or still else 1.5, pose, stand)


func _tread(v: float) -> void:
	surface = _under()
	trod.emit(surface)
	_foot = 1 - _foot
	var n := "duro"
	if surface in [Surfaces.GRASS, Surfaces.SNOW]: n = "hierba"
	elif surface in [Surfaces.GRAVEL, Surfaces.DIRT]: n = "grava"
	var p := _steps[_foot]
	p.stream = load("res://assets/audio/paso_%s%d.wav" % [n, _foot + 1])
	p.volume_db = lerpf(-15.0, -7.0, clampf(v / RUN, 0.0, 1.0))
	p.pitch_scale = randf_range(0.93, 1.07)
	p.play()


func _under() -> int:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position - Vector3(0, 0.4, 0), 3)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return int(h.collider.get_meta("surface", 0)) if not h.is_empty() else 0
