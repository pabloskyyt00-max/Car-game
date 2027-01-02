class_name Police
extends Node
## Policía del mundo abierto: patrullas entre el tráfico que miden la velocidad, el alto, la persecución por niveles, los controles en la carretera,
## la búsqueda cuando te pierden de vista y lo que cuesta o da cada final. Solo en tu partida: con amigos no hay dinero ni policía.
signal message(text: String, kind: String)
signal radio(text: String)
signal caught(info: Dictionary)          ## te han detenido: el menú enseña la ficha
signal away(info: Dictionary)            ## has escapado
enum { CALM, STOP, CHASE, SEARCH, CAUGHT }
const PATROLS := ["dunmore_marshal", "solenne_athis", "kessin_540"]
const FLEET := ["norrland_fjell", "solenne_athis", "dunmore_marshal", "kessin_540", "arrizu_galerna", "kessin_tourer", "tarvos_ponente", "hoshiro_raijin", "tarvos_vento"]
const FINE := [0, 400, 900, 1700, 2900, 4500]
const PRIZE := [0, 300, 750, 1500, 2700, 4300]
const XP := [0, 15, 30, 55, 85, 120]
const TITLES := ["", "Te siguen", "Te persiguen", "Te cortan el paso", "Van a por ti", "Enemigo público"]
const RADIO := {"alto": "Conductor, deténgase a la derecha.", "inicio": "Aquí patrulla siete: vehículo a la fuga, iniciamos persecución.", "inicio2": "Central, no se detiene. Vamos detrás.",
	"refuerzos": "Solicitamos refuerzos.", "refuerzos2": "Central a todas las unidades: acudan a la zona.", "control": "Control montado, viene hacia vosotros.", "pinchos": "Cadena de pinchos en la calzada.",
	"perdido": "Lo hemos perdido de vista.", "busca": "Peinad la zona, no puede andar lejos.", "visto": "¡Lo tenemos otra vez!", "fuga": "Se ha escapado, volvemos a la base.", "detenido": "Vehículo detenido, buen trabajo.",
	"golpe": "¡Nos ha golpeado, nos ha golpeado!", "rapido": "Va muy deprisa, no le alcanzamos.", "intervencion": "Enviamos a la unidad de intervención."}
const SIGHT := 150.0             ## metros a los que te ve una patrulla
var roam: Roam
var player: Car
var net: RoadNet
var phase := CALM
var heat := 1.0                  ## 1 a 5,99
var why := ""
var units: Array[PoliceUnit] = []
var crumbs := PackedVector3Array()      ## tu rastro, un punto cada tres metros
var sirens: Array[AudioStream] = []


static func siren_of(k: int) -> AudioStreamWAV:
	var w: AudioStreamWAV = (load(PoliceKit.PATH + "sirena_%s.wav" % ["larga", "bitono", "corta"][k % 3]) as AudioStreamWAV).duplicate()
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = w.data.size() / (2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1)
	return w


var grip := 1.0                  ## agarre del suelo según el agua
var time := 0.0                  ## lo que dura la persecución
var hold := 0.0                  ## 0..1: cuánto falta para que te detengan
var lost := 0.0                  ## segundos sin que te vea nadie
var last := Vector3.ZERO         ## dónde te vieron por última vez
var ring := 0.0                  ## radio de la búsqueda
var top := 0.0
var rammed := 0
var blocks: Array = []           ## controles puestos: {cars, spikes, pos, passed}
var off := false                 ## carrera, quedada o viaje: la policía no se mete
var _tick := 0
var _rest := 0.0                 ## tregua después de cada final
var _over := 0.0
var _excess := 0
var _stop_t := 0.0
var _still := 0.0
var _block_t := 0.0
var _spawn_t := 0.0
var _hit_t := 0.0
var _hid := 0.0
var _join := 0.0
var _say_t := 0.0
var _obs: Array = []
var _spares: Array[PoliceUnit] = []
var _nums := 0
var _radio: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


