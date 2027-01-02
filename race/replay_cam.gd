class_name ReplayCam
extends Node3D
## Realización de las repeticiones. Como lo grabado ya se sabe entero, cada cámara se planta donde el coche va a pasar y se comprueba con
## rayos que nada lo tape. En «Realización» se van relevando; también se puede fijar una.
enum { AUTO, TV, HELI, CHASE, FRONT, WHEEL, HOOD, COCKPIT, FREE }
const NAMES := ["Realización", "A pie de pista", "Helicóptero", "Persecución", "Por delante", "Rueda", "Capó", "Habitáculo", "Cámara libre"]
const SPOTS := 12             ## sitios que se prueban para cada cámara fija
var r: Replay
var cam: Camera3D
var mode := AUTO
var shot := {}                ## plano en curso: {kind, a, b, at, side, h, back}
var shots: Array = []         ## los planos ya decididos, por si se rebobina
var yaw := 0.6                ## cámara libre
var pitch := 0.18
var dist := 6.5
var away := false             ## manda otra cámara (el modo foto)
var _aim := Vector3.ZERO
var _pos := Vector3.ZERO
var _rel := Vector3.ZERO       ## lo mismo, respecto al coche: así la suavidad no depende de lo que corra
var _off := Vector3.ZERO
var _fov := 40.0
var _fresh := true
var _inside: Car
var _n := 0
var _rng := RandomNumberGenerator.new()


func setup(rep: Replay) -> void:
	r = rep
	cam = Camera3D.new()
	cam.near = 0.06
	cam.far = 9000.0
	add_child(cam)
	cam.make_current()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.seed = 11


func set_mode(m: int) -> void:
	mode = posmod(m, NAMES.size())
	if mode == COCKPIT and not can_sit(): mode = FREE
	if mode == WHEEL and car() and car().visual.solid_far: mode = HOOD
	cut()


## Solo tu coche lleva el salpicadero encendido
func can_sit() -> bool:
	var c := car()
	return c != null and c.is_player and not c.visual.solid_far


func car() -> Car: return r.car_of(r.who)


## Cambio de golpe: el siguiente fotograma no arrastra nada del anterior
func cut() -> void:
	shot = {}
	_fresh = true


## A quién se tapa o se destapa el interior
func _sit(c: Car) -> void:
	if _inside == c: return
	if _inside and is_instance_valid(_inside): _inside.visual.set_inside(false)
	if c: c.visual.set_inside(true)
	CarAudio.set_inside(c != null)
	_inside = c


func _exit_tree() -> void: _sit(null)


# --- Decidir el plano --------------------------------------------------------------------------------------------------------------
func _pick() -> void:
	for s in shots:
		if s.who == r.who and s.mode == mode and r.t >= float(s.a) and r.t < float(s.b):
			shot = s
			_fresh = true
			return
	var kind := mode
	if mode == AUTO:
		var last: int = shot.get("kind", -1)
		var w := {TV: 10.0, HELI: 2.2, CHASE: 2.0, FRONT: 1.8, WHEEL: 1.0, HOOD: 0.9, COCKPIT: 1.3 if can_sit() else 0.0}
		if car().visual.solid_far: w[WHEEL] = 0.0
		if last != TV and last >= 0: w[TV] = 30.0      # entre dos planos a bordo, casi siempre uno desde fuera
		elif last == TV: w[TV] = 4.0
		w.erase(last if last != TV else -1)
		var sum := 0.0
		for k in w: sum += w[k]
		var x := _rng.randf() * sum
		kind = TV
		for k in w:
			x -= w[k]
			if x <= 0.0:
				kind = k
				break
		if car().linear_velocity.length() < 6.0 and kind in [WHEEL, HOOD, COCKPIT]: kind = TV
	var s := {"who": r.who, "mode": mode, "kind": kind, "a": r.t, "b": r.t + _rng.randf_range(3.6, 6.0), "side": 1.0 if _rng.randf() < 0.5 else -1.0, "at": Vector3.ZERO, "h": 1.0, "back": 1.0}
	if kind == TV and not _plant(s):
		s.kind = HELI if _open_sky(r.t) else CHASE
		s.b = r.t + 3.5
	if s.kind == HELI:
		s.h = _rng.randf_range(13.0, 22.0)
		s.back = _rng.randf_range(12.0, 20.0)
		if not _open_sky(r.t): s.kind = CHASE
	if s.kind == CHASE:
		s.h = _rng.randf_range(0.75, 1.5)
		s.back = _rng.randf_range(4.6, 6.4)
	shot = s
	shots.append(s)
	if shots.size() > 200: shots.pop_front()
	_fresh = true


func _space() -> PhysicsDirectSpaceState3D: return r.game.get_world_3d().direct_space_state


