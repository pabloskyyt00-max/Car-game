extends Node
## Policía sin dibujar. prueba=alto | nivel (nivel=1..5) | fuga | freno | control   [coche=id] [seg=60] [ritmo=0.8]
## «nivel» conduce tu coche por la ciudad y la comarca con la policía detrás y mide si te siguen de verdad.
var o := {"prueba": "alto", "nivel": "3", "coche": "kessin_340c", "seg": "50", "ritmo": "0.80", "en": "0", "semilla": "3", "clima": "0"}
var bad := 0
var g: Roam
var lead: TrafficCar
var rng := RandomNumberGenerator.new()


func ok(v: bool, what: String) -> void:
	print(("  bien  " if v else "  FALLO ") + what)
	if not v: bad += 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.set_quality(1)
	seed(int(o.semilla))
	rng.seed = int(o.semilla)
	Career.earn(50000, "Prueba")
	var uid := Career.buy(o.coche, 0)
	if uid <= 0:
		SaveGame.data.money = 20000000
		uid = Career.buy(o.coche, 0)
	SaveGame.data.money = 50000
	Career.select(uid)
	g = Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"start": int(o.en), "seed": int(o.semilla), "traffic": 1.0, "weather": int(o.clima), "hour": 12.0, "hour_speed": 0.0, "police": 2}, true)
	await g.build(cfg)
	g.police._rng.seed = int(o.semilla)
	g.player.input.analog_steer = true
	await call("_" + String(o.prueba))
	print("RESULTADO ", "TODO CORRECTO" if bad == 0 else "%d FALLOS" % bad)
	get_tree().quit(1 if bad else 0)


func step(n := 1) -> void: for i in n: await get_tree().physics_frame


## Piloto de fuga: elige camino como un coche del tráfico, pero deprisa
func flee(pace: float) -> void:
	var p := g.player.global_position
	if lead == null or lead.at(lead.s).distance_to(p) > 30.0:
		var h := g.net.locate(p, 200.0)
		if h.is_empty() or h[0].lanes.is_empty(): return
		if lead: lead.free()
		lead = TrafficCar.new()
		lead.net = g.net
		lead.spec = g.player.spec
		lead.begin(h[0], 1 if h[0].dir(h[1]).dot(-g.player.global_basis.z) >= 0.0 else -1, 0, h[1])
	while lead.left() < 260.0 and not lead.ended: lead.extend(rng)
	while lead.left() > 2.0 and lead.at(lead.s + 1.0).distance_squared_to(p) < lead.at(lead.s).distance_squared_to(p): lead.s += 1.0
	lead.trim()
	var v := maxf(g.player.speed, 0.0)
	var l := g.player.to_local(lead.at(minf(lead.s + 5.0 + v * 0.40, lead.cum[-1])))
	var want := 70.0 * pace
	var d := 0.0
	while d < 20.0 + v * v / 10.0:      # curvas que vienen
		var a := lead.at(minf(lead.s + d, lead.cum[-1]))
		var b := lead.at(minf(lead.s + d + 7.0, lead.cum[-1]))
		var c := lead.at(minf(lead.s + d + 14.0, lead.cum[-1]))
		var q := absf(Vector2(b.x - a.x, b.z - a.z).angle_to(Vector2(c.x - b.x, c.z - b.z))) / 7.0
		var vc := sqrt(9.5 * pace / maxf(q / (1.0 + 2.0 * q), 1e-4))
		want = minf(want, sqrt(vc * vc + 2.0 * 6.0 * pace * maxf(0.0, d - 4.0)))
		d += 7.0
	var i := g.player.input
	i.analog_steer = true
	g.player.steer_assist = 0.0
	i.steer = clampf(atan2(l.x, -l.z) * 1.5, -1.0, 1.0)
	i.throttle = clampf((want - v) * 0.4, 0.0, 1.0)
	i.brake = clampf((v - want - 0.5) * 0.3, 0.0, 1.0) if v > 0.6 else 0.0
	i.handbrake = 0.0


