class_name StageData
extends StreetData
## Tramo de rally: carretera abierta de salida a meta, con su piso en cada punto y las notas del copiloto.
## Lo escribe tools/build_stage.py; al revés se recorre el mismo camino y las notas se rehacen.
const FILES := "res://data/rally/"
var head := {}                      ## cabecera del archivo: muros, casas, saltos, notas…
var body: PackedByteArray           ## arrays de la malla; solo mientras se levanta el tramo
var surf := PackedByteArray()       ## piso de cada punto (Surfaces)
var splits := PackedFloat64Array()
var notes: Array = []               ## [desde, hasta, clase, lado, grado, detalles, metros hasta la siguiente]
var vs_l: PackedFloat64Array
var vs_r: PackedFloat64Array
var reverse := false
var wet := 0.0                      ## agua en el camino al calcular ritmos
var surface := "tierra"
var crown := 0.0
static var _list: Array = []


## Rallies con sus tramos: id, nombre, lugar, piso, categoría, km, desnivel, curvas, dibujo…
static func rallies() -> Array:
	if _list.is_empty(): _list = JSON.parse_string(FileAccess.get_file_as_string(FILES + "tramos.json"))
	return _list


static func rally(id: String) -> Dictionary:
	for r in rallies(): if r.id == id: return r
	return {}


## Ficha de un tramo. «lago» es el tramo tal cual y «lago_r», el mismo al revés.
static func info(sid: String) -> Dictionary:
	var rev := sid.ends_with("_r")
	var id0 := sid.trim_suffix("_r")
	for r in rallies():
		for s in r.stages:
			if s.id != id0: continue
			var d: Dictionary = s.duplicate()
			d.rally = r.id
			d.key = sid
			if rev:
				d.name = String(s.name) + Loc.t(" (al revés)")
				d.up = s.down
				d.down = s.up
				d.map = s.map.duplicate()
				d.map.reverse()
				d.prof = s.prof.duplicate()
				d.prof.reverse()
			return d
	return {}


static func exists_id(sid: String) -> bool:
	return not info(sid).is_empty()