func _clear(from: Vector3, to: Vector3) -> bool:
	if _green(from, to): return false
	return _space().intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()


## Lo que tapa sin tener colisión: árboles, arbustos y público
func _green(from: Vector3, to: Vector3, margin := 0.0) -> bool:
	if r.game is Roam: return (r.game as Roam).world.covered(from, to, margin)
	return r.game.track.cover.blocks(from, to, margin)


## ¿Hay cielo encima? Bajo un puente o en un túnel no cabe un helicóptero
func _open_sky(t: float) -> bool:
	for k in 4:
		var w := r.tape.where(r.who, t + k * 1.2)
		if w.size() and not _clear(w[0] + Vector3(0, 1.5, 0), w[0] + Vector3(0, 26, 0)): return false
	return true


## Planta una cámara fija junto a lo que el coche va a recorrer. false si no hay sitio con buena vista.
func _plant(s: Dictionary) -> bool:
	var tp := r.tape
	var best := -INF
	var good := 0
	var td: TrackData = r.game.track.data if r.game.track and r.game.track.data else null
	for k in SPOTS:
		var ahead := _rng.randf_range(1.0, 3.8)
		var w := tp.where(r.who, minf(r.t + ahead, r.b))
		if w.is_empty(): continue
		var p: Vector3 = w[0]
		var v: Vector3 = w[1]
		var f := Vector3(v.x, 0, v.z)
		if f.length() < 1.0: f = -Basis(w[2]).z
		f = f.normalized()
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var out := _rng.randf_range(4.5, 13.0)
		if k > SPOTS / 2: out = _rng.randf_range(3.2, 7.0)
		var c := p + Vector3(-f.z, 0, f.x) * side * out
		var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 3.5, 0), c - Vector3(0, 9, 0), 1)
		var hit := _space().intersect_ray(q)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.6: continue
		c = hit.position + Vector3(0, [0.45, 1.1, 1.7, 2.6, 3.4, 5.2][_rng.randi() % 6], 0)
		var others := false
		for n in r.cast():      # ni encima de otro coche ni en su camino
			for u in [0.0, 1.0, 2.0, 3.0, 4.0]:
				var o := tp.where(n, r.t + u)
				if o.size() and (o[0] as Vector3).distance_squared_to(c) < 7.5: others = true
		if others or _green(c, c, 0.8): continue
		var seen := 0
		var end := r.t
		var lost := 0
		for u in 16:
			var tt := r.t + u * 0.5
			if tt > r.b: break
			var o := tp.where(r.who, tt)
			if o.is_empty(): break
			var to: Vector3 = o[0] + Vector3(0, 0.7, 0)
			var d := to.distance_to(c)
			if d > 130.0 or not _clear(c, to):
				lost += 1
				if lost > 1 or u < 2: break      # un poste que pasa por delante se perdona
				continue
			lost = 0
			seen += 1
			end = tt
			if u > 4 and d > 75.0 and (o[1] as Vector3).dot(to - c) > 0.0: break
		var dur := end - r.t
		if dur < 1.6: continue
		var score := minf(dur, 6.0) * 2.0 + _rng.randf() * 3.0 - maxf(0.0, dur - 8.0)
		if td: # por fuera de la curva se ve venir el coche
			var sm := td.project(p)
			var cv := td.sample(td.curv, sm.x)
			if absf(cv) > 0.004 and signf(cv) != signf(side): score += 1.5
		good += 1
		if score > best:
			best = score
			s.at = c
			s.b = r.t + clampf(dur, 1.6, 8.0)
		if good >= 3: break
	return best > -INF


