class_name TrackData
extends RefCounted
## Datos lógicos de un circuito: eje, anchura, trazada, velocidades, boxes y sectores.
var id: String
var name: String
var length: float
var step: float
var n: int
var start_s: float
var x: PackedFloat64Array
var y: PackedFloat64Array
var z: PackedFloat64Array
var half_width: PackedFloat64Array
var bank: PackedFloat64Array
var curv: PackedFloat64Array
var lim_l: PackedFloat64Array
var lim_r: PackedFloat64Array
var line: PackedFloat64Array
var line_curv: PackedFloat64Array
var line_speed: PackedFloat64Array
var corners: Array
var sectors: PackedFloat64Array
var pit: Dictionary
var objects: Dictionary
var theoretical: float
var pace := 1.0            ## corrección de la vuelta de referencia en este circuito
var theme: Dictionary      ## carácter del paraje: colores, bosque, arena, nieve…


static func load_id(track_id: String) -> TrackData:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tracks/%s.json" % track_id))
	var t := TrackData.new()
	t.id = d.id; t.name = d.name; t.length = d.length; t.step = d.step; t.start_s = d.start_s
	for k in ["x", "y", "z", "half_width", "bank", "curv", "lim_l", "lim_r", "line", "line_curv", "line_speed", "sectors"]:
		t.set(k, PackedFloat64Array(d[k]))
	t.n = t.x.size()
	t.corners = d.corners; t.pit = d.pit; t.objects = d.objects; t.theoretical = d.theoretical
	t.pace = float(d.get("pace", 1.0))
	t.theme = d.get("theme", {})
	return t


var _geo := []          ## longitud de cada tramo de la trazada, pendiente y curvatura vertical


func _line_geometry() -> void:
	var ln := PackedFloat64Array(); var gr := PackedFloat64Array(); var vc := PackedFloat64Array()
	ln.resize(n); gr.resize(n); vc.resize(n)
	var px := PackedFloat64Array(); var pz := PackedFloat64Array()
	px.resize(n); pz.resize(n)
	for i in n:
		var r := right(i * step)
		px[i] = x[i] + r.x * line[i]
		pz[i] = z[i] + r.z * line[i]
	for i in n:
		var a := (i + 1) % n
		var b := (i - 1 + n) % n
		ln[i] = 0.5 * Vector2(px[a] - px[b], pz[a] - pz[b]).length()
		gr[i] = (y[a] - y[b]) / (2.0 * step)
	for i in n: vc[i] = (gr[(i + 1) % n] - gr[(i - 1 + n) % n]) / (2.0 * step)
	var sm := vc.duplicate()
	var h := maxi(1, roundi(12.0 / step))      # media de unos 24 m
	for i in n:
		var q := 0.0
		for k in range(-h, h + 1): q += vc[posmod(i + k, n)]
		sm[i] = q / (2 * h + 1)
	_geo = [ln, gr, sm]


var _coarse: TrackData


## El mismo circuito con un punto de cada tres: basta para comparar coches entre sí y cuesta la tercera parte.
func coarse() -> TrackData:
	if step > 4.0: return self      # ya lo es
	if _coarse: return _coarse
	var t := TrackData.new()
	t.id = id; t.name = name; t.length = length; t.start_s = start_s; t.pace = pace
	t.n = n / 3
	t.step = length / t.n
	for k in ["x", "y", "z", "bank", "line", "line_curv"]:
		var a: PackedFloat64Array = get(k)
		var o := PackedFloat64Array()
		o.resize(t.n)
		for i in t.n:
			var j := i * 3
			o[i] = a[j] if k != "line_curv" else (a[(j - 1 + n) % n] + a[j] + a[(j + 1) % n]) / 3.0
		t.set(k, o)
	_coarse = t
	return t


