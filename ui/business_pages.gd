class_name BusinessPages
extends WorkPages
## Tu taller abierto al público: clientes, encargos, equipo, local y reseñas. Las reglas están en Business; los coches se arreglan en ShopPages.
const TABS := [["wait", "Clientes"], ["here", "Taller"], ["crew", "Equipo"], ["place", "Local"], ["word", "Reseñas"]]
const GOLD := Color(1.0, 0.78, 0.22)
var tab := 0
var bill := {}                 ## última entrega, para la página de la factura
var _clock: Label
var _t := 0.0
var _sig := ""


func _d() -> Dictionary: return Business.data()


static func stars(n: float) -> String:
	var r := ""
	for i in 5: r += "★" if n >= i + 0.75 else ("★" if n >= i + 0.25 and i == 0 else "☆")
	return r


## Escena del taller con el coche de cliente elegido, si hay alguno
func _stage(uid := 0) -> bool:
	if not m.open_stage("shop"):
		waiting(Business.title())
		return false
	var s: ShopScene = m.stage
	s.set_sign(Business.title())
	var q := Scrap.project(uid)
	if q.is_empty() or q.where != "taller":
		if s.p.is_empty() or not s.p.has("client") or Scrap.project(int(s.p.uid)).is_empty():
			var l := Business.cars().filter(func(x: Dictionary) -> bool: return x.where == "taller")
			q = l[0] if l.size() else {}
		else: q = s.p
	var new := not is_same(s.p, q)
	if new: s.open(q)
	if q.is_empty(): s._view(Vector3(0, 0.9, -0.3), 0.72, 0.17, 5.2, 50.0)
	elif new or s.station == "": s.go("chapa")
	crew()
	return true


## La gente del taller, cada cual en su sitio: quien trabaja, junto al coche
func crew() -> void:
	var s := m.stage as ShopScene
	if s == null: return
	var l := []
	var spots := [Vector3(-2.5, 0, 2.6), Vector3(-3.1, 0, 1.7), Vector3(2.9, 0, 3.0), Vector3(-3.3, 0, 3.2), Vector3(3.4, 0, 2.2)]
	for x in Business.staff():
		var busy: bool = int(x.uid) > 0 and not s.p.is_empty() and int(s.p.uid) == int(x.uid) and Business.hands != int(x.uid)
		if busy and l.any(func(q: Array) -> bool: return q[1]): busy = false
		l.append([int(x.id), busy, Vector3(-1.62, 0, -1.55) if busy else spots[l.size() % spots.size()]])
	s.crew(l)


func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	if m.stack.is_empty(): return
	var at: String = m.stack[-1].get_method()
	if at == "page_desk" and Business.open_():
		if is_instance_valid(_clock): _clock.text = _wait_text()
		var g := Loc.f("%d %d %d", [Business.slot() if tab in [0, 2] else 0, Business.cars().size(), 0])
		if tab in [1, 2]: for x in Business.staff(): g += str(x.say)
		if g != _sig:
			var was := _sig
			_sig = g
			if was != "": m._rebuild()
	elif at in ["page_order", "page_papers"]:
		var q := Scrap.project(int(Scrap.data().sel))
		var w := Business.worker(int(q.uid)) if not q.is_empty() else {}
		var g := "" if w.is_empty() else str(w.say)
		if g != _sig:
			_sig = g
			m._rebuild()


func _wait_text() -> String:
	return Loc.t("Más clientes en ") + clock(Business.seconds_left()) if tab == 0 else Loc.t("Otros candidatos en ") + clock(Business.seconds_left())


