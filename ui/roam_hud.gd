class_name RoamHud
extends Hud
## Información del modo libre: minimapa con navegador, calle y límite, reto en marcha y dinero ganado.
var roam: Roam
var map: RoadMap
var _pops: Array = []        ## [texto, créditos, tiempo]
var _icon_t := 0.0
var _icons: Array = []
var _gate_t := 0.0
var _radio := ""
var _radio_t := 0.0
var _voice := "RADIO"


func setup(g: Game) -> void:
	game = g
	roam = g as Roam
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_fb = Kit.font("Bold")
	_fm = Kit.font("Medium")
	_fk = Kit.font("Black")
	map = RoadMap.new()
	map.mouse_filter = MOUSE_FILTER_IGNORE
	map.setup(roam.net, false)
	add_child(map)
	roam.goals.message.connect(show_message)
	roam.goals.paid.connect(func(t: String, n: int) -> void: _pops.append([t, n, 4.5]))
	_icons = Goals.list(roam.net) + ([] if roam.online else Goals.outlaws())
	if roam.jobs:
		roam.jobs.message.connect(show_message)
		roam.jobs.said.connect(func(who: String, t: String) -> void:
			_voice = Loc.up(who)
			_radio = t
			_radio_t = 4.5)
	roam.street.message.connect(show_message)
	roam.street.paid.connect(func(t: String, n: int) -> void: _pops.append([t, n, 4.5]))
	roam.street.said.connect(say)
	roam.shaken.connect(func(q: Dictionary) -> void:
		show_message("¡Has escapado con el bote!" if int(q.pay.win) > int(q.put) else ("¡Has escapado, y con tu apuesta!" if int(q.pay.win) > 0 else "Sin bote, pero con el coche"), "record" if int(q.pay.win) > 0 else "go")
		if int(q.pay.win) > 0: _pops.append([Loc.f("%dº · %s", [int(q.pos), q.race]), int(q.pay.win), 8.0])
		for n in q.pay.done: _pops.append([n[0], int(n[1]), 8.0]))
	if roam.police: link_police()


func say(who: String, t: String) -> void:
	_voice = Loc.up(who)
	_radio = t
	_radio_t = 4.5


func link_police() -> void:
	roam.police.message.connect(show_message)
	roam.police.radio.connect(func(t: String) -> void:
		_voice = "RADIO"
		_radio = t
		_radio_t = 4.2)
	roam.police.away.connect(func(q: Dictionary) -> void:
		show_message("¡Has escapado!", "record")
		if int(q.money) > 0: _pops.append([Loc.f("Fuga de nivel %d", int(q.level)), int(q.money), 6.0])
		for n in q.notes: _pops.append([n[0], int(n[1]), 6.0]))


func race_on(s: StreetSession) -> void:
	_lights = -1
	_msg_t = 0.0
	s.message.connect(func(t: String, k: String) -> void:
		if k == "gate": _gate_t = 1.2
		else: show_message(t, k))
	s.lights.connect(func(n: int) -> void:
		_lights = n
		_lights_t = 1.6)


func race_off() -> void:
	_lights = -1
	_msg_t = 0.0


func map_rect() -> Rect2:
	var safe := game.safe_margin()
	var t := game.touch != null and game.touch.visible
	var s := Vector2(250, 190) if t else Vector2(300, 236)
	return Rect2(Vector2(size.x - 36.0 - safe - s.x, 118.0 if t else 34.0), s)


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or game.stopped(): return
	var hit := false
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available(): hit = true
	if ev is InputEventScreenTouch and ev.pressed: hit = true
	if hit and map_rect().has_point(get_global_transform_with_canvas().affine_inverse() * ev.position):
		get_viewport().set_input_as_handled()
		roam.map_requested.emit()


func _process(dt: float) -> void:
	_msg_t = maxf(0.0, _msg_t - dt)
	_gate_t = maxf(0.0, _gate_t - dt)
	_radio_t = maxf(0.0, _radio_t - dt)
	if _lights == 0: _lights_t = maxf(0.0, _lights_t - dt)
	for i in range(_pops.size() - 1, -1, -1):
		_pops[i][2] -= dt
		if _pops[i][2] <= 0.0: _pops.remove_at(i)
	_acc += dt
	if _acc <= (0.04 if Settings.lite else 0.033 if Settings.is_mobile() else 0.0) or roam.player == null: return
	_acc = 0.0
	_update_map(dt)
	queue_redraw()


