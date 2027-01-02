class_name DragPages
extends RefCounted
## Aceleración: la pista con sus pasadas y torneos, el papel con los tiempos y el banco de potencia.
var m: Control
var _n := 0            ## cambia con cada página, para que lo que llega tarde no pinte donde no debe
var _busy := false     ## el coche está rodando en el banco
var _spin := 0.0


func _init(main: Control) -> void:
	m = main


func roam() -> Roam: return m.game as Roam if m.game is Roam and m.game.player else null


func _wide(w: float) -> float: return minf(w, m.size.x - 2.0 * m.margin() - 2.0 * m._safe())


## El coche con el que se corre: el que se conduce o, desde el menú, el que está en uso
func _car() -> Dictionary:
	var g := roam()
	return Career.current() if g == null else ({} if g.cfg.trial else Career.car(int(g.cfg.uid)))


static func secs(t: float) -> String: return Loc.f("%.3f s", t)


# --- La pista ---------------------------------------------------------------------------------------------------------------------------
func page_strip() -> void:
	_n += 1
	var g := roam()
	if g: m._dim()
	var sp: VehicleSpec = g.player.spec if g else Career.spec_of(_car())
	var v: VBoxContainer = m._panel(_wide(900.0), "Pista de aceleración", sp.display_name(), true)
	fill(m._scroll(v))
	v.add_child(Kit.button("Volver", m.back))


## Lo que hay en la pista. También es una pestaña de Competiciones
func fill(b: VBoxContainer) -> void:
	var g := roam()
	var c := _car()
	if g == null and c.is_empty():
		b.add_child(Kit.flow(Kit.label("Todavía no tienes coche con el que correr.", 24, Kit.DIM)))
		return
	var sp: VehicleSpec = g.player.spec if g else Career.spec_of(c)
	if g == null and m.show3d: m.show3d.show_current()
	if c.is_empty(): b.add_child(Kit.flow(Kit.label("Con un coche prestado puedes hacer pasadas, pero no se apuntan ni hay torneos.", 21, Kit.DIM)))
	else:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		b.add_child(h)
		for k in Drag.LENGTHS:
			var t := Drag.best_of(c, k)
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", Kit.box(Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 12))
			p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(p)
			var a := VBoxContainer.new()
			a.add_theme_constant_override("separation", 0)
			p.add_child(a)
			a.add_child(Kit.label(Drag.NAMES[k], 20, Kit.DIM, "Bold"))
			a.add_child(Kit.label(secs(float(t[0])) if t.size() else "—", 28, Kit.BEST if t.size() else Kit.DIM, "Black"))
			a.add_child(Kit.label(Loc.f("%d km/h", roundi(float(t[1]))) if t.size() else "Sin correr", 18, Kit.DIM))
	b.add_child(Kit.label("PASADA DE PRUEBA", 20, Kit.ACC, "Bold"))
	var e := HBoxContainer.new()
	b.add_child(e)
	for k in Drag.LENGTHS:
		var q := Kit.guarded(Loc.f("%d metros", int(Drag.NAMES[k])), _shut(), race.bind({"to": k}), 24, k == 4)
		q.set_meta("starts", true)
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q.alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.add_child(q)
	b.add_child(Kit.row("Cómo se sale", Kit.option(["Con el gas", "Con freno y gas"], int(Settings.data.drag_pedal), func(i: int) -> void:
		Settings.setv("drag_pedal", i), 290), "Con el gas, el freno de salida lo lleva el juego. Con los dos pedales eliges tú a cuántas vueltas sales."))
	if not c.is_empty():
		var f := HFlowContainer.new()
		f.add_theme_constant_override("h_separation", 10)
		f.add_theme_constant_override("v_separation", 10)
		b.add_child(f)
		if g == null: f.add_child(Kit.button("Banco de potencia", m.go.bind(page_dyno.bind(int(c.uid))), 23))
		if g and g.repair_price() > 0:
			var cost := g.repair_price()
			f.add_child(Kit.guarded(Loc.f("Reparar el coche  ·  %s", Career.fmt(cost)), "" if Career.money() >= cost else Loc.f("Reparar: te faltan %s", Career.fmt(cost - Career.money())), func() -> void:
				if g.repair(): m.toast("Coche reparado")
				m._rebuild(), 23, false))
		if sp.nos_cv > 0.0: f.add_child(_bottle(c))
		for q in f.get_children(): q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cups(b, c)