static func st() -> Dictionary:
	var g := Goals.state()
	if not g.has("police"): g.police = {"tickets": 0, "caught": 0, "away": 0, "best": 0, "long": 0.0, "paid": 0, "won": 0}
	return g.police


## Lo que hay que haber descargado en el navegador
static func packs() -> Array:
	return ["policia"] + Packs.need(FLEET)


func setup(r: Roam, amount: int) -> void:
	roam = r
	player = r.player
	net = r.net
	_rng.randomize()
	_rest = 12.0
	_radio = AudioStreamPlayer.new()
	_radio.bus = "Efectos"
	_radio.volume_db = -3.0
	add_child(_radio)
	roam.traffic.patrols = amount
	roam.traffic.patrol_ids = PATROLS
	roam.traffic.patrol_made.connect(_dress)
	player.collided.connect(_bump)


func level() -> int: return clampi(int(heat), 1, 5)
func busy() -> bool: return phase in [STOP, CHASE, SEARCH]


## Cuántos coches a la vez: los niveles son los mismos en todas partes, pero un móvil no mueve cinco
func most() -> int:
	return mini(level(), 2 if Lite.on() else (3 if Settings.is_mobile() or Settings.is_web() else 5))


func _dress(c: TrafficCar) -> void:
	_nums += 1
	c.set_meta("unit", _nums)
	PoliceKit.paint([c.view.mat])
	c.set_meta("kit", PoliceKit.fit(c, c.spec))


# --- Cada paso -------------------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if not roam.ready_to_run: return
	_tick += 1
	_say_t = maxf(0.0, _say_t - dt)
	_hit_t = maxf(0.0, _hit_t - dt)
	_rest = maxf(0.0, _rest - dt)
	if roam.held or off:
		for u in units: u.car.input = DriverInput.new()
		return
	if phase != CALM: _trail()
	for u in units: u.tick(dt)
	if _tick % 12 == 0: _slow(0.1)


func _slow(h: float) -> void:
	_blocks_step(h)
	if phase == CALM:
		_leave_step(h)
		if _rest <= 0.0: _watch(h)
		return
	if phase == CAUGHT: return
	grip = Surfaces.road(player.wetness, player.snow_road) * lerpf(1.0, 0.94, player.wetness)
	time += h
	top = maxf(top, player.speed)
	_eyes()
	var near := 1e9
	for u in units: near = minf(near, u.dist if u.sees else 1e9)
	match phase:
		STOP: _halt(h, near)
		CHASE: _chase(h, near)
		SEARCH: _search(h)
	if busy():
		_arrest(h)
		if phase != STOP: _reinforce(h)
		_recycle(h)


## Tu rastro
func _trail() -> void:
	var p := player.global_position
	if crumbs.is_empty() or crumbs[-1].distance_squared_to(p) > 9.0:
		if crumbs.size() > 0 and crumbs[-1].distance_squared_to(p) > 1600.0: crumbs.clear()      # recolocado: el rastro de antes no lleva a ningún sitio
		crumbs.append(p)
		if crumbs.size() > 230: crumbs = crumbs.slice(40)


## El punto más reciente del rastro que pasa junto a un sitio, o -1
func crumb_near(p: Vector3, r: float) -> int:
	var best := r * r
	var out := -1
	for i in range(crumbs.size() - 1, -1, -1):
		var d := crumbs[i].distance_squared_to(p)
		if d < best:
			best = d
			out = i
		elif out >= 0 and d > best * 4.0 + 100.0: break
	if out >= 0 and not _line(p + Vector3(0, 0.8, 0), crumbs[out] + Vector3(0, 0.8, 0)): return -1      # pasa cerca, pero al otro lado de una pared
	return out


func _line(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 3)
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _eyes() -> void:
	var t := player.global_position + Vector3(0, 0.9, 0)
	var n := units.size()
	for i in n:
		if (_tick / 12 + i) % 2 == 0: continue
		var u := units[i]
		var p := u.car.global_position + Vector3(0, 1.3, 0)
		u.dist = p.distance_to(t)
		u.sees = u.dist < SIGHT + 20.0 * level() and _line(p, t)
	if units.any(func(u: PoliceUnit) -> bool: return u.sees):
		last = player.global_position
		lost = 0.0


