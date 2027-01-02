class_name OutlawPages
extends RefCounted
## Carreras ilegales: la apuesta, lo que pasa si te detienen y el depósito municipal con los coches incautados.
var m: Control
var _k := -1
var _sel := 0


func _init(main: Control) -> void:
	m = main


func roam() -> Roam: return m.game as Roam


func _wide(w: float) -> float: return minf(w, m.size.x - 2.0 * m.margin() - 2.0 * m._safe())


# --- La apuesta --------------------------------------------------------------------------------------------------------------
func page_race(rid: String) -> void:
	var g := roam()
	var r := Outlaw.find(rid)
	var uid := int(g.cfg.uid)
	if _k < 0 or int(Outlaw.STAKES[_k][2]) > Outlaw.rank(): _k = 0
	m._dim()
	var v: VBoxContainer = m._panel(_wide(900.0), r.name, Loc.f("Carrera ilegal  ·  %s", r.about))
	var c: VBoxContainer = m._scroll(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	c.add_child(top)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(230, 190)
	pic.draw.connect(m.roam._sketch.bind(pic, r))
	top.add_child(pic)
	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(facts)
	m._fact(facts, "Distancia", Loc.f("%.1f km%s", [r.km, Loc.f(" en %d vueltas", int(r.laps)) if int(r.laps) > 1 else ""]))
	m._fact(facts, "Rivales", str(int(r.rivals)))
	m._fact(facts, "Tráfico", "Calles abiertas" if float(g.cfg.traffic) > 0.0 else "Sin tráfico")
	var t := float(Outlaw.data().times.get(rid, 0.0))
	m._fact(facts, "Tu mejor tiempo", LapTimer.fmt(t) if t > 0.0 else "Sin correr", Kit.BEST if t > 0.0 else Kit.DIM)
	m._fact(facts, "Tu respeto", Outlaw.rank_name(), RoadMap.ICON.outlaw)
	c.add_child(Kit.label("Cuánto te juegas", 20, Kit.DIM, "Bold"))
	var h := GridContainer.new()
	h.columns = 2 if Kit.big() or m.size.x < 1300.0 else 4
	c.add_child(h)
	for i in Outlaw.STAKES.size():
		var s: Array = Outlaw.STAKES[i]
		var shut := "" if Outlaw.rank() >= int(s[2]) else Loc.f("Hace falta «%s»", Outlaw.RANKS[int(s[2])][0])
		var q := Kit.guarded(Career.fmt(int(s[0])) + ("  ✓" if int(Outlaw.data().best.get(rid, 0)) > i else ""), shut, func() -> void:
			_k = i
			m._rebuild(), 23, i == _k)
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(q)
	var st: Array = Outlaw.STAKES[_k]
	c.add_child(Kit.flow(Kit.label(Loc.f("%s. %s", [st[3], st[4]]), 20, Kit.TXT)))
	m._fact(c, "Si ganas, te llevas", Career.fmt(Outlaw.pot(r, _k)), Kit.OK)
	m._fact(c, "Si no ganas", "Pierdes la apuesta" if Outlaw.duel(r) else "Segundo, recuperas la apuesta; el resto la pierde", Kit.DIM)
	var p := Outlaw.risk()
	m._fact(c, "Riesgo de policía", Loc.f("%s · %d %%", ["Bajo" if p < 0.17 else ("Algo más: llevas unas cuantas" if p < 0.25 else "Te tienen fichado"), roundi(p * 100.0)]), Kit.OK if p < 0.17 else Color(1.0, 0.72, 0.2))
	c.add_child(Kit.flow(Kit.label(Loc.f("Si vienen a por ti, escapa. Si te cogen, te quedas sin la apuesta y pueden incautarte el coche: sacarlo del depósito cuesta %s.", Career.fmt(Outlaw.FEE)), 20, Kit.DIM)))
	var e := HBoxContainer.new()
	v.add_child(e)
	var back := Kit.button("Volver", m.back, 27)
	back.custom_minimum_size.x = 170
	e.add_child(back)
	var go := Kit.guarded(Loc.f("Apostar %s y correr", Career.fmt(int(st[0]))), Outlaw.cannot(_k, uid, g.cfg.trial), func() -> void: m.outlaw_race(rid, _k), 29)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_child(go)


# --- Te han cogido -------------------------------------------------------------------------------------------------------------
## Lo que se añade a la ficha de la detención. Devuelve true si se han llevado el coche: entonces los botones son otros.
func caught(c: Container, v: Container, q: Dictionary) -> bool:
	m._fact(c, "Apuesta perdida", "-" + Career.fmt(int(q.put)), Kit.BAD)
	if not q.seized:
		c.add_child(Kit.flow(Kit.label("Esta vez no se han llevado el coche.", 21, Kit.OK)))
		return false
	c.add_child(Kit.label("Coche incautado", 27, Kit.BAD, "Black"))
	c.add_child(Kit.flow(Kit.label(Loc.f("La grúa se lleva tu %s al depósito municipal. Sacarlo cuesta %s y no hay prisa: te lo guardan el tiempo que haga falta.", [q.car, Career.fmt(Outlaw.FEE)]), 21)))
	m._fact(c, "Tu saldo", Career.fmt(Career.money()))
	var uid := int(roam().cfg.uid)
	v.add_child(Kit.guarded(Loc.f("Pagar %s y seguir", Career.fmt(Outlaw.FEE)), Outlaw.cannot_redeem(), func() -> void:
		if Outlaw.redeem(uid): _drive_on(), 27, true))
	if Outlaw.cannot_owe() == "": v.add_child(Kit.button("Sacarlo a plazos", _owe.bind(uid, _drive_on), 25))
	var l := Career.garage()
	if l.size(): v.add_child(Kit.button(Loc.f("Seguir con tu %s", VehicleSpec.peek(Career.current().id).display_name()), other_car, 25))
	v.add_child(Kit.button("Dejarlo allí y salir al menú", m.quit_to_menu, 25))
	return true


func _owe(uid: int, then: Callable) -> void:
	m.go(_ask.bind("Sacarlo a plazos", Loc.f("Te llevas el coche ahora. A cambio, la mitad de todo lo que ganes se irá al depósito hasta completar %s, y mientras debas dinero nadie te aceptará una apuesta.", Career.fmt(Outlaw.FEE)), "Sacarlo a plazos", func() -> void:
		if Outlaw.owe(uid): then.call()))


func _ask(title: String, text: String, yes: String, then: Callable) -> void:
	if m.game: m._dim()
	var v: VBoxContainer = m._panel(_wide(680.0), title, "")
	v.add_child(Kit.flow(Kit.label(text, 23)))
	m._gap(v)
	v.add_child(Kit.button(yes, then, 27, true))
	v.add_child(Kit.button("Volver", m.back, 27))


## Con el coche de vuelta, a la calle desde donde estabas
func _drive_on() -> void:
	var g := roam()
	g.end_race()
	m.resume()
	if g.police: g.police.release()


## Vuelves a la calle con el coche que te queda
func other_car() -> void:
	var g := roam()
	var cfg := g.cfg.duplicate()
	var d := Roam.default_roam()
	for k in ["vehicle", "look", "uid", "trial"]: cfg[k] = d[k]
	cfg.start = -1
	cfg.erase("meet")
	m.play(cfg)


# --- Depósito municipal --------------------------------------------------------------------------------------------------------
func button(size := 25) -> Button:
	var n := Outlaw.held().size()
	return Kit.button(Loc.f("Depósito municipal · %s", (Career.n_of(n, "coche", "coches") if n else Loc.f("debes %s", Career.fmt(Outlaw.debt())))), m.go.bind(page_depot), size)


func page_depot() -> void:
	var l := Outlaw.held()
	var v: VBoxContainer = m._panel(640, "Depósito municipal", "Los coches que te han quitado en carreras ilegales. Siguen ocupando su plaza del garaje.")
	var c: VBoxContainer = m._scroll(v)
	if Outlaw.held_car(_sel).is_empty(): _sel = int(l[0].car.uid) if l.size() else 0
	if l.is_empty(): c.add_child(Kit.flow(Kit.label("No hay ningún coche tuyo aquí.", 23, Kit.DIM)))
	for q in l:
		var u := int(q.car.uid)
		var lb := Kit.list_button(u == _sel, func() -> void:
			_sel = u
			m._rebuild())
		DealerPages._row(lb[1], Engines.base_of(q.car), "", Kit.DIM, Loc.f("%s · %s", [q.race, q.date]))
		c.add_child(lb[0])
	if Outlaw.debt() > 0:
		m._fact(c, "Te queda por pagar", Career.fmt(Outlaw.debt()), Color(1.0, 0.72, 0.2))
		c.add_child(Kit.flow(Kit.label("La mitad de lo que ganas se va a esta deuda.", 20, Kit.DIM)))
		v.add_child(Kit.guarded(Loc.f("Pagar lo que queda · %s", Career.fmt(Outlaw.debt())), "" if Career.money() >= Outlaw.debt() else Loc.f("Te faltan %s", Career.fmt(Outlaw.debt() - Career.money())), func() -> void:
			if Outlaw.settle_debt(): m.toast("Deuda saldada")
			m._rebuild(), 25, l.is_empty()))
	if l.size():
		var car: Dictionary = Outlaw.held_car(_sel).car
		var nm := VehicleSpec.peek(car.id).display_name()
		var out := func() -> void:
			m.toast(Loc.f("%s vuelve a tu garaje", nm))
			m.back()
		v.add_child(Kit.guarded(Loc.f("Sacar por %s", Career.fmt(Outlaw.FEE)), Outlaw.cannot_redeem(), func() -> void:
			if Outlaw.redeem(_sel): out.call(), 27, true))
		if Outlaw.cannot_owe() == "":
			v.add_child(Kit.button("Sacarlo a plazos", _owe.bind(_sel, func() -> void:
				m.stack.pop_back()
				out.call()), 24))
		v.add_child(Kit.guarded("Renunciar al coche", "Lleva publicidad contratada" if Sponsors.of_car(_sel).size() else "", func() -> void:
			m.go(_ask.bind("Renunciar al coche", Loc.f("El ayuntamiento subastará tu %s y no volverás a verlo. A cambio se libera su plaza del garaje.", nm), "Renunciar a él", func() -> void:
				Outlaw.give_up(_sel)
				m.stack.pop_back()
				if Outlaw.held().is_empty() and Outlaw.debt() <= 0: m.stack.pop_back()
				m._rebuild())), 24, false))
		if m.show3d: m.show3d.show_car(car.id, Look.of_car(car))
	v.add_child(Kit.button("Volver", m.back))
