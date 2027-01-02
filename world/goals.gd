class_name Goals
extends Node3D
## Retos del mundo abierto: radares, tramos de velocidad media, zonas de derrape, rutas contra el reloj, carteles que romper
## y carreteras por descubrir. Lo conseguido se guarda en la partida.
signal message(text: String, kind: String)
signal paid(text: String, credits: int)
signal scored(kind: String, name_: String, value: float)      ## una marca hecha, sea la que sea
signal race_asked(rid: String)      ## el jugador se ha parado en el círculo de una carrera

const KIND := {"radar": "Radar", "zone": "Velocidad media", "drift": "Derrape", "route": "Ruta", "race": "Carrera", "outlaw": "Ilegal", "meet": "Quedada", "job": "Encargo", "drag": "Aceleración", "limit": "Tráfico al límite"}
const PRIZE := {"radar": [400, 900, 2000], "zone": [500, 1200, 2600], "drift": [500, 1200, 2600], "route": [1200, 2800, 6500], "limit": [1000, 2400, 5500]}
const XP := [40, 90, 180]
const MEDAL := ["Sin medalla", "Bronce", "Plata", "Oro"]
const BOARD_PRIZE := 500
const ALL_BOARDS := 25000
const ROADS := [[0.25, 3000], [0.50, 6000], [0.75, 10000], [1.0, 30000]]
const BIN := 100.0
const ROUTE_K := [1.85, 1.50, 1.28]      ## bronce, plata y oro respecto al tiempo de referencia del coche

var net: RoadNet
var player: VehicleBody
var traffic: Traffic
var active := {}              ## lo que se está puntuando: {kind, name, text, value, frac}
var here := []                ## tramo en el que está el jugador: [tramo, avance, lateral, distancia]
var on_road := false
var route := {}               ## ruta en marcha: {i, pts, cum, k, t, state (1 cuenta atrás, 2 en marcha), par, lost}
var _prev := []
var _zone := {}
var _drift := {}
var _bins := PackedInt32Array()      ## primer trozo de cada tramo
var _total := 0
var _road := PackedByteArray()
var _boards := {}             ## número -> malla
var _bits: Array = []         ## trozos volando
var _arm := 0.0
var _rings: Array[MeshInstance3D] = []
var _races: Array[MeshInstance3D] = []
var _asked := ""              ## no se vuelve a ofrecer la misma carrera hasta salir de su círculo
var busy := false             ## carrera en marcha: los retos esperan
var quiet := false            ## con un encargo entre manos no salen rutas ni carreras
var races_on := true          ## en una sala en red no hay carreras de calle
var _traces := {}
var _pars := {}
var _acc := 0.0
var _km := 0.0                ## metros desde la última vez que se apuntaron para el reto de la semana
var _board_mesh: Mesh
var _prize_snd: AudioStreamPlayer


static var _copy: Variant = null
## Con amigos los retos se juegan sobre una copia: ni pagan ni se apuntan
static func sandbox(on: bool) -> void:
	_copy = SaveGame.data.world.duplicate(true) if on else null


## Falso con amigos: ni se paga ni se apunta
static func real() -> bool: return _copy == null


static func state() -> Dictionary:
	var w: Dictionary = SaveGame.data.world if _copy == null else _copy
	for q in [["roads", ""], ["boards", []], ["medals", {}], ["best", {}], ["pos", []], ["road_step", 0]]:
		if not w.has(q[0]): w[q[0]] = q[1]
	return w


