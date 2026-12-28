extends Node3D
## Fotos de los vinilos sobre los coches, en el expositor: coche= lados= capas=muestra|todas
var out := ""


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.get_slice("=", 1)
	return d


static func L(s: int, z: int, x: float, y: float, w: float, h: float, c: Color, more := {}) -> Dictionary:
	var l := Vinyl.layer(s, z)
	l.merge({"x": x, "y": y, "w": w, "h": h, "c": c}, true)
	l.merge(more, true)
	return l


static func sample() -> Array:
	var red := Color(0.85, 0.06, 0.05)
	var dark := Color(0.03, 0.035, 0.05)
	return [
		L(33, 0, 0.42, 0.55, 0.62, 0.17, red, {"sym": true, "o": 14, "oc": Color(1.0, 0.75, 0.1), "flip": false}),
		L(Vinyl.FADE, 0, 0.12, 0.6, 0.22, 0.26, dark, {"sym": true}),
		L(Vinyl.TEXT, 0, 0.62, 0.60, 0.22, 0.05, Color(1, 1, 1), {"sym": true, "t": "VÉRTICE", "f": 1, "o": 30, "oc": dark}),
		L(68, 0, 0.83, 0.38, 0.09, 0.09, dark, {"sym": true}),
		L(Vinyl.TEXT, 0, 0.45, 0.80, 0.30, 0.02, dark, {"sym": true, "t": "ABCÑ 0123", "f": 4}),
		L(0, 2, 0.5, 0.5, 1.1, 0.07, red),
		L(0, 2, 0.5, 0.42, 1.1, 0.012, dark, {"sym": true}),
		L(60, 2, 0.16, 0.5, 0.12, 0.12, Color(0.95, 0.95, 0.95), {"r": -90.0, "o": 20}),
		L(Vinyl.TEXT, 2, 0.50, 0.5, 0.16, 0.045, Color(1, 1, 1), {"t": "27", "f": 9, "r": 90.0}),
		L(Vinyl.TEXT, 3, 0.5, 0.62, 0.20, 0.03, Color(1, 1, 1), {"t": "FRENTE", "f": 2, "o": 20}),
		L(Vinyl.TEXT, 4, 0.5, 0.52, 0.20, 0.03, dark, {"t": "DETRÁS", "f": 2}),
		L(46, 4, 0.2, 0.5, 0.05, 0.05, red, {"sym": true}),
	]


func _ready() -> void:
	RenderingServer.render_loop_enabled = false      # solo con --fixed-fps
	out = _arg("salida", "user://")
	var id := _arg("coche", "hoshiro_kanna")
	var code := Vinyl.encode(sample())
	print("código de %d letras, %d capas" % [code.length(), Vinyl.count(code)])
	var s := Showroom.new()
	add_child(s)
	s.show_car(id, {"paint": int(_arg("pintura", "0")), "art": code})
	s.shift = 0.0
	s._shift = 0.0
	s.dist = float(_arg("dist", "6.4"))
	for i in 40: await get_tree().physics_frame
	RenderingServer.render_loop_enabled = true
	while VinylPress.pending(): await get_tree().process_frame
	if _arg("casas", "") != "":      # los diseños de la casa, uno tras otro
		for i in _arg("casas", "").split(","):
			s.visual.set_look(Look.of({"paint": int(_arg("pintura", "0")), "art": VinylHouse.code(int(i))}))
			while VinylPress.pending(): await get_tree().process_frame
			for v in [["a", -1.0, 0.26], ["b", -PI / 2, 1.35], ["c", 2.3, 0.3]]:
				s.yaw = v[1]
				s.pitch = v[2]
				s._idle = -100.0
				for k in 5: await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s_%02d%s.png" % [out, int(i), v[0]])
		get_tree().quit()
		return
	if _arg("lamina", "") != "": s.visual.paint_mat.get_shader_parameter("art").get_image().save_png(out + "_lamina.png")
	for v in [["izq", -PI / 2, 0.05], ["der", PI / 2, 0.05], ["arriba", -PI / 2, 1.35], ["frente", 0.0, 0.08], ["detras", PI, 0.08], ["tres", -0.75, 0.30], ["trescuartos", 2.4, 0.35]]:
		s.yaw = v[1]
		s.pitch = v[2]
		s._yaw_v = 0.0
		s._idle = -100.0
		for i in 6: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, v[0]])
	get_tree().quit()
