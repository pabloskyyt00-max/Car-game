class_name People
extends Node3D
## Gente por las aceras: pasean alrededor de las manzanas y por el paseo marítimo, charlan en corrillos y se apartan de un
## salto si un coche se sube a la acera. Nunca pisan la calzada ni se les puede atropellar.
## Todos se dibujan con cuatro mallas instanciadas; el paso se calcula en el sombreador.
const FAR := 175.0
const LINE := 2.8             ## por dónde se pasea, desde el bordillo
const GARAGE := Vector2i(6, 4)
const PLAZAS := [Vector2i(4, 4), Vector2i(2, 2), Vector2i(9, 6)]
enum { WALK, STAND }
const TOPS := [Color(0.62, 0.10, 0.09), Color(0.08, 0.16, 0.34), Color(0.75, 0.73, 0.68), Color(0.10, 0.10, 0.11), Color(0.18, 0.30, 0.20), Color(0.66, 0.44, 0.10), Color(0.30, 0.42, 0.56), Color(0.45, 0.20, 0.32), Color(0.38, 0.36, 0.33), Color(0.80, 0.40, 0.22)]
var world: OpenWorld
var player: VehicleBody
var others: Array = []        ## más coches de los que apartarse
var me: Node3D                ## tú, a pie (nada si vas al volante)
var goal := 30
var folk: Array[Person] = []
var blocks: Array = []        ## [rectángulo exterior de la manzana, sin calzada alrededor]
var rain := 0.0               ## con lluvia sacan el paraguas
var shut := {}                ## manzanas por las que ahora no se pasea (hay una quedada en medio)
var hits := 0                 ## contactos con un coche (debe quedarse en cero)
var _mm: Array[MultiMesh] = []
var _boxes: Array[MultiMeshInstance3D] = []
var _fine: Array[MultiMesh] = []      ## los mismos, con la malla buena, para quien está al lado
var _fine_box: Array[MultiMeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _y0 := 0.0                ## cota de la ciudad: y = _y0 + _yk · z
var _yk := 0.0


class Person:
	var block := -1
	var s := 0.0               # avance por el contorno de la manzana
	var dir := 1
	var inset := 2.8           # metros desde el bordillo
	var speed := 1.3
	var state := WALK
	var pos := Vector3.ZERO
	var home := Vector3.ZERO   # sitio de quien está de público
	var yaw := 0.0
	var base := 0.0            # cota de la calzada junto a la que está el público
	var face := 0.0            # hacia dónde mira estando parado
	var phase := 0.0
	var gait := 0.0            # 0 quieto, 1 andando, 2 corriendo
	var dry := true            # lleva paraguas para cuando llueva
	var usual := 0             # postura cuando no llueve
	var pose := 0              # 0 normal, 1 con paraguas, 2 mirando el móvil, 3 animando
	var kind := 0
	var body := 0              # cuerpo de cerca (hay seis; de lejos se ven cuatro)
	var near := false          # se está dibujando con la malla buena
	var talk := Vector3.INF    # hablando con alguien que está aquí: se para y le mira
	var who := {}              # nombre y carácter, desde la primera vez que se le habla
	var size := 1.0
	var col := Color.WHITE
	var look := 0.0            # colores del pantalón y del pelo, empaquetados
	var off := Vector3.ZERO    # cuánto se ha apartado de su camino
	var fright := 0.0
	var fixed := false         # público de una carrera o de una quedada
	var tag := 0               # 0 paseante, 1 carrera, 2 quedada
	var joy := 0.0             # segundos que le quedan de entusiasmo
	var hail := 0.0            # segundos que le quedan de saludar o de volverse a mirar
	var to := Vector3.ZERO     # a quién
	var waves := false
	var grounded := true
	var walk := Vector3.INF    # adonde va andando quien sube o baja de un coche


func setup(w: OpenWorld, p: VehicleBody, seed_ := 0) -> void:
	world = w
	player = p
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if seed_ != 0: _rng.seed = seed_ + 77
	else: _rng.randomize()
	_find_blocks()
	for k in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _body(k)
		mm.mesh.surface_set_material(0, Track._shader("person", {"shoulder": (0.172 if k == 1 else 0.198) * 1.02}))
		mm.instance_count = 40
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)
		_boxes.append(mi)
		_mm.append(mm)
	for k in 6:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = close_mesh(k)
		mm.instance_count = 8
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)
		_fine_box.append(mi)
		_fine.append(mm)
	Settings.changed.connect(apply_quality)
	apply_quality()


func apply_quality() -> void:
	goal = 12 if Lite.on() else (22 if Settings.is_mobile() or Settings.is_web() else 34 + 14 * int(Settings.data.quality >= 2))
	for c in _boxes + _fine_box: c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Lite.on() else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Las manzanas salen de los cruces de la red: el hueco entre cuatro calles
