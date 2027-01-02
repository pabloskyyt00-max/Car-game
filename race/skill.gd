class_name Skill
extends Node3D
## Pruebas de habilidad: ejercicios cortos con coche prestado, objetivo claro y tres medallas. Se juegan dentro de una sesión normal
## (mismo coche, mismas físicas y mismo circuito); este nodo coloca el coche, pone los conos y las marcas, mide y decide.
signal ended(res: Dictionary)

const CONES := 64                  ## capa de colisión de los conos
const PRIZE := [[400, 900, 2000], [900, 2000, 4500], [2000, 4500, 10000]]
const XP := [40, 90, 180]
const GROUPS := [["Básicas", "B"], ["Avanzadas", "A"], ["Maestría", "S"]]
const GOLD_GIFT := "brennard_kestrel"
## kind: accel (tiempo en una distancia), stop (parar dentro del recuadro), zero (llegar a v y volver a parar), run (tramo contra el reloj),
## slalom (conos), drift (puntos por derrapar), pass (adelantar a todos). s: avance de salida; d: metros; v: velocidad de salida en m/s.
## goal: bronce, plata y oro. Las marcas están medidas con el piloto automático (tests/skill_test.gd).
const LIST := [
	{"id": "recta", "g": 0, "kind": "accel", "name": "Cuatrocientos metros", "how": "Sal parado y recorre 400 metros lo antes posible. Ojo con las ruedas que patinan.", "car": "hoshiro_sori", "track": "valdoria", "s": 40.0, "d": 402.0, "v": 0.0, "hour": 11.0, "weather": 0, "goal": [17.2, 15.7, 14.9]},
	{"id": "frenada", "g": 0, "kind": "stop", "name": "Parar en el sitio", "how": "Acelera y detén el coche entero dentro del recuadro amarillo. Si te pasas, no vale.", "car": "solenne_midi", "track": "valdoria", "s": 40.0, "d": 260.0, "box": 11.0, "v": 0.0, "hour": 17.0, "weather": 0, "goal": [18.5, 16.5, 15.3]},
	{"id": "primera", "g": 0, "kind": "run", "name": "Izquierda, derecha", "how": "Las dos primeras curvas de Valdoria. Frena recto, busca el vértice y no te salgas.", "car": "hoshiro_kanna", "track": "valdoria", "s": 440.0, "d": 500.0, "v": 38.0, "hour": 16.0, "weather": 0, "goal": [19.0, 17.2, 16.1]},
	{"id": "eslalon", "g": 0, "kind": "slalom", "name": "Eslalon", "how": "Pasa los conos naranjas por la derecha y los azules por la izquierda. Cono tirado, dos segundos; cono mal pasado, tres.", "car": "hoshiro_aoi", "track": "desierto", "s": 1340.0, "d": 340.0, "v": 0.0, "first": 60.0, "step": 26.0, "n": 10, "hour": 9.0, "weather": 0, "goal": [27.5, 24.0, 22.0]},
	{"id": "adelanta", "g": 1, "kind": "pass", "name": "Tres por delante", "how": "Adelanta a los tres coches antes de la línea de llegada. Usa el rebufo.", "car": "kessin_340c", "track": "montebravo", "s": 1040.0, "d": 3100.0, "v": 45.0, "hour": 18.0, "weather": 0, "rivals": ["dunmore_stallard", "hoshiro_shiden", "kessin_560r"], "gap": 32.0, "weaker": 170, "goal": [95.0, 86.0, 80.5]},
	{"id": "agua", "g": 1, "kind": "run", "name": "Suelo mojado", "how": "Las eses de Kurohane bajo la lluvia. Aquí manda la suavidad, no el pedal.", "car": "hoshiro_tenzan", "track": "kurohane", "s": 860.0, "d": 900.0, "v": 34.0, "hour": 15.0, "weather": 3, "goal": [50.0, 45.5, 42.5]},
	{"id": "derrape", "g": 1, "kind": "drift", "name": "De lado", "how": "Enlaza los derrapes que puedas en estas curvas: cuentan el ángulo y la velocidad. Fuera de la pista no suma.", "car": "hoshiro_shiden", "track": "kurohane", "s": 1440.0, "d": 1010.0, "v": 24.0, "hour": 18.5, "weather": 0, "goal": [300.0, 650.0, 1100.0]},
	{"id": "horquillas", "g": 1, "kind": "run", "name": "Horquillas de Sierra Alta", "how": "Tres horquillas cuesta abajo entre guardarraíles. Fuera de la pista se acaba la prueba.", "car": "solenne_brise", "track": "sierra", "s": 2270.0, "d": 640.0, "v": 27.0, "hour": 10.0, "weather": 0, "goal": [26.5, 23.8, 22.2]},
	{"id": "doscientos", "g": 2, "kind": "zero", "name": "De cero a doscientos y a cero", "how": "Pasa de 200 km/h y vuelve a parar el coche del todo. El reloj no se detiene hasta que te detengas tú.", "car": "tarvos_ardea", "track": "landas", "s": 2045.0, "d": 1000.0, "vmax": 200.0, "v": 0.0, "hour": 12.0, "weather": 0, "goal": [17.5, 15.6, 14.4]},
	{"id": "ciegas", "g": 2, "kind": "run", "name": "A ciegas", "how": "Puerto Escarlata, de noche y con niebla. Los muros siguen donde estaban.", "car": "brennard_kestrel", "track": "puerto", "s": 1500.0, "d": 1020.0, "v": 34.0, "hour": 23.0, "weather": 4, "goal": [44.0, 39.8, 37.4]},
	{"id": "ovalo", "g": 2, "kind": "pass", "name": "Cinco en dos vueltas", "how": "Dos vueltas al óvalo y cinco coches por delante. Tienes que cruzar la llegada el primero.", "car": "tarvos_vento", "track": "desierto", "s": 1400.0, "d": 5176.0, "v": 58.0, "hour": 20.0, "weather": 0, "rivals": ["dunmore_stallard", "kessin_560r", "norrland_rask", "tarvos_serrano", "hoshiro_raijin"], "gap": 22.0, "weaker": 150, "goal": [122.0, 113.0, 107.0]},
	{"id": "perfecta", "g": 2, "kind": "run", "name": "La vuelta perfecta", "how": "Una vuelta entera a Kurohane con el Wisp: 575 kilos y ninguna excusa.", "car": "brennard_wisp", "track": "kurohane", "s": 200.0, "d": 3098.0, "v": 45.0, "hour": 9.5, "weather": 0, "goal": [106.0, 96.0, 90.0]},
]
enum { READY, RUN, DONE }