# --- Mover la cámara -----------------------------------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	var c := car()
	if away: _sit(null)
	if c == null or not r.on or away: return
	var real := minf(dt / maxf(Engine.time_scale, 0.001), 0.1)
	if mode in [AUTO, TV] and (shot.is_empty() or r.t >= float(shot.b) or r.t < float(shot.a) - 0.02): _pick()
	elif shot.is_empty(): _pick()
	var kind: int = shot.kind if mode != FREE else FREE
	var k := real * clampf(absf(r.rate), 0.0, 4.0) if r.rate != 0.0 else real
	var ease_ := func(sp: float) -> float: return 1.0 if _fresh else 1.0 - exp(-k * sp)
	var xf := c.global_transform
	var body := xf.origin + Vector3(0, c.spec.dimensions.y * 0.45, 0)
	var v := c.linear_velocity
	_sit(c if kind == COCKPIT else null)
	var tm := r.t
	match kind:
		TV:
			_pos = shot.at
			var d := _pos.distance_to(body)
			_aim = body
			_fov = lerpf(_fov, clampf(rad_to_deg(2.0 * atan(2.7 / maxf(3.0, d))), 6.5, 62.0), ease_.call(4.0))
			var j := 0.0012 * d * 0.05      # pulso del cámara
			_look(_pos, _aim + Vector3(sin(tm * 2.1), sin(tm * 2.9 + 1.0), sin(tm * 1.7)) * j * d)
		HELI:
			var w0 := r.tape.where(r.who, clampf(r.t - 0.6, r.a, r.b))
			var w1 := r.tape.where(r.who, clampf(r.t + 0.9, r.a, r.b))
			var mid := body if w0.is_empty() or w1.is_empty() else ((w0[0] as Vector3) + (w1[0] as Vector3)) * 0.5 + Vector3(0, 0.7, 0)
			var f := Vector3(v.x, 0, v.z)
			f = f.normalized() if f.length() > 2.0 else -xf.basis.z
			var ang: float = shot.side * (0.5 + (r.t - float(shot.a)) * 0.09)
			var want := mid - f.rotated(Vector3.UP, ang) * float(shot.back) + Vector3(0, shot.h, 0)
			_rel = _rel.lerp(want - body, ease_.call(1.6))
			_off = _off.lerp((mid - body) * 0.5, ease_.call(3.0))
			_pos = body + _rel
			_aim = body + _off
			_fov = lerpf(_fov, 36.0, ease_.call(4.0))
			_look(_pos, _aim)
		CHASE, FRONT:
			var f := -xf.basis.z
			if v.length() > 4.0: f = (f * 0.6 + v.normalized() * 0.4).normalized()
			var back: float = shot.back if kind == CHASE else -(float(c.spec.dimensions.z) * 0.5 + 3.4)
			var h: float = shot.h if kind == CHASE else 0.55
			var want := xf.origin - f * back + Vector3(0, h, 0) + xf.basis.x * float(shot.side) * (0.5 if kind == CHASE else 1.1)
			var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(body, want, 1))
			if not hit.is_empty(): want = (hit.position as Vector3).lerp(body, 0.12)
			_rel = _rel.lerp(want - xf.origin, ease_.call(10.0))
			_pos = xf.origin + _rel
			_aim = body + f * (2.2 if kind == CHASE else -0.4)
			_fov = lerpf(_fov, 58.0 if kind == CHASE else 50.0, ease_.call(5.0))
			_look(_pos, _aim)
		WHEEL:
			var sx: float = shot.side
			var sp := c.spec
			var p := Vector3(sx * (sp.dimensions.x * 0.5 + 0.78), 0.55, sp.front_z + 1.45)
			var to := Vector3(sx * sp.dimensions.x * 0.5, sp.wheel_radius + 0.12, sp.front_z - 0.25)
			cam.global_transform = xf * Transform3D(Basis.looking_at(to - p), p + _jit(c, tm))
			_fov = 56.0
		HOOD, COCKPIT:
			var p := c.spec.cam_cockpit if kind == COCKPIT else c.spec.cam_hood
			cam.global_transform = Transform3D(xf.basis * Basis(Vector3.UP, c.steer_state * (-0.16 if kind == COCKPIT else 0.0)) * Basis(Vector3.RIGHT, deg_to_rad(-2.5)), xf * (p + _jit(c, tm)))
			_fov = 66.0
		FREE:
			var o := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
			_pos = body + o
			var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(body, _pos, 1))
			if not hit.is_empty(): _pos = (hit.position as Vector3).lerp(body, 0.08)
			_fov = lerpf(_fov, 48.0, ease_.call(6.0))
			_look(_pos, body)
	cam.fov = clampf(_fov, 6.0, 90.0)
	_fresh = false


func _jit(c: Car, tm: float) -> Vector3:
	var s := clampf(absf(c.speed) / 70.0, 0.0, 1.0) * 0.006
	return Vector3(sin(tm * 41.0) + sin(tm * 67.0), sin(tm * 53.0) + sin(tm * 79.0), 0.0) * s


func _look(from: Vector3, to: Vector3) -> void:
	cam.global_position = from
	if from.distance_squared_to(to) > 0.02: cam.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)


## Pasa a la cámara libre desde donde se estuviera mirando
func grab() -> void:
	if mode == FREE: return
	var c := car()
	var o := cam.global_position - c.global_position - Vector3(0, c.spec.dimensions.y * 0.45, 0)
	set_mode(FREE)
	dist = clampf(o.length(), 3.2, 14.0)
	yaw = atan2(o.x, o.z)
	pitch = clampf(asin(clampf(o.y / maxf(o.length(), 0.1), -1.0, 1.0)), 0.02, 1.4)


func turn(px: Vector2) -> void:
	yaw = wrapf(yaw - px.x * 0.006, -PI, PI)
	pitch = clampf(pitch + px.y * 0.0045, -0.08, 1.45)


func zoom(k: float) -> void: dist = clampf(dist * k, 2.2, 45.0)
