class_name Drag
extends RefCounted
## Carreras de aceleración: tiempo estimado de cada coche, categorías por tiempo, torneos, marcas y dinero.
const MARKS := [18.29, 100.58, 201.17, 304.8, 402.34, 804.67]      ## dónde se mide el tiempo: 60 pies, 330 pies, octavo, 1.000 pies, cuarto y media milla
const NAMES := ["18 m", "100 m", "201 m", "305 m", "402 m", "805 m"]
const ROLL := 0.30                ## lo que se puede rodar con el haz de salida aún tapado
const LENGTHS := [2, 4, 5]        ## distancias que se corren: 201, 402 y 805 m


## Tiempos calculados de una pasada: {"t": [segundos en cada marca], "v": [km/h en cada marca]}. temp: agarre según la temperatura de las ruedas
static func strip(sp: VehicleSpec, nitro := false, temp := 1.0) -> Dictionary:
	var g := 9.81
	var wb := sp.rear_z - sp.front_z
	var n := sp.ratios.size()
	var gear := 0
	var hold := sp.redline * 0.62
	var up := sp.mass * g * wb * sp.weight_front / sp.cg_height * (0.91 - maxf(0.0, sp.travel - 0.115) * 1.3) if sp.bike else INF      # con más empuje, una moto se pone de manos; las de suspensión larga, antes
	var best := sp.peak_power().y
	var v := 0.0
	var x := 0.0
	var t := 0.0
	var acc := 0.0
	var cut := 0.0
	var since := 9.0
	var boost := smoothstep(sp.idle_rpm * 1.3, sp.idle_rpm * 1.3 + 1900.0, hold)
	var left := 1.0
	var om := hold
	var slip := true
	var strain := 0.0
	var press := sp.map_load * (1.0 + sp.nos_cv / maxf(20.0, sp.peak_power().x)) / sp.forge - 1.0
	var tk := maxf(minf(1.0, sp.turbo_share * 1.7), sp.rev_launch)
	var lr := sp.launch_rpm if sp.bike else 0.5
	var out := {"t": [], "v": []}
	var dt := 0.01
	while t < 60.0:
		var k := sp.ratios[gear] * sp.final_drive
		if sp.cvt > 1.0: k *= clampf(best * 0.98 / maxf(v / sp.wheel_radius * k * 60.0 / TAU, 1.0), 1.0, sp.cvt)
		var road := v / sp.wheel_radius * k * 60.0 / TAU
		if gear < n - 1 and road > sp.redline * 0.985 and since > 0.35:
			gear += 1
			cut = sp.shift_time
			since = 0.0
			k = sp.ratios[gear] * sp.final_drive
			road = v / sp.wheel_radius * k * 60.0 / TAU
		if slip:      # el embrague patina hasta que las ruedas alcanzan al motor
			if road > sp.idle_rpm * 1.15 and om < road * 1.12: slip = false
		if not slip: om = road
		var lag := sp.turbo_lag * lerpf(1.6, 0.7, clampf(om / sp.redline, 0.0, 1.0))
		if sp.turbo_share > 0.0:
			var gas := 0.0 if cut > 0.0 else smoothstep(sp.idle_rpm * 1.3, sp.idle_rpm * 1.3 + 1900.0, om)
			boost = boost + (gas - boost) * (1.0 - exp(-dt / maxf(0.01, lag))) if gas > boost else move_toward(boost, gas, dt * 1.2)
		var te := 0.0
		if cut <= 0.0 and om < sp.limiter:
			te = sp.torque_at(om) * (1.0 - sp.turbo_share * (1.0 - boost))
			if nitro and sp.nos_cv > 0.0 and left > 0.0 and not slip and strain < 0.85:
				te += sp.nos_cv * 735.5 * lerpf(0.35, 1.0, smoothstep(0.0, 0.12, left)) / maxf(om, sp.redline * 0.45) * 60.0 / TAU
				left -= dt / sp.nos_secs
				strain += maxf(0.0, press) * 2.2 * om / sp.redline * dt
		var q := 0.6125 * v * v
		var front := sp.weight_front * sp.mass * g - sp.mass * acc * sp.cg_height / wb
		var rear := (1.0 - sp.weight_front) * sp.mass * g + sp.mass * acc * sp.cg_height / wb
		var half := sp.mass * g * 0.5
		var gf := maxf(0.0, front + q * sp.cla_front)
		var gr := maxf(0.0, rear + q * sp.cla_rear)
		gf *= sp.grip_front * clampf(1.0 - sp.load_sens * (gf / half - 1.0), 0.55, 1.12)
		gr *= sp.grip_rear * clampf(1.0 - sp.load_sens * (gr / half - 1.0), 0.55, 1.12)
		var on := gf if sp.drivetrain == "FWD" else gr
		if sp.drivetrain == "AWD":
			var s := clampf(sp.awd_front_split, 0.05, 0.95)
			on = minf(gf / s, gr / (1.0 - s))
		var most := on * sp.mu_long * temp * (0.90 if sp.drivetrain == "AWD" else 1.05)
		var f := te * k * sp.efficiency / sp.wheel_radius
		if slip:      # el embrague patina: pasa lo que agarran las ruedas mientras el motor no se venga abajo, y el volante devuelve lo que llevaba
			var room := clampf((om - lerpf(sp.idle_rpm * 0.9, sp.redline * lr * 0.62, tk)) / lerpf(sp.idle_rpm * 0.35, sp.redline * lr * 0.35, tk), 0.0, 1.0)
			var tc := minf(most * sp.wheel_radius / k, sp.clutch_torque) * room
			om = clampf(om + (te - tc) / sp.engine_inertia * dt * 60.0 / TAU, sp.idle_rpm * 0.6, sp.redline * (maxf(0.64, lr + 0.02) if sp.bike else 0.64))
			f = tc * k / sp.wheel_radius
		f = minf(f, minf(most, up + q * sp.cda))
		var m := sp.mass + (4.0 * sp.wheel_inertia + (0.0 if slip or cut > 0.0 else sp.engine_inertia * k * k)) / (sp.wheel_radius * sp.wheel_radius)
		acc = lerpf(acc, (f - q * sp.cda - sp.mass * g * 0.013) / m, 0.35 if x < 8.0 else 1.0)
		cut -= dt
		since += dt
		var v0 := v
		v = maxf(0.0, v + acc * dt)
		x += (v0 + v) * 0.5 * dt
		if x > ROLL: t += dt
		while out.t.size() < MARKS.size() and x - ROLL >= float(MARKS[out.t.size()]):
			out.t.append(t - (x - ROLL - float(MARKS[out.t.size()])) / maxf(v, 0.1))
			out.v.append(v * 3.6)
		if out.t.size() == MARKS.size(): break
	while out.t.size() < MARKS.size():
		out.t.append(99.0)
		out.v.append(v * 3.6)
	return out


