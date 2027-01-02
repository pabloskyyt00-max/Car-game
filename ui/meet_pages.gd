class_name MeetPages
extends RefCounted
## La quedada por dentro: ver los coches de cerca, hablar con sus dueños, comprar, cambiar, concursar y picarse.
## El mundo no se para: la gente se mueve, suena la música y la cámara gira alrededor del coche que miras.
const TIPS := {"pintura": "Un color a medida, un acabado especial o un vinilo", "cuerpo": "Llantas, alerón y aletas", "detalles": "Lunas, pinzas, faros, luz por debajo o matrícula", "mecanica": "Mejoras de motor, frenos y suspensión",
	"rareza": "Depende del coche: los raros y antiguos dan más", "estado": "Repáralo y ponle neumáticos nuevos", "tema": "Trae un coche que pegue con la noche"}
var m: Control
var meet: Meet
var sel := -1                   ## coche que se mira: -1, el tuyo
var mate := 0                   ## compañero de sala que se mira (0, ninguno)
var cam: Camera3D
var yaw := 0.5
var pitch := 0.16
var dist := 6.0
var _at := Vector3.ZERO
var _snap := true
var _spin := true
var _fingers := {}
var _inside := false
var _say := ""
var _asked := ""
var _left: Label
var _side := 0.0                ## parte de la pantalla que tapa el panel
var _rev := -1.0                ## segundos del acelerón en marcha
var _rev_i := -2
var _up := {}                   ## capós que has levantado tú
var _res := {}                  ## lo ganado en el concurso
var _bought := 0
var _wait := false
var _far := false               ## has venido andando y tu coche no está aquí


func _init(main: Control) -> void:
	m = main
	Net.game_msg.connect(func(_from: int, k: int, _d: Dictionary) -> void:
		if k == Net.VOTE and on() and m.stack[-1] == page_vote: m._rebuild())


func roam() -> Roam: return m.game as Roam


## Tu coche del garaje, o nada si es prestado o se juega en red
func mine() -> Dictionary:
	var g := roam()
	return {} if g == null or g.online or g.cfg.trial else Career.car(int(g.cfg.uid))


func on() -> bool:
	return meet != null and is_instance_valid(meet) and m.game is Roam and m.stack.any(func(p: Callable) -> bool: return p.get_object() == self)


static func car_name(sp: VehicleSpec) -> String: return sp.display_name()
static func first(w: Dictionary) -> String: return String(w.who).get_slice(" ", 0)


func button(x: Meet, size := 32) -> Button:
	return Kit.button(Loc.f("Quedada: %s", x.title()), enter.bind(x), size)


# --- Entrar y salir --------------------------------------------------------------------------------------------------------
func enter(x: Meet, i := -1) -> void:
	var g := roam()
	if g == null or g.session or not is_instance_valid(x): return
	meet = x
	sel = i
	_far = g.foot.on and g.player.global_position.distance_to(x.global_position) > float(x.place.r) + 45.0
	mate = 0
	_say = ""
	_res = {}
	_bought = 0
	_up.clear()
	if not mine().is_empty(): Career.store_condition(int(g.cfg.uid), g.player, 0.0)
	if g.touch: g.touch.release_all()
	m.get_tree().paused = false
	g.held = true
	x.quiet = true
	_inside = g.rig.is_inside()
	if _inside: g.player.visual.set_inside(false)
	cam = Camera3D.new()
	cam.near = 0.08
	cam.far = 9000.0
	cam.fov = 48.0
	m.add_child(cam)
	cam.make_current()
	_snap = true
	_spin = true
	_front()
	m.stack.clear()
	if i >= 0:      # andando se va derecho a ese coche
		m.stack = [page_list, page_car]
		m._rebuild()
	else: m.go(page_list)


## Se llama sola en cuanto la quedada deja de estar en pantalla
func close() -> void:
	var g := roam()
	if cam:
		cam.queue_free()
		cam = null
	_fingers.clear()
	_stop_rev()
	if g and is_instance_valid(g.rig):
		if meet and is_instance_valid(meet):
			meet.quiet = false
			for i in _up: if i >= 0 and meet.cars[i]: HoodKit.lift(meet.cars[i], false)
		if HoodKit.of(g.player):
			HoodKit.lift(g.player, false, true)
			HoodKit.of(g.player).drop()
		g.rig.cam.make_current()
		if _inside: g.player.visual.set_inside(true)
	_up.clear()
	meet = null


