extends Node
## Una carrera de motos entera dentro del juego de verdad (menús aparte): parrilla, marcador, mandos táctiles, cámaras, fantasma y resultados.
##   coche=id pista=id rivales=n vueltas=n clima=0..5 hora=h dif=0..3 segundos=s modo=carrera|crono|entreno prestada tactil calidad=0..2
##   fotos=4,9.5 camaras=0,1,2 salida=<ruta sin .png>
var o := {"coche": "hoshiro_ikazuchi", "pista": "valdoria", "rivales": "5", "vueltas": "1", "clima": "0", "hora": "14", "dif": "2", "segundos": "0", "modo": "carrera", "fotos": "", "camaras": "0", "salida": "", "calidad": "2"}
var bad := 0
var falls := {}


func ok(c: bool, t: String) -> void:
	print("  bien  " if c else "FALLO  ", t)
	if not c: bad += 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "1"
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	SaveGame.data.money = 900000
	SaveGame.data.licences = ["D", "C", "B", "A", "S"]
	Settings.data.dynamic_res = false
	Settings.data.touch_force = o.has("tactil")
	Settings.data.radio_race = 0
	Settings.set_quality(int(o.calidad))
	var uid := Career.buy(o.coche, 3)
	Career.select(uid)
	RenderingServer.render_loop_enabled = o.salida == ""      # solo dibuja para las fotos; hace falta --fixed-fps
	var cfg := Game.default_config()
	cfg.merge({"mode": {"carrera": RaceSession.Mode.RACE, "crono": RaceSession.Mode.TIME_TRIAL, "entreno": RaceSession.Mode.PRACTICE}[o.modo], "track": o.pista, "laps": int(o.vueltas), "rivals": int(o.rivales),
		"weather": int(o.clima), "hour": float(o.hora), "difficulty": int(o.dif), "seed": 5, "grid": 1}, true)
	var g := Game.new()
	add_child(g)
	await g.build(cfg)
	ok(g.player is Moto, "llevo una moto: %s" % g.player.spec.display_name())
	ok(g.cars.all(func(c: Car) -> bool: return c is Moto), "toda la parrilla va en moto: %s" % ", ".join(g.cars.map(func(c: Car) -> String: return c.spec.model)))
	ok(g.ghost.get_child(0) is BikeLite, "el fantasma es una moto")
	for c: Moto in g.cars:
		falls[c] = 0
		c.fell.connect(func(k: String) -> void:
			falls[c] += 1
			print("  CAÍDA %s (%s) a los %.1f s, en el metro %.0f a %.0f km/h" % [c.driver_name, k, g.session.clock, c.track_s, c.speed * 3.6]))
	var out := []
	g.results_ready.connect(func(r: Array) -> void: out.append(r))
	g.session._give_ai(g.player, 0.9, 0.5, 1.0, 3)
	var shots := Array(String(o.fotos).split(",", false)).map(func(x: String) -> float: return float(x))
	var cams := Array(String(o.camaras).split(",", false)).map(func(x: String) -> int: return int(x))
	var n := 0
	var top := 0.0
	var tip := 0.0
	var end := float(o.segundos)
	while true:
		await get_tree().process_frame
		var t: float = g.session.clock
		top = maxf(top, g.player.speed)
		tip = maxf(tip, absf((g.player as Moto).lean))
		if n < shots.size() and t >= shots[n]:
			g.rig.set_mode(cams[n % cams.size()])
			RenderingServer.render_loop_enabled = true
			for i in 4: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [o.salida, n])
			RenderingServer.render_loop_enabled = false
			n += 1
		if end > 0.0 and t >= end or end == 0.0 and out.size() or t > 420.0: break
	ok(top > 15.0, "corre: %.0f km/h de punta" % (top * 3.6))
	ok(tip > 0.4, "tumba: %.0f°" % rad_to_deg(tip))
	if end == 0.0:
		ok(out.size() > 0, "hay resultados")
		for r: Variant in out[0]: print("     %s" % str(r).left(170))
	print("     caídas: %s" % ", ".join(g.cars.map(func(c: Car) -> String: return "%s %d" % [c.driver_name, falls[c]])))
	print("=== ", "CORRECTO" if bad == 0 else "%d FALLOS" % bad, " ===")
	get_tree().quit(1 if bad else 0)