## Por qué no se puede correr ahora mismo
func _shut() -> String:
	var g := roam()
	if g == null: return "En parque cerrado" if Rally.locked(int(SaveGame.data.current)) else ""
	if g.online: return "No en una sala"
	return g.engaged() if g.session == null else ""


## Rellenar la botella; en la pista, también la del coche que se conduce
func _bottle(c: Dictionary) -> Button:
	var g := roam()
	if g and g.player.spec.nos_cv > 0.0: c.nos = snappedf(g.player.nos, 0.001)
	var n := Drag.refill_cost(c)
	if n <= 0: return Kit.guarded("", "Nitro lleno", m._rebuild, 23)
	return Kit.guarded(Loc.f("Rellenar nitro  ·  %s", Career.fmt(n)), "" if Career.money() >= n else Loc.f("Rellenar nitro: te faltan %s", Career.fmt(n - Career.money())), func() -> void:
		if Drag.refill(int(c.uid)):
			Kit.sound("ui_ok")
			if roam() and int(roam().cfg.uid) == int(c.uid): roam().player.nos = 1.0
		m._rebuild(), 23, false)


# --- Torneos ----------------------------------------------------------------------------------------------------------------------------
func _cups(b: VBoxContainer, c: Dictionary) -> void:
	b.add_child(Kit.label("TORNEOS", 20, Kit.ACC, "Bold"))
	var q := Drag.cup()
	if not q.is_empty():
		_live(b, c, q)
		return
	b.add_child(Kit.flow(Kit.label(Loc.f("Ocho coches, tres rondas. Cada clase tiene un tiempo que no se puede bajar: quien corre más de la cuenta, pierde. Contando con lo que calcula el banco, el tuyo hace %.2f s.", Drag.guess(c)), 20, Kit.DIM)))
	var fit := Drag.class_for(Drag.guess(c))
	for i: int in [fit] + range(Drag.CLASSES.size()).filter(func(x: int) -> bool: return x != fit):      # la tuya, la primera
		var k: Array = Drag.CLASSES[i]
		var w := int(Drag.data().wins.get(str(i), 0))
		var no := Drag.cannot_enter(i, int(c.uid), false)
		if no == "": no = _shut()
		var h := HBoxContainer.new()
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACC, 0.16) if i == fit else Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 12))
		b.add_child(p)
		p.add_child(h)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 0)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		a.add_child(Kit.label("%s%s" % [k[0], "  ·  la tuya" if i == fit else ""], 25, Kit.TXT, "Bold"))
		a.add_child(Kit.flow(Kit.label("%s%s" % [Loc.f("Límite %.2f s  ·  ganador %s", [k[1], Career.fmt(int(k[3]))]) if float(k[1]) > 0.0 else Loc.f("Sin límite  ·  ganador %s", Career.fmt(int(k[3]))), Loc.f("  ·  %s", Career.n_of(w, "victoria", "victorias")) if w > 0 else ""], 18, Kit.OK if w > 0 else Kit.DIM)))
		var t := Kit.guarded(Loc.f("Entrar\n%s", Career.fmt(int(k[2]))), no, _enter.bind(i, int(c.uid), b), 20, i == fit)
		t.custom_minimum_size.x = 210
		t.alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(t)


## Sortear los siete rivales lleva un momento: se hace en otro hilo, o uno por fotograma donde no los hay
func _enter(k: int, uid: int, b: Control) -> void:
	if _busy: return
	_busy = true
	m.toast("Haciendo el cuadro…")
	var d := Drag.draw(k, uid)
	if Settings.is_web():
		await m.get_tree().process_frame
		while not Drag.draw_next(d): await m.get_tree().process_frame
	else:
		var id := WorkerThreadPool.add_task(func() -> void: while not Drag.draw_next(d): pass)
		while not WorkerThreadPool.is_task_completed(id): await m.get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(id)
	_busy = false
	if not is_instance_valid(b) or not b.is_inside_tree(): return      # se ha ido a otra página: no se le cobra
	if Drag.enter(k, uid, 0, d): Kit.sound("ui_ok")
	m._rebuild()