func tick(dt: float) -> void:
	if cam == null: return
	if not on():
		close()
		return
	if m.photo.cam: return
	if not cam.current: cam.make_current()
	for d in PlayerInput.pads():
		var x := PlayerInput.dead(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), 0.15)
		var y := PlayerInput.dead(Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y), 0.15)
		if x != 0.0 or y != 0.0: turn(Vector2(x, y) * dt * 420.0)
		var z := Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) - Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT)
		if absf(z) > 0.1: zoom(exp(z * dt * 1.4))
	if _spin: yaw = wrapf(yaw + dt * 0.07, -PI, PI)
	_place(dt)
	_rev_tick(dt)
	if is_instance_valid(_left): _left.text = _clock()


func _clock() -> String:
	var g := roam()
	if not g.meets.open.any(func(q: Dictionary) -> bool: return q.key == meet.o.key): return "Se está acabando: queda la última ronda"
	var s := g.meets.left()
	return Loc.f("Quedan %d min", ceili(s / 60.0)) if s > 90 else Loc.f("Quedan %d s", s)


# --- Cámara ------------------------------------------------------------------------------------------------------------------
func target() -> Node3D:
	var g := roam()
	if mate != 0 and g.mates.has(mate): return g.mates[mate]
	if sel >= 0 and sel < meet.cars.size() and meet.cars[sel]: return meet.cars[sel]
	return g.player


func _front() -> void:
	yaw = PI - 0.62      # de tres cuartos, por delante
	pitch = 0.17
	var c := target()
	dist = 1.42 * (c as VehicleBody).spec.dimensions.z if c is VehicleBody else 6.2
	dist = clampf(dist, 4.6, 9.0)


func turn(px: Vector2) -> void:
	_spin = false
	yaw = wrapf(yaw - px.x * 0.0052, -PI, PI)
	pitch = clampf(pitch + px.y * 0.0040, 0.02, 1.35)


func zoom(k: float) -> void: dist = clampf(dist * k, 2.4, 14.0)


func _place(dt: float) -> void:
	var c := target()
	var x := c.get_global_transform_interpolated()
	var t := x.origin + Vector3(0, 0.68, 0)
	var a := atan2(x.basis.z.x, x.basis.z.z) + yaw
	var way := Vector3(sin(a) * cos(pitch), sin(pitch), cos(a) * cos(pitch))
	var b := Basis.looking_at(-way, Vector3.UP)
	var view := m.size.x / maxf(1.0, m.size.y)
	var p := t + way * dist - b.x * _side * dist * tan(deg_to_rad(cam.fov * 0.5)) * view      # el coche queda en el hueco libre
	var s := cam.get_world_3d().direct_space_state
	if s:
		var q := PhysicsRayQueryParameters3D.create(t, p, 1 | 2 | 4)
		if c is CollisionObject3D: q.exclude = [(c as CollisionObject3D).get_rid()]
		var h := s.intersect_ray(q)
		if h: p = h.position + (t - p).normalized() * 0.25
		q.from = p + Vector3(0, 1.5, 0)
		q.to = p - Vector3(0, 0.35, 0)
		q.collision_mask = 1
		h = s.intersect_ray(q)
		if h: p.y = maxf(p.y, h.position.y + 0.35)
	var xf := Transform3D(b, p)
	if _snap or cam.global_position.distance_to(p) > 45.0: cam.global_transform = xf
	else: cam.global_transform = cam.global_transform.interpolate_with(xf, 1.0 - exp(-dt * 7.0))
	_snap = false


func _input(ev: InputEvent) -> void:
	if cam == null: return
	if ev is InputEventScreenTouch:
		if ev.pressed: _fingers[ev.index] = ev.position
		else: _fingers.erase(ev.index)
	elif ev is InputEventScreenDrag:
		var was := _fingers.duplicate()
		_fingers[ev.index] = ev.position
		if _fingers.size() == 1: turn(ev.relative)
		elif _fingers.size() == 2 and was.has(ev.index):
			var o: Vector2 = _fingers[_fingers.keys().filter(func(k: int) -> bool: return k != ev.index)[0]]
			zoom(clampf((was[ev.index] as Vector2).distance_to(o) / maxf(20.0, ev.position.distance_to(o)), 0.8, 1.25))
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.button_mask & MOUSE_BUTTON_MASK_LEFT: turn(ev.relative)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP: zoom(0.92)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom(1.0 / 0.92)


# --- Motor y capó ------------------------------------------------------------------------------------------------------------
## Tres acelerones, el último largo. Vale para cualquier coche de la quedada y para el tuyo.
func start_rev() -> void:
	_stop_rev()
	_rev = 0.0
	_rev_i = sel


func _stop_rev() -> void:
	if _rev < 0.0: return
	_rev = -1.0
	if m.game is Roam: roam().blip = 0.0
	if _rev_i >= 0 and is_instance_valid(meet) and _rev_i < meet.cars.size(): meet.hush(_rev_i)


