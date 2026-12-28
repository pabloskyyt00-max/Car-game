class_name Crash
extends RefCounted
## Los golpes de un coche, como datos. De la lista sale todo lo que se ve: qué chapa está hundida, qué cristal y qué faro se han roto y qué
## piezas cuelgan o se han caído. Se guarda con el coche, viaja por la red y se rehace igual en la repetición.
## Cada golpe: [x, y, z, hacia dentro x, y, z, hondura, radio, anchura, fuerza (cambio de velocidad en m/s), arañazo]
const N := 11
const MOST := 20
## Lo que aguanta cada pieza: con cuánta fuerza acumulada se suelta y con cuánta se cae
const FRONT := [5.0, 10.0]
const REAR := [5.5, 11.0]
const HOOD := [9.0, 17.0]
const WING := [6.0, 11.0]
const MIRROR := 3.2


## Golpe nuevo a partir de lo que ha medido la física
static func make(at: Vector3, push: Vector3, wide: float, dv: float, rub: float, k := 1.0) -> Array:
	var side := absf(push.x) > absf(push.z)
	var f := 0.5 if side else 1.0
	if absf(push.y) > 0.75: f = 0.55
	var deep := 0.30 * (1.0 - exp(-maxf(0.0, dv - 0.5) / 7.0)) * f * k
	var scuff := clampf(0.06 + rub * 0.042 + maxf(0.0, dv - 1.5) * 0.045, 0.0, 1.0)
	return _round([at.x, at.y, at.z, push.x, push.y, push.z, deep, 0.24 + deep * 1.7, clampf(wide, 0.0, 0.9), dv, scuff])


static func _round(h: Array) -> Array: return h.map(func(x: float) -> float: return snappedf(x, 0.001))


static func at(h: Array) -> Vector3: return Vector3(h[0], h[1], h[2])
static func push(h: Array) -> Vector3: return Vector3(h[3], h[4], h[5])


## Añade un golpe a la lista. Dos en el mismo sitio son uno más hondo, para que no crezca sin fin.
static func add(list: Array, h: Array) -> void:
	var best := -1
	var bd := INF
	for i in list.size():
		var q: Array = list[i]
		var d := at(q).distance_to(at(h)) + (1.0 - push(q).dot(push(h))) * 0.5
		if d < bd:
			bd = d
			best = i
	if best >= 0 and (bd < 0.28 or list.size() >= MOST):
		var o: Array = list[best]
		var top := 0.17 if absf(float(o[3])) > absf(float(o[5])) else 0.34
		var w := float(h[6]) / maxf(0.001, float(o[6]) + float(h[6]))
		for i in 3: o[i] = lerpf(o[i], h[i], w)
		o[6] = minf(top, sqrt(float(o[6]) * float(o[6]) + float(h[6]) * float(h[6])))
		o[7] = maxf(maxf(o[7], h[7]), 0.24 + float(o[6]) * 1.7)
		o[8] = maxf(o[8], h[8])
		o[9] = float(o[9]) + float(h[9])
		o[10] = maxf(o[10], h[10])
		list[best] = _round(o)
		return
	list.append(h)


## Una lista que viene de fuera (partida guardada, otro ordenador): solo golpes con sentido
static func checked(v: Variant) -> Array:
	var r := []
	if not v is Array: return r
	for h in (v as Array).slice(0, MOST):
		if not h is Array or h.size() != N: continue
		if not h.all(func(x: Variant) -> bool: return (x is float or x is int) and is_finite(x)): continue
		var p := push(h)
		if p.length() < 0.5 or absf(h[0]) > 2.0 or absf(h[2]) > 4.5 or h[1] < -0.3 or h[1] > 3.5: continue
		p = p.normalized()
		r.append(_round([h[0], h[1], h[2], p.x, p.y, p.z, clampf(h[6], 0.0, 0.34), clampf(h[7], 0.1, 1.0), clampf(h[8], 0.0, 0.9), clampf(h[9], 0.0, 200.0), clampf(h[10], 0.0, 1.0)]))
	return r