## El torneo en marcha: el cuadro y la próxima carrera
func _live(b: VBoxContainer, c: Dictionary, q: Dictionary) -> void:
	var f := Drag.foe()
	var mine := int(c.uid) == int(q.uid)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.ACC, 0.16), 6, Color(0, 0, 0, 0), 14))
	b.add_child(p)
	var a := VBoxContainer.new()
	p.add_child(a)
	a.add_child(Kit.label(Loc.f("%s  ·  %s", [Drag.CLASSES[int(q.k)][0], Drag.ROUNDS[int(q.round)]]), 28, Kit.TXT, "Black"))
	a.add_child(Kit.flow(Kit.label(Loc.f("Contra %s, con un %s. Suele hacer %.2f s.", [f.name, VehicleSpec.peek(f.id).display_name(), float(f.t)]), 22)))
	if not mine: a.add_child(Kit.flow(Kit.label(Loc.f("Te inscribiste con el %s: es el que tiene que correr.", VehicleSpec.peek(Career.car(int(q.uid)).id).display_name()), 20, Color(1.0, 0.72, 0.2))))
	var go := Kit.guarded(Loc.f("Correr: %s", Loc.low(Drag.ROUNDS[int(q.round)])), "Hace falta el coche inscrito" if not mine else _shut(), next_round, 26)
	go.set_meta("starts", true)
	a.add_child(go)
	for r in q.log.size():
		for x in q.log[r]: b.add_child(Kit.label(Loc.f("%s: %s gana a %s", [Drag.ROUNDS[r], _who(q, int(x[2])), _who(q, int(x[0]) if int(x[2]) == int(x[1]) else int(x[1]))]), 19, Kit.OK if int(x[2]) == 0 else Kit.DIM))
	var others := []
	for i in range(2, q.alive.size(), 2): others.append(Loc.f("%s y %s", [_who(q, int(q.alive[i])), _who(q, int(q.alive[i + 1]))]))
	if others.size(): b.add_child(Kit.flow(Kit.label(Loc.f("En las otras calles: %s.", Loc.list(others)), 19, Kit.DIM)))
	b.add_child(Kit.button("Retirarse del torneo", m.go.bind(page_leave), 21))


func page_leave() -> void:
	if roam(): m._dim()
	var v: VBoxContainer = m._panel(_wide(620.0), "Retirarse del torneo", Drag.CLASSES[int(Drag.cup().get("k", 0))][0])
	v.add_child(Kit.flow(Kit.label("La inscripción no se devuelve y el torneo se acaba para ti.", 23)))
	m._gap(v)
	v.add_child(Kit.button("Retirarse", func() -> void:
		Drag.leave_cup()
		m.back(), 27))
	v.add_child(Kit.button("Seguir en el torneo", m.back, 27, true))


static func _who(q: Dictionary, i: int) -> String: return "tú" if i == 0 else String(q.field[i].name)


func next_round() -> void:
	var q := Drag.cup()
	race({"to": 4, "k": int(q.k), "round": int(q.round), "foe": Drag.foe()})


# --- Correr ------------------------------------------------------------------------------------------------------------------------------
## Va a la pista (si hace falta, entra en el mundo abierto) y monta la pasada
func race(o: Dictionary) -> void:
	if m._loading: return
	if roam() == null:
		var cfg := Roam.default_roam()
		cfg.merge({"at": Drag.spot(), "traffic": float(RoamPages.DENSITY[int(Settings.data.free_traffic)][1]), "police": int(Settings.data.free_police), "hour_speed": [0.0, 1.0 / 3600.0, 60.0 / 3600.0][int(Settings.data.free_clock)]}, true)
		await m.start(cfg)
		if roam() == null or not roam().ready_to_run: return
	var g := roam()
	m.stack.clear()
	m._rebuild()
	m._show_loading("Pista de aceleración")
	m.get_tree().paused = false
	g.held = false
	await g.start_drag(o)
	m._loaded()


func again() -> void: race(roam().drag)