func _rev_tick(dt: float) -> void:
	if _rev < 0.0: return
	var was := _rev
	_rev += dt
	var gas := 0.0
	for q in [[0.9, 1.25, 0.7], [1.9, 2.3, 0.85], [3.1, 4.3, 1.0]]: if _rev > q[0] and _rev < q[1]: gas = q[2]
	if _rev_i >= 0: meet.rev(_rev_i, gas)
	else: roam().blip = gas
	if was < 3.1 and _rev >= 3.1: roam().people.cheer(target().global_position, 16.0, 3.0)
	if _rev > 6.0: _stop_rev()


func _hood_button(c: Car, l: Dictionary) -> Button:
	var why := HoodKit.cannot(c.spec.id, l) if Packs.has("taller") else ""      # en el navegador se sabe cuando llegan las medidas
	if why == "" and c.visual.solid_far: why = "En este equipo no se abre el capó" if Lite.on() else "El coche aún está llegando"
	var k := HoodKit.of(c)
	return Kit.guarded("Bajar el capó" if k and k.target > 0.5 else "Levantar el capó", why, _hood.bind(c), 24, false)


func _hood(c: Car) -> void:
	if _wait: return
	var k := HoodKit.of(c)
	var raise: bool = k == null or k.target < 0.5
	if raise and k == null:
		_wait = true
		var need := HoodKit.packs(c.spec.id, c.visual.look)
		if not need.all(func(q: String) -> bool: return Packs.has(q)): m.toast("Trayendo el motor…")
		var ok := await Packs.fetch(need, 40.0)
		_wait = false
		if not on() or not is_instance_valid(c): return
		if not ok:
			m.toast("No ha llegado el motor. Comprueba la conexión.")
			return
		var why := HoodKit.cannot(c.spec.id, c.visual.look)
		if why != "":
			m.toast(why)
			m._rebuild()
			return
	HoodKit.lift(c, raise)
	_up[sel] = true
	if raise:
		var front := HoodKit.zone_of(c.spec) == 3
		yaw = (PI - 0.42) if front else 0.42
		pitch = 0.46
		dist = clampf(dist, 4.2, 5.2)
		_spin = false
	m._rebuild()


# --- Armazón -------------------------------------------------------------------------------------------------------------------
func _pane(title: String, sub: String) -> VBoxContainer:
	var pad := Control.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.gui_input.connect(_input)
	m.layer.add_child(pad)
	var w := minf(640.0 if Kit.big() else 590.0, m.size.x * 0.52)
	_side = (w + m.margin() + m._safe()) / maxf(1.0, m.size.x)
	_left = null
	return m._panel(w, title, sub)


func _look(i: int, who := 0) -> void:
	if i != sel or who != mate:
		_stop_rev()
		sel = i
		mate = who
		_say = ""
		_front()


func _buttons(v: Container, l: Array) -> void:
	var h := HBoxContainer.new()
	v.add_child(h)
	for b: Control in l:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)


func _bubble(c: Container, who: String, t: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color(Meet.COL, 0.16), 10, Color(Meet.COL, 0.5), 16))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	v.add_child(Kit.label(who, 18, Meet.COL.lightened(0.35), "Bold"))
	v.add_child(Kit.flow(Kit.label(t, 22)))


func _head(c: Container, t: String) -> void: c.add_child(Kit.label(Loc.up(t), 18, Kit.ACC, "Bold"))


func _style(c: Container, s: Dictionary, tips := false) -> void:
	_head(c, Loc.f("Estilo: %d puntos", roundi(s.total)))
	for q in Meets.CRITERIA:
		c.add_child(Kit.bar(q[1], Loc.f("%d de %d", [roundi(s[q[0]]), q[2]]), float(s[q[0]]) / float(q[2])))
		if tips and float(s[q[0]]) < 0.55 * float(q[2]): c.add_child(Kit.flow(Kit.label(TIPS[q[0]], 18, Kit.DIM)))


func _sold(i: int) -> bool: return Meets.done(meet.o, "v%d" % meet.guests[i].seed)


