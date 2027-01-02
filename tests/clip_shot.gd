extends Node
## Trozos de vídeo de partida de verdad, fotograma a fotograma: carpeta= que=desguace|taller|carrera|tramo|ciudad|derrape|drag|caza coche= pista= seg=<antes de grabar> dur= paso=<graba uno de cada N>
## cam=x,y,z,x2,y2,z2,mira_y,ángulo desde el coche (de un sitio al otro mientras dura) | marcador=1 tactil=1: con la cámara y los mandos del juego
## Delante de cada plano puede ir v| o h| (vertical u horizontal) y f: cámara quieta en el sitio, que sigue al coche con la mirada. salto=<s entre planos> sueltos=1: una carpeta por plano. salida=1: graba desde la parrilla
var o := {"carpeta": "/tmp/clip", "que": "carrera", "coche": "dunmore_nightjar", "pintura": "2", "pista": "valdoria", "hora": "18.4", "clima": "0", "seg": "14", "dur": "4", "paso": "1", "cam": "2.6,0.9,-5.6,-1.2,0.7,-5.0,0.55,52", "marcador": "0", "tactil": "0", "calidad": "1", "historia": "abandonado", "semilla": "7", "giro": "0.35,0.95", "lejos": "7.6,6.4", "angulo": "40", "pose": "40,60,1,1", "rivales": "7", "seed": "6", "camara": "2", "accion": ""}
var m: Control
var cam: Camera3D
var _yaw := 0.0
var _k := 0.0
var _dir := ""
var _spot := Vector3.INF      ## cámara quieta
var _cop: Node


func _ready() -> void:
	process_priority = 1000
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(o.carpeta)
	Cloud.leave()
	Cloud.url = "http://127.0.0.1:9"
	SaveGame.set_block_signals(true)
	SaveGame.new_game()
	SaveGame.data.money = 90000000
	SaveGame.data.licences = ["D", "C", "B", "A", "S", "R"]
	Settings.data.merge({"cloud_asked": true, "edition_seen": true, "dynamic_res": false, "racing_line": false, "damage": false, "dents": false, "camera": int(o.camara), "vol_music": 0.0, "vol_radio": 0.0, "vol_menu": 0.0, "vol_ui": 0.0}, true)
	if o.marcador == "1": Settings.data.merge({"vol_ui": 0.8, "radio_race": 0}, true)
	Settings.set_quality(int(o.calidad))
	Settings.data.gfx.merge({"scale": 1.0, "taa": false, "msaa": 0, "foliage": 1.0, "crowd": 1.0, "particles": 1.0, "lod": 0.8, "draw_dist": 3000.0}, true)
	for q in String(o.get("gfx", "")).split(",", false): Settings.data.gfx[q.get_slice(":", 0)] = float(q.get_slice(":", 1))      # gfx=lod:2,shadow_dist:90
	Settings.apply_audio()
	RenderingServer.render_loop_enabled = false      # solo vale con --fixed-fps
	if o.que in ["desguace", "taller"]: await _bench()
	else: await _drive()
	get_tree().quit()


func _bench() -> void:
	SaveGame.data.scrap = {}
	var lot := Scrap.make(int(o.semilla), 0, [], o.coche, o.historia)
	var s: Node3D = YardScene.new() if o.que == "desguace" else ShopScene.new()
	Settings.apply_viewport(get_viewport())
	add_child(s)
	if s is YardScene:
		s.show_lot(lot)
		s.show_row(Scrap.lots(), lot)
	else:
		s.open(Scrap.project(Scrap._adopt(lot, 100, 0, "urgente")))
		s.go(o.get("puesto", "motor"), true)
	s.cam.keep_aspect = Camera3D.KEEP_WIDTH
	s.cam.fov = float(o.angulo)
	for i in int(float(o.seg) * 30.0): await get_tree().process_frame
	if o.accion == "motor":
		for k in CarParts.engine_out_needs(s.p.id): if s.p.parts.has(k): s.p.parts[k][Scrap.M] = Scrap.ST_OFF
		s.refresh()
		s.lift_engine()
	var t := String(o.giro).split_floats(",")
	var d := String(o.lejos).split_floats(",")
	var n := int(float(o.dur) * 30.0)
	for i in n:
		var u := float(i) / maxf(1.0, n - 1.0)
		if o.accion != "motor":
			s.yaw = lerpf(t[0], t[1], u)
			s.dist = lerpf(d[0], d[1], u)
			if i == 0 and s is YardScene: s.snap()
		await _frame(i)


