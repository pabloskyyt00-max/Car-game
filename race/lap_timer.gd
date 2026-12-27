class_name LapTimer
extends RefCounted
## Cronometraje de un coche: vueltas, sectores, validez y distancia total recorrida.
signal lap_completed(time: float, valid: bool, sectors: Array)
signal sector_completed(idx: int, time: float)
signal cut_detected

var data: TrackData
var lap := 0              ## 0 = aún no ha cruzado la meta
var time := 0.0
var sectors: Array = []
var sector := 0
var valid := true
var last := 0.0
var best := 0.0
var progress := 0.0       ## metros desde la salida, para ordenar la clasificación
var off_time := 0.0
var _prev := -1.0
var _t_sector := 0.0
var _acc := 0.0           ## avance neto desde la meta: impide puntuar dando marcha atrás o atajando
var wrong_way := 0.0


func _init(d: TrackData) -> void:
	data = d


func reset(s: float) -> void:
	lap = 0
	time = 0.0
	sectors = []
	sector = 0
	valid = true
	_prev = data.from_start(s)
	progress = _prev - data.length if _prev > data.length * 0.5 else _prev
	_acc = 0.0
	_t_sector = 0.0


func update(dt: float, s: float, lat: float, speed: float, on_track_wheels: int) -> void:
	var d := data.from_start(s)
	if _prev < 0.0: _prev = d
	var delta := d - _prev
	if delta < -data.length * 0.5: delta += data.length
	elif delta > data.length * 0.5: delta -= data.length
	progress += delta
	_acc += delta
	wrong_way = wrong_way + dt if delta < -0.02 and speed > 3.0 else maxf(0.0, wrong_way - dt * 2.0)
	var crossed := _prev > data.length * 0.5 and d < data.length * 0.5 and delta > 0.0
	# Instante exacto del cruce dentro del paso de simulación
	var frac := clampf(d / maxf(delta, 1e-6), 0.0, 1.0) if crossed else 0.0
	if lap > 0:
		time += dt
		# Límites de pista: con las cuatro ruedas fuera se anula la vuelta.
		var hw := data.sample(data.half_width, s)
		if absf(lat) > hw + 1.1 and on_track_wheels == 0 or absf(lat) > hw + 2.6 and not data.in_pit(s, lat):
			off_time += dt
			if off_time > 0.12 and valid:
				valid = false
				cut_detected.emit()
		else:
			off_time = 0.0
		if sector < 2:
			var lim := data.from_start(data.sectors[sector + 1])
			if _prev < lim and d >= lim and delta > 0.0:
				sectors.append(time - _t_sector)
				sector_completed.emit(sector, sectors[-1])
				_t_sector = time
				sector += 1
	if crossed:
		if lap > 0 and _acc > data.length * 0.93:
			var t := time - dt * frac
			sectors.append(t - _t_sector)
			sector_completed.emit(2, sectors[-1])
			last = t
			if valid and (best == 0.0 or t < best): best = t
			var ok := valid
			var sc := sectors.duplicate()
			lap += 1
			_start_lap(dt * frac)
			lap_completed.emit(t, ok, sc)
		elif lap == 0:
			lap = 1
			_start_lap(dt * frac)
	_prev = d


func _start_lap(t: float) -> void:
	time = t
	sectors = []
	sector = 0
	_t_sector = 0.0
	valid = true
	_acc = 0.0


static func fmt(t: float) -> String:
	if t <= 0.0: return "--:--.---"
	var ms := int(round(t * 1000.0))
	return "%d:%02d.%03d" % [ms / 60000, (ms / 1000) % 60, ms % 1000]


static func fmt_delta(t: float) -> String:
	return "%s%.3f" % ["+" if t >= 0.0 else "−", absf(t)]
