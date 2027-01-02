class_name DragSession
extends StreetSession
## Pasada en la pista de aceleración: calentar ruedas, acercarse a la línea, semáforo de árbol y a fondo. Cada calle lleva su propio cronómetro,
## que arranca cuando ese coche se mueve: gana quien llega antes, contando lo que tardó en salir, y no quien hace mejor tiempo.
enum Step { BURN, CREEP, STAGE, TREE, RUN }
const BOX := 9.0            ## metros por detrás de la línea en los que se queman ruedas
const GAP := 0.5            ## segundos entre un ámbar y el siguiente
signal slipped(k: int)      ## el jugador ha pasado por una de las marcas
signal tree_changed

var to := 4                 ## dónde está la meta (índice de Drag.MARKS)
var index := 0.0            ## tiempo de la categoría: bajar de él es perder
var pro := false            ## los tres ámbares a la vez y verde a los 0,4 s
var match_ := false         ## es una eliminatoria del torneo
var step := Step.BURN
var slips := {}             ## coche -> {"t": [], "v": [], "rt": s, "foul": bool, "x": m, "on": beam, "go": s}
var amber := 0              ## ámbares encendidos
var green := false
var victory := false
var why := ""
var gained: Array = []      ## distancias en las que el coche ha mejorado
var paid := {}              ## lo que ha resuelto el torneo
var blew := false
var foe: Car = null
var one_pedal := true       ## el freno de salida lo lleva el juego y se sale pisando gas
var hint := ""
var warm := 0.0             ## temperatura de las ruedas motrices, 0..1 (1: en su punto)
var _rng := RandomNumberGenerator.new()
var _org := Vector3.ZERO
var _fwd := Vector3.FORWARD
var _st := 0.0              ## segundos en este paso
var _ready_t := 0.0
var _wait := 1.0
var _go := 0.0              ## reloj del verde
var _now := 0.0
var _hold := {}             ## coche -> segundo en que suelta (rivales)
var _off := false           ## el jugador ya ha soltado
var _burn_end := {}
var _plan := 0.0            ## tiempo que quiere hacer el rival


func begin(d: Dictionary, lv: int, t: Track, a: Atmosphere, list: Array, pl: Car, w: OpenWorld, tr: Traffic, seed_ := 0) -> void:
	_rng.seed = seed_ if seed_ != 0 else randi()
	var r: StreetData = t.data
	r.finish = r.start_s + float(Drag.MARKS[to]) + 2.0
	r.gates = PackedFloat64Array([r.finish])
	_org = r.center(r.start_s)
	_fwd = r.forward(r.start_s)
	_fwd = Vector3(_fwd.x, 0, _fwd.z).normalized()
	one_pedal = int(Settings.data.drag_pedal) == 0
	super(d, lv, t, a, list, pl, w, tr, seed_)
	for c: Car in cars:
		slips[c] = {"t": [], "v": [], "rt": 0.0, "foul": false, "x": 0.0, "stage": 0, "go": -1.0, "out": false}
		c.place(ground(road.frame(road.start_s + c.spec.front_z - BOX, road.lane_of(cars.find(c)), 0.02)))
		c.frozen_controls = false
		c.nos_ok = true
		c.strain = 0.0
		(timers[c] as StreetTimer).reset(road.start_s + c.spec.front_z - BOX)
		_burn_end[c] = _rng.randf_range(2.6, 4.2)
		if c != pl:
			foe = c
			ai[c].home_bias = road.lane_of(cars.find(c))
	pl.engine_blown.connect(_on_blown)
	hold.clear()
	_enter(Step.BURN)


## Metros que la rueda delantera le saca a la línea de salida (negativo: aún no llega)
func ahead(c: Car) -> float:
	return (c.global_position - _org).dot(_fwd) - c.spec.front_z


func _lane(c: Car) -> float: return road.lane_of(cars.find(c))


## Las ruedas motrices de un coche; con tracción total no hay nada que frenar y se usan calentadores
static func blankets(c: Car) -> bool: return c.spec.drivetrain == "AWD"