# --- Categorías ------------------------------------------------------------------------------------------------------------------
## nombre, tiempo que no se puede bajar (0: sin límite), inscripción, premio al ganador
const CLASSES := [["Clase 18", 18.0, 150, 1400], ["Clase 16", 16.0, 250, 2000], ["Clase 15", 15.0, 400, 2800], ["Clase 14", 14.0, 600, 4000], ["Clase 13", 13.0, 900, 6000], ["Clase 12", 12.0, 1500, 9500],
	["Clase 11", 11.0, 2500, 16000], ["Clase 10", 10.0, 4500, 28000], ["Abierta", 0.0, 8000, 50000]]
const ROUNDS := ["Cuartos", "Semifinal", "Final"]
const SHARE := [0.0, 0.12, 0.35]      ## parte del premio que se lleva quien cae en cada ronda (cuartos, semifinal, final)
const REFILL := 380                   ## botella de nitro llena
## Preparación de los rivales, de menos a más
const BUILD := [{}, {"c": "Semislick"}, {"c": "Drag"}, {"c": "Drag", "up": {"engine": 1, "gear": 1}}, {"c": "Drag", "up": {"engine": 2, "turbo": 1, "gear": 2}}, {"c": "Drag", "up": {"engine": 3, "turbo": 2, "gear": 3, "weight": 1}},
	{"c": "Drag", "up": {"engine": 3, "turbo": 2, "gear": 3, "weight": 2, "forged": 2, "nitro": 2}}, {"c": "Drag", "up": {"engine": 3, "turbo": 2, "gear": 3, "weight": 3, "forged": 3, "nitro": 3}}]


static func data() -> Dictionary:
	if not SaveGame.data.get("drag") is Dictionary: SaveGame.data.drag = {}
	var d: Dictionary = SaveGame.data.drag
	for q in [["best", {}], ["wins", {}], ["runs", 0], ["cup", {}]]: if not d.has(q[0]): d[q[0]] = q[1]
	return d


## Mejor tiempo de un coche en una distancia (índice de MARKS): [segundos, km/h] o vacío
static func best_of(c: Dictionary, k: int) -> Array:
	return c.get("drag", {}).get(str(k), [])


