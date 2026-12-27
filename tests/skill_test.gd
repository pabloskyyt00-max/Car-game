extends Node3D
## Un piloto automático hace cada prueba de habilidad de principio a fin con el juego de verdad: demuestra que se puede acabar,
## que el oro está al alcance y que las trampas (salirse, saltarse un cono) se castigan. Argumentos: identificadores de prueba.
var game: Game
var fails := 0


func _ok(t: String, v: bool) -> void:
	print("%s %s" % ["OK  " if v else "MAL ", t])
	if not v: fails += 1


func _ready() -> void:
	for id in OS.get_cmdline_user_args():
		if id == "trampas": await _cheats()
		else: await _one(id)
	print("RESULTADO PRUEBAS %s: %s (%.0f s)" % [" ".join(OS.get_cmdline_user_args()), "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails, Time.get_ticks_msec() / 1000.0])
	get_tree().quit(fails)


func _load(id: String) -> void:
	SaveGame.data = SaveGame._defaults()
	if game: game.queue_free()
	game = Game.new()
	add_child(game)
	await game.build(Skill.config(id))


func _run(limit: float) -> Dictionary:
	var out := [{}]
	game.skill_ended.connect(func(r: Dictionary) -> void: out[0] = r, CONNECT_ONE_SHOT)
	for i in int(limit * 60.0):
		await get_tree().process_frame
		if not out[0].is_empty(): break
	return out[0]


func _one(id: String) -> void:
	await _load(id)
	var d := Skill.by_id(id)
	var sk := game.skill
	var p := game.player
	match String(d.kind):
		"accel": sk.pilot = func(_dt: float) -> void:
			p.input.throttle = 1.0
			_hold(p, 0.0)
		"stop": sk.pilot = func(_dt: float) -> void:
			var left: float = float(d.d) - 6.0 - sk.gone      # metros hasta dejar el centro en su sitio
			var v := p.speed
			var brk := v * v / (2.0 * maxf(left, 0.05))
			if brk > 7.0: p.set_meta("brk", true)
			p.input.throttle = 0.0 if p.has_meta("brk") else 1.0
			p.input.brake = clampf(brk / 10.5, 0.05, 1.0) if p.has_meta("brk") else 0.0
			_hold(p, 0.0)
		"zero": sk.pilot = func(_dt: float) -> void:
			p.input.throttle = 1.0 if sk._peak < float(d.vmax) else 0.0
			p.input.brake = 1.0 - p.input.throttle if p.speed > 0.2 else 0.3
			_hold(p, 0.0)
		"slalom": sk.pilot = func(_dt: float) -> void:
			var q: float = (sk.gone + 5.0 + p.speed * 0.42 - float(d.first)) / float(d.step)
			var amp := 1.75 * clampf(q + 1.0, 0.0, 1.0) if q < float(d.n) - 0.5 else 0.0
			var v := 17.3
			p.input.throttle = clampf((v - p.speed) * 0.5, 0.0, 1.0) if amp > 0.0 else 1.0
			p.input.brake = clampf((p.speed - v - 0.5) * 0.2, 0.0, 0.6) if amp > 0.0 else 0.0
			_hold(p, amp * cos(q * PI), 5.0 + p.speed * 0.42)
		"drift":
			p.esc_on = false
			p.tc_level = 0.0
			sk.pilot = func(_dt: float) -> void: _drift(p)
		_:
			if "traza" in OS.get_cmdline_args() or OS.has_environment("TRAZA"): p.collided.connect(func(dv: float, _q: Vector3) -> void: print("       golpe %.1f m/s a %.0f m, lat %.1f, %.0f km/h" % [dv, sk.gone, p.track_lat, p.speed * 3.6]))
			sk.pilot = func(_dt: float) -> void: pass
			game.session._give_ai(p, 0.97, 0.8, 1.0, 5)
			game.session.ai[p]._next_mistake = 1e9
	if OS.has_environment("TRAZA"): _trace(sk, p)
	var res := await _run(float(d.goal[0]) * 2.5 + 20.0 if not Skill.more(d) else 200.0)
	if res.is_empty():
		_ok("%s: no ha terminado (a %.0f m, %.1f km/h, %s)" % [id, sk.gone, p.speed * 3.6, sk.hint], false)
		return
	print("     %-12s %s  %s  sanción %.0f   → oro %.1f plata %.1f bronce %.1f" % [id, Skill.label(d, float(res.value)), res.why, sk.pen, float(res.value) * 1.05, float(res.value) * 1.12, float(res.value) * 1.24])
	_ok("%s: el piloto automático consigue el oro" % id, res.ok and int(res.get("medal", 0)) == 3)


func _trace(sk: Skill, p: Car) -> void:
	while is_instance_valid(sk) and sk.state != Skill.DONE:
		await get_tree().create_timer(0.5).timeout
		var loc := p.global_basis.inverse() * p.linear_velocity
		print("       %5.1f s  %5.0f m  lat %5.1f  %4.0f km/h  deriva %4.0f°  volante %5.2f  gas %.1f freno %.1f mano %.0f  curva %.4f  %s" % [sk.clock, sk.gone, p.track_lat, p.speed * 3.6, rad_to_deg(atan2(loc.x, maxf(-loc.z, 1.0))), p.input.steer, p.input.throttle, p.input.brake, p.input.handbrake, game.track.data.sample(game.track.data.curv, p.track_s), sk.text])


## Volante hacia un punto por delante, a «lat» metros del centro
func _hold(p: Car, lat: float, ahead := 0.0) -> void:
	var a := ahead if ahead > 0.0 else 8.0 + p.speed * 0.5
	var at := p.to_local(game.track.data.point(p.track_s + a, lat))
	p.input.analog_steer = true
	p.steer_assist = 0.0
	p.input.steer = clampf(atan((p.spec.rear_z - p.spec.front_z) * 2.0 * sin(atan2(at.x, -at.z)) / a) / p.spec.steer_lock, -1.0, 1.0)


## Derrape sostenido: busca un ángulo hacia el interior de la curva y lo mantiene con contravolante y gas
func _drift(p: Car) -> void:
	var td := game.track.data
	var v := p.speed
	var k := td.sample(td.curv, p.track_s + 6.0 + v * 0.55)
	var side := signf(k) if absf(k) > 0.004 else 0.0
	var loc := p.global_basis.inverse() * p.linear_velocity
	var beta := atan2(loc.x, maxf(-loc.z, 1.0))      # positivo: el coche resbala hacia su derecha
	var want := -side * 0.42
	var ahead := 7.0 + v * 0.45
	var at: Vector3 = p.to_local(td.point(p.track_s + ahead, td.sample(td.line, p.track_s + ahead) * 0.5))
	var path := atan2(at.x, -at.z)
	p.input.analog_steer = true
	p.steer_assist = 0.0
	p.input.steer = clampf((path * 0.9 + (beta - want) * (0.9 if side != 0.0 else 0.4) + p.angular_velocity.y * 0.10) / p.spec.steer_lock, -1.0, 1.0)
	var vt := 17.0 if side != 0.0 else 24.0
	p.input.handbrake = 1.0 if side != 0.0 and absf(beta) < 0.12 and v > 13.0 and absf(td.sample(td.curv, p.track_s)) > 0.004 else 0.0
	p.input.throttle = clampf(0.35 + (vt - v) * 0.2 + (0.5 if side != 0.0 and absf(beta) < absf(want) else 0.0), 0.0, 1.0) * (0.3 if absf(beta) > 0.8 else 1.0)
	p.input.brake = clampf((v - vt - 3.0) * 0.12, 0.0, 0.7)


func _cheats() -> void:
	await _load("eslalon")
	var sk := game.skill
	var p := game.player
	_ok("diez conos en su sitio", sk._cones.size() == 10)
	sk.pilot = func(_dt: float) -> void:      # recto por el centro: se lleva los conos por delante
		p.input.throttle = 0.4 if p.speed < 14.0 else 0.0
		_hold(p, 0.0)
	var r := await _run(80.0)
	_ok("pasar por encima de los conos cuesta %.0f s" % sk.pen, sk.pen >= 20.0 and r.ok and int(r.medal) == 0)
	_ok("los conos vuelan de verdad (%.1f m)" % sk._cones.map(func(c: RigidBody3D) -> float: return c.global_position.distance_to(sk._cone_at(sk._cones.find(c)).origin)).max(), sk._cones.any(func(c: RigidBody3D) -> bool: return c.global_position.distance_to(sk._cone_at(sk._cones.find(c)).origin) > 2.0))
	var far: Array = sk._cones.map(func(c: RigidBody3D) -> Vector3: return c.global_position - sk._cone_at(sk._cones.find(c)).origin)
	print("     ", far)
	_ok("ningún cono atraviesa el suelo", far.all(func(q: Vector3) -> bool: return q.y > -3.0))
	sk.restart()
	for i in 20: await get_tree().physics_frame
	_ok("al repetir, los conos y el coche vuelven a su sitio", sk._cones.all(func(c: RigidBody3D) -> bool: return c.global_position.distance_to(sk._cone_at(sk._cones.find(c)).origin) < 0.05) and p.speed < 0.2 and sk.state == Skill.READY and absf(sk.gone) < 0.01)
	sk.pilot = func(_dt: float) -> void:
		p.input.throttle = 0.6
		p.input.steer = 0.5
	r = await _run(40.0)
	_ok("salirse de la pista anula la prueba: «%s»" % r.get("why", ""), not r.is_empty() and not r.ok and Skill.medal("eslalon") == 0)