func _dbg(u: PoliceUnit) -> String:
	if u.mode != PoliceUnit.ROAD: return ""
	var l := u.car.to_local(u._aim)
	var h := g.net.locate(u.car.global_position, 60.0)
	return " <áng %.1f a %.0f m, vía %d lat %.1f, ruta %d k %d, atrás %.1f>" % [atan2(l.x, -l.z), l.length(), h[0].type if h.size() else -1, h[2] if h.size() else 0.0, u._path.size(), u._k, u._back]


func drive_only() -> void: g.set_physics_process(false)      # conduce la prueba, no el teclado


func on_tick() -> void:      # lo que hacía el paso del juego y aquí hace falta
	if Engine.get_physics_frames() % 48 == 0: g.limit = roundi(g.goals.here[0].limit * 3.6) if g.goals.on_road else 0


## Una patrulla te pilla: parar cuesta poco, no parar acaba en persecución
func _alto() -> void:
	drive_only()
	var p := g.police
	p._rest = 0.0
	ok(g.traffic.cars.filter(func(c: TrafficCar) -> bool: return c.patrol).size() == 2, "hay dos patrullas entre el tráfico")
	for c in g.traffic.cars: if c.patrol: ok(c.has_meta("kit") and c.view.mat.get_shader_parameter("ads").resource_path.ends_with("rotulos.png"), "patrulla con puente de luces y rótulos: %s" % c.spec.id)
	for round_ in 2:
		p._rest = 0.0
		var at := g.net.meta.travel[0] as Dictionary
		await g.travel(Transform3D(Basis(Vector3.UP, float(at.yaw)), Vector3(at.pos[0], at.pos[1], at.pos[2])))
		p._rest = 0.0
		var cop: TrafficCar = null
		for c in g.traffic.cars:
			if c.patrol: cop = c
		ok(cop != null, "otra patrulla al volver")
		if cop == null: return
		# a su lado y despacio: no pasa nada
		var xf := g.net.behind(cop.tail[0], cop.s if cop.tail[1] > 0 else cop.tail[0].length - cop.s, float(cop.tail[1]), 30.0)
		var h := g.net.locate(cop.global_position, 30.0)
		xf = g.net.behind(h[0], h[1], 1.0 if h[0].dir(h[1]).dot(cop.forward()) > 0.0 else -1.0, 32.0)
		g._drop(xf)
		for i in 240:
			await step()
			on_tick()
		ok(p.phase == Police.CALM, "despacio no te dicen nada")
		if not is_instance_valid(cop) or cop.global_position.distance_to(g.player.global_position) > 90.0:
			cop = null
			for c in g.traffic.cars: if c.patrol and c.global_position.distance_to(g.player.global_position) < 90.0: cop = c
		g.player.place(g.player.global_transform, 34.0)
		var t := 0.0
		while p.phase == Police.CALM and t < 4.0:
			await step()
			on_tick()
			g.limit = 50
			if g.player.speed < 28.0: g.player.linear_velocity = -g.player.global_basis.z * 32.0
			t += 1.0 / 120.0
		ok(p.phase == Police.STOP, "a 120 en ciudad te dan el alto (%.1f s): %s" % [t, p.why])
		if p.phase == Police.CALM: return
		ok(p.units.size() == 1 and p.units[0].kit.on and p.units[0].siren.playing, "un coche con luces y sirena")
		ok(g.wanted(), "con la policía detrás no se viaja")
		var money := Career.money()
		t = 0.0
		if round_ == 0:      # paras
			while p.phase == Police.STOP and t < 25.0:
				await step()
				on_tick()
				g.player.input.throttle = 0.0
				g.player.input.brake = 1.0 if g.player.speed > 0.5 else 0.0
				g.player.input.handbrake = 1.0 if g.player.speed <= 0.5 else 0.0
				t += 1.0 / 120.0
			ok(p.phase == Police.CALM and Career.money() < money and Career.money() > money - 700, "parar a la primera: multa de %d y listo (%.1f s)" % [money - Career.money(), t])
			ok(int(Police.st().tickets) == 1, "queda apuntada")
			g.player.input.handbrake = 0.0
			for i in 1500:
				await step()
				if p.units.is_empty(): break
			ok(p.units.is_empty() and g.cars == [g.player] and not g.traffic.racing, "la patrulla se va y la calle vuelve a lo suyo")
		else:
			while p.phase == Police.STOP and t < 25.0:
				await step()
				on_tick()
				flee(0.6)
				t += 1.0 / 120.0
			ok(p.phase in [Police.CHASE, Police.SEARCH], "no parar: persecución (%.1f s)" % t)
			p.give_up()
			ok(p.phase == Police.CAUGHT and Career.money() == money - 400, "entregarse cuesta la multa del nivel 1")
			p.release()


