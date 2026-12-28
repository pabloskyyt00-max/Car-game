class_name CrashVisual
extends Node3D
## Lo que le pasa a la carrocería con los golpes: se hunde, se araña, los cristales y los faros se rompen, y los parachoques, el capó,
## los espejos y el alerón se sueltan, cuelgan y acaban en el suelo. Va colgado del aspecto del coche y todo sale de su lista de golpes.
const LAMPS := ["Headlight", "Brakelight", "Signallight"]
const LENSES := ["Lens", "LensRed"]
const PAINTED := ["Paint 1 Carmine", "Paint 2 Carmine", "Livery"]
const GAP := 0.12            ## segundos entre dos retoques de la malla
const STEP := 5000           ## microsegundos por fotograma donde no hay hilos
var vis: CarVisual           ## nada en el tráfico, que solo tiene la malla ligera
var far: CarLite
var body: RigidBody3D
var spec: VehicleSpec
var root: Node3D
var look := {}
var hits: Array = []
var state := {}              ## lo que ya se ve roto (ver Crash.state)
var sheets: Array = []       ## Crumple.Sheet
var parts := {}              ## pieza suelta -> su bisagra
var tame := false            ## sin trozos ni chispas (al rehacer un coche)
var _pan := {}
var _axles := Vector2(-1.3, 1.3)
var _half := 0.8
var _queue: Array = []       ## golpes por aplicar
var _work: Array = []        ## lo que queda del trabajo en marcha
var _task := -1
var _wait := 0.0
var _new := {}               ## estado al que lleva el trabajo en marcha
var _more := false           ## la chapa ya se ve hundida; falta lo que se suelta y se rompe
var _live := false           ## el trabajo viene de un golpe de ahora mismo
var _shown: Array = []       ## piezas originales escondidas
var _dead: StandardMaterial3D
var _bay: Array = []
var _engine: Node3D
var _hood_t := 0.0
var _t0 := 0
static var _threads := OS.has_feature("threads")


static func of(v: CarVisual) -> CrashVisual:
	if v.crash == null:
		v.crash = CrashVisual.new()
		v.crash.vis = v
		v.crash._setup(v.body, v.body.spec, v, v.far, v.look)
	return v.crash


## Para un coche del tráfico
static func light(b: RigidBody3D, sp: VehicleSpec, l: CarLite, look_: Dictionary) -> CrashVisual:
	var c := CrashVisual.new()
	c._setup(b, sp, l, l, look_)
	return c


## Si en esta partida los golpes se ven
static func on() -> bool: return bool(Settings.data.dents)


func _setup(b: RigidBody3D, sp: VehicleSpec, r: Node3D, f: CarLite, l: Dictionary) -> void:
	body = b
	spec = sp
	root = r
	far = f
	look = l
	_pan = ZoneMap.panels(sp.id)
	_axles = Vector2(sp.front_z, sp.rear_z)
	_half = maxf(0.45, minf(sp.front_z - float(sp.vis.z_front), float(sp.vis.z_rear) - sp.rear_z))
	state = Crash.state([], sp.id)
	_new = state
	set_process(false)
	r.add_child(self)


# --- Entrada ------------------------------------------------------------------------------------------------------------------
## Un golpe de ahora mismo
func strike(h: Array) -> void:
	var was := hits.duplicate(true)
	Crash.add(hits, h)
	_queue.append(h)
	_wait = maxf(_wait, 0.0)
	set_process(true)
	if tame: return
	var dv := float(h[9])
	var b := Bits.of(body)
	if b == null: return
	var xf := root.global_transform
	var at := xf * Crash.at(h)
	var out := xf.basis * -Crash.push(h)
	var vel := body.linear_velocity
	if dv > 1.4: b.shards(at, out, vel, clampi(int(dv * 2.5), 3, 26), look)
	var s0 := Crash.state(was, spec.id)
	var s1 := Crash.state(hits, spec.id)
	for i in 4: if int(s1.pane[i]) > int(s0.pane[i]):
		if int(s1.pane[i]) == 2: b.glass(xf * (s1.pane_at[i] as Vector3), xf.basis * (s1.pane_at[i] as Vector3).normalized(), vel, 34)
		_noise("cristal", s1.pane_at[i], 1.0 if int(s1.pane[i]) == 2 else 0.4)
	_panes(s1)
	for i in 4: if int(s1.lamp[i]) > int(s0.lamp[i]):
		b.glass(at, out, vel, 10)
		_noise("cristal", Crash.at(h), 0.45)


