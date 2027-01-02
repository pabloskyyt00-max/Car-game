class_name Vinyl
extends RefCounted
## Vinilos por capas. Un diseño es un texto corto: sirve a la vez para guardarlo con el coche, mandarlo a los demás jugadores y compartirlo por mensaje.
## Cada capa va en un lado del coche. La posición es una fracción de ese lado y el tamaño, una fracción del largo del coche: así un diseño vale para cualquiera.

enum {LEFT, RIGHT, TOP, FRONT, REAR}
const ZONES := ["Izquierda", "Derecha", "Arriba", "Frente", "Detrás"]
const MAX := 60              ## capas por diseño
const FADE := 200            ## fundido recto
const GLOW := 201            ## fundido redondo
const TEXT := 255
const LETTERS := 20          ## letras por capa de texto
const HEAD := "VTX1-"
const ABC := "ABCDEFGHIJKLMNÑOPQRSTUVWXYZabcdefghijklmnñopqrstuvwxyzÁÉÍÓÚÜÇáéíóúüç0123456789 ¡!¿?.,-+*/&%#@()"
const SPAN := 2.0            ## la posición va de -0,5 a 1,5 y el tamaño, de 0 a 2
## nombre, archivo, base y alto de las mayúsculas en partes del cuerpo de la letra
const FONTS := [["Recta", "res://assets/fonts/InterDisplay-Black.otf", 0.0, 0.7275], ["Carrera", "res://assets/fonts/vinilos/carrera.ttf", 0.0, 0.635], ["Militar", "res://assets/fonts/vinilos/militar.ttf", 0.0, 0.648],
	["Alta", "res://assets/fonts/vinilos/alta.ttf", 0.0, 0.70], ["Futurista", "res://assets/fonts/vinilos/futura.ttf", 0.0, 0.70], ["Rótulo", "res://assets/fonts/vinilos/rotulo.ttf", 0.0, 0.72],
	["Rotulador", "res://assets/fonts/vinilos/rotulador.ttf", -0.013, 0.740], ["Caligráfica", "res://assets/fonts/vinilos/caligrafia.ttf", -0.007, 0.877], ["Gótica", "res://assets/fonts/vinilos/gotica.ttf", -0.182, 0.750],
	["Recreativa", "res://assets/fonts/vinilos/recreativa.ttf", 0.125, 1.0]]
static var _seen := {}       ## diseños ya leídos
static var _fonts := {}


static func layer(s: int, z := LEFT) -> Dictionary:
	return {"s": s, "z": z, "x": 0.5, "y": 0.5, "w": 0.2, "h": 0.2, "r": 0.0, "c": Color(0.9, 0.9, 0.9), "a": 1.0, "sym": false, "flip": false, "o": 0, "oc": Color(0.03, 0.03, 0.03), "f": 0, "t": ""}


static func font(i: int) -> Font:
	i = clampi(i, 0, FONTS.size() - 1)
	if not _fonts.has(i):
		_fonts[i] = load(FONTS[i][1])      # hay que guardarla: si se suelta, sus letras desaparecen de lo ya dibujado
		if i > 0: (_fonts[i] as Font).fallbacks = [Kit.font("Black")] as Array[Font]      # lo escrito en otros alfabetos sale en la letra recta
	return _fonts[i]


static func name_of(l: Dictionary) -> String:
	if l.s == TEXT: return Loc.f("«%s»", l.t)
	if l.s == FADE: return "Fundido recto"
	if l.s == GLOW: return "Fundido redondo"
	return VinylShapes.ALL[l.s][0]


