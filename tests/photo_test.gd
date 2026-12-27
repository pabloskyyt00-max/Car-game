extends Node
## Modo foto en una partida de verdad: abrir con la tecla y desde la pausa, mover, filtros, disparar y volver.
## modo=pista|tramo|mundo  salida=<carpeta> (con pantalla: copia las fotos y captura los controles)  tactil
var m: Control
var arg := {}
var fails := 0


func ok(c: bool, t: String) -> void:
	print("%s %s: %s" % ["bien " if c else "MAL  ", arg.modo, t])
	if not c: fails += 1


func frames(n := 4) -> void:
	for i in n: await get_tree().process_frame


func until(f: Callable, secs: float) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		if f.call(): return true
		await get_tree().process_frame
	return f.call()


func press(t: String) -> void:
	for b in m.layer.find_children("*", "Button", true, false):
		if b.text.begins_with(t) and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			await frames()
			return
	ok(false, "no hay botón «%s»" % t)


func joy(b: JoyButton, on := true) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = b
	ev.pressed = on
	Input.parse_input_event(ev)


func has(t: String) -> bool:
	return m.layer.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text.begins_with(t) and b.is_visible_in_tree())


func shot(n: String) -> void:
	if not arg.has("salida"): return
	await frames(4)
	RenderingServer.render_loop_enabled = true
	await frames(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [arg.salida, arg.modo, n])
	RenderingServer.render_loop_enabled = false


