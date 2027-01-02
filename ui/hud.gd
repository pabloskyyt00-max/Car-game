class_name Hud
extends Control
## Información en carrera, dibujada directamente para que cueste poco en móvil.
const SUB := Color(0.80, 0.84, 0.88)      ## texto secundario: legible sobre cielo claro
var game: Game
var _msg := ""
var _msg_kind := ""
var _msg_t := 0.0
var _lights := -1
var _lights_t := 0.0
var _map := PackedVector2Array()
var _map_rect := Rect2()
var _road: Control
var _road_r := Rect2()
var _fb: Font
var _fm: Font
var _fk: Font
var _sector_flash := 0.0
var _sector_txt := ""
var _tick_n := 99
var _sector_col := Color.WHITE
var _acc := 0.0
var _delta := 0.0
var _delta_ok := false


func setup(g: Game) -> void:
	game = g
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_fb = Kit.font("Bold")
	_fm = Kit.font("Medium")
	_fk = Kit.font("Black")
	var d := g.track.data
	var lo := Vector2(INF, INF)
	var hi := -lo
	for i in range(0, d.x.size(), 12):
		var p := Vector2(d.x[i], d.z[i])
		_map.append(p)
		lo = lo.min(p)
		hi = hi.max(p)
	if not d is StreetData or (d as StreetData).loop: _map.append(_map[0])
	_map_rect = Rect2(lo, hi - lo)
	g.session.message.connect(func(t: String, k: String) -> void: if g.skill == null: show_message(t, k))      # en una prueba solo hablan sus propias reglas
	g.session.lights.connect(func(n: int) -> void:
		_lights = n
		_lights_t = 1.6)
	var lt: LapTimer = g.session.timers[g.player]
	lt.sector_completed.connect(_on_sector)


func show_message(t: String, kind: String) -> void:
	_msg = t
	_msg_kind = kind
	_msg_t = 3.6


func _on_sector(i: int, t: float) -> void:
	var rec: Array = game.session.record.get("sectors", [])
	if rec.size() <= i:
		_sector_txt = Loc.f("S%d  %.3f", [i + 1, t])
		_sector_col = Color.WHITE
	else:
		var d := t - float(rec[i])
		_sector_txt = Loc.f("S%d  %s", [i + 1, LapTimer.fmt_delta(d)])
		_sector_col = Kit.OK if d < 0.0 else Color(1.0, 0.80, 0.25)
	_sector_flash = 4.0


func _process(dt: float) -> void:
	_msg_t = maxf(0.0, _msg_t - dt)
	_sector_flash = maxf(0.0, _sector_flash - dt)
	if _lights == 0: _lights_t = maxf(0.0, _lights_t - dt)
	_acc += dt
	if _acc > (0.05 if Settings.lite else 0.033 if Settings.is_mobile() else 0.0):
		_acc = 0.0
		_update_delta()
		queue_redraw()


## Diferencia con la vuelta récord en el mismo punto de la pista, a partir de la grabación del fantasma.
func _update_delta() -> void:
	_delta_ok = false
	var ses := game.session
	var lt: LapTimer = ses.timers[game.player]
	var g: Array = ses.ghost_ref
	if lt.lap < 1 or g.size() < 70 or game.player.speed < 3.0: return
	var p := game.player.global_position
	var n := g.size() / 7
	var c := clampi(int(lt.time * 10.0), 0, n - 1)
	var best := INF
	var bi := -1
	for i in range(maxi(0, c - 90), mini(n, c + 90)):
		var dd := Vector2(g[i * 7] - p.x, g[i * 7 + 2] - p.z).length_squared()
		if dd < best:
			best = dd
			bi = i
	if bi < 1 or bi >= n - 1 or best > 1600.0: return
	var a := Vector2(g[bi * 7 - 7], g[bi * 7 - 5])
	var b := Vector2(g[bi * 7 + 7], g[bi * 7 + 9])
	var ab := b - a
	var f := (Vector2(p.x, p.z) - a).dot(ab) / maxf(ab.length_squared(), 0.01)
	_delta = lt.time - (bi - 1 + f * 2.0) * 0.1
	_delta_ok = true


