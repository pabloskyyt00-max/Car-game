class_name Tape
extends RefCounted
## Cinta de una repetición: lo que hizo cada coche, a 30 fotogramas por segundo, y lo que pasó. Con un tope de minutos olvida lo más viejo.
## Va por trozos de un segundo, cada uno con los coches que había en ese momento, así que pueden entrar y salir.
const HZ := 30
const R := 58                 ## octetos por coche y fotograma
const L := 24                 ## lo mismo para el tráfico, que va a 10 por segundo
const LHZ := 10
const VERSION := 1
enum { LIGHTS = 1, FROZEN = 2, CUT = 4, NOS = 8, BLOWN = 16, SIREN = 32, HID = 64 }
var actors := {}              ## número -> {car, look, name, tune, me, cop}
var extras := {}              ## número -> {car, look} del tráfico
var dents: Array = []         ## golpes en la chapa: [segundo, coche, golpe]
var events: Array = []        ## [segundo, clase, texto, coche, fuerza]
var info := {}                ## circuito o mundo, fecha, resultado
var chunks: Array = []        ## {t, ids, d, xids, x, sky}
var keep := 1800.0            ## segundos que se guardan como mucho
var _now := {}                ## trozo que se está llenando
var _n := 0


static func _q16(b: PackedByteArray, at: int, q: Quaternion) -> void:
	b.encode_s16(at, int(q.x * 32767.0))
	b.encode_s16(at + 2, int(q.y * 32767.0))
	b.encode_s16(at + 4, int(q.z * 32767.0))
	b.encode_s16(at + 6, int(q.w * 32767.0))


static func pack(b: PackedByteArray, at: int, c: Car, siren := false) -> void:
	var xf := c.global_transform
	var p := xf.origin
	b.encode_float(at, p.x)
	b.encode_float(at + 4, p.y)
	b.encode_float(at + 8, p.z)
	_q16(b, at + 12, xf.basis.get_rotation_quaternion())
	var v := c.linear_velocity + c.angular_velocity.cross(xf.basis * -c.center_of_mass)      # la del origen, que es lo que se guarda
	b.encode_half(at + 20, v.x)
	b.encode_half(at + 22, v.y)
	b.encode_half(at + 24, v.z)
	b.encode_s8(at + 26, int(clampf(c.steer_state, -1.0, 1.0) * 127.0))
	b.encode_u8(at + 27, int(clampf(c.throttle_eff, 0.0, 1.0) * 255.0))
	b.encode_u8(at + 28, int(clampf(c.input.brake, 0.0, 1.0) * 255.0))
	b.encode_u16(at + 29, clampi(int(c.rpm()), 0, 65535))
	b.encode_s8(at + 31, c.gear)
	b.encode_u8(at + 32, (LIGHTS if c.visual.lights_on else 0) | (FROZEN if c.frozen_controls else 0) | (CUT if c.fuel_cut else 0) | (NOS if c.nos_on else 0) | (BLOWN if c.blown() else 0) | (SIREN if siren else 0) | (0 if c.visible else HID))
	b.encode_u8(at + 33, int(clampf(c.boost, 0.0, 1.0) * 255.0))
	for i in 4:
		var w := c.wheels[i]
		var k := at + 34 + i * 6
		b.encode_u8(k, clampi(int(w.compression * 500.0), 0, 255))
		b.encode_u8(k + 1, clampi(int(w.slip * 60.0), 0, 255))
		b.encode_u8(k + 2, clampi(int(w.slide_v * 8.0), 0, 255))
		b.encode_u8(k + 3, (w.surface & 63) | (128 if w.contact else 0))
		b.encode_half(k + 4, w.omega)