## Ancho entre alto con el que se ve sin deformar
static func aspect(l: Dictionary) -> float:
	if l.s == TEXT:
		var f: Array = FONTS[l.f]
		return maxf(0.2, font(l.f).get_string_size(l.t, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / (100.0 * (f[3] - f[2])))
	if l.s >= FADE: return 1.0
	return VinylShapes.ALL[l.s][2] / VinylShapes.ALL[l.s][3]


static func exists(s: int) -> bool:
	return s == TEXT or s == FADE or s == GLOW or (s >= 0 and s < VinylShapes.ALL.size())


## Solo las letras que tienen todas las tipografías
static func clean_text(t: String) -> String:
	var o := ""
	for ch in t: if ch in ABC: o += ch
	return o.left(LETTERS)


# --- El diseño, en texto -------------------------------------------------------------------------------------------------
static func _u16(b: PackedByteArray, v: float, top: float) -> void:
	var n := clampi(roundi(v / top * 65535.0), 0, 65535)
	b.append(n >> 8)
	b.append(n & 255)


static func _rgb(b: PackedByteArray, c: Color) -> void:
	for v in [c.r, c.g, c.b]: b.append(clampi(roundi(float(v) * 255.0), 0, 255))


static func _sum(b: PackedByteArray, n: int) -> int:
	var h := 7
	for i in n: h = (h * 31 + b[i] + 1) & 0xffff
	return h


static func encode(layers: Array) -> String:
	if layers.is_empty(): return ""
	var b := PackedByteArray([mini(layers.size(), MAX)])
	for l in layers.slice(0, MAX):
		b.append(l.s)
		b.append(int(l.z) | (8 if l.sym else 0) | (16 if l.flip else 0) | (32 if l.o > 0 else 0))
		_u16(b, l.x + 0.5, SPAN)
		_u16(b, l.y + 0.5, SPAN)
		_u16(b, l.w, SPAN)
		_u16(b, l.h, SPAN)
		_u16(b, fposmod(l.r, 360.0), 360.0)
		_rgb(b, l.c)
		b.append(clampi(roundi(l.a * 255.0), 0, 255))
		if l.o > 0:
			b.append(clampi(l.o, 1, 100))
			_rgb(b, l.oc)
		if l.s == TEXT:
			var u: PackedByteArray = clean_text(l.t).to_utf8_buffer()
			b.append(l.f)
			b.append(u.size())
			b.append_array(u)
	var h := _sum(b, b.size())
	b.append(h >> 8)
	b.append(h & 255)
	return HEAD + Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")


## Capas de un diseño, o una lista vacía si el texto no lo es o llega cortado
static func decode(code: String) -> Array:
	if code == "": return []
	if not _seen.has(code):
		if _seen.size() > 60: _seen.clear()
		_seen[code] = _read(code)
	return (_seen[code] as Array).duplicate(true)


static func _read(code: String) -> Array:
	if not code.begins_with(HEAD) or code.length() > 6000: return []
	var t := code.substr(HEAD.length()).replace("-", "+").replace("_", "/")
	for ch in t: if not (ch >= "A" and ch <= "Z" or ch >= "a" and ch <= "z" or ch >= "0" and ch <= "9" or ch == "+" or ch == "/"): return []
	if t.length() % 4 == 1: return []
	while t.length() % 4: t += "="
	var b := Marshalls.base64_to_raw(t)
	var n := b.size() - 2
	if n < 1 or (b[n] << 8 | b[n + 1]) != _sum(b, n) or b[0] < 1 or b[0] > MAX: return []
	var o := []
	var p := 1
	for i in b[0]:
		if p + 16 > n: return []
		var l := layer(b[p], b[p + 1] & 7)
		var fl := b[p + 1]
		if not exists(l.s) or l.z > REAR: return []
		l.sym = fl & 8 != 0
		l.flip = fl & 16 != 0
		var v := []
		for k in 5: v.append(float(b[p + 2 + k * 2] << 8 | b[p + 3 + k * 2]) / 65535.0)
		l.x = v[0] * SPAN - 0.5
		l.y = v[1] * SPAN - 0.5
		l.w = v[2] * SPAN
		l.h = v[3] * SPAN
		l.r = v[4] * 360.0
		l.c = Color8(b[p + 12], b[p + 13], b[p + 14])
		l.a = b[p + 15] / 255.0
		p += 16
		if fl & 32:
			if p + 4 > n: return []
			l.o = clampi(b[p], 1, 100)
			l.oc = Color8(b[p + 1], b[p + 2], b[p + 3])
			p += 4
		if l.s == TEXT:
			if p + 2 > n or b[p] >= FONTS.size() or p + 2 + b[p + 1] > n: return []
			l.f = b[p]
			l.t = clean_text(b.slice(p + 2, p + 2 + b[p + 1]).get_string_from_utf8())
			p += 2 + b[p + 1]
			if l.t == "": return []
		o.append(l)
	return o if p == n else []


## Un diseño que llega de fuera: el mismo texto si vale, o nada
static func checked(v: Variant) -> String:
	return encode(decode(v)) if v is String else ""


## Busca el diseño dentro de lo que se haya pegado (un mensaje entero, por ejemplo)
static func find(t: String) -> String:
	var i := t.find(HEAD)
	if i < 0: return ""
	var o := HEAD
	for ch in t.substr(i + HEAD.length()):
		if ch >= "A" and ch <= "Z" or ch >= "a" and ch <= "z" or ch >= "0" and ch <= "9" or ch == "-" or ch == "_": o += ch
		elif ch in ["\n", "\r", "\t", " "] and o.length() < 40: continue
		else: break
	return checked(o)


static func count(code: String) -> int:
	return decode(code).size()


## Lo que cuesta imprimir y pegar un diseño
static func price(code: String) -> int:
	var n := count(code)
	return 0 if n == 0 else 300 + 40 * n


# --- Medidas -------------------------------------------------------------------------------------------------------------
## Metros que abarca cada lado del coche: [ancho, alto]
static func area(z: int, box: Vector4) -> Vector2:
	var L := box.w - box.z
	if z == TOP: return Vector2(L, box.x * 2.0)
	if z == FRONT or z == REAR: return Vector2(box.x * 2.0, box.y)
	return Vector2(L, box.y)


static func box_of(sp: VehicleSpec) -> Vector4:
	return Vector4(sp.dimensions.x * 0.5, sp.dimensions.y, float(sp.vis.z_front), float(sp.vis.z_rear))


## Punto del coche -> posición en ese lado
static func at(z: int, p: Vector3, box: Vector4) -> Vector2:
	var L := box.w - box.z
	match z:
		LEFT: return Vector2((p.z - box.z) / L, 1.0 - p.y / box.y)
		RIGHT: return Vector2((box.w - p.z) / L, 1.0 - p.y / box.y)
		TOP: return Vector2((p.z - box.z) / L, 0.5 - p.x / (box.x * 2.0))
		FRONT: return Vector2(0.5 - p.x / (box.x * 2.0), 1.0 - p.y / box.y)
	return Vector2(0.5 + p.x / (box.x * 2.0), 1.0 - p.y / box.y)


## Las copias que se dibujan de una capa: ella y, si es simétrica, su reflejo. Las letras se copian de forma que se sigan leyendo.
static func copies(l: Dictionary) -> Array:
	if not l.sym: return [l]
	var d: Dictionary = l.duplicate()
	d.r = -float(l.r)
	if l.z == TOP: d.y = 1.0 - float(l.y)
	else: d.x = 1.0 - float(l.x)
	if l.z == LEFT: d.z = RIGHT
	elif l.z == RIGHT: d.z = LEFT
	if l.s != TEXT:
		d.flip = not l.flip
		if l.z == TOP: d.r += 180.0
	return [l, d]
