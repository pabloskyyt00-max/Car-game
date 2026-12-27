extends Node
## Fotos del cambio de motor: salida=/ruta/base coche=dunmore_vandal motor=v8_62 calidad=1 tactil=0 ver=lista,ficha,coche,almacen,nada
var m: Control


func _ready() -> void:
	var o := {"salida": "/tmp/m", "coche": "hoshiro_sori", "motor": "v8_62", "calidad": "1", "tactil": "0", "ver": "lista,ficha,coche,puesto", "fam": "0"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Cloud.leave()
	Cloud.url = "http://127.0.0.1:9"
	SaveGame.set_block_signals(true)
	SaveGame.new_game()
	Settings.data.dynamic_res = false
	Settings.set_quality(int(o.calidad))
	RenderingServer.render_loop_enabled = false      # solo vale con --fixed-fps
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	for i in 4: await get_tree().process_frame
	if o.tactil == "1":
		Settings.data.touch_force = true
		m._scale_ui()
	SaveGame.data.money = 90000000
	SaveGame.data.slots = 6
	var u := Career.buy(o.coche, VehicleSpec.peek(o.coche).default_paint)
	SaveGame.data.money = 900000
	m.garage.tab = 5
	m.engines.fam = int(o.fam)
	m.stack = [m.page_home, m.garage.page_garage, m.garage.page_workshop.bind(u)]
	m._rebuild()
	var l := String(o.ver).split(",")
	if "lista" in l: await _shot(o.salida + "_lista")
	if Engines.closed(o.coche) == "":
		m.go(m.engines.page_engine.bind(u, o.motor, -1))
		if "ficha" in l: await _shot(o.salida + "_ficha")
		if "coche" in l:
			m.engines.in_car = true
			m._rebuild()
			await _shot(o.salida + "_coche")
		if "puesto" in l:
			Engines.store().append({"id": "i5_23", "up": {"engine": 2}, "dmg": 0.12})
			Engines.store().append({"id": "v12_60tt", "up": {}, "dmg": 0.0})
			print("montar: ", Engines.cannot_fit(Career.car(u), o.motor))
			m.engines._mount(u, o.motor, -1)
			await _shot(o.salida + "_puesto")
	get_tree().quit()


func _shot(f: String) -> void:
	for i in 100: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(f + ".png")
	RenderingServer.render_loop_enabled = false