func setup(n: RoadNet, p: VehicleBody) -> void:
	net = n
	player = p
	for e in net.edges:
		_bins.append(_total)
		if not e.lanes.is_empty(): _total += maxi(1, int(ceilf(e.length / BIN)))
	_road.resize(_total)
	var s: String = state().roads
	if s.length() == _total:
		for i in _total: _road[i] = 1 if s[i] == "1" else 0
	_make_board()
	for r in net.meta.routes: _rings.append(_ring(net.via_trace(r.via, 60.0)[0], Color(1.0, 0.42, 0.10)))
	for k in LimitRun.PLACES.size(): _rings.append(_ring(LimitRun.pose(net, k).origin, RoadMap.ICON.limit))
	for r in StreetData.index(): _races.append(_ring(Vector3(r.pos[0], r.pos[1], r.pos[2]), Color(1.0, 0.12, 0.16)))
	for r in Outlaw.index(): _races.append(_ring(Vector3(r.pos[0], r.pos[1], r.pos[2]), RoadMap.ICON.outlaw))
	_races.append(_ring(Drag.spot().origin, RoadMap.ICON.drag))
	_prize_snd = AudioStreamPlayer.new()
	_prize_snd.stream = load("res://assets/audio/prize.wav")
	_prize_snd.bus = "Efectos"
	add_child(_prize_snd)


# --- Consulta ------------------------------------------------------------------------------------------------------------
static func list(net_: RoadNet) -> Array:
	var o := []
	for r in net_.meta.radars: o.append({"kind": "radar", "name": r.name, "goal": r.goal, "pos": net_.edges[int(r.edge)].point(float(r.f) * net_.edges[int(r.edge)].length)})
	for r in net_.meta.zones: o.append({"kind": "zone", "name": r.name, "goal": r.goal, "pos": net_.edges[int(r.edge)].point(float(r.f0) * net_.edges[int(r.edge)].length)})
	for r in net_.meta.drifts:
		var p := Vector3((r.rect[0] + r.rect[1]) * 0.5, 24.0, (r.rect[2] + r.rect[3]) * 0.5) if int(r.edge) < 0 else net_.edges[int(r.edge)].point(float(r.f0) * net_.edges[int(r.edge)].length)
		o.append({"kind": "drift", "name": r.name, "goal": r.goal, "pos": p})
	for i in net_.meta.routes.size(): o.append({"kind": "route", "name": net_.meta.routes[i].name, "i": i, "pos": net_.via_point(net_.meta.routes[i].via[0])})
	for k in LimitRun.PLACES.size(): o.append({"kind": "limit", "name": LimitRun.PLACES[k].name, "goal": LimitRun.PLACES[k].goal, "i": net_.meta.routes.size() + k, "pos": LimitRun.pose(net_, k).origin})
	for r in StreetData.index(): o.append({"kind": "race", "name": r.name, "id": r.id, "pos": Vector3(r.pos[0], r.pos[1], r.pos[2])})
	return o


## Las carreras ilegales y la pista de aceleración van aparte: no dan medallas
static func outlaws() -> Array:
	return Outlaw.index().map(func(r: Dictionary) -> Dictionary: return {"kind": "outlaw", "name": r.name, "id": r.id, "pos": Vector3(r.pos[0], r.pos[1], r.pos[2])}) + [Drag.place()]


## Carreras urbanas ganadas en el nivel que se diga o en uno superior
static func races_won(level: int) -> int:
	var k := 0
	for r in StreetData.index(): if medal("race", r.name) >= level: k += 1
	return k


static func key(kind: String, name_: String) -> String:
	return kind + ":" + name_


static func medal(kind: String, name_: String) -> int:
	return int(state().medals.get(key(kind, name_), 0))


static func best(kind: String, name_: String) -> float:
	return float(state().best.get(key(kind, name_), 0.0))


static func show_value(kind: String, v: float) -> String:
	if kind == "route" or kind == "race": return LapTimer.fmt(v)
	if kind == "drift" or kind == "limit": return Loc.f("%s puntos", Career.fmt(int(v)).replace(" Cr", ""))
	return Loc.f("%d km/h", roundi(v))


func road_share() -> float:
	return float(_road.count(1)) / maxf(_total, 1.0)


func boards_left() -> int:
	return net.meta.boards.size() - state().boards.size()


## Recorrido completo de una ruta: sale unos metros después del primer punto y acaba antes del último
func trace_of(i: int) -> PackedVector3Array:
	if not _traces.has(i): _traces[i] = net.via_trace(net.meta.routes[i].via)
	return _traces[i]


