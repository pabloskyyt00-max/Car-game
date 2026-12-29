extends Node3D
## Banco de pruebas de las motos: se sostienen, aceleran, frenan, tumban, hacen caballitos y se caen cuando toca.
var car: Moto
var ground: StaticBody3D
var fails := 0
var arg := {}
var kinds := []


var home := TrackData.load_id("valdoria")


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var q := a.split("=")
		arg[q[0]] = q[1] if q.size() > 1 else "1"
	ground = StaticBody3D.new()
	ground.collision_layer = 1
	ground.set_meta("surface", 0)
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	add_child(ground)
	_run()


func make(id: String) -> void:
	if car: car.free()
	car = Moto.new()
	car.setup(VehicleSpec.load_id(id))
	car._build_collider()
	add_child(car)
	kinds.clear()
	car.fell.connect(func(k: String) -> void: kinds.append(k))
	car.damage_enabled = false
	for w in car.wheels: w.temp = car.spec.temp_opt


func step(n := 1) -> void: for i in n: await get_tree().physics_frame


func check(nm: String, ok: bool, txt := "") -> void:
	if not ok: fails += 1
	if not ok or arg.has("todo"): print("%s %s  %s" % ["OK  " if ok else "MAL ", nm, txt])


func start(v := 0.0) -> void:
	car.place(Transform3D(Basis(), Vector3(0, 0.02, 0)), v)
	car.input = DriverInput.new()
	car.input.analog_steer = true
	car.lat_ask = INF
	car.esc_on = true      # las ayudas, como las lleva quien juega
	kinds.clear()


func _run() -> void:
	await step(2)
	var ids := Array(VehicleSpec.list_bikes())
	if arg.has("solo"): ids = (arg.solo as String).split(",")
	var out := {}
	for id: String in ids:
		await _one(id, out)
	if arg.has("medir"):
		var f := FileAccess.open("res://tools/motos/medidas_%s.json" % ids[0], FileAccess.WRITE)      # una por proceso; fichas.py las junta
		f.store_string(JSON.stringify(out, " "))
		f.close()
	print("MOTOS %d · FALLOS %d" % [ids.size(), fails])
	get_tree().quit(1 if fails else 0)