# --- El mostrador ----------------------------------------------------------------------------------------------------------------
func page_desk() -> void:
	if not Business.open_():
		_opening()
		return
	if not _stage(): return
	var d := _d()
	var w := 720.0 if Kit.big() else 760.0
	var v: VBoxContainer = m._panel(w, Business.title(), "" if Kit.big() else Business.PREMISES[int(d.lv)][0])
	var f := Business.fame()
	var h := HBoxContainer.new()
	v.add_child(h)
	var a := Kit.label(stars(Business.stars()) if int(d.n) > 0 else "Sin reseñas todavía", 25, GOLD if int(d.n) > 0 else Kit.DIM, "Bold")
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(Kit.label(Loc.f("%s · %s", [Career.n_of(int(d.done), "entrega", "entregas"), Career.fmt(int(d.earned))]), 21, Kit.DIM))
	var lo := int(Business.FAME[f][1])
	var hi := int(Business.FAME[mini(f + 1, Business.FAME.size() - 1)][1])
	v.add_child(Kit.bar(Business.FAME[f][0], "" if hi == lo else Loc.f("%d de %d", [int(d.rep), hi]), 1.0 if hi == lo else float(int(d.rep) - lo) / (hi - lo)))
	var tabs := HBoxContainer.new()
	v.add_child(tabs)
	tabs.set_meta("tabs", tab)
	for i in TABS.size():
		var n := ""
		if i == 1 and Business.cars().size(): n = Loc.f(" (%d)", Business.cars().size())
		var b := Kit.button(TABS[i][1] + n, func() -> void:
			tab = i
			_sig = ""
			m._rebuild(), 20, i == tab)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.clip_text = true
		tabs.add_child(b)
	var c: VBoxContainer = m._scroll(v)
	_clock = null
	match TABS[tab][0]:
		"wait": _waiting(c)
		"here": _inside(c)
		"crew": _crew(c)
		"place": _place(c)
		"word": _word(c)
	v.add_child(Kit.button("Volver", m.back))


func _opening() -> void:
	if not _stage(): return
	var v: VBoxContainer = m._panel(640, "Abre tu taller", "Al público")
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label("La gente te trae sus coches: averías que hay que encontrar, revisiones, golpes y preparaciones de competición. Se arreglan aquí, pieza a pieza, como los del desguace.", 23)))
	c.add_child(Kit.flow(Kit.label("Cada cliente paga un presupuesto cerrado y deja su reseña. Con buena fama vienen mejores coches, y puedes contratar mecánicos que trabajan mientras corres.", 21, Kit.DIM)))
	m._gap(c, 6)
	c.add_child(Kit.label("Nombre del taller", 23, Kit.TXT, "Bold"))
	var e := _name_box(c)
	m._gap(c, 6)
	m._fact(c, Business.PREMISES[1][0], Career.fmt(int(Business.PREMISES[1][1])))
	m._fact(c, "Coches de clientes a la vez", str(Business.PREMISES[1][3]))
	c.add_child(Kit.guarded("Abrir al público", Business.cannot_grow(), func() -> void:
		Business.rename(e.text)
		if not Business.grow(): return
		Kit.sound("light_go")
		tab = 0
		m._rebuild()
		m.toast(Loc.f("%s ya está abierto", Business.title())), 28))
	v.add_child(Kit.button("Volver", m.back))


func _name_box(c: Container) -> LineEdit:
	var e := LineEdit.new()
	e.text = str(_d().name)
	e.placeholder_text = "Taller Vértice"
	e.max_length = 22
	e.custom_minimum_size = Vector2(300, 64 if Kit.big() else 50)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_font_size_override("font_size", 25)
	c.add_child(e)
	return e


# --- Clientes que esperan ----------------------------------------------------------------------------------------------------------
func _waiting(c: VBoxContainer) -> void:
	_clock = Kit.label(_wait_text(), 20, Kit.DIM)
	c.add_child(_clock)
	var b := Business.board()
	var n := 0
	for i in b.size():
		if b[i] == null: continue
		n += 1
		var k: Dictionary = b[i].client
		c.add_child(line(false, m.go.bind(page_client.bind(i, int(b[i].seed))), Loc.f("%s · %s", [k.who, VehicleSpec.peek(b[i].id).display_name()]), ("Con prisa · " if k.hurry else "") + Business.brief(b[i]), Career.fmt(int(k.pay)), Kit.OK))
	if n == 0: c.add_child(Kit.flow(Kit.label("Has atendido a todo el mundo. En un rato entrarán más.", 22, Kit.DIM)))
	if Business.cars().size() >= Business.room(): c.add_child(Kit.flow(Kit.label("No te queda sitio: entrega alguno de los coches que tienes dentro o múdate a un local mayor.", 20, Kit.ACC)))