# --- La quedada ------------------------------------------------------------------------------------------------------------------
func page_list() -> void:
	if not on():
		m.resume()
		return
	var g := roam()
	var o := meet.o
	_look(-1)
	var v := _pane(meet.title(), Loc.f("%s. %s.", [meet.place.name, Meets.THEMES[o.theme][1]]))
	_left = Kit.label(_clock(), 21, Kit.ACC, "Bold")
	v.add_child(_left)
	var c: VBoxContainer = m._scroll(v)
	if g.online:
		c.add_child(Kit.flow(Kit.label("Con amigos se viene a pasar el rato: aquí no se gana ni se gasta dinero.", 20, Kit.DIM)))
		c.add_child(Kit.button("Votar al mejor coche de la sala", m.go.bind(page_vote), 27, true))
	else:
		_fame(c)
		var me := mine()
		if _far: c.add_child(Kit.flow(Kit.label("Has venido andando. Para concursar o vender, trae tu coche hasta aquí.", 20, Kit.DIM)))
		elif me.is_empty(): c.add_child(Kit.flow(Kit.label("Has venido con un coche prestado. Para concursar, vender o cambiar trae uno tuyo.", 20, Kit.DIM)))
		else:
			var s := Meets.score(me, o.theme)
			var q := Meets.suitor(o, me)
			_entry(c, Loc.f("Tu %s", g.player.spec.model), Loc.f("%d puntos de estilo%s", [roundi(s.total), Loc.f("  ·  %s te da %s", [q.who, Career.fmt(int(q.offer))]) if not q.is_empty() else ""]), g.player.spec.index, m.go.bind(page_mine))
		var last: Dictionary = Meets.st().get("last", {})
		if _far: pass
		elif Meets.done(o, "concurso"): c.add_child(Kit.button(Loc.f("Concurso de estilo: quedaste %dº", (int(last.get("pos", 0)) + 1)), m.go.bind(page_contest), 25))
		else: c.add_child(Kit.button(Loc.f("Concurso de estilo  ·  %s al ganador", Career.fmt(_prize(0))), m.go.bind(page_contest), 25, true))
	_head(c, "Coches de la quedada")
	for i in meet.guests.size():
		var w: Dictionary = meet.guests[i]
		var sp := VehicleSpec.peek(w.car.id)
		_entry(c, car_name(sp), _tags(i), sp.index, func() -> void:
			_look(i)
			m.go(page_car))
	_buttons(v, [m.photo.button(26), Kit.button("Volver a conducir", m.resume, 28, true)])


func _fame(c: Container) -> void:
	var f := Meets.fame()
	var k := Meets.fame_level()
	var top := k >= Meets.FAME.size() - 1
	var to := f if top else int(Meets.FAME[k + 1][1])
	var from := int(Meets.FAME[k][1])
	c.add_child(Kit.bar(Loc.f("Tu fama: %s", Meets.FAME[k][0]), "%d" % f if top else Loc.f("%d de %d", [f, to]), 1.0 if top else float(f - from) / maxf(1.0, to - from), Meet.COL))


func _prize(i: int) -> int:
	return int(roundf(Meets.PRIZE[i] * (1.0 + 0.15 * Meets.fame_level()) * (4.0 if meet.o.theme == "leyendas" else 1.0) / 50.0) * 50.0)


func _tags(i: int) -> String:
	var w: Dictionary = meet.guests[i]
	var l := [first(w)]
	if roam().online: return first(w)
	if _sold(i): return "Ya es tuyo"
	if w.sells: l.append(Loc.f("lo vende por %s", Career.fmt(Meets.price(w, meet.o))))
	elif w.swaps: l.append("lo cambia")
	if w.races: l.append("se pica")
	return Loc.list(l, "  ·  ")


func _entry(c: Container, t: String, sub: String, index: int, cb: Callable) -> void:
	var q := Kit.list_button(false, cb, 84.0 if Kit.big() else 72.0)
	c.add_child(q[0])
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for z in [[t, 23, Kit.TXT, "Bold"], [sub, 18, Kit.DIM, "Medium"]]:
		var l := Kit.label(z[0], z[1], z[2], z[3])
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	q[1].add_child(v)
	q[1].add_child(Kit.badge(index))


# --- Un coche -------------------------------------------------------------------------------------------------------------------
func _step(d: int) -> void:
	var n := meet.guests.size()
	var i := sel
	for k in n:
		i = posmod(i + d, n)
		if meet.cars[i]: break
	_look(i)
	m._rebuild()


