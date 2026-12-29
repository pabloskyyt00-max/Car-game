extends Node
## Bajar del coche y andar, sin dibujar. prueba=basico | tactil | atropello | agua | vistas   [coche=id] [en=x,z] [salida=png hora=17 vista=0]
var bad := 0
var g: Roam
var o := {"prueba": "basico", "coche": "kessin_340c", "en": "0,1010", "hora": "14", "salida": "", "calidad": "2", "vista": "0", "trafico": "1"}


func ok(c: bool, t: String) -> void:
	print("  bien  " if c else "FALLO  ", t)
	if not c: bad += 1


func secs(t: float) -> void:
	for i in int(t * 120.0): await get_tree().physics_frame


func shot(n: String) -> void:
	if o.salida == "": return
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [o.salida, n])
	RenderingServer.render_loop_enabled = false


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	RenderingServer.render_loop_enabled = false
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.data.dynamic_res = false
	Settings.data.foot_view = int(o.vista)
	Settings.set_quality(int(o.calidad))
	g = Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": o.coche, "trial": true, "uid": 0, "start": 0, "seed": 7, "traffic": float(o.trafico), "weather": 0, "hour": float(o.hora), "hour_speed": 0.0}, true)
	await g.build(cfg)
	var at := String(o.en).split_floats(",")
	await g.travel(Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(at[0], g.people.ground_y(at[1]) + 0.4, at[1])))
	await secs(1.0)
	await call(o.prueba)
	print("=== ", "CORRECTO" if bad == 0 else "%d FALLOS" % bad, " ===")
	get_tree().quit(1 if bad else 0)


func basico() -> void:
	var f := g.foot
	ok(f.why_not() == "", "se puede bajar parado (%s)" % f.why_not())
	g.player.linear_velocity = -g.player.global_basis.z * 12.0
	await secs(0.1)
	ok(f.why_not() != "", "en marcha no: «%s»" % f.why_not())
	g.player.linear_velocity = Vector3.ZERO
	await secs(1.0)
	var car0 := g.player.global_position
	f.toggle()
	ok(f.state == OnFoot.OUT, "se baja")
	for i in 40: await get_tree().process_frame
	await shot("0_sale")
	await secs(1.0)
	ok(f.state == OnFoot.WALK and f.body.is_on_floor(), "de pie en el suelo")
	ok(OnFoot._gap_to(g.player, f.pos()) < 1.2, "junto al coche: %.2f m" % OnFoot._gap_to(g.player, f.pos()))
	ok(g.player.asleep, "motor parado")
	await secs(0.3)
	ok(f.spot.get("text", "") == "Subir al coche", "ofrece subir: %s" % f.spot.get("text", "nada"))
	await shot("1_junto")
	# anda alejándose del coche
	var away: Vector3 = (f.pos() - car0) * Vector3(1, 0, 1)
	var d := Vector2(away.x, away.z).normalized()
	f.yaw = atan2(-d.x, -d.y)
	var p0 := f.pos()
	f.pilot = {"want": d}
	await secs(2.0)
	var v := Vector2(f.pos().x - p0.x, f.pos().z - p0.z).length() / 2.0
	ok(v > 1.4 and v < 2.0, "anda a %.2f m/s" % v)
	await shot("2_anda")
	f.pilot = {"want": Vector2(1, 0), "fast": true}
	f.yaw = -PI * 0.5
	p0 = f.pos()
	await secs(2.0)
	v = Vector2(f.pos().x - p0.x, f.pos().z - p0.z).length() / 2.0
	ok(v > 4.0 and v < 5.8, "corre a %.2f m/s" % v)
	await shot("3_corre")
	ok(absf(f.pos().y - g.people.ground_y(f.pos().z)) < 0.6, "a la altura de la acera: %.2f" % (f.pos().y - g.people.ground_y(f.pos().z)))
	# salto
	f.pilot = {"want": Vector2.ZERO, "hop": true}
	var top := f.pos().y
	var y0 := top
	for i in 90:
		await get_tree().physics_frame
		top = maxf(top, f.pos().y)
	ok(top - y0 > 0.5 and top - y0 < 1.1, "salta %.2f m" % (top - y0))
	# contra una fachada no se atraviesa: se camina 12 s hacia el centro de la manzana
	var before := f.pos()
	f.pilot = {"want": Vector2(0, 1), "fast": true}
	f.yaw = PI
	await secs(6.0)
	var inside := _inside_building(f.pos())
	ok(not inside, "no se mete en un edificio (anduvo %.1f m)" % before.distance_to(f.pos()))
	await shot("4_fachada")
	f.pilot = {}
	# de vuelta al coche
	f.body.place(f.floor_at(g.player.to_global(Vector3(3.0, 0.5, 0.3))), 0.0)
	await secs(0.3)
	f.toggle()
	await secs(3.0)
	ok(f.state == OnFoot.CAR, "de vuelta al volante")
	ok(not g.player.asleep and not f.body.visible, "motor en marcha y nadie fuera")
	ok(g.player.global_position.distance_to(car0) < 1.0, "el coche no se ha movido: %.2f m" % g.player.global_position.distance_to(car0))
	g.pilot = true
	await secs(4.0)
	ok(g.player.speed > 4.0, "y conduce: %.1f m/s" % g.player.speed)