func _drive() -> void:
	if o.coche != "escuela": Career.buy(o.coche, int(o.pintura))
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	for i in 4: await get_tree().process_frame
	if o.tactil == "1":
		Settings.data.touch_force = true
		m._scale_ui()
	_dir = o.carpeta
	var roam: bool = o.que in ["ciudad", "caza"]
	var cfg: Dictionary = Roam.default_roam() if roam else Game.default_config()
	cfg.merge({"weather": int(o.clima), "hour": float(o.hora), "hour_speed": 0.0, "track": o.pista, "rivals": int(o.rivales), "laps": 2, "seed": int(o.seed), "traffic": 1.0}, true)
	if o.que == "tramo": cfg = Rally.school_cfg(o.pista, int(o.clima), float(o.hora)) if o.coche == "escuela" else Rally.loose_cfg(o.pista, int(o.clima), float(o.hora), Career.garage()[-1])
	if o.que == "derrape": cfg = Drift.config(o.get("id", "d_tres"))
	if o.que == "caza": cfg.merge({"police": 2, "start": int(o.get("en", "0")), "traffic": float(o.get("trafico", "1.0"))}, true)
	if o.que == "tramo": cfg.autopilot = {"skill": float(o.get("maestria", "0.95"))}
	if o.que == "drag":
		cfg = Roam.default_roam()
		cfg.merge({"at": Drag.spot(), "traffic": 0.0, "police": 0, "hour": float(o.hora), "hour_speed": 0.0}, true)
		await m.start(cfg)
		await m.drag.race({"to": int(o.get("meta", "4")), "foe": _foe()})
	else: await m.start(cfg)
	var g: Game = m.game
	if o.que == "derrape":
		var T := preload("res://tests/drift_test.gd").new()
		T.game = g
		T.G = float(o.get("g", "6.2"))
		g.skill.pilot = func(_dt: float) -> void: T._fine(g.player)
	elif o.que == "drag": get_tree().physics_frame.connect(_gas.bind(g))
	elif o.que == "caza":
		_cop = load("res://tests/police_test.gd").new()
		_cop.g = g
		_cop.rng.seed = int(o.seed)
		g.player.input.analog_steer = true
		g.set_physics_process(false)
		get_tree().physics_frame.connect(func() -> void:
			_cop.on_tick()
			if Engine.get_physics_frames() % 12 == 0: g._watch()      # si cae al agua, el juego lo saca
			_cop.flee(float(o.get("ritmo", "0.8"))))
		if o.has("desde"):      # desde=x,z,hacia x,hacia z: la calle más cercana a ese punto
			var q := String(o.desde).split_floats(",")
			var h: Array = (g as Roam).net.locate(Vector3(q[0], 0, q[1]), 200.0)
			var e: RoadNet.Edge = h[0]
			var way := 1 if e.dir(h[1]).dot(Vector3(q[2], 0, q[3])) >= 0.0 else -1
			await (g as Roam).travel(Transform3D(Basis.looking_at(e.dir(h[1]) * way), RoadNet.level(e, e.side(h[1], float(e.lanes[0]) * way))))
		for i in int(float(o.get("antes", "4")) * 30.0): await get_tree().process_frame
		g.police.hunt(float(o.get("nivel", "2")) + 0.4, "Exceso de velocidad")
	elif roam:
		var w := g as Roam
		var q := String(o.pose).split_floats(",")
		var e: RoadNet.Edge = w.net.edges[int(q[0])]
		await w.travel(Transform3D(Basis.looking_at(e.dir(q[1]) * q[3]), RoadNet.level(e, e.side(q[1], q[2] * q[3]))))
		w.pilot = true
	else:
		while o.get("salida", "0") != "1" and g.session.state != RaceSession.State.RUNNING: await get_tree().process_frame
		if o.que != "tramo": g.session._give_ai(g.player, float(o.get("maestria", "0.97")), 0.5, 1.0, 3)
	for i in int(float(o.seg) * 30.0): await get_tree().process_frame
	if o.marcador != "1":
		g.hud.visible = false
		for c in m.find_children("*", "TouchControls", true, false): c.visible = false
		cam = Camera3D.new()
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.far = 6000.0
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		get_tree().root.add_child(cam)
		_yaw = g.player.global_rotation.y
	if o.has("perfil"):
		await _profile(g)
		return
	var durs := String(o.dur).split("/")      # una duración para todos los planos, o una por plano
	var all := String(o.cam).split(";")      # varios planos seguidos, separados por punto y coma
	for c in all.size():
		var n := int(float(durs[mini(c, durs.size() - 1)]) * 30.0)
		if c > 0: for i in int(float(o.get("salto", "0")) * 30.0): await get_tree().process_frame
		o.cam = all[c]
		_spot = Vector3.INF
		if "|" in o.cam:      # en la pasada de sonido el tamaño no se toca
			if not o.has("solo_sonido"): get_window().size = (Vector2i(900, 1600) if String(o.cam).get_slice("|", 0) == "v" else Vector2i(1600, 900)) / int(o.get("mini", "1"))
			o.cam = String(o.cam).get_slice("|", 1)
		_yaw = g.player.global_rotation.y
		if String(o.cam).begins_with("f:"):
			o.cam = String(o.cam).substr(2)
			var f := String(o.cam).split_floats(",")
			_spot = g.player.global_position + Basis(Vector3.UP, _yaw) * Vector3(f[0], 0, f[2])
			var hit := g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_spot + Vector3.UP * 30.0, _spot + Vector3.DOWN * 60.0))
			_spot.y = (float(hit.position.y) if hit else _spot.y) + f[1]
		if o.has("sueltos"):
			o.carpeta = "%s/%d" % [_dir, c]
			DirAccess.make_dir_recursive_absolute(o.carpeta)
		await _moment(g)
		await _warm(g)
		for i in n:
			_k = float(i) / maxf(1.0, n - 1.0)
			await _frame(i if o.has("sueltos") else c * n + i)


