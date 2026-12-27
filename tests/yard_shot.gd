extends Node
## Fotos del desguace. Uso: -- <carpeta> <id:historia:semilla:giro> ...
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Settings.lite = false
	Settings.data.gfx = Settings.PRESETS["pc"][1].duplicate()
	Settings.apply_viewport(get_viewport())
	SaveGame.data = SaveGame._defaults()
	RenderingServer.render_loop_enabled = false
	var s := YardScene.new()
	add_child(s)
	for x in a.slice(1):
		var q := x.split(":")
		var l := Scrap.make(int(q[2]), 0, [], q[0], q[1])
		s.show_lot(l)
		s.show_row(Scrap.lots(), l)
		s.yaw = float(q[3])
		s.dist = 8.5
		s.snap()
		await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/s_%s_%s.png" % [a[0], "yard", x.replace(":", "_")])
		RenderingServer.render_loop_enabled = false
	RenderingServer.render_loop_enabled = true
	get_tree().quit()