func par_of(i: int) -> float:
	if not _pars.has(i): _pars[i] = RoadNet.par(trace_of(i), player.spec)
	return _pars[i]


func goal_of(i: int) -> Array:
	return ROUTE_K.map(func(k: float) -> float: return ceilf(par_of(i) * k))


func start_pose(i: int) -> Transform3D:
	if i >= net.meta.routes.size(): return LimitRun.pose(net, i - net.meta.routes.size())
	var t := trace_of(i)
	var d := (t[2] - t[0]).normalized()
	var p := t[0] + d.cross(Vector3.UP) * 2.2
	return Transform3D(Basis.looking_at(d), p)


# --- Marcha --------------------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if player == null: return
	if not route.is_empty(): _run_route(dt)
	_bits_life(dt)
	_acc += dt
	if _acc < 0.05: return
	var h := _acc
	_acc = 0.0
	var p := player.global_position
	here = net.locate(p, 45.0)
	on_road = not here.is_empty() and here[3] < here[0].hw + 3.5
	if on_road: _discover(here[0], here[1])
	_km += absf(player.speed) * h
	if _km >= 250.0:
		weekly("km", "", 0, _km / 1000.0)
		_km = 0.0
	if busy:
		_boards_near(p)
		_prev = here
		return
	_radars()
	_zones(h)
	_drifts(h)
	_boards_near(p)
	if route.is_empty(): _starts(p, h)
	_prev = here


func _crossed(e: int, s: float) -> int:
	if _prev.is_empty() or here.is_empty() or here[0].i != e or _prev[0].i != e or absf(here[1] - _prev[1]) > 30.0: return 0
	if (_prev[1] - s) * (here[1] - s) > 0.0 or _prev[1] == here[1]: return 0
	return 1 if here[1] > _prev[1] else -1


func _radars() -> void:
	if not on_road: return
	for r in net.meta.radars:
		if here[0].i != int(r.edge) or _crossed(int(r.edge), float(r.f) * here[0].length) == 0: continue
		_score("radar", r.name, absf(player.speed) * 3.6, r.goal)


func _zones(dt: float) -> void:
	if _zone.is_empty():
		if not on_road: return
		for z in net.meta.zones:
			if here[0].i != int(z.edge): continue
			var L: float = here[0].length
			for q in [[z.f0, z.f1], [z.f1, z.f0]]:
				var c := _crossed(int(z.edge), float(q[0]) * L)
				if c != 0 and (c > 0) == (float(q[1]) > float(q[0])):
					_zone = {"z": z, "to": float(q[1]) * L, "from": float(q[0]) * L, "t": 0.0, "off": 0.0}
					message.emit(Loc.f("%s: mantén la media", z.name), "info")
	else:
		var z: Dictionary = _zone.z
		_zone.t += dt
		_zone.off = 0.0 if on_road and here[0].i == int(z.edge) else float(_zone.off) + dt
		if _zone.off > 3.0 or _zone.t > 900.0 or _crossed(int(z.edge), _zone.from) != 0:
			message.emit("Tramo anulado", "warn")
			_zone = {}
			active = {}
			return
		var done := absf(here[1] - float(_zone.from)) if not here.is_empty() and here[0].i == int(z.edge) else 0.0
		var avg := done / maxf(_zone.t, 0.1) * 3.6
		active = {"kind": "zone", "name": z.name, "text": Loc.f("%d km/h de media", roundi(avg)), "value": avg, "goal": z.goal, "frac": done / absf(float(_zone.to) - float(_zone.from))}
		if _crossed(int(z.edge), _zone.to) != 0:
			_score("zone", z.name, absf(float(_zone.to) - float(_zone.from)) / _zone.t * 3.6, z.goal)
			_zone = {}
			active = {}


func _in_drift(d: Dictionary) -> bool:
	if int(d.edge) < 0:
		var p := player.global_position
		return p.x > d.rect[0] and p.x < d.rect[1] and p.z > d.rect[2] and p.z < d.rect[3]
	if not on_road or here[0].i != int(d.edge): return false
	var f: float = here[1] / here[0].length
	return f > float(d.f0) and f < float(d.f1)