func _update_map(dt: float) -> void:
	var c_ := roam.player
	var r := map_rect()
	map.position = r.position
	map.size = r.size
	var p := roam.me()
	var f := -roam.player.global_basis.z if not roam.foot.on else Vector3(-sin(roam.foot.yaw), 0, -cos(roam.foot.yaw))
	map.at = Vector2(p.x, p.z)
	map.me = map.at
	map.heading = -atan2(f.x, -f.z)
	map.rot = lerp_angle(map.rot, map.heading, 0.2)
	map.zoom = lerpf(map.zoom, lerpf(0.42, 0.20, clampf(absf(roam.player.speed) / 50.0, 0.0, 1.0)) if not roam.foot.on else 0.85, 0.04)
	map.offset = Vector2(0.5, 0.66)
	map.dest = Vector2(roam.dest.x, roam.dest.z) if roam.dest != null else Vector2.INF
	map.others = roam.mate_dots()
	if roam.foot.on: map.others.append([Vector2(c_.global_position.x, c_.global_position.z), Color(1.0, 0.86, 0.2), "Tu coche"])
	map.ring = [Vector2(roam.police.last.x, roam.police.last.z), roam.police.ring] if roam.police and roam.police.phase == Police.SEARCH else []
	if roam.jobs and roam.jobs.phase == JobKeeper.FETCH and roam.jobs.job.kind == "captura": map.ring = [Vector2(roam.jobs.job.from.pos.x, roam.jobs.job.from.pos.z), 110.0]
	if roam.session and not roam.session.finish_order.has(roam.player):
		var lt: StreetTimer = roam.session.timers[roam.player]
		var g := roam.track.data.center(lt.gate_s(lt.next))
		map.dest = Vector2(g.x, g.z)
	_icon_t -= dt
	if _icon_t < 0.0:
		_icon_t = 0.5
		map.icons = [] if roam.session else (_icons + roam.meets.list() + (roam.jobs.list() if roam.jobs else [])).map(func(q: Dictionary) -> Array: return [Vector2(q.pos.x, q.pos.z), q.kind, Goals.medal(q.kind, q.name), false])
		map.set_route(roam.gps_ahead())
	map.refresh()


func _draw() -> void:
	if roam == null or roam.player == null: return
	var c := roam.player
	var W := size.x
	var H := size.y
	var touch := game.touch != null and game.touch.visible
	var safe := game.safe_margin()
	var L := 36.0 + safe
	var R := W - 36.0 - safe
	var mr := map_rect()
	_plate(mr.grow(5), 0.62)
	# calle, límite y navegador, debajo del minimapa
	var y := mr.end.y + 34.0
	if roam.place != "": _t(Vector2(mr.position.x - 120, y), roam.place, 21, Color.WHITE, _fb, HORIZONTAL_ALIGNMENT_RIGHT, mr.size.x + 120 - (50 if roam.limit > 0 else 0))
	if roam.limit > 0:
		var q := Vector2(mr.end.x - 20, y - 8)
		Kit.dot(self, q, 20.0, Color(0.80, 0.05, 0.04))
		Kit.dot(self, q, 15.5, Color.WHITE)
		draw_string(_fb, q + Vector2(-20, 6), str(roam.limit), HORIZONTAL_ALIGNMENT_CENTER, 40, 16, Color.BLACK)
	if roam.gps.size() > 0 and roam.goals.route.is_empty() and roam.session == null:
		_t(Vector2(mr.position.x - 60, y + 32), (Loc.f("%.1f km", (roam.gps_left / 1000.0))) if roam.gps_left > 950.0 else Loc.f("%d m", (roundi(roam.gps_left / 10.0) * 10)), 21, Color(0.55, 0.82, 1.0), _fb, HORIZONTAL_ALIGNMENT_RIGHT, mr.size.x + 60)
	_draw_turn(Vector2(W * 0.5, 66.0))
	if roam.session is DragSession: _draw_drag(W, H, L)
	elif roam.session: _draw_race(W, H, L)
	else: _draw_free(W, L, touch)
	if roam.foot.on:
		_draw_foot(W, H, touch)
		_draw_msg(W, H)
		return
	var inside := game.rig.is_inside()
	if inside and not touch: _draw_press(Vector2(R - 170.0, H - 40.0), c)
	if not inside or touch: _draw_cluster(Vector2(W * 0.5 if touch else R - 170.0, H - (124.0 if touch else 150.0)), c)
	_draw_car_state(Vector2(L, H - 190.0) if not touch else Vector2(W * 0.5 + 176, H - 178), c, touch)
	_draw_msg(W, H)