func drag(b: MouseButtonMask, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = b
	e.relative = rel
	e.position = Vector2(1200, 400)
	m.photo._pad.gui_input.emit(e)


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args(): arg[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Cloud.leave()
	Cloud.url = "http://127.0.0.1:9"
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(1600, 900)
	await frames()
	Settings.data.quality = 0
	if arg.has("tactil"):
		Settings.data.touch_force = true
		m._scale_ui()
	if arg.has("salida"): RenderingServer.render_loop_enabled = false      # solo se dibuja al capturar: necesita --fixed-fps, y quitarlo si llega a haber partículas de GPU
	await _run()
	print("fin %s fallos %d (%d s)" % [arg.modo, fails, (Time.get_ticks_msec() - t0) / 1000])
	get_tree().quit(1 if fails else 0)


func _run() -> void:
	var cfg := Game.default_config()
	match arg.modo:
		"tramo": cfg = Rally.school_cfg("cala", 0, 10.0)
		"mundo": cfg = Roam.default_roam()
		_: cfg.merge({"rivals": 3, "laps": 2, "vehicle": arg.get("coche", "tarvos_seren_gt"), "trial": true}, true)
	m.start(cfg)
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run, 80.0), "partida cargada")
	var g: Game = m.game
	var ph: PhotoPage = m.photo
	await get_tree().create_timer(5.0 if arg.modo == "pista" else 2.0).timeout
	g.rig.set_mode(CameraRig.COCKPIT)
	await frames()
	# Con la tecla
	PlayerInput.last_device = "teclado"
	PlayerInput.photo_pressed.emit()
	await frames()
	var pos := g.player.global_position
	ok(ph.cam != null and ph.cam.current and get_tree().paused and ph.direct, "la tecla para la partida y abre la cámara libre")
	ok(not g.ui.visible and has("Hacer la foto") and has("Seguir conduciendo"), "sin marcadores y con sus controles")
	var a := ph.cam.global_position
	drag(MOUSE_BUTTON_MASK_LEFT, Vector2(220, 40))
	await frames()
	ok(ph.cam.global_position.distance_to(a) > 0.8, "arrastrar gira alrededor (%.1f m)" % ph.cam.global_position.distance_to(a))
	ph.zoom(0.6)
	await frames()
	var t := g.player.global_position + Vector3(0, 0.62, 0)
	ok(ph.cam.global_position.distance_to(t) < 3.6, "acercarse (%.1f m)" % ph.cam.global_position.distance_to(t))
	drag(MOUSE_BUTTON_MASK_RIGHT, Vector2(-150, 60))
	await frames()
	ok(ph.off.length() > 0.2, "mover el encuadre (%.2f m)" % ph.off.length())
	for i in 40: drag(MOUSE_BUTTON_MASK_LEFT, Vector2(0, -90))
	await frames()
	var q := PhysicsRayQueryParameters3D.create(ph.cam.global_position + Vector3(0, 0.02, 0), ph.cam.global_position + Vector3(0, -3, 0))
	var h := ph.cam.get_world_3d().direct_space_state.intersect_ray(q)
	ok(not h.is_empty(), "abajo del todo la cámara sigue sobre el suelo (%.2f m)" % (ph.cam.global_position.y - h.position.y if h else -1.0))
	ph.pitch = 0.16
	ph.off = Vector3.ZERO
	ph.dist = 5.5
	# Todos los controles del panel hacen algo
	var dead := []
	var tried := 0
	for c in m.layer.find_children("*", "Control", true, false):
		if not is_instance_valid(c) or not c.is_visible_in_tree(): continue
		var before := _state()
		if c is HSlider: c.value = c.max_value if c.value < (c.max_value + c.min_value) * 0.5 else c.min_value
		elif c is OptionButton and c.item_count > 1:
			c.select((c.selected + 2) % c.item_count)
			c.item_selected.emit(c.selected)
		elif c is CheckButton: c.button_pressed = not c.button_pressed
		else: continue
		tried += 1
		await frames()
		if _state() == before: dead.append(c.get_class())
	ok(tried >= 6 and dead.is_empty(), "%d controles, todos cambian la foto %s" % [tried, dead])
	await shot("controles")
	ph.roll = 0.0
	ph.fov = 40.0
	ph.filt = 1
	ph.light = 1.0
	ph.vig = 0.25
	ph.bars = false
	ph.who = 0
	ph.blur = 0.6
	ph.yaw = 2.45
	ph.off = Vector3.ZERO
	m._rebuild()
	await frames()
	await shot("vivo")
	await press("Quitar los controles")
	ok(not has("Seguir conduciendo") and has("Controles") and has("Hacer la foto"), "se quitan los controles y quedan en la esquina")
	if DisplayServer.get_name() != "headless":
		for i in PhotoPage.FILTERS.size() if arg.has("filtros") else 1:
			ph.filt = i if arg.has("filtros") else 4
			ph._paint()
			var k := ph.shots
			RenderingServer.render_loop_enabled = true
			await press("Hacer la foto")
			ok(await until(func() -> bool: return ph.shots == k + 1, 15.0), ph.last)
			RenderingServer.render_loop_enabled = false
			await get_tree().create_timer(1.1, true).timeout
		var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("VERTICE") if "Imágenes" in ph.last else "user://fotos"
		var l := DirAccess.get_files_at(dir)
		var im := Image.load_from_file(dir.path_join(l[-1])) if l.size() else null
		ok(im != null and im.get_size() == get_window().size and l.size() == ph.shots, "%d fotos en el disco, de %s" % [l.size(), im.get_size() if im else "?"])
		for x in l: DirAccess.copy_absolute(dir.path_join(x), "%s/%s_foto_%s" % [arg.salida, arg.modo, x.replace(" ", "_")])
		ok(has("Controles"), "los controles vuelven tras la foto")
	await press("Controles")
	await press("Seguir conduciendo")
	ok(ph.cam == null and g.rig.cam.current and not get_tree().paused and g.ui.visible and m.stack.is_empty() and g.rig.is_inside(), "vuelve a la cámara de antes y sigue la partida")
	ok(g.player.global_position.distance_to(pos) < 3.0, "el coche no se ha movido mientras tanto")
	# Desde la pausa
	m.pause()
	await frames()
	await press("Modo foto")
	ok(ph.cam != null and not ph.direct and has("Volver"), "se abre desde la pausa")
	m.back()
	await frames()
	ok(ph.cam == null and g.rig.cam.current and get_tree().paused and has("Continuar"), "y vuelve a la pausa")
	# Con el mando: la palanca derecha gira, el gatillo acerca, la cruceta mueve los controles sin disparar y B sale
	m.resume()
	await frames()
	joy(JOY_BUTTON_DPAD_RIGHT)
	await frames()
	ok(PlayerInput.last_device == "mando" and ph.cam != null, "la cruceta a la derecha abre el modo foto")
	joy(JOY_BUTTON_DPAD_RIGHT, false)
	await frames()
	var y0: float = ph.yaw
	var d0 := ph.dist
	for z in [[JOY_AXIS_RIGHT_X, 1.0], [JOY_AXIS_TRIGGER_RIGHT, 1.0]]:
		var ax := InputEventJoypadMotion.new()
		ax.axis = z[0]
		ax.axis_value = z[1]
		Input.parse_input_event(ax)
	await get_tree().create_timer(0.4).timeout
	ok(absf(wrapf(ph.yaw - y0, -PI, PI)) > 0.1 and ph.dist < d0 - 0.2, "palanca y gatillo: gira %.2f rad y se acerca a %.1f m" % [wrapf(ph.yaw - y0, -PI, PI), ph.dist])
	for z in [JOY_AXIS_RIGHT_X, JOY_AXIS_TRIGGER_RIGHT]:
		var ax := InputEventJoypadMotion.new()
		ax.axis = z
		Input.parse_input_event(ax)
	ok(m.pad._hints.any(func(h: Array) -> bool: return h[1] == "Girar la cámara"), "la leyenda lo explica")
	var n0 := ph.shots
	for b in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT]:
		joy(b)
		await frames()
		joy(b, false)
		await frames()
	ok(ph.shots == n0 and not ph._busy, "mover los controles no dispara")
	joy(JOY_BUTTON_B)
	await frames()
	joy(JOY_BUTTON_B, false)
	await frames()
	ok(ph.cam == null and m.stack.is_empty() and not get_tree().paused, "B sigue conduciendo")
	PlayerInput.last_device = "teclado"
	m.pause()
	await frames()
	# Cancelar sale
	m.resume()
	await frames()
	PlayerInput.photo_pressed.emit()
	await frames()
	ok(ph.cam != null, "se puede abrir otra vez")
	var e := InputEventAction.new()
	e.action = "ui_cancel"
	e.pressed = true
	m._unhandled_input(e)
	await frames()
	ok(ph.cam == null and not get_tree().paused and m.stack.is_empty(), "cancelar sigue conduciendo")
	m.pause()
	await frames()
	await press("Modo foto")
	m.leave_game([m.page_home])
	await frames(8)
	ok(m.game == null and ph.cam == null, "cerrar la partida desde dentro no deja nada colgado")


func _state() -> String:
	var p: PhotoPage = m.photo
	return str([p.fov, p.roll, p.blur, p.filt, p.light, p.vig, p.bars, p.who])
