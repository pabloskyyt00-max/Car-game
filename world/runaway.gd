class_name Runaway
extends Chauffeur
## Un fugitivo: espera parado, y en cuanto te acercas sale huyendo por la red de carreteras. Cada golpe le quita aguante; encerrado, se rinde.
enum { WAIT, RUN, DONE }
var roam: Roam
var state := WAIT
var hp := 1.0
var box := 0.0               ## cuánto lleva encerrado, de 0 a 1
var dist := 1e9
var far := 0.0               ## segundos que lleva sin que lo tengas cerca
var _goal := Vector3.INF
var _rng := RandomNumberGenerator.new()


func setup(r: Roam, id: String, seed_: int, tune: Dictionary) -> void:
	roam = r
	_rng.seed = seed_
	var sp := VehicleSpec.peek(id)
	make(r.net, id, Look.of([sp.default_paint, 1, 2, 4, 6][_rng.randi() % 5]), "Fugitivo", tune)
	car.collided.connect(_hit)


func _hit(dv: float, _p: Vector3) -> void:
	if state != RUN: return
	var by_you := car.global_position.distance_to(roam.player.global_position) < 7.5
	hp = maxf(0.0, hp - (minf(0.40, dv * 0.085) if by_you else minf(0.12, dv * 0.03)))


func _around() -> Array:
	return roam.traffic.cars.filter(func(c: Node3D) -> bool: return c.global_position.distance_squared_to(car.global_position) < 40000.0)


func tick(dt: float) -> void:
	var p := car.global_position
	var t := roam.player
	dist = p.distance_to(t.global_position)
	if state == WAIT:
		car.input.handbrake = 1.0
		car.input.throttle = 0.0
		car.input.brake = 0.0
		if dist < 62.0: state = RUN
		return
	if state == DONE:
		car.input.throttle = 0.0
		car.input.brake = 1.0 if car.speed > 0.4 else 0.0
		car.input.handbrake = 1.0
		car.input.steer = 0.0
		return
	grip = Surfaces.road(t.wetness, t.snow_road) * lerpf(1.0, 0.94, t.wetness)
	super(dt)
	far = far + dt if dist > 330.0 else 0.0
	box = clampf(box + dt / 2.4, 0.0, 1.0) if absf(car.speed) < 2.6 and dist < 8.5 else maxf(0.0, box - dt * 0.5)
	if hp <= 0.0 or box >= 1.0: state = DONE


func _think() -> void:
	var p := car.global_position
	var v := maxf(car.speed, 0.0)
	if _goal == Vector3.INF or p.distance_to(_goal) < 90.0 or (_path.size() > 1 and _k > _path.size() - 6): _flee(p)
	nerve = 2.5 + 2.0 * hp
	_by_road(_goal, v)
	if dist > 130.0: _want = minf(_want, lerpf(28.0, 17.0, clampf((dist - 130.0) / 150.0, 0.0, 1.0)))      # se confía si te deja atrás
	_want *= lerpf(0.72, 1.0, hp)      # tocado, corre menos
	_dodge(p, v)


## Elige adónde ir: lejos, y mejor sin pasar por donde estás tú
func _flee(p: Vector3) -> void:
	var me := roam.player.global_position
	var best := -INF
	var ahead := -car.global_basis.z
	for i in 10:
		var e: RoadNet.Edge = net.edges[_rng.randi() % net.edges.size()]
		if e.lanes.is_empty(): continue
		var q := e.point(e.length * 0.5)
		var d := q.distance_to(p)
		if d < 500.0: continue
		var to := (q - p).normalized()
		var s := to.dot((p - me).normalized()) * 1.2 + to.dot(ahead) * 0.8 - d / 4000.0 + _rng.randf() * 0.4
		if s > best:
			best = s
			_goal = q
	_route_t = 0.0
	_by = TRAIL