## El papel con los tiempos
func page_slip() -> void:
	var g := roam()
	var s := g.session as DragSession
	var me: Dictionary = s.slips[s.player]
	var him: Dictionary = s.slips[s.foe] if s.foe else {}
	m._dim()
	var done: bool = me.t.size() > s.to
	var title := secs(float(me.t[s.to])) if done else "No has llegado"
	if s.foe: title = "¡Has ganado!" if s.victory else Loc.f("Gana %s", s.foe.driver_name)
	var sub := Loc.f("%d metros  ·  %s", [roundi(float(Drag.MARKS[s.to])), s.player.spec.display_name()])
	if s.match_: sub = Loc.f("%s  ·  %s", [Drag.CLASSES[int(g.drag.k)][0], Drag.ROUNDS[int(g.drag.round)]])
	var v: VBoxContainer = m._panel(_wide(820.0), title, sub)
	var b: VBoxContainer = m._scroll(v)
	if s.why != "" and s.foe: b.add_child(Kit.flow(Kit.label(s.why + ".", 23, Kit.OK if s.victory else Color(1.0, 0.62, 0.45), "Bold")))
	if s.blew: b.add_child(Kit.flow(Kit.label("El motor ha dicho basta. Antes de volver a correr hay que repararlo; si le montas interiores forjados, aguantará más.", 21, Kit.BAD)))
	var gr := GridContainer.new()
	gr.columns = 2 if s.foe == null else 3
	gr.add_theme_constant_override("h_separation", 34)
	gr.add_theme_constant_override("v_separation", 6)
	b.add_child(gr)
	var cell := func(t: String, col := Kit.TXT, w := "Bold", grow := false) -> void:
		var l := Kit.label(t, 22, col, w)
		if grow: l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		gr.add_child(l)
	cell.call("", Kit.DIM, "Medium", true)
	cell.call("Tú", Kit.ACC)
	if s.foe: cell.call(s.foe.driver_name, Kit.DIM)
	cell.call("Reacción", Kit.DIM, "Medium", true)
	for q: Dictionary in ([me, him] if s.foe else [me]): cell.call(("%.3f" % float(q.rt) if float(q.go) >= 0.0 else "—") + Loc.t("  rojo" if q.foul else ""), Kit.BAD if q.foul else Kit.TXT)
	for k in s.to + 1:
		cell.call(Drag.NAMES[k], Kit.DIM, "Medium", true)
		for q: Dictionary in ([me, him] if s.foe else [me]): cell.call(Loc.f("%.3f   %d km/h", [float(q.t[k]), roundi(float(q.v[k]))]) if q.t.size() > k else "—", Kit.BEST if is_same(q, me) and k in s.gained else Kit.TXT)
	if s.gained.size(): b.add_child(Kit.label(Loc.f("Mejor marca de este coche en %s", Loc.list(s.gained.map(func(k: int) -> String: return Drag.NAMES[k]), Loc.t(" y "))), 21, Kit.BEST, "Bold"))
	if s.match_ and not s.paid.is_empty():
		if s.paid.won: b.add_child(Kit.label("¡Torneo ganado!", 28, Kit.OK, "Black"))
		elif s.paid.done: b.add_child(Kit.label(Loc.f("Fuera en %s", {0: "cuartos", 1: "semifinales", 2: "la final"}[int(s.paid.round)]), 24, Kit.TXT, "Bold"))
		if int(s.paid.prize) > 0: m._fact(b, "Premio", "+" + Career.fmt(int(s.paid.prize)), Kit.OK)
	for n in s.paid.get("notes", []): m._fact(b, n[0], "+" + Career.fmt(int(n[1])), Kit.OK)
	if not s.official: b.add_child(Kit.label("Con un coche prestado no se apunta la marca.", 20, Kit.DIM))
	elif not done and not s.match_: b.add_child(Kit.label("Sin llegar a la meta no hay marca.", 20, Kit.DIM))
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 10)
	f.add_theme_constant_override("v_separation", 10)
	v.add_child(f)
	if s.match_ and not Drag.cup().is_empty(): f.add_child(Kit.button(Loc.f("Siguiente: %s", Loc.low(Drag.ROUNDS[int(Drag.cup().round)])), m.go.bind(page_strip), 26, true))
	elif not s.match_: f.add_child(Kit.button("Otra pasada", again, 26, true))
	if not s.match_ or Drag.cup().is_empty(): f.add_child(Kit.button("Volver a la pista", m.go.bind(page_strip), 26, s.match_))
	f.add_child(m.replays.button(26))
	f.add_child(Kit.button("Seguir conduciendo", m.roam.keep_driving, 26))
	f.add_child(Kit.button("Salir al menú", m.quit_to_menu, 26))
	for q in f.get_children(): q.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# --- Banco de potencia -------------------------------------------------------------------------------------------------------------------
