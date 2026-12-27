extends Node
## Fotos de la policía: salida=/ruta/base vistas=coches,caza,control,buscar nivel=3 en=0 hora=17 clima=0 calidad=2 modelos=id,id
var g: Roam
var o := {"salida": "/tmp/p", "vistas": "caza", "nivel": "3", "en": "0", "hora": "17", "clima": "0", "calidad": "2", "coche": "hoshiro_ronin", "seg": "14", "modelos": "dunmore_marshal,solenne_athis,kessin_540,norrland_fjell,arrizu_galerna,kessin_tourer,tarvos_ponente,hoshiro_raijin,tarvos_vento"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.data.dynamic_res = false
	Settings.set_quality(int(o.calidad))
	RenderingServer.render_loop_enabled = false      # solo vale con --fixed-fps
	g = Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": o.coche, "trial": true, "uid": 0, "start": int(o.en), "seed": 7, "traffic": 1.0, "weather": int(o.clima), "hour": float(o.hora), "hour_speed": 0.0, "police": 2}, true)
	await g.build(cfg)
	print("mundo %d ms" % Time.get_ticks_msec())
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50
	cam.far = 3000
	for v in String(o.vistas).split(","):
		match v:
			"coches":
				g.ui.visible = false
				var i := 0
				for id in String(o.modelos).split(","):
					var u := PoliceUnit.new()
					u.setup(g.police, id, 3 + i, {})
					g.add_child(u.car)
					var xf := g.player.global_transform.translated_local(Vector3(3.6 * (i % 3) - 3.6, 0.05, -9.0 - 7.0 * (i / 3)))
					u.car.place(xf)
					u.car.input.handbrake = 1.0
					u.lights(i % 2 == 0)
					i += 1
				for k in 90: await get_tree().physics_frame
				var p := g.player.global_transform
				for q in [["a", Vector3(-9.5, 2.6, -2.0), Vector3(-0.6, 0.6, -13.0)], ["b", Vector3(9.0, 3.2, -30.0), Vector3(0.4, 0.5, -15.0)]]:
					cam.global_transform = Transform3D(Basis(), p * (q[1] as Vector3)).looking_at(p * (q[2] as Vector3))
					cam.current = true
					await _shot(v + q[0])
			"caza", "control", "buscar":
				var pt: Node = load("res://tests/police_test.gd").new()
				pt.g = g
				pt.rng.seed = 5
				g.set_physics_process(false)
				g.police.hunt(float(o.nivel) + 0.4, "134 km/h en zona de 50")
				for k in int(float(o.seg) * 120.0):
					await get_tree().physics_frame
					pt.on_tick()
					pt.flee(0.75)
					if g.police.phase == Police.CAUGHT: break
					if v == "caza" and k > 600 and g.police.units.any(func(u: PoliceUnit) -> bool: return g.player.to_local(u.car.global_position).z < 0.0 and u.dist < 30.0 and u.sees): break
					if v == "control" and g.police.blocks.size() and g.police.blocks[0].pos.distance_to(g.player.global_position) < 60.0: break
					if v == "control": g.police._block_t = minf(g.police._block_t, 1.0)
				if v == "buscar":
					for u in g.police.units.duplicate(): g.police._drop(u)
					g.police.units.clear()
					g.police.phase = Police.SEARCH
					g.police.ring = 160.0
					g.police.lost = 7.0
				if v == "control" and g.police.blocks.size():
					var b: Dictionary = g.police.blocks[0]
					var c: Vector3 = b.pos
					var d := (g.player.global_position - c)
					d.y = 0.0
					cam.global_transform = Transform3D(Basis(), c + d.normalized() * 15.0 + Vector3(2.5, 3.0, 0)).looking_at(c + Vector3(0, 0.5, 0))
					cam.current = true
				await _shot(v)
				pt.free()
	get_tree().quit()


func _shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in (10 if int(o.calidad) > 0 else 4): await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [o.salida, n])
	print("foto %s %d ms" % [n, Time.get_ticks_msec()])
	RenderingServer.render_loop_enabled = false