func _find_blocks() -> void:
	var nd := world.net.nodes
	if not nd.has("c0_0"): return
	var xs := []
	var zs := []
	while nd.has("c%d_0" % xs.size()): xs.append((nd["c%d_0" % xs.size()] as Vector3).x)
	while nd.has("c0_%d" % zs.size()): zs.append((nd["c0_%d" % zs.size()] as Vector3).z)
	var a: Vector3 = nd.c0_0
	var b: Vector3 = nd["c0_%d" % (zs.size() - 1)]
	_yk = (b.y - a.y) / (b.z - a.z)
	_y0 = a.y - _yk * a.z + 0.14
	var wide := func(p: String, q: String) -> float:
		for e in world.net.edges: if e.a == p and e.b == q or e.a == q and e.b == p: return e.hw
		return -1.0
	var joined := {}
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			if joined.has(Vector2i(i, j)): continue
			var i1 := i + 1
			var j1 := j + 1
			# donde falta una calle, la manzana sigue (el parque)
			while i1 < xs.size() - 1 and wide.call("c%d_%d" % [i1, j], "c%d_%d" % [i1, j + 1]) < 0.0: i1 += 1
			while j1 < zs.size() - 1 and wide.call("c%d_%d" % [i, j1], "c%d_%d" % [i + 1, j1]) < 0.0: j1 += 1
			for x in range(i, i1): for z in range(j, j1): joined[Vector2i(x, z)] = true
			var l: float = wide.call("c%d_%d" % [i, j], "c%d_%d" % [i, j + 1])
			var r: float = wide.call("c%d_%d" % [i1, j], "c%d_%d" % [i1, j + 1])
			var t: float = wide.call("c%d_%d" % [i, j], "c%d_%d" % [i + 1, j])
			var u: float = wide.call("c%d_%d" % [i, j1], "c%d_%d" % [i + 1, j1])
			var box := Rect2(xs[i] + l, zs[j] + t, xs[i1] - r - xs[i] - l, zs[j1] - u - zs[j] - t)
			if Vector2i(i, j) == GARAGE: continue      # por ahí salen los coches
			blocks.append([box, false])
			var m := box.get_center()
			var plaza := Vector2i(i, j) in PLAZAS
			if not plaza and i1 == i + 1: continue
			# por dentro del parque y de las plazas se pasea alrededor de cada parterre
			var gap := 8.0 if plaza else 4.0
			var rim := box.size * 0.5 - (Vector2(9.8, 9.8) if plaza else Vector2(5, 5))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var bed := Rect2(m + Vector2(sx, sz) * gap, Vector2.ZERO).expand(m + Vector2(sx, sz) * rim)
					blocks.append([bed.grow(5.0), true])
	var last: float = zs[-1]
	blocks.append([Rect2(xs[0] - 8.0, last + 8.0, xs[-1] - xs[0] + 16.0, 13.0), true])


func ground_y(z: float) -> float:
	return _y0 + _yk * z


## Punto y rumbo del contorno de una manzana, a tantos metros del bordillo. «s» se mide siempre por la misma línea.
func _around(b: Rect2, s: float, inset: float) -> Array:
	var ref := b.grow(-LINE)
	var r := b.grow(-inset)
	s = fposmod(s, 2.0 * (ref.size.x + ref.size.y))
	if s < ref.size.x: return [Vector2(lerpf(r.position.x, r.end.x, s / ref.size.x), r.position.y), Vector2(1, 0)]
	s -= ref.size.x
	if s < ref.size.y: return [Vector2(r.end.x, lerpf(r.position.y, r.end.y, s / ref.size.y)), Vector2(0, 1)]
	s -= ref.size.y
	if s < ref.size.x: return [Vector2(lerpf(r.end.x, r.position.x, s / ref.size.x), r.end.y), Vector2(-1, 0)]
	s -= ref.size.x
	return [Vector2(r.position.x, lerpf(r.end.y, r.position.y, s / ref.size.y)), Vector2(0, -1)]


## Manzana en cuya acera está un punto (o la más cercana), o -1
func block_at(p: Vector3, whole := false) -> int:
	var best := -1
	var bd := 60.0
	for i in blocks.size():
		if whole and blocks[i][1]: continue
		var r: Rect2 = blocks[i][0]
		var c := r.grow(-LINE)
		var q := Vector2(p.x, p.z)
		var d := absf(maxf(maxf(c.position.x - q.x, q.x - c.end.x), maxf(c.position.y - q.y, q.y - c.end.y)))
		if d < bd:
			bd = d
			best = i
	return best


## Avance por el contorno de una manzana del punto más cercano a otro
func along(b: int, p: Vector3) -> float:
	var r: Rect2 = (blocks[b][0] as Rect2).grow(-LINE)
	var x := clampf(p.x - r.position.x, 0.0, r.size.x)
	var z := clampf(p.z - r.position.y, 0.0, r.size.y)
	var d := [z, r.size.x - x, r.size.y - z, x]
	match d.find(d.min()):
		0: return x
		1: return r.size.x + z
		2: return r.size.x + r.size.y + r.size.x - x
	return 2.0 * r.size.x + r.size.y + r.size.y - z