## Pone el coche con esta lista de golpes, sin animación: lo que se ve al sacarlo del garaje o al rebobinar una repetición
func restore(list: Array) -> void:
	if list == hits and _queue.is_empty(): return
	clear()
	hits = list.duplicate(true)
	if hits.is_empty(): return
	var t := tame
	tame = true
	for h in hits: _queue.append(h)
	_begin()
	while not _work.is_empty(): _crunch(1 << 40)
	_finish()
	tame = t


## Como nuevo
func clear() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	hits = []
	_queue = []
	_work = []
	_more = false
	for s: Crumple.Sheet in sheets: if is_instance_valid(s.node): s.node.queue_free()
	sheets = []
	for k in parts: parts[k].queue_free()
	parts = {}
	for q in _bay: q.queue_free()
	_bay = []
	if _engine: _engine.queue_free()
	_engine = null
	for m in _shown: if is_instance_valid(m): m.visible = true
	_shown = []
	state = Crash.state([], spec.id)
	_new = state
	_panes(state)
	if vis: vis.dim(state.lamp)
	set_process(false)


## Han cambiado piezas del coche (alerón, faldones, el modelo que faltaba por llegar): se rehace sobre lo nuevo
func refit() -> void:
	var l := hits
	hits = []
	clear()
	restore(l)


# --- Trabajo ------------------------------------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	_wait -= dt
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_work = []
		_finish()
	elif not _work.is_empty():
		_crunch(STEP)
		if _work.is_empty(): _finish()
	elif _more:
		_more = false
		_live = true
		_new = Crash.state(hits, spec.id)
		_cuts()
		_go()
	elif not _queue.is_empty():
		if _wait <= 0.0:
			_live = true
			_begin()
			_go()
	elif parts.is_empty(): set_process(false)
	if not parts.is_empty(): _swing(dt)


func _go() -> void:
	if _work.is_empty(): _finish()
	elif _threads: _task = WorkerThreadPool.add_task(_crunch.bind(1 << 40), true, "chapa")


## Va leyendo la chapa mientras el coche está sano, para que el primer golpe se vea en el acto
func warm() -> void:
	if not on() or not hits.is_empty() or _task >= 0 or not _work.is_empty(): return
	if sheets.is_empty(): _collect()
	for s in sheets: _work.append([5, s])
	if _threads: _task = WorkerThreadPool.add_task(_crunch.bind(1 << 40), false, "chapa")
	set_process(true)


## Reparte el trabajo en trozos. Lo primero que se ve de un golpe de ahora mismo es la chapa hundida; lo que se suelta, justo después.
func _begin() -> void:
	_wait = GAP
	_t0 = Time.get_ticks_msec()
	var k := HoodKit.on(vis) if vis else null
	if k and not k.bare: k.drop()
	if sheets.is_empty(): _collect()
	_work = []
	for h in _queue: _press(Crumple.Blow.of(h), sheets)
	_queue = []
	if _live and not tame:
		_new = state
		_more = true
	else:
		_new = Crash.state(hits, spec.id)
		_cuts()
	_work.reverse()      # se saca por el final


func _cuts() -> void:
	for q in [["front", _new.front], ["rear", _new.rear], ["hood", _new.hood], ["mirror0", _new.mirror[0]], ["mirror1", _new.mirror[1]]]:
		if int(q[1]) > 0 and _was(q[0]) == 0:
			_work.append([1, q[0], _planes(q[0])])
	for i in 4: if int(_new.lamp[i]) > int(state.lamp[i]): _work.append([2, i, _planes("lamp%d" % i)])
	for i in 4: if int(_new.pane[i]) > int(state.pane[i]): _work.append([3, i, _new.pane[i]])


func _was(k: String) -> int: return int(state.mirror[int(k)]) if k.is_valid_int() else (int(state.mirror[int(k.right(1))]) if k.begins_with("mirror") else int(state[k]))


func _press(b: Crumple.Blow, on_: Array) -> void:
	for s: Crumple.Sheet in on_: if Crumple.touches(s, b): _work.append([4, s, b])