## Conduce huyendo durante un rato con un nivel fijo y mide a los perseguidores
func _nivel() -> void:
	drive_only()
	var p := g.police
	var k := int(o.nivel)
	for i in 400:
		await step()
		flee(float(o.ritmo))
	p.hunt(k + 0.5, "Prueba")
	var secs := float(o.seg)
	var near := 0.0
	var sum := 0.0
	var n := 0
	var most := 0
	var flips := 0.0
	var off := 0.0
	var busts := [0]
	var hits := 0
	var speed := 0.0
	var worst := 0
	var respawn := 0
	var blocks := 0
	var had := 0
	var ms := 0.0
	p.caught.connect(func(_q: Dictionary) -> void: busts[0] += 1)
	for i in int(secs * 120.0):
		await step()
		on_tick()
		flee(float(o.ritmo))
		p.heat = minf(p.heat, k + 0.9)
		if p.phase == Police.CAUGHT:
			p.release()
			break
		if p.blocks.size() > had: blocks += 1
		had = p.blocks.size()
		if i % 12 or i < 1200: continue
		most = maxi(most, p.units.size())
		speed += maxf(0.0, g.player.speed)
		n += 1
		var best := 1e9
		for u in p.units:
			best = minf(best, u.car.global_position.distance_to(g.player.global_position))
			if u.car.global_basis.y.y < 0.4: flips += 0.1
			if u.car.on_track_wheels < 2 and not u.car.freeze: off += 0.1
		if best < maxf(60.0, g.player.speed * 3.5): near += 0.1
		if o.has("ver") and i % 240 == 0: print("   %3d s · yo %3.0f km/h · fase %d · %s" % [i / 120, g.player.speed * 3.6, p.phase, " | ".join(p.units.map(func(u: PoliceUnit) -> String: return "%s m%d a %3.0f m, %3.0f de %3.0f km/h%s%s" % [u.car.spec.id.get_slice("_", 1).left(5), u.mode, u.car.global_position.distance_to(g.player.global_position), u.car.speed * 3.6, u._want * 3.6, " ve" if u.sees else "", (" lado %.1f" % u._side if absf(u._side) > 0.3 else "") + _dbg(u)]))])
		if best < 1e8: sum += best
	hits = p.rammed
	var t := n * 0.1
	secs = t
	print("  nivel %d · %.0f s a %.0f km/h de media · %d unidades · la más cercana a %.0f m de media, a menos de 3,5 s el %d%% · fuera del asfalto %.1f s · volcadas %.1f s · golpes contigo %d · controles %d · detenido %d · fase %d" % [k, t, speed / maxf(1, n) * 3.6, most, sum / maxf(1, n), roundi(100.0 * near / maxf(t, 0.1)), off, flips, hits, blocks, busts[0], p.phase])
	for u in p.units: print("     %s · a %.0f m · %.0f km/h · modo %d · atasco %.0f · índice %d" % [u.car.spec.id, u.dist, u.car.speed * 3.6, u.mode, u._jam, VehicleSpec.peek(u.car.spec.id).index])
	ok(most == mini(k, 5), "llegan %d unidades" % most)
	ok(near / maxf(t, 0.1) > (0.45 if k > 1 else 0.25), "te siguen de cerca")
	ok(flips < 4.0, "no van volcadas")
	ok(off < t * most * 0.25, "van por la calzada")