func _inside_building(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 60, 0), p + Vector3(0, 2.2, 0), 2)
	return not g.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Plantarse en mitad de la calle: los coches frenan y, si no les da tiempo, te apartas. A nadie se le atropella.
func atropello() -> void:
	var f := g.foot
	f.toggle()
	await secs(1.5)
	for lead in [32.0, 9.0]:
		var c: TrafficCar = null
		for i in 120 * 30:
			await get_tree().physics_frame
			var l := g.traffic.cars.filter(func(q: TrafficCar) -> bool: return q.driving and q.v > 7.0 and q.left() > 70.0 and g.world.solid_at(q.global_position))
			l.sort_custom(func(x: TrafficCar, y: TrafficCar) -> bool: return x.global_position.distance_squared_to(f.pos()) < y.global_position.distance_squared_to(f.pos()))
			if l.size():
				c = l[0]
				break
		ok(c != null, "hay un coche en marcha para probar (delante a %.0f m)" % lead)
		if c == null: return
		var keep := c.at(c.s + c.half_len + lead)
		c.at(c.s)
		f.body.place(f.floor_at(keep + Vector3.UP), 0.0)
		print("  a %.1f m/s" % c.v)
		var hits := 0
		var near := 1e9
		var low := 99.0
		var p0 := f.pos()
		for i in 120 * 8:
			await get_tree().physics_frame
			if not is_instance_valid(c): break
			var l: Vector3 = c.to_local(f.pos())
			near = minf(near, l.length() - c.half_len)
			if c.driving: low = minf(low, c.v)
			if absf(l.x) < c.half_wid - 0.1 and absf(l.z) < c.half_len - 0.1 and absf(l.y) < 2.0: hits += 1
		await shot("calle%d" % lead)
		ok(hits == 0, "no te atraviesa; pasa a %.1f m, baja a %.1f m/s y te mueves %.1f m" % [near, low, f.pos().distance_to(p0)])


func agua() -> void:
	var f := g.foot
	f.toggle()
	await secs(1.5)
	# del paseo hacia el mar
	f.body.place(f.floor_at(Vector3(20, 9, 1500), 4.0, 12.0), PI)
	await secs(0.3)
	f.pilot = {"want": Vector2(0, 1), "fast": true}
	f.yaw = PI
	var low := 99.0
	var z := 0.0
	for i in 120 * 25:
		await get_tree().physics_frame
		low = minf(low, f.pos().y)
		z = maxf(z, f.pos().z)
	print("llega hasta z=%.0f, y mínima %.2f, ahora %s" % [z, low, f.pos().snapped(Vector3.ONE * 0.1)])
	ok(low > -4.0 and f.pos().y > -1.2, "no se cae del mapa")