## Puntos por derrapar: ángulo entre el morro y la trayectoria por la velocidad
func _drifts(dt: float) -> void:
	if player.spec.bike: return      # una moto no derrapa por puntos
	if _drift.is_empty():
		for d in net.meta.drifts:
			if _in_drift(d) and player.speed > 6.0:
				_drift = {"d": d, "pts": 0.0, "off": 0.0, "idle": 0.0}
				message.emit(Loc.f("Zona de derrape: %s", d.name), "info")
				break
		return
	var d: Dictionary = _drift.d
	var inside := _in_drift(d)
	_drift.off = 0.0 if inside else float(_drift.off) + dt
	var v := player.linear_velocity
	v.y = 0.0
	var a := v.angle_to(-player.global_basis.z) if v.length() > 6.0 else 0.0
	var ok := inside and a > 0.17 and a < 1.75 and player.wheels.any(func(w: WheelState) -> bool: return w.contact)
	if ok:
		_drift.pts += v.length() * sin(minf(a, 1.2)) * dt * 22.0
		_drift.idle = 0.0
	else: _drift.idle += dt
	if _drift.pts > 1.0: active = {"kind": "drift", "name": d.name, "text": show_value("drift", _drift.pts), "value": _drift.pts, "goal": d.goal, "frac": float(_drift.pts) / float(d.goal[2])}
	var free := int(d.edge) < 0
	if _drift.off > 1.5 or (free and _drift.idle > 4.0 and _drift.pts > 1.0) or player.speed < -2.0:
		if _drift.pts > 60.0: _score("drift", d.name, _drift.pts, d.goal)
		_drift = {}
		if route.is_empty(): active = {}


# --- Rutas ---------------------------------------------------------------------------------------------------------------
func _starts(p: Vector3, dt: float) -> void:
	if quiet:
		for q in _rings + _races: q.visible = false
		return
	var near := -1
	for i in _rings.size():
		var d := _rings[i].global_position.distance_to(p)
		_rings[i].visible = d < 500.0 and (races_on or i < net.meta.routes.size())
		if d < 7.5: near = i
	if near < 0 and _near_race(p, dt): return
	if near < 0:
		if _arm > 0.0:
			_arm = 0.0
			active = {}
		return
	var lim: bool = near >= net.meta.routes.size()
	if lim and not races_on: return
	var r: Dictionary = LimitRun.PLACES[near - net.meta.routes.size()] if lim else net.meta.routes[near]
	var what := "limit" if lim else "route"
	if absf(player.speed) > 1.5:
		_arm = 0.001
		active = {"kind": what, "name": r.name, "text": "Detente en el círculo para empezar", "value": 0.0, "frac": 0.0}
		return
	_arm += dt
	active = {"kind": what, "name": r.name, "text": "Preparado…", "value": 0.0, "frac": clampf(_arm / 1.5, 0.0, 1.0)}
	if _arm > 1.5: start_route(near)


## Círculos de las carreras: parado dentro, se abre su ficha
func _near_race(p: Vector3, dt: float) -> bool:
	var at := {}
	var l := StreetData.index() + Outlaw.index() + [Drag.place()]
	for i in _races.size():
		var d := _races[i].position.distance_to(p)
		_races[i].visible = d < 500.0 and races_on
		if d < 7.5 and races_on: at = l[i]
	if at.is_empty():
		_asked = ""
		return false
	if _asked == at.id: return false
	var slow := absf(player.speed) < 1.5
	_arm = _arm + dt if slow else 0.001
	active = {"kind": "drag" if at.id == "drag" else ("race" if Outlaw.find(at.id).is_empty() else "outlaw"), "name": at.name, "text": "Preparado…" if slow else "Detente en el círculo para verla", "value": 0.0, "frac": clampf(_arm / 0.8, 0.0, 1.0)}
	if _arm > 0.8:
		_arm = 0.0
		_asked = at.id
		active = {}
		race_asked.emit(at.id)
	return true


