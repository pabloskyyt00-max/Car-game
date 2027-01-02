extends Node3D
## Mide el terreno de los solares de las casas y lo guarda para tools/gen_home.py: home_lots -- salida=archivo.json
const LOTS := {      # id: [arista, metro, lado, de la calzada a la fachada]
	"molino": [212, 1179.0, -1.0, 8.0], "poniente": [113, 54.0, 1.0, 10.0], "acantilado": [217, 2660.0, 1.0, 9.0], "nave": [227, 92.0, 1.0, 13.0], "faro": [216, 3155.0, -1.0, 11.0]}


func _ready() -> void:
	var out := "res://data/world/solares.json"
	for a in OS.get_cmdline_user_args(): if a.begins_with("salida="): out = a.substr(7)
	var w := OpenWorld.new()
	add_child(w)
	await w.load_world("aldamar", Vector3(0, 20, 1000))
	var res := {}
	for id in LOTS:
		var q: Array = LOTS[id]
		var e: RoadNet.Edge = w.net.edges[int(q[0])]
		var c := e.point(q[1])
		var p := e.side(q[1], float(q[2]) * (e.hw + float(q[3])))
		var to := c - p
		to.y = 0.0
		var xf := Transform3D(Basis.looking_at(to.normalized()), Vector3(p.x, c.y, p.z))
		for k in [Vector3.ZERO, xf * Vector3(0, 0, 30)]:
			await w.fill(k if k != Vector3.ZERO else xf.origin)
			for i in 3: await get_tree().physics_frame
		await w.fill(xf * Vector3(0, 0, 10))
		for i in 4: await get_tree().physics_frame
		var h := []
		for j in range(-24, 46):
			var row := []
			for i in range(-28, 29):
				var g := xf * Vector3(i, 0, j)
				var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3(0, 40, 0), g - Vector3(0, 60, 0), 1))
				row.append(-99.0 if r.is_empty() else snappedf(r.position.y - c.y, 0.01))
			h.append(row)
		res[id] = {"pos": [snappedf(p.x, 0.001), snappedf(c.y, 0.001), snappedf(p.z, 0.001)], "yaw": snappedf(xf.basis.get_euler().y, 0.00001), "set": q[3], "hw": e.hw, "road": e.name, "x0": -28, "z0": -24, "h": h}
		print(id, " ", res[id].pos, " calle ", e.name, "  frente ", h[24][28], " fondo ", h[24 + 18][28], " borde calzada ", h[24 - int(q[3])][28])
	FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(res))
	get_tree().quit()