## Lo que cuenta el cliente antes de aceptar
func page_client(i: int, sd: int) -> void:
	var b := Business.board()
	if i >= b.size() or b[i] == null or int(b[i].seed) != sd:      # ha cambiado la tanda mientras se leía
		m.back.call_deferred()
		m.toast.call_deferred("Se ha cansado de esperar")
		return
	if not _stage(): return
	var p: Dictionary = b[i]
	var k: Dictionary = p.client
	var sp := VehicleSpec.load_id(p.id)
	var v: VBoxContainer = m._panel(640, k.who, sp.display_name())
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label(Loc.f("«%s»", k.say), 26, Kit.TXT, "Bold")))
	m._gap(c, 4)
	m._fact(c, "Encargo", {"averia": "Avería", "revision": "Revisión", "golpe": "Chapa y pintura", "prep": "Preparación", "pintura": "Pintura entera", "potencia": "Más potencia"}[k.kind])
	if k.kind != "averia": c.add_child(Kit.flow(Kit.label(Business.brief(p), 21, Kit.DIM)))
	m._fact(c, "Su coche", Loc.f("%d · %s · %d.000 km", [sp.year, sp.drivetrain, roundi(float(p.km) / 1000.0)]))
	m._fact(c, "Material, a precio de nuevo", Career.fmt(int(k.mat)))
	m._fact(c, "Mano de obra", Career.fmt(int(k.lab)))
	m._fact(c, "Paga en total", Career.fmt(int(k.pay)), Kit.OK)
	if int(k.adv) > 0: m._fact(c, "Adelanta para material", Career.fmt(int(k.adv)))
	m._fact(c, "Plazo", Loc.f("%d minutos de juego%s", [roundi(float(k.time) / 60.0), ", con prisa" if k.hurry else ""]))
	v.add_child(Kit.guarded("Aceptar el encargo", Business.cannot_take(i), func() -> void:
		var u := Business.take(i)
		if u == 0: return
		Kit.sound("ui_ok")
		_sig = ""
		m.stack = [m.page_home, page_desk, m.shop.page_shop]
		m._rebuild(), 28))
	v.add_child(Kit.button("Volver", m.back))


# --- Coches que están dentro -------------------------------------------------------------------------------------------------------
func _inside(c: VBoxContainer) -> void:
	var l := Business.cars()
	if l.is_empty(): c.add_child(Kit.flow(Kit.label("No hay ningún coche de cliente. Acepta un encargo y aparecerá aquí.", 22, Kit.DIM)))
	for p in l:
		var w := Business.worker(int(p.uid))
		var ready_ := Business.left(p).is_empty()
		var t: String = "Listo para entregar" if ready_ else (Loc.f("%s · %s", [String(w.n).get_slice(" ", 0), w.say]) if not w.is_empty() else Business.brief(p))
		c.add_child(line(false, open_order.bind(int(p.uid)), Loc.f("%s · %s", [p.client.who, VehicleSpec.peek(p.id).display_name()]), t, Loc.f("%d %%", roundi(Business.progress(p) * 100.0)), Kit.OK if ready_ else Kit.ACC))
	if l.size(): c.add_child(Kit.label(Loc.f("%d de %d sitios ocupados", [l.size(), Business.room()]), 19, Kit.DIM))


func open_order(uid: int) -> void:
	Scrap.data().sel = uid
	var q := Scrap.project(uid)
	_sig = ""
	m.go(m.shop.page_shop if q.where == "llega" else page_order)