func _draw_msg(W: float, H: float) -> void:
	if _msg_t > 0.0:
		var a := clampf(_msg_t * 2.0, 0.0, 1.0)
		var mc := {"go": Kit.OK, "warn": Color(1.0, 0.72, 0.2), "record": Kit.BEST}.get(_msg_kind, Color.WHITE) as Color
		var fs := 40 if _msg.length() > 34 else 46
		var tw := _fk.get_string_size(Loc.t(_msg), 0, -1, fs).x + 70.0
		var y := H * (0.31 if game.touch != null and game.touch.visible else 0.235)
		_plate(Rect2(W * 0.5 - tw * 0.5, y, tw, 78), 0.58 * a)
		_t(Vector2(W * 0.5 - tw * 0.5, y + 54), _msg, fs, Color(mc, a), _fk, HORIZONTAL_ALIGNMENT_CENTER, tw)


## A pie: lo que puedes hacer con lo que tienes delante, y las teclas la primera vez
func _draw_foot(W: float, H: float, touch: bool) -> void:
	var f := roam.foot
	if touch: return
	var pad := PlayerInput.last_device == "mando"
	if not f.spot.is_empty(): _chip(Vector2(W * 0.5, H - 178.0), "A" if pad else "E", String(f.spot.text), pad, 30)
	var a := clampf(16.0 - f.walked, 0.0, 1.0)      # la ayuda se va sola
	if a <= 0.0: return
	var l := [["LS", "Andar"], ["X", "Correr a pie"], ["B", "Saltar"], ["Y", "Cámara"], [PadGlyph.code_of(PlayerInput.pad_of("luces")), "Linterna"], [PadGlyph.code_of(PlayerInput.pad_of("bajar")), "Subir al coche"]] if pad else [["W A S D", "Andar"], ["Mayús", "Correr"], ["Espacio", "Saltar"], [_key("camara"), "Cámara"], [_key("luces"), "Linterna"], [_key("recolocar"), "Traer el coche"], [_key("bajar"), "Subir al coche"]]
	if pad: l.insert(5, [PadGlyph.code_of(PlayerInput.pad_of("recolocar")), "Traer el coche"])
	var x := 36.0 + game.safe_margin()
	var y := H - 36.0 - 34.0 * (l.size() - 1)
	_plate(Rect2(x - 14, y - 28, 268, 34.0 * l.size() + 16), 0.42 * a)
	for q in l:
		if pad: PadGlyph.paint(self, Vector2(x + 22, y - 7), 26.0, q[0], PlayerInput.family())
		else: _t(Vector2(x, y), q[0], 18, Color(1.0, 0.82, 0.3, a), _fb)
		_t(Vector2(x + (52 if pad else 96), y), q[1], 19, Color(1, 1, 1, 0.9 * a), _fm)
		y += 34.0


func _key(a: String) -> String:
	var k := PlayerInput.keys_of(a)
	return ControlPages.key_name(int(k[0])) if k.size() else "–"


## Una tecla (o un botón) y lo que hace
func _chip(o: Vector2, key: String, text: String, pad: bool, fs := 26) -> void:
	var tw := _fb.get_string_size(Loc.t(text), 0, -1, fs).x
	var kw := maxf(44.0, _fb.get_string_size(key, 0, -1, fs - 4).x + 24.0) if not pad else 48.0
	var w := tw + kw + 58.0
	var r := Rect2(o.x - w * 0.5, o.y - 32.0, w, 64.0)
	_plate(r, 0.72)
	if pad: PadGlyph.paint(self, Vector2(r.position.x + 16 + kw * 0.5, o.y), 42.0, key, PlayerInput.family())
	else:
		draw_style_box(Kit.dbox(Color(0.93, 0.94, 0.95), 8), Rect2(r.position.x + 16, o.y - 21, kw, 42))
		draw_string(_fb, Vector2(r.position.x + 16, o.y + 9), key, HORIZONTAL_ALIGNMENT_CENTER, kw, fs - 4, Color(0.08, 0.09, 0.10))
	_t(Vector2(r.position.x + kw + 34.0, o.y + fs * 0.36), text, fs, Color.WHITE, _fb)


