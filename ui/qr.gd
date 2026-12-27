class_name Qr
extends RefCounted
## Código QR propio, sin servicios ajenos: versión 4, corrección L, bytes (hasta 78). Basta para el enlace de la cuenta.
const N := 33
const DATA := 80
const ECC := 20


static func make(text: String) -> Array:
	var b := text.to_utf8_buffer()
	if b.size() > 78: return []
	var bits := PackedByteArray()
	var put := func(v: int, n: int) -> void: for i in range(n - 1, -1, -1): bits.append((v >> i) & 1)
	put.call(4, 4)
	put.call(b.size(), 8)
	for x in b: put.call(x, 8)
	put.call(0, mini(4, DATA * 8 - bits.size()))
	while bits.size() % 8: bits.append(0)
	var cw := PackedByteArray()
	for i in range(0, bits.size(), 8):
		var v := 0
		for k in 8: v = v << 1 | bits[i + k]
		cw.append(v)
	var pad := 0
	while cw.size() < DATA:
		cw.append(0xEC if pad == 0 else 0x11)
		pad = 1 - pad
	cw.append_array(_ecc(cw))
	return _matrix(cw)


static func _ecc(d: PackedByteArray) -> PackedByteArray:
	var ex := PackedInt32Array()
	var lg := PackedInt32Array()
	ex.resize(512)
	lg.resize(256)
	var x := 1
	for i in 255:
		ex[i] = x
		ex[i + 255] = x
		lg[x] = i
		x <<= 1
		if x > 255: x ^= 0x11D
	var g := [1]
	for i in ECC:
		var q := []
		q.resize(g.size() + 1)
		q.fill(0)
		for j in g.size():
			q[j] ^= g[j]
			if g[j]: q[j + 1] ^= ex[lg[g[j]] + i]
		g = q
	var r := []
	r.resize(ECC)
	r.fill(0)
	for v in d:
		var f: int = v ^ r[0]
		r.remove_at(0)
		r.append(0)
		if f: for j in ECC: if g[j + 1]: r[j] ^= ex[lg[f] + lg[g[j + 1]]]
	return PackedByteArray(r)


## Filas de 0 y 1
static func _matrix(cw: PackedByteArray) -> Array:
	var m := []
	for y in N:
		var r := []
		r.resize(N)
		r.fill(-1)
		m.append(r)
	var finder := func(ox: int, oy: int) -> void:
		for y in range(-1, 8):
			for x in range(-1, 8):
				if ox + x < 0 or oy + y < 0 or ox + x >= N or oy + y >= N: continue
				var d := maxi(absi(x - 3), absi(y - 3))
				m[oy + y][ox + x] = 1 if d <= 1 or d == 3 else 0
	finder.call(0, 0)
	finder.call(N - 7, 0)
	finder.call(0, N - 7)
	for y in range(-2, 3): for x in range(-2, 3): m[26 + y][26 + x] = 0 if maxi(absi(x), absi(y)) == 1 else 1
	for i in range(8, N - 8):
		m[6][i] = 1 - i % 2
		m[i][6] = 1 - i % 2
	var fmt := 0b01 << 3 | 0      # corrección L, máscara 0
	var rem := fmt << 10
	for i in range(14, 9, -1): if rem >> i & 1: rem ^= 0x537 << (i - 10)
	var f := (fmt << 10 | rem) ^ 0x5412
	for i in 15:
		var v := f >> i & 1
		if i < 6: m[i][8] = v
		elif i < 8: m[i + 1][8] = v
		else: m[N - 15 + i][8] = v
		if i < 8: m[8][N - 1 - i] = v
		elif i == 8: m[8][7] = v
		else: m[8][14 - i] = v
	m[N - 8][8] = 1
	var k := 0
	var x := N - 1
	var up := true
	while x > 0:
		if x == 6: x -= 1
		for j in N:
			var y := N - 1 - j if up else j
			for xx in [x, x - 1]:
				if m[y][xx] != -1: continue
				var v := cw[k >> 3] >> (7 - (k & 7)) & 1 if k < cw.size() * 8 else 0
				k += 1
				m[y][xx] = v ^ (1 if (xx + y) % 2 == 0 else 0)
		up = not up
		x -= 2
	return m


static func image(text: String, px := 8) -> Image:
	var m := make(text)
	if m.is_empty(): return null
	var im := Image.create((N + 8) * px, (N + 8) * px, false, Image.FORMAT_L8)
	im.fill(Color.WHITE)
	for y in N: for x in N: if m[y][x] == 1: im.fill_rect(Rect2i((x + 4) * px, (y + 4) * px, px, px), Color.BLACK)
	return im
