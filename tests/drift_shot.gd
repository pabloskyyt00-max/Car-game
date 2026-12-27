extends Node
## Fotos del derrape: salida=/ruta/base id=d_tres calidad=1 en=80,170 (metros) tactil=0 menus=1
var m: Control


func _ready() -> void:
	var o := {"salida": "/tmp/d", "id": "d_tres", "calidad": "1", "en": "60", "tactil": "0"}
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
	if o.has("menus"):
		SaveGame.data.money = 900000
		SaveGame.data.slots = 6
		Career.buy("hoshiro_kanna", 5)
		Career.buy("hoshiro_oni", 3)
		SaveGame.data.cups = {"active": {}, "best": {}, "skill": {"d_eses": {"best": 9400.0, "medal": 2, "car": "hoshiro_oni", "notes": [6.0, 5.0, 9.0], "chain": 7200}, "d_tres": {"best": 11200.0, "medal": 3, "car": "hoshiro_shiden", "notes": [6.0, 5.0, 9.0], "chain": 8800}}}
		SaveGame.data.stats.chain = 8800
		m.cups.tab = 5
		m.stack = [m.page_home, m.cups.page_cups]
		m._rebuild()
		await _shot(o.salida + "_lista")
		m.go(m.cups.page_drift.bind("d_eses"))
		await _shot(o.salida + "_ficha")
		get_tree().quit()
		return
	await m.start(Drift.config(o.id))
	var g: Game = m.game
	var T := preload("res://tests/drift_test.gd").new()
	T.game = g
	T.G = float(o.get("g", "6.2"))
	for i in int(o.get("camara", "0")): g.rig.next()
	g.skill.pilot = func(_dt: float) -> void: T._fine(g.player)
	for s in String(o.en).split(","):
		while g.skill.state != Skill.DONE and g.skill.gone < float(s): await get_tree().process_frame
		await _shot("%s_%s" % [o.salida, s])
	for i in 3000:
		if not m.stack.is_empty(): break
		await get_tree().process_frame
	if not m.stack.is_empty(): await _shot(o.salida + "_juez")
	get_tree().quit()


func _shot(p: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p + ".png")
	RenderingServer.render_loop_enabled = false