func _enter(s: Step) -> void:
	step = s
	_st = 0.0
	_ready_t = 0.0
	for c: Car in cars:
		match s:
			Step.BURN: c.launch = 2 if blankets(c) else 1      # con tracción total espera frenado
			Step.CREEP: c.launch = 0
			Step.STAGE:
				c.launch = 2
				c.gear = maxi(c.gear, 1)
	match s:
		Step.BURN: hint = "Calentadores en las ruedas: con tracción total no se quema goma" if blankets(player) else "GAS para calentar las ruedas  ·  FRENO para ir a la línea"
		Step.CREEP: hint = "A la línea"
		Step.STAGE: hint = _ready_hint()
		Step.TREE, Step.RUN: hint = ""
	tree_changed.emit()


func _ready_hint() -> String:
	return "Suelta el gas y espera al semáforo: se sale pisando GAS a fondo" if one_pedal else "Mantén el FRENO y pisa GAS: se sale soltando el freno"


# --- Órdenes del jugador -----------------------------------------------------------------------------------------------------------
## Pasa por aquí lo que el jugador pisa antes de que llegue al coche
func filter_input(inp: DriverInput) -> void:
	if step == Step.RUN and _off or finish_order.has(player):
		# con la ayuda de dirección puesta y las manos quietas, el coche sigue recto por su carril
		if not finish_order.has(player) and absf(inp.steer) < 0.04: inp.steer = _straight(player) * float(Settings.data.steer_assist)
		return
	var gas := inp.throttle
	var brk := inp.brake
	var dt := get_physics_process_delta_time()
	inp.handbrake = 0.0
	match step:
		Step.BURN:
			inp.brake = 0.0
			if blankets(player):
				inp.throttle = 0.0
				inp.brake = 1.0
			inp.steer *= 0.3
			_ready_t = _ready_t + dt if brk > 0.4 else 0.0
			if _st > (2.6 if blankets(player) else 14.0) or _ready_t > 0.12 and _st > 0.4: _enter(Step.CREEP)
		Step.CREEP: _creep(player)
		Step.STAGE:
			_ready_t = _ready_t + dt if (gas < 0.1 if one_pedal else brk > 0.3) else 0.0
			inp.brake = 1.0
			if one_pedal: inp.throttle = 1.0
			inp.steer = 0.0
		Step.TREE, Step.RUN:
			if one_pedal:
				if gas > 0.3: _off = true
				else:
					inp.brake = 1.0
					inp.throttle = 1.0
			elif brk < 0.1: _off = true
			if _off: inp.brake = 0.0


## Hasta la línea despacio, con el morro apuntando recto
func _creep(c: Car) -> void:
	var inp := c.input
	var left := -ahead(c)
	var want := clampf(left * 1.5, 0.30, 2.6) if left > 0.03 else 0.0
	inp.throttle = clampf((want - c.speed) * 0.35, 0.0, 0.32) if left > 0.03 else 0.0
	inp.brake = clampf((c.speed - want) * 0.9, 0.0, 0.8) if left > 0.03 else 0.6
	inp.steer = _straight(c)
	inp.nitro = false
	if left < 0.03 and absf(c.speed) < 0.15 or _st > 9.0: slips[c].stage = 2


func _straight(c: Car) -> float:
	var off := c.track_lat - _lane(c)
	var f := -c.global_basis.z
	return clampf(-(f.x * -_fwd.z + f.z * _fwd.x) * 3.0 - off * 0.25, -0.5, 0.5)