func _one(id: String, out: Dictionary) -> void:
	make(id)
	var sp := car.spec
	start()
	await step(300)
	check(id + " se sostiene parada", not car.down and absf(car.lean) < 0.08 and car.linear_velocity.length() < 0.05 and absf(car.position.y) < 0.03, "inclinación %.3f v %.3f y %.3f" % [car.lean, car.linear_velocity.length(), car.position.y])
	# Aceleración a fondo
	car.input.throttle = 1.0
	var t := 0.0
	var t100 := 0.0
	var t200 := 0.0
	var up := 0.0
	var side := 0.0
	var last := 0.0
	while t < 50.0:
		await step()
		t += 1.0 / 120.0
		if arg.has("log") and fmod(t, 0.25) < 0.0084 and t < 6.0: print("%.2f v %.0f rpm %.0f m%d thr %.2f clutch %.2f lock %s tc %s pitch %.3f nf %.0f nr %.0f fx %.0f" % [t, car.speed * 3.6, car.rpm(), car.gear, car.throttle_eff, car.clutch, car.clutch_locked, car.tc_active, car.pitch, car.wheels[0].load_n * 2, car.wheels[2].load_n * 2, car.wheels[2].fx * 2])
		up = maxf(up, car.pitch)
		side = maxf(side, absf(car.position.x))
		if t100 == 0.0 and car.speed * 3.6 >= 100: t100 = t
		if t200 == 0.0 and car.speed * 3.6 >= 200: t200 = t
		if fmod(t, 5.0) < 0.008:
			if t > 8.0 and car.speed - last < 0.12: break
			last = car.speed
	var vmax := car.speed * 3.6
	check(id + " acelera recta y sin volcar", kinds.is_empty() and up < 0.45 and absf(car.global_basis.z.x) < 0.09, "caídas %s cabeceo %.2f desvío %.1f rumbo %.3f" % [kinds, up, side, car.global_basis.z.x])
	# Frenada desde 100
	start(27.8)
	await step(30)
	var z0 := car.position.z
	car.input.brake = 1.0
	var v0 := car.speed
	var low := 0.0
	t = 0.0
	while car.speed > 0.6 and t < 9.0:
		await step()
		t += 1.0 / 120.0
		low = minf(low, car.pitch)
	var dist := absf(car.position.z - z0) * pow(27.78 / v0, 2.0)
	check(id + " frena sin salir por delante", kinds.is_empty() and dist < 75.0, "%.1f m cabeceo %.2f %s" % [dist, low, kinds])
	# Curva mantenida: subiendo hasta lo que da
	start(minf(22.0, vmax / 3.6 * 0.8))
	car.input.throttle = 0.3
	var g := 0.0
	var gl := 0.0
	var acc := 0.0
	for i in 900:
		var hold := minf(22.0, vmax / 3.6 * 0.8) - car.speed
		car.input.throttle = clampf(0.25 + hold * 0.5, 0, 1)
		car.input.steer = minf(1.0, i / 360.0)
		await step()
		if arg.has("curva") and i % 15 == 0: print("%4d v %.1f lean %.1f to %.1f yaw %.3f need %.3f st %.2f slipF %.2f R %.2f alF %.3f R %.3f camF %.2f R %.2f gr %.2f ease %.2f thr %.2f k %.2f nf %.0f nr %.0f" % [i, car.speed, rad_to_deg(car.lean), rad_to_deg(car.lean_to), -car.angular_velocity.y, 9.81 * tan(car.lean) / maxf(car.speed, 1), rad_to_deg(car.wheels[0].steer), car.wheels[0].slip, car.wheels[2].slip, car.wheels[0].alpha, car.wheels[2].alpha, car.wheels[0].camber, car.wheels[2].camber, car.wheels[0].grip, car._ease, car.throttle_eff, car.wheels[2].kappa / car.wheels[2].kp, car.wheels[0].load_n * 2, car.wheels[2].load_n * 2])
		if i > 600:
			acc += car.g_lat * cos(car.lean) + 0.0
			g = maxf(g, absf(car.g_lat))
			gl = car.lean
	var yaw := absf(car.angular_velocity.y) * car.speed / 9.81
	var press := 0.5 * 1.2 * car.speed * car.speed * (sp.cla_front + sp.cla_rear) / (sp.mass * 9.81) * cos(gl)      # los alerones dejan girar más de lo que dice la inclinación
	check(id + " tumba y traza", kinds.is_empty() and absf(yaw - tan(gl) * (1.0 + press)) < 0.16 and gl > sp.lean_max * 0.72, "g %.2f  tan %.2f  inclinación %.0f° de %.0f°  v %.0f  %s" % [yaw, tan(gl), rad_to_deg(gl), rad_to_deg(sp.lean_max), car.speed * 3.6, kinds])
	# Eslalon: de lado a lado
	start(18.0)
	var amax := 0.0
	var amin := 0.0
	for i in 960:
		car.input.throttle = clampf(0.2 + (18.0 - car.speed) * 0.5, 0, 1)
		car.input.steer = signf(sin(i / 120.0 * TAU * 0.35))
		await step()
		amax = maxf(amax, car.lean)
		amin = minf(amin, car.lean)
	check(id + " cambia de lado", kinds.is_empty() and amax > 0.35 and amin < -0.35, "de %.0f° a %.0f° %s" % [rad_to_deg(amin), rad_to_deg(amax), kinds])
	# Con las ayudas puestas, frenar o abrir gas de golpe en plena curva no puede tirar a nadie
	var falls := []
	for v: float in [6.0, 9.0, 14.0, 22.0]:
		for act in ["freno", "gas", "cierra"]:
			if v > vmax / 3.6 * 0.8: continue
			start(v)
			for i in 420:
				var go := i > 200
				car.input.steer = 1.0 if i > 10 and (act != "cierra" or go) else 0.0
				car.input.brake = 1.0 if go and act != "gas" else 0.0
				car.input.throttle = 1.0 if go and act == "gas" else (0.0 if go else clampf(0.2 + (v - car.speed) * 0.5, 0, 1))
				await step()
				if kinds.size(): break
			if kinds.size(): falls.append("%s a %d km/h" % [act, roundi(v * 3.6)])
	check(id + " aguanta freno y gas tumbada", falls.is_empty(), ", ".join(falls))
	# Despacio, cerrando
	start(0.0)
	var turned := 0.0
	for i in 1100:
		car.input.throttle = clampf((3.2 - car.speed) * 0.5, 0, 0.6)
		car.input.steer = 1.0
		await step()
		if i > 200: turned += -car.angular_velocity.y / 120.0
	var rad := car.speed / maxf(absf(car.angular_velocity.y), 0.01)
	check(id + " da la vuelta despacio", kinds.is_empty() and rad < sp.turn_min * 1.9 and turned > 3.0, "radio %.1f m, girado %.1f rad %s" % [rad, turned, kinds])
	# Marcha atrás a empujones
	start(0.0)
	car.input.brake = 1.0
	await step(360)
	check(id + " marcha atrás", kinds.is_empty() and car.speed < -0.4 and car.speed > -6.0, "%.2f m/s %s" % [car.speed, kinds])
	# Caballito a propósito
	if not sp.no_wheelie:
		start(minf(16.0, vmax / 3.6 * 0.35))
		car.input.nitro = true
		car.input.throttle = 1.0
		var best := 0.0
		for i in 600:
			await step()
			best = maxf(best, car.wheelie)
		check(id + " caballito", kinds.is_empty() and best > 1.5, "%.1f s, ángulo %.0f° %s" % [best, rad_to_deg(car.pitch), kinds])
		car.input.nitro = false
		car.input.throttle = 0.3
		await step(150)
		check(id + " vuelve a las dos ruedas", kinds.is_empty() and car.wheels[0].contact, "ángulo %.2f %s" % [car.pitch, kinds])
	# Sin ayudas y con hielo debajo, tumbar de golpe acaba en el suelo; y luego se levanta
	start(20.0)
	car.steer_assist = 0.0
	ground.set_meta("surface", Surfaces.GRASS)
	car._surface_cache.clear()
	car.input.steer = 1.0
	var td := 0
	for i in 1400:
		await step()
		if car.down: td += 1
		if td > 0 and not car.down: break
	check(id + " se cae si se pasa y se levanta", kinds.size() == 1 and td > 150 and not car.down, "%s %d" % [kinds, td])
	ground.set_meta("surface", 0)
	car.steer_assist = 1.0
	car.input.steer = 0.0
	await step(120)
	check(id + " de pie otra vez", not car.down and absf(car.lean) < 0.1, "%.2f" % car.lean)
	# Un golpe de lado tira, un roce no
	start(15.0)
	await step(20)
	car.hit_push = Vector3(1, 0, 0)
	car.collided.emit(1.2, Vector3(-0.3, 0.7, 0))
	var soft := car.down
	car.hit_push = Vector3(1, 0, 0)
	car.collided.emit(6.0, Vector3(-0.3, 0.7, 0))
	check(id + " golpe", not soft and car.down, "%s %s" % [soft, car.down])
	print("%-18s 0-100 %.2f  0-200 %.2f  Vmax %.0f  frenada %.1f m  %.2f g  %.0f CV %.0f Nm" % [id, t100, t200, vmax, dist, yaw, sp.peak_power().x, sp.peak_torque().x])
	out[id] = {"t_0_100": snappedf(t100, 0.01), "t_0_200": snappedf(t200, 0.01), "v_max": roundi(vmax), "brake": snappedf(dist, 0.1), "lat_g": snappedf(yaw, 0.01), "lap": snappedf(Perf.lap(sp, home), 0.01), "index": Perf.index(sp, home)}
	var calc := Perf.sprint(sp)
	print("%-18s cálculo 0-100 %.2f (%.2f)  Vmax %.0f (%.0f)  índice %d  vuelta %.1f" % [id, calc[0], t100, calc[2], vmax, out[id].index, out[id].lap])