## El encargo: lo que ha pedido, lo que falta y qué se puede hacer
func page_order() -> void:
	var p := Scrap.project(int(Scrap.data().sel))
	if p.is_empty() or not p.has("client") or not m.open_stage("shop"):
		m.back.call_deferred()
		return
	var uid := int(p.uid)
	if not _stage(uid): return
	var k: Dictionary = p.client
	var w := Business.worker(uid)
	_sig = "" if w.is_empty() else str(w.say)
	var v: VBoxContainer = m._panel(660, k.who, VehicleSpec.peek(p.id).display_name())
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label(Loc.f("«%s»", k.say), 23, Kit.TXT, "Bold")))
	c.add_child(Kit.flow(Kit.label(Business.brief(p), 21, Kit.ACC)))
	var late := float(k.t) - float(k.time)
	m._fact(c, "Plazo", Loc.t("quedan ") + clock(int(-late)) if late < 0.0 else Loc.t("pasado hace ") + clock(int(late)), Kit.TXT if late < 0.0 else Kit.BAD)
	m._fact(c, "Paga", Career.fmt(int(k.pay)), Kit.OK)
	if int(k.adv) > 0: m._fact(c, "Ya ha adelantado", Career.fmt(int(k.adv)))
	m._fact(c, "Llevas gastado", Career.fmt(int(p.spent)))
	if not w.is_empty():
		c.add_child(Kit.flow(Kit.label(Loc.f("%s: %s", [w.n, w.say]), 21, Kit.OK if not w.get("stuck", false) else Kit.BAD, "Bold")))
		c.add_child(Kit.bar("Trabajo hecho", Loc.f("%d %%", roundi(Business.progress(p) * 100.0)), Business.progress(p)))
	if not Business.known(p):
		c.add_child(Kit.label("Encuentra la avería", 26, Kit.TXT, "Bold"))
		_diagnose(c, p)
	else:
		var l := Business.left(p)
		c.add_child(Kit.label("Falta" if l.size() else "Todo hecho", 26, Kit.TXT if l.size() else Kit.OK, "Bold"))
		for x in l.slice(0, 7):
			var a: String = x[1]
			var q := a.split(": ", true, 1)
			if q.size() == 2 and q[0].length() < 22: c.add_child(line(false, m.shop._go_part.bind(x[2], x[0]), q[1].left(1).to_upper() + q[1].substr(1), q[0], ""))
			else: c.add_child(line(false, m.shop._go_part.bind(x[2], x[0]), a, "", "", Kit.TXT, 50.0))
		if l.size() > 7: c.add_child(Kit.label(Loc.f("y %s más", Career.n_of(l.size() - 7, "cosa", "cosas")), 19, Kit.DIM))
	if Business.can_tell(p):
		c.add_child(Kit.flow(Kit.label(Loc.f("Has visto algo que no sabe: %s en mal estado.", Business.list(p, k.extra.keys)), 21, Kit.ACC, "Bold")))
		c.add_child(Kit.button(Loc.f("Llamar al cliente · %s más", Career.fmt(int(k.extra.pay))), func() -> void:
			var yes := Business.tell(p)
			Kit.sound("ui_ok")
			m._rebuild()
			m.toast("«Sí, arréglalo también»" if yes else "«Déjalo como está, gracias por avisar»"), 23))
	elif not k.extra.is_empty() and int(k.extra.told) == 2: c.add_child(Kit.flow(Kit.label(Loc.f("Avisado de: %s. Prefiere dejarlo.", Business.list(p, k.extra.keys)), 19, Kit.DIM)))
	if Business.known(p) and Business.left(p).is_empty():
		var r := Business.rate(p)
		c.add_child(Kit.label(stars(r.stars), 30, GOLD, "Bold"))
		for x in r.why: c.add_child(Kit.label(x if String(x).begins_with("+") else "– " + x, 20, Kit.OK if String(x).begins_with("+") else Kit.ACC))
		if not Business.washed(p): c.add_child(Kit.label("Si lo lavas antes, le gustará más", 19, Kit.DIM))
	var f := HBoxContainer.new()
	v.add_child(f)
	if Business.left(p).is_empty(): add(f, Kit.button("Entregar", _deliver, 26, true))
	add(f, Kit.button("Trabajar en él", m.go.bind(m.shop.page_work), 24, not Business.left(p).is_empty() and w.is_empty()))
	if Business.staff().size(): add(f, Kit.button("Lo hago yo" if not w.is_empty() else "Que lo haga…", func() -> void:
		if w.is_empty(): m.go(page_who)
		else:
			Business.release(w)
			m._rebuild(), 22))
	m._gap(c, 4)
	c.add_child(Kit.button("Devolvérselo sin arreglar", m.go.bind(page_return), 21))
	v.add_child(Kit.button("Volver", m.back, 21))