# --- El semáforo --------------------------------------------------------------------------------------------------------------------
func _update_start(dt: float) -> void:
	_now += dt
	_st += dt
	if step == Step.RUN: return
	match step:
		Step.BURN: pass      # lo decide el jugador
		Step.CREEP:
			for c: Car in cars:
				var a := ahead(c)
				var s: Dictionary = slips[c]
				if a > -0.20 and s.stage == 0:
					s.stage = 1
					tree_changed.emit()
				if s.stage == 2 and not s.has("set"):
					s.set = true
					tree_changed.emit()
			if cars.all(func(c: Car) -> bool: return slips[c].stage == 2 and (c == player or _st > 0.5)):
				for c: Car in cars:      # clavados en el haz: así todos recorren lo mismo
					c.place(ground(road.frame(road.start_s + c.spec.front_z, _lane(c), 0.02)))
					slips[c].x = ahead(c)
					_hold[c] = Drag.react(ai[c].skill, _rng) if ai.has(c) else 0.0
				_enter(Step.STAGE)
		Step.STAGE:
			if _ready_t > 0.35 and _st > 0.9:
				_wait = _rng.randf_range(0.7, 1.5)
				_enter(Step.TREE)
				_set_state(State.LIGHTS)
		Step.TREE:
			var n := 0
			if _st > _wait: n = 3 if pro else mini(3, 1 + int((_st - _wait) / GAP))
			if n != amber:
				amber = n
				lights.emit(n)
				tree_changed.emit()
			if _st > _wait + (0.4 if pro else GAP * 3.0):
				green = true
				amber = 0
				_go = _now
				_go_t = clock
				_enter(Step.RUN)
				lights.emit(0)
				_set_state(State.RUNNING)


# --- Rivales ------------------------------------------------------------------------------------------------------------------------
func _run_ai(c: Car, dt: float, live: Array) -> void:
	var inp := c.input
	if finish_order.has(c):
		inp.nitro = false
		ai[c].drive(dt, live)
		inp.nitro = false
		return
	match step:
		Step.BURN:
			inp.brake = 1.0 if blankets(c) else 0.0
			inp.throttle = 1.0 if not blankets(c) and _st > 0.5 and _st < float(_burn_end[c]) else 0.0
		Step.CREEP: _creep(c)
		Step.STAGE, Step.TREE:
			inp.steer = 0.0
			inp.brake = 1.0
			inp.throttle = clampf(_st * 1.5, 0.0, 1.0)
		Step.RUN:
			if _now - _go < float(_hold.get(c, 0.0)):
				inp.brake = 1.0
				inp.throttle = 1.0
				return
			ai[c].drive(dt, live)
			inp.brake = 0.0
			inp.throttle = 0.0 if _ease(c) else 1.0
			inp.nitro = c.nos > 0.0 and c.strain < 0.85 and c.speed > 6.0


## Si va camino de bajar de su tiempo previsto, levanta
func _ease(c: Car) -> bool:
	var s: Dictionary = slips[c]
	if _plan <= 0.0 or s.t.size() < 3: return false
	return forecast(c) < _plan - 0.01


## Tiempo con el que va a acabar si sigue acelerando como ahora
func forecast(c: Car) -> float:
	var s: Dictionary = slips[c]
	if float(s.go) < 0.0: return 99.0
	var left := float(Drag.MARKS[to]) + Drag.ROLL - (ahead(c) - float(s.x))
	var v := maxf(c.speed, 1.0)
	var a := maxf(0.05, float(s.get("a", 1.0)))
	return _now - float(s.go) + (sqrt(v * v + 2.0 * a * left) - v) / a


func plan(t: float) -> void: _plan = t