func page_car() -> void:
	if not on() or sel < 0:
		m.back()
		return
	var g := roam()
	var w: Dictionary = meet.guests[sel]
	var o := meet.o
	var sp := VehicleSpec.peek(w.car.id)
	var gone: bool = _sold(sel) or meet.cars[sel] == null
	if _say == "":
		_say = Meets.talk(w, "hola", o)
		_asked = "hola"
		if not g.online:
			var up := Meets.greet(o, w)
			if up > 0: m.toast(Loc.f("Fama nueva: %s", Meets.FAME[up][0]))
	var v := _pane(car_name(sp), Loc.f("%d  ·  %s  ·  de %s", [sp.year, sp.category, w.who]))
	var c: VBoxContainer = m._scroll(v)
	_bubble(c, w.who, _say)
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 10)
	f.add_theme_constant_override("v_separation", 10)
	c.add_child(f)
	for q in [["hecho", "¿Qué le has hecho?"], ["corre", "¿Corre mucho?"], ["venta", "¿Lo vendes?"]]:
		if g.online and q[0] == "venta": continue
		f.add_child(Kit.button(q[1], func() -> void:
			_say = Meets.talk(w, q[0], o)
			_asked = q[0]
			m._rebuild(), 21, _asked == q[0]))
	if not gone:
		_buttons(c, [_hood_button(meet.cars[sel], Look.of_car(w.car)), Kit.button("Que lo haga sonar", start_rev, 24)])
		if not g.online:
			if w.sells: c.add_child(Kit.button(Loc.f("Hablar del precio  ·  %s", Career.fmt(Meets.price(w, o))), m.go.bind(page_deal), 26, true))
			if w.swaps: c.add_child(Kit.guarded("Ofrecer mi coche a cambio", "Para cambiar, trae un coche tuyo" if mine().is_empty() or _far else "", m.go.bind(page_swap), 26, false))
			if w.races: c.add_child(Kit.button("Picarse en la recta" if Meets.done(o, "pique%d" % w.seed) else Loc.f("Picarse en la recta  ·  %s", Career.fmt(Meets.duel_prize(w, g.player.spec))), m.go.bind(page_duel), 26))
	var t := Perf.tuned(w.car.id, Meets.tune_of(w.car))
	m._fact(c, "Potencia", Loc.f("%d CV", roundi(t.peak_power().x)))
	m._fact(c, "Peso", Loc.f("%d kg", roundi(t.mass)))
	m._fact(c, "Tracción", Loc.cap(String(Career.DRIVES[sp.drivetrain])))
	m._fact(c, "Kilómetros", Loc.f("%s km", Career.fmt(int(w.car.km)).trim_suffix(" Cr")))
	_style(c, Meets.score(w.car, o.theme))
	_buttons(v, [Kit.button("Volver", m.back, 26), Kit.button("Anterior", _step.bind(-1), 26), Kit.button("Siguiente", _step.bind(1), 26)])


## Tu coche, visto por el público
func page_mine() -> void:
	var me := mine()
	if not on() or me.is_empty():
		m.back()
		return
	_look(-1)
	var g := roam()
	var o := meet.o
	var v := _pane(Loc.f("Tu %s", g.player.spec.model), Loc.f("Así lo ven en «%s»", meet.title()))
	var c: VBoxContainer = m._scroll(v)
	var q := Meets.suitor(o, me)
	if not q.is_empty():
		_bubble(c, q.who, Loc.f("Oye, ¿lo vendes? Te doy %s ahora mismo. En el concesionario te darían %s.", [Career.fmt(int(q.offer)), Career.fmt(Career.sell_value(me))]))
		c.add_child(Kit.guarded("Aceptar la oferta", Meets.cannot_sell(o, me), m.go.bind(page_sell), 25, false))
	_buttons(c, [_hood_button(g.player, Look.of_car(me)), Kit.button("Darle al acelerador", start_rev, 24)])
	_style(c, Meets.score(me, o.theme), true)
	v.add_child(Kit.button("Volver", m.back, 26))


# --- Tratos ----------------------------------------------------------------------------------------------------------------------
func page_deal() -> void:
	if not on() or sel < 0:
		m.back()
		return
	var w: Dictionary = meet.guests[sel]
	var o := meet.o
	var sp := VehicleSpec.peek(w.car.id)
	var now := Meets.price(w, o)
	var v := _pane(Loc.f("Comprar el %s", sp.model), Loc.f("A %s, con todo lo que lleva puesto", w.who))
	var c: VBoxContainer = m._scroll(v)
	_bubble(c, w.who, _say)
	m._fact(c, "Pide", Career.fmt(now), Kit.OK if now < int(w.ask) else Kit.TXT)
	m._fact(c, "Vale en el concesionario", Career.fmt(Career.sell_value(w.car)))
	m._fact(c, "Mejoras que lleva", Career.fmt(int(w.car.invested)))
	m._fact(c, "Kilómetros", Loc.f("%s km", Career.fmt(int(w.car.km)).trim_suffix(" Cr")))
	m._fact(c, "Estado", Loc.f("%d %%", roundi(100.0 * (1.0 - Career.damage_level(w.car)))))
	m._fact(c, "Tu dinero", Career.fmt(Career.money()))
	var n := 3 - Meets.haggles(w, o)
	if now == int(w.ask) and n > 0 and not _sold(sel):
		_head(c, Loc.f("Regatear: %s", ("te queda un intento" if n == 1 else Loc.f("te quedan %d intentos", n))))
		_buttons(c, [5, 10, 15].map(func(k: int) -> Button: return Kit.button(Loc.f("−%d %%", k), func() -> void:
			var r := Meets.haggle(w, o, k / 100.0)
			_say = r.say
			m._rebuild(), 25)))
	v.add_child(Kit.guarded(Loc.f("Comprar por %s", Career.fmt(now)), Meets.cannot_buy(w, o), func() -> void:
		var uid := Meets.buy(w, o)
		if uid == 0: return
		_closed(uid, sel), 28))
	v.add_child(Kit.button("Volver", m.back, 26))