## Todo lo que un coche de policía tiene que rodear
func obstacles(me: PoliceUnit) -> Array:
	if _tick != _obs_at:
		_obs_at = _tick
		_obs = []
		var p := player.global_position
		for c in roam.traffic.cars: if c.global_position.distance_squared_to(p) < 160000.0: _obs.append(c)
		_obs += roam.cars.filter(func(c: Car) -> bool: return c != player and c.driver_name != "Policía")      # los rivales de una carrera ilegal
		for b in blocks: _obs += b.cars.filter(func(c: Variant) -> bool: return is_instance_valid(c))
	return _obs + units.filter(func(u: PoliceUnit) -> bool: return u != me and u.ix < me.ix).map(func(u: PoliceUnit) -> Node3D: return u.car)
var _obs_at := -1


# --- En calma: las patrullas miran ------------------------------------------------------------------------------------------
func _watch(h: float) -> void:
	if roam.session or not roam.goals.route.is_empty() or (roam.meets and roam.meets.here(70.0)): return
	var kmh := absf(player.speed) * 3.6
	var lim := roam.limit
	var fast := lim > 0 and kmh > lim * 1.3 + 12.0
	var hit: TrafficCar = null
	var seen: TrafficCar = null
	var p := player.global_position
	for c in roam.traffic.cars:
		if not c.patrol: continue
		var d := c.global_position.distance_to(p)
		if not c.driving:
			if c.by_player and c.crashed < 3.0 and d < 40.0: hit = c
			continue
		if d < 105.0 and (fast or _hit_t > 0.0) and _line(c.global_position + Vector3(0, 1.3, 0), p + Vector3(0, 0.9, 0)): seen = c
	if hit: begin(hit, "Has chocado con la policía", 2.0)
	elif seen and _hit_t > 0.0: begin(seen, "Has provocado un accidente", 1.4)
	elif seen:
		_over += h
		if _over > 0.45:
			_excess = roundi(kmh) - lim
			begin(seen, Loc.f("%d km/h en zona de %d", [roundi(kmh), lim]))
	else: _over = 0.0


func _bump(dv: float, at: Vector3) -> void:
	if dv < 1.2: return
	var p := player.to_global(at)
	for u in units:
		if u.car.global_position.distance_to(p) < 4.2:
			if _hit_t <= 0.0 and phase in [CHASE, SEARCH]:
				rammed += 1
				if dv > 3.0: say("golpe")
				_warm(0.10 + minf(0.25, dv * 0.03))
			_hit_t = 0.8
			return
	for c in roam.traffic.cars:
		if c.global_position.distance_to(p) < 5.0:
			_hit_t = 2.5
			if busy(): _warm(0.12)
			return


# --- El alto ----------------------------------------------------------------------------------------------------------------
## Una patrulla del tráfico se convierte en el coche que te sigue
func begin(c: TrafficCar, reason: String, hot := 1.0) -> void:
	why = reason
	_enter(hot)
	var xf := c.global_transform
	var v := c.v if c.driving else 0.0
	var id := c.spec.id
	roam.traffic.cars.erase(c)
	c.queue_free()
	_add(id, xf, v)
	phase = STOP if hot < 2.0 else CHASE
	message.emit("¡Alto, policía!", "warn")
	say("alto" if phase == STOP else "inicio2", true)


func _enter(hot: float) -> void:
	heat = hot
	time = 0.0
	top = 0.0
	hold = 0.0
	lost = 0.0
	rammed = 0
	_stop_t = 0.0
	_still = 0.0
	_block_t = 18.0
	_spawn_t = 6.0
	_over = 0.0
	crumbs.clear()
	last = player.global_position
	roam.traffic.racing = true


## Empieza una persecución sin patrulla de por medio (pruebas y encargos)
func hunt(hot: float, reason := "") -> void:
	why = reason
	_enter(hot)
	phase = CHASE
	_spawn_t = 0.0
	say("refuerzos2", true)


