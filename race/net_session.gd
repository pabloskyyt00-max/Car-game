class_name NetSession
extends RaceSession
## Carrera en red: el semáforo y el cronómetro van con el reloj de la sala, cada jugador comunica su propia llegada y el
## resultado lo reparte el anfitrión.
var slots: Array = []          ## orden de parrilla (identificadores)
var mates := {}                ## id -> RemoteCar
var tops := {}                 ## entrenamiento: id -> {best, last}
var _go := {}
var _crossed := false


func start(m: int, t: Track, a: Atmosphere, list: Array, pl: Car, n_laps: int, difficulty: int, seed_ := 0) -> void:
	super(m, t, a, list, pl, n_laps, difficulty, seed_)
	Net.game_msg.connect(_on_net)
	if m == Mode.PRACTICE:
		_to_box()
		return
	for i in slots.size():      # si alguien se ha ido mientras cargaba, los demás conservan su sitio
		var c: Car = pl if slots[i] == Net.me else mates.get(slots[i])
		if c == null: continue
		c.place(t.data.grid_frame(i))
		var pr := t.data.project(c.global_position)
		c.track_s = pr.x
		c.track_lat = pr.y
		timers[c].reset(pr.x)
		if c == pl: start_pos = i + 1


func _give_ai(c: Car, skill: float, aggr: float, cons: float, seed_: int) -> void:
	if not c is RemoteCar: super(c, skill, aggr, cons, seed_)


func _update_pit(c: Car, dt: float) -> void:
	if not c is RemoteCar: super(c, dt)


func _update_start(_dt: float) -> void:
	if _go.is_empty() or mode == Mode.PRACTICE: return
	var t: float = Net.now()
	if state == State.GRID and t >= float(_go.lights): _set_state(State.LIGHTS)
	if state == State.LIGHTS:
		var n := clampi(int(t - float(_go.lights)), 0, 5)
		if n > _lit and t < float(_go.go):
			_lit = n
			track.set_start_lights(n)
			lights.emit(n)
		if t >= float(_go.go):
			track.set_start_lights(0)
			lights.emit(0)
			player.frozen_controls = false
			_set_state(State.RUNNING)
			message.emit("¡SALIDA!", "go")
	if state == State.RUNNING: clock = t - float(_go.go)


func _cross_finish(c: Car) -> void:
	if c != player or _crossed: return
	_crossed = true
	Net.send_finish({"time": clock, "pen": float(penalties[c]), "best": timers[c].best})


func _on_net(_from: int, kind: int, d: Dictionary) -> void:
	match kind:
		Net.GO: _go = d
		Net.FIN:
			var c: Car = player if int(d.id) == Net.me else mates.get(int(d.id))
			if c == null or finish_order.has(c): return
			finish_order.append(c)
			if c == player:
				message.emit(Loc.f("META · posición %d%s", [finish_order.size(), "" if finish_order.size() == cars.size() else " · esperando a los demás"]), "go")
				super._give_ai(c, 0.4, 0.2, 1.0, 1)
			elif finish_order.size() == 1: message.emit(Loc.f("%s gana la carrera", c.driver_name), "info")
		Net.RESULTS: _end(d.list)
		Net.LAP:
			var id := int(d.id)
			var led := board()
			tops[id] = d
			var top: Array = board()[0] if board().size() else []
			if id != Net.me and mates.has(id) and top.size() and top[3] == d.last and (led.is_empty() or led[0][3] > d.last): message.emit(Loc.f("%s marca la mejor vuelta: %s", [mates[id].driver_name, LapTimer.fmt(d.last)]), "record")


## Quien se va deja la pista libre
func drop(id: int) -> void:
	var c: Car = mates.get(id)
	mates.erase(id)
	cars.erase(c)
	order.erase(c)
	finish_order.erase(c)
	tops.erase(id)


func _end(l: Array) -> void:
	if state == State.FINISHED: return
	var done := func(id: int) -> int:
		var c: Car = player if id == Net.me else mates.get(id)
		return maxi(0, timers[c].lap - 1) if c else 0
	var res := table(l, done, laps)
	_set_state(State.FINISHED)
	finished.emit(res)


## Resultado que reparte el anfitrión, como lo enseñan los menús. done: vueltas que llevaba quien no ha acabado
static func table(l: Array, done: Callable, laps_: int) -> Array:
	var res := []
	for r in l:
		var id := int(r.id)
		var p: Dictionary = Net.ride(id)
		res.append({"name": "Tú" if id == Net.me else p.name, "model": VehicleSpec.peek(p.car).display_name(), "player": id == Net.me, "who": id, "finished": bool(r.ok), "out": bool(r.out),
			"time": float(r.time), "penalty": float(r.pen), "best": float(r.best), "laps": laps_ if r.ok else mini(done.call(id), laps_ - 1)})
	return res


# --- Entrenamiento libre -------------------------------------------------------------------------------------------------
## Sin salida ni meta: se entra desde boxes, se rueda y se compara la mejor vuelta de cada uno
func _to_box() -> void:
	var k := int(Net.players[Net.me].slot) if Net.players.has(Net.me) else 0
	var s := float(track.data.pit.lane[0]) + 30.0 + 16.0 * k      # antes de la línea de meta
	player.place(track.data.frame(s, track.data.pit_lane_lat(s), 0.03))
	player.track_s = s
	player.track_lat = track.data.pit_lane_lat(s)
	timers[player].reset(s)
	pit[player]["in"] = true      # sale de su hueco: no cuenta como parada
	pit[player].done = true


## Alguien entra con el entrenamiento en marcha
func join(id: int, c: Car) -> void:
	mates[id] = c
	var lt := _new_timer()
	lt.reset(0.0)
	timers[c] = lt
	penalties[c] = 0.0
	pit[c] = {"in": false, "t": 0.0, "done": false, "speeding": false, "stops": 0}
	order.append(c)


func _on_player_lap(time: float, valid: bool, sectors: Array) -> void:
	super(time, valid, sectors)
	if valid and mode == Mode.PRACTICE: Net.send_lap(time)


func board() -> Array:
	var l := []
	for id in tops: if id == Net.me or mates.has(id): l.append(["Tú" if id == Net.me else Net.ride(id).name, LapTimer.fmt(tops[id].best), id == Net.me, float(tops[id].best)])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	return l


func race_info() -> Dictionary:
	var i := super()
	i.cars = slots.size()
	return i
