class_name StreetTimer
extends LapTimer
## Cronometraje por controles de paso: hay que cruzarlos todos y en orden. Quien ataja no avanza en la clasificación.
signal gate_passed(i: int)
const OUT := 6.0          ## metros fuera de la calzada con los que aún vale un control
var road: StreetData
var next := -1            ## próximo control; -1, la línea de salida
var missed := false       ## se ha saltado el próximo control: hay que volver
var _rel := -1.0
var _s := 0.0


func _init(d: TrackData) -> void:
	super(d)
	road = d


func gate_s(i: int) -> float:
	return road.start_s if i < 0 else road.gates[i]


## Metros desde el control i (negativo: aún falta)
func rel(s: float, i: int) -> float:
	var d := s - gate_s(i)
	return wrapf(d, -road.length * 0.5, road.length * 0.5) if road.loop else d


## Metros de carrera hasta el control i de esta vuelta
func dist(i: int) -> float:
	return 0.0 if i < 0 else road.gates[i] - road.start_s


func reset(s: float) -> void:
	super(s)
	next = -1
	missed = false
	_s = s
	_rel = rel(s, -1)
	progress = _rel


func update(dt: float, s: float, lat: float, speed: float, _wheels: int) -> void:
	var delta := s - _s
	if road.loop: delta = wrapf(delta, -road.length * 0.5, road.length * 0.5)
	_s = s
	wrong_way = wrong_way + dt if delta < -0.02 and speed > 3.0 else maxf(0.0, wrong_way - dt * 2.0)
	if lap > 0: time += dt
	var r := rel(s, next)
	if _rel < 0.0 and r >= 0.0 and r - _rel < 40.0 and (next < 0 or absf(lat) < road.sample(road.half_width, s) + OUT):
		var late := dt * clampf(r / maxf(r - _rel, 1e-6), 0.0, 1.0)
		if next < 0:
			lap = 1
			next = 0
			_start_lap(late)
		elif next == road.gates.size() - 1:
			last = time - late
			if best == 0.0 or last < best: best = last
			lap += 1
			next = 0
			gate_passed.emit(road.gates.size() - 1)
			_start_lap(late)
			lap_completed.emit(last, true, [])
		else:
			next += 1
			gate_passed.emit(next - 1)
		r = rel(s, next)
	_rel = r
	missed = next >= 0 and r > 6.0
	var from := dist(next - 1)
	progress = r if next < 0 else maxi(lap - 1, 0) * road.lap_len() + from + clampf(dist(next) - from + r, 0.0, dist(next) - from)
