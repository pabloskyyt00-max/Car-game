class_name DriftScore
extends RefCounted
## Cuentas de un derrape: puntos por metro nuevo según ángulo y velocidad, cadena con multiplicador y lo que mira el juez.
const MIN := 0.17                 ## a partir de este ángulo (10°) cuenta
const SPIN := 1.75                ## más de 100° ya es un trompo
const GRACE := 1.3                ## segundos sin derrapar antes de que se cierre la cadena
const TOP := 5.0
const STEP := 0.5
const CLIP := 400.0
const HOLD := 5.0                 ## metros mínimos a un lado para que el cambio cuente: un latigazo no vale
var total := 0.0
var chain := 0.0
var mult := 1.0
var idle := 0.0
var angle := 0.0                  ## el de ahora, con signo
var best := 0.0                   ## mejor cadena cerrada
var top := 1.0                    ## mayor multiplicador alcanzado
var links := 0                    ## cambios de lado
var clips := 0
var lost := 0.0                   ## puntos tirados
var _dir := 0
var _held := 0.0                  ## metros aguantados de este lado
var _m := 0.0                     ## metros de lado
var _a := 0.0
var _v := 0.0


## Un paso. fresh: metros nuevos de recorrido. Devuelve lo que ha pasado: "", "cambio", "cierra", "trompo"
func step(dt: float, fresh: float, v: float, beta: float, ok: bool) -> String:
	angle = beta if v > 4.0 else 0.0
	var a := absf(angle)
	if a >= SPIN and v > 5.0: return "trompo" if drop() else ""
	if ok and v > 6.0 and a > MIN:
		idle = 0.0
		fresh = maxf(fresh, 0.0)
		chain += fresh * sin(minf(a, 1.2)) * 22.0 * clampf(v / 16.0, 0.5, 1.8)
		_m += fresh
		_a += fresh * a
		_v += fresh * v
		var d := 1 if angle > 0.0 else -1
		if d == _dir: _held += fresh
		elif a > 0.25:
			var link := _dir != 0 and _held > HOLD
			_dir = d
			_held = 0.0
			if link:
				links += 1
				_up()
				return "cambio"
		return ""
	if chain <= 0.0: return ""
	idle += dt
	if idle < GRACE: return ""
	bank()
	return "cierra"


func _up() -> void:
	mult = minf(TOP, mult + STEP)
	top = maxf(top, mult)


## Zona de paso pisada de lado
func clip() -> void:
	clips += 1
	chain += CLIP
	idle = 0.0
	_up()


func bank() -> float:
	var n := worth()
	total += n
	best = maxf(best, n)
	_reset()
	return n


func worth() -> float: return chain * mult


## Salirse: se cobra la mitad de la cadena y sin multiplicador. Devuelve lo cobrado (0 si no había cadena)
func spoil() -> float:
	var n := chain * 0.5
	if n <= 0.0: return 0.0
	lost += worth() - n
	total += n
	_reset()
	return n


## Se pierde la cadena abierta. Falso si no había nada que perder.
func drop() -> bool:
	var had := chain > 0.0
	lost += worth()
	_reset()
	return had


func _reset() -> void:
	chain = 0.0
	mult = 1.0
	idle = 0.0
	_held = 0.0
	_dir = 0


func now() -> float: return total + worth()


func mean_angle() -> float: return _a / maxf(_m, 1.0)


func mean_speed() -> float: return _v / maxf(_m, 1.0)


## Notas del juez, de 0 a 10: ángulo, línea y continuidad. turns: metros de curva que había; marks: zonas pintadas
func notes(turns: float, marks: int) -> Array:
	return [snappedf(clampf(mean_angle() / 0.70, 0.0, 1.0) * 10.0, 0.1), snappedf(float(clips) / maxf(marks, 1.0) * 10.0, 0.1), snappedf(clampf(_m / maxf(turns, 1.0), 0.0, 1.0) * 10.0, 0.1)]