## Un fotograma. list: [[número, coche, sirena]], small: [[número, coche del tráfico]]
func add(t: float, list: Array, small: Array, sky: Array) -> void:
	var ids := PackedInt32Array()
	for q in list: ids.append(q[0])
	if _now.is_empty() or _n >= HZ or _now.ids != ids: _cut(t, ids, sky)
	var b: PackedByteArray = _now.d
	var at := b.size()
	b.resize(at + ids.size() * R)
	for i in list.size(): pack(b, at + i * R, list[i][1], list[i][2])
	_now.d = b
	if _n % (HZ / LHZ) == 0:
		var x: PackedByteArray = _now.x
		var xi: PackedInt32Array = _now.xi      # dónde empieza cada foto del tráfico
		xi.append(x.size())
		var o := x.size()
		x.resize(o + small.size() * L)
		for i in small.size():
			var c: TrafficCar = small[i][1]
			var k := o + i * L
			var xf := c.global_transform
			x.encode_u16(k, int(small[i][0]) & 0xffff)
			for j in 3: x.encode_float(k + 2 + j * 4, xf.origin[j])
			_q16(x, k + 14, xf.basis.get_rotation_quaternion())
			x.encode_u8(k + 22, clampi(int(absf(c.v if c.driving else c.linear_velocity.length()) * 4.0), 0, 255))
			x.encode_u8(k + 23, 1 if c.braking else 0)
		_now.x = x
		_now.xi = xi
	_n += 1


func _cut(t: float, ids: PackedInt32Array, sky: Array) -> void:
	_now = {"t": t, "ids": ids, "d": PackedByteArray(), "x": PackedByteArray(), "xi": PackedInt32Array(), "sky": sky}
	chunks.append(_now)
	_n = 0
	while chunks.size() > 2 and t - float(chunks[1].t) > keep: chunks.pop_front()
	var from: float = chunks[0].t
	while events.size() and float(events[0][0]) < from - 1.0: events.pop_front()


func note(t: float, kind: String, text := "", who := 0, k := 0.0) -> void:
	events.append([t, kind, text, who, k])


func start() -> float: return float(chunks[0].t) if chunks.size() else 0.0


func end() -> float:
	if chunks.is_empty(): return 0.0
	var c: Dictionary = chunks[-1]
	return float(c.t) + float(maxi(0, frames(c) - 1)) / HZ


func length() -> float: return end() - start()


static func frames(c: Dictionary) -> int:
	return (c.d as PackedByteArray).size() / (R * maxi(1, (c.ids as PackedInt32Array).size()))


func size() -> int:
	var n := 0
	for c in chunks: n += c.d.size() + c.x.size()
	return n


## Trozo que suena en ese segundo
func find(t: float) -> int:
	var a := 0
	var b := chunks.size() - 1
	while a < b:
		var m := (a + b + 1) / 2
		if float(chunks[m].t) <= t: a = m
		else: b = m - 1
	return a


## Sitio y velocidad de un coche en un segundo, sin mover nada: [posición, velocidad, giro] o vacío
func where(id: int, t: float) -> Array:
	if chunks.is_empty(): return []
	var c: Dictionary = chunks[find(t)]
	var i := (c.ids as PackedInt32Array).find(id)
	if i < 0: return []
	var n := (c.ids as PackedInt32Array).size()
	var f := clampf((t - float(c.t)) * HZ, 0.0, float(frames(c) - 1))
	var at := (int(f) * n + i) * R
	var d: PackedByteArray = c.d
	var v := Vector3(d.decode_half(at + 20), d.decode_half(at + 22), d.decode_half(at + 24))
	return [Vector3(d.decode_float(at), d.decode_float(at + 4), d.decode_float(at + 8)) + v * ((f - int(f)) / HZ), v,
		Quaternion(d.decode_s16(at + 12), d.decode_s16(at + 14), d.decode_s16(at + 16), d.decode_s16(at + 18)).normalized()]


## Los dos fotogramas entre los que cae un segundo: [trozo, desplazamiento, trozo, desplazamiento, fracción]
func pair(t: float) -> Array:
	var i := find(t)
	var c: Dictionary = chunks[i]
	var n := (c.ids as PackedInt32Array).size() * R
	var m := frames(c)
	var f := maxf(0.0, (t - float(c.t)) * HZ)
	var a := mini(int(f), m - 1)
	if a + 1 < m: return [c, a * n, c, (a + 1) * n, f - a]
	if i + 1 >= chunks.size(): return [c, a * n, c, a * n, 0.0]
	var q: Dictionary = chunks[i + 1]
	return [c, a * n, q, 0, clampf(f - a, 0.0, 1.0)]