## Carrera urbana: posición, vuelta o distancia, controles, tiempo y clasificación
func _draw_race(W: float, H: float, L: float) -> void:
	var ses: StreetSession = roam.session
	var c := roam.player
	var lt: StreetTimer = ses.timers[c]
	var y := 40.0
	var pos := str(ses.position_of(c))
	_plate(Rect2(L - 14, y - 8, 330, 100), 0.42)
	_t(Vector2(L, y + 74), pos, 96, Color.WHITE, _fk)
	var w := _fk.get_string_size(pos, 0, -1, 96).x
	_t(Vector2(L + w + 10, y + 74), "/ %d" % ses.cars.size(), 38, SUB, _fb)
	var x := L + w + 100.0
	var len_ := ses.road.lap_len()
	if ses.laps > 1:
		_t(Vector2(x, y + 42), "VUELTA", 20, SUB, _fb)
		_t(Vector2(x, y + 76), Loc.f("%d / %d", [clampi(lt.lap, 1, ses.laps), ses.laps]), 34, Color.WHITE, _fb)
	else:
		_t(Vector2(x, y + 42), "FALTAN", 20, SUB, _fb)
		var left := maxf(0.0, len_ * ses.laps - maxf(lt.progress, 0.0))
		_t(Vector2(x, y + 76), Loc.f("%.1f km", (left / 1000.0)) if left >= 950.0 else Loc.f("%d m", (roundi(left / 10.0) * 10)), 34, Color.WHITE, _fb)
	_draw_standings(Vector2(L, y + 108))
	# tiempo y avance por controles
	var ty := 110.0 if not roam.turn.is_empty() else 34.0
	_plate(Rect2(W * 0.5 - 150, ty, 300, 66), 0.62)
	_t(Vector2(W * 0.5 - 150, ty + 38), LapTimer.fmt(ses.clock if not ses._fin.has(c) else ses._fin[c][1]) if ses.state != RaceSession.State.GRID else "0:00.000", 36, Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, 300)
	var r := Rect2(W * 0.5 - 130, ty + 50, 260, 6)
	draw_rect(r, Color(1, 1, 1, 0.16))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(lt.progress / (len_ * ses.laps), 0.0, 1.0), 6)), Kit.OK if _gate_t > 0.0 else Kit.ACC)
	if ses.state == RaceSession.State.RUNNING and not ses.finish_order.has(c):
		if lt.missed:
			_plate(Rect2(W * 0.5 - 330, H * 0.36, 660, 96), 0.66)
			_t(Vector2(W * 0.5 - 330, H * 0.36 + 44), "TE HAS SALTADO UN CONTROL", 38, Kit.BAD, _fk, HORIZONTAL_ALIGNMENT_CENTER, 660)
			_t(Vector2(W * 0.5 - 330, H * 0.36 + 78), "Vuelve atrás o recoloca el coche", 24, Color.WHITE, _fb, HORIZONTAL_ALIGNMENT_CENTER, 660)
		elif lt.wrong_way > 1.2: _t(Vector2(0, H * 0.42), "SENTIDO CONTRARIO", 64, Kit.BAD, _fk, HORIZONTAL_ALIGNMENT_CENTER, W)
	if _lights >= 0 and _lights_t > 0.0: _draw_lights(W)
	if roam.wanted(): _draw_police(Vector2(W * 0.5, ty + 78.0))
	elif ses is OutlawSession:
		_plate(Rect2(W * 0.5 - 150, ty + 72, 300, 34), 0.50)
		_t(Vector2(W * 0.5 - 150, ty + 96), Loc.f("En juego: %s", Career.fmt(int((ses as OutlawSession).bet.pot))), 21, RoadMap.ICON.outlaw, _fb, HORIZONTAL_ALIGNMENT_CENTER, 300)
	_draw_radio(W)
	_draw_pops(L, y + 145.0 + 38.0 * mini(5, ses.cars.size()))


const BULB := {"pre": Color(1.0, 0.86, 0.55), "amber": Color(1.0, 0.55, 0.06), "green": Color(0.10, 1.0, 0.28), "red": Color(1.0, 0.10, 0.06)}