func page_dyno(uid: int) -> void:
	_n += 1
	_busy = false
	var n := _n
	var c := Career.car(uid)
	var sp := Career.spec_of(c)
	m.show3d.show_car(c.id, Look.of_car(c))
	var v: VBoxContainer = m._panel(740, "Banco de potencia", sp.display_name(), true)
	var b: VBoxContainer = m._scroll(v)
	var gr := DynoGraph.new()
	var l: Array = DynoGraph.last.get(uid, [])
	if l.size():
		gr.run = l[0]
		if l.size() > 1: gr.old = l[1]
	b.add_child(gr)
	var facts := VBoxContainer.new()
	facts.add_theme_constant_override("separation", 2)
	b.add_child(facts)
	_facts(facts, gr)
	var locked := Rally.locked(uid)
	if sp.is_electric():
		b.add_child(Kit.flow(Kit.label("En un eléctrico no hay presión, ni encendido, ni botella que tocar: se mide y ya está.", 21, Kit.DIM)))
	elif locked: b.add_child(Kit.flow(Kit.label("En parque cerrado: hasta que acabe el rally solo se puede medir.", 21, Kit.DIM)))
	else:
		var state := VBoxContainer.new()
		b.add_child(Kit.label("CENTRALITA", 20, Kit.ACC, "Bold"))
		if Career.upgrade_level(c, "ecu") == 0:
			var k := Career.upgrade_price(c, "ecu")
			b.add_child(Kit.flow(Kit.label("La de serie está cerrada. Con una programable tocas la presión del turbo, el avance y el tope de vueltas.", 21, Kit.DIM)))
			b.add_child(Kit.guarded(Loc.f("Montar centralita programable  ·  %s", Career.fmt(k)), "" if Career.money() >= k else Loc.f("Centralita programable: te faltan %s", Career.fmt(k - Career.money())), func() -> void:
				Career.set_upgrade(uid, "ecu", 1)
				m._rebuild(), 23))
		else:
			for q in VehicleSpec.MAP:
				if q[0] == "b" and sp.turbo_share <= 0.0: continue
				var key: String = q[0]
				b.add_child(Kit.row(q[1], Kit.slider(float(c.get("map", {}).get(key, 0)), 0, int(q[2]), 1, func(x: float) -> String: return "De serie" if int(x) == 0 else Loc.f("+%d", int(x)), func(x: float) -> void:
					Drag.set_map(uid, key, int(x))
					_state(state, uid)
					m.save_soon(), 210), q[3]))
		b.add_child(Kit.label("CÓMO VA EL MOTOR", 20, Kit.ACC, "Bold"))
		b.add_child(state)
		_state(state, uid)
		b.add_child(Kit.label("NITRO", 20, Kit.ACC, "Bold"))
		if sp.nos_cv > 0.0:
			b.add_child(Kit.bar(Loc.f("Kit de %d CV", roundi(sp.nos_cv)), Loc.f("%d %% de la botella", roundi(float(c.get("nos", 1.0)) * 100.0)), float(c.get("nos", 1.0)), Color(0.35, 0.62, 1.0)))
			b.add_child(_bottle(c))
		else: b.add_child(Kit.flow(Kit.label("Este coche no lleva. Los kits están en el taller, en Mejoras: valen en el mundo abierto, en la pista de aceleración y en las carreras ilegales.", 21, Kit.DIM)))
	var go := Kit.button("Medir en los rodillos", func() -> void: _measure(gr, facts, uid, n), 27, true)
	v.add_child(go)
	v.add_child(Kit.button("Volver", m.back))


func _facts(b: VBoxContainer, gr: DynoGraph) -> void:
	WorkPages.wipe(b)
	if gr.run.is_empty() or gr.part < 1.0: return
	var r := gr.run
	var o := gr.old
	var was := func(k: String, f: String) -> String: return "" if o.is_empty() or roundi(float(o[k])) == roundi(float(r[k])) else Loc.f("   (antes %s)", (f % roundi(float(o[k]))))
	m._fact(b, "Potencia máxima", Loc.f("%d CV a %d rpm%s", [roundi(r.cv), roundi(float(r.cv_n) / 50.0) * 50, was.call("cv", "%d")]), Kit.OK if not o.is_empty() and r.cv > float(o.cv) + 0.5 else Kit.TXT)
	m._fact(b, "Par máximo", Loc.f("%d Nm a %d rpm%s", [roundi(r.nm), roundi(float(r.nm_n) / 50.0) * 50, was.call("nm", "%d")]))
	m._fact(b, "Llega a las ruedas", Loc.f("%d CV", roundi(r.p.max())))
	m._fact(b, "402 m, según el banco", Loc.f("%.2f s a %d km/h", [r.et, roundi(r.kmh)]), Kit.BEST)