## Lo que se puede hacer para dar con la avería
func _diagnose(c: VBoxContainer, p: Dictionary) -> void:
	var s: ShopScene = m.stage
	var sp := VehicleSpec.peek(p.id)
	c.add_child(Kit.button("Girar la llave", func() -> void:
		m.shop.run = Scrap.start(p)
		s.crank(m.shop.run)
		m._rebuild(), 23))
	var run: Dictionary = m.shop.run
	if not run.is_empty():
		c.add_child(Kit.flow(Kit.label(run.say, 21, Kit.OK if run.ok and run.sym.is_empty() else Kit.ACC, "Bold")))
		for x in run.sym: c.add_child(Kit.flow(Kit.label("· " + x[1], 19, Kit.DIM)))
	var f := flowbox(c)
	for q in [["elevador", "Mirar por debajo"], ["vano", "Mirar bajo el capó"]]:
		add(f, Kit.button(q[1], func() -> void:
			var r := Business.look(p, q[0])
			s.go(q[0])
			_found(p, r), 22))
	for q in [["escaner", "Pasar el escáner"], ["compresimetro", "Medir la compresión"]]:
		if q[0] == "compresimetro" and sp.is_electric(): continue
		add(f, Kit.guarded(q[1], "" if Scrap.has_tool(q[0]) else q[1] + Loc.t(": te falta la herramienta"), func() -> void:
			_found(p, Scrap.scan(p, q[0]).filter(func(k: String) -> bool: return float(p.parts[k][Scrap.C]) < 0.5)), 22, false))
	c.add_child(Kit.flow(Kit.label(Loc.f("Si no aparece, está dentro: desmonta lo que sospeches y míralo. Empieza por: %s.", Scrap._low(CarParts.of(p.id)[Business.next_check(p)].n)), 20, Kit.DIM)))


func _found(p: Dictionary, bad: Array) -> void:
	SaveGame.save_game()
	Kit.sound("ui_ok")
	m._rebuild()
	m.toast("Aquí no hay nada raro" if bad.is_empty() else Loc.t("En mal estado: ") + Business.list(p, bad))


func _deliver() -> void:
	var p := Scrap.project(int(Scrap.data().sel))
	m.stage.save()
	var nm := VehicleSpec.peek(p.id).display_name()
	var r := Business.deliver(p)
	if r.is_empty(): return
	r.car = nm
	bill = r
	m.stage.sound("caja")
	Kit.sound("light_go")
	m.shop._fresh()
	m.stack = [m.page_home, page_desk, page_bill]
	m._rebuild()


func page_bill() -> void:
	if bill.is_empty() or not _stage():
		m.back.call_deferred()
		return
	var v: VBoxContainer = m._panel(600, "Entregado", bill.car)
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.label(stars(bill.stars), 46, GOLD, "Bold"))
	c.add_child(Kit.flow(Kit.label(Loc.f("«%s»", bill.text), 25, Kit.TXT, "Bold")))
	c.add_child(Kit.label("— " + String(bill.who), 20, Kit.DIM))
	for x in bill.why: c.add_child(Kit.label(x if String(x).begins_with("+") else "– " + x, 20, Kit.OK if String(x).begins_with("+") else Kit.ACC))
	m._gap(c, 6)
	m._fact(c, "Presupuesto", Career.fmt(int(bill.pay)))
	if int(bill.tip): m._fact(c, "Propina", "+" + Career.fmt(int(bill.tip)), Kit.OK)
	m._fact(c, "Piezas y material", "−" + Career.fmt(int(bill.spent)))
	if int(bill.cut): m._fact(c, "Parte del mecánico", "−" + Career.fmt(int(bill.cut)))
	m._fact(c, "Ganas", Career.fmt(int(bill.net)), Kit.OK if int(bill.net) >= 0 else Kit.BAD)
	m._fact(c, "Fama", "%+d" % int(bill.rep), Kit.OK if int(bill.rep) > 0 else Kit.BAD)
	for x in bill.get("done", []): m._fact(c, x[0], "+" + Career.fmt(int(x[1])), Kit.OK)
	if int(bill.up) >= 0: c.add_child(Kit.label(Loc.f("Fama nueva: %s", Business.FAME[int(bill.up)][0]), 26, Kit.ACC, "Black"))
	v.add_child(Kit.button("Siguiente cliente", func() -> void:
		tab = 0
		m.back(), 27, true))