func _halt(h: float, near: float) -> void:
	_stop_t += h
	var v := absf(player.speed)
	_still = _still + h if v < 1.2 else 0.0
	if _still > 1.6 and near < 45.0:
		_ticket()
		return
	if _stop_t > 5.0 and v > 7.0 and (_stop_t > 14.0 or v * 3.6 > maxf(50.0, roam.limit * 1.15) or units.all(func(u: PoliceUnit) -> bool: return u.dist > 90.0)):
		phase = CHASE
		say("inicio" if _rng.randf() < 0.5 else "inicio2", true)
		message.emit("Persecución: no te dejes coger", "warn")


## Has parado a la primera: multa y a seguir
func _ticket() -> void:
	var n := roundi((60.0 + 4.0 * maxf(0.0, _excess)) / 10.0) * 10
	n = _pay(n, "Multa de tráfico")
	st().tickets = int(st().tickets) + 1
	message.emit(Loc.f("Multa de %s: %s", [Career.fmt(n), why]) if n > 0 else "Esta vez te libras con un aviso", "info")
	_end(75.0)


## Multa por una carrera ilegal en la que no se quedan el coche
func fine(k: int) -> int: return _pay(FINE[clampi(k, 0, 5)], "Multa de la policía")


func _pay(n: int, what: String) -> int:
	if roam.cfg.trial: return 0
	n = mini(n, int(Career.free_money() * 0.3 / 10.0) * 10)
	if n > 0:
		Career.spend(n, what)
		st().paid = int(st().paid) + n
	return n


# --- La persecución ----------------------------------------------------------------------------------------------------------
func _warm(k: float) -> void:
	var was := level()
	heat = minf(5.99, heat + k)
	if level() > was:
		message.emit(Loc.f("Nivel %d: %s", [level(), Loc.low(TITLES[level()])]), "warn")
		say("intervencion" if level() == 5 else ("refuerzos" if level() % 2 == 0 else "refuerzos2"), true)
		_spawn_t = minf(_spawn_t, 1.0)


func _chase(h: float, near: float) -> void:
	_warm(h * (1.0 / 48.0 if heat < 3.0 else 1.0 / 70.0) * (1.25 if player.speed > 55.0 else 1.0))
	if player.speed > 62.0 and near > 90.0: say("rapido")
	if near > 1e8 and (units.size() > 0 or time > 9.0): lost += h      # si aún no ha llegado nadie, no te han perdido: te están buscando el sitio
	if lost > 3.5:
		phase = SEARCH
		_hid = 0.0
		ring = 110.0 + 25.0 * level()
		say("perdido", true)
		message.emit("Te han perdido de vista: escóndete", "go")
		for u in units: u.goal = last
		return
	_block_t -= h
	if level() >= 3 and _block_t <= 0.0 and player.speed > 11.0: _block_t = 34.0 - 3.0 * level() if _road_block() else 3.0


## Te buscan, pero sigues corriendo a la vista de todo el mundo
func _spotted() -> bool: return _hid > 4.0 and player.speed > 13.0 and roam.goals.on_road


## Lo que hay que aguantar escondido
func need() -> float: return 8.0 + 3.5 * level()


## Escondido y quieto te pierden pronto; por la carretera a toda velocidad siempre hay alguien que avisa
func _search(h: float) -> void:
	var v := absf(player.speed)
	lost += h * (1.0 if v < 4.0 or not roam.goals.on_road else (0.6 if v < 20.0 else 0.35))
	_hid += h
	if units.any(func(u: PoliceUnit) -> bool: return u.sees):
		phase = CHASE
		if _hid > 2.0:
			say("visto", true)
			message.emit("¡Te han visto!", "warn")
		lost = 0.0
		return
	if lost > 6.0: say("busca")
	for u in units:
		if u.goal == Vector3.INF or u.car.global_position.distance_to(u.goal) < 28.0:
			var a := _rng.randf() * TAU
			var w := net.locate(last + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.3, 1.0) * ring, 120.0)
			if not w.is_empty():
				u.goal = w[0].point(w[1])
				u._route_t = 0.0
	if lost > need(): _escaped()