var game: Game
var def := {}
var state := READY
var clock := 0.0
var value := 0.0             ## lo que se puntúa: segundos o puntos
var text := ""               ## la línea grande del HUD
var hint := ""               ## la línea pequeña
var pen := 0.0
var gone := 0.0              ## metros recorridos desde la salida
var pilot := Callable()      ## la prueba automática conduce ella
var side := 0                ## eslalon: por qué lado toca el siguiente cono
var _wait := 0.0
var _prev := 0.0
var _cones: Array = []
var _peak := 0.0
var _off := 0.0
var _res := {}
var _cone_mesh: Array = []


# --- Progreso ------------------------------------------------------------------------------------------------------------
static func by_id(id: String) -> Dictionary:
	for d in LIST: if d.id == id: return d
	return School.by_id(id) if id.begins_with("e_") else Drift.by_id(id)


static func group(g: int) -> Array:
	return LIST.filter(func(d: Dictionary) -> bool: return int(d.g) == g)


static func medal(id: String) -> int:
	return int(Cups.state().skill.get(id, {}).get("medal", 0))


static func best(id: String) -> float:
	return float(Cups.state().skill.get(id, {}).get("best", 0.0))


static func count(m: int) -> int:
	return LIST.filter(func(d: Dictionary) -> bool: return medal(d.id) >= m).size()


static func more(d: Dictionary) -> bool:
	return d.kind in ["drift", "chain"]


