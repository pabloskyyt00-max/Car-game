class_name VinylHouse
extends RefCounted
## Diseños de la casa: listos para ponerlos tal cual o para usarlos de base en el editor

const W := Color(0.93, 0.93, 0.92)
const K := Color(0.05, 0.05, 0.06)
const R := Color(0.86, 0.10, 0.08)
const O := Color(1.0, 0.48, 0.06)
const Y := Color(1.0, 0.82, 0.16)
const B := Color(0.10, 0.30, 0.85)
const T := Color(0.06, 0.66, 0.66)
const P := Color(0.98, 0.55, 0.70)
const NAMES := ["Llamarada", "Tribal", "Manada", "Meta", "Velocidad", "Cerezos", "Calavera", "Grafiti", "Rally", "Costa", "Retro", "Bravo"]
static var _codes := {}


static func _l(s: int, z: int, x: float, y: float, w: float, c: Color, more := {}) -> Dictionary:
	var l := Vinyl.layer(s, z)
	l.merge({"x": x, "y": y, "w": w, "c": c}, true)
	l.merge(more, true)
	if not more.has("h"): l.h = l.w / Vinyl.aspect(l)
	return l


static func code(i: int) -> String:
	if not _codes.has(i): _codes[i] = Vinyl.encode(_layers(i))
	return _codes[i]


