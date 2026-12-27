extends Node3D
## Láminas de coches en el expositor, para revisión visual y miniaturas del concesionario.
## Uso: -- <carpeta> <vistas separadas por comas: 34,tras,lado,int,mini> <id:pintura> [...]
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Settings.lite = "--ligero" in a
	Settings.data.gfx = Settings.PRESETS["pc"][0 if Settings.lite else (1 if "--rapido" in a else 3)].duplicate()
	Settings.apply_viewport(get_viewport())
	var sh := Showroom.new()
	add_child(sh)
	for x in a.slice(2):
		if not ":" in x: continue
		if x.begins_with("--"): continue
		var id: String = x.split(":")[0]
		var lk: Variant = JSON.parse_string(x.substr(id.length() + 1))      # número de pintura o aspecto completo en JSON
		RenderingServer.render_loop_enabled = false
		sh.show_car(id, lk)
		sh.set_process(false)
		for i in 40: await get_tree().physics_frame
		var c := sh.car
		c.set_physics_process(false)
		c.engine_omega = c.spec.redline * 0.10 * 0.6
		RenderingServer.render_loop_enabled = true
		for v in a[1].split(","):
			sh.visual.set_inside(v == "int")
			sh.cam.near = 0.06
			sh.cam.h_offset = 0.0
			if v == "int":
				sh.cam.fov = 66.0
				sh.cam.global_transform = c.global_transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-9.0)), c.spec.cam_cockpit)
			else:
				var yaw: float = {"34": 0.62, "tras": 2.55, "lado": PI / 2, "mini": 0.75, "alto": 0.35, "techo": 2.8}[v]
				sh.cam.fov = 34.0 if v != "mini" else 30.0
				var t := Vector3(0, c.spec.dimensions.y * 0.44, (c.spec.vis.z_front + c.spec.vis.z_rear) * 0.5)
				sh.cam.position = t + Vector3(sin(yaw) * 0.985, 0.17 if not v in ["alto", "techo"] else 0.62, -cos(yaw) * 0.985) * (3.0 + c.spec.dimensions.z * 0.72)
				sh.cam.look_at(t, Vector3.UP)
			if "--lejano" in a and sh.visual.far == null:
				for n in sh.visual.get_children(): n.visible = false
				var f := CarLite.new()
				sh.visual.add_child(f)
				f.setup(c.spec, Look.of(lk), c.wheels.map(func(w: WheelState) -> Vector3: return Vector3(w.anchor.x, w.anchor.y + w.compression, w.anchor.z)))
				f.set_lights(3.0, 0.5)
				sh.visual.far = f
			for i in 3: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], id, v])
	print("hecho")
	get_tree().quit()