static func label(d: Dictionary, v: float) -> String:
	if v <= 0.0: return "sin marca"
	return Loc.f("%s puntos", Career.fmt(int(v)).trim_suffix(" Cr")) if more(d) else (Loc.f("%.2f s", v) if v < 60.0 else LapTimer.fmt(v))


static func medal_for(d: Dictionary, v: float) -> int:
	var m := 0
	for i in 3: if (v >= float(d.goal[i])) if more(d) else (v <= float(d.goal[i])): m = i + 1
	return m


## Guarda la marca y paga solo las medallas nuevas. Con las cuatro de un grupo en bronce se regala su licencia.
static func settle(id: String, v: float) -> Dictionary:
	var d := by_id(id)
	var st: Dictionary = Cups.state().skill
	var had := medal(id)
	var m := medal_for(d, v)
	var old := best(id)
	var better := old == 0.0 or (v > old if more(d) else v < old)
	var out := {"medal": m, "new": m > had, "best": better, "old": old, "lines": [], "total": 0, "xp": 0}
	if better or m > had: st[id] = {"best": snappedf(v if better else old, 0.001), "medal": maxi(m, had)}
	if m > had:
		var sum := 0
		for i in range(had, m): sum += int(PRIZE[d.g][i])
		Career.earn(sum, Loc.f("Prueba: %s", d.name))
		out.lines.append([Loc.f("Medalla de %s", Loc.low(Career.MEDALS[m - 1][0])), sum])
		out.xp = XP[m - 1]
		out.lines += Career.add_xp(out.xp)
		var lic: String = GROUPS[d.g][1]
		if group(d.g).all(func(q: Dictionary) -> bool: return medal(q.id) >= 1) and not Career.has_licence(lic):
			SaveGame.data.licences.append(lic)
			out.lines.append([Loc.f("Pruebas %s superadas: licencia %s", [Loc.low(GROUPS[d.g][0]), lic]), 0])
		if count(3) == LIST.size() and int(Cups.state().skill_gift) == 0:
			Cups.state().skill_gift = 1
			out.lines += Cups._give(GOLD_GIFT, "Pruebas de habilidad")
		out.lines += Career.check_achievements()
	for l in out.lines: out.total += int(l[1])
	SaveGame.save_game()
	return out


static func config(id: String) -> Dictionary:
	var d := by_id(id)
	if d.kind == "chain": return Drift.config(id)
	var c := Game.default_config()
	var f := []
	var ix := VehicleSpec.peek(d.car).index
	var ids: Array = d.get("rivals", [])      # modelos fijos: así las marcas valen siempre, crezca lo que crezca el catálogo
	for i in ids.size():
		var id2: String = ids[i]
		f.append({"id": id2, "name": RaceSession.NAMES[i], "look": Look.of({"paint": (i * 7 + 3) % 16, "number": 11 + i * 9}), "ix": ix - int(d.get("weaker", 60)), "skill": 0.6, "aggr": 0.2, "cons": 1.0})
	c.merge({"mode": RaceSession.Mode.TIME_TRIAL, "track": d.track, "weather": int(d.weather), "hour": float(d.hour), "hour_speed": 0.0, "vehicle": d.car, "look": Look.of({"paint": VehicleSpec.peek(d.car).default_paint}),
		"uid": 0, "trial": true, "rivals": f.size(), "field": f, "order": range(f.size() + 1) if f.size() else [], "seed": 7, "skill": id}, true)
	return c


# --- Montaje -------------------------------------------------------------------------------------------------------------
func setup(g: Game, id: String) -> void:
	game = g
	def = by_id(id)
	var end := float(def.s) + float(def.d)
	if def.kind == "stop": _box(end - float(def.box), end)
	else: _gate(end, Color(1, 1, 1))
	_gate(float(def.s), Color(0.15, 0.85, 0.35))
	if def.kind == "slalom":
		g.player.collision_mask |= CONES
		for i in int(def.n): _cones.append(_cone(i))
	for c: Car in g.cars: c.wear_enabled = false
	restart()


## Ayudas que la prueba cambia por su cuenta (derrape, autoescuela)
func trim() -> void: pass


func _data() -> TrackData:
	return game.track.data


