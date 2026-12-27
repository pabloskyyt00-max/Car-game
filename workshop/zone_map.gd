class_name ZoneMap
extends RefCounted
## Mapa de chapa de un coche (tools/gen_zones.py): qué panel hay en cada punto y a qué profundidad, en cinco vistas.
const W := 256
const H := 352
const NAMES := ["", "Paragolpes delantero", "Paragolpes trasero", "Capó", "Maletero", "Aleta izquierda", "Aleta derecha", "Puerta izquierda", "Puerta derecha",
	"Puerta trasera izquierda", "Puerta trasera derecha", "Costado izquierdo", "Costado derecho", "Techo", "Estribos"]
static var _all := {}
static var _panels := {}
static var _cache := {}
var id := ""
var frame: Array            ## z inicial, z final, alto y medio ancho del encuadre
var count: Array            ## puntos de cada panel
var zones: PackedByteArray
var depth: PackedByteArray


static func panels(car: String) -> Dictionary:
	if _panels.is_empty(): _panels = JSON.parse_string(FileAccess.get_file_as_string("res://data/panels.json"))
	return _panels.get(car, {})


static func load_id(car: String) -> ZoneMap:
	if _cache.has(car): return _cache[car]
	if _all.is_empty(): _all = JSON.parse_string(FileAccess.get_file_as_string("res://data/zones.json"))
	if not _all.has(car): return null
	var d: Dictionary = _all[car]
	var z := ZoneMap.new()
	z.id = car
	z.frame = d.a
	z.count = d.n
	var raw := Marshalls.base64_to_raw(d.m).decompress(W * H * 2, FileAccess.COMPRESSION_DEFLATE)
	z.zones = raw.slice(0, W * H)
	z.depth = raw.slice(W * H)
	_cache[car] = z
	return z


## Paneles que tiene de verdad este coche
func list() -> Array:
	var r := []
	for i in range(1, 15): if int(count[i]) > 60: r.append(i)
	return r


## Texel del atlas que corresponde a un punto de la superficie (la misma cuenta que atlas() en el sombreador)
func texel(p: Vector3, n: Vector3) -> int:
	var a := n.abs()
	var u := clampf((p.z - float(frame[0])) / (float(frame[1]) - float(frame[0])), 0.0, 0.9999)
	var v := clampf(p.y / float(frame[2]), 0.004, 0.996)
	var w := clampf(p.x / float(frame[3]) * 0.5 + 0.5, 0.0, 0.9999)
	if a.y > maxf(a.x, a.z): return (160 + int(112.0 * w)) * W + int(u * W)
	if a.x >= a.z: return (int(80.0 * v) + (80 if p.x > 0.0 else 0)) * W + int(u * W)
	return (272 + int(80.0 * v)) * W + int(w * 128.0) + (128 if n.z > 0.0 else 0)


## Punto de la chapa que hay en un texel y hacia dónde es «dentro»: [posición, dirección]
func point(t: int) -> Array:
	var x := t % W
	var y := t / W
	var d := depth[t] / 255.0
	var z0 := float(frame[0])
	var dz := float(frame[1]) - z0
	var xm := float(frame[3])
	if y < 160:
		var s := 1.0 if y >= 80 else -1.0
		return [Vector3(s * d * xm, (y % 80 + 0.5) / 80.0 * float(frame[2]), z0 + (x + 0.5) / W * dz), Vector3(-s, 0, 0)]
	if y < 272: return [Vector3(((y - 160 + 0.5) / 112.0 * 2.0 - 1.0) * xm, d * float(frame[2]), z0 + (x + 0.5) / W * dz), Vector3(0, -1, 0)]
	return [Vector3(((x % 128 + 0.5) / 128.0 * 2.0 - 1.0) * xm, (y - 272 + 0.5) / 80.0 * float(frame[2]), z0 + d * dz), Vector3(0, 0, -1 if x >= 128 else 1)]


## Zona en un punto; mira alrededor si cae justo en una junta
func zone_at(p: Vector3, n: Vector3) -> int:
	var t := texel(p, n)
	for o in [0, 1, -1, W, -W, 2, -2, 2 * W, -2 * W, 3, -3]:
		var k: int = t + o
		if k >= 0 and k < zones.size() and zones[k] > 0: return zones[k]
	return 0


## Punto al azar de un panel, lejos de los bordes
func pick(rng: RandomNumberGenerator, z: int) -> Array:
	var best := -1
	for i in 900:
		var t := rng.randi() % (W * H)
		if zones[t] != z: continue
		best = t
		var x := t % W
		if x > 4 and x < W - 5 and t > 5 * W and t < W * (H - 5) and zones[t - 4] == z and zones[t + 4] == z and zones[t - 4 * W] == z and zones[t + 4 * W] == z: break
	return point(best) if best >= 0 else []