## Lo que haría este coche según el cálculo, con el nitro que le quede
static func guess(c: Dictionary, k := 4) -> float:
	return strip(Career.spec_of(c), float(c.get("nos", 1.0)) > 0.3).t[k]


## La categoría más rápida en la que este tiempo no se pasa de rápido
static func class_for(t: float) -> int:
	for i in range(CLASSES.size() - 2, -1, -1): if t >= float(CLASSES[i][1]) and (i == 0 or t < float(CLASSES[i - 1][1])): return i
	return 0 if t > float(CLASSES[0][1]) else CLASSES.size() - 1


## Apunta una pasada: guarda las marcas del coche y las tuyas. Devuelve las distancias mejoradas
static func note_run(uid: int, slip: Dictionary, to: int) -> Array:
	var c := Career.car(uid)
	var d := data()
	d.runs = int(d.runs) + 1
	var out := []
	if c.is_empty() or slip.t.size() <= to: return out
	if not c.has("drag"): c.drag = {}
	for k in LENGTHS:
		if k > to: continue
		var t := snappedf(float(slip.t[k]), 0.001)
		var v := snappedf(float(slip.v[k]), 0.1)
		if not c.drag.has(str(k)) or t < float(c.drag[str(k)][0]):
			c.drag[str(k)] = [t, v]
			out.append(k)
		if not d.best.has(str(k)) or t < float(d.best[str(k)][0]): d.best[str(k)] = [t, v, c.id]
	return out


# --- Rivales ----------------------------------------------------------------------------------------------------------------------
static var _et := {}      ## tiempo de serie de cada modelo


static func stock(id: String) -> float:
	VehicleSpec.lock.lock()
	var t := float(_et.get(id, 0.0))
	VehicleSpec.lock.unlock()
	if t > 0.0: return t
	t = strip(VehicleSpec.load_id(id)).t[4]
	VehicleSpec.lock.lock()
	_et[id] = t
	VehicleSpec.lock.unlock()
	return t


static func _tune(b: Dictionary, id: String) -> Dictionary:
	var t := {"compound": b.get("c", VehicleSpec.peek(id).stock_compound)}
	if b.has("up"):
		var can := VehicleSpec.peek(id).upgrades().map(func(u: Array) -> String: return u[0])
		t.up = {}
		for k in b.up: if k in can: t.up[k] = b.up[k]
	return t


## Un coche del catálogo preparado para tardar «want» segundos en el cuarto de milla: {id, tune, t}
static func rival(want: float, rng: RandomNumberGenerator, not_: Array = []) -> Dictionary:
	var ids := Array(VehicleSpec.list_ids())
	var near := {}
	for _i in 24:
		var id: String = ids[rng.randi() % ids.size()]
		if id in not_ or VehicleSpec.peek(id).category in ["Servicio público", "Camión de raid", "Monoplaza", "Monoplaza clásico"]: continue
		var s := stock(id)
		if s < want * 0.93 or s > want * 1.42: continue
		for b in BUILD:
			var t := _tune(b, id)
			var nos: bool = t.get("up", {}).has("nitro")
			var got: float = strip(Perf.tuned(id, t), nos).t[4]
			if got > want: continue
			var lo := 0.35      # le sobra: se le quita fuerza hasta clavarlo
			var hi := 1.0
			for _k in 7:
				t.bop = {"power": (lo + hi) * 0.5}
				got = strip(Perf.tuned(id, t), nos).t[4]
				if got > want: lo = t.bop.power
				else: hi = t.bop.power
			var r := {"id": id, "tune": t, "t": snappedf(got, 0.001)}
			if absf(got - want) < 0.03: return r
			if near.is_empty() or absf(got - want) < absf(float(near.t) - want): near = r
			break
	if near.is_empty():      # nadie llega a tanto: el más rápido que haya, a tope
		var id: String = ["tarvos_vento", "brennard_gyr", "kessin_e1", "edelhorn_lawine"][rng.randi() % 4]
		var t := _tune(BUILD[-1], id)
		near = {"id": id, "tune": t, "t": snappedf(strip(Perf.tuned(id, t), true).t[4], 0.001)}
	return near


# --- Torneo ------------------------------------------------------------------------------------------------------------------------
static func cannot_enter(k: int, uid: int, trial: bool) -> String:
	if trial or Career.car(uid).is_empty(): return "Hace falta un coche tuyo"
	if Career.money() < int(CLASSES[k][2]): return Loc.f("Te faltan %s", Career.fmt(int(CLASSES[k][2]) - Career.money()))
	return ""