func _escaped() -> void:
	var k := level()
	var full := time > 25.0      # una fuga de nada no se paga
	var info := {"level": k, "time": time, "top": top, "rammed": rammed, "money": 0, "xp": 0, "notes": []}
	var s := st()
	s.away = int(s.away) + 1
	s.best = maxi(int(s.best), k)
	s.long = maxf(float(s.long), snappedf(time, 0.1))
	if not roam.cfg.trial and full:
		info.money = PRIZE[k]
		info.xp = XP[k]
		Career.earn(info.money, "Fuga de la policía")
		s.won = int(s.won) + int(info.money)
		info.notes = Career.add_xp(info.xp)
	info.notes += Career.check_achievements()
	say("fuga", true)
	SaveGame.save_game()
	_end(45.0)
	away.emit(info)


func _arrest(h: float) -> void:
	var by := units.any(func(u: PoliceUnit) -> bool: return u.sees and u.dist < 9.5)
	if phase == STOP: return
	if by and absf(player.speed) < 1.6: hold += h / (3.4 - 0.3 * level())
	else: hold = maxf(0.0, hold - h * (0.9 if absf(player.speed) > 3.0 else 0.3))
	if hold >= 1.0: _busted()


func _busted(left := false) -> void:
	var k := level()
	var s := st()
	s.caught = int(s.caught) + 1
	var info := {"level": k, "time": time, "top": top, "rammed": rammed, "why": why, "fine": 0 if roam.bet.size() else _pay(FINE[k], "Multa de la policía")}      # en una carrera ilegal lo decide el depósito
	if left:
		_end(0.0)
		return
	say("detenido", true)
	SaveGame.save_game()
	phase = CAUGHT
	hold = 1.0
	caught.emit(info)


## Te entregas desde la pausa, o cierras la partida con ellos detrás
func give_up(quitting := false) -> void:
	if busy(): _busted(quitting)


## Se acabó: las unidades se van y el tráfico vuelve a lo suyo
func _end(rest: float) -> void:
	phase = CALM
	_rest = rest
	hold = 0.0
	lost = 0.0
	_over = 0.0
	_hit_t = 0.0
	crumbs.clear()
	roam.traffic.racing = roam.session != null
	for u in units:
		u.leaving = true
		u.lights(false)
		u.goal = Vector3.INF
		u.gone = 0.0


## Después de la ficha de la detención
func release() -> void:
	if phase == CAUGHT: _end(60.0)


func _leave_step(h: float) -> void:
	for i in range(units.size() - 1, -1, -1):
		var u := units[i]
		if u.goal == Vector3.INF:
			var p := u.car.global_position
			var away_ := p + (p - player.global_position).normalized() * 380.0
			var w := net.locate(away_, 300.0)
			u.goal = w[0].point(w[1]) if not w.is_empty() else away_
		u.dist = u.car.global_position.distance_to(player.global_position)
		u.gone = u.gone + h if not _on_camera(u.car.global_position) else 0.0
		if (u.gone > 0.6 and u.dist > 25.0) or u.dist > 220.0 or u.jammed() or _rest < 15.0: _drop(u)


# --- Unidades ----------------------------------------------------------------------------------------------------------------
## Coche para ese nivel: el de la flota que más se acerque a tu ritmo, con las mejoras que falten
func pick(k: int) -> Array:
	var me := player.spec.index + (0 if roam.cfg.trial else 12 * _ups())
	var want := me * (0.80 + 0.045 * k)
	var best := "dunmore_marshal"
	var bd := 1e9
	for i in FLEET.size():
		var id: String = FLEET[i]
		if not Packs.has(Packs.light(id)): continue
		var q := VehicleSpec.peek(id).index
		var d := absf(q + 60.0 - want) + (12.0 * _rng.randf()) + (22.0 if units.any(func(u: PoliceUnit) -> bool: return u.car.spec.id == id) else 0.0)
		if d < bd:
			bd = d
			best = id
	return [best, kit_for(best, want)]