## Franja pintada de lado a lado y dos banderines
func _gate(s: float, col: Color) -> void:
	var d := _data()
	var hw := d.sample(d.half_width, s)
	add_child(_paint([[s, -hw, hw, 0.6]], col))
	for sd in [-1.0, 1.0]:
		var p := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.12, 3.2, 0.12)
		p.mesh = b
		p.material_override = _mat(col)
		add_child(p)
		p.global_position = d.point(s, sd * (hw + 1.0)) + Vector3(0, 1.5, 0)


func _box(a: float, b: float) -> void:
	var d := _data()
	var hw := d.sample(d.half_width, a) * 0.75
	add_child(_paint([[a, -hw, hw, 0.5], [b, -hw, hw, 0.5], [(a + b) * 0.5, -hw, -hw + 0.35, b - a], [(a + b) * 0.5, hw - 0.35, hw, b - a]], Color(1.0, 0.78, 0.05)))
	for sd in [-1.0, 1.0]: for s in [a, b]:
		var p := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 2.4, 0.12)
		p.mesh = bm
		p.material_override = _mat(Color(1.0, 0.78, 0.05))
		add_child(p)
		p.global_position = d.point(s, sd * (d.sample(d.half_width, s) + 1.0)) + Vector3(0, 1.1, 0)


func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.6
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.25
	return m


## Rectángulos pegados al asfalto: [avance, de, a, largo]
func _paint(l: Array, col: Color) -> MeshInstance3D:
	var d := _data()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in l:
		var n := maxi(1, int(ceilf(float(q[3]) / 2.0)))
		var m := maxi(1, int(ceilf(absf(q[2] - q[1]) / 2.0)))
		for i in n: for k in m:
			var s0: float = q[0] - q[3] * 0.5 + q[3] * i / n
			var s1: float = s0 + q[3] / n
			var a0: float = lerpf(q[1], q[2], float(k) / m)
			var a1: float = lerpf(q[1], q[2], float(k + 1) / m)
			var up := Vector3(0, 0.025, 0)
			for v in [[s0, a0], [s1, a0], [s1, a1], [s0, a0], [s1, a1], [s0, a1]]:
				st.set_normal(Vector3.UP)
				st.add_vertex(d.point(v[0], v[1]) + up)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mt := _mat(col)
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _cone_at(i: int) -> Transform3D:
	return _data().frame(float(def.s) + float(def.first) + float(def.step) * i, 0.0, 0.0)


func _cone(i: int) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.mass = 2.2
	rb.linear_damp = 0.5
	rb.angular_damp = 0.8
	rb.collision_layer = CONES
	rb.collision_mask = 1 | 4 | CONES
	rb.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	rb.center_of_mass = Vector3(0, 0.12, 0)
	var sh := CylinderShape3D.new()
	sh.height = 0.70
	sh.radius = 0.17
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.position.y = 0.35
	rb.add_child(cs)
	if _cone_mesh.is_empty():
		for col in [Color(1.0, 0.30, 0.02), Color(0.05, 0.25, 0.95)]:
			var st := SurfaceTool.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.03
			c.bottom_radius = 0.18
			c.height = 0.70
			c.radial_segments = 16
			st.append_from(c, 0, Transform3D(Basis(), Vector3(0, 0.37, 0)))
			var b := BoxMesh.new()
			b.size = Vector3(0.42, 0.04, 0.42)
			st.append_from(b, 0, Transform3D(Basis(), Vector3(0, 0.02, 0)))
			var m := st.commit()
			m.surface_set_material(0, _mat(col))
			st = SurfaceTool.new()
			c = CylinderMesh.new()
			c.top_radius = 0.085
			c.bottom_radius = 0.13
			c.height = 0.17
			c.radial_segments = 16
			st.append_from(c, 0, Transform3D(Basis(), Vector3(0, 0.42, 0)))
			st.commit(m)
			m.surface_set_material(1, _mat(Color(0.95, 0.95, 0.95)))
			_cone_mesh.append(m)
	var mi := MeshInstance3D.new()
	mi.mesh = _cone_mesh[i % 2]
	rb.add_child(mi)
	add_child(rb)
	return rb


