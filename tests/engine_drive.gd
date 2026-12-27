extends "res://tests/bench.gd"
## Coches con el motor cambiado, conducidos de verdad: arrancan, no se van de lado, suben todas las marchas y frenan. Compara con lo que anuncia el taller.
## Alguien sujeta el volante para seguir recto; con «suelto», nadie. Uso: -- [crudo] [suelto] [traza] coche+motor [coche+motor…]   o   -- fuertes=<parte>/<partes>: cada coche con el motor más potente que le cabe
func _run() -> void:
	await step(2)
	var loose := "suelto" in OS.get_cmdline_user_args()
	var raw := "crudo" in OS.get_cmdline_user_args()
	var traza := "traza" in OS.get_cmdline_user_args()
	for q: String in _pairs():
		if not "+" in q: continue
		var id := q.get_slice("+", 0)
		var e := q.get_slice("+", 1)
		var why := Engines.why_not(id, e)
		if why != "":
			print("   %s: %s" % [q, why])
			continue
		make(id)
		Engines.apply(car.spec, e)
		var sp := car.spec
		car.setup(sp)
		car.place(Transform3D(Basis(), Vector3(0, 0.03, 0)))
		await step(300)
		var y := car.position.y * 1000.0
		if absf(y) > 28.0 or car.linear_velocity.length() > 0.008: bad(q, "reposo: altura %.0f mm, velocidad %.4f" % [y, car.linear_velocity.length()])
		for w in car.wheels: w.temp = sp.temp_opt
		car.esc_on = not raw      # las ayudas que trae el juego de fábrica; con «crudo», ni estabilidad ni contravolante
		car.steer_assist = 0.0 if raw else 1.0
		car.input.throttle = 1.0
		var t := 0.0
		var t1 := 0.0
		var vp := 0.0
		var top := 0
		var lean := 0.0      # lo más que se cruza sin que nadie toque el volante
		while t < 80.0:
			await step()
			t += 1.0 / 120.0
			var k := car.speed * 3.6
			if not loose:      # mira un punto de la recta por delante
				var at := car.to_local(Vector3(0.0, 0.0, car.position.z - 15.0 - car.speed * 0.9))
				car.input.analog_steer = true
				car.input.steer = clampf(atan2(at.x, -at.z) * 1.6, -1.0, 1.0)
			if traza and int(t * 120) % 60 == 0 and t > 2.0 and t < 40.0:
				var be := rad_to_deg(atan2(car.linear_velocity.dot(car.global_basis.x), maxf(car.speed, 1.0)))
				print("     %5.1f s %4.0f km/h m%d gas %.2f beta %6.2f giro %6.3f vol %.3f kapR %.2f/%.2f alfR %.2f/%.2f cargaD %.0f cargaT %.0f tc %s" % [t, k, car.gear, car.throttle_eff, be, car.angular_velocity.y, car.steer_state, car.wheels[2].kappa / car.wheels[2].kp, car.wheels[3].kappa / car.wheels[3].kp, car.wheels[2].alpha / car.wheels[2].ap, car.wheels[3].alpha / car.wheels[3].ap, car.wheels[0].load_n + car.wheels[1].load_n, car.wheels[2].load_n + car.wheels[3].load_n, car.tc_active])
			lean = maxf(lean, absf(rad_to_deg(atan2(car.linear_velocity.dot(car.global_basis.x), maxf(car.speed, 1.0)))) if car.speed > 5.0 else 0.0)
			if t1 == 0.0 and k >= 100.0: t1 = t
			top = maxi(top, car.gear)
			if int(t * 120) % 600 == 0:
				if t > 20.0 and k - vp < 0.3: break
				vp = k
		if lean > 20.0 and not raw: bad(q, "se cruza %.0f° con las ayudas puestas" % lean)
		var f := Engines.figures(sp)
		print("   %-34s 0-100 %.2f s (taller %.2f)  vmáx %d (taller %d)  marcha %d de %d a %d rpm  se cruza %.1f°" % [q, t1, f[0], car.speed * 3.6, f[1], top, sp.ratios.size(), car.rpm(), lean])
		if f[0] > 0.0 and (t1 == 0.0 or absf(t1 / f[0] - 1.0) > 0.28): bad(q, "0-100 lejos de lo anunciado")
		# por encima de 280 km/h un clásico con un motor desmedido va al límite de agarre y culea: ahí se admite más
		if absf(car.speed * 3.6 / f[1] - 1.0) > (0.06 if f[1] < 280.0 else 0.15): bad(q, "velocidad máxima lejos de lo anunciado")
		if top < sp.ratios.size() - 1: bad(q, "no llega a la penúltima marcha")
		car.input.throttle = 0.0
		car.input.brake = 1.0
		t = 0.0
		while car.speed > 0.4 and t < 25.0:
			await step()
			t += 1.0 / 120.0
		if t >= 25.0 or car.global_basis.y.y < 0.95: bad(q, "no frena derecho")
		car.input.brake = 0.0
	print("RESULTADO CONDUCCIÓN: ", "TODO CORRECTO" if fails == 0 else "%d problemas" % fails)
	get_tree().quit(0 if fails == 0 else 1)


func _pairs() -> Array:
	var a := Array(OS.get_cmdline_user_args())
	var f := a.filter(func(x: String) -> bool: return x.begins_with("fuertes="))
	if f.is_empty(): return a
	var k := int(String(f[0]).substr(8).get_slice("/", 0))
	var n := int(String(f[0]).get_slice("/", 1))
	var r := []
	var i := 0
	for id: String in VehicleSpec.list_ids():
		if Engines.closed(id) != "": continue
		i += 1
		if i % n != k: continue
		var best := ""
		for e: String in Engines.list_for(id): if best == "" or Engines.power(e) > Engines.power(best): best = e
		if best != "": r.append(id + "+" + best)
	return r
