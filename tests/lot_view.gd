extends Node3D
## Vista desde arriba: lot_view -- salida=/dir x,z,alto …
func _ready() -> void:
	var out := ""
	var cs := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("salida="): out = a.substr(7)
		else: cs.append(a)
	var at := Atmosphere.new()
	add_child(at)
	at.setup(0, 12.0, 0.0)
	var w := OpenWorld.new()
	add_child(w)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 1500
	add_child(cam)
	cam.current = true
	RenderingServer.render_loop_enabled = false
	await w.load_world("aldamar", Vector3(float(cs[0].get_slice(",", 0)), 0, float(cs[0].get_slice(",", 1))))
	for q: String in cs:
		var x := float(q.get_slice(",", 0))
		var z := float(q.get_slice(",", 1))
		cam.size = float(q.get_slice(",", 2))
		cam.position = Vector3(x, 700, z)
		cam.rotation.x = -PI / 2
		await w.fill(Vector3(x, 0, z))
		w.set_process(false)
		RenderingServer.render_loop_enabled = true
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, x, z])
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