func page_swap() -> void:
	var me := mine()
	if not on() or sel < 0 or me.is_empty():
		m.back()
		return
	var w: Dictionary = meet.guests[sel]
	var o := meet.o
	var g := roam()
	var sp := VehicleSpec.peek(w.car.id)
	var d := Meets.swap_diff(w, o, me)
	var v := _pane("Cambio de coches", Loc.f("Tu %s por el %s de %s", [g.player.spec.model, sp.model, first(w)]))
	var c: VBoxContainer = m._scroll(v)
	_bubble(c, w.who, Loc.f("Me quedo tu %s y %s. ¿Hecho?", [g.player.spec.model, Loc.f("me pones %s", Career.fmt(d)) if d > 0 else (Loc.f("te doy %s", Career.fmt(-d)) if d < 0 else "quedamos en paz")]))
	m._fact(c, "Tu coche vale", Career.fmt(Career.sell_value(me)))
	m._fact(c, "Pide por el suyo", Career.fmt(int(w.ask)))
	m._fact(c, "Pones tú" if d > 0 else "Te dan", Career.fmt(absi(d)), Kit.TXT if d > 0 else Kit.OK)
	c.add_child(Kit.flow(Kit.label(Loc.f("El cambio es definitivo: tu %s se va con todas sus mejoras y te vas de aquí conduciendo el %s.", [g.player.spec.model, sp.model]), 20, Kit.DIM)))
	v.add_child(Kit.guarded("Cerrar el cambio", Meets.cannot_swap(w, o, me), func() -> void:
		var uid := Meets.swap(w, o, me)
		if uid == 0: return
		_closed(uid, sel), 28))
	v.add_child(Kit.button("Volver", m.back, 26))


func page_sell() -> void:
	var me := mine()
	var q := Meets.suitor(meet.o, me) if on() else {}
	if q.is_empty():
		m.back()
		return
	var v := _pane(Loc.f("Vender tu %s", roam().player.spec.model), Loc.f("A %s, por %s", [q.who, Career.fmt(int(q.offer))]))
	var c: VBoxContainer = m._scroll(v)
	m._fact(c, "En el concesionario", Career.fmt(Career.sell_value(me)))
	m._fact(c, "Te da de más", Career.fmt(int(q.offer) - Career.sell_value(me)), Kit.OK)
	var next: Array = Career.garage().filter(func(k: Dictionary) -> bool: return k != me)
	if next.size(): c.add_child(Kit.flow(Kit.label(Loc.f("La venta es definitiva. Te traerán tu %s para volver.", VehicleSpec.peek(next[0].id).model), 20, Kit.DIM)))
	v.add_child(Kit.guarded(Loc.f("Vender por %s", Career.fmt(int(q.offer))), Meets.cannot_sell(meet.o, me), func() -> void:
		var n := Meets.sell_mine(meet.o, me)
		if n == 0: return
		m.toast(Loc.f("Vendido por %s", Career.fmt(n)))
		drive_off(), 28))
	v.add_child(Kit.button("Volver", m.back, 26))


func _closed(uid: int, i: int) -> void:
	_bought = uid
	m.stack = [page_list]
	m.go(page_closed.bind(i))


## Trato hecho: a conducirlo, o al garaje. Si has dado el tuyo a cambio, te vas con el nuevo.
func page_closed(i: int) -> void:
	if not on():
		m.resume()
		return
	_look(i)
	var sp := VehicleSpec.peek(meet.guests[i].car.id)
	var swapped: bool = not roam().cfg.trial and mine().is_empty()
	var v := _pane("¡Es tuyo!", car_name(sp))
	m._gap(v)
	v.add_child(Kit.flow(Kit.label("Ya está en tu garaje, con todo lo que llevaba puesto.", 23)))
	m._gap(v)
	v.add_child(Kit.button("Salir conduciéndolo", func() -> void:
		Career.select(_bought)
		drive_off(), 28, true))
	if not swapped: v.add_child(Kit.button("Mandarlo al garaje y seguir aquí", func() -> void:
		meet.leave(i)
		_look(-1)
		m.back(), 26))


