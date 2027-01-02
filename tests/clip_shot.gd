extends Node
## Trozos de vídeo de partida de verdad, fotograma a fotograma: carpeta= que=desguace|taller|carrera|tramo|ciudad coche= pista= seg=<antes de grabar> dur= paso=<graba uno de cada N>
## cam=x,y,z,x2,y2,z2,mira_y,ángulo desde el coche (de un sitio al otro mientras dura) | marcador=1 tactil=1: con la cámara y los mandos del juego
var o := {"carpeta": "/tmp/clip", "que": "carrera", "coche": "dunmore_nightjar", "pintura": "2", "pista": "valdoria", "hora": "18.4", "clima": "0", "seg": "14", "dur": "4", "paso": "1", "cam": "2.6,0.9,-5.6,-1.2,0.7,-5.0,0.55,52", "marcador": "0", "tactil": "0", "calidad": "1", "historia": "abandonado", "semilla": "7", "giro": "0.35,0.95", "lejos": "7.6,6.4", "angulo": "40", "pose": "40,60,1,1", "rivales": "7", "seed": "6", "camara": "2", "accion": ""}
var m: Control
var cam: Camera3D
var _yaw := 0.0
var _k := 0.0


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
	Settings.set_quality(int(o.calidad))
	Settings.data.gfx.merge({"scale": 1.0, "taa": false, "msaa": 0, "foliage": 1.0, "crowd": 1.0, "particles": 1.0, "lod": 0.8, "draw_dist": 3000.0}, true)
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
	Career.buy(o.coche, int(o.pintura))
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	for i in 4: await get_tree().process_frame
	if o.tactil == "1":
		Settings.data.touch_force = true
		m._scale_ui()
	var roam: bool = o.que == "ciudad"
	var cfg: Dictionary = Roam.default_roam() if roam else Game.default_config()
	cfg.merge({"weather": int(o.clima), "hour": float(o.hora), "hour_speed": 0.0, "track": o.pista, "rivals": int(o.rivales), "laps": 2, "seed": int(o.seed), "traffic": 1.0}, true)
	if o.que == "tramo": cfg = Rally.loose_cfg(o.pista, int(o.clima), float(o.hora), Career.garage()[-1])
	await m.start(cfg)
	var g: Game = m.game
	if roam:
		var w := g as Roam
		var q := String(o.pose).split_floats(",")
		var e: RoadNet.Edge = w.net.edges[int(q[0])]
		await w.travel(Transform3D(Basis.looking_at(e.dir(q[1]) * q[3]), RoadNet.level(e, e.side(q[1], q[2] * q[3]))))
		w.pilot = true
	else:
		while g.session.state != RaceSession.State.RUNNING: await get_tree().process_frame
		g.session._give_ai(g.player, 0.97, 0.5, 1.0, 3)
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
	var n := int(float(o.dur) * 30.0)
	var all := String(o.cam).split(";")      # varios planos seguidos, separados por punto y coma
	for c in all.size():
		o.cam = all[c]
		_yaw = g.player.global_rotation.y
		for i in n:
			_k = float(i) / maxf(1.0, n - 1.0)
			await _frame(c * n + i)


## La cámara gira con el coche, pero no cabecea ni se ladea con él
func _process(dt: float) -> void:
	if cam == null or m == null or m.game == null: return
	var t: Transform3D = m.game.player.get_global_transform_interpolated()
	_yaw = lerp_angle(_yaw, t.basis.get_euler().y, 1.0 - exp(-6.0 * dt))
	var c := String(o.cam).split_floats(",")
	var u := smoothstep(0.0, 1.0, _k)
	var b := Basis(Vector3.UP, _yaw)
	cam.global_position = t.origin + b * Vector3(c[0], c[1], c[2]).lerp(Vector3(c[3], c[4], c[5]), u)
	cam.look_at(t.origin + Vector3.UP * c[6])
	cam.fov = c[7]
	cam.make_current()


func _frame(i: int) -> void:
	if i == 0: print("primero %d" % Engine.get_process_frames())
	if i % int(o.paso) != 0 or o.has("solo_sonido"):
		await get_tree().process_frame
		return
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [o.carpeta, i / int(o.paso)], 0.94)
	RenderingServer.render_loop_enabled = false
	await get_tree().process_frame
