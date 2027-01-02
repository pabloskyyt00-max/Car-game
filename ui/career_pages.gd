class_name CareerPages
extends RefCounted
## Progreso del piloto: desafíos, logros, licencias, récords y movimientos; y la liquidación al acabar una carrera.
const TABS := ["Desafíos", "Logros", "Licencias", "Récords", "Dinero"]
var m: Control
var tab := 0


func _init(main: Control) -> void:
	m = main


func page_progress() -> void:
	var v: VBoxContainer = m._panel(minf(1080.0, m.size.x - 2.0 * m.margin()), "Progreso")
	var tabs := HBoxContainer.new()
	v.add_child(tabs)
	tabs.set_meta("tabs", tab)
	for i in TABS.size():
		var b := Kit.button(TABS[i], func() -> void:
			tab = i
			m._rebuild(), 24, i == tab)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tabs.add_child(b)
	[_challenges, _achievements, _licences, _records, _ledger][tab].call(m._scroll(v))
	v.add_child(Kit.button("Volver", m.back))


func _card(c: Container, on := false) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.OK, 0.13) if on else Color(1, 1, 1, 0.05), 6, Color(0, 0, 0, 0), 14))
	c.add_child(p)
	var h := HBoxContainer.new()
	p.add_child(h)
	return h


func _challenges(c: VBoxContainer) -> void:
	Career.fill_challenges()
	if SaveGame.data.challenges.is_empty():
		c.add_child(Kit.flow(Kit.label("Compra tu primer coche y aquí tendrás siempre tres desafíos adaptados a tu garaje.", 24, Kit.DIM)))
		return
	for i in SaveGame.data.challenges.size():
		var q: Dictionary = SaveGame.data.challenges[i]
		var h := _card(c)
		var b := Kit.bar(Loc.f("Premio %s", Career.fmt(int(q.prize))), Loc.f("%d de %d", [int(q.have), int(q.goal)]), float(q.have) / float(q.goal), Kit.OK)
		var t := Kit.flow(Kit.label(Career.challenge_text(q), 25, Kit.TXT, "Bold"))
		b.add_child(t)
		b.move_child(t, 0)
		h.add_child(b)
		var s := Kit.guarded(Loc.f("Cambiar · %s", Career.fmt(Career.swap_price())), "" if Career.money() >= Career.swap_price() else Career.fmt(Career.swap_price()), func() -> void:
			Career.swap_challenge(i)
			m._rebuild(), 21, false)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(s)
	c.add_child(Kit.flow(Kit.label("Al completar uno se cobra en el acto y aparece otro.", 20, Kit.DIM)))


func _achievements(c: VBoxContainer) -> void:
	for a in Career.achievements():
		var got: bool = SaveGame.data.achievements.has(a[0])
		var h := _card(c, got)
		var val := "Conseguido" if got else (Loc.f("%s de %s", [Career.fmt(int(a[5])).trim_suffix(" Cr"), Career.fmt(a[3]).trim_suffix(" Cr")]) if int(a[3]) > 1 else "Pendiente")
		var b := Kit.bar(a[2], val, 1.0 if got else float(a[5]) / float(a[3]), Kit.OK)
		var hh := HBoxContainer.new()
		var n := Kit.label(a[1], 25, Kit.TXT, "Bold")
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hh.add_child(n)
		hh.add_child(Kit.label(Career.fmt(a[4]), 22, Kit.DIM if got else Kit.ACC, "Bold"))
		b.add_child(hh)
		b.move_child(hh, 0)
		h.add_child(b)


func _licences(c: VBoxContainer) -> void:
	c.add_child(Kit.flow(Kit.label("Cada licencia te deja competir con los coches de su clase. La clase sale del índice de rendimiento de serie. El contrarreloj no pide licencia.", 21, Kit.DIM)))
	for k: String in Career.CLASSES:
		var own := Career.has_licence(k)
		var h := _card(c, own)
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(56, 56)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.add_theme_stylebox_override("panel", Kit.box(Kit.CLASS_COL[k], 6))
		var l := Kit.label(k, 32, Color.WHITE, "Black")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
		h.add_child(p)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 2)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.add_child(Kit.label(Loc.f("Premio al ganador: %s por vuelta", Career.fmt(Career.LAP_PRIZE[k])), 23, Kit.TXT, "Bold"))
		var cars := DealerPages.catalogue().filter(func(s: VehicleSpec) -> bool: return VehicleSpec.class_of(s.index) == k).size()
		a.add_child(Kit.label(Loc.f("%d %s en el concesionario%s", [cars, "coche" if cars == 1 else "coches", "" if Career.LICENCES[k][0] == 0 else Loc.f("  ·  nivel %d", Career.LICENCES[k][1])]), 19, Kit.DIM))
		h.add_child(a)
		if own:
			var o := Kit.label("La tienes", 23, Kit.OK, "Bold")
			o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(o)
		else:
			var b := Kit.guarded(Loc.f("Sacarla · %s", Career.fmt(Career.LICENCES[k][0])), Career.cannot_licence(k), func() -> void:
				if Career.buy_licence(k):
					m._rebuild()
					m.toast(Loc.f("Licencia %s conseguida", k)), 22)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(b)