## x: de morro a cola; y: de arriba abajo. En «Arriba», el capó queda hacia x = 0,15 y el techo hacia 0,6.
static func _layers(i: int) -> Array:
	var L := Vinyl.LEFT
	var U := Vinyl.TOP
	var F := Vinyl.FRONT
	var S := Vinyl.REAR
	var two := {"sym": true}
	match i:
		0: return [
			_l(33, L, 0.30, 0.56, 0.62, R, {"sym": true, "h": 0.15}), _l(33, L, 0.25, 0.57, 0.50, O, {"sym": true, "h": 0.115}), _l(33, L, 0.20, 0.58, 0.38, Y, {"sym": true, "h": 0.075}),
			_l(33, U, 0.17, 0.5, 0.34, R, {"h": 0.30}), _l(33, U, 0.135, 0.5, 0.27, O, {"h": 0.22}), _l(33, U, 0.10, 0.5, 0.20, Y, {"h": 0.14}),
			_l(35, S, 0.5, 0.60, 0.42, R, {"h": 0.09})]
		1: return [
			_l(36, L, 0.50, 0.55, 0.62, K, {"sym": true, "h": 0.17}), _l(37, U, 0.17, 0.5, 0.20, K, {"r": -90.0}), _l(37, U, 0.80, 0.5, 0.16, K, {"r": 90.0}),
			_l(15, L, 0.50, 0.80, 0.52, K, {"sym": true, "h": 0.012, "flip": true})]
		2: return [
			_l(68, U, 0.17, 0.5, 0.19, K, {"r": 90.0, "o": 16, "oc": W}), _l(39, L, 0.52, 0.55, 0.20, K, {"sym": true}), _l(68, L, 0.80, 0.42, 0.09, K, two),
			_l(Vinyl.FADE, L, 0.86, 0.6, 0.30, K, {"sym": true, "h": 0.30, "flip": true, "a": 0.85}), _l(68, S, 0.5, 0.45, 0.07, K, {"o": 14, "oc": W})]
		3: return [
			_l(25, L, 0.74, 0.56, 0.52, K, {"sym": true, "h": 0.20, "flip": true}), _l(24, U, 0.55, 0.5, 0.20, K, {"r": 90.0, "h": 0.10}),
			_l(21, U, 0.17, 0.68, 0.32, K, {"sym": true, "h": 0.05}), _l(26, L, 0.30, 0.42, 0.07, K, two), _l(24, S, 0.5, 0.30, 0.40, K, {"h": 0.035})]
		4: return [
			_l(20, L, 0.58, 0.56, 0.80, B, {"sym": true, "h": 0.16}), _l(22, L, 0.46, 0.62, 0.86, T, {"sym": true, "h": 0.13}), _l(18, L, 0.22, 0.44, 0.08, W, {"sym": true, "flip": true}),
			_l(22, U, 0.5, 0.80, 1.02, B, {"sym": true, "h": 0.10}), _l(15, U, 0.5, 0.5, 1.0, T, {"h": 0.09, "flip": true}), _l(15, U, 0.5, 0.5, 1.0, W, {"h": 0.03, "flip": true})]
		5: return [
			_l(41, L, 0.52, 0.60, 0.74, P, {"sym": true, "h": 0.12, "a": 0.9}), _l(54, L, 0.30, 0.50, 0.11, W, {"sym": true, "r": 12.0}), _l(54, L, 0.46, 0.66, 0.07, W, {"sym": true, "r": -20.0}),
			_l(54, L, 0.60, 0.48, 0.09, P, {"sym": true, "r": 30.0, "o": 14, "oc": W}), _l(54, L, 0.80, 0.42, 0.13, W, {"sym": true, "r": 8.0}), _l(54, U, 0.15, 0.36, 0.15, P, {"o": 12, "oc": W, "r": 20.0}),
			_l(54, U, 0.22, 0.62, 0.09, W, {"r": -14.0}), _l(54, U, 0.10, 0.66, 0.06, P), _l(54, U, 0.62, 0.30, 0.12, W, {"r": 40.0}), _l(54, U, 0.52, 0.70, 0.08, P), _l(54, S, 0.22, 0.45, 0.08, P, {"o": 10, "oc": W})]
		6: return [
			_l(45, U, 0.17, 0.5, 0.36, K), _l(60, U, 0.17, 0.5, 0.15, W, {"r": 90.0, "o": 18, "oc": K}), _l(45, L, 0.80, 0.46, 0.26, K, two), _l(60, L, 0.80, 0.44, 0.075, W, {"sym": true, "o": 14, "oc": K}),
			_l(42, L, 0.42, 0.34, 0.50, K, {"sym": true, "h": 0.09}), _l(60, S, 0.5, 0.44, 0.06, W, {"o": 14, "oc": K})]
		7: return [
			_l(40, L, 0.40, 0.55, 0.26, T, two), _l(40, L, 0.66, 0.50, 0.20, P, {"sym": true, "r": 70.0}), _l(40, L, 0.52, 0.70, 0.15, Y, {"sym": true, "r": 160.0}),
			_l(Vinyl.TEXT, L, 0.53, 0.60, 0.40, K, {"sym": true, "t": "¡DALE GAS!", "f": 6, "r": -4.0, "o": 26, "oc": W}), _l(42, L, 0.52, 0.36, 0.60, K, {"sym": true, "h": 0.05}),
			_l(40, U, 0.17, 0.42, 0.24, P), _l(40, U, 0.14, 0.62, 0.16, T, {"r": 50.0}), _l(47, U, 0.20, 0.54, 0.12, Y, {"o": 12, "oc": K}), _l(40, U, 0.66, 0.6, 0.26, Y, {"r": 80.0})]
		8: return [
			_l(10, L, 0.70, 0.55, 0.34, B, {"sym": true, "h": 0.30, "flip": true}), _l(10, L, 0.50, 0.55, 0.10, Y, {"sym": true, "h": 0.30, "flip": true}), _l(10, L, 0.435, 0.55, 0.06, R, {"sym": true, "h": 0.30, "flip": true}),
			_l(Vinyl.TEXT, L, 0.71, 0.60, 0.22, W, {"sym": true, "t": "RALLY", "f": 1}), _l(0, U, 0.17, 0.5, 0.36, B, {"h": 0.16}), _l(0, U, 0.17, 0.30, 0.36, Y, {"sym": true, "h": 0.02}),
			_l(Vinyl.TEXT, U, 0.17, 0.5, 0.13, W, {"t": "RALLY", "f": 1, "r": 90.0}), _l(0, U, 0.72, 0.5, 0.10, B, {"h": 0.42})]
		9: return [
			_l(52, L, 0.74, 0.50, 0.26, O, {"sym": true, "h": 0.17}), _l(67, L, 0.42, 0.62, 0.26, T, two), _l(67, L, 0.62, 0.68, 0.18, W, two), _l(66, L, 0.88, 0.42, 0.075, K, two),
			_l(29, L, 0.50, 0.82, 0.90, T, {"sym": true, "h": 0.045}), _l(52, U, 0.16, 0.5, 0.26, O, {"r": 90.0, "h": 0.17}), _l(66, U, 0.19, 0.24, 0.09, K, {"r": 90.0})]
		10: return [
			_l(0, L, 0.5, 0.50, 1.02, R, {"sym": true, "h": 0.022}), _l(0, L, 0.5, 0.58, 1.02, O, {"sym": true, "h": 0.022}), _l(0, L, 0.5, 0.66, 1.02, Y, {"sym": true, "h": 0.022}),
			_l(0, U, 0.5, 0.40, 1.02, R, {"h": 0.036}), _l(0, U, 0.5, 0.5, 1.02, O, {"h": 0.036}), _l(0, U, 0.5, 0.60, 1.02, Y, {"h": 0.036}),
			_l(Vinyl.TEXT, L, 0.70, 0.80, 0.20, K, {"sym": true, "t": "1978", "f": 3})]
		11: return [
			_l(69, U, 0.17, 0.5, 0.20, K, {"r": 90.0}), _l(69, L, 0.50, 0.55, 0.15, K, {"sym": true, "o": 16, "oc": R}), _l(34, L, 0.80, 0.56, 0.30, R, {"sym": true, "h": 0.12}),
			_l(15, L, 0.40, 0.78, 0.70, K, {"sym": true, "h": 0.03, "flip": true}), _l(Vinyl.TEXT, S, 0.5, 0.40, 0.18, R, {"t": "BRAVO", "f": 2, "o": 14, "oc": K})]
	return []


## Un diseño cualquiera para los coches que han preparado otros
static func any(g: RandomNumberGenerator) -> String:
	return code(g.randi() % NAMES.size())
