extends Node3D
## Revisión de circuitos: -- <circuito> [<circuito>…]
## Recorre cada pista disparando rayos: la calzada es asfalto continuo y a su cota, no hay nada en medio y los muros están cerrados.
func _ready() -> void:
	var bad := 0
	for id in OS.get_cmdline_user_args(): bad += await _check(id)
	print("RESULTADO ", "TODO CORRECTO" if bad == 0 else "%d FALLOS" % bad)
	get_tree().quit(0 if bad == 0 else 1)


func _check(id: String) -> int:
	var t0 := Time.get_ticks_msec()
	var tr := Track.new()
	add_child(tr)
	await tr.load_track(id)
	for i in 3: await get_tree().physics_frame
	var ms := Time.get_ticks_msec() - t0
	var d := tr.data
	var sp := get_world_3d().direct_space_state
	var err := {}
	var worst := 0.0
	var note := func(k: String, s: float, x: float) -> void:
		if not err.has(k): err[k] = []
		err[k].append([snappedf(s, 1.0), snappedf(x, 0.01)])
	var rays := 0
	for q in int(d.length / 3.0):
		var s := q * 3.0
		var hw := d.sample(d.half_width, s)
		for k in 9:
			var lat := lerpf(-hw + 0.4, hw - 0.4, k / 8.0)
			var p := d.point(s, lat)
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.5, 0), p - Vector3(0, 2, 0), 1))
			rays += 1
			if not h.is_empty() and absf(h.position.y - p.y) > 0.06:      # el rayo puede colarse justo por una arista: se repite 2 cm al lado
				var o := d.right(s) * 0.02 + d.forward(s) * 0.02
				h = sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + o + Vector3(0, 2.5, 0), p + o - Vector3(0, 2, 0), 1))
			if h.is_empty(): note.call("agujero", s, lat); continue
			var e: float = h.position.y - p.y
			worst = maxf(worst, absf(e))
			if int(h.collider.get_meta("surface")) != 0: note.call("no es asfalto (%s)" % Surfaces.NAMES[int(h.collider.get_meta("surface"))], s, lat)
			elif absf(e) > 0.06: note.call("escalón", s, e)
		var c := d.point(s, 0.0) + Vector3(0, 0.55, 0)
		for side in [-1.0, 1.0]:      # muros cerrados a ambos lados, fuera de la calzada
			var lim: float = d.sample(d.lim_l if side < 0.0 else d.lim_r, s)
			var foot: Vector3 = d.point(s, side * (hw + lim - 0.8))
			var gr := sp.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3(0, 12, 0), foot - Vector3(0, 12, 0), 1))
			if gr.is_empty(): note.call("sin suelo junto al muro", s, side); continue
			var from: Vector3 = gr.position + Vector3(0, 0.5, 0)
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d.right(s) * side * 4.0, 2))
			var x := sp.intersect_ray(PhysicsRayQueryParameters3D.create(c, d.point(s, side * (hw - 0.3)) + Vector3(0, 0.55, 0), 2))
			if not x.is_empty(): note.call("obstáculo en la calzada", s, side)
			rays += 3
			if h.is_empty(): note.call("muro abierto", s, side)
		var ahead := d.point(s + 3.0, 0.0) + Vector3(0, 0.55, 0)
		if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(c, ahead, 3)).is_empty(): note.call("algo cruza la pista", s, 0.0)
	for i in 12:
		var g := d.grid_frame(i).origin
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3(0, 1, 0), g - Vector3(0, 1, 0), 1))
		if h.is_empty() or int(h.collider.get_meta("surface")) != 0: note.call("puesto de parrilla fuera del asfalto", i, 0.0)
	print("%-11s %5.0f m · %d rayos · desvío máx %.1f cm · carga %d ms · %s" % [id, d.length, rays, worst * 100.0, ms, "bien" if err.is_empty() else "MAL"])
	for k in err: print("    %s: %d puntos, p. ej. %s" % [k, err[k].size(), str(err[k].slice(0, 5))])
	tr.queue_free()
	for i in 2: await get_tree().physics_frame
	return err.size()