# --- Marcha --------------------------------------------------------------------------------------------------------------
func restart() -> void:
	state = READY
	clock = 0.0
	pen = 0.0
	value = 0.0
	gone = 0.0
	_wait = 3.0
	_peak = 0.0
	_off = 0.0
	_res = {}
	text = "3"
	hint = def.how
	for i in _cones.size():
		var c: RigidBody3D = _cones[i]
		c.freeze = true
		c.linear_velocity = Vector3.ZERO
		c.angular_velocity = Vector3.ZERO
		c.global_transform = _cone_at(i)
		c.reset_physics_interpolation()
		c.set_meta("hit", false)
		c.set_meta("past", false)
	_line_up(0.0)
	for c: Car in game.cars:
		c.frozen_controls = true
		c.repair()
		c.fit_new_tyres()
		if game.session.ai.has(c) and c != game.player: game.session.ai[c]._next_mistake = 1e9
	if not pilot.is_valid():
		game.session.ai.erase(game.player)
		game.aids()      # al acabar, el coche se frena solo con las ayudas del piloto automático: vuelven las del jugador
	if game.fx: game.fx.clear()
	if game.rig: game.rig.follow_reset()


## Coloca a todos en su sitio de salida, con la velocidad indicada
func _line_up(v: float) -> void:
	var d := _data()
	var k := 0
	for c: Car in game.cars:
		var s := float(def.s) - 0.5
		if c != game.player:
			k += 1
			s += float(def.gap) * k
		var lat := d.sample(d.line, s) if def.kind != "slalom" and not def.has("lat") else 0.0
		c.place(d.frame(s, lat, 0.02), v)
		var pr := d.project(c.global_position)
		c.track_s = pr.x
		c.track_lat = pr.y
		game.session.timers[c].reset(pr.x)
	_prev = game.player.track_s


func _physics_process(dt: float) -> void:
	if game == null or not game.ready_to_run: return
	var p := game.player
	match state:
		READY:
			_wait -= dt
			text = str(maxi(1, ceili(_wait)))
			if _wait > 0.0: return
			state = RUN
			if float(def.v) > 0.0: _line_up(float(def.v))
			for c: Car in game.cars: c.frozen_controls = false
			for c in _cones: c.freeze = false
			hint = ""
			game._beep("light_go")
		RUN: _run(dt, p)
		DONE:
			_wait -= dt
			if _wait <= 0.0 and not _res.is_empty():
				var r := _res
				_res = {}
				ended.emit(r)


