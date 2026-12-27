extends Node3D
## Explanada de asfalto: derrape sostenido con la ayuda, para ver ángulo, velocidad y radio con cada volante y cada gas.
## Argumentos: coche= teclas=0|1 mojado=0..1
const CASES := [[0.4, 0.6], [0.4, 1.0], [0.7, 0.5], [0.7, 1.0], [1.0, 0.6], [1.0, 1.0]]


func _ready() -> void:
	var o := {"coches": "hoshiro_shiden,hoshiro_oni,dunmore_rampart", "mojado": "0"}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	b.add_child(cs)
	add_child(b)
	for k: String in ["actual"]:
		var cars := []
		for id: String in o.coches.split(","): for q in CASES:      # todos a la vez, cada uno en su sitio
			var c := Car.create(id, 0, false, "", {"up": {"engine": 2, "lsd": 1, "susp": 1}})
			add_child(c)
			DriftRun.kit(c.spec)
			c.esc_on = false
			c.tc_level = 0.0
			c.drift_aid = 1.0
			c.wetness = float(o.mojado)
			c.wear_enabled = false
			c.place(Transform3D(Basis(), Vector3(cars.size() * 400.0, 0.02, 0)), 20.0)
			c.input.analog_steer = true
			cars.append({"c": c, "u": q[0], "g": q[1], "a": [], "id": id, "p": []})
		for i in 120 * 8:
			var t := i / 120.0
			for z in cars:
				var c: Car = z.c
				c.input.steer = z.u if t > 0.3 else 0.0
				c.input.handbrake = 1.0 if t > 0.3 and t < 0.65 else 0.0
				c.input.throttle = 0.0 if t < 0.6 else z.g
				if t > 2.5 and i % 6 == 0:
					var l := c.global_basis.inverse() * c.linear_velocity
					z.a.append(rad_to_deg(atan2(l.x, -l.z)))
					z.p.append(c.linear_velocity)
			await get_tree().physics_frame
		var bad := 0.0
		var txt := []
		for z in cars:
			var n: int = z.a.size()
			var m: float = z.a.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / n
			var sd := sqrt(z.a.reduce(func(x: float, y: float) -> float: return x + (y - m) * (y - m), 0.0) / n)
			var turn := 0.0      # giro de la trayectoria, para el radio
			var way := 0.0
			for i in range(1, n):
				turn += absf(z.p[i - 1].angle_to(z.p[i])) if z.p[i].length() > 1.0 else 0.0
				way += z.p[i].length() * 0.05
			bad += minf(sd, 60.0)
			txt.append("%4.0f°±%-2.0f %2.0fkm/h R%-3.0f" % [m, sd, z.p[-1].length() * 3.6, minf(999.0, way / maxf(turn, 0.01))])
			z.c.queue_free()
		print("K %-16s oscilación media %.1f°" % [k, bad / cars.size()])
		if o.has("ver"): for i in range(0, txt.size(), 6): print("   %-16s %s" % [cars[i].id, " | ".join(txt.slice(i, i + 6))])
		await get_tree().physics_frame
	get_tree().quit()