## Pista de aceleración: el árbol, la temperatura de las ruedas, tu cronómetro y lo que marca cada célula
func _draw_drag(W: float, H: float, L: float) -> void:
	var d := roam.session as DragSession
	var me: Dictionary = d.slips[d.player]
	var y := 34.0
	var title := Loc.f("%d METROS", roundi(float(Drag.MARKS[d.to])))
	var sub := "Pasada de prueba"
	if d.match_:
		title = Loc.up(String(Drag.CLASSES[int(roam.drag.k)][0]))
		sub = Drag.ROUNDS[int(roam.drag.round)]
	_plate(Rect2(L - 14, y, 360, 74 if d.foe == null else 104), 0.5)
	_t(Vector2(L, y + 34), title, 32, Color.WHITE, _fk)
	_t(Vector2(L, y + 62), sub, 21, SUB, _fb)
	if d.foe: _t(Vector2(L, y + 92), Loc.f("%s  ·  %s", [d.foe.driver_name, d.foe.spec.model]), 20, Color.WHITE, _fm, HORIZONTAL_ALIGNMENT_LEFT, 336)
	y += 88.0 if d.foe == null else 118.0
	if float(me.go) >= 0.0:
		_plate(Rect2(L - 14, y, 360, 34.0 * (1 + mini(me.t.size(), d.to + 1)) + 10.0), 0.42)
		_t(Vector2(L, y + 28), "Reacción", 20, SUB, _fb)
		_t(Vector2(L, y + 28), Loc.f("%.3f s", float(me.rt)), 22, Kit.BAD if me.foul else (Kit.BEST if float(me.rt) < 0.12 else Color.WHITE), _fb, HORIZONTAL_ALIGNMENT_RIGHT, 332)
		for k in mini(me.t.size(), d.to + 1):
			var yy := y + 28.0 + 34.0 * (k + 1)
			_t(Vector2(L, yy), Drag.NAMES[k], 20, SUB, _fb)
			_t(Vector2(L + 90, yy), Loc.f("%.3f s", float(me.t[k])), 22, Color.WHITE, _fb, HORIZONTAL_ALIGNMENT_RIGHT, 120)
			_t(Vector2(L + 90, yy), Loc.f("%d km/h", roundi(float(me.v[k]))), 20, SUB, _fm, HORIZONTAL_ALIGNMENT_RIGHT, 242)
	var since := d._now - d._go
	if d.step < DragSession.Step.RUN or since < 1.6 and not d.finish_order.has(d.player): _draw_tree(Vector2(W * 0.5, 30.0), d)
	elif not d.finish_order.has(d.player):
		_plate(Rect2(W * 0.5 - 150, 34, 300, 60 if d.index == 0.0 or me.t.size() < 2 else 94), 0.62)
		_t(Vector2(W * 0.5 - 150, 76), "%.2f" % maxf(0.0, d._now - float(me.go)) if float(me.go) >= 0.0 else "0.00", 42, Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, 300)
		if d.index > 0.0 and me.t.size() >= 2:
			var f := d.forecast(d.player)
			_t(Vector2(W * 0.5 - 150, 116), Loc.f("Vas a %.2f  ·  límite %.2f", [f, d.index]), 20, Kit.BAD if f < d.index else Kit.OK, _fb, HORIZONTAL_ALIGNMENT_CENTER, 300)
	if d.hint != "" and _msg_t <= 0.0:
		var tw := _fb.get_string_size(Loc.t(d.hint), 0, -1, 28).x + 60.0
		_plate(Rect2(W * 0.5 - tw * 0.5, H * 0.36, tw, 58), 0.6)
		_t(Vector2(W * 0.5 - tw * 0.5, H * 0.36 + 39), d.hint, 28, Color.WHITE, _fb, HORIZONTAL_ALIGNMENT_CENTER, tw)
	if d.step == DragSession.Step.BURN:
		var r := Rect2(W * 0.5 - 180, H * 0.36 + 98, 360, 16)
		_plate(Rect2(r.position + Vector2(-20, -38), Vector2(400, 66)), 0.6)
		_t(r.position + Vector2(0, -12), "Temperatura de las ruedas", 20, SUB, _fb)
		var hot := d.warm > 1.35
		_t(r.position + Vector2(0, -12), "Fría" if d.warm < 0.75 else ("Se pasa" if hot else "En su punto"), 20, Color(0.45, 0.70, 1.0) if d.warm < 0.75 else (Kit.BAD if hot else Kit.OK), _fb, HORIZONTAL_ALIGNMENT_RIGHT, 360)
		draw_rect(r, Color(1, 1, 1, 0.14))
		draw_rect(Rect2(r.position + Vector2(r.size.x * 0.375, 0), Vector2(r.size.x * 0.30, r.size.y)), Color(Kit.OK, 0.35))
		draw_rect(Rect2(r.position + Vector2(r.size.x * clampf(d.warm * 0.5, 0.0, 1.0) - 3.0, -4), Vector2(6, r.size.y + 8)), Color.WHITE)


func _draw_tree(o: Vector2, d: DragSession) -> void:
	_plate(Rect2(o + Vector2(-78, 0), Vector2(156, 232)), 0.66)
	for i in 2:
		var c: Car = d.cars[i] if i < d.cars.size() else null
		var s: Dictionary = d.slips[c] if c else {"stage": 0, "foul": false}
		var x := -38.0 if i == 0 else 38.0
		var off := Color(1, 1, 1, 0.12)
		var before := d.step < DragSession.Step.RUN
		for k in 2: Kit.dot(self, o + Vector2(x, 20.0 + 18.0 * k), 6.5, BULB.pre if before and c and (int(s.stage) > 0 if k == 0 else s.has("set")) else off)
		for k in 3: Kit.dot(self, o + Vector2(x, 70.0 + 34.0 * k), 14.0, BULB.amber if c and not s.foul and (d.amber == 3 if d.pro else d.amber == k + 1) else off)
		Kit.dot(self, o + Vector2(x, 172), 14.0, BULB.green if c and d.green and not s.foul else off)
		Kit.dot(self, o + Vector2(x, 206), 14.0, BULB.red if c and s.foul else off)


