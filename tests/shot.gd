extends Node3D
## Capturas para revisión visual: --  salida.png  s  hora  clima  cámara  [frames]
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]; var s := float(a[1]); var hour := float(a[2]); var wt := int(a[3]); var cm := int(a[4])
	Settings.data.gfx = Settings.PRESETS["pc"][int(a[6]) if a.size() > 6 else 3].duplicate()
	Settings.lite = a.size() > 6 and int(a[6]) == 0
	Settings.apply_viewport(get_viewport())
	var tr := Track.new(); add_child(tr)
	var t0 := Time.get_ticks_msec()
	await tr.load_track(a[8] if a.size() > 8 else "valdoria")
	print("carga del circuito: ", Time.get_ticks_msec() - t0, " ms")
	var at := Atmosphere.new(); add_child(at); at.setup(wt, hour)
	tr.set_night(at.night)
	var car := Car.create("tarvos_seren_gt", int(a[5]) if a.size() > 5 else 0, true)
	add_child(car)
	car.place(tr.data.frame(s, tr.data.sample(tr.data.line, s), 0.02), 0.0)
	car.track_s = s
	car.visual.set_lights(at.night > 0.3)
	car.wetness = at.wetness
	var fx := TyreEffects.new(); add_child(fx); fx.add_car(car)
	var rig := CameraRig.new(); add_child(rig); Settings.data.camera = cm % 10; rig.follow(car, tr)
	if cm >= 10:   # cámaras de estudio alrededor del coche
		rig.set_process(false)
		var ang := deg_to_rad([35.0, 200.0, 90.0, 0.0][cm - 10])
		for i in 30: await get_tree().physics_frame
		rig.cam.fov = 34
		rig.cam.global_position = car.global_transform * (Vector3(sin(ang), 0, -cos(ang)) * 7.2 + Vector3(0, 1.35, 0))
		rig.cam.look_at(car.global_position + Vector3(0, 0.55, 0))
	for i in (int(a[7]) if a.size() > 7 else 24):
		tr.update_lamps(s)
		at.follow(rig.cam.global_position, Vector3.ZERO, false, car.global_position.y)
		await get_tree().process_frame
		print('fotograma %d a los %d ms' % [i, Time.get_ticks_msec() - t0])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triángulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " VRAM MB ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576)
	get_tree().quit()