## Mientras se corre, los retos y sus círculos desaparecen
func pause(on: bool) -> void:
	busy = on
	_arm = 0.0
	_drift = {}
	_zone = {}
	active = {}
	for q in _rings + _races: q.visible = false


func start_route(i: int) -> void:
	_arm = 0.0
	_drift = {}
	_zone = {}
	if i >= net.meta.routes.size():
		_start_limit(i)
		return
	var pts := trace_of(i)
	var cum := PackedFloat32Array([0.0])
	for k in range(1, pts.size()): cum.append(cum[-1] + pts[k].distance_to(pts[k - 1]))
	route = {"i": i, "pts": pts, "cum": cum, "k": 0, "t": 0.0, "state": 1, "wait": 3.0, "lost": 0.0, "goal": goal_of(i), "s": 0.0}
	player.place(start_pose(i).translated(Vector3(0, 0.12, 0)))
	player.frozen_controls = true
	for q in _rings + _races: q.visible = false
	message.emit("3", "info")


func _start_limit(i: int) -> void:
	var l := LimitRun.new()
	player.place(start_pose(i).translated(Vector3(0, 0.12, 0)))
	l.begin(self, i - net.meta.routes.size())
	route = {"i": i, "limit": l, "state": 1, "wait": 3.0}
	active = {"kind": "limit", "name": l.place.name, "text": "0", "value": 0.0, "goal": l.place.goal, "frac": 0.0, "run": l}
	player.frozen_controls = true
	for q in _rings + _races: q.visible = false
	message.emit("3", "info")


func abort_route() -> void:
	if route.is_empty(): return
	var l: LimitRun = route.get("limit")
	if l: l.end()
	route = {}
	active = {}
	player.frozen_controls = false
	message.emit("Prueba abandonada" if l else "Ruta abandonada", "warn")


func _run_limit(dt: float) -> void:
	var l: LimitRun = route.limit
	l.step(dt)
	active.text = Career.fmt(int(l.pts)).replace(" Cr", "")
	active.value = l.pts
	active.frac = l.done / l.length
	if l.over == "": return
	l.end()
	route = {}
	active = {}
	if l.over != "fin":
		message.emit({"fuera": "Te has salido de la autovía: no cuenta", "vuelta": "Has dado la vuelta: no cuenta", "parado": "Te has quedado parado: no cuenta"}[l.over], "warn")
		return
	_score("limit", l.place.name, l.pts, l.place.goal)


func _run_route(dt: float) -> void:
	var r := route
	if r.state == 1:
		var a := ceili(r.wait)
		r.wait -= dt
		if r.wait <= 0.0:
			r.state = 2
			player.frozen_controls = false
			message.emit("¡Ya!", "go")
		elif ceili(r.wait) != a: message.emit(str(ceili(r.wait)), "info")
		return
	if r.has("limit"):
		_run_limit(dt)
		return
	var name_: String = net.meta.routes[r.i].name
	r.t += dt
	var p := player.global_position
	var bd := INF
	var bk: int = r.k
	for k in range(r.k, mini(r.k + 30, r.pts.size())):
		var q: Vector3 = r.pts[k] - p
		var d := q.x * q.x + q.z * q.z + absf(q.y) * 4.0
		if d < bd:
			bd = d
			bk = k
	if bd < 1600.0:
		r.k = bk
		r.lost = 0.0
	else: r.lost += dt
	r.s = r.cum[r.k]
	var gold: float = r.goal[2]
	active = {"kind": "route", "name": name_, "text": LapTimer.fmt(r.t), "value": r.t, "goal": r.goal, "frac": r.s / r.cum[-1], "left": r.cum[-1] - r.s, "pace": r.t - gold * r.s / r.cum[-1]}
	if r.lost > 12.0 or r.t > float(r.goal[0]) * 3.0:
		message.emit("Te has salido de la ruta" if r.lost > 12.0 else "Ruta anulada: demasiado tiempo", "warn")
		route = {}
		active = {}
		return
	if r.k >= r.pts.size() - 2 and bd < 400.0:
		route = {}
		active = {}
		_score("route", name_, r.t, r.goal)


