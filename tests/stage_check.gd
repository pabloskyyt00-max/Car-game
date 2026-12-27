extends Node
## Comprueba cada tramo sin conducir: que no haya nada sólido sobre el camino, que el piso esté donde dicen los números
## y que cada punto tenga la superficie que le toca. -- tramos=a,b,…
func _ready() -> void:
	var o := {"tramos": ""}
	for a in OS.get_cmdline_user_args():
		var q := a.split("=")
		o[q[0]] = q[1] if q.size() > 1 else "1"
	RenderingServer.render_loop_enabled = false
	var bad := 0
	for sid in String(o.tramos).split(","): bad += await _run(sid)
	print("TRAMOS: %s" % ("TODO CORRECTO" if bad == 0 else "%d FALLOS" % bad))
	get_tree().quit(1 if bad > 0 else 0)


func _run(sid: String) -> int:
	var st := Stage.new()
	add_child(st)
	await st.load_track(sid)
	for i in 3: await get_tree().physics_frame
	var d := st.sd
	var sp := st.get_world_3d().direct_space_state
	var bad := 0
	var said := {}
	var worst := 0.0
	for i in range(3, d.n - 4):
		var s := i * d.step + 0.017      # nunca justo en la junta entre dos trozos
		var hw := d.half_width[i]
		var f := d.frame(s, 0.0, 0.0)
		# caja del ancho del camino más un palmo por cada lado
		var bx := BoxShape3D.new()
		bx.size = Vector3(2.0 * hw + 0.6, 1.0, 2.0)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = bx
		q.transform = f.translated_local(Vector3(0, 0.85, 0))
		q.collision_mask = 2
		for h in sp.intersect_shape(q, 6):
			var b: CollisionObject3D = h.collider
			var own := b.shape_find_owner(h.shape)
			var sh := b.shape_owner_get_shape(own, 0)
			var at := (b.global_transform * b.shape_owner_get_transform(own)).origin
			var key := "%d/%d" % [b.get_instance_id(), h.shape]
			if said.has(key): continue
			said[key] = true
			bad += 1
			if said.size() < 9:
				var pr := d.project(at)
				print("  %s s %d (%s): %s en lat %.1f, medio ancho %.1f, alto %.1f sobre el camino" % [sid, s, d.surf[i], sh.get_class(), pr.y, hw, at.y - d.y[i]])
		for k in [-0.9, -0.4, 0.0, 0.4, 0.9]:
			var p := d.point(s, k * hw)
			var r := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p - Vector3(0, 2.5, 0), 1)
			var hit := sp.intersect_ray(r)
			if hit.is_empty():
				bad += 1
				print("  %s s %d lat %.1f: SIN SUELO" % [sid, s, k * hw])
				continue
			var e: float = absf(hit.position.y - (st.road_h(i, k * hw) + (st.road_h(i + 1, k * hw) - st.road_h(i, k * hw)) * 0.0085))
			worst = maxf(worst, e)
			if e > 0.03 or int(hit.collider.get_meta("surface")) != d.surf[i] and d.surf[i] == d.surf[i - 1] and d.surf[i] == d.surf[i + 1]:
				bad += 1
				if bad < 12: print("  %s s %d lat %.1f: suelo %.2f, superficie %d y debía ser %d" % [sid, s, k * hw, hit.position.y - (st.road_h(i, k * hw) + (st.road_h(i + 1, k * hw) - st.road_h(i, k * hw)) * 0.0085), hit.collider.get_meta("surface"), d.surf[i]])
	print("%-12s puntos %d  obstáculos %d  suelo a %.3f como mucho  %s" % [sid, d.n, said.size(), worst, "bien" if bad == 0 else "MAL"])
	st.queue_free()
	await get_tree().process_frame
	return bad
