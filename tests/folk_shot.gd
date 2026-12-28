extends Node3D
## La gente de cerca, en fila. salida=png n=0,1,2 pose=0 gait=0 fase=0 giro=0 lejos=4 alto=1.0 fov=30 hora=dia|noche baja
func _ready() -> void:
	var o := {"salida": "/tmp/f.png", "n": "0", "pose": "0", "gait": "0", "fase": "0", "giro": "0.4", "lejos": "4.2", "alto": "0.95", "fov": "30", "sep": "0.95"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.42, 0.47, 0.52)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.70, 0.82)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.75, 0)
	sun.light_energy = 2.2
	sun.light_color = Color(1, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20.0
	add_child(sun)
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	(fl.mesh as PlaneMesh).size = Vector2(30, 30)
	fl.material_override = Track._std(Color(0.30, 0.30, 0.29), 0.9)
	add_child(fl)
	var ns := Array(String(o.n).split(","))
	var tops := [Color(0.16, 0.24, 0.42), Color(0.75, 0.73, 0.68), Color(0.46, 0.39, 0.31), Color(0.38, 0.50, 0.42), Color(0.62, 0.10, 0.09), Color(0.56, 0.60, 0.66)]
	for i in ns.size():
		var k := int(ns[i])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = People.close_mesh(k)
		mm.instance_count = 1
		var c: Color = tops[k]
		c.a = [0.15, 0.1, 0.45, 0.9, 0.25, 0.2][k]
		mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, PI + float(o.giro)), Vector3((i - (ns.size() - 1) * 0.5) * float(o.sep), 0, 0)))
		mm.set_instance_color(0, c)
		mm.set_instance_custom_data(0, Color(float(o.fase), float(o.gait), [0, 1, 2, 3, 4, 0][k] + 8.0 * [1, 2, 0, 0, 3, 4][k], float(o.pose)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = float(o.fov)
	cam.position = Vector3(0, float(o.alto) + 0.12, float(o.lejos))
	cam.look_at(Vector3(0, float(o.alto), 0))
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(o.salida)
	get_tree().quit()