# --- Medallas y premios --------------------------------------------------------------------------------------------------
static func medal_for(kind: String, v: float, goal: Array) -> int:
	var m := 0
	for i in 3:
		if (v <= float(goal[i])) if kind == "route" else (v >= float(goal[i])): m = i + 1
	return m


func _score(kind: String, name_: String, v: float, goal: Array) -> void:
	var st := state()
	var k := key(kind, name_)
	var had := int(st.medals.get(k, 0))
	var m := medal_for(kind, v, goal)
	var old := float(st.best.get(k, 0.0))
	var better := old == 0.0 or (v < old if kind == "route" else v > old)
	if better: st.best[k] = snappedf(v, 0.001)
	var txt := Loc.f("%s · %s", [name_, show_value(kind, v)])
	if m > had:
		st.medals[k] = m
		var sum := 0
		for i in range(had, m): sum += int(PRIZE[kind][i])
		message.emit(Loc.f("%s · %s", [txt, MEDAL[m]]), "record")
		_pay(Loc.f("%s: %s", [MEDAL[m], name_]), sum, XP[m - 1])
	else:
		message.emit(txt + Loc.t("  ·  tu mejor marca" if better and old > 0.0 else ""), "record" if better and old > 0.0 else "info")
		if better: SaveGame.save_game()
	weekly(kind, name_, m)
	scored.emit(kind, name_, v)


## Lo que acabas de hacer, por si completa un reto de la semana
func weekly(kind: String, name_: String, m: int, amount := 1.0) -> void:
	if _copy != null: return
	var l := Weekly.hit(kind, name_, m, player.spec, amount)
	if l.is_empty(): return
	message.emit(l[0][0], "record")
	for q in l + Career.check_achievements(): paid.emit(q[0], q[1])
	SaveGame.save_game()
	_prize_snd.play()


func _pay(what: String, n: int, xp := 0) -> void:
	if _copy != null: return
	Career.earn(n, what)
	if xp > 0:
		for q in Career.add_xp(xp): paid.emit(q[0], q[1])
	for q in Career.check_achievements(): paid.emit(q[0], q[1])
	SaveGame.save_game()
	paid.emit(what, n)
	_prize_snd.play()


func _discover(e: RoadNet.Edge, s: float) -> void:
	if e.lanes.is_empty(): return
	var b := _bins[e.i] + clampi(int(s / BIN), 0, int(ceilf(e.length / BIN)) - 1)
	if _road[b] == 1: return
	_road[b] = 1
	var st := state()
	var t := PackedStringArray()
	for q in _road: t.append("1" if q == 1 else "0")
	st.roads = "".join(t)
	while int(st.road_step) < ROADS.size() and road_share() >= float(ROADS[int(st.road_step)][0]) - 0.0001:
		var q: Array = ROADS[int(st.road_step)]
		st.road_step = int(st.road_step) + 1
		message.emit(Loc.f("Has recorrido el %d%% de las carreteras", roundi(float(q[0]) * 100.0)), "record")
		_pay(Loc.f("Explorador: %d%% de la comarca", roundi(float(q[0]) * 100.0)), int(q[1]), 120)


# --- Carteles ------------------------------------------------------------------------------------------------------------
func _make_board() -> void:
	var st := SurfaceTool.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.10, 1.5, 0.10)
	for x in [-1.25, 1.25]: st.append_from(b, 0, Transform3D(Basis(), Vector3(x, 0.4, 0)))
	var m := st.commit()
	m.surface_set_material(0, Track._std(Color(0.30, 0.31, 0.33), 0.5, 0.7))
	st = SurfaceTool.new()
	b = BoxMesh.new()
	b.size = Vector3(3.0, 1.5, 0.07)
	st.append_from(b, 0, Transform3D(Basis(), Vector3(0, 1.5, 0)))
	st.commit(m)
	m.surface_set_material(1, Track._std(Color(0.03, 0.035, 0.045), 0.5))
	st = SurfaceTool.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.9, 1.4)
	for y in [0.0, PI]: st.append_from(q, 0, Transform3D(Basis(Vector3.UP, y), Vector3(0, 1.5, 0) + Vector3(0, 0, 0.04).rotated(Vector3.UP, y)))
	st.commit(m)
	var f := Track._std(Color.WHITE, 0.5, 0.0, "board")
	f.emission_enabled = true
	f.emission_texture = f.albedo_texture
	f.emission_energy_multiplier = 0.35
	m.surface_set_material(2, f)
	_board_mesh = m