## Lo que se acaba de cobrar
func _draw_pops(L: float, py: float) -> void:
	for q in _pops:
		var a := clampf(float(q[2]) * 2.0, 0.0, 1.0)
		_t(Vector2(L, py), Loc.f("+%s", Career.fmt(int(q[1]))), 26, Color(Kit.OK, a), _fk)
		_t(Vector2(L + 150, py), q[0], 20, Color(1, 1, 1, a), _fm)
		py += 34.0


func _draw_radio(W: float) -> void:
	if _radio_t <= 0.0 or _radio.is_empty(): return
	var a := clampf(_radio_t * 2.0, 0.0, 1.0)
	var vw := _fb.get_string_size(Loc.t(_voice), 0, -1, 18).x + 14.0
	var tw := _fm.get_string_size(Loc.t(_radio), 0, -1, 22).x + vw + 32.0
	var o := Vector2(W * 0.5 - tw * 0.5, size.y * 0.235 + 92.0)
	_plate(Rect2(o, Vector2(tw, 42)), 0.5 * a)
	_t(o + Vector2(16, 28), _voice, 18, Color(0.45, 0.70, 1.0, a), _fb)
	_t(o + Vector2(16.0 + vw, 28), _radio, 22, Color(1, 1, 1, a), _fm)


## Conducción libre: dinero, hora y reto en marcha
func _draw_free(W: float, L: float, touch := false) -> void:
	_t(Vector2(L, 62), Career.fmt(Career.money()), 34, Color.WHITE, _fk)
	var road := Loc.f("%s   ·   Carreteras %d%%", [Kit.hhmm(roam.atmo.hour), roundi(roam.goals.road_share() * 100.0)])
	var signs := Loc.f("Carteles %d/%d", [roam.net.meta.boards.size() - roam.goals.boards_left(), roam.net.meta.boards.size()])
	if touch:      # en dos renglones, que al lado están los botones
		_t(Vector2(L, 92), road, 20, SUB, _fm)
		_t(Vector2(L, 118), signs, 20, SUB, _fm)
	else: _t(Vector2(L, 92), road + "   ·   " + signs, 20, SUB, _fm)
	_draw_pops(L, 152.0 if touch else 126.0)
	var at := Vector2(W * 0.5, 146.0 if touch else (34.0 if roam.turn.is_empty() else 110.0))      # con el dedo, debajo de los botones de arriba
	if roam.police and roam.police.busy(): _draw_police(at)
	elif roam.jobs and roam.jobs.on(): _draw_job(at)
	else: _draw_goal(at)
	_draw_radio(W)


## Encargo en marcha: adónde, cuánto queda y cómo va la carga, el viajero o el fugitivo
func _draw_job(o: Vector2) -> void:
	var j := roam.jobs
	var q := j.job
	var w := 470.0
	var x := o.x - w * 0.5
	_plate(Rect2(x, o.y, w, 104), 0.62)
	_t(Vector2(x, o.y + 27), Loc.f("%s · %s", [Loc.up(String(Jobs.KIND[q.kind])), q.name]), 19, SUB, _fb, HORIZONTAL_ALIGNMENT_CENTER, w)
	if j.phase == JobKeeper.FETCH:
		_t(Vector2(x, o.y + 62), Loc.f("Búscalo por %s" if q.kind == "captura" else "Recogida: %s", q.from.at), 25, Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, w)
		_job_bar(x, o.y + 80, w, j.hold, Kit.ACC)
		return
	if j.phase == JobKeeper.HUNT:
		var r := j.man
		_t(Vector2(x + 20, o.y + 64), Loc.f("%d m", roundi(r.dist)), 36, Color.WHITE if r.far < 3.0 else Kit.BAD, _fk)
		_t(Vector2(x, o.y + 60), "Enciérralo" if r.box > 0.0 else "Golpéalo o enciérralo", 22, Color.WHITE, _fb, HORIZONTAL_ALIGNMENT_RIGHT, w - 20)
		_job_bar(x, o.y + 76, w, 1.0 - r.box if r.box > 0.0 else r.hp, Kit.BAD)
		_t(Vector2(x, o.y + 99), "Aguante del fugitivo", 16, SUB, _fm, HORIZONTAL_ALIGNMENT_CENTER, w)
		return
	var left := j.limit - j.t
	var c := Color.WHITE if left > 15.0 else (Color(1.0, 0.72, 0.2) if left > 0.0 else Kit.BAD)
	_t(Vector2(x + 20, o.y + 65), ("" if left >= 0.0 else "+") + LapTimer.fmt(absf(left)).get_slice(".", 0), 38, c, _fk)
	var to: String = q.to[j.k].at
	_t(Vector2(x + 130, o.y + 60), to if q.to.size() == 1 else Loc.f("%d/%d  %s", [j.k + 1, q.to.size(), to]), 22 if to.length() < 24 else 19, Color.WHITE, _fb, HORIZONTAL_ALIGNMENT_RIGHT, w - 150)
	if j.hold > 0.0:
		_job_bar(x, o.y + 76, w, j.hold, Kit.ACC)
		_t(Vector2(x, o.y + 99), "Entregando…", 16, SUB, _fm, HORIZONTAL_ALIGNMENT_CENTER, w)
		return
	_job_bar(x, o.y + 76, w, j.care / 100.0, Kit.OK if j.care > 65.0 else (Color(1.0, 0.72, 0.2) if j.care > 30.0 else Kit.BAD))
	_t(Vector2(x, o.y + 99), Loc.t({"carga": "Carga", "viaje": "Viajero", "traslado": "Estado del coche"}[q.kind]) + Loc.f(" · %d %%", roundi(j.care)), 16, SUB, _fm, HORIZONTAL_ALIGNMENT_CENTER, w)


