class_name RaceRules
extends RefCounted
## Reglas de las carreras por equipos, del rey de la pista y contra el reloj. La sesión le avisa de lo que pasa; aquí se llevan las cuentas.
## Valen igual para todos los pilotos, también para el jugador.
const TEAMS := ["Naranjas", "Azules"]
const TEAM_COL := [Color(1.0, 0.45, 0.08), Color(0.25, 0.62, 1.0)]
const FADE_AFTER := 4.0      ## segundos seguidos en cabeza antes de que el motor empiece a aflojar
const FADE := 0.10           ## lo que llega a perder
const FIRST := 12.0          ## segundos de más para la arrancada, con toda la parrilla junta
const PACE := [1.13, 1.10, 1.08, 1.07]       ## lo que tardan de verdad los rivales de cada nivel respecto a la vuelta ideal, medido en carrera
const SWING := 0.22          ## lo que se da de más al empezar y de menos al acabar
const CUT := 3.0             ## lo que cuesta cada atajo

var s: RaceSession
# por equipos
var team := {}               ## coche -> 0 (el mío) o 1
# rey de la pista
var lead := {}               ## coche -> segundos que ha ido en cabeza
var king: Car
var _streak := 0.0
var _tired := {}             ## coche -> 0..1
# contra el reloj
var bank := {}               ## coche -> segundos que le quedan
var ref: Array = []          ## segundos de cada sector apurando
var done := {}               ## coche -> sectores completados
var span := 9                ## sectores que se espera que duren los rivales
var plus := 0.0              ## último premio del jugador y cuándo se lo han dado
var plus_at := -99.0


static func make(ses: RaceSession) -> RaceRules:
	var r := RaceRules.new()
	r.s = ses
	return r


func begin() -> void:
	match s.rule:
		Cups.TEAM:
			var k := 0
			var l := s.cars.filter(func(c: Car) -> bool: return c != s.player)
			l.sort_custom(func(a: Car, b: Car) -> bool: return int(a.get_meta("who", 0)) < int(b.get_meta("who", 0)))
			team[s.player] = 0
			for c: Car in l:
				k += 1
				team[c] = k % 2
		Cups.LEAD:
			for c: Car in s.cars:
				lead[c] = 0.0
				_tired[c] = 0.0
		Cups.CLOCK:
			span = maxi(3, s.laps * 3)
			s.laps = 999
			ref = sector_times(s.track.data, s.player.spec, 1.0 if s.wet_session else 0.0)
			for c: Car in s.cars:
				done[c] = 0
				bank[c] = FIRST + prize(c, 0)
				(s.timers[c] as LapTimer).sector_completed.connect(_sector.bind(c))


## Cada paso de la carrera, ya con todos clasificados
func step(dt: float) -> void:
	match s.rule:
		Cups.LEAD: _step_lead(dt)
		Cups.CLOCK: _step_clock(dt)


# --- Equipos -------------------------------------------------------------------------------------------------------------
## Puntos según un orden de llegada: con ocho coches, 8 al primero y 1 al último. Quien no termina no suma.
func points(l: Array) -> Array:
	var out := [0, 0]
	for i in l.size(): out[int(team[l[i]])] += s.cars.size() - i
	return out


## Equipo que va ganando; en caso de empate manda quien tiene al primero
func winner(l: Array) -> int:
	var p := points(l)
	if p[0] == p[1]: return int(team[l[0]]) if not l.is_empty() else 1
	return 0 if p[0] > p[1] else 1


# --- Rey de la pista -----------------------------------------------------------------------------------------------------
func _step_lead(dt: float) -> void:
	if s._over_t >= 0.0: return      # al caer la bandera se paran los relojes
	var c: Car = s.order[0]
	if s.timers[c].progress < 5.0: return
	if c != king:
		king = c
		_streak = 0.0
		if c == s.player: s.message.emit("¡VAS EN CABEZA!", "go")
	_streak += dt
	lead[c] += dt
	for q: Car in _tired:
		_tired[q] = clampf(float(_tired[q]) + (dt / 10.0 if q == c and _streak > FADE_AFTER else 0.0 if q == c else -dt / 3.0), 0.0, 1.0)
		q.rule_power = 1.0 - FADE * float(_tired[q])


func best_rival() -> Car:
	var out: Car = null
	for c: Car in lead: if c != s.player and (out == null or float(lead[c]) > float(lead[out])): out = c
	return out


# --- Contra el reloj -----------------------------------------------------------------------------------------------------
## Segundos ideales de cada sector para ese coche
static func sector_times(td: TrackData, sp: VehicleSpec, wet := 0.0) -> Array:
	var prof := td.speed_profile(sp)
	var out := [0.0, 0.0, 0.0]
	var a := td.from_start(td.sectors[1])
	var b := td.from_start(td.sectors[2])
	var sum := 0.0
	for i in td.n:
		var d := td.from_start(i * td.step)
		var t: float = td._geo[0][i] / prof[i]
		out[0 if d < a else 1 if d < b else 2] += t
		sum += t
	var k := Perf.lap(sp, td, wet) / sum
	return out.map(func(x: float) -> float: return x * k)


## Lo que se da por cada sector encoge poco a poco: se empieza guardando tiempo, se acaba gastándolo y a los «span» sectores queda a cero
func margin(n: int) -> float:
	return float(PACE[s.difficulty_]) + SWING * (1.0 - 2.0 * n / (span - 1.0))


## Segundos que se dan para recorrer el sector idx
func prize(c: Car, idx: int) -> float:
	return float(ref[idx]) * maxf(0.3, margin(int(done[c])))


## Lo que se ganará al acabar el sector en el que va: el tiempo del siguiente
func next_prize(c: Car) -> float:
	var i: int = clampi(s.timers[c].sector, 0, 2) if s.timers[c].lap > 0 else 0
	return float(ref[(i + 1) % 3]) * maxf(0.3, margin(int(done[c]) + 1))


func _sector(idx: int, _t: float, c: Car) -> void:
	if s.gone.has(c) or s.state != RaceSession.State.RUNNING: return
	done[c] += 1
	var x := prize(c, (idx + 1) % 3)
	bank[c] += x
	if c == s.player:
		plus = x
		plus_at = s.clock


func cut() -> void:
	bank[s.player] = float(bank[s.player]) - CUT


func _step_clock(dt: float) -> void:
	if s._over_t >= 0.0: return
	var out: Array = []
	for c: Car in bank:
		if s.gone.has(c): continue
		bank[c] = float(bank[c]) - dt
		if float(bank[c]) <= 0.0: out.append(c)
	out.sort_custom(func(a: Car, b: Car) -> bool: return s.timers[a].progress < s.timers[b].progress)
	for c: Car in out:
		var left := s.cars.size() - s.gone.size()
		if left < 2: break
		bank[c] = 0.0
		s.drop_out(c)
		if c == s.player: s.message.emit(Loc.f("SIN TIEMPO · posición %d", left), "warn")
		elif left > 2: s.message.emit(Loc.f("%s, sin tiempo", c.driver_name), "info")
		else:
			s.message.emit("¡Eres el último en pie!", "go")
			s._over_t = 0.0
			s._over_end = 2.5