func _ups() -> int:
	var n := 0
	var u: Dictionary = Career.car(int(roam.cfg.uid)).get("up", {})
	for x in u: n += int(u[x])
	return n


static func kit_for(id: String, want: float) -> Dictionary:
	var k := clampi(int(ceilf((want - VehicleSpec.peek(id).index) / 55.0)), 0, 3)
	var up := {}
	for q in ["engine", "weight", "brakes", "susp"]: if k > 0: up[q] = k
	if k > 1: up.width = k - 1
	return {"up": up}


func _add(id: String, xf: Transform3D, v: float) -> PoliceUnit:
	var u: PoliceUnit = null
	for s in _spares: if s.car.spec.id == id: u = s
	if u:
		_spares.erase(u)
		u.leaving = false
		u.hits = 0
	else:
		u = PoliceUnit.new()
		_nums += 1
		u.setup(self, id, _nums, kit_for(id, player.spec.index * (0.80 + 0.045 * level())))
	var used := units.map(func(q: PoliceUnit) -> int: return q.ix)
	u.ix = 0
	while u.ix in used: u.ix += 1
	if sirens.is_empty(): for k in 3: sirens.append(siren_of(k))
	roam.add_child(u.car)
	u.car.global_transform = xf
	u.place(xf, v)
	units.append(u)
	roam.cars.append(u.car)
	roam.fx.add_car(u.car)
	roam.traffic.others = roam.traffic.others + [u.car]
	u.lights(true)
	u.wail(u.ix)
	return u


func _drop(u: PoliceUnit) -> void:
	units.erase(u)
	roam.cars.erase(u.car)
	roam.fx.remove_car(u.car)
	roam.traffic.others = roam.traffic.others.filter(func(c: Node) -> bool: return c != u.car)
	roam.people.others = roam.people.others.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c != u.car)
	u.lights(false)
	roam.remove_child(u.car)
	if _spares.size() < 2: _spares.append(u)      # se guarda para la próxima: montar un coche cuesta unas centésimas
	else: u.car.queue_free()


func _on_camera(p: Vector3) -> bool:
	var cam := player.get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(p + Vector3.UP) and cam.global_position.distance_to(p) < 400.0


## Un sitio en la calzada, fuera de tu vista, mirando hacia ti
func spot() -> Variant:
	var city: bool = roam.goals.on_road and roam.goals.here[0].type <= RoadNet.AVENUE      # entre edificios pueden salir de la vuelta de la esquina
	var lo := 65.0 if city else 130.0
	var hi := 150.0 if city else 260.0
	var p := player.global_position
	var v := player.linear_velocity
	for i in 14:
		var a := _rng.randf() * TAU
		if v.length() > 10.0 and i < 9: a = atan2(v.z, v.x) + _rng.randf_range(-0.7, 0.7) + (PI if i % 3 == 0 else 0.0)
		var r := _rng.randf_range(lo, hi)
		var h := net.locate(p + Vector3(cos(a), 0, sin(a)) * r, 70.0)
		if h.is_empty() or h[0].lanes.is_empty(): continue
		var e: RoadNet.Edge = h[0]
		var s := clampf(h[1], minf(e.ia + 8.0, e.length * 0.5), maxf(e.length - e.ib - 8.0, e.length * 0.5))
		var d := 1 if e.dir(s).dot(p - e.point(s)) >= 0.0 else -1
		var q := RoadNet.level(e, e.side(s, float(e.lanes[0]) * d))
		var far := q.distance_to(p)
		if far < lo * 0.8 or far > hi * 1.3 or (_on_camera(q) and (not city or _line(q + Vector3(0, 1, 0), p + Vector3(0, 1.2, 0)))) or not roam.world.solid_at(q): continue
		if units.any(func(u: PoliceUnit) -> bool: return u.car.global_position.distance_to(q) < 14.0): continue
		if roam.traffic.cars.any(func(c: TrafficCar) -> bool: return c.global_position.distance_to(q) < 9.0): continue
		var ahead := v.length() > 10.0 and v.dot(q - p) > 0.0
		if ahead and e.dir(s).dot(v) * d < 0.0:      # por delante va en tu mismo sentido, para que te lo encuentres
			d = -d
			q = RoadNet.level(e, e.side(s, float(e.lanes[0]) * d))
		return [Transform3D(Basis.looking_at(e.dir(s) * d), q + Vector3(0, 0.03, 0)), clampf(v.length() * (0.65 if ahead else 1.1), 12.0, 48.0)]
	return null