## Tráfico alrededor de un segundo: {número: [Transform3D, velocidad, frena]}
func small_at(t: float) -> Dictionary:
	var out := {}
	var i := find(t)
	var c: Dictionary = chunks[i]
	var xi: PackedInt32Array = c.xi
	if xi.is_empty(): return out
	var f := maxf(0.0, (t - float(c.t)) * LHZ)
	var a := mini(int(f), xi.size() - 1)
	var one := _small(c, a)
	var two := _small(c, a + 1) if a + 1 < xi.size() else (_small(chunks[i + 1], 0) if i + 1 < chunks.size() and (chunks[i + 1].xi as PackedInt32Array).size() else {})
	var k := clampf(f - a, 0.0, 1.0)
	for id in one:
		var p: Array = one[id]
		if two.has(id) and (two[id][0] as Vector3).distance_squared_to(p[0]) < 100.0:
			var q: Array = two[id]
			out[id] = [Transform3D(Basis((p[1] as Quaternion).slerp(q[1], k)), (p[0] as Vector3).lerp(q[0], k)), p[2], p[3]]
		else: out[id] = [Transform3D(Basis(p[1]), p[0]), p[2], p[3]]
	return out


func _small(c: Dictionary, k: int) -> Dictionary:
	var out := {}
	var x: PackedByteArray = c.x
	var a: int = c.xi[k]
	var b: int = c.xi[k + 1] if k + 1 < c.xi.size() else x.size()
	while a < b:
		out[x.decode_u16(a)] = [Vector3(x.decode_float(a + 2), x.decode_float(a + 6), x.decode_float(a + 10)),
			Quaternion(x.decode_s16(a + 14), x.decode_s16(a + 16), x.decode_s16(a + 18), x.decode_s16(a + 20)).normalized(), x.decode_u8(a + 22) / 4.0, x.decode_u8(a + 23)]
		a += L
	return out


# --- Guardar -------------------------------------------------------------------------------------------------------------------
## Una copia desde un segundo hasta otro
func slice(a: float, b: float) -> Tape:
	var r := Tape.new()
	r.actors = actors.duplicate(true)
	r.extras = extras.duplicate(true)
	r.info = info.duplicate(true)
	for q in dents:
		if float(q[0]) < a and r.actors.has(q[1]): Crash.add(r.actors[q[1]].look.hits, (q[2] as Array).duplicate())      # con esos ya sale
		elif float(q[0]) <= b: r.dents.append(q.duplicate(true))
	r.events = events.filter(func(e: Array) -> bool: return float(e[0]) >= a and float(e[0]) <= b).duplicate(true)
	r.chunks = chunks.filter(func(c: Dictionary) -> bool: return float(c.t) + 1.0 >= a and float(c.t) <= b)
	var used := {}
	for c in r.chunks: for i in c.ids: used[i] = true
	for i in r.actors.keys(): if not used.has(i): r.actors.erase(i)
	return r


func raw() -> PackedByteArray:
	return var_to_bytes({"v": VERSION, "info": info, "actors": actors, "extras": extras, "events": events, "dents": dents, "chunks": chunks})


## null si el archivo no es una cinta de esta versión
static func from_bytes(b: PackedByteArray, n: int) -> Tape:
	if n <= 0 or n > 200000000: return null
	var d: Variant = bytes_to_var(b.decompress(n, FileAccess.COMPRESSION_ZSTD))
	if not d is Dictionary or int(d.get("v", 0)) != VERSION or not d.has("chunks") or (d.chunks as Array).is_empty(): return null
	var r := Tape.new()
	r.info = d.info
	r.actors = d.actors
	r.extras = d.extras
	r.events = d.events
	r.dents = d.get("dents", [])
	r.chunks = d.chunks
	return r
