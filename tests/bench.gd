extends "res://tests/physics_test.gd"
## Mide las prestaciones reales de cada coche del catálogo y comprueba que son estables y distintas.
## Uso: -- <id> [<id>...]   Escribe una línea "MEDIDA {json}" por coche (la recoge tools/gen_specs.py).
func _run() -> void:
	await step(2)
	var d := TrackData.load_id("valdoria")
	var only := "aceleracion" in OS.get_cmdline_user_args()      # solo 0-100 y 0-200
	for id in OS.get_cmdline_user_args():
		if id == "aceleracion": continue
		make(id)
		var sp := car.spec
		car.place(Transform3D(Basis(), Vector3(0, 0.03, 0)))
		await step(360)
		var y := car.position.y * 1000.0
		var still := car.linear_velocity.length() * 1000.0
		var tot := 0.0
		for w in car.wheels: tot += w.load_n
		var fr := (car.wheels[0].load_n + car.wheels[1].load_n) / tot
		if absf(y) > 25.0 or still > 6.0 or absf(fr - sp.weight_front) > 0.02: bad(id, "reposo: altura %.0f mm, velocidad %.1f mm/s, reparto %.3f" % [y, still, fr])
		for w in car.wheels: w.temp = sp.temp_opt
		car.input.throttle = 1.0
		var t := 0.0
		var m := {"t_0_100": 0.0, "t_0_200": 0.0}
		var vp := 0.0
		var drift := false
		var off := 0.0
		var lean := 0.0
		while t < 75.0:
			await step()
			t += 1.0 / 120.0
			var k := car.speed * 3.6
			if t < 12.0 and k > 20.0: lean = maxf(lean, absf(rad_to_deg(atan2(car.linear_velocity.dot(car.global_basis.x), car.speed))))
			# Sin manos en el volante y con las ruedas patinando es normal irse un poco; lo que no vale es irse de lado
			if t < 12.0 and absf(car.position.x) > maxf(1.5, absf(car.position.z) * (0.06 if sp.category == "Drift" else 0.015)) and not drift:
				drift = true
				off = t
			if m.t_0_100 == 0.0 and k >= 100.0: m.t_0_100 = snappedf(t, 0.01)
			if m.t_0_200 == 0.0 and k >= 200.0: m.t_0_200 = snappedf(t, 0.01)
			if only and m.t_0_200 > 0.0: break
			if int(t * 120) % 600 == 0:
				if t > 20.0 and k - vp < 0.3: break
				vp = k
		if drift and lean > 4.0: bad(id, "se desvía acelerando recto a los %.1f s; llega a cruzarse %.1f° en 12 s" % [off, lean])
		if only:
			print("MEDIDA ", JSON.stringify({id: m}))
			continue
		m.v_max = roundi(car.speed * 3.6)
		var gv := car.gear
		make(id)
		car.place(Transform3D(Basis(), Vector3.ZERO), 100.0 / 3.6 + 1.0)
		for w in car.wheels: w.temp = sp.temp_opt
		await step(30)
		car.input.brake = 1.0
		while car.speed * 3.6 > 100.0: await step()
		var z0 := car.position.z
		while car.speed > 0.3: await step()
		m.brake = snappedf(absf(car.position.z - z0), 0.1)
		if absf(car.position.x) > 0.8: bad(id, "se desvía %.1f m frenando" % car.position.x)
		# Círculo de 80 m
		make(id)
		car.place(Transform3D(Basis(), Vector3.ZERO), 13.0)
		var best := 0.0
		var tgt := 13.0
		for i in 120 * 70:
			tgt += 0.6 / 120.0
			for w in car.wheels: w.temp = sp.temp_opt
			var rad := Vector2(car.position.x - 80.0, car.position.z).length()
			var to_c := Vector3(80, 0, 0) - car.position
			to_c.y = 0
			var want := to_c.normalized().rotated(Vector3.UP, PI * 0.5)
			var head := -car.global_basis.z
			var err := atan2(head.cross(want).y, head.dot(want))
			car.input.steer = clampf(-err * 2.0 + (rad - 80.0) * 0.06 + 0.06, -1, 1)
			car.input.throttle = clampf((tgt - car.speed) * 0.6 + 0.15, 0, 1)
			await step()
			if rad < 86.0 and rad > 74.0: best = maxf(best, car.speed * car.speed / rad / 9.81)
			else: break
		m.lat_g = snappedf(best, 0.01)
		var up := car.global_basis.y.y
		if up < 0.8: bad(id, "vuelca en el círculo (%.2f)" % up)
		var us := Time.get_ticks_usec()
		var pr := d.speed_profile(sp)
		m.lap = snappedf(d.lap_time(pr), 0.01)
		us = Time.get_ticks_usec() - us
		m.index = VehicleSpec.index_from(m.lap)
		var pk := sp.peak_power()
		print("%-18s %4d CV %4d Nm %5d kg %s  0-100 %5.2f  0-200 %6.2f  vmáx %3d (%dª)  100-0 %5.1f m  %.2f g  vuelta %6.2f  índice %d %s  (perfil %d ms)" % [id, pk.x, sp.peak_torque().x, sp.mass, sp.drivetrain, m.t_0_100, m.t_0_200, m.v_max, gv, m.brake, m.lat_g, m.lap, m.index, VehicleSpec.class_of(m.index), us / 1000])
		print("MEDIDA ", JSON.stringify({id: m}))
	print("RESULTADO: ", "TODO CORRECTO" if fails == 0 else "%d problemas" % fails)
	get_tree().quit(0 if fails == 0 else 1)


func bad(id: String, msg: String) -> void:
	fails += 1
	print("MAL  ", id, ": ", msg)