## Sorteo de los siete rivales: es largo, así que va por pasos. draw(k, uid) lo empieza y draw_next saca uno cada vez
static func draw(k: int, uid: int, seed_ := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ if seed_ != 0 else randi()
	var base := float(CLASSES[k][1])
	if base == 0.0: base = maxf(8.6, guess(Career.car(uid)))
	var names := RaceSession.NAMES.duplicate()
	GridBuilder._shuffle(names, rng)
	return {"k": k, "uid": uid, "rng": rng, "base": base, "names": names, "used": [Career.car(uid).id], "field": [{"you": true}]}


## Verdadero cuando ya están todos
static func draw_next(d: Dictionary) -> bool:
	var i: int = d.field.size()
	if i > 7: return true
	var rng: RandomNumberGenerator = d.rng
	# los tuyos por el camino son cada vez más finos: 1 en cuartos, 2-3 en semifinal, 4-7 en la final
	var hard := 0 if i == 1 else (1 if i < 4 else 2)
	var gap: Vector2 = [Vector2(0.28, 0.50), Vector2(0.16, 0.36), Vector2(0.05, 0.24)][hard] if float(CLASSES[int(d.k)][1]) > 0.0 else [Vector2(0.10, 0.35), Vector2(-0.02, 0.18), Vector2(-0.14, 0.06)][hard]
	var r := rival(float(d.base) + rng.randf_range(gap.x, gap.y), rng, d.used)
	d.used.append(r.id)
	r.merge({"name": d.names[i], "skill": rng.randf_range(0.45, 0.70) + 0.13 * hard, "seed": rng.randi() % 100000})
	d.field.append(r)
	return i == 7


## Ocho coches, tres rondas. El cuadro se guarda con la partida: se puede dejar a medias.
static func enter(k: int, uid: int, seed_ := 0, drawn := {}) -> bool:
	if not cup().is_empty() or cannot_enter(k, uid, false) != "": return false
	var d := drawn if not drawn.is_empty() else draw(k, uid, seed_)
	while not draw_next(d): pass
	if not Career.spend_extra(int(CLASSES[k][2]), Loc.f("Inscripción: %s de aceleración", CLASSES[k][0])): return false
	data().cup = {"k": k, "uid": uid, "field": d.field, "round": 0, "alive": [0, 1, 2, 3, 4, 5, 6, 7], "log": [], "seed": d.rng.randi() % 1000000}
	SaveGame.save_game()
	return true


static func cup() -> Dictionary: return data().cup


## Quién te toca en esta ronda
static func foe() -> Dictionary:
	var q := cup()
	if q.is_empty(): return {}
	return q.field[int(q.alive[1])]


## Apunta tu carrera y resuelve las demás de la ronda. Devuelve {done, won, prize, place, notes}
static func cup_result(won: bool) -> Dictionary:
	var q := cup()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(q.seed) + int(q.round) * 977
	var next := [0 if won else int(q.alive[1])]
	var log_ := [[0, int(q.alive[1]), next[0]]]
	for i in range(2, q.alive.size(), 2):
		var a := int(q.alive[i])
		var b := int(q.alive[i + 1])
		var ta: float = float(q.field[a].t) + rng.randfn(0.0, 0.05) + react(float(q.field[a].skill), rng)
		var tb: float = float(q.field[b].t) + rng.randfn(0.0, 0.05) + react(float(q.field[b].skill), rng)
		next.append(a if ta < tb else b)
		log_.append([a, b, next[-1]])
	q.log.append(log_)
	var out := {"done": not won or int(q.round) == 2, "won": won and int(q.round) == 2, "prize": 0, "round": int(q.round), "notes": [], "k": int(q.k)}
	if out.done:
		var purse := int(CLASSES[int(q.k)][3])
		out.prize = purse if out.won else int(roundf(purse * float(SHARE[int(q.round)]) / 10.0) * 10.0)
		if out.prize > 0: Career.earn(int(out.prize), Loc.f("%s de aceleración · %s", [CLASSES[int(q.k)][0], "ganador" if out.won else Loc.low(ROUNDS[int(q.round)])]))
		if out.won:
			var w: Dictionary = data().wins
			var key := str(int(q.k))
			if not w.has(key):      # la primera vez en cada categoría, el doble
				Career.earn(purse, Loc.f("Primera victoria: %s", CLASSES[int(q.k)][0]))
				out.notes.append([Loc.f("Primera victoria en %s", CLASSES[int(q.k)][0]), purse])
			w[key] = int(w.get(key, 0)) + 1
		out.notes += Career.add_xp(60 + 50 * int(q.round) + (120 if out.won else 0))
		data().cup = {}
	else:
		q.alive = next
		q.round = int(q.round) + 1
	out.notes += Career.check_achievements()
	SaveGame.save_game()
	return out


static func leave_cup() -> void:
	data().cup = {}
	SaveGame.save_game()


## Segundos que tarda alguien en soltar el freno al ver el verde
static func react(skill: float, rng: RandomNumberGenerator) -> float:
	return maxf(0.02, rng.randfn(lerpf(0.34, 0.07, clampf(skill, 0.0, 1.0)), 0.035))


## Quién gana: [0 tú, 1 el otro], y por qué
static func verdict(me: Dictionary, him: Dictionary, index: float, to: int) -> Array:
	if him.is_empty(): return [0, ""]
	var fa: bool = me.foul
	var fb: bool = him.foul
	if fa != fb: return [1 if fa else 0, Loc.f("Salida en rojo%s", ("" if fa else " de tu rival"))]
	if fa and fb: return [0 if float(me.rt) > float(him.rt) else 1, "Los dos en rojo: pierde quien salió antes"]
	var da: bool = me.t.size() > to
	var db: bool = him.t.size() > to
	if da != db: return [0 if da else 1, "Tu rival no llega" if da else "No has llegado"]
	if not da: return [1, "No llega nadie"]
	if index > 0.0:
		var ba := index - float(me.t[to])
		var bb := index - float(him.t[to])
		if ba > 0.0 and bb > 0.0: return [0 if ba < bb else 1, Loc.f("Los dos bajáis de %.2f: gana quien menos se pasa", index)]
		if ba > 0.0: return [1, Loc.f("Has bajado de %.2f: demasiado rápido para la categoría", index)]
		if bb > 0.0: return [0, Loc.f("Tu rival baja de %.2f: demasiado rápido para la categoría", index)]
	var ma := float(me.rt) + float(me.t[to])
	var mb := float(him.rt) + float(him.t[to])
	return [0 if ma <= mb else 1, Loc.f("Por %.3f s", absf(ma - mb))]


# --- Nitro y centralita -------------------------------------------------------------------------------------------------------------
static func refill_cost(c: Dictionary) -> int:
	if Career.upgrade_level(c, "nitro") == 0: return 0
	return int(ceilf(REFILL * Career.upgrade_level(c, "nitro") * (1.0 - float(c.get("nos", 1.0))) / 10.0) * 10.0)


static func refill(uid: int) -> bool:
	var c := Career.car(uid)
	var n := refill_cost(c) if not c.is_empty() else 0
	if n <= 0 or not Career.spend_extra(n, "Botella de nitro"): return false
	c.nos = 1.0
	SaveGame.save_game()
	return true


static func set_map(uid: int, k: String, v: int) -> bool:
	var c := Career.car(uid)
	if c.is_empty() or Career.upgrade_level(c, "ecu") == 0: return false
	if not c.has("map"): c.map = {}
	if v <= 0: c.map.erase(k)
	else: c.map[k] = mini(v, 4)
	return true


## Lo cerca que trabaja el motor de su límite: 1 es el límite. nitro: con la botella abierta
static func stress(sp: VehicleSpec, nitro := false) -> float:
	return sp.map_load * (1.0 + (sp.nos_cv / maxf(20.0, sp.peak_power().x) if nitro else 0.0)) / sp.forge


## Segundos a fondo que aguanta apretado así antes de romperse (0: los que haga falta)
static func lasts(sp: VehicleSpec, nitro := false) -> float:
	var over := stress(sp, nitro) - 1.0
	return 0.0 if over <= 0.0 else 1.0 / (over * 2.2 * 0.9)


# --- El sitio ------------------------------------------------------------------------------------------------------------------------
## Dónde se para el coche para entrar en la pista, unos metros antes de la zona de quemar ruedas
static func spot() -> Transform3D:
	if _spot == Transform3D():
		var d := StreetData.load_race("cuarto")
		_spot = d.frame(d.start_s - 62.0, 0.0, 0.1)
	return _spot
static var _spot := Transform3D()


## Ficha del sitio para el mapa y los círculos del mundo abierto
static func place() -> Dictionary:
	var p := spot().origin
	return {"kind": "drag", "name": "Pista de aceleración", "id": "drag", "pos": p}