func _reinforce(h: float) -> void:
	_spawn_t -= h
	if _spawn_t > 0.0 or units.size() >= most() or (phase == SEARCH and not _spotted()): return
	_spawn_t = 0.6
	var xf: Variant = spot()
	if xf == null: return
	_spawn_t = 5.0 if units.size() > 0 else 0.6
	_add(pick(level())[0], xf[0], xf[1])


## Quien se ha quedado muy atrás, atascado o donde aún no hay suelo cargado vuelve a entrar por otro lado
func _recycle(h: float) -> void:
	_join -= h
	for u in units:
		var p := u.car.global_position
		u.gone = u.gone + h if not _on_camera(p) else 0.0
		var ground := roam.world.solid_at(p)
		if u.car.freeze == ground: u.car.freeze = not ground
		if phase == SEARCH and not _spotted(): continue      # quien te busca no sabe dónde estás
		if not ground or (u.gone > 1.0 and (u.dist > 330.0 or (u.jammed() and u.dist > 40.0) or (level() > 1 and u.gone > 2.5 and u.dist > (110.0 if roam.limit > 0 and roam.limit <= 50 else 170.0) and not u.sees and _join <= 0.0))) or p.y < -2.0 or (u.car.global_basis.y.y < 0.35 and u.gone > 1.5):
			var xf: Variant = spot()
			if xf != null:
				u.car.freeze = false
				u.place(xf[0], xf[1])
				_join = 7.0 - level()


# --- Controles ---------------------------------------------------------------------------------------------------------------
## Coches cruzados en la carretera, con un hueco. A partir del nivel 4, el hueco lleva pinchos.
func _road_block() -> bool:
	if not roam.goals.on_road or blocks.size() > 0 or roam.session: return false      # en plena carrera, no: se los comerían los rivales
	var here: Array = roam.goals.here
	var way := 1.0 if here[0].dir(here[1]).dot(-player.global_basis.z) >= 0.0 else -1.0
	var at := net.behind(here[0], here[1], -way, _rng.randf_range(260.0, 330.0))      # «por detrás» del sentido contrario es por delante
	var h := net.locate(at.origin, 20.0)
	if h.is_empty() or h[0].lanes.is_empty(): return false
	var e: RoadNet.Edge = h[0]
	var s := clampf(h[1], e.ia + 26.0, e.length - e.ib - 26.0)
	if e.length - e.ia - e.ib < 60.0 or not net.span_at(e, s).is_empty(): return false
	var c := RoadNet.level(e, e.point(s))
	if c.distance_to(player.global_position) < 170.0 or not roam.world.solid_at(c): return false
	var d := e.dir(s)
	var x := d.cross(Vector3.UP).normalized()
	var gap := 3.9 if level() < 5 else 3.4
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var room := e.hw * 2.0 - gap
	var b := {"cars": [], "spikes": null, "pos": c, "age": 0.0, "near": 1e9}
	var n := clampi(roundi(room / 5.1), 1, 3)
	for i in n:
		var id: String = PATROLS[(i + _nums) % PATROLS.size()]
		var lat := -side * (e.hw - room * (i + 0.5) / n)
		var q := RoadNet.level(e, c + x * lat + d * (0.5 if i % 2 else -0.5))
		var t := _still_car(id)
		roam.add_child(t)
		t.global_transform = Transform3D(Basis.looking_at(x * (1.0 if i % 2 else -1.0)).rotated(Vector3.UP, _rng.randf_range(-0.16, 0.16)), q)
		t.reset_physics_interpolation()
		t.crash(false)
		b.cars.append(t)
	if level() >= 4:
		var sk := PoliceSpikes.new()
		roam.add_child(sk)
		sk.global_transform = Transform3D(Basis(x, Vector3.UP, -d).orthonormalized(), RoadNet.level(e, c + x * side * (e.hw - gap * 0.5)) + Vector3(0, 0.02, 0))
		sk.setup(gap, player)
		sk.bitten.connect(func(_n: int) -> void: message.emit("¡Pinchazo!", "warn"))
		b.spikes = sk
	blocks.append(b)
	roam.traffic.others = roam.traffic.others + b.cars
	say("pinchos" if level() >= 4 and _rng.randf() < 0.5 else "control", true)
	message.emit(Loc.f("Control en %d m", (roundi(c.distance_to(player.global_position) / 10.0) * 10)), "warn")
	return true