# --- Cronómetros --------------------------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	super(dt)
	if track == null: return
	var w := 0.0
	var k := 0
	for q in player.wheels: if player.spec.drivetrain == "AWD" or q.front == (player.spec.drivetrain == "FWD"):
		if step == Step.BURN and blankets(player): q.temp = move_toward(q.temp, player.spec.temp_opt, 22.0 * dt)
		w += q.temp
		k += 1
	warm = clampf((w / k - 40.0) / (player.spec.temp_opt - 40.0), 0.0, 2.0)
	if foe and step == Step.BURN:
		for q in foe.wheels: q.temp = move_toward(q.temp, foe.spec.temp_opt - 5.0, 14.0 * dt)
	if step < Step.TREE: return
	for c: Car in cars:
		var s: Dictionary = slips[c]
		var x := ahead(c) - float(s.x)
		var v := maxf(c.speed, 0.1)
		s.a = lerpf(float(s.get("a", 0.0)), (c.speed - float(s.get("v0", c.speed))) / dt, 1.0 - exp(-dt * 5.0))
		s.v0 = c.speed
		if float(s.go) < 0.0 and x >= Drag.ROLL:      # ha dejado libre el haz: arranca su reloj
			s.go = _now - (x - Drag.ROLL) / v
			s.rt = float(s.go) - _go if green else float(s.go) - (_now - _st + _wait + (0.4 if pro else GAP * 3.0))
			s.foul = float(s.rt) < 0.0
			if s.foul:
				tree_changed.emit()
				if c == player: message.emit("¡SALIDA EN ROJO!", "warn")
				else: message.emit(Loc.f("%s ha salido en rojo", c.driver_name), "info")
		if float(s.go) < 0.0: continue
		while s.t.size() < Drag.MARKS.size() and x - Drag.ROLL >= float(Drag.MARKS[s.t.size()]):
			s.t.append(_now - float(s.go) - (x - Drag.ROLL - float(Drag.MARKS[s.t.size()])) / v)
			s.v.append(c.speed * 3.6)
			if c == player and s.t.size() - 1 <= to: slipped.emit(s.t.size() - 1)
		if c.launch == 2 and c.speed > 14.0: c.launch = 0
	if state == State.RUNNING and _over_t < 0.0 and clock > 75.0: _over_t = 0.0


func _on_blown() -> void:
	blew = true
	message.emit("¡MOTOR ROTO!", "warn")


## Irse a media eliminatoria. Antes del semáforo no pasa nada y se puede volver; con el semáforo en marcha, es perderla
func at_stake() -> bool: return match_ and official and step >= Step.TREE and state != State.FINISHED


func abandon() -> bool:
	if not at_stake(): return false
	match_ = false
	Drag.cup_result(false)
	return true


func _going_nowhere(_c: Car, _dt: float) -> bool: return false


func _cross_finish(c: Car) -> void:
	finish_order.append(c)
	_fin[c] = [laps, clock]
	if _over_t < 0.0:
		_over_t = 0.0
		_over_end = 14.0
	if c == player: _give_ai(c, 0.4, 0.2, 1.0, 1)
	if finish_order.size() == cars.size(): _over_end = minf(_over_end, _over_t + 3.4)
	var dr: AIDriver = ai[c]
	dr.home_bias = _lane(c)
	dr.fresh()
	dr.stop_at = minf(road.length - 40.0, road.finish + maxf(120.0, c.speed * c.speed / 8.0 + 50.0))


func _finish_race() -> void:
	var me: Dictionary = slips[player]
	var him: Dictionary = slips[foe] if foe else {}
	var q := Drag.verdict(me, him, index, to)
	victory = q[0] == 0 and (foe != null or me.t.size() > to)
	why = q[1]
	var res := []
	for c: Car in ([player] if foe == null else ([player, foe] if victory else [foe, player])):
		var s: Dictionary = slips[c]
		var done: bool = s.t.size() > to
		res.append({"car": c, "name": c.driver_name, "model": c.spec.display_name(), "player": c == player, "finished": done, "time": float(s.t[to]) + float(s.rt) if done else 0.0, "penalty": 0.0, "best": 0.0, "laps": 1,
			"who": 0 if c == player else int(c.get_meta("who", -1))})
	_set_state(State.FINISHED)
	reward = _settle(res)
	finished.emit(res)


func _settle(_res: Array) -> Dictionary:
	if official:
		gained = Drag.note_run(uid, slips[player], to)
		if match_: paid = Drag.cup_result(victory)
		else: paid = {"notes": Career.check_achievements()}
		SaveGame.save_game()
	return {}


## Volver a la pista a media pasada: a su calle, donde estaba
func reset_to_track(c: Car) -> void:
	if step < Step.RUN: return
	c.place(ground(road.frame(c.track_s, _lane(c), 0.1)))