## Lo apretado que va, sin botella y con ella
func _state(b: VBoxContainer, uid: int) -> void:
	WorkPages.wipe(b)
	var sp := Career.spec_of(Career.car(uid))
	for on in ([false, true] if sp.nos_cv > 0.0 else [false]):
		var x := Drag.stress(sp, on)
		var t := Drag.lasts(sp, on)
		var col := Kit.OK if x <= 0.97 else (Color(1.0, 0.75, 0.2) if x <= 1.0 else Kit.BAD)
		b.add_child(Kit.bar("Con nitro" if on else "Sin nitro", Loc.f("%d %% de lo que aguanta", roundi(x * 100.0)), clampf(x / 1.4, 0.0, 1.0), col))
		if t > 0.0: b.add_child(Kit.flow(Kit.label(Loc.f("Pasado de rosca: a fondo%s aguanta unos %d s antes de romperse. Si levantas, se recupera.", [" y con la botella abierta" if on else "", maxi(1, roundi(t))]), 19, Kit.BAD)))


## Una acelerada a rueda parada: el coche gira los rodillos, suena su motor y la curva se va dibujando
func _measure(gr: DynoGraph, facts: VBoxContainer, uid: int, n: int) -> void:
	if _busy: return
	_busy = true
	var c := Career.car(uid)
	var sp := Career.spec_of(c)
	var r := DynoGraph.pull(sp)
	var et := Drag.strip(sp, sp.nos_cv > 0.0 and float(c.get("nos", 1.0)) > 0.3)
	r.et = et.t[4]
	r.kmh = et.v[4]
	var live := func() -> bool: return n == _n and m.stack.size() > 0 and m.stack[-1].get_object() == self
	var k := Packs.sound(sp.sound_bank)
	if not Packs.has(k): await Packs.fetch([k], 20.0)
	if not live.call(): return
	var l: Array = DynoGraph.last.get(uid, [])
	gr.old = l[0] if l.size() else {}
	gr.run = r
	gr.part = 0.0
	(gr.get_parent().get_parent().get_parent() as ScrollContainer).scroll_vertical = 0      # la gráfica, a la vista
	WorkPages.wipe(facts)
	var snd: EngineDemo = null
	if Packs.has(k): snd = EngineDemo.play(m, {"tone": sp.tone, "idle": sp.idle_rpm, "redline": sp.limiter, "bank": sp.sound_bank, "turbo": [sp.turbo_share]}, live, [[0.5, 0.0, 0.0], [0.9, 0.12, 0.6], [0.9 + DynoGraph.TIME, 1.0, 1.0], [7.6, 0.0, 0.0], [8.0, 0.0, 0.0]])
	var t := -0.9
	while live.call() and t < DynoGraph.TIME:
		t += m.get_process_delta_time()
		gr.part = clampf(t / DynoGraph.TIME, 0.0, 1.0)
		gr.queue_redraw()
		_spin = lerpf(6.0, 95.0, gr.part)
		await m.get_tree().process_frame
	if not live.call():
		if n == _n: _busy = false
		return
	gr.part = 1.0
	gr.queue_redraw()
	DynoGraph.last[uid] = [r, gr.old] if not gr.old.is_empty() else [r]
	_facts(facts, gr)
	_busy = false


## Las ruedas que empujan giran en los rodillos
func tick(dt: float) -> void:
	if not _busy: _spin = move_toward(_spin, 0.0, dt * 40.0)
	if _spin <= 0.0 or m.show3d == null or m.show3d.car == null: return
	var c: VehicleBody = m.show3d.car
	for w in c.wheels: if c.spec.drivetrain == "AWD" or w.front == (c.spec.drivetrain == "FWD"): w.angle += _spin * dt