## Velocidad máxima alcanzable en cada punto de la trazada para un coche concreto: paso por curva con carga aerodinámica,
## frenada hacia atrás y aceleración hacia delante. Es la referencia de ritmo de la IA y de la línea de ayuda.
func speed_profile(spec: VehicleSpec) -> PackedFloat64Array:
	if _geo.is_empty(): _line_geometry()
	var ln: PackedFloat64Array = _geo[0]
	var gr: PackedFloat64Array = _geo[1]
	var vc: PackedFloat64Array = _geo[2]
	var m := spec.mass + (0.0 if spec.bike else 70.0)
	var f0 := 1.0 - (spec.load_sens - 0.10) * 0.35 - (0.10 if spec.bike else maxf(0.0, spec.cg_height - 0.44) * 0.22)      # los coches altos y de rueda estrecha pierden más en apoyo
	var mu := spec.mu_lat * (spec.grip_front + spec.grip_rear) * 0.5 * 0.90 * f0
	var ka := 0.6 * (spec.cla_front + spec.cla_rear) / m * (0.0 if spec.bike else 1.0)      # tumbada, la carga de una moto empuja hacia fuera tanto como aplasta
	var kd := 0.6 * spec.cda / m
	var pw := spec.peak_power().x * 735.5 * 0.907 / m * (1.0 - 0.10 * spec.turbo_share)
	var wf := spec.weight_front
	var gk := _grip_map(spec)      # en los tramos de rally el piso cambia por el camino
	if gk.is_empty():
		gk.resize(n)
		gk.fill(1.0)
	var tr := 0.80
	if spec.drivetrain == "FWD": tr = wf * 0.80
	elif spec.drivetrain == "AWD": tr = 0.95
	else: tr = minf(0.92, (1.0 - wf) * 1.39)
	var up := INF      # una moto no puede tirar más de lo que levanta la rueda de delante, ni frenar más de lo que levanta la de atrás
	var over := INF
	if spec.bike:
		tr = 0.90
		var q0 := (spec.rear_z - spec.front_z) / spec.cg_height
		up = wf * q0 * 0.93
		over = (1.0 - wf) * q0 * 0.84
	var top := minf(110.0 if spec.bike else 95.0, spec.redline * TAU / 60.0 / (spec.ratios[-1] * spec.final_drive) * spec.wheel_radius)
	var v := PackedFloat64Array()
	v.resize(n)
	for i in n:
		var k := maxf(absf(line_curv[i]), 1e-5)
		var bk := absf(bank[i]) * signf(bank[i] * line_curv[i])
		var q := top
		for it in 5:
			var gn := maxf(3.0, 9.81 + q * q * (vc[i] + ka))
			q = minf(top, sqrt((mu * gk[i] * gn + 9.81 * bk) / k))
		v[i] = q
	for pass_ in 2:
		for i0 in range(2 * n - 1, -1, -1):
			var a := i0 % n
			var j := (i0 + 1) % n
			var w2 := v[j] * v[j]
			var gn := 9.81 + ka * w2
			var ay := minf(1.0, w2 * absf(line_curv[j]) / (mu * gk[j] * gn))
			var ax := minf(1.04 * mu * gk[j] * sqrt(1.0 - ay * ay) * 0.93, over) * gn + kd * w2 + 9.81 * gr[a]
			var c := w2 + 2.0 * maxf(ax, 1.0) * ln[a]
			if v[a] * v[a] > c: v[a] = sqrt(c)
		for i0 in range(2 * n):
			var a := i0 % n
			var j := (i0 + 1) % n
			var w2 := v[a] * v[a]
			var gn := 9.81 + ka * w2
			var ay := minf(1.0, w2 * absf(line_curv[a]) / (mu * gk[a] * gn))
			var ax := minf(minf(tr * mu * gk[a] * sqrt(1.0 - ay * ay), up) * gn, pw / maxf(v[a], 8.0)) - kd * w2 - 9.81 * gr[a] - 0.12
			var c := maxf(w2 + 2.0 * ax * ln[a], 25.0)
			if v[j] * v[j] > c: v[j] = sqrt(c)
	return v


## Agarre de cada punto para este coche respecto al asfalto seco. Vacío: todo es asfalto y el clima se aplica aparte.
func _grip_map(_spec: VehicleSpec) -> PackedFloat64Array:
	return PackedFloat64Array()


## Lo que ya cuenta el perfil de velocidad en este punto
func known_grip(_s: float, _spec: VehicleSpec) -> float:
	return 1.0


## Tiempo por vuelta que resulta de un perfil de velocidad
func lap_time(prof: PackedFloat64Array) -> float:
	if _geo.is_empty(): _line_geometry()
	var t := 0.0
	for i in n: t += _geo[0][i] / prof[i]
	return t


func idx(s: float) -> int:
	return int(fposmod(s, length) / step) % n


func sample(a: PackedFloat64Array, s: float) -> float:
	var f := fposmod(s, length) / step
	var i := int(f)
	return lerpf(a[i % n], a[(i + 1) % n], f - i)


func center(s: float) -> Vector3:
	return Vector3(sample(x, s), sample(y, s), sample(z, s))


func forward(s: float) -> Vector3:
	return (center(s + 1.5) - center(s - 1.5)).normalized()


func right(s: float) -> Vector3:
	var f := forward(s)
	return Vector3(-f.z, 0, f.x).normalized()


## Punto de la calzada a "lat" metros del eje (derecha positiva).
func point(s: float, lat: float) -> Vector3:
	return center(s) + right(s) * lat - Vector3(0, sample(bank, s) * lat, 0)


func frame(s: float, lat: float, lift := 0.0) -> Transform3D:
	var f := forward(s)
	var r := (right(s) - Vector3(0, sample(bank, s), 0)).normalized()
	var up := r.cross(f).normalized()
	return Transform3D(Basis(r, up, -f), point(s, lat) + up * lift)


## Proyección de una posición sobre el eje. Devuelve (s, lateral). "hint" acelera la búsqueda; <0 = búsqueda global.
func project(p: Vector3, hint := -1.0) -> Vector2:
	var bi := 0
	var bd := INF
	if hint < 0.0:
		for i in range(0, n, 6):
			var d := (x[i] - p.x) * (x[i] - p.x) + (z[i] - p.z) * (z[i] - p.z)
			if d < bd:
				bd = d
				bi = i
		hint = bi * step
	bd = INF
	var c := idx(hint)
	for k in range(-9, 10):
		var i := posmod(c + k, n)
		var d := (x[i] - p.x) * (x[i] - p.x) + (z[i] - p.z) * (z[i] - p.z)
		if d < bd:
			bd = d
			bi = i
	var s := bi * step
	var j := (bi + 1) % n
	var h := (bi - 1 + n) % n
	var t := Vector2(x[j] - x[h], z[j] - z[h]).normalized()
	var o := Vector2(p.x - x[bi], p.z - z[bi])
	return Vector2(fposmod(s + o.dot(t), length), o.dot(Vector2(-t.y, t.x)))


## Distancia recorrida desde la línea de meta, 0..length
func from_start(s: float) -> float:
	return fposmod(s - start_s, length)


func grid_frame(slot: int) -> Transform3D:
	var side := -1.0 if slot % 2 == 0 else 1.0
	var s := start_s - 6.0 - slot * 8.0 - 2.6
	return frame(s, side * sample(half_width, s) * 0.42, 0.02)


func pit_lane_lat(s: float) -> float:
	return (sample(half_width, s) + 10.9) * float(pit.side)


func in_pit(s: float, lat: float) -> bool:
	var ss := fposmod(s, length)
	return ss > float(pit.lane[0]) and ss < float(pit.lane[1]) and lat * float(pit.side) > sample(half_width, ss) + 7.0