func _records(c: VBoxContainer) -> void:
	var n := 0
	var ids := Circuits.all().map(func(q: Dictionary) -> String: return q.id)
	c.add_child(Kit.row("Circuito", Kit.option(Circuits.all().map(func(q: Dictionary) -> String: return q.name), ids.find(m.track_info.id), func(i: int) -> void:
		m.pick_circuit(ids[i])
		m._rebuild.call_deferred(), 520)))
	c.add_child(Kit.button("Tabla mundial de tiempos", func() -> void: m.times.open(m.track_info.id), 24))
	for s in DealerPages.catalogue():
		for w in [false, true]:
			var r := SaveGame.get_record(m.track_info.id, s.id, w)
			if r.is_empty(): continue
			n += 1
			var h := _card(c)
			var a := Kit.label(s.display_name(), 24, Kit.TXT, "Bold")
			a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(a)
			for q in [["Mojado" if w else "Seco", 100, Kit.DIM], [_medal(SaveGame.key(m.track_info.id, s.id, w)), 110, Kit.DIM], [LapTimer.fmt(float(r.time)), 150, Kit.BEST], [str(r.get("date", "")), 140, Kit.DIM]]:
				var l := Kit.label(q[0], 23, q[2], "Bold" if q[2] == Kit.BEST else "Medium")
				l.custom_minimum_size.x = q[1]
				h.add_child(l)
	if n == 0: c.add_child(Kit.flow(Kit.label("Aún no tienes récords en este circuito. Se guardan solos con cada vuelta válida.", 24, Kit.DIM)))


func _medal(k: String) -> String:
	var i := int(SaveGame.data.medals.get(k, 0))
	return Career.MEDALS[i - 1][0] if i > 0 else "sin medalla"


func _ledger(c: VBoxContainer) -> void:
	var st: Dictionary = SaveGame.data.stats
	m._fact(c, "Ganado como piloto", Career.fmt(int(st.earned)), Kit.OK)
	m._fact(c, "Gastado", Career.fmt(int(st.spent)))
	m._gap(c, 6)
	if SaveGame.data.ledger.is_empty(): c.add_child(Kit.label("Sin movimientos todavía.", 23, Kit.DIM))
	for l in SaveGame.data.ledger:
		m._fact(c, Loc.f("%s   %s", [l[0], l[1]]), ("+" if int(l[2]) > 0 else "") + Career.fmt(int(l[2])), Kit.OK if int(l[2]) > 0 else Kit.TXT)


# --- Liquidación de la carrera ---------------------------------------------------------------------------
func page_rewards() -> void:
	m._dim()
	var r: Dictionary = m.game.session.reward
	var v: VBoxContainer = m._panel(820, Loc.f("+%s", Career.fmt(int(r.total))) if int(r.total) >= 0 else Career.fmt(int(r.total)), "Premios de la carrera")
	var c: VBoxContainer = m._scroll(v)
	for l in r.lines + r.done: m._fact(c, l[0], ("+" if int(l[1]) > 0 else "") + Career.fmt(int(l[1])), Kit.OK if int(l[1]) > 0 else (Kit.BAD if int(l[1]) < 0 else Kit.DIM))
	m._gap(c, 8)
	c.add_child(level_bar(Loc.f(" (+%d de experiencia)", int(r.xp))))
	var car := Career.car(int(m.game.cfg.uid))
	if not car.is_empty():
		var now: Car = m.game.player
		var tmp := car.duplicate(true)
		tmp.dmg = now.damage.duplicate()
		if now is Car and CrashVisual.on(): tmp.hits = (now as Car).hits().duplicate(true)
		tmp.dmg.wheels = now.wheels.map(func(w: WheelState) -> float: return w.damage)
		var cost := Career.repair_cost(tmp) if now.damage_enabled else 0
		if cost > 0: m._fact(c, "Reparar el coche costaría", Career.fmt(cost), Color(1.0, 0.72, 0.2))
	m._fact(c, "Tu saldo", Career.fmt(Career.money()))
	var h := HBoxContainer.new()
	v.add_child(h)
	for b in [Kit.button("Volver a la sala", m.net.back_to_room, 27, true)] if m.game.online else _street_buttons() if m.game is Roam else [Kit.button("Continuar", m.go.bind(m.cups.page_after), 27, true)] if r.has("cup") else [Kit.button("Repetir la carrera", m.restart, 27), Kit.button("Salir al menú", m.quit_to_menu, 27, true)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)


func _street_buttons() -> Array:
	var g: Roam = m.game
	if g.session is OutlawSession: return [Kit.button("Apostar otra vez", m.restart, 27), Kit.button("Seguir conduciendo", m.roam.keep_driving, 27, true)]
	var l := [Kit.button("Repetir la carrera", m.restart, 27)]
	if (g.session as StreetSession).medal_now and g.race_level < 2:
		l.append(Kit.button(Loc.f("Correr en nivel %s", StreetSession.LEVELS[g.race_level + 1][0]), m.street_race.bind(g.race.id, g.race_level + 1), 27))
	return l + [Kit.button("Seguir conduciendo", m.roam.keep_driving, 27, true)]


static func level_bar(extra := "") -> Control:
	var l := Career.level()
	var a := Career.xp_for(l)
	var b := Career.xp_for(l + 1)
	return Kit.bar(Loc.f("Nivel %d%s", [l, extra]), Loc.f("%d / %d", [int(SaveGame.data.xp) - a, b - a]), float(int(SaveGame.data.xp) - a) / float(b - a), Kit.CLASS_COL["B"])