## Se esconde: desaparece de su vista y tiene que acabar en fuga con premio
func _fuga() -> void:
	drive_only()
	var p := g.police
	p.hunt(float(o.nivel) + 0.2, "Prueba")
	await step(1200)
	ok(p.units.size() > 0, "%d unidades" % p.units.size())
	var info := []
	p.away.connect(func(q: Dictionary) -> void: info.append(q))
	p.time = 40.0
	var t: Dictionary = g.net.meta.travel[2]
	g.player.global_position = Vector3(t.pos[0], t.pos[1], t.pos[2])
	await g.world.fill(g.player.global_position)
	g._drop(Transform3D(Basis(Vector3.UP, float(t.yaw)), Vector3(t.pos[0], t.pos[1], t.pos[2])))
	p._chase(4.0, 1e9)      # nadie te ve
	var m := Career.money()
	var s := 0.0
	var phases := {}
	p._spawn_t = 99.0
	while info.is_empty() and s < 70.0:
		await step()
		s += 1.0 / 120.0
		phases[p.phase] = true
		if p.phase == Police.CHASE and s > 4.0:      # lo han encontrado: a otro sitio
			g.player.input.throttle = 0.0
	ok(phases.has(Police.SEARCH), "pasan a buscarte")
	ok(info.size() == 1, "te pierden a los %.0f s" % s)
	if info.size(): ok(Career.money() >= m + Police.PRIZE[int(info[0].level)] and int(Police.st().away) == 1, "premio de %d Cr y %d puntos" % [info[0].money, info[0].xp])
	await step(300)
	ok(p.units.is_empty(), "no queda nadie")


## Parado en una persecución: te rodean y te detienen
func _freno() -> void:
	drive_only()
	var p := g.police
	var info := []
	p.caught.connect(func(q: Dictionary) -> void: info.append(q))
	p.hunt(float(o.nivel) + 0.2, "Prueba")
	var m := Career.money()
	var t := 0.0
	while info.is_empty() and t < 60.0:
		await step()
		t += 1.0 / 120.0
		g.player.input.throttle = 0.0
		g.player.input.brake = 0.0
		g.player.input.handbrake = 1.0
	ok(info.size() == 1, "detenido a los %.0f s" % t)
	if info.is_empty():
		for u in p.units: print("     %s a %.0f m · %.0f km/h · ve %s · modo %d · atasco %.0f · quiere %.0f" % [u.car.spec.id, u.car.global_position.distance_to(g.player.global_position), u.car.speed * 3.6, u.sees, u.mode, u._jam, u._want])
		return
	ok(Career.money() == m - int(info[0].fine) and int(info[0].fine) == Police.FINE[int(info[0].level)], "multa de %d" % info[0].fine)
	p.release()
	await step(3000)
	ok(p.units.size() < 2, "se van (%d)" % p.units.size())
	g.player.wheels[0].flat = true
	ok(g.repair_price() >= 120 and g.repair() and g.flats() == 0, "la rueda pinchada se cambia desde la pausa")


## Un control en la carretera: hueco libre, pinchos y recogida
func _control() -> void:
	drive_only()
	var p := g.police
	p.hunt(4.3, "Prueba")
	p._spawn_t = 999.0
	var made := false
	var t := 0.0
	while not made and t < 60.0:
		await step()
		on_tick()
		flee(0.55)
		p.heat = 4.3
		p.lost = 0.0
		p.phase = Police.CHASE
		t += 1.0 / 120.0
		if int(t * 120.0) % 60 == 0 and t > 3.0: made = p._road_block()
	ok(made, "control montado a los %.0f s" % t)
	if not made: return
	var b: Dictionary = p.blocks[0]
	await step(240)
	var up := true
	for c: TrafficCar in b.cars: up = up and c.global_basis.y.y > 0.95 and c.linear_velocity.length() < 0.3 and absf(c.global_position.y - b.pos.y) < 0.8
	ok(up, "%d coches cruzados y quietos" % b.cars.size())
	var sk: PoliceSpikes = b.spikes
	ok(sk != null, "con pinchos en el hueco")
	var gap := 1e9
	for c: TrafficCar in b.cars:
		var l := sk.global_transform.affine_inverse() * c.global_position
		gap = minf(gap, absf(l.x) - c.half_len)
	ok(gap > 1.2, "por el hueco cabe un coche (%.1f m a cada lado del centro)" % gap)
	var xf := sk.global_transform
	g._drop(Transform3D(xf.basis, xf.origin + xf.basis.z * 14.0))
	g.player.place(g.player.global_transform, 14.0)
	await step(200)
	ok(g.flats() >= 2, "los pinchos pinchan %d ruedas" % g.flats())
	p.clear()
	await step(3)
	ok(p.blocks.is_empty() and g.traffic.others.is_empty(), "se recoge")