func _boards_near(p: Vector3) -> void:
	var l: Array = net.meta.boards
	var done: Array = state().boards
	for i in l.size():
		var b: Array = l[i]
		var at := Vector3(b[0], b[1], b[2])
		var d := at.distance_squared_to(p)
		if d < 160000.0 and not _boards.has(i) and not (i in done or float(i) in done):
			var mi := MeshInstance3D.new()
			mi.mesh = _board_mesh
			mi.position = at
			mi.rotation.y = float(b[3])
			add_child(mi)
			_boards[i] = mi
		elif d > 200000.0 and _boards.has(i):
			_boards[i].queue_free()
			_boards.erase(i)
		if d < 14.0 and _boards.has(i): _smash(i)


func _smash(i: int) -> void:
	var mi: MeshInstance3D = _boards[i]
	var xf := mi.global_transform
	_boards.erase(i)
	mi.queue_free()
	var v := player.linear_velocity
	for k in 6 if not Lite.on() else 3:
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 6.0
		var bm := BoxMesh.new()
		bm.size = Vector3(0.95, 0.70, 0.07)
		var m := MeshInstance3D.new()
		m.mesh = bm
		m.material_override = _board_mesh.surface_get_material(1 if k % 2 == 0 else 0)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = bm.size
		cs.shape = sh
		rb.add_child(m)
		rb.add_child(cs)
		add_child(rb)
		rb.global_transform = xf * Transform3D(Basis(), Vector3((k % 3 - 1) * 1.0, 1.15 + 0.7 * (k / 3), 0))
		rb.linear_velocity = v * randf_range(0.9, 1.25) + Vector3(randf_range(-3, 3), randf_range(2, 6), randf_range(-3, 3))
		rb.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		_bits.append([rb, 6.0])
	var st := state()
	st.boards.append(i)
	var left := boards_left()
	message.emit(Loc.f("Cartel roto · quedan %d", left) if left > 0 else "¡Todos los carteles rotos!", "record")
	var snd := AudioStreamPlayer3D.new()
	snd.stream = load("res://assets/audio/impact_hard.wav")
	snd.bus = "Efectos"
	snd.finished.connect(snd.queue_free)
	add_child(snd)
	snd.global_position = xf.origin
	snd.play()
	_pay(Loc.f("Cartel %d de %d", [st.boards.size(), net.meta.boards.size()]), BOARD_PRIZE, 20)
	if left == 0: _pay("Todos los carteles de la comarca", ALL_BOARDS, 300)


func _bits_life(dt: float) -> void:
	for i in range(_bits.size() - 1, -1, -1):
		_bits[i][1] -= dt
		if _bits[i][1] <= 0.0:
			_bits[i][0].queue_free()
			_bits.remove_at(i)


## Círculo luminoso en la salida de cada ruta (naranja) y de cada carrera (rojo)
static func ring_mesh(col: Color, r := 6.5, h := 2.6) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 40
	c.rings = 1
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(col, 0.85)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))      # brilla al ras del suelo y se deshace hacia arriba: tapar, no tapa nada
	g.set_color(1, Color(1, 1, 1, 0.9))
	g.add_point(0.55, Color(1, 1, 1, 0.07))
	g.add_point(0.86, Color(1, 1, 1, 0.24))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 0.5)
	gt.width = 4
	gt.height = 64
	m.albedo_texture = gt
	c.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _ring(at: Vector3, col: Color) -> MeshInstance3D:
	var mi := ring_mesh(col)
	mi.position = at + Vector3(0, 1.0, 0)
	mi.visible = false
	add_child(mi)
	return mi
