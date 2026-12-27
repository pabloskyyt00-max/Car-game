class_name StageTimer
extends LapTimer
## Cronometraje de un tramo: el reloj arranca con la señal de salida y se para al cruzar la meta. En medio, dos parciales.
signal split(i: int, t: float)
const OUT := 14.0         ## metros fuera del camino con los que aún vale un parcial
var sd: StageData
var next := 0
var done := false
var splits: Array = []
var _s := 0.0


func _init(d: TrackData) -> void:
	super(d)
	sd = d


func reset(s: float) -> void:
	super(s)
	next = 0
	done = false
	splits = []
	_s = s
	progress = s - sd.start_s


func go() -> void:
	lap = 1
	time = 0.0


## Recolocado en el camino: sigue desde ahí sin que cuente como avance raro
func moved(s: float) -> void:
	_s = s


func update(dt: float, s: float, lat: float, speed: float, _wheels: int) -> void:
	var delta := s - _s
	wrong_way = wrong_way + dt if delta < -0.02 and speed > 3.0 else maxf(0.0, wrong_way - dt * 2.0)
	if lap == 0 or done:
		_s = s
		return
	time += dt
	progress = s - sd.start_s
	var out := absf(lat) > sd.sample(sd.half_width, s) + OUT
	while next < sd.gates.size() and s >= sd.gates[next] and not out:
		var late := dt * clampf((s - sd.gates[next]) / maxf(delta, 1e-4), 0.0, 1.0)
		var t := time - late
		next += 1
		if next == sd.gates.size():
			done = true
			last = t
			time = t
			best = t
			lap = 2
			lap_completed.emit(t, true, splits)
		else:
			splits.append(t)
			split.emit(next - 1, t)
	_s = s