func page_return() -> void:
	var p := Scrap.project(int(Scrap.data().sel))
	if p.is_empty() or not p.has("client") or not _stage(int(p.uid)):
		m.back.call_deferred()
		return
	var v: VBoxContainer = m._panel(600, "¿Devolverlo sin arreglar?", VehicleSpec.peek(p.id).display_name())
	var n := Business.harm(p)
	v.add_child(Kit.flow(Kit.label(Loc.f("%s se lo lleva como está y tu taller pierde fama.", p.client.who) + Loc.t(" Le faltan piezas o las tiene sueltas, y eso lo pagas tú." if n > 0 else ""), 23)))
	if n > 0: m._fact(v, "Daños", Career.fmt(n), Kit.BAD)
	if int(p.client.adv) > 0: m._fact(v, "Le devuelves el adelanto", Career.fmt(int(p.client.adv)))
	m._gap(v)
	v.add_child(Kit.guarded("Devolverlo", Business.cannot_give_back(p), func() -> void:
		m.stage.open({})
		if Business.give_back(p) < 0: return
		m.shop._fresh()
		tab = 0
		m.stack = [m.page_home, page_desk]
		m._rebuild()
		m.toast("Se ha llevado el coche"), 25, false))
	v.add_child(Kit.button("Volver", m.back))


# --- Equipo ------------------------------------------------------------------------------------------------------------------------
func _crew(c: VBoxContainer) -> void:
	c.add_child(Kit.label(Loc.f("%d de %d en nómina", [Business.staff().size(), Business.staff_max()]), 23, Kit.TXT, "Bold"))
	c.add_child(Kit.flow(Kit.label("No tienen sueldo: se llevan una parte de la mano de obra de lo que arreglan. Las piezas las pagas tú. Siguen trabajando mientras corres o con el juego cerrado.", 19, Kit.DIM)))
	for s in Business.staff():
		var p := Scrap.project(int(s.uid)) if int(s.uid) else {}
		c.add_child(line(false, m.go.bind(page_mate.bind(int(s.id))), Loc.f("%s · nivel %d", [s.n, int(s.lv)]), Business.SPECS[s.spec][0] if p.is_empty() else Loc.f("%s · %s", [VehicleSpec.peek(p.id).model, s.say]), "Libre" if p.is_empty() else Loc.f("%d %%", roundi(Business.progress(p) * 100.0)), Kit.OK if p.is_empty() else Kit.ACC))
	m._gap(c, 6)
	c.add_child(Kit.label("Buscan trabajo", 25, Kit.TXT, "Bold"))
	_clock = Kit.label(_wait_text(), 19, Kit.DIM)
	c.add_child(_clock)
	var l := Business.applicants()
	for i in l.size():
		if l[i] == null: continue
		var s: Dictionary = l[i]
		var h := HBoxContainer.new()
		c.add_child(h)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 0)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		a.add_child(Kit.label(Loc.f("%s · nivel %d", [s.n, int(s.lv)]), 23, Kit.TXT, "Bold"))
		a.add_child(Kit.label(Loc.f("%s · se lleva el %d %%", [Business.SPECS[s.spec][0], roundi(Business.cut_of(s) * 100.0)]), 18, Kit.DIM))
		var b := Kit.guarded(Loc.t("Contratar · ") + Career.fmt(Business.fee(s)), Business.cannot_hire(i), func() -> void:
			if not Business.hire(i): return
			Kit.sound("ui_ok")
			m._rebuild()
			m.toast(Loc.f("%s empieza hoy", s.n)), 20, false)
		b.custom_minimum_size.x = 290
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)


func _mate(id: int) -> Dictionary:
	for s in Business.staff(): if int(s.id) == id: return s
	return {}


func page_mate(id: int) -> void:
	var s := _mate(id)
	if s.is_empty() or not _stage(int(s.uid)):
		m.back.call_deferred()
		return
	var v: VBoxContainer = m._panel(600, s.n, Business.SPECS[s.spec][0])
	v.add_child(Kit.flow(Kit.label(Business.SPECS[s.spec][1] + ".", 21, Kit.DIM)))
	v.add_child(Kit.bar(Loc.f("Nivel %d", int(s.lv)), "Al máximo" if int(s.lv) >= 5 else Loc.f("%d de %d", [int(s.xp), Business.next_level(s)]), 1.0 if int(s.lv) >= 5 else float(s.xp) / Business.next_level(s)))
	m._fact(v, "Se lleva de la mano de obra", Loc.f("%d %%", roundi(Business.cut_of(s) * 100.0)))
	m._fact(v, "Coches acabados", str(int(s.jobs)))
	if int(s.uid):
		var p := Scrap.project(int(s.uid))
		m._fact(v, "Ahora", VehicleSpec.peek(p.id).display_name())
		v.add_child(Kit.flow(Kit.label(s.say, 21, Kit.OK if not s.get("stuck", false) else Kit.BAD)))
	m._gap(v)
	v.add_child(Kit.guarded("Despedir", "" if int(s.uid) == 0 else "Está con un coche: que lo acabe antes", func() -> void:
		Business.fire(s)
		m.back()
		m.toast(Loc.f("%s se marcha", s.n)), 23, false))
	v.add_child(Kit.button("Volver", m.back))


