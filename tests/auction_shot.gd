extends Node
## Fotos de la subasta: salida=/ruta/base vistas=sala,puja,mia,aplauso,vender calidad=1 tactil=0
var m: Control
var o := {"salida": "/tmp/s", "vistas": "sala", "calidad": "1", "tactil": "0", "sel": "3"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Cloud.leave()
	Cloud.url = "http://127.0.0.1:9"
	SaveGame.set_block_signals(true)
	SaveGame.new_game()
	SaveGame.data.money = 900000
	Career.buy("hoshiro_kanna", 5)
	Career.buy("kessin_340c", 3)
	SaveGame.data.money = 182500
	Settings.data.dynamic_res = false
	Settings.set_quality(int(o.calidad))
	RenderingServer.render_loop_enabled = false      # solo vale con --fixed-fps
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	for i in 4: await get_tree().process_frame
	if o.tactil == "1":
		Settings.data.touch_force = true
		m._scale_ui()
	var A: AuctionPages = m.auction
	A.sel = int(o.sel)
	m.go(A.page_hall)
	for v in String(o.vistas).split(","):
		match v:
			"sala": for i in 20: await get_tree().process_frame
			"folleto":
				m.go(A.page_lot)
				for i in 8: await get_tree().process_frame
			"puja", "mia":
				if A.live == null: A._enter()
				var want := (func() -> bool: return A.live.bids >= 5 and A.live.leader >= 0 and A.live.quiet > 0.25) if v == "puja" else (func() -> bool: return A.live.leader == Bidding.ME and A.live.quiet > 0.4)
				for i in 4000:
					if v == "mia" and A.live.leader != Bidding.ME and A.live.price > 0: A._bid(A.live.ask)
					await get_tree().process_frame
					if A.live == null or want.call(): break
			"aplauso":
				for i in 9000:
					if A.live == null or A.live.over(): break
					if A.live.leader != Bidding.ME: A._bid(A.live.ask)
					await get_tree().process_frame
				for i in 20: await get_tree().process_frame
			"recibo":
				for i in 400:
					await get_tree().process_frame
					if A._top() == "page_result": break
			"vender":
				m.stack = [m.page_home, A.page_hall]
				m.go(A.page_consign)
				for i in 8: await get_tree().process_frame
		m.stage.snap()
		RenderingServer.render_loop_enabled = true
		for i in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [o.salida, v])
		print("foto %s %d ms" % [v, Time.get_ticks_msec()])
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
