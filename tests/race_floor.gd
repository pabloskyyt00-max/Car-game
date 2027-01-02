extends Node3D
## Pasa rayos por todo el suelo de cada carrera y una caja a la altura del coche. Uso: -- carrera=hangares,teatro | todas  desde=0 hasta=99999
## Avisa de escalones de más de 7 cm entre puntos a un metro y de cosas que estorben dentro de la calzada.
func _ready() -> void:
	var o := {"carrera": "todas", "desde": "0", "hasta": "99999"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var w := OpenWorld.new()
	add_child(w)
	await w.load_world("aldamar", Vector3(0, 10, 1040))
	var ids := Array(String(o.carrera).split(",")) if o.carrera != "todas" else StreetData.index().map(func(r: Dictionary) -> String: return r.id)
	var total := 0
	for id: String in ids: total += await _race(w, id, float(o.desde), float(o.hasta))
	print("RESULTADO ", "TODO CORRECTO" if total == 0 else "%d AVISOS" % total)
	get_tree().quit(1 if total else 0)


func _race(w: OpenWorld, id: String, from: float, to: float) -> int:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/carreras/%s.json" % id))
	var sp := get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.7, 1.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 3
	var n: int = d.x.size()
	var steps := []
	var things := []
	var misses := 0
	var key := Vector2i(999999, 0)
	var last := {}
	var s := maxf(from, 3.0)
	while s < minf(to, (n - 2) * 3.0):
		var i := int(s / 3.0)
		var f := s / 3.0 - i
		var c := Vector3(d.x[i], d.y[i], d.z[i]).lerp(Vector3(d.x[i + 1], d.y[i + 1], d.z[i + 1]), f)
		var dir := Vector3(d.x[i + 1] - d.x[i], 0, d.z[i + 1] - d.z[i]).normalized()
		var r := Vector3(-dir.z, 0, dir.x)
		if w.key_of(c) != key:
			key = w.key_of(c)
			await w.fill(c)
			await get_tree().physics_frame
			await get_tree().physics_frame
			sp = get_world_3d().direct_space_state
		var hw: float = d.half_width[i]
		var row := {}
		var k := -int(hw - 0.6)
		while k <= int(hw - 0.6):
			var p := c + r * float(k)
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p - Vector3.UP * 2.0, 3))
			if h.is_empty(): misses += 1
			else:
				row[k] = h.position.y
				if last.has(k) and absf(row[k] - last[k]) > 0.07 + absf(d.y[i + 1] - d.y[i]) / 3.0: steps.append("%.0f/%d: %.2f" % [s, k, row[k] - last[k]])
				q.transform = Transform3D(Basis.looking_at(dir), Vector3(p.x, h.position.y + 0.75, p.z))
				var t := sp.intersect_shape(q, 1)
				if not t.is_empty(): things.append("%.0f/%d: %s" % [s, k, (t[0].collider as Node).name])
			k += 1
		last = row
		s += 1.0
	print("%-12s %5.0f m · escalones %d %s · estorbos %d %s · sin suelo %d" % [id, d.length, steps.size(), steps.slice(0, 8), things.size(), things.slice(0, 6), misses])
	return steps.size() + things.size() + misses