## Vuelve a la puerta de la quedada con el coche que tengas elegido
func drive_off() -> void:
	var g := roam()
	var cfg := Roam.default_roam()
	for k in ["weather", "hour_speed", "traffic", "seed"]: cfg[k] = g.cfg[k]
	cfg.hour = g.atmo.hour
	cfg.meet = int(meet.o.place)
	close()
	m.play(cfg)


# --- Concurso ----------------------------------------------------------------------------------------------------------------------
func page_contest() -> void:
	if not on():
		m.back()
		return
	var o := meet.o
	var last: Dictionary = Meets.st().get("last", {})
	if Meets.done(o, "concurso") and last.get("key", "") == o.key:
		_podium(last)
		return
	_look(-1)
	var me := mine()
	var v := _pane("Concurso de estilo", "Vota el público, uno a uno. Solo se puede participar una vez por quedada.")
	var c: VBoxContainer = m._scroll(v)
	for i in 3: m._fact(c, Loc.f("%dº premio", (i + 1)), Career.fmt(_prize(i)), Kit.OK if i == 0 else Kit.TXT)
	if me.is_empty(): c.add_child(Kit.flow(Kit.label("Solo se concursa con un coche tuyo.", 20, Kit.DIM)))
	else: _style(c, Meets.score(me, o.theme), true)
	v.add_child(Kit.guarded(Loc.f("Participar con tu %s", roam().player.spec.model), "Trae un coche tuyo" if me.is_empty() else "", func() -> void:
		_res = Meets.enter(o, meet.guests, me)
		roam().goals.weekly("meet", "", int(int(_res.get("pos", 9)) < 3))
		roam().people.cheer(meet.hub.origin, 60.0, 6.0)
		m._rebuild(), 28))
	v.add_child(Kit.button("Volver", m.back, 26))


func _podium(r: Dictionary) -> void:
	var rows: Array = r.rows
	var win := -1
	for i in meet.guests.size(): if not rows[0].you and int(meet.guests[i].seed) == int(rows[0].seed) and meet.cars[i]: win = i
	_look(win)
	var pos := int(r.pos)
	var v := _pane("¡Has ganado!" if pos == 0 else Loc.f("Has quedado %dº", (pos + 1)), Loc.f("Concurso de estilo  ·  %s", meet.title()))
	var c: VBoxContainer = m._scroll(v)
	if not _res.is_empty():
		if int(_res.money) > 0: m._fact(c, "Premio", "+" + Career.fmt(int(_res.money)), Kit.OK)
		m._fact(c, "Fama", Loc.f("+%d", int(_res.fame)), Meet.COL.lightened(0.35))
		for n in _res.notes: m._fact(c, n[0], "+" + Career.fmt(int(n[1])), Kit.OK)
	_head(c, "Votos")
	var top := maxf(1.0, float(rows[0].votes))
	for i in (range(rows.size()) if pos < rows.size() else range(rows.size()) + [pos]):
		var q: Dictionary = rows[i] if i < rows.size() else r.get("me", rows[0])
		c.add_child(Kit.bar(Loc.f("%dº  %s  ·  %s", [i + 1, "Tú" if q.you else String(q.who).get_slice(" ", 0), VehicleSpec.peek(q.id).model]), str(int(q.votes)), float(q.votes) / top, Meet.COL if q.you else Kit.ACC))
	v.add_child(Kit.button("Volver", m.back, 26))


# --- Piques -----------------------------------------------------------------------------------------------------------------------
func page_duel() -> void:
	if not on() or sel < 0:
		m.back()
		return
	var g := roam()
	var w: Dictionary = meet.guests[sel]
	var o := meet.o
	var t := Perf.tuned(w.car.id, Meets.tune_of(w.car))
	var again := Meets.done(o, "pique%d" % w.seed)
	var v := _pane(Loc.f("Pique con %s", first(w)), "402 metros en la recta del aeródromo, sin tráfico. Quien llegue antes, gana.")
	var c: VBoxContainer = m._scroll(v)
	_head(c, car_name(t))
	m._fact(c, "Potencia", Loc.f("%d CV", roundi(t.peak_power().x)))
	m._fact(c, "Kilos por caballo", ("%.1f" % (t.mass / maxf(1.0, t.peak_power().x))).replace(".", ","))
	_head(c, Loc.f("Tu %s", g.player.spec.model))
	m._fact(c, "Potencia", Loc.f("%d CV", roundi(g.player.spec.peak_power().x)))
	m._fact(c, "Kilos por caballo", ("%.1f" % (g.player.spec.mass / maxf(1.0, g.player.spec.peak_power().x))).replace(".", ","))
	if g.cfg.trial: c.add_child(Kit.flow(Kit.label("Con un coche prestado se corre sin premio.", 20, Kit.DIM)))
	elif again: c.add_child(Kit.flow(Kit.label("Ya habéis corrido hoy: la revancha es por gusto, sin premio.", 20, Kit.DIM)))
	else: m._fact(c, "Si ganas", Career.fmt(Meets.duel_prize(w, g.player.spec)), Kit.OK)
	v.add_child(Kit.button("Ir a la recta", func() -> void: _duel(o, w), 28, true))
	v.add_child(Kit.button("Volver", m.back, 26))