## Espera, sin dibujar, a que haya algo que ver. cerca=<m>: patrulla detrás a menos de esa distancia; cruzado=<m/s>: el coche desliza de atrás al menos eso
func _moment(g: Game) -> void:
	var near := float(o.get("cerca", "0"))
	var side := float(o.get("cruzado", "0"))
	if near == 0.0 and side == 0.0: return
	var p := g.player
	var hold := 0
	for i in int(float(o.get("espera", "60")) * 30.0):
		if side > 0.0:
			hold = hold + 1 if p.wheels.all(func(w: WheelState) -> bool: return w.contact and w.surface == Surfaces.ASPHALT) and p.wheels[2].slide_v > side and p.wheels[3].slide_v > side and p.wheels[2].slip > 1.4 else 0
			if hold > 4: break
		if near > 0.0 and p.speed > 12.0:
			var k := 0
			for u: PoliceUnit in g.police.units:
				var l := p.to_local(u.car.global_position)
				if l.z > 4.0 and l.z < near and absf(l.x) < 8.0: k += 1
			if k >= int(o.get("cuantas", "1")): break
		await get_tree().process_frame
	print("momento en %d, desliza %.1f m/s, resbala %.1f" % [Engine.get_process_frames(), p.wheels[2].slide_v, p.wheels[2].slip])


## previo=<s>: fotogramas pequeños, sin guardar, para que el humo y el polvo ya estén en el aire cuando empieza el plano
func _warm(g: Game) -> void:
	if cam and o.has("sinfaros"): for h in g.player.visual.headlights: h.light_cull_mask = 0
	if not o.has("previo") or o.has("solo_sonido"): return
	RenderingServer.render_loop_enabled = true
	get_viewport().scaling_3d_scale = 0.25
	for i in int(float(o.previo) * 30.0): await RenderingServer.frame_post_draw
	get_viewport().scaling_3d_scale = 1.0
	RenderingServer.render_loop_enabled = false