## Alguien se queda esperando donde está, y luego sigue su camino
func pin(w: Person) -> void:
	if w.fixed: return
	w.fixed = true
	w.home = w.pos
	w.base = w.pos.y
	w.face = w.yaw
	w.state = STAND
	w.tag = 5


func unpin(w: Person) -> void:
	if w.tag != 5: return
	w.fixed = false
	w.tag = 0
	w.state = WALK
	w.off = Vector3.ZERO
	w.inset = LINE
	if w.block >= 0: w.s = along(w.block, w.pos)


func center() -> Vector3: return me.global_position if me else player.global_position


func _spawn(anywhere: bool) -> void:
	if blocks.is_empty(): return
	var p := center()
	var a := _rng.randf() * TAU
	var d := _rng.randf_range(18.0 if anywhere else 45.0, 150.0)
	if me == null and player.speed > 8.0 and _rng.randf() < 0.7:
		var f := player.linear_velocity
		a = atan2(f.z, f.x) + _rng.randf_range(-0.5, 0.5)
		d = _rng.randf_range(90.0, 165.0)
	var at := Vector2(p.x + cos(a) * d, p.z + sin(a) * d)
	var best := 40.0
	var k := -1
	for i in blocks.size():
		var b: Rect2 = blocks[i][0]
		var q := Vector2(clampf(at.x, b.position.x, b.end.x), clampf(at.y, b.position.y, b.end.y))
		var dd := q.distance_to(at)
		if dd < best:
			best = dd
			k = i
	if k < 0 or shut.has(k): return
	var box: Rect2 = blocks[k][0].grow(-LINE)
	# la cara de la manzana que queda más cerca
	var u := [at.y - box.position.y, box.end.x - at.x, box.end.y - at.y, at.x - box.position.x]
	var side := 0
	for i in 4: if absf(u[i]) < absf(u[side]): side = i
	var s: float = [clampf(at.x - box.position.x, 0, box.size.x), box.size.x + clampf(at.y - box.position.y, 0, box.size.y), box.size.x + box.size.y + clampf(box.end.x - at.x, 0, box.size.x), 2.0 * box.size.x + box.size.y + clampf(box.end.y - at.y, 0, box.size.y)][side]
	var n := 1
	var stand := _rng.randf() < 0.28
	if stand and _rng.randf() < 0.75: n = 2 + int(_rng.randf() < 0.3)
	if stand:      # nada de corrillos en los chaflanes
		var len_ := box.size.x if side % 2 == 0 else box.size.y
		var from := s - [0.0, box.size.x, box.size.x + box.size.y, 2.0 * box.size.x + box.size.y][side] as float
		s += clampf(from, 7.0, len_ - 8.0) - from
	var first: Person = null
	for i in n:
		var w := _person()
		w.block = k
		w.s = s
		if stand:
			w.state = STAND
			w.inset = _rng.randf_range(1.15, 1.5) + (0.55 if i == 2 else 0.0)
			w.usual = 2 if n == 1 else 0
			w.s = s + [0.0, 0.95, 0.5][i]
		else:
			w.dir = 1 if _rng.randf() < 0.5 else -1
			w.inset = (3.15 if w.dir > 0 else 2.62) + _rng.randf_range(-0.1, 0.1)
			w.speed = _rng.randf_range(1.05, 1.6)
			w.phase = _rng.randf() * TAU
		_cover(w)
		_put(w)
		if i == 0:
			first = w
			var dist := w.pos.distance_to(p)
			if me and dist < 14.0: return
			if not anywhere and (dist < 40.0 or dist < 120.0 and _seen(w.pos)): return
			for o in folk: if o.pos.distance_squared_to(w.pos) < 6.0: return
			if dist < 7.0: return      # nunca encima de tu coche ni de otro
			for c in others: if is_instance_valid(c) and c.global_position.distance_squared_to(w.pos) < 49.0: return
		if stand:
			var c: Vector3 = first.pos if i > 0 else w.pos + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
			var to := c - w.pos
			w.yaw = atan2(-to.x, -to.z)
			w.face = w.yaw
			if i == 1:
				var back := w.pos - first.pos
				first.yaw = atan2(-back.x, -back.z)
				first.face = first.yaw
		folk.append(w)