## Elegir quién se encarga del coche
func page_who() -> void:
	var p := Scrap.project(int(Scrap.data().sel))
	if p.is_empty() or not p.has("client") or not _stage(int(p.uid)):
		m.back.call_deferred()
		return
	var v: VBoxContainer = m._panel(620, "¿Quién lo hace?", VehicleSpec.peek(p.id).display_name())
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label(Loc.f("Busca la avería, pide piezas nuevas con tu dinero, las monta y deja el coche lavado. Se lleva su parte de los %s de mano de obra.", Career.fmt(int(p.client.lab))), 20, Kit.DIM)))
	for s in Business.staff():
		var q := Scrap.project(int(s.uid)) if int(s.uid) else {}
		c.add_child(line(false, func() -> void:
			if not q.is_empty():
				m.toast(Loc.f("%s está con otro coche", s.n))
				return
			Business.assign(s, p)
			_sig = ""
			Kit.sound("ui_ok")
			m.back()
			m.toast(Loc.f("%s se pone con ello", s.n)), Loc.f("%s · nivel %d", [s.n, int(s.lv)]), Business.SPECS[s.spec][0], Loc.f("%d %%", roundi(Business.cut_of(s) * 100.0)) if q.is_empty() else "Con otro coche", Kit.TXT if q.is_empty() else Kit.DIM))
	v.add_child(Kit.button("Volver", m.back))


# --- Local y reseñas --------------------------------------------------------------------------------------------------------------
func _place(c: VBoxContainer) -> void:
	c.add_child(Kit.label("Nombre del taller", 23, Kit.TXT, "Bold"))
	var e := _name_box(c)
	c.add_child(Kit.button("Cambiar el rótulo", func() -> void:
		Business.rename(e.text)
		(m.stage as ShopScene).set_sign(Business.title())
		m._rebuild()
		m.toast(Loc.t("El rótulo dice: ") + Business.title()), 22))
	m._gap(c, 4)
	var lv := int(_d().lv)
	for i in range(1, Business.PREMISES.size()):
		var x: Array = Business.PREMISES[i]
		c.add_child(Kit.label(x[0], 25, Kit.TXT if i <= lv + 1 else Kit.DIM, "Bold"))
		c.add_child(Kit.flow(Kit.label(x[5], 19, Kit.DIM)))
		if i == lv: c.add_child(Kit.label("Estás aquí", 21, Kit.OK, "Bold"))
		elif i == lv + 1: c.add_child(Kit.guarded(Loc.t("Mudarse · ") + Career.fmt(int(x[1])), Business.cannot_grow(), func() -> void:
			if not Business.grow(): return
			Kit.sound("light_go")
			m._rebuild()
			m.toast(Loc.t("Nuevo local: ") + x[0]), 24))
		m._gap(c, 4)
	c.add_child(Kit.button("Herramientas", m.go.bind(m.shop.page_tools), 22))


func _word(c: VBoxContainer) -> void:
	if (_d().rev as Array).is_empty(): c.add_child(Kit.flow(Kit.label("Aquí saldrá lo que escriban tus clientes.", 22, Kit.DIM)))
	for r in _d().rev:
		c.add_child(Kit.label(stars(float(r.st)), 23, GOLD, "Bold"))
		c.add_child(Kit.flow(Kit.label(Loc.f("«%s»", r.tx), 21)))
		c.add_child(Kit.label(Loc.f("%s · %s", [r.who, VehicleSpec.peek(r.id).display_name()]), 18, Kit.DIM))
		m._gap(c, 4)
