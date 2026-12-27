extends Node3D
## Banco de pruebas de dinámica: mide lo que mediría una revista de coches y lo compara con rangos reales.
var car: VehicleBody
var results := {}
var fails := 0

func _ready() -> void:
	var g := StaticBody3D.new()
	g.collision_layer = 1
	g.set_meta("surface", 0)
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	g.add_child(cs)
	add_child(g)
	_run()

func make(id := "tarvos_seren_gt") -> VehicleBody:
	if car: car.free()
	car = VehicleBody.new()
	car.setup(VehicleSpec.load_id(id))
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.9, 0.7, 4.2)
	cs.shape = bx
	cs.position.y = 0.62
	car.add_child(cs)
	add_child(car)
	car.steer_assist = 0.0
	return car

func step(n := 1) -> void:
	for i in n: await get_tree().physics_frame

func check(nm: String, v: float, lo: float, hi: float, unit: String) -> void:
	var ok := v >= lo and v <= hi
	if not ok: fails += 1
	print("%s  %-46s %8.2f %-5s [%.2f – %.2f]" % ["OK  " if ok else "MAL ", nm, v, unit, lo, hi])

func _run() -> void:
	await step(2)
	# 1. Reposo
	make()
	car.place(Transform3D(Basis(), Vector3(0, 0.03, 0)))
	await step(360)
	check("Altura en reposo (mm sobre diseño)", car.position.y * 1000.0, -25, 5, "mm")
	check("Velocidad residual parado", car.linear_velocity.length() * 1000.0, 0, 5, "mm/s")
	var tot := 0.0
	for w in car.wheels: tot += w.load_n
	check("Suma de cargas / peso", tot / (car.mass * 9.81), 0.99, 1.01, "")
	check("Reparto delantero", (car.wheels[0].load_n + car.wheels[1].load_n) / tot, 0.41, 0.44, "")
	# 2. Aceleración
	for w in car.wheels: w.temp = 80.0
	car.input.throttle = 1.0
	var t := 0.0
	var t100 := 0.0
	var t200 := 0.0
	var t300 := 0.0
	var gmax := 0.0
	while t < 60.0:
		await step()
		t += 1.0 / 120.0
		gmax = maxf(gmax, car.g_long)
		var k := car.speed * 3.6
		if t100 == 0.0 and k >= 100: t100 = t
		if t200 == 0.0 and k >= 200: t200 = t
		if t300 == 0.0 and k >= 300: t300 = t
	check("0-100 km/h", t100, 3.2, 3.9, "s")  # referencia: central trasera de 540 CV real, 3,7 s
	check("0-200 km/h", t200, 8.5, 11.5, "s")
	check("0-300 km/h", t300, 20, 38, "s")
	check("Velocidad máxima", car.speed * 3.6, 310, 340, "km/h")
	check("Aceleración máxima", gmax, 0.8, 1.3, "g")
	check("Marcha a velocidad máxima", car.gear, 6, 7, "")
	# 3. Frenada
	for ab in [true, false]:
		make()
		car.abs_on = ab
		car.place(Transform3D(Basis(), Vector3.ZERO), 100.0 / 3.6 + 1.0)
		for w in car.wheels: w.temp = 80.0
		await step(30)
		car.input.brake = 1.0
		while car.speed * 3.6 > 100.0: await step()
		var z0 := car.position.z
		while car.speed > 0.3: await step()
		check("Frenada 100-0 km/h %s" % ("con ABS" if ab else "sin ABS"), absf(car.position.z - z0), 30 if ab else 33, 37 if ab else 48, "m")
		check("Desvío lateral en la frenada", absf(car.position.x), 0, 0.6, "m")
	# 4. Aceleración lateral en círculo de 80 m
	for wet in [0.0, 1.0]:
		make()
		car.wetness = wet
		car.place(Transform3D(Basis(), Vector3.ZERO), 14.0)
		for w in car.wheels: w.temp = 80.0
		var best := 0.0
		var tgt := 14.0
		for i in 120 * 40:
			tgt += 0.45 / 120.0
			for w in car.wheels: w.temp = 80.0
			var c := Vector3(80, 0, 0)
			var rad := Vector2(car.position.x - 80.0, car.position.z).length()
			var to_c := (c - car.position)
			to_c.y = 0
			var want := to_c.normalized().rotated(Vector3.UP, PI * 0.5)  # tangente (giro a derechas)
			var head := -car.global_basis.z
			var err := atan2(head.cross(want).y, head.dot(want))
			car.input.steer = clampf(-err * 2.0 + (rad - 80.0) * 0.06 + 0.06, -1, 1)
			car.input.throttle = clampf((tgt - car.speed) * 0.6 + 0.15, 0, 1)
			await step()
			if rad < 86.0 and rad > 74.0: best = maxf(best, car.speed * car.speed / rad / 9.81)
			else: break
		check("Aceleración lateral sostenida %s" % ("en mojado" if wet > 0 else "en seco"), best, 0.68 if wet > 0 else 1.05, 0.95 if wet > 0 else 1.35, "g")
	# 5. Freno de mano: debe provocar sobreviraje
	make()
	car.auto_gears = false
	car.place(Transform3D(Basis(), Vector3.ZERO), 18.0)
	car.input.steer = 0.6
	await step(40)
	car.input.handbrake = 1.0
	await step(90)
	var beta := absf(atan2(car.linear_velocity.dot(car.global_basis.x), car.speed))
	check("Ángulo de derrape con freno de mano", rad_to_deg(beta), 18, 180, "°")
	# 6. Exceso de gas en curva sin ayudas: derrape de potencia
	make()
	car.tc_level = 0.0
	car.place(Transform3D(Basis(), Vector3.ZERO), 14.0)
	car.input.steer = 0.45
	car.input.throttle = 0.35
	await step(60)
	car.input.throttle = 1.0
	await step(110)
	beta = absf(atan2(car.linear_velocity.dot(car.global_basis.x), car.speed))
	check("Sobreviraje de potencia sin control de tracción", rad_to_deg(beta), 12, 180, "°")
	make()
	car.tc_level = 1.0
	car.esc_on = true
	car.steer_assist = 1.0
	car.place(Transform3D(Basis(), Vector3.ZERO), 14.0)
	car.input.steer = 0.45
	car.input.throttle = 0.35
	await step(60)
	car.input.throttle = 1.0
	await step(110)
	beta = absf(atan2(car.linear_velocity.dot(car.global_basis.x), car.speed))
	check("La misma maniobra con ayudas", rad_to_deg(beta), 0, 9, "°")
	# 7. Pendiente parado y marcha atrás
	make()
	car.place(Transform3D(Basis(), Vector3.ZERO))
	await step(60)
	car.input.brake = 1.0
	await step(300)
	check("Marcha atrás", car.speed * 3.6, -60, -10, "km/h")
	# 8. Choque contra muro
	make()
	var wall := StaticBody3D.new()
	wall.collision_layer = 2
	var wc := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(20, 4, 1)
	wc.shape = wb
	wall.add_child(wc)
	add_child(wall)
	wall.position = Vector3(0, 2, -40)
	car.place(Transform3D(Basis(), Vector3.ZERO), 25.0)
	await step(260)
	check("Daño aerodinámico tras choque a 90 km/h", car.damage.aero, 0.15, 1.0, "")
	check("El coche no atraviesa el muro (z)", car.position.z, -39.5, 0, "m")
	wall.free()
	# 9. Coste de CPU
	make()
	car.place(Transform3D(Basis(), Vector3.ZERO), 30.0)
	car.input.throttle = 0.7
	car.input.steer = 0.1
	await step(10)
	var us := Time.get_ticks_usec()
	for i in 500: car._physics_process(1.0 / 120.0)
	var per := (Time.get_ticks_usec() - us) / 500.0
	print("      Coste por coche y paso: %.0f µs → %.1f %% de un núcleo por coche a 120 Hz" % [per, per * 120.0 / 10000.0])
	print("RESULTADO: ", "TODO CORRECTO" if fails == 0 else "%d comprobaciones fuera de rango" % fails)
	get_tree().quit(0 if fails == 0 else 1)
