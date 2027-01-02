class_name Dash
extends Chauffeur
## Un reto en plena calle, entre el tráfico: quien llegue antes a un sitio, o seguir al otro sin perderlo.
enum { WAIT, GO, WON, LOST }
const NEAR := 95.0            ## a esto hay que ir, como mucho, siguiendo a alguien
const GRACE := 9.0
var roam: Roam
var foe := {}                 ## con quién (ver StreetTalk.foes)
var follow := false
var stake := 0
var goal := Vector3.ZERO
var goal_name := ""
var length := 0.0             ## metros de recorrido
var state := WAIT
var t := -3.0                 ## segundos desde la salida
var left := 0.0               ## lo que te queda a ti
var foe_left := 0.0
var away := 0.0               ## segundos que llevas lejos
var _road := PackedVector3Array()
var _cum := PackedFloat32Array()
var _me := 0
var _it := 0
var _far := -1.0             ## metros recorridos fuera de lo que está cargado; -1, conduciendo de verdad


## Sitios adonde ir: {pos, name, path} con un recorrido de 1,4 a 4 km que empiece hacia delante
static func plan(r: Roam, from: Vector3, dir: Vector3, seed_: int) -> Dictionary:
	var l := []
	for k: String in r.net.nodes:
		var p: Vector3 = r.net.nodes[k]
		var d := p.distance_to(from)
		if d < 900.0 or d > 3400.0: continue
		l.append([k, p])
	var g := RandomNumberGenerator.new()
	g.seed = seed_
	for i in 14:
		if l.is_empty(): break
		var q: Array = l.pop_at(g.randi() % l.size())
		var way := r.net.trace(r.net.route(from, q[1], dir), 8.0)
		if way.size() < 40: continue
		var s := 0.0
		for j in way.size() - 1: s += way[j].distance_to(way[j + 1])
		if s < 1400.0 or s > 4200.0: continue
		if (way[4] - way[0]).normalized().dot(dir) < 0.6: continue
		var nm := r.net.place_name(q[1])
		return {"pos": way[-1], "name": nm, "path": way, "len": s}
	return {}


func setup(r: Roam, f: Dictionary, to: Dictionary, bet: int, tune: Dictionary) -> void:
	roam = r
	foe = f
	stake = bet
	follow = f.kind == "sigue"
	goal = to.pos
	goal_name = to.name
	length = to.len
	_road = to.path
	_cum = PackedFloat32Array([0.0])
	for k in range(1, _road.size()): _cum.append(_cum[-1] + _road[k].distance_to(_road[k - 1]))
	left = length
	foe_left = length
	make(r.net, f.car, f.look, f.who, tune)
	nerve = lerpf(1.2, 4.6, float(f.hard))
	car.input.handbrake = 1.0


## Metros que faltan desde un punto, avanzando el índice por el recorrido
func _remain(p: Vector3, k: int) -> Array:
	var bd := INF
	var bk := k
	for j in range(maxi(k - 4, 0), mini(k + 40, _road.size())):
		var d := _road[j].distance_squared_to(p)
		if d < bd:
			bd = d
			bk = j
	return [bk, _cum[-1] - _cum[bk] + (sqrt(bd) if bd > 2500.0 else 0.0)]


func _around() -> Array:
	var l := [roam.player]
	for c in roam.traffic.cars: if c.global_position.distance_squared_to(car.global_position) < 40000.0: l.append(c)
	return l


