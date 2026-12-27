extends Node3D
## Busca explanadas llanas y despejadas: lot_scan -- x,z x,z …   (centros a mirar, 300 m alrededor)
func _ready() -> void:
	var w := OpenWorld.new()
	add_child(w)
	var cs := []
	for a in OS.get_cmdline_user_args(): cs.append(Vector3(float(a.get_slice(",", 0)), 30, float(a.get_slice(",", 1))))
	await w.load_world("aldamar", cs[0])
	var sp := get_world_3d().direct_space_state
	for c: Vector3 in cs:
		await w.fill(c)
		for i in 3: await get_tree().physics_frame
		var n := 60
		var st := 5.0
		var h := []
		for j in n:
			for i in n:
				var p := Vector3(c.x + (i - n / 2) * st, 0, c.z + (j - n / 2) * st)
				var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 420, 0), p - Vector3(0, 20, 0), 3)
				var r := sp.intersect_ray(q)
				var y := -999.0
				if not r.is_empty() and r.normal.y > 0.995:
					y = r.position.y
					var l := w.net.locate(r.position, 40.0)
					if not l.is_empty() and l[3] < l[0].hw + 4.0: y = -999.0
					else:      # nada en medio a la altura de un coche
						for d in [Vector3(st, 0, 0), Vector3(0, 0, st)]:
							var b := PhysicsRayQueryParameters3D.create(r.position + Vector3(0, 0.8, 0), r.position + Vector3(0, 0.8, 0) + d, 3)
							if not sp.intersect_ray(b).is_empty(): y = -999.0
				h.append(y)
		# rectángulos libres más grandes con desnivel pequeño
		var got := []
		for a in [[12, 7], [7, 12], [9, 6], [6, 9], [7, 5], [5, 7]]:
			for j in range(0, n - a[1]):
				for i in range(0, n - a[0]):
					var lo := 1e9
					var hi := -1e9
					for y in a[1] + 1:
						for x in a[0] + 1:
							var v: float = h[(j + y) * n + i + x]
							lo = minf(lo, v)
							hi = maxf(hi, v)
						if lo < -900.0: break
					if lo < -900.0 or hi - lo > 0.045 * st * maxf(a[0], a[1]): continue
					var o := Vector2(c.x + (i - n / 2 + a[0] * 0.5) * st, c.z + (j - n / 2 + a[1] * 0.5) * st)
					if got.any(func(g: Array) -> bool: return g[0].distance_to(o) < 45.0): continue
					got.append([o, a[0] * st, a[1] * st, lo, hi])
		print("== ", c, " ", w.net.place_name(c), ": ", got.size())
		for g in got.slice(0, 9): print("   %s  %d×%d  y %.2f–%.2f" % [g[0], g[1], g[2], g[3], g[4]])
	get_tree().quit()
