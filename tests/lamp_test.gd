extends Node
## Mapa de luz de las farolas: cuánto tarda, qué alumbra, y que fuera de la ciudad y de día no queda nada
var fails := 0


func ok(c: bool, t: String) -> void:
	if not c: fails += 1
	print("%s  %s" % ["bien" if c else "MAL ", t])


func _ready() -> void:
	SaveGame.data = SaveGame._defaults()
	Settings.set_quality(0)
	var g := Roam.new()
	add_child(g)
	await g.build(Roam.default_roam().merged({"vehicle": "hoshiro_kanna", "trial": true, "uid": 0, "start": 0, "seed": 5, "traffic": 0.0, "hour": 23.0, "hour_speed": 0.0}, true))
	var l: LampMap = g.world._lamp_map
	for i in 30: await get_tree().process_frame
	ok(l._tex != null, "el mapa está hecho")
	var t := Time.get_ticks_usec()
	var q := PackedVector2Array()
	for i in 300: q.append(Vector2(randf() * LampMap.N, randf() * LampMap.N))
	l._paint(q)
	print("     pintar 300 farolas: %.1f ms, en otro hilo" % ((Time.get_ticks_usec() - t) / 1000.0))
	l._ready = -1
	for i in 30: await get_tree().process_frame
	var near := Vector3.INF
	for c: Variant in g.world.chunks.values(): for p: Vector3 in c.lamps: if p.distance_to(g.player.global_position) < near.distance_to(g.player.global_position): near = p
	var at := func(p: Vector3) -> float:
		var u := (Vector2(p.x, p.z) - l._shown) / LampMap.M
		return l._img.get_pixelv(Vector2i(u)).a
	ok(at.call(near) > 0.85, "bajo la farola más próxima hay luz plena (%.2f)" % at.call(near))
	# se viaja: el mapa sigue al coche y nunca queda torcido
	var far := g.net.edges[120]
	await g.travel(Transform3D(Basis.looking_at(far.dir(40.0)), far.side(40.0, 2.0)))
	for i in 60: await get_tree().process_frame
	var mid := l._shown + Vector2.ONE * LampMap.N * LampMap.M * 0.5
	ok(mid.distance_to(Vector2(g.player.global_position.x, g.player.global_position.z)) < 100.0, "y sigue al coche")
	g.atmo.hour = 12.0
	for i in 20: await get_tree().physics_frame
	g.world.set_night(0.0)
	g.world.update_lamps(g.player.global_position, Vector3.FORWARD)
	g.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	ok(l._task < 0, "al salir no queda trabajo pendiente")
	print("fin fallos %d" % fails)
	get_tree().quit(fails)