func tick(dt: float) -> void:
	if state == WAIT:
		t += dt
		car.input.throttle = 0.25 + 0.25 * sin(t * 9.0) if t > -1.6 else 0.0      # calentando, con el freno puesto
		car.input.brake = 1.0
		car.input.handbrake = 1.0
		if t >= 0.0:
			state = GO
			car.input.brake = 0.0
		return
	if state in [WON, LOST]:
		if car.global_position.distance_to(goal) > 60.0 and foe_left > 60.0: super(dt)      # sigue hasta su destino
		else:
			car.input.throttle = 0.0
			car.input.brake = 1.0 if car.speed > 0.4 else 0.0
			car.input.handbrake = 1.0
			car.input.steer = 0.0
		return
	t += dt
	grip = Surfaces.road(roam.player.wetness, roam.player.snow_road) * lerpf(1.0, 0.94, roam.player.wetness)
	if _far >= 0.0 or not roam.world.solid_at(car.global_position - car.global_basis.z * maxf(12.0, car.speed)): _beyond(dt)
	else: super(dt)
	var a := _remain(roam.player.global_position, _me)
	_me = a[0]
	left = a[1]
	var b := _remain(car.global_position, _it)
	_it = b[0]
	foe_left = b[1]
	if follow:
		var d := car.global_position.distance_to(roam.player.global_position)
		away = away + dt if d > NEAR else maxf(0.0, away - dt * 2.0)
		if away > GRACE: state = LOST
		elif foe_left < 25.0 and d < NEAR: state = WON
	elif roam.player.global_position.distance_to(goal) < 16.0: state = WON
	elif car.global_position.distance_to(goal) < 16.0: state = LOST
	if state == GO and t > 420.0: state = LOST


## Tan lejos que allí no hay mundo montado: sigue su recorrido a su ritmo, y vuelve a conducir en cuanto te acercas
func _beyond(dt: float) -> void:
	if _far < 0.0:
		_far = _cum[_remain(car.global_position, _it)[0]]
		car.freeze = true
		car.visible = false
	_far = minf(_far + dt * lerpf(17.0, 27.0, float(foe.hard)), _cum[-1])
	var k := clampi(_cum.bsearch(_far), 1, _road.size() - 1)
	var f := (_road[k] - _road[k - 1]).normalized()
	var p := _road[k - 1].lerp(_road[k], clampf((_far - _cum[k - 1]) / maxf(0.01, _cum[k] - _cum[k - 1]), 0.0, 1.0))
	car.global_transform = Transform3D(Basis.looking_at(f), p + f.cross(Vector3.UP) * 1.8 + Vector3(0, 0.05, 0))
	_it = k
	if p.distance_to(roam.player.global_position) < 420.0 and roam.world.solid_at(p) and roam.world.solid_at(p + f * 60.0):
		_far = -1.0
		car.freeze = false
		car.visible = true
		place(car.global_transform, 15.0)


func _think() -> void:
	var v := maxf(car.speed, 0.0)
	_by_road(goal, v)
	var top := lerpf(30.0, 62.0, float(foe.hard))
	if follow: top = lerpf(24.0, 42.0, float(foe.hard))
	else:      # quien va muy por delante afloja; quien va por detrás aprieta un poco
		var lead := left - foe_left
		if lead > 120.0: top *= lerpf(1.0, 0.72, clampf((lead - 120.0) / 260.0, 0.0, 1.0))
	_want = minf(_want, top)
	_dodge(car.global_position, v)


## Para el panel de la pantalla
func card() -> Dictionary:
	if state == WAIT: return {"title": Loc.f("%s · hasta %s", [StreetTalk.KIND[foe.kind], goal_name]), "text": "%d" % ceili(-t) if t > -3.0 else "Preparado", "frac": 0.0}
	var d := left - foe_left
	if follow:
		var gap := car.global_position.distance_to(roam.player.global_position)
		return {"title": Loc.f("No pierdas a %s · %.1f km", [String(foe.who), foe_left / 1000.0]), "text": Loc.f("%d m", roundi(gap)) if gap < NEAR else Loc.f("¡Se escapa! %d", ceili(GRACE - away)), "frac": 1.0 - foe_left / length, "bad": gap > NEAR}
	return {"title": Loc.f("Hasta %s · %.1f km", [goal_name, left / 1000.0]), "text": (Loc.f("Vas %d m por delante", roundi(-d))) if d < 0.0 else (Loc.f("A %d m de %s", [roundi(d), String(foe.who)])), "frac": 1.0 - left / length, "bad": d > 0.0}