## Qué cuesta dibujar: quita cosas de una en una y mide
func _profile(g: Game) -> void:
	get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.render_loop_enabled = true
	var time := func(nm: String) -> void:
		await get_tree().process_frame
		var ms := Time.get_ticks_msec()
		for i in 2: await get_tree().process_frame
		print("perfil %-18s %5d ms" % [nm, (Time.get_ticks_msec() - ms) / 2])
	var vp := get_viewport()
	await time.call("todo")
	var big := {}
	for c: Node in get_tree().root.find_children("*", "MeshInstance3D", true, false): if c.is_visible_in_tree():
		c.visible = false
		big[c.get_parent().name] = int(big.get(c.get_parent().name, 0)) + 1
	print(str(big).left(300))
	await time.call("solo cielo")


## Rival de la pasada: otro coche del juego, preparado para hacer un tiempo parecido
func _foe() -> Dictionary:
	if o.get("rival", "") == "": return {}
	return {"id": o.rival, "t": float(o.get("marca", "13.0")), "seed": 3, "name": "R. Vidal", "tune": {}, "skill": 0.95}


## El pie derecho en la pista de aceleración: calienta ruedas, espera y sale con el verde
func _gas(g: Roam) -> void:
	var s := g.session as DragSession
	if s == null: return
	if s.step == DragSession.Step.BURN or (s.step >= DragSession.Step.TREE and s.green): Input.action_press("gas")
	else: Input.action_release("gas")
	if s.step == DragSession.Step.BURN and s.warm > 0.93: Input.action_press("freno")
	else: Input.action_release("freno")


## La cámara gira con el coche, pero no cabecea ni se ladea con él
func _process(dt: float) -> void:
	if cam == null or m == null or m.game == null: return
	var t: Transform3D = m.game.player.get_global_transform_interpolated()
	_yaw = lerp_angle(_yaw, t.basis.get_euler().y, 1.0 - exp(-6.0 * dt))
	var c := String(o.cam).split_floats(",")
	var u := smoothstep(0.0, 1.0, _k)
	var b := Basis(Vector3.UP, _yaw)
	cam.global_position = _spot if _spot != Vector3.INF else t.origin + b * Vector3(c[0], c[1], c[2]).lerp(Vector3(c[3], c[4], c[5]), u)
	cam.look_at(t.origin + Vector3.UP * c[6])
	cam.fov = c[7]
	cam.make_current()


func _frame(i: int) -> void:
	if i == 0: print("primero %d" % Engine.get_process_frames())
	if o.que == "caza" and i % 30 == 0: print("caza %d s en %s: %s, nivel %d, %.0f km/h, patrullas a %s" % [i / 30, Vector3i(m.game.player.global_position), str(m.game.police.phase), m.game.police.level(), m.game.player.speed * 3.6, str(m.game.police.units.map(func(u: PoliceUnit) -> int: return int(u.dist)))])
	if cam and o.marcador != "1": for l: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false      # el aviso de la radio
	if o.has("sonda") and i % 10 == 0:
		var w: WheelState = m.game.player.wheels[2]
		var em: GPUParticles3D = m.game.fx._emit[m.game.player][0][0]
		print("sonda desliza %.1f resbala %.1f suelo %d mojado %.2f nieve %.2f humo %s x%.2f de %d en %s" % [w.slide_v, w.slip, w.surface, m.game.player.wetness, m.game.player.snow_road, em.emitting, em.amount_ratio, em.amount, em.global_position - m.game.player.global_position])
	if i % int(o.paso) != 0 or o.has("solo_sonido"):
		await get_tree().process_frame
		return
	if o.has("aniso"): get_viewport().anisotropic_filtering_level = int(o.aniso) as Viewport.AnisotropicFiltering
	RenderingServer.render_loop_enabled = true
	var ms := Time.get_ticks_msec()
	await RenderingServer.frame_post_draw
	if i % 15 == 0 or i < 8: print("dibujo %d ms, %d primitivas, %d llamadas" % [Time.get_ticks_msec() - ms, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [o.carpeta, i / int(o.paso)], float(o.get("jpg", "0.94")))
	RenderingServer.render_loop_enabled = false
	await get_tree().process_frame
