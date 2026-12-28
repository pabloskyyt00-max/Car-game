extends Node3D
## Busca sitios llanos y despejados junto a las carreteras para aparcar un coche o esconderlo. Uso: -- parte=0/4 salida=fichero.json
func _ready() -> void:
	var o := {"parte": "0/4", "salida": "user://sitios.json"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var me := int(String(o.parte).get_slice("/", 0))
	var of := int(String(o.parte).get_slice("/", 1))
	var w := OpenWorld.new()
	add_child(w)
	await w.load_world("aldamar", Vector3(0, 10, 1040))
	var cells := {}
	for e: RoadNet.Edge in w.net.edges:
		if e.lanes.is_empty() or e.type != RoadNet.RURAL: continue
		var s := e.ia + 30.0
		while s < e.length - e.ib - 30.0:
			for way in [-1.0, 1.0]:
				var p := e.side(s, e.hw * way)
				var k := w.key_of(p)
				if not cells.has(k): cells[k] = []
				cells[k].append([e, s, way])
			s += 60.0
	var out := []
	var keys := cells.keys()
	keys.sort()
	var box := BoxShape3D.new()
	for i in keys.size():
		if i % of != me: continue
		var l: Array = cells[keys[i]]
		var mid: Vector3 = (l[0][0] as RoadNet.Edge).side(l[0][1], 0.0)
		await w.fill(mid)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var sp := get_world_3d().direct_space_state
		for q in l:
			var e: RoadNet.Edge = q[0]
			for off in [3.6, 15.0, 22.0, 30.0]:
				var c := e.side(q[1], (e.hw + off) * q[2])
				if not w.solid_at(c): continue
				var d := e.dir(q[1])
				var r := Vector3(-d.z, 0, d.x).normalized()
				var ys := []
				var ok := true
				for t in [[0, 0], [1, 2.4], [-1, 2.4], [1, -2.4], [-1, -2.4]]:
					var a := c + r * float(t[0]) + d * float(t[1])
					var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3.UP * 25.0, a - Vector3.UP * 25.0, 3))
					if h.is_empty() or h.normal.y < 0.90:
						ok = false
						break
					ys.append(h.position.y)
				if not ok: continue
				var lo: float = ys.min()
				var hi: float = ys.max()
				if hi - lo > 0.42: continue
				box.size = Vector3(3.2, 1.6, 6.4)
				var x := PhysicsShapeQueryParameters3D.new()
				x.shape = box
				x.transform = Transform3D(Basis.looking_at(d), Vector3(c.x, hi + 1.25, c.z))
				x.collision_mask = 2
				if not sp.intersect_shape(x, 1).is_empty(): continue
				var edge_y := e.side(q[1], e.hw * q[2]).y
				# ¿se ve desde la carretera?
				var seen := sp.intersect_ray(PhysicsRayQueryParameters3D.create(e.side(q[1], 0.0) + Vector3.UP * 1.3, c + Vector3.UP * 1.2, 3)).is_empty()
				out.append([e.i, snappedf(q[1], 0.1), q[2], off, snappedf(ys[0], 0.01), snappedf(ys[0] - edge_y, 0.01), snappedf(hi - lo, 0.01), int(seen), snappedf(c.x, 0.1), snappedf(c.z, 0.1), e.name])
	var f := FileAccess.open(o.salida, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("hecho ", keys.size(), " losetas; ", out.size(), " sitios")
	get_tree().quit()