func _job_bar(x: float, y: float, w: float, f: float, c: Color) -> void:
	draw_rect(Rect2(x + 20, y, w - 40, 7), Color(1, 1, 1, 0.16))
	draw_rect(Rect2(x + 20, y, (w - 40) * clampf(f, 0.0, 1.0), 7), c)


## Persecución: nivel, lo que falta para que te cojan y lo que falta para que te pierdan
func _draw_police(o: Vector2) -> void:
	var p := roam.police
	var hide := p.phase == Police.SEARCH
	var stop := p.phase == Police.STOP
	var blink := Time.get_ticks_msec() / 260 % 2 == 0
	var c := Color(0.35, 0.60, 1.0) if hide or stop else (Color(1.0, 0.22, 0.20) if blink else Color(0.30, 0.55, 1.0))
	_plate(Rect2(o + Vector2(-190, 0), Vector2(380, 92)), 0.66)
	draw_rect(Rect2(o + Vector2(-190, 0), Vector2(380, 4)), c)
	_t(o + Vector2(-190, 36), "ESCÓNDETE" if hide else ("PARA A LA DERECHA" if stop else Loc.up(Police.TITLES[p.level()])), 26, Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, 380)
	for i in 5:
		var r := Rect2(o + Vector2(-85 + i * 35, 46), Vector2(30, 9))
		draw_rect(r, Color(1, 1, 1, 0.18))
		if i < p.level(): draw_rect(r, c)
		if i == p.level() and not hide and not stop: draw_rect(Rect2(r.position, Vector2(30 * (p.heat - floorf(p.heat)), 9)), Color(c, 0.45))
	var bar := Rect2(o + Vector2(-160, 68), Vector2(320, 8))
	if hide:
		draw_rect(bar, Color(1, 1, 1, 0.16))
		draw_rect(Rect2(bar.position, Vector2(320 * clampf(p.lost / p.need(), 0.0, 1.0), 8)), Kit.OK)
	elif p.hold > 0.0:
		draw_rect(bar, Color(1, 1, 1, 0.16))
		draw_rect(Rect2(bar.position, Vector2(320 * p.hold, 8)), Kit.BAD)
	else: _t(o + Vector2(-190, 84), p.why if stop else LapTimer.fmt(p.time).get_slice(".", 0), 20, SUB, _fm, HORIZONTAL_ALIGNMENT_CENTER, 380)


func _draw_turn(o: Vector2) -> void:
	if roam.turn.is_empty(): return
	var d := float(roam.turn.dist)
	_plate(Rect2(o + Vector2(-105, -40), Vector2(210, 66)), 0.62)
	var p := o + Vector2(-66, -7)
	var s := int(roam.turn.side)
	var col := Color(0.55, 0.82, 1.0)
	if s == 0:
		draw_arc(p, 14.0, 0.6, TAU, 24, col, 5.0, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(20, -4), p + Vector2(4, 0), p + Vector2(15, 13)]), col)
	else:
		draw_polyline(PackedVector2Array([p + Vector2(-9 * s, 20), p + Vector2(-9 * s, -4), p + Vector2(8 * s, -4)]), col, 6.0, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(22 * s, -4), p + Vector2(6 * s, -16), p + Vector2(6 * s, 8)]), col)
	_t(o + Vector2(-34, 6), Loc.f("%d m", (maxi(1, roundi(d / 10.0)) * 10)), 32, Color.WHITE, _fk)


