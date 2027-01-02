class_name LimitRun
extends RefCounted
## Tráfico al límite: un tramo de autovía en hora punta. Da puntos adelantar cerca de los demás coches; los adelantamientos seguidos
## suben el multiplicador y un golpe lo devuelve a uno.
const PLACES := [
	{"name": "Hora punta en el Norte", "edge": 210, "dir": 1, "goal": [2500, 8000, 18000]},
	{"name": "Salida de Levante", "edge": 209, "dir": 1, "goal": [2200, 7000, 16000]},
	{"name": "Vuelta a casa por la Costa", "edge": 211, "dir": -1, "goal": [2000, 6500, 14500]}]
const FROM := 60.0           ## metros desde el cruce hasta la salida
const TO := 130.0            ## y desde la meta hasta el cruce siguiente
const SLOW := 80.0           ## por debajo de estos km/h no puntúa
const NEAR := [[0.5, "¡ROZANDO!", 300, 1.0], [1.2, "Muy cerca", 200, 0.75], [2.1, "Cerca", 120, 0.5], [4.2, "Adelantado", 40, 0.0]]      ## hueco, aviso, puntos, lo que sube el multiplicador
const WIDE := 8.6            ## más a la derecha es el arcén, y por el arcén no puntúa
const TOP := 10.0
const CHAIN := 4.0           ## segundos para encadenar el siguiente

var place := {}
var goals: Node
var edge: RoadNet.Edge
var dir := 1
var length := 0.0
var done := 0.0              ## metros recorridos
var pts := 0.0
var mult := 1.0
var chain := 0.0
var passed := 0
var close := 0
var best := 1.0
var pop := ""                ## último aviso y su edad
var pop_t := 9.0
var t := 0.0
var off := 0.0
var still := 0.0
var hits := 0
var over := ""               ## por qué se ha acabado: «fin», «fuera», «vuelta» o «parado»
var _lat := 0.0
var _side := {}              ## coche -> a qué lado lo tenía: 1 por delante de él, -1 por detrás


static func pose(net: RoadNet, k: int) -> Transform3D:
	var q: Dictionary = PLACES[k]
	var e := net.edges[int(q.edge)]
	var d := int(q.dir)
	var s := e.ia + FROM if d > 0 else e.length - e.ib - FROM
	return Transform3D(Basis.looking_at(e.dir(s) * d), e.side(s, float(e.lanes[1]) * d))


func begin(g: Node, k: int) -> void:
	goals = g
	place = PLACES[k]
	edge = g.net.edges[int(place.edge)]
	dir = int(place.dir)
	length = edge.length - edge.ia - edge.ib - FROM - TO
	g.player.collided.connect(_hit)
	if g.traffic: g.traffic.rush_on(edge, dir)


func end() -> void:
	if goals.player.collided.is_connected(_hit): goals.player.collided.disconnect(_hit)
	if goals.traffic: goals.traffic.rush_off()


## Avance por el tramo en el sentido de la marcha
func along(s: float) -> float:
	return s - edge.ia - FROM if dir > 0 else edge.length - edge.ib - FROM - s


func step(dt: float) -> void:
	var p: VehicleBody = goals.player
	t += dt
	pop_t += dt
	var h: Array = goals.net.locate(p.global_position, 30.0)
	var on: bool = not h.is_empty() and h[0] == edge and h[3] < edge.hw + 2.5
	off = 0.0 if on else off + dt
	if on:
		done = along(h[1])
		_lat = absf(h[2])
	still = still + dt if absf(p.speed) < 3.0 else 0.0
	if off > 4.0: over = "fuera"
	elif still > 12.0: over = "parado"
	elif done < -40.0 or p.linear_velocity.dot(edge.dir(h[1] if on else 0.0) * dir) < -4.0 and on: over = "vuelta"
	elif done >= length: over = "fin"
	chain -= dt
	if chain <= 0.0 and mult > 1.0:
		mult = maxf(1.0, mult - 1.0)
		chain = 1.0
	if goals.traffic: _passes(p)


func _passes(p: VehicleBody) -> void:
	var v := p.linear_velocity.length() * 3.6
	var me := p.global_position
	var mine := p.spec.dimensions.x * 0.5
	for c: TrafficCar in goals.traffic.cars:
		if me.distance_squared_to(c.global_position) > 900.0:
			_side.erase(c)
			continue
		var l := c.global_transform.affine_inverse() * me
		var s := 1 if l.z < 0.0 else -1
		var was: int = _side.get(c, 0)
		_side[c] = s
		if was == 0 or was == s or not c.driving or s < 0: continue      # si cambia al revés, me ha adelantado él a mí
		if c.forward().dot(-p.global_basis.z) > 0.0 and _lat < WIDE: score(absf(l.x) - c.half_wid - mine, v)      # los de frente van al otro lado de la mediana


func score(gap: float, v: float) -> void:
	if v < SLOW: return
	for q: Array in NEAR:
		if gap > float(q[0]): continue
		passed += 1
		if float(q[3]) > 0.0:
			close += 1
			chain = CHAIN
		var n := roundi(float(q[2]) * v / 120.0 * mult)
		pts += n
		mult = minf(TOP, mult + float(q[3]))
		best = maxf(best, mult)
		pop = Loc.f("%s  +%d", [q[1], n])
		pop_t = 0.0
		return


func _hit(strength: float, _at: Vector3) -> void:
	if strength < 0.6: return
	hits += 1
	if mult > 1.0 or pop_t > 1.0:
		pop = "Golpe: multiplicador perdido" if mult > 1.0 else "Golpe"
		pop_t = 0.0
	mult = 1.0
	chain = 0.0
