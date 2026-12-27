extends Node3D
## Fotos de coches de desguace. Uso: -- <carpeta> <vistas: 34,tras,lado,int,sup> <id:historia[:semilla[:capas]]> ...
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Settings.lite = false
	Settings.data.gfx = Settings.PRESETS["pc"][1].duplicate()
	Settings.apply_viewport(get_viewport())
	SaveGame.data = SaveGame._defaults()
	var sh := Showroom.new()
	add_child(sh)
	for x in a.slice(2):
		var q := x.split(":")
		var p := Scrap.make(int(q[2]) if q.size() > 2 else 7, 0, [], q[0], "abandonado" if q[1] == "nuevo" else q[1])
		RenderingServer.render_loop_enabled = false
		sh.shown = ""
		sh.show_car(q[0], Look.of(int(p.old_paint)))
		sh.set_process(false)
		if OS.has_environment("NOSH"): for l: Light3D in sh.find_children("*", "Light3D", true, false): l.shadow_enabled = false
		for i in 30: await get_tree().physics_frame
		var t0 := Time.get_ticks_msec()
		var w := WreckVisual.new()
		sh.car.add_child(w)
		if q[1] != "nuevo": w.setup(sh.visual, p)
		var t1 := Time.get_ticks_msec()
		if q.size() > 3:      # capas hechas por paneles: 1 lavado, 3 lijado, 7 imprimado, 15 pintado
			var ls := [0, 1, 3, 7, 15]
			if q[3] == "mezcla": for z in w.zm.list(): w._fill(z, ls[z % 5])
			else: for z in w.zm.list(): w._fill(z, int(q[3]))
			w.upload()
			if int(q[3]) == 15:
				p.body.dents = []
				p.body.crush = [0.0, 0.0, 0.0, 0.0]
				p.body.roof = 0.0
				w._count()
				w.commit()
				w.refresh()
		sh.car.freeze = true      # sin su suspensión se hundiría en el suelo
		sh.car.set_physics_process(false)
		RenderingServer.render_loop_enabled = true
		for v in a[1].split(","):
			sh.cam.h_offset = 0.0
			sh.cam.near = 0.05
			var c := sh.car
			if v == "int":
				sh.cam.fov = 70.0
				sh.cam.global_transform = c.global_transform * Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, deg_to_rad(-22.0)), c.spec.cam_cockpit + Vector3(0.25, 0.12, 0.45))
			else:
				var yaw: float = {"34": 0.62, "tras": 2.55, "lado": -PI / 2, "sup": 0.4}[v]
				sh.cam.fov = 34.0
				var t := Vector3(0, c.spec.dimensions.y * 0.44, (c.spec.vis.z_front + c.spec.vis.z_rear) * 0.5)
				sh.cam.position = t + Vector3(sin(yaw) * 0.95, 0.9 if v == "sup" else 0.24, -cos(yaw) * 0.95) * (3.0 + c.spec.dimensions.z * 0.60)
				sh.cam.look_at(t, Vector3.UP)
			for i in 3: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/w_%s_%s_%s.png" % [a[0], q[0], "_".join(q.slice(1)), v])
		print("%s %s preparado en %d ms · rayo %s" % [q[0], q[1], t1 - t0, null if q[1] == "nuevo" else w.pick(Vector3(-4, 0.7, 0), Vector3(1, 0, 0))])
	get_tree().quit()