func _t(p: Vector2, s: String, size: int, c: Color, f: Font, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	s = Loc.t(Loc.show(s))
	size = Loc.fit(f, s, size, w)
	draw_string_outline(f, p, s, al, w, size, maxi(4, size / 7), Color(0, 0, 0, 0.42 * c.a))
	draw_string(f, p, s, al, w, size, c)


func _plate(r: Rect2, a := 0.56) -> void:
	draw_style_box(Kit.dbox(Color(0.02, 0.025, 0.033, a), 8), r)


func _draw() -> void:
	if game == null or game.player == null: return
	var ses := game.session
	var c := game.player
	var W := size.x
	var H := size.y
	var touch := game.touch != null and game.touch.visible
	var safe := game.safe_margin()
	var L := 36.0 + safe
	var R := W - 36.0 - safe
	var lt: LapTimer = ses.timers[c]
	var race := ses.mode == RaceSession.Mode.RACE

	# --- Tiempos y posición ---
	var y := 40.0
	if race:
		_t(Vector2(L, y + 74), str(ses.position_of(c)), 96, Color.WHITE, _fk)
		var w := _fk.get_string_size(str(ses.position_of(c)), 0, -1, 96).x
		_t(Vector2(L + w + 10, y + 74), "/ %d" % (ses.cars.size() - ses.gone.size() if not ses.gone.has(c) else ses.cars.size()), 38, SUB, _fb)
		_t(Vector2(L + w + 100, y + 42), "VUELTA", 20, SUB, _fb)
		_t(Vector2(L + w + 100, y + 76), str(maxi(1, lt.lap)) if ses.rule == Cups.CLOCK else Loc.f("%d / %d", [clampi(lt.lap, 1, ses.laps), ses.laps]), 34, Color.WHITE, _fb)
		_draw_standings(Vector2(L, y + 108))
	elif game.skill: _draw_skill(W, H, L, y)
	elif ses is RallySession: _draw_rally(W, H, L, R, y, touch)
	else:
		_t(Vector2(L, y + 14), Loc.f("VUELTA %d", maxi(lt.lap, 0)) if lt.lap > 0 else "VUELTA DE SALIDA", 20, SUB, _fb)
		_t(Vector2(L, y + 66), LapTimer.fmt(lt.time) if lt.lap > 0 else "0:00.000", 54, Color.WHITE if lt.valid else Kit.BAD, _fk)
		_t(Vector2(L, y + 104), Loc.f("Última  %s", LapTimer.fmt(lt.last)), 24, Kit.TXT, _fm)
		_t(Vector2(L, y + 136), Loc.f("%s  %s", ["Récord" if ses.official else "Mejor", LapTimer.fmt(float(ses.record.get("time", 0.0)))]), 24, Kit.BEST, _fm)
		if ses.chased.size(): _t(Vector2(L, y + 168), Loc.f("%s  %s", [ses.chased.name, LapTimer.fmt(int(ses.chased.ms) / 1000.0)]), 24, Kit.ACC, _fm)
		if ses.mode == RaceSession.Mode.PRACTICE: _draw_board(Vector2(L, y + 160), ses.board())
	if race and ses.rule == Cups.CLOCK: _draw_bank(W, y)
	elif race: _t(Vector2(W * 0.5 - 200, y + 10), LapTimer.fmt(lt.time) if lt.lap > 0 else LapTimer.fmt(ses.clock), 40, Color.WHITE if lt.valid else Color(1, 0.8, 0.3), _fb, HORIZONTAL_ALIGNMENT_CENTER, 400)
	if _delta_ok and lt.lap > 0 and not ses is RallySession and not race and game.skill == null:
		var dc := Kit.OK if _delta < 0.0 else Kit.BAD
		_plate(Rect2(W * 0.5 - 95, y - 14, 190, 50), 0.55)
		_t(Vector2(W * 0.5 - 95, y + 23), LapTimer.fmt_delta(_delta), 34, dc, _fb, HORIZONTAL_ALIGNMENT_CENTER, 190)
	if race and (ses.rule != Cups.NORMAL or ses.min_stops > 0): _draw_rule(W, H, L, y + 306)
	if _sector_flash > 0.0 and game.skill == null:
		_t(Vector2(W * 0.5 - 200, y + 76), _sector_txt, 30, Color(_sector_col, minf(1.0, _sector_flash)), _fb, HORIZONTAL_ALIGNMENT_CENTER, 400)

	# --- Cuadro: velocidad, marcha y revoluciones ---
	var inside := game.rig.is_inside()
	var cx := W * 0.5 if touch else R - 170.0
	var cy := H - (124.0 if touch else 150.0)
	if not inside or touch: _draw_cluster(Vector2(cx, cy), c)
	_draw_map(Rect2(R - 250, 34, 250, 210), c) if not touch else _draw_map(Rect2(R - 210, 104, 210, 170), c)
	_draw_car_state(Vector2(L, H - 190.0) if not touch else Vector2(W * 0.5 + 176, H - 178), c, touch)

	# --- Avisos ---
	if _msg_t > 0.0:
		var a := clampf(_msg_t * 2.0, 0.0, 1.0)
		var mc := {"go": Kit.OK, "warn": Color(1.0, 0.72, 0.2), "record": Kit.BEST}.get(_msg_kind, Color.WHITE) as Color
		var tw := _fk.get_string_size(Loc.t(_msg), 0, -1, 46).x + 70.0
		_plate(Rect2(W * 0.5 - tw * 0.5, H * 0.235, tw, 78), 0.58 * a)
		_t(Vector2(W * 0.5 - tw * 0.5, H * 0.235 + 55), _msg, 46, Color(mc, a), _fk, HORIZONTAL_ALIGNMENT_CENTER, tw)
	if lt.wrong_way > 1.2:
		_t(Vector2(0, H * 0.42), "SENTIDO CONTRARIO", 64, Kit.BAD, _fk, HORIZONTAL_ALIGNMENT_CENTER, W)
	var p: Dictionary = ses.pit[c]
	if p["in"] and not p.done:
		var txt := "Detente en la calle de boxes para cambiar neumáticos y reparar"
		if float(p.t) > 0.0:
			txt = Loc.f("TRABAJANDO…  %.1f s", maxf(0.0, ses.pit_time(c) - float(p.t)))
		_t(Vector2(0, H * 0.36), txt, 34, Color.WHITE, _fb, HORIZONTAL_ALIGNMENT_CENTER, W)
	if _lights >= 0 and _lights_t > 0.0 and not ses is RallySession: _draw_lights(W)
	if float(ses.penalties[c]) > 0.0 and not ses is RallySession:
		_t(Vector2(W * 0.5 - 200, y + 112), Loc.f("Sanción +%d s", int(ses.penalties[c])), 26, Color(1.0, 0.72, 0.2), _fb, HORIZONTAL_ALIGNMENT_CENTER, 400)


## Tramo de rally: reloj, parciales, cuenta atrás y las notas del copiloto
func _draw_rally(W: float, H: float, L: float, R: float, y: float, touch: bool) -> void:
	var ses := game.session as RallySession
	var c := game.player
	var sd := ses.sd
	var lt: StageTimer = ses.timers[c]
	var pen := float(ses.penalties[c])
	_t(Vector2(L, y + 14), Loc.up(String(sd.name)), 20, SUB, _fb)
	_t(Vector2(L, y + 66), LapTimer.fmt(lt.time) if lt.lap > 0 else "0:00.000", 54, Color.WHITE, _fk)
	var yy := y + 100.0
	if pen > 0.0:
		_t(Vector2(L, yy), Loc.f("Sanción  +%d s", int(pen)), 24, Color(1.0, 0.72, 0.2), _fb)
		yy += 32.0
	for i in lt.splits.size():
		var ref := float(ses.best_splits[i]) if ses.best_splits.size() > i else 0.0
		var d := float(lt.splits[i]) + pen - ref
		_t(Vector2(L, yy), Loc.f("Parcial %d  %s", [i + 1, LapTimer.fmt_delta(d) if ref > 0.0 else LapTimer.fmt(lt.splits[i])]), 24, Kit.TXT if ref <= 0.0 else Kit.OK if d < 0.0 else Color(1.0, 0.80, 0.25), _fb)
		yy += 32.0
	if _delta_ok and lt.lap > 0 and not lt.done:
		_t(Vector2(L, yy), Loc.f("%s  %s", ["Tu récord" if ses.chased.is_empty() else String(ses.chased.name), LapTimer.fmt_delta(_delta)]), 24, Kit.OK if _delta < 0.0 else Kit.BAD, _fb)
	elif float(ses.record.get("time", 0.0)) > 0.0: _t(Vector2(L, yy), Loc.f("Tu récord  %s", LapTimer.fmt(float(ses.record.time))), 24, Kit.BEST, _fm)
	if ses is NetRally:
		_draw_board(Vector2(L, yy + 16.0), (ses as NetRally).board())
		var wait := (ses as NetRally).waiting()
		if ses.state == RaceSession.State.GRID and wait > 0.0: _t(Vector2(0, H * 0.52), Loc.f("Sales en %d s", ceili(wait)), 40, Color.WHITE, _fb, HORIZONTAL_ALIGNMENT_CENTER, W)
	# kilómetros que faltan, bajo el mapa
	var left := maxf(0.0, sd.finish - maxf(c.track_s, sd.start_s))
	var mx := R - (210.0 if touch else 250.0)
	_t(Vector2(mx, (104.0 + 170.0 if touch else 34.0 + 210.0) + 30.0), Loc.f("%.1f km", (left / 1000.0)), 24, SUB, _fb, HORIZONTAL_ALIGNMENT_CENTER, R - mx)
	if ses.state == RaceSession.State.LIGHTS or (_lights == 0 and _lights_t > 0.7):
		if _lights > 0: _t(Vector2(0, H * 0.46), str(_lights), 190, Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, W)
		elif _lights == 0: _t(Vector2(0, H * 0.46), "¡YA!", 150, Kit.OK, _fk, HORIZONTAL_ALIGNMENT_CENTER, W)
	elif ses.state == RaceSession.State.GRID: _t(Vector2(0, H * 0.44), "Preparado", 64, Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, W)
	if Settings.data.notes_hud and not lt.done: _draw_notes(W, y)


## La nota que toca, grande y con los metros que faltan; detrás, las tres siguientes
func _draw_notes(W: float, y: float) -> void:
	var ses := game.session as RallySession
	var ns: Array = ses.sd.notes
	var s := game.player.track_s
	var i := 0
	while i < ns.size() and float(ns[i][1]) < s + 2.0: i += 1
	if i >= ns.size(): return
	var show_ := mini(4, ns.size() - i)
	var w0 := 132.0
	var w1 := 84.0
	var x := W * 0.5 - (w0 + (show_ - 1) * (w1 + 8.0)) * 0.5
	if game.touch != null and game.touch.visible: x = maxf(x, W * 0.395 + 60.0)      # a la derecha de los botones de arriba
	for k in show_:
		var n: Array = ns[i + k]
		var big := k == 0
		var r := Rect2(x, y - 24.0, w0 if big else w1, 118.0 if big else 88.0)
		_plate(r, 0.66 if big else 0.46)
		note_icon(self, Rect2(r.position + Vector2(8, 6), Vector2(r.size.x - 16, 74 if big else 52)), n, _fk)
		var d := maxf(0.0, float(n[0]) - s)
		var det := PaceNotes.detail(n)
		if big:
			_t(r.position + Vector2(0, 106), Loc.f("%d m", (int(d / 10.0) * 10)) if d > 12.0 else "¡ya!", 22, Color.WHITE, _fb, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			if det != "":
				var tw := _fb.get_string_size(Loc.t(det), 0, -1, 22).x + 24.0
				_plate(Rect2(r.position + Vector2(0, 124), Vector2(tw, 32)), 0.7)
				_t(r.position + Vector2(12, 148), det, 22, Color(1.0, 0.80, 0.25) if "cuidado" in n[5] else Color.WHITE, _fb)
		elif det != "": _t(r.position + Vector2(0, 80), det.get_slice(",", 0), 16, SUB, _fb, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		x += r.size.x + 8.0


## Flecha que se dobla más cuanto más cerrada es la curva, con su número
static func note_icon(ci: CanvasItem, r: Rect2, n: Array, f: Font) -> void:
	var col := PaceNotes.color(n)
	var h := r.size.y
	var c := r.get_center()
	if n[2] == "c":
		var sd := float(n[3])
		var g := int(n[4])
		h *= 0.84
		var ang := deg_to_rad([178.0, 128.0, 98.0, 72.0, 50.0, 31.0, 15.0][g])
		var pts := PackedVector2Array()
		var stem := h * (0.30 if g > 0 else 0.42)
		var L := h * (0.72 if g > 0 else 0.62)
		var p := Vector2(-sd * h * 0.20, h * 0.46)
		pts.append(p)
		p.y -= stem
		pts.append(p)
		for k in 10:
			var a := ang * (k + 0.5) / 10.0
			p += Vector2(sd * sin(a), -cos(a)) * L / 10.0
			pts.append(p)
		if g == 0:
			p += Vector2(0, 1) * h * 0.18
			pts.append(p)
		var o := c + Vector2(-h * 0.18, 0) if sd > 0.0 else c + Vector2(h * 0.18, 0)
		var q := PackedVector2Array()
		for v in pts: q.append(o + v)
		ci.draw_polyline(q, col, h * 0.13, true)
		var dir := Vector2(sd * sin(ang), -cos(ang))
		var e := q[-1] + dir * h * 0.20
		var nrm := Vector2(-dir.y, dir.x) * h * 0.17
		ci.draw_colored_polygon(PackedVector2Array([e, q[-1] + nrm, q[-1] - nrm]), col)
		if g > 0: ci.draw_string(f, Vector2(c.x + sd * h * 0.42 - h * 0.25, c.y + h * 0.42), str(g), HORIZONTAL_ALIGNMENT_CENTER, h * 0.5, int(h * 0.52), Color.WHITE)
		return
	match n[2]:
		"salto", "rasante":
			var q := PackedVector2Array()
			for k in 13:
				var t := k / 12.0
				q.append(Vector2(c.x + (t - 0.5) * h * 1.1, c.y + h * 0.30 - sin(t * PI) * h * 0.30))
			ci.draw_polyline(q, col, h * 0.11, true)
			if n[2] == "salto":
				var up := c + Vector2(0, -h * 0.18)
				ci.draw_colored_polygon(PackedVector2Array([up + Vector2(0, -h * 0.26), up + Vector2(h * 0.17, 0), up + Vector2(-h * 0.17, 0)]), col)
		"meta":
			for a in 4: for b in 3: ci.draw_rect(Rect2(c + Vector2((a - 2) * h * 0.24, (b - 1.5) * h * 0.24), Vector2.ONE * h * 0.24), Color.WHITE if (a + b) % 2 == 0 else Color(0.05, 0.05, 0.05))
		_:
			ci.draw_string(f, Vector2(c.x - r.size.x * 0.5, c.y + h * 0.05), Loc.t("PISO"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(h * 0.26), Color.WHITE)
			ci.draw_string(f, Vector2(c.x - r.size.x * 0.5, c.y + h * 0.36), Loc.t("TIERRA" if n[2] == "a_tierra" else "ASFALTO"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(h * 0.26), Color(0.85, 0.62, 0.36) if n[2] == "a_tierra" else Color(0.70, 0.75, 0.82))


## Prueba de habilidad: la marca en grande, lo que falta y la siguiente medalla
func _draw_skill(W: float, H: float, L: float, y: float) -> void:
	if game.skill is Lesson: return _draw_lesson(game.skill as Lesson, W, H, L, y)
	var sk := game.skill
	var d := sk.def
	_t(Vector2(L, y + 14), Loc.up(String(d.name)), 20, SUB, _fb)
	var yy := y + 52.0
	for i in [2, 1, 0]:
		var alive: bool = sk.value <= float(d.goal[i]) if not Skill.more(d) else sk.value >= float(d.goal[i])
		_t(Vector2(L, yy), Loc.f("%s  %s", [Career.MEDALS[i][0], Skill.label(d, d.goal[i])]), 24, CupPages._medal_col(i + 1) if alive else Color(1, 1, 1, 0.35), _fb)
		yy += 32.0
	if Skill.best(d.id) > 0.0: _t(Vector2(L, yy + 4), Loc.f("Tu marca  %s", Skill.label(d, Skill.best(d.id))), 22, Kit.BEST, _fm)
	if sk is DriftRun and sk.state == Skill.RUN: _draw_drift(sk, W, y)
	var big := sk.state != Skill.RUN
	var fs := 110 if sk.state == Skill.READY else 56
	_t(Vector2(0, (H * 0.40 if big else y + 24.0)), sk.text, fs, Kit.BAD if sk.state == Skill.DONE and sk.text == "NO VALE" else Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, W)
	if sk.hint != "":
		var tw := minf(W * 0.8, _fb.get_string_size(Loc.t(sk.hint), 0, -1, 28).x + 50.0)
		var hy := H * 0.40 + 30.0 if big else y + 44.0
		_plate(Rect2(W * 0.5 - tw * 0.5, hy, tw, 46), 0.6)
		_t(Vector2(W * 0.5 - tw * 0.5, hy + 33), sk.hint, 28 if tw < W * 0.79 else 22, Color.WHITE, _fb, HORIZONTAL_ALIGNMENT_CENTER, tw)


## Autoescuela: a la izquierda lo que se mide; en el centro lo que toca hacer y, debajo, lo que está diciendo la instructora
func _draw_lesson(le: Lesson, W: float, H: float, L: float, y: float) -> void:
	_t(Vector2(L, y + 14), "DEMOSTRACIÓN" if le.demo else "AUTOESCUELA", 20, Kit.ACC if le.demo else SUB, _fb)
	_t(Vector2(L, y + 50), String(le.def.name), 32, Color.WHITE, _fb)
	var yy := y + 92.0
	if not le.board.is_empty(): _plate(Rect2(L - 12, y + 66, 232, 62.0 * le.board.size() + 8.0), 0.5)
	for q: Array in le.board:
		_t(Vector2(L, yy), String(q[0]), 21, SUB, _fm)
		_t(Vector2(L, yy + 28), String(q[1]), 28, [Kit.BAD, Kit.TXT, Kit.OK][int(q[2]) + 1], _fb)
		yy += 62.0
	var big := le.state != Skill.RUN
	if le.text != "": _t(Vector2(0, H * 0.40), le.text, 110 if le.state == Skill.READY else 58, Kit.BAD if le.text in ["NO VALE", "SUSPENSO"] else Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, W)
	var touch := game.touch != null and game.touch.visible
	if le.hint != "" and (not big or le.said_t <= 0.0 or le.demo or le.state == Skill.DONE):
		var tw := minf(W * 0.6, _fb.get_string_size(Loc.t(le.hint), 0, -1, 28).x + 50.0)
		var hy := H * 0.40 + 30.0 if big else y - 14.0 + (84.0 if touch else 0.0)      # con dedos, por debajo de los botones de arriba
		_plate(Rect2(W * 0.5 - tw * 0.5, hy, tw, 46), 0.6)
		if le.button != "" and PlayerInput.last_device == "mando":
			var gc := PadGlyph.code_of(PlayerInput.pad_of(le.button))
			PadGlyph.paint(self, Vector2(W * 0.5 - tw * 0.5 - PadGlyph.width(gc, 44.0) * 0.5 - 8.0, hy + 23.0), 44.0, gc, PlayerInput.family())
		_t(Vector2(W * 0.5 - tw * 0.5, hy + 33), le.hint, 28 if tw < W * 0.59 else 21, Color.WHITE, _fb, HORIZONTAL_ALIGNMENT_CENTER, tw)
	if le.said_t > 0.0 and le.said != "":
		var a := minf(1.0, le.said_t * 3.0)
		var w := minf(760.0, W * 0.50)
		var fs := 26
		var h := _fm.get_multiline_string_size(le.said, HORIZONTAL_ALIGNMENT_LEFT, w - 48.0, fs).y
		var one := _fm.get_string_size(Loc.t(le.said), 0, -1, fs).x
		if one < w - 60.0: w = maxf(one + 52.0, 210.0)
		var o := Vector2(W * 0.5 - w * 0.5, y + (128.0 if touch and not big else 44.0 if not touch else 74.0))
		draw_style_box(Kit.dbox(Color(0.02, 0.025, 0.033, 0.74 * a), 8, Color(Kit.ACC, 0.55 * a)), Rect2(o, Vector2(w, h + 44.0)))
		draw_string(_fb, o + Vector2(24, 27), Loc.t("INSTRUCTORA"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(Kit.ACC, a))
		draw_multiline_string(_fm, o + Vector2(24, 55), Loc.t(le.said), HORIZONTAL_ALIGNMENT_LEFT, w - 48.0, fs, -1, Color(1, 1, 1, a))


## Derrape: la cadena abierta con su multiplicador y lo que le queda antes de cerrarse, el ángulo en un cuadrante y el último aviso
func _draw_drift(dr: DriftRun, W: float, y: float) -> void:
	var s := dr.score
	var c := Vector2(W * 0.5, y + 196.0)
	var r := 84.0
	draw_arc(c, r, PI * 1.08, PI * 1.92, 40, Color(0, 0, 0, 0.55), 16.0, true)
	for q in [[-1.0, 0.0], [0.0, 1.0]]: draw_arc(c, r, PI * 1.5 + q[0] * 1.15, PI * 1.5 + q[1] * 1.15, 24, Color(1, 1, 1, 0.16), 8.0, true)
	var a := absf(s.angle)
	var col := Color(1, 1, 1, 0.5) if a < DriftScore.MIN else (Kit.OK if a < 0.80 else (Kit.ACC if a < 1.25 else Kit.BAD))
	var at := PI * 1.5 - clampf(s.angle, -1.3, 1.3) * 0.88
	if a > 0.02: draw_arc(c, r, minf(PI * 1.5, at), maxf(PI * 1.5, at), 24, col, 10.0, true)
	draw_circle(c + Vector2.from_angle(at) * r, 9.0, col)
	_t(Vector2(c.x - 80.0, c.y - 22.0), Loc.f("%d°", roundi(rad_to_deg(a))), 40, col, _fk, HORIZONTAL_ALIGNMENT_CENTER, 160.0)
	if s.chain > 0.0:
		_t(Vector2(c.x - 200.0, c.y + 20.0), Loc.f("%s  ×%s", [DriftRun.points(s.chain), String.num(s.mult, 1).replace(".", ",")]), 32, Kit.ACC if s.mult > 1.0 else Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, 400.0)
		var w := 150.0 * (1.0 - s.idle / DriftScore.GRACE)
		draw_rect(Rect2(c.x - w * 0.5, c.y + 30.0, w, 5.0), Kit.ACC if s.idle > 0.0 else Color(1, 1, 1, 0.55))
	if dr.flash_t > 0.0: _t(Vector2(c.x - 300.0, c.y + 66.0), dr.flash, 27, Color(dr.flash_col, minf(1.0, dr.flash_t * 2.5)), _fb, HORIZONTAL_ALIGNMENT_CENTER, 600.0)


## Lo que hay que saber de la regla especial de esta carrera, bajo la clasificación
func _draw_rule(W: float, H: float, L: float, y: float) -> void:
	var ses := game.session
	var c := game.player
	var txt := ""
	var col := Kit.TXT
	if ses.rule == Cups.ELIM and not ses.gone.has(c):
		var last: bool = ses.position_of(c) == ses.cars.size() - ses.gone.size()
		txt = "¡VAS EL ÚLTIMO!" if last else "En meta cae el último"
		if last: col = Kit.BAD
	elif ses.rule == Cups.TEAM:
		var p := ses.book.points(ses.order)
		_plate(Rect2(L - 8, y, 330, 38), 0.6)
		for i in 2:
			draw_rect(Rect2(L + 4 + i * 164, y + 10, 10, 18), RaceRules.TEAM_COL[i])
			_t(Vector2(L + 22 + i * 164, y + 27), Loc.f("%s %d", [RaceRules.TEAMS[i], p[i]]), 23, Color.WHITE if p[i] >= p[1 - i] else SUB, _fb)
	elif ses.rule == Cups.LEAD:
		var b := ses.book.best_rival()
		var mine: float = ses.book.lead[c]
		var theirs: float = ses.book.lead[b] if b else 0.0
		txt = Loc.f("En cabeza  %s  ·  rival %s", [_mmss(mine), _mmss(theirs)])
		col = Kit.OK if mine >= theirs and mine > 0.0 else Kit.TXT
		if c.rule_power < 0.995: _plate(Rect2(L - 8, y + 42, 330, 38), 0.6)
		if c.rule_power < 0.995: _t(Vector2(L + 4, y + 69), Loc.f("Motor −%d %% por ir el primero", roundi((1.0 - c.rule_power) * 100.0)), 23, Color(1.0, 0.75, 0.2), _fb)
	elif ses.rule == Cups.CLOCK and not ses.gone.has(c):
		txt = Loc.f("Próximo sector  +%.1f s", ses.book.next_prize(c))
	elif ses.hold.has(c) and ses.state == RaceSession.State.RUNNING:
		_plate(Rect2(W * 0.5 - 190, H * 0.46 - 92, 380, 152))
		_t(Vector2(0, H * 0.46), "%.1f" % maxf(0.0, float(ses.hold[c]) - ses.clock), 110, Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, W)
		_t(Vector2(0, H * 0.46 + 44), "Los demás ya han salido", 28, Kit.TXT, _fb, HORIZONTAL_ALIGNMENT_CENTER, W)
	elif ses.min_stops > 0:
		var n: int = ses.pit[c].stops
		txt = Loc.f("Paradas %d de %d", [mini(n, ses.min_stops), ses.min_stops])
		col = Kit.OK if n >= ses.min_stops else Color(1.0, 0.75, 0.2)
	if txt != "":
		_plate(Rect2(L - 8, y, 330, 38), 0.6)
		_t(Vector2(L + 4, y + 27), txt, 23, col, _fb)


static func _mmss(t: float) -> String: return "%d:%02d" % [int(t) / 60, int(t) % 60]


## Contra el reloj: los segundos que quedan, en grande, y lo último que se ha ganado
func _draw_bank(W: float, y: float) -> void:
	var bk := game.session.book
	var left := maxf(0.0, float(bk.bank[game.player]))
	var low := left < 10.0
	var run: bool = game.session.state == RaceSession.State.RUNNING
	_plate(Rect2(W * 0.5 - 105, y - 24, 210, 76), 0.6)
	_t(Vector2(W * 0.5 - 105, y + 36), ("%.1f" % left).replace(".", ","), 62, Kit.BAD if low and (left > 5.0 or fmod(left, 0.5) > 0.2) else Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, 210)
	var ago := game.session.clock - bk.plus_at
	if ago < 2.5: _t(Vector2(W * 0.5 + 116, y + 36), Loc.f("+%.1f", bk.plus), 40, Color(Kit.OK, minf(1.0, 2.5 - ago)), _fk)
	var n := ceili(left)
	if run and n != _tick_n and n <= 5 and n > 0: game._beep("light_on")
	_tick_n = n


## Tabla corta: nombre y tiempo. El mío siempre sale, aunque no esté entre los primeros.
func _draw_board(o: Vector2, l: Array) -> void:
	var me := l.map(func(q: Array) -> bool: return q[2]).find(true)
	var rows := range(l.size()) if l.size() <= 6 else range(5) + [maxi(5, me)]
	for k in rows.size():
		var q: Array = l[rows[k]]
		var yy := o.y + k * 38.0
		_plate(Rect2(o.x - 8, yy, 330, 35), 0.72 if q[2] else 0.50)
		_t(Vector2(o.x, yy + 26), str(int(rows[k]) + 1), 22, Kit.ACC if q[2] else SUB, _fb, HORIZONTAL_ALIGNMENT_RIGHT, 26)
		_t(Vector2(o.x + 40, yy + 26), q[0], 22, Color.WHITE if q[2] else Kit.TXT, _fb if q[2] else _fm)
		_t(Vector2(o.x + 180, yy + 26), q[1], 22, Kit.BEST if rows[k] == 0 else SUB, _fm, HORIZONTAL_ALIGNMENT_RIGHT, 132)


func _draw_lights(W: float) -> void:
	var r := 34.0
	var x0 := W * 0.5 - 4.0 * r * 1.25
	_plate(Rect2(x0 - 60, 150, 8.0 * r * 1.25 + 120, 104), 0.8)
	for i in 5:
		var on := i < _lights
		var c := Color(1.0, 0.07, 0.04) if on else Color(0.13, 0.13, 0.14)
		if _lights == 0: c = Color(0.1, 0.9, 0.35)
		Kit.dot(self, Vector2(x0 + i * r * 2.5, 202), r, c)


func _draw_standings(o: Vector2) -> void:
	var ses := game.session
	var me := ses.position_of(game.player) - 1
	var n := ses.order.size()
	var a := clampi(me - 2, 0, maxi(0, n - 5))
	for k in range(a, mini(n, a + 5)):
		var c: Car = ses.order[k]
		var yy := o.y + (k - a) * 38.0
		var mine := k == me
		_plate(Rect2(o.x - 8, yy, 330, 35), 0.72 if mine else 0.50)
		_t(Vector2(o.x, yy + 26), str(k + 1), 22, Kit.ACC if mine else SUB, _fb, HORIZONTAL_ALIGNMENT_RIGHT, 26)
		if ses.rule == Cups.TEAM: draw_rect(Rect2(o.x - 8, yy, 6, 35), RaceRules.TEAM_COL[ses.book.team[c]])
		_t(Vector2(o.x + 40, yy + 26), c.driver_name, 22, Color.WHITE if mine else Kit.TXT, _fb if mine else _fm)
		if not mine:
			var gap := ses.gap_between(game.player, c)
			_t(Vector2(o.x + 200, yy + 26), "FUERA" if ses.gone.has(c) else "META" if ses.finish_order.has(c) else "%s%.1f" % ["−" if gap < 0.0 else "+", absf(gap)], 22, SUB, _fm, HORIZONTAL_ALIGNMENT_RIGHT, 112)


func _draw_cluster(o: Vector2, c: Car) -> void:
	var red := c.spec.redline
	var top := c.spec.limiter * 1.04
	var r := clampf(c.rpm() / top, 0.0, 1.0)
	var a0 := deg_to_rad(148.0)
	var a1 := deg_to_rad(392.0)
	var rad := 122.0
	Kit.dot(self, o, rad + 16, Color(0.02, 0.025, 0.033, 0.46))
	draw_arc(o, rad, a0, a1, 60, Color(1, 1, 1, 0.16), 9.0, true)
	draw_arc(o, rad, lerpf(a0, a1, red / top), a1, 12, Color(Kit.BAD, 0.75), 9.0, true)
	var hot := c.rpm() > red * 0.97
	draw_arc(o, rad, a0, lerpf(a0, a1, r), 60, Kit.BAD if hot else Kit.ACC, 9.0, true)
	for k in range(0, int(top / 1000.0) + 1):
		var a := lerpf(a0, a1, k * 1000.0 / top)
		var d := Vector2(cos(a), sin(a))
		draw_line(o + d * (rad - 17), o + d * (rad - 8), Color(1, 1, 1, 0.6), 2.0, true)
	var g := c.gear_label()
	_t(o + Vector2(-100, -22), g, 58, Kit.BAD if hot else Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, 200)
	var mph: bool = Settings.data.units == "mph"
	var v := absf(c.speed) * (2.23694 if mph else 3.6)
	_t(o + Vector2(-120, 48), str(roundi(v)), 72, Color.WHITE, _fk, HORIZONTAL_ALIGNMENT_CENTER, 240)
	_t(o + Vector2(-100, 78), "mph" if mph else "km/h", 21, SUB, _fb, HORIZONTAL_ALIGNMENT_CENTER, 200)
	var xs := -64.0
	var bike := c as Moto
	for it in [["ABS", c.abs_on, c.abs_active], ["TC", c.tc_level > 0.0, c.tc_active], ["ESC", c.esc_on, c._esc_l + c._esc_r > 0.0]] if bike == null else [["ABS", c.abs_on, c.abs_active], [Loc.f("%d°", roundi(rad_to_deg(absf(bike.lean)))), true, absf(bike.lean) > c.spec.lean_max * 0.9], ["TC", c.tc_level > 0.0, c.tc_active]]:
		if it[1]: _t(o + Vector2(xs - 30, 108), it[0], 18, Color(1.0, 0.75, 0.15) if it[2] else Color(1, 1, 1, 0.30), _fb, HORIZONTAL_ALIGNMENT_CENTER, 60)
		xs += 64.0
	# pedales
	draw_rect(Rect2(o + Vector2(-rad - 40, 70), Vector2(9, -120)), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(o + Vector2(-rad - 40, 70 - 120.0 * c.throttle_eff), Vector2(9, 120.0 * c.throttle_eff)), Kit.OK)
	draw_rect(Rect2(o + Vector2(-rad - 56, 70), Vector2(9, -120)), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(o + Vector2(-rad - 56, 70 - 120.0 * clampf(c.input.brake, 0, 1)), Vector2(9, 120.0 * clampf(c.input.brake, 0, 1))), Kit.BAD)
	if bike and not bike.spec.no_wheelie and bike.wheelie > 0.3:
		_plate(Rect2(o + Vector2(-122, -rad - 60.0), Vector2(244, 40)), 0.5)
		_t(o + Vector2(-122, -rad - 32.0), Loc.f("CABALLITO  %d m", roundi(bike.wheelie_m)), 22, Kit.ACC, _fb, HORIZONTAL_ALIGNMENT_CENTER, 244)
	_draw_press(o + Vector2(0, -rad - 22.0), c)


## Botella de nitro y lo cerca que está el motor de romperse. Solo sale si hay algo que contar.
func _draw_press(o: Vector2, c: Car) -> void:
	var kit := c.spec.nos_cv > 0.0 and c.nos_ok
	if not kit and c.strain < 0.03: return
	var h := 34.0 * (int(kit) + int(c.strain >= 0.03))
	_plate(Rect2(o + Vector2(-122, -h - 4.0), Vector2(244, h + 6.0)), 0.5)
	var y := -h + 20.0
	if kit:
		_t(o + Vector2(-110, y), "NITRO", 18, Color(0.55, 0.80, 1.0) if c.nos_on else Color(1, 1, 1, 0.8), _fb)
		draw_rect(Rect2(o + Vector2(-36, y - 11.0), Vector2(146, 10)), Color(1, 1, 1, 0.14))
		draw_rect(Rect2(o + Vector2(-36, y - 11.0), Vector2(146.0 * c.nos, 10)), Color(0.30, 0.62, 1.0) if c.nos_on else Color(0.35, 0.55, 0.85, 0.85))
		y += 34.0
	if c.strain >= 0.03:
		var col := Color(1.0, 0.75, 0.15).lerp(Kit.BAD, clampf(c.strain * 1.6 - 0.5, 0.0, 1.0))
		if c.strain > 0.6 and fmod(Time.get_ticks_msec() * 0.001, 0.24) < 0.12: col = Color.WHITE
		_t(o + Vector2(-110, y), "MOTOR", 18, col, _fb)
		draw_rect(Rect2(o + Vector2(-36, y - 11.0), Vector2(146, 10)), Color(1, 1, 1, 0.14))
		draw_rect(Rect2(o + Vector2(-36, y - 11.0), Vector2(146.0 * clampf(c.strain, 0.0, 1.0), 10)), col)


func _map_pt(r: Rect2, p: Vector2) -> Vector2:
	var k := minf(r.size.x / _map_rect.size.x, r.size.y / _map_rect.size.y)
	return r.get_center() + (p - _map_rect.get_center()) * k


func _draw_map(r: Rect2, me: Car) -> void:
	if _road == null:      # el trazado no cambia: se dibuja una vez y debajo de lo demás
		_road = Control.new()
		_road.show_behind_parent = true
		_road.mouse_filter = MOUSE_FILTER_IGNORE
		_road.draw.connect(func() -> void:
			var pts := PackedVector2Array()
			for p in _map: pts.append(_map_pt(_road_r, p))
			_road.draw_polyline(pts, Color(0, 0, 0, 0.55), 9.0, true)
			_road.draw_polyline(pts, Color(1, 1, 1, 0.85), 4.0, true))
		add_child.call_deferred(_road)
	if _road_r != r:
		_road_r = r
		_road.queue_redraw()
	var s := game.track.data.center(game.track.data.start_s)
	Kit.dot(self, _map_pt(r, Vector2(s.x, s.z)), 5.0, Kit.BAD)
	for c: Car in game.session.cars:
		if c != me and c.visible: Kit.dot(self, _map_pt(r, Vector2(c.global_position.x, c.global_position.z)), 6.0, RaceRules.TEAM_COL[game.session.book.team[c]] if game.session.rule == Cups.TEAM else Color(0.30, 0.72, 1.0))
	if game.ghost and game.ghost.visible: Kit.dot(self, _map_pt(r, Vector2(game.ghost.global_position.x, game.ghost.global_position.z)), 6.0, Kit.BEST)
	var q := _map_pt(r, Vector2(me.global_position.x, me.global_position.z))
	Kit.dot(self, q, 10.0, Color(0, 0, 0, 0.6))
	Kit.dot(self, q, 8.0, Kit.ACC)


static func _dmg(v: float) -> Color:
	return Color(0.75, 0.78, 0.82, 0.75).lerp(Color(1.0, 0.72, 0.15), clampf(v * 3.0, 0, 1)).lerp(Kit.BAD, clampf(v * 1.6 - 0.5, 0, 1))


## Silueta del coche con temperatura y desgaste de cada neumático y los daños por sistema.
## En pantallas táctiles va sin texto: solo la silueta, que cambia de color, para no invadir los pedales.
func _draw_car_state(o: Vector2, c: Car, compact := false) -> void:
	_plate(Rect2(o, Vector2(118 if compact else 286, 152)))
	var bike := c is Moto      # dos ruedas en línea en vez de cuatro en las esquinas
	for i in 4:
		if bike and i % 2 == 1: continue
		var w := c.wheels[i]
		var p := o + Vector2(48 if bike else 18 if i % 2 == 0 else 78, 14 if bike and i < 2 else 90 if bike else 18 if i < 2 else 86)
		var col := Color(0.25, 0.55, 1.0).lerp(Kit.OK, clampf((w.temp - 40.0) / 25.0, 0, 1)).lerp(Kit.BAD, clampf((w.temp - 100.0) / 30.0, 0, 1))
		draw_style_box(Kit.dbox(Color(1, 1, 1, 0.13), 4), Rect2(p, Vector2(22, 48)))
		var h := 48.0 * (1.0 - w.wear)
		draw_style_box(Kit.dbox(col, 4), Rect2(p + Vector2(0, 48.0 - h), Vector2(22, h)))
	if bike: draw_style_box(Kit.dbox(_dmg(float(c.damage.aero) if not compact else maxf(float(c.damage.engine), maxf(float(c.damage.gearbox), absf(float(c.damage.suspension))))), 5), Rect2(o + Vector2(53, 66), Vector2(12, 20)))
	elif compact: draw_style_box(Kit.dbox(_dmg(maxf(float(c.damage.engine), maxf(float(c.damage.gearbox), maxf(float(c.damage.aero), absf(float(c.damage.suspension)))))), 7), Rect2(o + Vector2(45, 12), Vector2(28, 128)))
	if compact: return
	if not bike: draw_style_box(Kit.dbox(_dmg(float(c.damage.aero)) * Color(1, 1, 1, 0.55), 7), Rect2(o + Vector2(45, 12), Vector2(28, 128)))
	var yy := 34.0
	for it in [["Motor", c.damage.engine], ["Cambio", c.damage.gearbox], ["Carenado" if bike else "Aero", c.damage.aero], ["Horquilla" if bike else "Dirección", absf(float(c.damage.suspension))]]:
		_t(o + Vector2(114, yy), it[0], 19, _dmg(float(it[1])), _fm)
		_t(o + Vector2(114, yy), "%d%%" % roundi(100.0 * (1.0 - clampf(float(it[1]), 0, 1))), 19, _dmg(float(it[1])), _fb, HORIZONTAL_ALIGNMENT_RIGHT, 158)
		yy += 32.0