## full: con los datos para levantar la malla. Sin ellos basta para calcular tiempos.
static func load_stage(sid: String, full := false) -> StageData:
	var id0 := sid.trim_suffix("_r")
	var raw := FileAccess.get_file_as_bytes(FILES + id0 + ".stage.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var hl := raw.decode_u32(0)
	var t := StageData.new()
	t.head = JSON.parse_string(raw.slice(4, 4 + hl).get_string_from_utf8())
	t.body = raw.slice(4 + hl)
	var h := t.head
	t.id = "tramo_" + sid; t.name = info(sid).name; t.kind = "rally"; t.loop = false
	t.length = h.length; t.step = h.step; t.start_s = h.start_s; t.finish = h.finish; t.n = int(h.n)
	t.theme = h.theme; t.surface = h.surface; t.crown = h.crown
	for k in ["x", "y", "z", "half_width", "bank", "curv", "line", "line_curv", "vs_l", "vs_r"]:
		var b: Array = h.blobs[k]
		var f := t.body.slice(int(b[0]), int(b[0]) + int(b[1]) * 4).to_float32_array()
		var o := PackedFloat64Array()
		o.resize(f.size())
		for i in f.size(): o[i] = f[i]
		t.set(k, o)
	var sb: Array = h.blobs.surf
	t.surf = t.body.slice(int(sb[0]), int(sb[0]) + int(sb[1]))
	t.splits = PackedFloat64Array(h.splits)
	t.notes = h.notes
	if sid.ends_with("_r"): t._flip()
	t.gates = t.splits.duplicate()
	t.gates.append(t.finish)
	t.lim_l.resize(t.n)
	t.lim_l.fill(1.2)      # se puede morder la cuneta
	t.lim_r = t.lim_l.duplicate()
	t.pit = {}
	t.objects = {}
	if not full: t.body = PackedByteArray()
	return t


## El mismo camino en sentido contrario: la salida va donde estaba la meta
func _flip() -> void:
	reverse = true
	for k in ["x", "y", "z", "half_width", "bank", "curv", "line", "line_curv"]:
		var a: PackedFloat64Array = get(k)
		a.reverse()
		if k in ["bank", "curv", "line", "line_curv"]: for i in a.size(): a[i] = -a[i]
		set(k, a)
	surf.reverse()
	var l := vs_l.duplicate()
	vs_l = vs_r
	vs_r = l
	vs_l.reverse()
	vs_r.reverse()
	var last := (n - 1) * step
	var a0 := start_s
	start_s = maxf(40.0, last - finish - 4.0)
	finish = last - a0 - 6.0
	var sp := PackedFloat64Array()
	for f in [0.34, 0.67]: sp.append(snappedf(lerpf(start_s, finish, f), 0.1))
	splits = sp
	var o := []
	for e in notes:
		if e[2] == "meta": continue
		var q: Array = e.duplicate(true)
		q[0] = last - float(e[1])
		q[1] = last - float(e[0])
		q[3] = -int(e[3])
		q[5] = (e[5] as Array).map(func(m: String) -> String: return {"cierra": "abre", "abre": "cierra"}.get(m, m)).filter(func(m: String) -> bool: return m != "cuidado")
		if e[2] in ["a_tierra", "a_asfalto"]: q[2] = "a_asfalto" if e[2] == "a_tierra" else "a_tierra"
		if float(q[0]) > start_s + 8.0 and float(q[0]) < finish: o.append(q)
	o.append([finish, finish + 1.0, "meta", 0, 0, [], 0])
	o.sort_custom(func(p: Array, r: Array) -> bool: return p[0] < r[0])
	for i in o.size(): o[i][6] = int(maxf(0.0, float(o[i + 1][0]) - float(o[i][1]))) if i + 1 < o.size() else 0
	notes = o


## El camino va abombado: los bordes quedan más bajos que el centro
func point(s: float, lat := 0.0) -> Vector3:
	var p := super(s, lat)
	p.y -= crown * pow(absf(lat), 1.5) / sqrt(maxf(sample(half_width, s), 1.0))
	return p


func surf_at(s: float) -> int:
	return surf[clampi(int(s / step), 0, n - 1)]


func _grip_map(spec: VehicleSpec) -> PackedFloat64Array:
	var o := PackedFloat64Array()
	o.resize(n)
	var k := {}
	for i in n:
		var q := surf[i]
		if not k.has(q): k[q] = spec.surface_k(q, wet)
		o[i] = k[q]
	return o


func known_grip(s: float, spec: VehicleSpec) -> float:
	return spec.surface_k(surf_at(s), wet)


## La mitad de puntos: para calcular los tiempos de los demás
func coarse() -> TrackData:
	if _coarse: return _coarse
	var t := StageData.new()
	for k in ["id", "name", "length", "start_s", "loop", "kind", "finish", "splits", "gates", "surface", "wet"]: t.set(k, get(k))
	t.n = n / 2
	t.step = step * 2.0
	t.length = t.n * t.step
	for k in ["x", "y", "z", "bank", "line", "line_curv"]:
		var a: PackedFloat64Array = get(k)
		var o := PackedFloat64Array()
		o.resize(t.n)
		for i in t.n: o[i] = a[i * 2] if k != "line_curv" else a[i * 2] * 0.5 + (a[maxi(0, i * 2 - 1)] + a[mini(n - 1, i * 2 + 1)]) * 0.25
		t.set(k, o)
	for i in t.n: t.surf.append(surf[i * 2])
	t._coarse = t
	_coarse = t
	return t


## Segundos al pasar por cada control y por la meta, saliendo parado. k: parte de la velocidad posible que se aprovecha.
func times(spec: VehicleSpec, prof: PackedFloat64Array, k := 1.0) -> PackedFloat64Array:
	var m := spec.mass + 70.0
	var pw := spec.peak_power().x * 735.5 * 0.88 / m
	var tr := 0.80
	if spec.drivetrain == "FWD": tr = spec.weight_front * 0.80
	elif spec.drivetrain == "AWD": tr = 0.95
	else: tr = minf(0.92, (1.0 - spec.weight_front) * 1.39)
	var mu := spec.mu_lat * 0.9 * 9.81 * tr
	var out := PackedFloat64Array()
	var marks := splits.duplicate()
	marks.append(finish)
	var i := idx(start_s)
	var s := i * step
	var v := 2.0
	var t := 0.6
	var q := 0
	while q < marks.size() and i < n - 1:
		var a := minf(mu * spec.surface_k(surf[i], wet), pw / maxf(v, 7.0)) - 0.6 * spec.cda * v * v / m
		var v2 := minf(sqrt(maxf(4.0, v * v + 2.0 * a * step)), maxf(prof[i + 1] * k, 2.5))
		var dt := 2.0 * step / (v + v2)
		while q < marks.size() and s + step >= marks[q]:
			out.append(t + dt * (marks[q] - s) / step)
			q += 1
		t += dt
		s += step
		v = v2
		i += 1
	return out


func grid_frame(_slot: int) -> Transform3D:
	return frame(start_s - 1.2, 0.0, 0.05)