## El reto que tienes entre manos: contra quién, cómo vas y lo que falta
func _draw_card(o: Vector2) -> void:
	var a: Dictionary = roam.street.card()
	if a.is_empty(): return
	var big: bool = String(a.text).length() < 2
	var w := 560.0
	_plate(Rect2(o.x - w * 0.5, o.y, w, 104), 0.62)
	_t(Vector2(o.x - w * 0.5, o.y + 28), a.title, 20 if String(a.title).length() < 48 else 17, SUB, _fb, HORIZONTAL_ALIGNMENT_CENTER, w)
	_t(Vector2(o.x - w * 0.5, o.y + (72 if big else 66)), a.text, 46 if big else 32 if String(a.text).length() < 26 else 25, Color(1.0, 0.62, 0.45) if a.get("bad", false) else Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, w)
	var r := Rect2(o.x - w * 0.5 + 20, o.y + 84, w - 40, 6)
	draw_rect(r, Color(1, 1, 1, 0.16))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(float(a.get("frac", 0.0)), 0.0, 1.0), 6)), Kit.ACC)
	if a.has("breath"):
		var b := Rect2(o.x - 130, o.y + 118, 260, 12)
		_plate(b.grow(7.0), 0.5)
		_t(Vector2(b.position.x - 84, b.position.y + 13), "Aliento", 18, SUB, _fm)
		draw_rect(b, Color(1, 1, 1, 0.16))
		draw_rect(Rect2(b.position, Vector2(b.size.x * float(a.breath), 12)), Color(0.35, 0.85, 1.0) if float(a.breath) > 0.3 else Color(1.0, 0.45, 0.3))


## Tráfico al límite: multiplicador con lo que le queda a la cadena, lo que falta y el último adelantamiento
func _draw_limit(o: Vector2, l: LimitRun, w: float) -> void:
	var hot := clampf((l.mult - 1.0) / (LimitRun.TOP - 1.0), 0.0, 1.0)
	var col := Color.WHITE.lerp(Color(1.0, 0.45, 0.10), hot)
	var r := Rect2(o.x + w * 0.5 + 8, o.y, 128, 104)
	_plate(r, 0.62)
	_t(Vector2(r.position.x, o.y + 62), (Loc.f("×%.1f", l.mult)).replace(".", ","), 44, col, _fk, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var b := Rect2(r.position.x + 16, o.y + 78, r.size.x - 32, 6)
	draw_rect(b, Color(1, 1, 1, 0.16))
	if l.mult > 1.0: draw_rect(Rect2(b.position, Vector2(b.size.x * clampf(l.chain / LimitRun.CHAIN, 0.0, 1.0), 6)), col)
	r = Rect2(o.x - w * 0.5 - 136, o.y, 128, 104)
	_plate(r, 0.62)
	_t(Vector2(r.position.x, o.y + 56), Loc.f("%d m", maxi(0, roundi((l.length - l.done) / 10.0) * 10)), 30, Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_t(Vector2(r.position.x, o.y + 84), "a la meta", 17, SUB, _fm, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if l.pop_t < 1.3:
		var c := Color(1.0, 0.45, 0.35) if l.pop.begins_with("Golpe") else col
		c.a = clampf((1.3 - l.pop_t) / 0.4, 0.0, 1.0)
		_t(Vector2(o.x - 300, o.y + 148 - 10.0 * minf(l.pop_t * 4.0, 1.0)), l.pop, 30, c, _fk, HORIZONTAL_ALIGNMENT_CENTER, 600)


func _draw_goal(o: Vector2) -> void:
	var a: Dictionary = roam.goals.active
	if a.is_empty():
		_draw_card(o)
		return
	var w := 460.0
	if a.has("run"): _draw_limit(o, a.run, w)
	_plate(Rect2(o.x - w * 0.5, o.y, w, 104), 0.62)
	_t(Vector2(o.x - w * 0.5, o.y + 28), Loc.f("%s · %s", [Loc.up(String(Goals.KIND[a.kind])), a.name]), 19, SUB, _fb, HORIZONTAL_ALIGNMENT_CENTER, w)
	_t(Vector2(o.x - w * 0.5, o.y + 64), a.text, 34 if String(a.text).length() < 20 else 25, Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, w)
	var r := Rect2(o.x - w * 0.5 + 20, o.y + 76, w - 40, 6)
	draw_rect(r, Color(1, 1, 1, 0.16))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(float(a.get("frac", 0.0)), 0.0, 1.0), 6)), Kit.ACC)
	if a.has("goal"):
		var m := Goals.medal_for(a.kind, float(a.value), a.goal)
		var t: String = Loc.f("Oro %s", Goals.show_value(a.kind, float(a.goal[2])))
		if a.kind == "route": t = Loc.f("%s para el oro (%s)", [LapTimer.fmt_delta(float(a.pace)), LapTimer.fmt(float(a.goal[2]))])
		elif m < 3: t = Loc.f("%s: %s", [Goals.MEDAL[m + 1], Goals.show_value(a.kind, float(a.goal[m]))])
		_t(Vector2(o.x - w * 0.5, o.y + 100), t, 17, SUB, _fm, HORIZONTAL_ALIGNMENT_CENTER, w)