func _person() -> Person:
	var w := Person.new()
	w.kind = _rng.randi() % 4
	w.body = w.kind
	if w.kind < 2 and _rng.randf() < 0.45: w.body = 5 if w.kind == 0 else 4
	w.size = _rng.randf_range(0.93, 1.04) * (0.95 if w.kind == 1 else 1.0)
	w.col = TOPS[_rng.randi() % TOPS.size()]
	w.col = w.col.lightened(_rng.randf() * 0.12)
	w.col.a = _rng.randf()      # tono de piel
	w.dry = _rng.randf() < 0.8
	w.look = float(_rng.randi() % 6) + 8.0 * float(4 if w.body == 5 else _rng.randi() % 5)
	return w


func _cover(w: Person) -> void:
	w.pose = 9 if w.hail > 0.0 and w.waves else 1 if rain > 0.12 and w.dry and (w.usual != 3 or w.look > 20.0) else (3 if w.joy > 0.0 else w.usual)


func _seen(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(p + Vector3.UP)


func _put(w: Person) -> void:
	if w.fixed:
		w.pos = w.home + w.off
		return
	var q := _around(blocks[w.block][0], w.s, w.inset)
	var at: Vector2 = q[0]
	w.pos = Vector3(at.x, ground_y(at.y), at.y) + w.off
	if w.state == WALK:
		var f: Vector2 = q[1] * w.dir
		var y := atan2(-f.x, -f.y)
		w.yaw = y if w.gait == 0.0 else rotate_toward(w.yaw, y, 0.08)


## Llena los alrededores de golpe (al empezar y al viajar)
func fill() -> void:
	folk = folk.filter(func(w: Person) -> bool: return w.fixed)
	for i in goal * 6:
		if _loose() >= _want(): break
		_spawn(true)


## Los de la quedada no cuentan: las aceras siguen con su gente
func _loose() -> int:
	var n := 0
	for w in folk: n += 1 if w.tag < 2 else 0
	return n


func _want() -> int:
	return int(goal * (1.0 - 0.6 * world.night) * (1.0 - 0.4 * rain))


## Público de una carrera: gente animando a los dos lados de una línea. rows = [punto, hacia dónde mira, cota de la calzada]
## En las quedadas, además, la postura.
func crowd(rows: Array, tag := 1) -> Array:
	var out := []
	for q in rows:
		var w := _person()
		w.fixed = true
		w.tag = tag
		w.state = STAND
		w.usual = int(q[3]) if q.size() > 3 else (3 if _rng.randf() < 0.65 else 0)
		_cover(w)
		w.home = q[0]
		w.base = q[2]
		w.pos = q[0]
		w.grounded = false
		w.yaw = atan2(-q[1].x, -q[1].z)
		w.face = w.yaw
		w.phase = _rng.randf() * TAU
		w.speed = _rng.randf_range(0.8, 1.25)
		folk.append(w)
		out.append(w)
	return out


func dismiss(who: Array) -> void:
	folk = folk.filter(func(w: Person) -> bool: return not w in who)


func clear_crowd(tag := 1) -> void:
	folk = folk.filter(func(w: Person) -> bool: return w.tag != tag)


## Quien esté cerca se pone a animar unos segundos
func cheer(at: Vector3, r: float, secs: float) -> int:
	var n := 0
	for w in folk:
		if not w.fixed or w.pos.distance_squared_to(at) > r * r: continue
		w.joy = maxf(w.joy, secs * (0.6 + 0.4 * float(int(w.look) % 5) / 4.0))
		n += 1
	return n


## Un bocinazo: los de cerca se vuelven, alguno se lleva un susto y alguno saluda. El público de una quedada se anima.
func hear(at: Vector3, _dir: Vector3) -> int:
	var n := 0
	for w in folk:
		if w.talk != Vector3.INF or w.walk != Vector3.INF or w.pos.distance_squared_to(at) > 484.0: continue
		n += 1
		if w.fixed:
			w.joy = maxf(w.joy, 2.5)
			continue
		var k := _rng.randf()
		w.waves = k < 0.4
		w.hail = _rng.randf_range(1.2, 2.4)
		w.to = at
	return n


## Saludas con la mano: quien te tiene delante contesta. Devuelve a la persona más cercana que ha respondido.
func greet(at: Vector3, dir: Vector3) -> Person:
	var best: Person = null
	var bd := 1e9
	for w in folk:
		var d := w.pos - at
		if w.talk != Vector3.INF or w.walk != Vector3.INF or w.fixed or d.length() > 11.0 or d.normalized().dot(dir) < 0.2: continue
		w.hail = _rng.randf_range(1.6, 2.6)
		w.to = at
		w.waves = _rng.randf() < 0.85
		if w.waves and d.length() < bd:
			bd = d.length()
			best = w
	return best


## Cierra (o vuelve a abrir) al paseo la manzana que contiene un punto
func close(at: Vector2, on: bool) -> void:
	for i in blocks.size():
		if not (blocks[i][0] as Rect2).has_point(at): continue
		if on: shut[i] = true
		else: shut.erase(i)


func _process(dt: float) -> void:
	_t -= dt
	var p := center()
	if _t < 0.0:
		_t = 0.25
		for m in _boxes + _fine_box: m.custom_aabb = AABB(p - Vector3(FAR + 60, 60, FAR + 60), Vector3(2, 0, 2) * (FAR + 60) + Vector3(0, 120, 0))
		for i in range(folk.size() - 1, -1, -1):
			var w := folk[i]
			w.joy = maxf(0.0, w.joy - 0.25)
			_cover(w)
			if shut.has(w.block) and not _seen(w.pos):
				folk.remove_at(i)
				continue
			if w.fixed:
				if not w.grounded: _settle(w)
				if w.base == INF: folk.remove_at(i)
				continue
			if w.pos.distance_squared_to(p) > FAR * FAR: folk.remove_at(i)
		if _loose() < _want(): for i in 3: _spawn(false)
	var cars := ([player] + others).filter(func(c: Variant) -> bool: return is_instance_valid(c))
	for w in folk: _live(w, dt, cars)
	_paint()


func _settle(w: Person) -> void:
	if not world.solid_at(w.pos): return
	var q := PhysicsRayQueryParameters3D.create(w.pos + Vector3(0, 12, 0), w.pos - Vector3(0, 12, 0), 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or absf(h.position.y - w.base) > 1.1:      # un terraplén, un muro: ahí no se pone nadie
		w.base = INF
		return
	w.home = h.position
	w.pos = w.home
	w.grounded = true


func _live(w: Person, dt: float, cars: Array) -> void:
	if w.talk != Vector3.INF:
		var f := w.talk - w.pos
		w.yaw = rotate_toward(w.yaw, atan2(-f.x, -f.z), dt * 5.0)
		w.gait = move_toward(w.gait, 0.0, dt * 4.0)
		w.phase = fposmod(w.phase + dt * 1.6, TAU)
		return
	if w.hail > 0.0 and w.fright <= 0.0:
		w.hail -= dt
		var f := w.to - w.pos
		w.yaw = rotate_toward(w.yaw, atan2(-f.x, -f.z), dt * 7.0)
		w.gait = move_toward(w.gait, 0.0, dt * 5.0)
		w.phase = fposmod(w.phase + dt * 1.4, TAU)
		_cover(w)
		return
	if w.walk != Vector3.INF:      # va hacia el coche, o sale de él: no se aparta
		var to := w.walk - w.home
		w.off = Vector3.ZERO
		w.home = w.home.move_toward(w.walk, 1.7 * dt)
		w.pos = w.home
		w.gait = move_toward(w.gait, 1.2, dt * 5.0)
		w.phase = fposmod(w.phase + dt * 1.7 * TAU / 1.36, TAU)
		if Vector2(to.x, to.z).length() > 0.05: w.yaw = rotate_toward(w.yaw, atan2(-to.x, -to.z), dt * 9.0)
		if to.length() < 0.05: w.walk = Vector3.INF
		return
	# ¿se le echa encima algún coche?
	var away := Vector3.ZERO
	for c in cars:
		var rel: Vector3 = w.pos - c.global_position
		if absf(rel.y) > 4.0 or rel.length_squared() > 2500.0: continue
		var v: Vector3 = c.linear_velocity
		v.y = 0.0
		rel.y = 0.0
		var v2 := v.length_squared()
		var t := clampf(rel.dot(v) / maxf(v2, 0.5), 0.0, 1.8)
		var miss := rel - v * t
		if v2 > 4.0 and miss.length() < 2.4 or rel.length() < 2.6:
			var side: Vector3 = v.normalized().cross(Vector3.UP) if v2 > 1.0 else rel.normalized()
			if side.dot(miss if miss.length() > 0.2 else rel) < 0.0: side = -side
			if not w.fixed and v2 > 1.0 and absf(side.dot(miss)) < 1.2:      # mejor hacia los portales que hacia la calzada
				var h: Vector2 = _around(blocks[w.block][0], w.s, w.inset)[1]
				var inward := Vector3(-h.y, 0, h.x)
				if side.dot(inward) < -0.3: side = -side
			away += side
	if away != Vector3.ZERO:
		w.fright = 1.6
		away = away.normalized()
		if w.off.length() < 5.0: w.off += away * 5.2 * dt
		_shift(w)
		w.yaw = rotate_toward(w.yaw, atan2(-away.x, -away.z), dt * 9.0)
		w.gait = move_toward(w.gait, 2.0, dt * 9.0)
		w.phase += dt * 5.2 * 2.2
	elif w.fright > 0.0:
		w.fright -= dt
		w.gait = move_toward(w.gait, 0.0, dt * 5.0)
	else:
		var back := w.off.length()
		if back > 0.0: w.off = w.off.move_toward(Vector3.ZERO, dt * 1.1)
		if w.state == WALK:
			w.s += w.speed * w.dir * dt
			w.phase += dt * w.speed * TAU / 1.36
			w.gait = move_toward(w.gait, w.speed / 1.35, dt * 3.0)
			_put(w)
		elif back > 0.0:
			w.yaw = rotate_toward(w.yaw, atan2(w.off.x, w.off.z), dt * 6.0) if back > 0.15 else w.yaw
			w.phase += dt * 1.1 * TAU / 1.36
			w.gait = move_toward(w.gait, 0.8 if back > 0.1 else 0.0, dt * 3.0)
			_put(w)
		else:
			w.phase += dt * (6.5 * w.speed if w.pose == 3 else 1.6)
			w.gait = move_toward(w.gait, 0.0, dt * 3.0)
			w.yaw = rotate_toward(w.yaw, w.face, dt * 4.0)
	# por si no le ha dado tiempo: el coche nunca llega a tocarle
	for c in cars:
		if w.pos.distance_squared_to(c.global_position) > 40.0: continue
		var l: Vector3 = c.to_local(w.pos)
		if absf(l.y) > 2.5: continue
		var hx := 1.42
		if absf(l.x) < hx and absf(l.z) < 2.75 + c.linear_velocity.length() * dt:
			if absf(l.x) < 0.9 and absf(l.z) < 2.2: hits += 1
			var to: Vector3 = c.to_global(Vector3(hx * (1.0 if l.x >= 0.0 else -1.0), l.y, l.z))
			to.y = w.pos.y
			w.off += to - w.pos
			_shift(w)
	w.phase = fposmod(w.phase, TAU)


## Recoloca a quien se ha apartado sin tocarle el rumbo
func _shift(w: Person) -> void:
	var y := w.yaw
	_put(w)
	w.yaw = y


func _paint() -> void:
	var buf: Array = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	var good: Array = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else center()
	var r := (8.0 if Lite.on() else 17.0) * (62.0 / clampf(cam.fov, 8.0, 100.0) if cam else 1.0)      # con teleobjetivo, desde más lejos
	var left := 4 if Lite.on() else 14
	var close: Array = []
	for w in folk:
		var d := w.pos.distance_squared_to(eye)
		if w.grounded and d < r * r * (1.25 if w.near else 1.0): close.append([d, w])
		w.near = false
	if close.size() > left: close.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for q in close.slice(0, left): q[1].near = true
	var ahead := -cam.global_basis.z if cam else Vector3.ZERO
	for w in folk:
		if not w.grounded: continue
		if Lite.on():      # en la Baja no se manda a dibujar a quien queda detrás o demasiado lejos para distinguirlo
			var to := w.pos - eye
			if to.length_squared() > 110.0 * 110.0 or to.dot(ahead) < -6.0: continue
		var c := cos(w.yaw) * w.size
		var s := sin(w.yaw) * w.size
		(good[w.body] if w.near and good[w.body].size() < 160 else buf[w.kind]).append_array([c, 0.0, s, w.pos.x, 0.0, w.size, 0.0, w.pos.y, -s, 0.0, c, w.pos.z, w.col.r, w.col.g, w.col.b, w.col.a, w.phase, w.gait, w.look, float(w.pose)])
	for k in 4:
		var n: int = mini(buf[k].size() / 20, _mm[k].instance_count)
		if n > 0:
			buf[k].resize(_mm[k].instance_count * 20)
			_mm[k].buffer = buf[k]
		_mm[k].visible_instance_count = n
		_boxes[k].visible = n > 0      # aunque no haya nadie, Godot lo manda a dibujar
	for k in 6:
		var n: int = good[k].size() / 20
		if n > 0:
			good[k].resize(160)
			_fine[k].buffer = good[k]
		_fine[k].visible_instance_count = n
		_fine_box[k].visible = n > 0


## Malla de cerca: caras, manos y ropa con arrugas. Son seis; de lejos, las dos últimas se ven como las de su clase (FAR_OF)
const FAR_OF := [0, 1, 2, 3, 1, 0]
const SHOULDER := [0.198, 0.172, 0.198, 0.190, 0.172, 0.196]
const FACE := [Vector4(0.55, 0.15, 1.0, 0), Vector4(0, 0.75, 0.62, 1), Vector4(0.30, 0.15, 1.1, 0), Vector4(0.10, 0.10, 0.95, 0), Vector4(0, 0.45, 0.70, 0.8), Vector4(0.5, 0.1, 1.15, 0)]
static var _close := {}
static func close_mesh(k: int) -> Mesh:
	if not _close.has(k):
		var sc: Node = (load("res://assets/people/p%d%s.glb" % [k, "_b" if Lite.on() else ""]) as PackedScene).instantiate()
		var m: Mesh = (sc.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		sc.free()
		if Lite.on(): m = _thin(m, 2400)
		m.surface_set_material(0, close_mat(k))
		_close[k] = m
	return _close[k]


static func close_mat(k: int) -> ShaderMaterial:
	var mt := ShaderMaterial.new()
	mt.shader = load("res://shaders/person_hi.gdshader")
	mt.set_shader_parameter("shoulder", SHOULDER[k])
	mt.set_shader_parameter("noise", load("res://assets/tex/noise.png"))
	mt.set_shader_parameter("face", FACE[k])
	return mt


# --- Cuerpo --------------------------------------------------------------------------------------------------------------
## Mallas de unos 700 triángulos. UV = (miembro, prenda): el sombreador gira cada miembro por su articulación.
## Miembros: 0 tronco, 1-2 pierna izquierda (muslo y pantorrilla), 3-4 derecha, 5-6 brazo izquierdo, 7-8 derecho, 9 paraguas, 10 cabeza
## Prendas: 0 piel, 1 arriba, 2 pantalón, 3 pelo, 4 zapatos, 5 detalle oscuro, 6 tela del paraguas
static func _body(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var girl := kind == 1
	var coat := kind == 2
	var sh := 0.172 if girl else 0.198
	var hip := 0.170 if girl else 0.160
	# tronco
	_loft(st, 0, 2, [[0.79, 0, 0.0, hip * 0.86, 0.105], [0.90, 0, 0.0, hip, 0.122], [0.98, 0, 0.0, hip * 0.96, 0.115]], 12)
	if coat: _loft(st, 0, 1, [[0.62, 0, 0.0, 0.215, 0.165], [0.80, 0, 0.0, 0.192, 0.145], [1.05, 0, 0.0, 0.158, 0.120], [1.28, 0, 0.0, 0.196, 0.135], [1.43, 0, 0.004, 0.186, 0.108], [1.50, 0, 0.012, 0.085, 0.080]], 12)
	else: _loft(st, 0, 1, [[0.93, 0, 0.0, hip * 1.04, 0.128], [1.08, 0, 0.0, 0.134 if girl else 0.158, 0.104], [1.27, 0, -0.008 if girl else 0.0, sh * 0.96, 0.132 if girl else 0.126], [1.42, 0, 0.004, sh * 0.94, 0.100], [1.485, 0, 0.012, 0.078, 0.070]], 12)
	# cuello, cabeza y pelo
	_loft(st, 0, 0, [[1.455, 0, 0.014, 0.056, 0.058], [1.565, 0, 0.004, 0.050, 0.056]], 8)
	var head := []
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		var jaw := 0.86 if i < 4 else 1.0
		head.append([1.655 + sin(a) * 0.122, 0, -0.012 - (0.010 if i < 4 else 0.0), maxf(cos(a), 0.02) * 0.078 * jaw, maxf(cos(a), 0.02) * 0.099 * jaw])
	_loft(st, 10, 0, head, 12)
	for x in [-0.079, 0.079]: _loft(st, 10, 0, [[1.625, x, 0.004, 0.006, 0.014], [1.655, x, 0.006, 0.012, 0.020], [1.685, x, 0.008, 0.006, 0.014]], 6)
	for x in [-0.031, 0.031]:
		_loft(st, 10, 5, [[1.664, x, -0.098, 0.004, 0.004], [1.671, x, -0.100, 0.0125, 0.007], [1.678, x, -0.098, 0.004, 0.004]], 6)
		_loft(st, 10, 3, [[1.690, x * 1.05, -0.099, 0.017, 0.005], [1.696, x * 1.05, -0.098, 0.015, 0.004]], 6)
	_loft(st, 10, 0, [[1.622, 0, -0.113, 0.014, 0.014], [1.640, 0, -0.112, 0.011, 0.012], [1.676, 0, -0.103, 0.006, 0.008]], 6)
	_loft(st, 10, 4, [[1.594, 0, -0.098, 0.020, 0.005], [1.599, 0, -0.099, 0.022, 0.006]], 6)
	var hair := []
	for i in 6:
		var a := -0.12 + (PI * 0.5 + 0.12) * i / 5.0
		hair.append([1.668 + sin(a) * 0.124, 0, 0.010, maxf(cos(a), 0.02) * 0.087, maxf(cos(a), 0.02) * 0.104])
	_loft(st, 10, 3, hair, 12)
	_loft(st, 10, 3, [[1.42 if girl else 1.585, 0, 0.070, 0.062 if girl else 0.050, 0.030], [1.52 if girl else 1.62, 0, 0.066, 0.078 if girl else 0.066, 0.042], [1.70, 0, 0.044, 0.084, 0.066]], 10)
	if kind == 3:      # gorra
		_loft(st, 10, 1, [[1.692, 0, 0.004, 0.091, 0.108], [1.745, 0, 0.006, 0.086, 0.102], [1.79, 0, 0.008, 0.050, 0.062], [1.80, 0, 0.008, 0.004, 0.004]], 12)
		_loft(st, 10, 1, [[1.688, 0, -0.125, 0.070, 0.062], [1.700, 0, -0.118, 0.068, 0.060]], 10)
		# mochila
		_loft(st, 0, 5, [[1.06, 0, 0.165, 0.115, 0.050], [1.10, 0, 0.175, 0.135, 0.072], [1.34, 0, 0.170, 0.130, 0.066], [1.42, 0, 0.150, 0.085, 0.035]], 10)
	for k in 2:
		var x := -1.0 if k == 0 else 1.0
		var leg := 1 + k * 2
		var arm := 5 + k * 2
		var hx := 0.084 * x
		_loft(st, leg, 2, [[0.44, hx, 0.0, 0.054, 0.058], [0.60, hx, 0.002, 0.064, 0.070], [0.80, hx, 0.002, 0.080, 0.088], [0.90, hx, 0.0, 0.080, 0.094]], 8)
		_loft(st, leg + 1, 2, [[0.09, hx, 0.010, 0.043, 0.050], [0.28, hx, 0.012, 0.050, 0.058], [0.46, hx, 0.0, 0.055, 0.059]], 8)
		_loft(st, leg + 1, 4, [[0.0, hx, -0.050, 0.044, 0.128], [0.035, hx, -0.050, 0.047, 0.132], [0.070, hx, -0.028, 0.043, 0.098], [0.115, hx, 0.012, 0.038, 0.048]], 10)
		var ax := sh * 0.97 * x
		_loft(st, arm, 1, [[1.13, ax + 0.018 * x, 0.006, 0.038, 0.042], [1.28, ax + 0.010 * x, 0.004, 0.045, 0.050], [1.41, ax, 0.004, 0.052, 0.057], [1.462, ax - 0.022 * x, 0.004, 0.034, 0.040]], 8)
		_loft(st, arm + 1, 1 if not girl else 0, [[0.90, ax + 0.026 * x, 0.004, 0.027, 0.030], [1.00, ax + 0.024 * x, 0.004, 0.034, 0.037], [1.15, ax + 0.018 * x, 0.004, 0.038, 0.041]], 8)
		_loft(st, arm + 1, 0, [[0.795, ax + 0.026 * x, -0.004, 0.012, 0.022], [0.84, ax + 0.026 * x, -0.004, 0.018, 0.038], [0.905, ax + 0.026 * x, 0.002, 0.021, 0.028]], 7)
	# paraguas: sólo se ve si lo lleva abierto
	var ux := sh * 1.02 + 0.02
	_loft(st, 9, 5, [[1.12, ux, -0.24, 0.008, 0.008], [2.12, ux - 0.16, -0.10, 0.008, 0.008]], 5)
	_loft(st, 9, 6, [[1.80, ux - 0.16, -0.10, 0.56, 0.56], [1.96, ux - 0.16, -0.10, 0.42, 0.42], [2.06, ux - 0.16, -0.10, 0.20, 0.20], [2.10, ux - 0.16, -0.10, 0.01, 0.01]], 8)
	st.generate_normals()
	st.index()
	return st.commit() if not Lite.on() else _thin(st.commit(), 300)


## La misma figura con menos triángulos, sin separar las prendas ni los miembros
static func _thin(m: Mesh, goal: int) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	var best := PackedInt32Array()
	for i in im.get_surface_lod_count(0):
		best = im.get_surface_lod_indices(0, i)
		if best.size() / 3 <= goal: break
	if best.size() > 0: a[Mesh.ARRAY_INDEX] = best
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	print_verbose(Loc.f("gente: %d → %d", [m.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3, a[Mesh.ARRAY_INDEX].size() / 3]))
	return out


## Tubo de anillos elípticos: [altura, centro x, centro z, radio x, radio z]
static func _loft(st: SurfaceTool, limb: int, part: int, rings: Array, n: int) -> void:
	st.set_smooth_group(limb * 16 + part)
	if Lite.on(): n = maxi(5, n * 6 / 10)
	var pt := func(r: Array, k: int) -> Vector3:
		var a := TAU * k / n
		return Vector3(r[1] + cos(a) * r[3], r[0], r[2] + sin(a) * r[4])
	var uv := Vector2(limb, part)
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		for v in [a, b, c]:
			st.set_uv(uv)
			st.add_vertex(v)
	for i in rings.size() - 1:
		for k in n:
			var a: Vector3 = pt.call(rings[i], k)
			var b: Vector3 = pt.call(rings[i], k + 1)
			var c: Vector3 = pt.call(rings[i + 1], k + 1)
			var d: Vector3 = pt.call(rings[i + 1], k)
			tri.call(a, b, c)
			tri.call(a, c, d)
	for e in [0, rings.size() - 1]:      # tapas
		var r: Array = rings[e]
		var m := Vector3(r[1], r[0], r[2])
		for k in n:
			if e == 0: tri.call(m, pt.call(r, k + 1), pt.call(r, k))
			else: tri.call(m, pt.call(r, k), pt.call(r, k + 1))