func _run(dt: float, p: Car) -> void:
	if pilot.is_valid(): pilot.call(dt)
	clock += dt
	var L := _data().length
	var step := wrapf(p.track_s - _prev, -L * 0.5, L * 0.5)
	_prev = p.track_s
	var before := gone
	gone += step
	var end := float(def.d)
	value = clock + pen
	text = LapTimer.fmt(value)
	# fuera de la pista
	var hw := _data().sample(_data().half_width, p.track_s)
	_off = _off + dt if p.on_track_wheels == 0 and absf(p.track_lat) > hw + 0.6 else 0.0
	if _off > (2.5 if def.kind == "pass" else 0.35) and def.kind != "drift": return _finish(false, "Te has salido de la pista")
	if gone < -12.0: return _finish(false, "Por ahí no era")
	if clock > maxf(60.0, float(def.goal[0]) * 2.5) and not more(def) or clock > 240.0: return _finish(false, "Demasiado tiempo")
	var nose := gone - p.spec.front_z + 0.6      # el morro va por delante del centro
	var tail := gone - p.spec.rear_z - 0.6
	# cruce exacto de la llegada dentro del paso
	var frac := clampf((end - before) / maxf(step, 1e-5), 0.0, 1.0)
	match String(def.kind):
		"accel", "run":
			hint = Loc.f("%d m", maxi(0, int(end - gone)))
			if gone >= end:
				value = clock - dt * (1.0 - frac)
				_finish(true)
		"stop":
			var a := end - float(def.box)
			hint = Loc.f("Recuadro a %d m", maxi(0, int(a - nose))) if nose < a else "¡Para dentro!"
			if nose > end + 0.1: return _finish(false, "Te has pasado del recuadro")
			if tail > a and absf(p.speed) < 0.25: _finish(true)
			elif nose > a - 40.0 and absf(p.speed) < 0.1 and clock > 3.0: hint = "Te falta un poco: avanza"
		"zero":
			var v := p.speed * 3.6
			_peak = maxf(_peak, v)
			hint = Loc.f("%d de %d km/h", [int(v), int(def.vmax)]) if _peak < float(def.vmax) else "¡Frena!"
			if _peak >= float(def.vmax) and p.speed < 0.3: return _finish(true)
			if gone > end: _finish(false, "Se te ha acabado la recta")
		"slalom":
			_slalom(p)
			if gone >= end: _finish(true)
		"drift":
			var vel := p.linear_velocity
			vel.y = 0.0
			var ang := vel.angle_to(-p.global_basis.z) if vel.length() > 6.0 else 0.0
			if ang > 0.17 and ang < 1.75 and p.on_track_wheels >= 2: _peak += vel.length() * sin(minf(ang, 1.2)) * dt * 22.0
			value = _peak
			text = label(def, maxf(_peak, 0.5))
			hint = Loc.f("%d m · %.1f°", [maxi(0, int(end - gone)), rad_to_deg(ang)])
			if gone >= end: _finish(_peak >= 1.0, "Ni un derrape" if _peak < 1.0 else "")
		"pass":
			var left := 0
			for c: Car in game.cars:
				if c != p and wrapf(c.track_s - p.track_s, -L * 0.5, L * 0.5) + _laps(c, p) * L > 0.0: left += 1
			hint = Loc.f("%s · %d m", ["Vas primero" if left == 0 else Loc.f("Te quedan %d", left), maxi(0, int(end - gone))])
			if gone >= end:
				value = clock - dt * (1.0 - frac)
				_finish(left == 0, Loc.f("Has llegado con %d por delante", left) if left > 0 else "")


## Vueltas de diferencia entre dos coches
func _laps(c: Car, p: Car) -> float:
	var L := _data().length
	var d: float = game.session.timers[c].progress - game.session.timers[p].progress
	return roundf((d - wrapf(c.track_s - p.track_s, -L * 0.5, L * 0.5)) / L)


func _slalom(p: Car) -> void:
	side = 0
	for i in _cones.size():
		var c: RigidBody3D = _cones[i]
		var at := float(def.first) + float(def.step) * i
		var want := 1.0 if i % 2 == 0 else -1.0      # naranja por la derecha, azul por la izquierda
		var home := _cone_at(i)
		if not c.get_meta("hit") and (c.global_position.distance_to(home.origin) > 0.30 or c.global_basis.y.y < 0.75):
			c.set_meta("hit", true)
			pen += 2.0
			game.hud.show_message("Cono: +2 s", "warn")
		if not c.get_meta("past") and gone >= at:
			c.set_meta("past", true)
			if p.track_lat * want < 0.0:
				pen += 3.0
				game.hud.show_message("Por el otro lado: +3 s", "warn")
		if side == 0 and not c.get_meta("past"): side = int(want)
	hint = Loc.f("Siguiente: %s", ("por la derecha →" if side > 0 else "← por la izquierda")) if side != 0 else "Hasta la línea"


func _pay() -> Dictionary: return settle(def.id, value)


func _finish(ok: bool, why := "") -> void:
	if state == DONE: return
	state = DONE
	_wait = 1.1 if ok else 1.6
	game.player.frozen_controls = game.player.speed < 3.0
	if not game.player.frozen_controls and not game.session.ai.has(game.player): game.session._give_ai(game.player, 0.4, 0.2, 1.0, 1)
	_res = {"ok": ok, "why": why, "value": value, "id": def.id}
	if ok: _res.merge(_pay())
	text = label(def, value) if ok else "NO VALE"
	hint = "" if ok else why
	game._beep("light_go" if ok else "light_on")