func _duel(o: Dictionary, w: Dictionary) -> void:
	var g := roam()
	m.stack.clear()
	close()
	m._rebuild()
	m._show_loading(Loc.f("Pique con %s", first(w)))
	m.get_tree().paused = false
	g.held = false
	await g.start_duel(o, w)
	m._loaded()


func again() -> void:
	var s := roam().session as MeetDrag
	_duel(s.meet, s.rival)


func page_duel_end() -> void:
	var s := roam().session as MeetDrag
	m._dim()
	var rows: Array = m._results
	var won: bool = rows[0].player and rows[0].finished
	var v: VBoxContainer = m._panel(minf(760.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "¡Has ganado!" if won else Loc.f("Ha ganado %s", first(s.rival)), Loc.f("402 metros  ·  pique con %s", s.rival.who))
	var c: VBoxContainer = m._scroll(v)
	for r in rows: m._fact(c, Loc.f("%s  ·  %s", ["Tú" if r.player else String(r.name).get_slice(" ", 0), r.model]), LapTimer.fmt(r.time) if r.finished else "No llega", Kit.OK if r == rows[0] else Kit.TXT)
	var q := s.result
	if q.is_empty(): c.add_child(Kit.flow(Kit.label("Con un coche prestado no hay premio.", 20, Kit.DIM)))
	elif q.again: c.add_child(Kit.flow(Kit.label("Esta era por gusto: el premio solo se da la primera vez.", 20, Kit.DIM)))
	else:
		if int(q.money) > 0: m._fact(c, "Premio", "+" + Career.fmt(int(q.money)), Kit.OK)
		m._fact(c, "Fama", Loc.f("+%d", int(q.fame)), Meet.COL.lightened(0.35))
		for n in q.notes: m._fact(c, n[0], "+" + Career.fmt(int(n[1])), Kit.OK)
	_buttons(v, [Kit.button("Revancha", again, 27), Kit.button("Volver a la quedada", back_to.bind(s.meet), 27, true)])
	_buttons(v, [m.replays.button(25), Kit.button("Seguir conduciendo", m.roam.keep_driving, 25)])


## De la recta a la puerta de la quedada, si sigue abierta
func back_to(o: Dictionary) -> void:
	var g := roam()
	g.end_race()
	if g.meets.edition_now() == int(o.ed): m.roam_travel(g.meets.gate(o))
	else:
		m.toast("La quedada ya ha terminado")
		m.resume()


# --- Con amigos --------------------------------------------------------------------------------------------------------------------
func page_vote() -> void:
	if not on() or not roam().online:
		m.back()
		return
	var g := roam()
	var v := _pane("El mejor coche de la sala", "Un voto por persona, y el tuyo no cuenta para ti. Puedes cambiarlo cuando quieras.")
	var c: VBoxContainer = m._scroll(v)
	var t := Net.tally()
	var ids: Array = Net.players.keys().filter(func(id: int) -> bool: return Net.in_game(id))
	ids.sort_custom(func(a: int, b: int) -> bool: return t.get(a, 0) > t.get(b, 0) or t.get(a, 0) == t.get(b, 0) and a < b)
	var mine_ := int(Net.votes.get(Net.me, 0))
	for id: int in ids:
		var p: Dictionary = Net.players[id]
		var n := int(t.get(id, 0))
		var sp := VehicleSpec.peek(p.car)
		_entry(c, "%s%s" % [p.name, " (tú)" if id == Net.me else ""], Loc.f("%s  ·  %s%s", [car_name(sp), Loc.n_of(n, "voto", "votos"), "  ·  le has votado" if id == mine_ else ""]), sp.index, func() -> void:
			_look(-1, 0 if id == Net.me else id)
			m._rebuild())
	if ids.size() < 2: c.add_child(Kit.flow(Kit.label("Todavía estás a solas. Cuando entre alguien más podréis votar.", 20, Kit.DIM)))
	if mate != 0 and Net.players.has(mate): v.add_child(Kit.guarded(Loc.f("Votar por %s", Net.players[mate].name), "Ya tiene tu voto" if mine_ == mate else "", func() -> void: Net.send_vote(mate), 27))
	v.add_child(Kit.button("Volver", m.back, 26))