func _still_car(id: String) -> TrafficCar:
	var t := TrafficCar.new()
	_nums += 1
	t.setup(VehicleSpec.load_id(id), PoliceKit.look(_nums), net)
	t.patrol = true
	_dress(t)
	(t.get_meta("kit") as PoliceKit).set_on(true)
	return t


## Un coche patrulla parado con las luces puestas: quien lo pide lo coloca y lo retira
func park() -> TrafficCar:
	var l := PATROLS.filter(func(id: String) -> bool: return Packs.has(Packs.light(id)))
	var t := _still_car(l[_rng.randi() % l.size()])
	t.driving = false
	t.freeze = true
	return t


func _blocks_step(h: float) -> void:
	for i in range(blocks.size() - 1, -1, -1):
		var b: Dictionary = blocks[i]
		b.age += h
		var d: float = (b.pos as Vector3).distance_to(player.global_position)
		b.near = minf(b.near, d)
		var seen := _on_camera(b.pos)
		if (not seen and (d > b.near + 90.0 or not busy())) or d > 520.0 or b.age > 90.0:
			roam.traffic.others = roam.traffic.others.filter(func(c: Node) -> bool: return not c in b.cars)
			for c in b.cars: c.queue_free()
			if b.spikes: b.spikes.queue_free()
			blocks.remove_at(i)


func _process(dt: float) -> void:
	for b in blocks: for c in b.cars: c.view.set_lights(maxf(0.3, roam.world.night), 0.0)


# --- Todo lo demás ------------------------------------------------------------------------------------------------------------
## Viaje, carrera o fin de la partida: fuera todo
func clear() -> void:
	phase = CALM
	_rest = maxf(_rest, 10.0)
	hold = 0.0
	crumbs.clear()
	while units.size() > 0: _drop(units[-1])
	for b in blocks:
		for c in b.cars: c.queue_free()
		if b.spikes: b.spikes.queue_free()
	blocks.clear()
	if roam.session == null:
		roam.traffic.racing = false
		roam.traffic.others = []


func _exit_tree() -> void:
	for u in _spares: u.car.free()
	_spares.clear()


func say(k: String, force := false) -> void:
	if _say_t > 0.0 and not force: return
	_say_t = 9.0
	if Packs.has("policia"):
		_radio.stream = load(PoliceKit.PATH + "r_%s.ogg" % k)
		_radio.play()
		Radio.hush(_radio.stream.get_length() + 0.3)
	radio.emit(RADIO[k])


## Unidades en el minimapa, con el color de sus luces
func dots() -> Array:
	var l := []
	var blink := Time.get_ticks_msec() / 260 % 2 == 0
	if busy():
		for u in units: l.append([Vector2(u.car.global_position.x, u.car.global_position.z), Color(1.0, 0.18, 0.18) if blink == (u.ix % 2 == 0) else Color(0.25, 0.5, 1.0), ""])
		for b in blocks: l.append([Vector2(b.pos.x, b.pos.z), Color(1.0, 0.75, 0.1), ""])
	return l