func tactil() -> void:
	Settings.data.touch_force = true
	g.touch.visible = true
	var f := g.foot
	var t := g.touch
	ok("exit" in t.keys(), "botón de bajar al estar parado")
	t._press("exit")
	await secs(1.5)
	ok(f.state == OnFoot.WALK and t.foot, "a pie, con sus botones: %s" % [t.keys()])
	PlayerInput.last_device = "tactil"
	var s := t.size
	var send := func(i: int, p: Vector2, down: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.index = i
		e.position = t.get_global_transform_with_canvas() * p
		e.pressed = down
		get_viewport().push_input(e, true)
	var drag := func(i: int, p: Vector2, r: Vector2) -> void:
		var e := InputEventScreenDrag.new()
		e.index = i
		e.position = t.get_global_transform_with_canvas() * p
		e.relative = r
		get_viewport().push_input(e, true)
	send.call(0, s * Vector2(0.15, 0.7), true)
	await get_tree().process_frame
	drag.call(0, s * Vector2(0.15, 0.7) + Vector2(0, -90), Vector2(0, -90))
	await secs(0.2)
	var p0 := f.pos()
	await secs(1.5)
	ok(f.pos().distance_to(p0) > 1.5, "la palanca hace andar: %.1f m" % f.pos().distance_to(p0))
	var y0 := f.yaw
	send.call(1, s * Vector2(0.6, 0.45), true)
	await get_tree().process_frame
	drag.call(1, s * Vector2(0.7, 0.45), Vector2(180, 0))
	await secs(0.1)
	ok(absf(wrapf(f.yaw - y0, -PI, PI)) > 0.3, "arrastrar mira alrededor: %.2f rad" % wrapf(f.yaw - y0, -PI, PI))
	send.call(1, s * Vector2(0.7, 0.45), false)
	send.call(0, s * Vector2(0.15, 0.7), false)
	await secs(0.8)
	ok(f.body.pace() < 0.1, "al soltar se para")
	send.call(2, t.center("jump"), true)
	await secs(0.25)
	ok(not f.body.is_on_floor(), "salta con el botón")
	send.call(2, t.center("jump"), false)
	await secs(1.0)
	await shot("tactil")
	f.body.place(f.floor_at(g.player.to_global(Vector3(2.0, 0.5, 0.3))), 0.0)
	await secs(0.4)
	send.call(3, t.center("use"), true)
	await secs(0.1)
	send.call(3, t.center("use"), false)
	await secs(3.0)
	ok(f.state == OnFoot.CAR and not t.foot, "sube con el botón de usar")


## El claxon: quien va delante se aparta, la gente se vuelve; y a pie, un saludo que contestan
func claxon() -> void:
	var p := g.player
	await secs(3.0)
	var t: TrafficCar = null
	for i in 40:      # coloca tu coche detrás de alguien que circule
		for c in g.traffic.cars: if c.driving and c.v > 5.0 and c.left() > 120.0: t = c
		if t: break
		await secs(1.0)
	if t == null:
		ok(false, "hay tráfico")
		return
	var at := t.global_transform.translated_local(Vector3(0, 0.3, 14.0))
	p.place(at, t.v)
	await secs(0.2)
	var shy0 := t.shy
	PlayerInput.horn_pressed.emit()
	ok(g._more.toots == 1, "suena")
	ok(t.polite > 4.0, "quien va delante lo oye")
	PlayerInput.horn_pressed.emit()
	ok(g._more.toots == 1, "sin ráfagas")
	await secs(2.0)
	ok(t.shy > shy0 + 0.4, "y se aparta: %.2f" % t.shy)
	await secs(4.0)
	ok(t.polite <= 0.0 and t.shy_to == 0.0, "luego sigue como si nada")


func saludo() -> void:
	var f := g.foot
	f.toggle()
	await secs(1.2)
	ok(f.state == OnFoot.WALK, "a pie")
	var q: People.Person = null
	for i in 60:
		for x in g.people.folk: if not x.fixed and x.grounded and x.pos.distance_to(f.pos()) < 70.0: q = x
		if q: break
		await secs(0.5)
	if q == null:
		ok(false, "hay gente")
		return
	var said := []
	g.street.said.connect(func(a: String, b: String) -> void: said.append([a, b]))
	for k in 6:      # alguno puede no ver el saludo
		var d := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
		f.body.place(q.pos + d * 3.4 + Vector3(0, 0.15, 0), q.yaw + PI)
		f.yaw = q.yaw + PI
		await secs(0.3)
		PlayerInput.horn_pressed.emit()
		await secs(0.4)
		if k == 0:
			ok(f.body.pose == 9, "levantas la mano")
			await shot("saludo")
		if q.waves: break
		await secs(3.0)
	ok(q.hail > 0.0 and q.pose == 9, "contesta con la mano")
	var to := f.pos() - q.pos
	await secs(0.6)
	ok(absf(wrapf(q.yaw - atan2(-to.x, -to.z), -PI, PI)) < 0.3, "y te mira")
	await shot("saludo2")
	ok(said.size() > 0 and String(said[0][1]) in StreetLife.HI, "y con palabras: %s" % [said])
	await secs(2.5)
	ok(f.body.pose == 0 and q.pose != 9, "y cada uno a lo suyo")
	var n: int = g.people.hear(q.pos, Vector3.FORWARD)
	ok(n >= 1 and q.hail > 0.0, "a un bocinazo se vuelven %d" % n)


## Las vistas a pie, para mirarlas en foto: linterna de noche, primera persona y catalejo
func vistas() -> void:
	g.foot.toggle()
	await secs(1.6)
	ok(g.foot.state == OnFoot.WALK, "a pie")
	g.street.step(true)
	await secs(0.4)
	if not o.has("catalejo"):
		if o.has("luz"): g.foot.torch()
		await secs(0.4)
		await shot("vista")
	else:
		var l: Array = g.street.things.filter(func(q: Dictionary) -> bool: return q.kind == "catalejo" and q.node != null)
		ok(l.size() > 0, "hay catalejos cargados: %d" % l.size())
		if l.is_empty(): return
		g.foot.body.place(l[0].pos + Vector3(0, 0, -1.0), 0.0)
		await secs(0.5)
		ok(g.foot.spot.get("text", "") == "Mirar por el catalejo", "el catalejo a mano: " + String(g.foot.spot.get("text", "")))
		g.foot.use()
		await secs(0.8)
		ok(g.foot.state == OnFoot.SIT, "mirando")
		await shot("catalejo")
