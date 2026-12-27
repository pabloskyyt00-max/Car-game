class_name Bidding
extends RefCounted
## La puja de un lote, en vivo. Cada rival tiene su tope, su ritmo y su carácter: unos saltan, otros esperan al «a las dos» y otros se pican.
signal told(kind: String, x: Dictionary)      ## puja, una, dos, vendido, retirado, fuera, pica
const ME := -2
const NOBODY := -1
enum { OPEN, ONCE, TWICE, SOLD, PASSED }
const WAIT := [3.4, 2.7, 2.7]                  ## silencio que aguanta el subastador en cada llamada
var o: Dictionary
var rivals: Array
var price := 0                                 ## 0 hasta la primera puja
var ask := 0                                   ## la siguiente puja que se acepta
var leader := NOBODY
var phase := OPEN
var quiet := 0.0
var limit := 0                                 ## puja máxima que has dejado encargada
var bids := 0
var _my_t := INF
var _g := RandomNumberGenerator.new()


func _init(lot: Dictionary) -> void:
	o = lot
	_g.seed = int(lot.seed)
	rivals = lot.rivals.duplicate(true)
	for r in rivals:
		r.t = INF
		r.out = false
	ask = int(lot.start)
	quiet = -2.0      # presentación
	_wake()


func over() -> bool: return phase >= SOLD
func who() -> String: return "Tú" if leader == ME else ("" if leader == NOBODY else String(rivals[leader].who))
func after(n: int, k := 1) -> int:
	for i in k: n += Auction.step(n)
	return n


## Lo que vale una puja fuerte: tres escalones de golpe
func strong() -> int: return after(ask, 2) if price > 0 else after(ask, 1)


func _wake() -> void:
	for i in rivals.size():
		var r: Dictionary = rivals[i]
		r.t = INF
		if r.out or i == leader: continue
		if ask > r.cap:
			if r.hot and leader == ME:      # le has quitado el coche y se pica: una vez, un poco más
				r.hot = false
				r.cap *= 1.0 + _g.randf_range(0.03, 0.09)
				told.emit("pica", r)
			if ask > r.cap:
				r.out = true
				told.emit("fuera", r)
				continue
		if r.late and phase == OPEN and price > 0: continue
		var t: float = r.pace * _g.randf_range(0.55, 1.6) * (1.7 if ask > r.cap * 0.93 else 1.0)
		if phase != OPEN: t = _g.randf_range(0.5, 2.3) if r.late or _g.randf() < 0.6 else t
		r.t = t + (maxf(0.0, -quiet) + 0.8 if price == 0 else 0.0)
	_my_t = _g.randf_range(0.6, 1.1) if limit >= ask and leader != ME else INF


func tick(dt: float) -> void:
	if over(): return
	quiet += dt
	_my_t -= dt
	if _my_t <= 0.0:
		_my_t = INF
		_put(ME, ask)
		return
	var first := -1
	for i in rivals.size():
		rivals[i].t -= dt
		if rivals[i].t <= 0.0 and (first < 0 or rivals[i].t < rivals[first].t): first = i
	if first >= 0:
		var r: Dictionary = rivals[first]
		var n := ask
		if _g.randf() < r.jump and after(ask, 2) < r.cap * 0.88: n = after(ask, 1 + _g.randi() % 2)
		_put(first, n)
		return
	if quiet < WAIT[phase]: return
	quiet = 0.0
	if phase == TWICE or price == 0 and phase == ONCE:
		phase = SOLD if price > 0 and price >= int(o.reserve) else PASSED
		told.emit("vendido" if phase == SOLD else "retirado", {})
		return
	phase += 1
	if price > 0: told.emit("una" if phase == ONCE else "dos", {})
	_wake()


func _put(i: int, n: int) -> void:
	price = n
	leader = i
	ask = after(n)
	phase = OPEN
	quiet = 0.0
	bids += 1
	told.emit("puja", {"i": i, "who": who(), "n": n, "where": "" if i == ME else rivals[i].where})
	_wake()


## Tu puja. Una fuerte puede echar a alguien… o calentar al que ya venía caliente.
func bid(n: int) -> bool:
	if over() or leader == ME or n < ask: return false
	if n >= after(ask, 1) and price > 0:
		for r in rivals:
			if r.out: continue
			if r.hot: r.cap *= 1.02
			elif _g.randf() < 0.4: r.cap *= _g.randf_range(0.93, 0.98)
	_put(ME, n)
	return true


func auto(n: int) -> void:
	limit = n
	_my_t = 0.4 if limit >= ask and leader != ME and not over() else INF


## Te vas y el lote sigue sin ti: se resuelve de golpe. Lo que ya hayas pujado, vale.
func rush() -> void:
	limit = 0
	_my_t = INF
	for i in 60000:
		if over(): return
		tick(0.05)