## Qué está roto. Piezas: 0 entera, 1 suelta, 2 caída. Lunas: 0 entera, 1 rajada, 2 rota, y dónde recibió el golpe.
static func state(list: Array, id: String) -> Dictionary:
	var pan := ZoneMap.panels(id)
	var o := {"front": 0, "rear": 0, "hood": 0, "wing": 0, "mirror": [0, 0], "pane": [0, 0, 0, 0], "pane_at": [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO], "lamp": [0, 0, 0, 0], "turn": [0.0, 0.0]}
	if list.is_empty() or pan.is_empty(): return o
	var f := 0.0
	var r := 0.0
	var top := 0.0
	var fx := 0.0
	var rx := 0.0
	var pane := [0.0, 0.0, 0.0, 0.0]
	var peak := [0.0, 0.0, 0.0, 0.0]
	var lamp := [0.0, 0.0, 0.0, 0.0]
	var mir := [0.0, 0.0]
	var W := float(pan.W)
	for h: Array in list:
		var a := at(h)
		var p := push(h)
		var v := float(h[9])
		var s := 0 if a.x < 0.0 else 1
		if p.y < -0.6 and a.y > 0.8:
			top += v
			for i in 4: pane[i] += v * (1.4 if i == 0 else 0.7)
			o.pane_at[0] = Vector3(a.x * 0.5, a.y - 0.25, float(pan.ws[0]) + 0.35)
			continue
		var lip := float(pan.fb[0]) + 0.25
		var tail := float(pan.rb[0]) - 0.25
		if a.z < lip and p.z > 0.3:
			f += v
			fx += a.x * v
			for q in 2: if absf(a.x) < 0.25 or q == s or float(h[8]) > 0.4: lamp[q] += v
			if v * 0.8 > peak[0]:
				peak[0] = v * 0.8
				o.pane_at[0] = Vector3(clampf(a.x, -0.45, 0.45), float(pan.belt[3]) + 0.22, float(pan.ws[0]) + 0.3)
			pane[0] += v * 0.8
		elif a.z > tail and p.z < -0.3:
			r += v
			rx += a.x * v
			for q in 2: if absf(a.x) < 0.25 or q == s or float(h[8]) > 0.4: lamp[2 + q] += v
			o.pane_at[1] = Vector3(clampf(a.x, -0.4, 0.4), float(pan.belt[7]) + 0.2, float(pan.ws[1]))
			pane[1] += v
		elif absf(p.x) > 0.4:
			if a.z < lip + 0.35: lamp[s] += v * 0.8
			elif a.z > tail - 0.35: lamp[2 + s] += v * 0.8
			if a.z > float(pan.ws[0]) - 0.3 and a.z < float(pan.ws[1]) + 0.2:
				pane[2 + s] += v
				o.pane_at[2 + s] = Vector3(signf(a.x) * W * 0.8, float(pan.belt[4]) + 0.2, a.z)
			if pan.mir.size() and absf(a.z - float(pan.mir[0])) < 0.75: mir[s] += v
	o.front = _level(f, FRONT)
	o.rear = _level(r, REAR)
	if pan.get("h"): o.hood = _level(f, HOOD)
	o.wing = _level(r + top * 1.5, WING)
	for i in 2: o.mirror[i] = 2 if mir[i] >= MIRROR else 0
	for i in 4: o.pane[i] = _level(pane[i], [[4.5, 999.0], [3.0, 6.0], [2.2, 4.2], [2.2, 4.2]][i])
	for i in 4: o.lamp[i] = 1 if lamp[i] >= 2.4 else 0
	o.turn = [signf(fx) if f > 0.0 else 0.0, signf(rx) if r > 0.0 else 0.0]
	if bool(pan.get("open", false)): o.pane = [o.pane[0], 0, 0, 0]
	return o


static func _level(v: float, k: Array) -> int: return 2 if v >= float(k[1]) else (1 if v >= float(k[0]) else 0)


## De 0 (impecable) a 1 (para el desguace): cuenta para el taller, para vender y para las quedadas
static func level(list: Array) -> float:
	var t := 0.0
	for h: Array in list: t += float(h[6]) * 0.55 + float(h[10]) * 0.012
	return minf(1.0, t)