func _crunch(budget: int) -> void:
	var t := Time.get_ticks_usec()
	while not _work.is_empty():
		var q: Array = _work.pop_back()
		match int(q[0]):
			0: Crumple.press(q[1], q[2], q[3], _axles, _half)
			1: _sever(q[1], q[2])
			2: _blind(q[1], q[2])
			3: _smash(q[1], q[2])
			5: Crumple.open(q[1])
			4:
				Crumple.open(q[1])
				var w := Crumple.reach(q[1], q[2])
				for c in range(w.x, w.y): _work.append([0, q[1], q[2], c])
		if Time.get_ticks_usec() - t > budget: return


## Todo lo que se puede abollar, con su material
func _collect() -> void:
	var list := []
	if vis and not vis.solid_far:
		for r: Node in [vis.model, vis.kit, vis.rparts]:
			if r == null: continue
			for m: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
				if m.is_queued_for_deletion() or m.mesh == null or not m.visible: continue
				if String(m.name) in ["SteeringWheel", "PedalAccel", "PedalBrake", "Wipers"]: continue
				list.append(m)
	for m: MeshInstance3D in list:
		var tr := WreckVisual._to_car(m, vis)
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			var s := Crumple.sheet(m, i, tr, src.resource_name if src else "")
			s.mat = m.material_override if m.material_override else m.get_surface_override_material(i)
			s.paint = s.mat is ShaderMaterial and not s.key == "Glass"
			s.kind = 1 if s.key in LAMPS else 0
			if m.has_meta("wing"): s.key = "wing"
			sheets.append(s)
	if far and far.body_mesh.mesh:
		var s := Crumple.sheet(far.body_mesh, 0, Transform3D.IDENTITY, "lite")
		s.mat = far.mat
		s.kind = 2
		s.paint = true
		sheets.append(s)


## Región de cada pieza, con la forma de fábrica: planos con la normal hacia fuera
func _planes(k: String) -> Array:
	var fb: Array = _pan.fb
	var rb: Array = _pan.rb
	match k:
		"front": return [Plane(Vector3(0, 0, 1), float(fb[0])), Plane(Vector3(0, 1, 0), float(fb[1]))]
		"rear": return [Plane(Vector3(0, 0, -1), -float(rb[0])), Plane(Vector3(0, 1, 0), float(rb[1]))]
		"lamp0": return [Plane(Vector3(1, 0, 0), 0.0), Plane(Vector3(0, 0, 1), 0.0)]
		"lamp1": return [Plane(Vector3(-1, 0, 0), 0.0), Plane(Vector3(0, 0, 1), 0.0)]
		"lamp2": return [Plane(Vector3(1, 0, 0), 0.0), Plane(Vector3(0, 0, -1), 0.0)]
		"lamp3": return [Plane(Vector3(-1, 0, 0), 0.0), Plane(Vector3(0, 0, -1), 0.0)]
		"hood":
			var h: Array = _pan.h
			var pts := PackedVector2Array()
			for i in range(0, h.size(), 2):
				pts.append(Vector2(maxf(0.0, h[i]), h[i + 1]))
				pts.append(Vector2(-maxf(0.0, h[i]), h[i + 1]))
			pts = Geometry2D.convex_hull(pts)
			var r := [Plane(Vector3(0, -1, 0), -(float(_pan.hy) - 0.01))]
			var mid := Vector2.ZERO
			var z0 := 9.0
			var z1 := -9.0
			for q in pts:
				mid += q / pts.size()
				z0 = minf(z0, q.y)
				z1 = maxf(z1, q.y)
			r.append_array([Plane(Vector3(0, 0, 1), z1), Plane(Vector3(0, 0, -1), -z0)])      # sobran, pero dicen de dónde a dónde mirar
			for i in pts.size() - 1:
				var e := pts[i + 1] - pts[i]
				if e.length() < 0.004: continue
				var n := Vector2(e.y, -e.x).normalized()
				if n.dot(pts[i] - mid) < 0.0: n = -n
				r.append(Plane(Vector3(n.x, 0, n.y), n.dot(pts[i])))
			return r
		"mirror0", "mirror1":
			var s := -1.0 if k == "mirror0" else 1.0
			var m: Array = _pan.mir
			var x := _flank(float(m[0]), float(m[1]))
			return [Plane(Vector3(-s, 0, 0), -x), Plane(Vector3(0, 0, 1), float(m[0]) + 0.24), Plane(Vector3(0, 0, -1), 0.24 - float(m[0])), Plane(Vector3(0, 1, 0), float(m[1]) + 0.22), Plane(Vector3(0, -1, 0), 0.22 - float(m[1]))]
	return []


