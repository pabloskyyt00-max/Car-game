extends Node
## Fotos del taller. Uso: -- <carpeta> <id:historia:semilla> <puesto[+acción]> ...   acciones: fuera (motor fuera), desarma, llegada=<s>, grua=<s>, quita=<pieza>
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Settings.lite = false
	Settings.data.gfx = Settings.PRESETS["pc"][1].duplicate()
	Settings.apply_viewport(get_viewport())
	SaveGame.data = SaveGame._defaults()
	SaveGame.data.money = 900000
	var q := a[1].split(":")
	var s := ShopScene.new()
	add_child(s)
	if a[1] == "todos":      # -- <carpeta> todos <puesto> <parte 0-2>: un vistazo a cada coche del catálogo
		var ids := VehicleSpec.list_ids()
		var only := FileAccess.get_file_as_string("user://solo.txt").split("\n", false) if FileAccess.file_exists("user://solo.txt") else PackedStringArray()
		for i in range(int(a[3]), ids.size(), 3):
			if not ids[i] in only and only.size() > 0: continue
			if "atras" in a and float(VehicleSpec.load_id(ids[i]).vis.get("engine_z", -1.0)) < 0.0: continue
			RenderingServer.render_loop_enabled = false
			SaveGame.data.scrap = {}
			var u := Scrap._adopt(Scrap.make(40 + i, 0, [], ids[i], "gripado"), 100, 0, "urgente")
			s.open(Scrap.project(u))
			s.go(a[2], true)
			for k in 50: await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for k in 2: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/t_%03d.png" % [a[0], i])
		get_tree().quit()
		return
	for x in a.slice(2):
		RenderingServer.render_loop_enabled = false
		var r := x.split("+")
		SaveGame.data.scrap = {}
		var l := Scrap.make(int(q[2]), 0, [], q[0], q[1])
		var u := Scrap._adopt(l, 100, 0, "urgente")
		var p := Scrap.project(u)
		s.open(p)
		s.go(r[0], true)
		var secs := 1.0
		for z in r.slice(1):
			if z in ["fuera", "desarma"]:
				for k in CarParts.engine_out_needs(p.id): _off(p, k)
				Scrap.lift_engine(p)
				if z == "desarma": for k in ["correa", "bujias", "admision", "inyeccion", "carburador", "alternador", "bomba_agua", "polea", "tapa_1", "tapa_2", "tapa_dist", "distribucion", "arboles_1", "arboles_2", "turbo_1", "escape_1", "escape_2", "culata_1", "culata_2", "carter"]: _off(p, k)
				s.go(r[0], true)
			elif z.begins_with("quita="):
				s.begin(z.substr(6), false)
				s.hold(true)
				secs = 0.9
			elif z.begins_with("grua="):
				for k in CarParts.engine_out_needs(p.id): _off(p, k)
				s.refresh()
				s.lift_engine()
				secs = float(z.substr(5))
			elif z.begins_with("llegada="):
				s.arrive()
				secs = float(z.substr(8))
			elif z == "mezcla":      # cada panel, en un paso distinto del trabajo de chapa
				p.body.dents = []
				Scrap.align(p)
				for k in p.parts: if k.begins_with("z"): p.parts[k][1] = 1
				s.refresh()
				var i := 0
				for zz in s.wreck.zm.list():
					s.wreck.fill(zz, [1, 3, 7, 15, 15][i % 5])
					i += 1
			elif z == "acabado":
				p.paint = 2
				for k in p.parts: p.parts[k] = [1.0, 1, 2, 1]
				Scrap.align(p)
				for zz in s.wreck.zm.list():
					p.body.pro[str(zz)] = 1
					p.body.zh[zz] = 0.0
				p.body.dents = []
				s.open(p)
				for zz in s.wreck.zm.list(): s.wreck.fill(zz, 15)
				s.go(r[0], true)
			elif z.begins_with("elige="): s.select(z.substr(6))
		# Con --fixed-fps 60, los fotogramas sin dibujar son muy cortos: se avanza el tiempo y solo se dibujan los últimos.
		for i in int(secs * 60.0): await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/s_%s_%s.png" % [a[0], q[0], x.replace("=", "").replace("+", "_")])
		s.hold(false)
		s._skip = true
		RenderingServer.render_loop_enabled = false
		for i in 90: await get_tree().process_frame
		s._skip = false
	RenderingServer.render_loop_enabled = true
	get_tree().quit()


func _off(p: Dictionary, k: String) -> void:
	if not p.parts.has(k): return
	for x in CarParts.of(p.id)[k].need: if Scrap.on(p, x): _off(p, x)
	Scrap.remove(p, k)
