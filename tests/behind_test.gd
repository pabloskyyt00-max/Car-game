extends Node
## Los huecos de la cola de salida: ocho por punto de viaje, separados y sobre la carretera
func _ready() -> void:
	var n := RoadNet.load_id("aldamar")
	var bad := 0
	for t in n.meta.travel:
		var p := Vector3(t.pos[0], t.pos[1], t.pos[2])
		var h := n.locate(p, 60.0)
		if h.is_empty() or h[0].lanes.is_empty():
			print("MAL  %s: sin carretera a mano" % t.name)
			bad += 1
			continue
		var way := 1.0 if h[0].dir(h[1]).dot(-Basis(Vector3.UP, float(t.yaw)).z) >= 0.0 else -1.0
		var l := []
		for k in 8: l.append(n.behind(h[0], h[1], way, 9.0 * k).origin)
		var m := INF
		for i in 8: for j in i: m = minf(m, (l[i] as Vector3).distance_to(l[j]))
		if m < 6.0: bad += 1
		print("%s %s: separación mínima %.1f m, el último a %.0f m" % ["bien" if m >= 6.0 else "MAL ", t.name, m, l[0].distance_to(l[7])])
	get_tree().quit(bad)