## Hasta dónde llega el costado a la altura del espejo: lo que sobresale de ahí es el espejo
func _flank(z: float, y: float) -> float:
	var x := 0.0
	var a: PackedVector3Array
	if far and far.body_mesh.mesh: a = Crumple.read(far.body_mesh.mesh, 0).a[Mesh.ARRAY_VERTEX]
	else:
		for s: Crumple.Sheet in sheets: if s.key == "Paint 1 Carmine": a.append_array(s.v0 if s.ready else s.to * (s.src.a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	for p in a: if absf(p.z - z) < 0.45 and p.y < y - 0.14 and p.y > y - 0.34: x = maxf(x, absf(p.x))
	return maxf(x + 0.012, float(_pan.W) * 0.80)


## Separa una pieza del resto
func _sever(k: String, planes: Array) -> void:
	for s: Crumple.Sheet in sheets.duplicate():
		if s.part != "" or s.key == "wing": continue
		if not s.box.grow(0.02).intersects(_hull(planes)): continue
		Crumple.open(s)
		var q := Crumple.cut(s, planes)
		if q == null: continue
		q.part = k
		sheets.append(q)


static func _hull(planes: Array) -> AABB:
	var a := Vector3(-3, -1, -6)
	var b := Vector3(3, 4, 6)
	for q: Plane in planes:
		for i in 3:
			if q.normal[i] > 0.999: b[i] = minf(b[i], q.d)
			elif q.normal[i] < -0.999: a[i] = maxf(a[i], -q.d)
	return AABB(a, (b - a).max(Vector3.ONE * 0.001))


## Un faro roto: el cristal fuera y dentro, negro
func _blind(i: int, planes: Array) -> void:
	for s: Crumple.Sheet in sheets.duplicate():
		if s.kind == 2:
			Crumple.open(s)
			Crumple.tint(s, 0.5 if i < 2 else 0.3, 0.7 if i < 2 else 0.5, planes, Color(0.16, 0.16, 0.17, 0.2))
		elif s.kind == 1 or s.key in LENSES:
			if s.mat == _dead: continue
			Crumple.open(s)
			var q := Crumple.cut(s, planes)
			if q == null or s.key in LENSES: continue
			q.mat = _dead
			q.key = "muerto"
			q.kind = 0
			sheets.append(q)


## En la versión de lejos un cristal rajado se ve blanquecino y uno roto, negro
func _smash(i: int, lv: int) -> void:
	var mid := (float(_pan.ws[0]) + float(_pan.ws[1])) * 0.5
	var pl: Array = [[Plane(Vector3(0, 0, 1), mid - 0.2)], [Plane(Vector3(0, 0, -1), -mid - 0.4)], [Plane(Vector3(1, 0, 0), -0.45), Plane(Vector3(0, 0, -1), -float(_pan.ws[0]) - 0.35), Plane(Vector3(0, 0, 1), float(_pan.ws[1]))], [Plane(Vector3(-1, 0, 0), -0.45), Plane(Vector3(0, 0, -1), -float(_pan.ws[0]) - 0.35), Plane(Vector3(0, 0, 1), float(_pan.ws[1]))]][i]
	for s: Crumple.Sheet in sheets:
		if s.kind != 2: continue
		Crumple.open(s)
		Crumple.tint(s, 0.7, 0.9, pl, Color(0.52, 0.56, 0.56, 0.79) if lv == 1 else Color(0.10, 0.10, 0.10, 0.2))


# --- A la vista ---------------------------------------------------------------------------------------------------------------
func _finish() -> void:
	var live := _live and not tame
	_live = false
	if live: set_meta("late", get_meta("late", []) + [Time.get_ticks_msec() - _t0])      # para las pruebas: lo que tarda en verse
	# una malla con varias superficies se cambia entera por sus trozos
	var touched := {}
	for s: Crumple.Sheet in sheets: if s.dirty and s.from: touched[s.from] = true
	for m: MeshInstance3D in touched: if m.visible:
		m.visible = false
		_shown.append(m)
	for s: Crumple.Sheet in sheets:
		if s.from and not s.from in _shown: continue
		if s.node == null or s.dirty: _draw(s)
	for k in ["front", "rear", "hood", "mirror0", "mirror1"]:
		var a := _was(k)
		var b := int(_new.mirror[int(k.right(1))]) if k.begins_with("mirror") else int(_new[k])
		if b == a: continue
		if a == 0: _hang(k)
		if b == 2: _fall(k, live)
	if int(_new.wing) > int(state.wing) and vis and vis.kit: _wing(int(_new.wing), live)
	var lamps: bool = _new.lamp != state.lamp
	var panes: bool = _new.pane != state.pane
	state = _new
	if panes: _panes(state)
	if lamps and vis: vis.dim(state.lamp)
	if parts.is_empty() and _queue.is_empty() and not _more: set_process(false)


func _draw(s: Crumple.Sheet) -> void:
	if s.node == null:
		s.node = MeshInstance3D.new()
		var f := s.from
		s.node.layers = f.layers
		s.node.gi_mode = f.gi_mode
		s.node.cast_shadow = f.cast_shadow
		s.node.visibility_range_begin = f.visibility_range_begin
		s.node.visibility_range_end = f.visibility_range_end
		s.node.set_meta("part", String(f.name))
		s.node.name = "Abollado"
		f.get_parent().add_child(s.node)
		s.node.transform = f.transform
	s.node.mesh = Crumple.build(s) if s.ready else Crumple.plain(s)
	if s.node.mesh.get_surface_count() > 0: s.node.set_surface_override_material(0, s.mat)
	s.node.visible = s.node.mesh.get_surface_count() > 0


func _panes(st: Dictionary) -> void:
	if vis == null or vis.glass_mat == null: return
	for i in 4:
		var c: Vector3 = st.pane_at[i]
		vis.glass_mat.set_shader_parameter("crack%d" % i, Vector4(c.x, c.y, c.z, float(st.pane[i])))
	vis.glass_mat.set_shader_parameter("cracked", st.pane.any(func(x: int) -> bool: return x > 0))
	if _pan.has("ws"): vis.glass_mat.set_shader_parameter("mid_z", (float(_pan.ws[0]) + float(_pan.ws[1])) * 0.5)


# --- Piezas que se sueltan -------------------------------------------------------------------------------------------------------
func _of(k: String) -> Array: return sheets.filter(func(s: Crumple.Sheet) -> bool: return s.part == k)


## Pasa una pieza a su bisagra: el parachoques cuelga de un lado, el capó se entreabre
func _hang(k: String) -> void:
	var l := _of(k)
	if l.is_empty(): return      # hay coches sin parachoques o sin espejos
	var piv := Node3D.new()
	var at := Vector3.ZERO
	var side := 1.0
	var bx := AABB()
	for i in l.size(): bx = l[i].box if i == 0 else bx.merge(l[i].box)
	match k:
		"front", "rear":
			side = -float(_new.turn[0 if k == "front" else 1])      # se suelta por donde ha recibido
			if side == 0.0: side = 1.0
			at = Vector3(side * (bx.size.x * 0.5 - 0.10), bx.end.y - 0.06, bx.end.z - 0.05 if k == "front" else bx.position.z + 0.05)
		"hood": at = Vector3(0, bx.end.y - 0.02, bx.end.z)
		_: at = bx.get_center()
	piv.position = at
	piv.set_meta("side", side)
	piv.set_meta("seed", absf(fposmod(at.x * 13.7 + at.z * 5.1, 1.0)))
	root.add_child(piv)
	for s: Crumple.Sheet in l:
		if s.node == null: _draw(s)
		s.node.reparent(piv, false)
		s.node.transform = Transform3D(Basis.IDENTITY, -at) * s.to
	parts[k] = piv
	_fill(k)
	_pose(k, 0.0, 0.0)


func _pose(k: String, v: float, t: float) -> void:
	var p: Node3D = parts[k]
	var sd: float = p.get_meta("seed")
	var side: float = p.get_meta("side")
	match k:
		"front", "rear":
			var j := sin(t * (17.0 + sd * 6.0)) * minf(1.0, v / 25.0) * 0.022
			var out := -1.0 if k == "front" else 1.0
			p.rotation = Vector3(0.05 * out, -side * out * (0.05 + j), side * (0.085 + sd * 0.04 + j))
		"hood": p.rotation.x = -(0.05 + sd * 0.03 + clampf((v - 8.0) / 60.0, 0.0, 1.0) * (0.10 + 0.05 * sin(t * 21.0) + 0.02 * sin(t * 47.0)))
		"wing": p.rotation = Vector3(0.10, 0.03 * side, side * (0.10 + 0.012 * sin(t * 23.0) * minf(1.0, v / 20.0)))


func _swing(dt: float) -> void:
	var v := body.linear_velocity.length()
	var t := Time.get_ticks_msec() * 0.001
	for k in parts: _pose(k, v, t)
	if tame or not parts.has("hood") or not body is Car or body is RemoteCar: return
	_hood_t = _hood_t + dt if (body as Car).speed > 42.0 else 0.0
	if _hood_t > 2.5:      # el aire acaba arrancándolo
		_hood_t = 0.0
		var h: Array = _pan.h
		(body as Car).dent([0.0, float(_pan.hy) + 0.1, float(h[1]) * 0.5 + _axles.x * 0.5, 0.0, 0.0, 1.0, 0.0, 0.2, 0.0, Crash.HOOD[1], 0.0])


## Cae al suelo y se queda por ahí
func _fall(k: String, live: bool) -> void:
	if not parts.has(k): return
	var l := _of(k)
	var piv: Node3D = parts[k]
	parts.erase(k)
	var b := Bits.of(body) if live else null
	if b and l.size() > 0:
		var show: Array = l.filter(func(s: Crumple.Sheet) -> bool: return s.kind != 2)
		if show.is_empty(): show = l
		b.part(self, show, piv.transform * Transform3D(Basis.IDENTITY, -piv.position), {"front": 6.0, "rear": 6.0, "hood": 13.0}.get(k, 1.2))
		_noise("pieza", piv.position, 0.8)
	for s: Crumple.Sheet in l: sheets.erase(s)
	piv.queue_free()


## El alerón añadido, entero
func _wing(lv: int, live: bool) -> void:
	var l: Array = sheets.filter(func(s: Crumple.Sheet) -> bool: return s.key == "wing")
	if l.is_empty(): return
	if not parts.has("wing"):
		for s: Crumple.Sheet in l:
			s.part = "wing"
			if s.node == null:
				_draw(s)
				if not s.from in _shown:
					s.from.visible = false
					_shown.append(s.from)
		_hang("wing")
	if lv == 2: _fall("wing", live)


## Lo que queda a la vista al faltar una pieza: la traviesa del parachoques, el radiador y el vano del motor
func _fill(k: String) -> void:
	if k not in ["front", "rear", "hood"] or _pan.is_empty(): return
	var W := float(_pan.W)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := func(c: Vector3, h: Vector3, g: float) -> void:
		var m := BoxMesh.new()
		m.size = h * 2.0
		var a := m.get_mesh_arrays()
		for i: int in a[Mesh.ARRAY_INDEX]:
			st.set_color(Color(g, g, g))
			st.set_normal(a[Mesh.ARRAY_NORMAL][i])
			st.add_vertex(a[Mesh.ARRAY_VERTEX][i] + c)
	if k == "hood":
		if vis and vis._is_player and not vis.lite and not Settings.is_web() and vis.model:
			_engine = HoodKit.lay(vis, spec)
			return
		var a := 9.0
		var b := -9.0
		var x := 0.0
		for i in range(0, _pan.h.size(), 2):
			x = maxf(x, _pan.h[i])
			a = minf(a, _pan.h[i + 1])
			b = maxf(b, _pan.h[i + 1])
		var y := float(_pan.hy)
		var c := b      # el mamparo va por delante de los pedales, y de ahí al parabrisas, la chapa de la torpedo
		if vis and vis.model:
			var ped: Node3D = vis.model.find_child("PedalAccel", true, false)
			if ped is MeshInstance3D: c = clampf((WreckVisual._to_car(ped, vis) * (ped as MeshInstance3D).get_aabb()).position.z - 0.06, lerpf(a, b, 0.45), b)
		box.call(Vector3(0, y - 0.34, (a + c) * 0.5 + 0.08), Vector3(x * 0.92, 0.03, (c - a) * 0.5 - 0.08), 0.10)
		var up := PackedFloat32Array()      # a qué altura iba el capó, del mamparo al parabrisas
		up.resize(7)
		up.fill(y)
		for s: Crumple.Sheet in _of("hood"): for p: Vector3 in s.v0: if p.z > c - 0.05 and absf(p.x) < x * 0.6:
			var i := clampi(roundi((p.z - c) / maxf(0.03, b - c) * 6.0), 0, 6)
			up[i] = maxf(up[i], p.y)
		for i in range(1, 7): if up[i] <= y: up[i] = up[i - 1]
		box.call(Vector3(0, (up[0] - 0.05 + y - 0.37) * 0.5, c), Vector3(x * 0.98, (up[0] - 0.05 - y + 0.37) * 0.5, 0.012), 0.09)
		if b - c > 0.03: for i in 6:
			var z0 := lerpf(c, b + 0.03, i / 6.0)
			var z1 := lerpf(c, b + 0.03, (i + 1) / 6.0)
			var q0 := [Vector3(-x, up[i] - 0.05, z0), Vector3(x, up[i] - 0.05, z0), Vector3(x, up[i + 1] - 0.05, z1), Vector3(-x, up[i + 1] - 0.05, z1)]
			var nn: Vector3 = (q0[3] - q0[0]).cross(q0[1] - q0[0]).normalized()
			for j: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(0.11, 0.11, 0.11))
				st.set_normal(nn)
				st.add_vertex(q0[j])
		b = c
		box.call(Vector3(0, y - 0.20, lerpf(a, b, 0.60)), Vector3(0.21, 0.13, 0.24), 0.30)
		box.call(Vector3(0, y - 0.06, lerpf(a, b, 0.60)), Vector3(0.13, 0.03, 0.20), 0.55)
		box.call(Vector3(x * 0.62, y - 0.17, lerpf(a, b, 0.72)), Vector3(0.11, 0.09, 0.08), 0.16)
		box.call(Vector3(-x * 0.62, y - 0.17, lerpf(a, b, 0.66)), Vector3(0.12, 0.08, 0.13), 0.13)
	else:
		var f := k == "front"
		var z := float(_pan.bz[0 if f else 1])
		var s := 1.0 if f else -1.0
		box.call(Vector3(0, 0.44, z + s * 0.24), Vector3(W * 0.52, 0.045, 0.03), 0.30)
		for x in [-W * 0.40, W * 0.40]: box.call(Vector3(x, 0.44, z + s * 0.36), Vector3(0.04, 0.04, 0.09), 0.24)
		box.call(Vector3(0, 0.40, z + s * 0.46), Vector3(W * 0.56, 0.17, 0.012), 0.04)
		if f: box.call(Vector3(0, 0.40, z + s * 0.41), Vector3(W * 0.40, 0.13, 0.02), 0.14)
	var q := MeshInstance3D.new()
	q.mesh = st.commit()
	q.material_override = _metal()
	q.set_meta("part", "Vano")
	root.add_child(q)
	_bay.append(q)
	var sh := Crumple.sheet(q, 0, Transform3D.IDENTITY, "vano")
	sh.mat = q.material_override
	Crumple.open(sh)
	for h in hits:
		var bl := Crumple.Blow.of(h)
		var w := Crumple.reach(sh, bl)
		for c in range(w.x, w.y): Crumple.press(sh, bl, c, _axles, _half)
	q.visible = false
	_shown.append(q)
	sheets.append(sh)
	_draw(sh)
	sh.node.visibility_range_end = 60.0


static var _iron: StandardMaterial3D
static func _metal() -> StandardMaterial3D:
	if _iron == null:
		_iron = StandardMaterial3D.new()
		_iron.vertex_color_use_as_albedo = true
		_iron.vertex_color_is_srgb = true
		_iron.roughness = 0.62
		_iron.metallic = 0.45
	return _iron


func _init() -> void:
	_dead = StandardMaterial3D.new()
	_dead.albedo_color = Color(0.018, 0.018, 0.02)
	_dead.roughness = 0.5
	_dead.metallic = 0.3
	_dead.cull_mode = BaseMaterial3D.CULL_DISABLED


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _noise(what: String, at: Vector3, k: float) -> void:
	var a: CarAudio = (body as Car).audio if body is Car else null
	if a: a.smash(what, at, k)
