class_name ShopPages
extends WorkPages
## Mi taller: los coches que se están arreglando, pieza a pieza. La escena (elevador, grúa, tornillos, pistola) es ShopScene; las reglas, Scrap.
const STATIONS := [["chapa", "Chapa"], ["vano", "Vano motor"], ["elevador", "Bajos"], ["motor", "Motor"], ["interior", "Interior"]]
const TOOL_N := {"agua": "Lavar", "masilla": "Quitar bollos", "soldar": "Soldar", "lija": "Lijar", "imprimacion": "Imprimar", "pintura": "Pintar"}
const TOOL_TIP := {"agua": "Pasa el dedo o el ratón por la chapa para quitar la mugre.", "masilla": "Mantén pulsado sobre cada marca hasta sacar el bollo.", "soldar": "Mantén pulsado sobre la chapa picada para soldar un parche.",
	"lija": "Frota la chapa hasta que no quede óxido ni pintura vieja.", "imprimacion": "Da la imprimación por todo el panel lijado.", "pintura": "Pinta con pasadas suaves hasta cubrirlo."}
const QN := ["Original", "Usada", "Nueva", "Competición"]
var st := "chapa"
var part := ""
var todo := true               ## solo lo pendiente
var bulk_q := CarParts.USED
var run := {}                  ## resultado de girar la llave
var faults := []               ## lo que dijo la última ITV
var power := ""
var _list: VBoxContainer
var _card: VBoxContainer
var _head: VBoxContainer
var _bar: ProgressBar
var _lbl: Label
var _clock: Label
var _sig := ""
var _t := 0.0
var _arriving := false


func p() -> Dictionary:
	return Scrap.project(int(Scrap.data().sel))


func s3() -> ShopScene:
	return m.stage as ShopScene


## Se conecta a la escena recién creada
func hook(s: ShopScene) -> void:
	s.tapped.connect(_tapped)
	s.done.connect(_done)
	s.changed.connect(_painted)
	s.say.connect(func(t: String) -> void: m.toast(t))


## Páginas que quedan debajo de la faena: para el coche de un cliente, su encargo
func base(q: Dictionary) -> Array[Callable]:
	return [m.page_home, m.business.page_desk, m.business.page_order] if q.has("client") else [m.page_home, page_shop]


func _on_work() -> bool:
	return m.stack.size() > 0 and m.stack[-1].get_method() == "page_work"


func tick(dt: float) -> void:
	if s3() and s3().job.has("key") and is_instance_valid(_bar):
		_bar.value = s3().bolt_progress() * 100.0
		if is_instance_valid(_lbl): _lbl.text = Loc.f("Tornillo %d de %d%s", [mini(int(s3().job.i) + 1, int(s3().job.n)), int(s3().job.n), " · ¡agarrotado!" if s3().job.get("stuck", false) and s3()._hold else ""])
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	if m.stack[-1].get_method() != "page_shop" or _arriving: return
	s3().set_sign(Business.title())
	var q := p()
	if not q.is_empty() and q.where == "camino" and is_instance_valid(_clock): _clock.text = Loc.t("Llega en ") + clock(int(q.eta) - Scrap.now())
	var before: bool = not q.is_empty() and q.where == "camino"
	Scrap.arrivals()
	if before and q.where == "llega": m._rebuild()


# --- Los coches del taller -------------------------------------------------------------------------------------------------
func page_shop() -> void:
	if not m.open_stage("shop"):
		waiting("Mi taller")
		return
	Scrap.arrivals()
	var d := Scrap.data()
	var q := p()
	if not q.is_empty() and q.has("client") and q.where == "taller": q = {}      # los de los clientes se llevan desde el mostrador
	if q.is_empty() and Scrap.projects().size():
		var own := Scrap.projects().filter(func(x: Dictionary) -> bool: return not x.has("client"))
		if own.size():
			d.sel = int(own[0].uid)
			q = p()
	if not q.is_empty() and q.where == "llega":
		_arrival(q)
		return
	var v: VBoxContainer = m._panel(560, "Mi taller", "" if Kit.big() else Loc.f("%d de %d plazas ocupadas", [Scrap.bays_used(), int(d.bays)]))
	var c: VBoxContainer = m._scroll(v)
	if q.is_empty():
		s3().open({})
		s3()._view(Vector3(0, 0.9, -0.3), 0.72, 0.17, 5.2, 50.0)
		c.add_child(Kit.flow(Kit.label("El taller está vacío. Compra un coche en el desguace, desmóntalo pieza a pieza, cambia lo que no sirva, píntalo y véndelo o quédatelo.", 23, Kit.DIM)))
		c.add_child(Kit.button("Ir al desguace", _to_yard, 27, true))
	for x in Scrap.projects():
		if x.has("client"): continue
		var sp := VehicleSpec.load_id(x.id)
		var sub: String = "En la grúa" if x.where == "camino" else ("Acaba de llegar" if x.where == "llega" else ("ITV pasada" if x.itv else Loc.f("Restaurado al %d %%", roundi(total(x) * 100.0))))
		c.add_child(line(int(x.uid) == int(d.sel), func() -> void:
			d.sel = int(x.uid)
			_fresh()
			m._rebuild(), sp.display_name(), Loc.f("%s · %s", [Scrap.STORIES[x.story][0], sub]), Career.fmt(Scrap.invested(x))))
	if not q.is_empty():
		if q.where == "camino":
			s3().open({})
			s3()._view(Vector3(0, 0.9, -0.3), 0.72, 0.17, 5.2, 50.0)
			_clock = Kit.label(Loc.t("Llega en ") + clock(int(q.eta) - Scrap.now()), 28, Kit.ACC, "Bold")
			v.add_child(_clock)
			v.add_child(YardPages._paid("Que venga ya", Scrap.tow_cost(q, true) - Scrap.tow_cost(q), func() -> void:
				if Scrap.hurry(int(q.uid)): m._rebuild()))
		else:
			_load(q)
			s3().go("chapa")
			v.add_child(Kit.button("Trabajar en este coche", m.go.bind(page_work), 28, true))
	var f := HBoxContainer.new()
	v.add_child(f)
	add(f, Kit.button("Herramientas", m.go.bind(page_tools), 24))
	add(f, Kit.button(Loc.f("Almacén (%d)", d.inv.size()), m.go.bind(page_store), 24))
	v.add_child(Kit.button(Loc.t("Clientes") + (Loc.f(" (%d)", Business.cars().size()) if Business.cars().size() else "") if Business.open_() else "Abrir el taller al público", m.go.bind(m.business.page_desk), 24))
	if not q.is_empty(): v.add_child(Kit.button("Ir al desguace", _to_yard, 24))
	v.add_child(Kit.button("Volver", m.back))
	if int(d.done) > 0: v.add_child(Kit.label(Loc.f("%s · %s de ganancia", [Career.n_of(int(d.done), "coche acabado", "coches acabados"), Career.fmt(int(d.profit))]), 19, Kit.DIM))


func _to_yard() -> void:
	m.stack = [m.page_home, m.yard.page_yard]
	m._rebuild()


func _fresh() -> void:
	run = {}
	faults = []
	power = ""
	part = ""
	st = "chapa"


func _load(q: Dictionary) -> void:
	if not is_same(s3().p, q): s3().open(q)


static func total(q: Dictionary) -> float:
	if q.has("client"): return Business.progress(q)
	var t := 0.0
	for x in STATIONS: t += Scrap.share(q, x[0])
	return t / STATIONS.size()


## Llega la grúa (o el coche por su pie): se abre la persiana y entra
func _arrival(q: Dictionary) -> void:
	if not _arriving:
		_arriving = true
		_fresh()
		_load(q)
		var s := s3()
		s.arrived.connect(func() -> void:
			_arriving = false
			if m.stage == s:
				m.stack = base(q)
				if not q.has("client"): m.stack.append(page_work)
				m._rebuild()
				m.toast(VehicleSpec.peek(q.id).display_name() + Loc.t(" ya está en el taller")), CONNECT_ONE_SHOT)
		s.arrive()
	s3().frame(0.0)
	var l := Kit.label("Toca para saltar", 22, Kit.TXT)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.offset_top = -70
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.layer.add_child(l)


# --- La faena ------------------------------------------------------------------------------------------------------------------
func page_work() -> void:
	var q := p()
	if q.is_empty() or q.where != "taller" or not m.open_stage("shop"):
		m.back.call_deferred()
		return
	_load(q)
	var w := 500.0 if Kit.big() else 540.0
	var v: VBoxContainer = m._panel(w, "", "")
	_head = VBoxContainer.new()
	v.add_child(_head)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for x in STATIONS: add(g, Kit.button(x[1], _station.bind(x[0]), 21, st == x[0]))
	add(g, Kit.button("Encargo" if q.has("client") else "Papeles", m.go.bind(page_papers), 21)).set_meta("notab", true)
	for i in STATIONS.size(): if STATIONS[i][0] == st: g.set_meta("tabs", i)
	_list = m._scroll(v)
	var f := HBoxContainer.new()
	v.add_child(f)
	add(f, Kit.button("Ver todo" if todo else "Solo pendiente", func() -> void:
		todo = not todo
		m._rebuild(), 22))
	add(f, Kit.button("Por lotes", m.go.bind(page_bulk), 22))
	v.add_child(Kit.button("Volver", m.back))
	_card = m._strip(w, 260)
	if s3().station != st: s3().go(st)
	_fill()


func _station(x: String) -> void:
	if s3().busy: return
	st = x
	part = ""
	s3().go(x)
	s3().select("")
	m._rebuild()


func _go_part(x: String, k: String) -> void:
	if x == "ficha":
		m.go(page_papers)
		return
	part = k
	todo = todo and k == ""
	if st != x: s3().go(x)
	st = x
	s3().select(k)
	if _on_work(): m._rebuild()
	else:
		m.stack = base(p())
		m.stack.append(page_work)
		m._rebuild()


func _tapped(k: String) -> void:
	if not _on_work() or s3().busy: return
	var d: Dictionary = CarParts.of(p().id).get(k, {})
	if d.is_empty(): return
	part = k
	Kit.sound("ui_ok")
	if d.st != st and not (st in ["vano", "motor"] and d.eng) and st != "elevador": st = d.st
	s3().select(k)
	_fill()


## Texto y color del estado de una pieza
static func state(q: Dictionary, k: String) -> Array:
	var d: Dictionary = CarParts.of(q.id)[k]
	var a: Array = q.parts[k]
	if d.has("zone"):
		var z := Scrap.zone_state(q, d.zone)
		return [Scrap.zone_text(q, d.zone), Kit.OK if z.ok else (Kit.BAD if not z.here or z.dents > 0 or z.hole > 0.0 or z.bent else Kit.ACC)]
	if int(a[Scrap.M]) == Scrap.ST_NONE: return ["Falta", Kit.BAD]
	if int(a[Scrap.K]) == 0: return ["Sin revisar", Kit.DIM]
	var c := float(a[Scrap.C])
	return [("Fuera · " if int(a[Scrap.M]) == Scrap.ST_OFF else "") + Loc.f("%d %%", roundi(c * 100.0)), tint(c)]


static func pending(q: Dictionary, k: String) -> bool:
	if q.has("client"): return Business.pending(q, k)
	var d: Dictionary = CarParts.of(q.id)[k]
	if d.has("zone"): return not Scrap.zone_state(q, d.zone).ok
	return not Scrap.on(q, k) or int(q.parts[k][Scrap.K]) == 0 or float(q.parts[k][Scrap.C]) < 0.5


## Rehace la cabecera, la lista y la ficha sin mover lo demás
func _fill() -> void:
	if not _on_work() or not is_instance_valid(_list): return
	var q := p()
	var defs := CarParts.of(q.id)
	wipe(_head)
	var t := Kit.label(VehicleSpec.peek(q.id).display_name(), 30, Kit.TXT, "Black")
	t.clip_text = true
	_head.add_child(t)
	_head.add_child(Kit.label(Loc.f("%d %% hecho   ·   llevas %s%s", [roundi(total(q) * 100.0), Career.fmt(Scrap.invested(q)), Loc.t("   ·   paga ") + Career.fmt(int(q.client.pay)) if q.has("client") else ""]), 20, Kit.DIM))
	var nx := Scrap.next_step(q)
	var lb := Kit.list_button(false, func() -> void:
		if nx[1] == st and nx[2] == part: m.toast(nx[0])      # ya se está en ello
		else: _go_part(nx[1], nx[2]), 62.0)
	var nl := Kit.flow(Kit.label(nx[0], 19, Kit.ACC, "Bold"))
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nl.max_lines_visible = 2
	lb[1].add_child(nl)
	_head.add_child(lb[0])
	wipe(_list)
	if st == "motor": _engine_buttons(q)
	var n := 0
	for k in q.parts:
		if defs[k].st != st or (todo and k != part and not pending(q, k)): continue
		var s := state(q, k)
		_list.add_child(line(k == part, func() -> void:
			part = k
			s3().select(k)
			_fill(), _brief(defs[k].n), "", s[0], s[1], 56.0 if not Kit.big() else 64.0))
		n += 1
	if n == 0: _list.add_child(Kit.flow(Kit.label("Aquí no queda nada pendiente.", 22, Kit.OK)))
	_fill_card()


## Nombre recortado para la lista: «delantera izquierda» no cabe
static func _brief(t: String) -> String:
	if t.length() < 26: return t
	t = Loc.t(t).replace(Loc.t("Amortiguador y muelle"), Loc.t("Amortiguador"))
	for q in [["delantera izquierda", "del. izq."], ["delantera derecha", "del. der."], ["trasera izquierda", "tras. izq."], ["trasera derecha", "tras. der."], ["delantero izquierdo", "del. izq."], ["delantero derecho", "del. der."], ["trasero izquierdo", "tras. izq."], ["trasero derecho", "tras. der."]]:
		t = t.replace(Loc.t(q[0]), Loc.t(q[1]))
	return t


func _engine_buttons(q: Dictionary) -> void:
	if q.engine == "coche":
		var ch := Scrap.engine_chain(q)
		_list.add_child(Kit.button(Loc.t("Sacar el motor") + (Loc.f(" (antes, %d piezas)", (ch.size() - 1)) if ch.size() > 1 else ""), func() -> void: s3().quick(Scrap.engine_chain(p()), false), 23, true))
	else:
		_list.add_child(Kit.button("Girar el motor en el soporte", func() -> void: s3().flip(), 22))
		var why := Scrap.cannot_drop_engine(q)
		_list.add_child(Kit.guarded("Meter el motor en el coche", why, func() -> void: s3().drop_engine_ui(), 23))


## Ficha de la pieza elegida, con todo lo que se le puede hacer
func _fill_card() -> void:
	_card_body()
	_reframe.call_deferred()


## Centra el coche en el hueco que dejan la lista y la ficha
func _reframe() -> void:
	if not _on_work() or not is_instance_valid(_card) or s3() == null: return
	var pn: Control = _card.get_parent()
	s3().frame(s3().shift, (pn.get_combined_minimum_size().y + m.margin()) / maxf(1.0, m.size.y))


func _card_body() -> void:
	wipe(_card)
	_bar = null
	_lbl = null
	var q := p()
	var s := s3()
	if s.job.has("key"):
		_job_card()
		return
	if part == "" or not q.parts.has(part):
		_card.add_child(Kit.flow(Kit.label("Toca una pieza del coche o elígela en la lista.", 22, Kit.DIM)))
		if st == "chapa": _tools(q)
		return
	var d: Dictionary = CarParts.of(q.id)[part]
	var a: Array = q.parts[part]
	var h := HBoxContainer.new()
	_card.add_child(h)
	var nm := Kit.label(d.n, 28, Kit.TXT, "Black")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	h.add_child(nm)
	var stt := state(q, part)
	h.add_child(Kit.label(stt[0] + ("" if d.has("zone") or int(a[Scrap.M]) == Scrap.ST_NONE or int(a[Scrap.K]) == 0 else " · " + QN[int(a[Scrap.Q])]), 22, stt[1], "Bold"))
	var f: HFlowContainer = null
	if d.has("zone"):
		f = _tools(q)
		if s.tool != "": return      # con la herramienta en la mano, la ficha se encoge y deja ver la chapa
	if f == null: f = flowbox(_card)
	var up := Scrap.on(q, part)
	var off := int(a[Scrap.M]) == Scrap.ST_OFF
	if up and not d.get("weld", false):
		var why := Scrap.cannot_remove(q, part)
		if why == "":
			add(f, Kit.button("Quitar", _begin.bind(false), 24, not d.has("zone")))
			add(f, Kit.button("Que la quite el ayudante", _quick.bind([part], false), 22))
		else:
			var ch := Scrap.chain_off(q, part)
			_card.add_child(Kit.label(why, 20, Color(1.0, 0.62, 0.45)))
			_card.move_child(_card.get_child(-1), f.get_index())
			add(f, Kit.button(Loc.f("Quitar lo que estorba (%d) y esta", (ch.size() - 1)), _quick.bind(ch, false), 23, true))
	elif off:
		var why := Scrap.cannot_mount(q, part)
		if why == "":
			add(f, Kit.button("Montar", _begin.bind(true), 24, true))
			add(f, Kit.button("Que la monte el ayudante", _quick.bind([part], true), 22))
		else:
			var ch := Scrap.chain_on(q, part)
			_card.add_child(Kit.label(why, 20, Color(1.0, 0.62, 0.45)))
			_card.move_child(_card.get_child(-1), f.get_index())
			if ch.miss.is_empty() and ch.keys.size() > 1: add(f, Kit.button(Loc.f("Montar lo de antes (%d) y esta", (ch.keys.size() - 1)), _quick.bind(ch.keys, true), 23, true))
	if not d.has("zone") and int(a[Scrap.M]) != Scrap.ST_NONE and int(a[Scrap.K]) == 1 and Scrap.can_fix(q.id, part, float(a[Scrap.C])):
		var n := Scrap.fix_cost(q.id, part, float(a[Scrap.C]))
		var why := ""
		if d.eng and up and Scrap.cannot_remove(q, part) != "" and not part in ["bloque", "caja"]: why = d.fix + Loc.t(": hay que llegar a la pieza")
		elif Career.free_money() < n: why = Loc.f("%s: te faltan %s", [d.fix, Career.fmt(n - Career.free_money())])
		add(f, Kit.guarded(Loc.f("%s · %s", [d.fix, Career.fmt(n)]), why, func() -> void:
			if Scrap.repair(q, part):
				s.sound("martillo" if d.has("zone") else "encaje")
				s.refresh()
				_fill(), 23, false))
	if not up and not d.get("weld", false):
		for qn in ([CarParts.USED, CarParts.NEW, CarParts.RACE] if d.race else [CarParts.USED, CarParts.NEW]):
			var n := CarParts.price(q.id, part, qn)
			add(f, Kit.guarded(Loc.f("%s · %s", [QN[qn], Career.fmt(n)]), "" if Career.free_money() >= n else Loc.f("%s · te faltan %s", [QN[qn], Career.fmt(n - Career.free_money())]), _buy.bind(qn), 23, int(a[Scrap.M]) == Scrap.ST_NONE and qn == CarParts.NEW))
		var inv: Array = Scrap.data().inv
		for i in inv.size():
			if inv[i].k == part and CarParts.fits(part, inv[i].id, q.id): add(f, Kit.button(Loc.f("Del almacén: %d %%", roundi(float(inv[i].c) * 100.0)), func() -> void:
				if Scrap.take(q, i):
					s.sound("pieza")
					s.refresh()
					_fill(), 23))
	if f.get_child_count() == 0: f.queue_free()


func _buy(qn: int) -> void:
	if not Scrap.buy_part(p(), part, qn): return
	s3().sound("caja")
	s3().refresh()
	_fill()


func _begin(on: bool) -> void:
	s3().begin(part, on)
	_fill()


func _quick(ks: Array, on: bool) -> void:
	if s3().busy: return
	s3().quick(ks, on)


func stop_job() -> void:
	s3().cancel()
	_fill()


## Mientras se aflojan o se aprietan los tornillos
func _job_card() -> void:
	var j: Dictionary = s3().job
	var h := HBoxContainer.new()
	_card.add_child(h)
	var nm := Kit.label(CarParts.of(p().id)[j.key].n, 28, Kit.TXT, "Black")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	h.add_child(nm)
	_lbl = Kit.label("", 22, Kit.ACC, "Bold")
	h.add_child(_lbl)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 12
	_card.add_child(_bar)
	var f := HBoxContainer.new()
	_card.add_child(f)
	var b := add(f, Kit.button("Mantén pulsado para apretar" if j.on else "Mantén pulsado para aflojar", Callable(self, "_noop"), 26, true))
	b.custom_minimum_size.y = 84
	b.button_down.connect(func() -> void: if s3(): s3().hold(true))
	b.button_up.connect(func() -> void: if s3(): s3().hold(false))
	add(f, Kit.button("Dejarlo", stop_job, 24), false)


func _noop() -> void:
	pass


func _done(k: String, res: Dictionary) -> void:
	if res.has("find"): m.toast(Loc.f("¡Mira lo que había! %s: +%s", [res.find[0], Career.fmt(int(res.find[1]))]))
	SaveGame.save_game()
	if k != "" and s3() and s3().busy: return
	_fill()
	if res.has("find") and _on_work(): m._rebuild()


# --- Chapa y pintura --------------------------------------------------------------------------------------------------------------
func _tools(q: Dictionary) -> HFlowContainer:
	var s := s3()
	var z := int(part.substr(1)) if part.begins_with("z") else 0
	var zs: Array = [z] if z > 0 else range(1, 15).filter(func(i: int) -> bool: return q.parts.has("z%d" % i))
	var need := {}
	for i in zs:
		var e := Scrap.zone_state(q, i)
		if not e.here: continue
		if not e.steps[0]: need.agua = 1
		if e.dents > 0: need.masilla = 1
		if e.hole > 0.0: need.soldar = 1
		if e.paint and not e.steps[1]: need.lija = 1
		if e.paint and not e.steps[2]: need.imprimacion = 1
		if e.paint and not e.steps[3]: need.pintura = 1
	if z > 0:
		var e := Scrap.zone_state(q, z)
		if e.here and e.paint:
			var g := HBoxContainer.new()
			g.add_theme_constant_override("separation", 14)
			_card.add_child(g)
			for i in 4:
				if e.base == 1 and i in [1, 2]: continue
				var f: float = e.cov[i]
				g.add_child(Kit.expand(Kit.bar(["Lavado", "Lijado", "Imprimación", "Pintura"][i], Loc.f("%d %%", roundi(minf(1.0, f / 0.9) * 100.0)), f / 0.9, Kit.OK if f >= 0.9 else Kit.ACC)))
	var fl := flowbox(_card)
	for t: String in TOOL_N:
		if not need.has(t): continue
		if t == "soldar" and not Scrap.has_tool("soldadora"):
			add(fl, Kit.guarded("", "Soldar: te falta la soldadora", Callable(self, "_noop"), 21, false))
			continue
		add(fl, Kit.button(TOOL_N[t], func() -> void:
			s.set_tool("" if s.tool == t else t)
			_fill_card(), 23, s.tool == t))
	if s.tool != "":
		_card.add_child(Kit.label(TOOL_TIP[s.tool], 19, Kit.DIM))
		add(fl, Kit.button("Soltar", func() -> void:
			s.set_tool("")
			_fill_card(), 23))
		return fl
	if z > 0:
		var e := Scrap.zone_state(q, z)
		if not q.aligned: add(fl, _align_button(q))
		if e.here and not e.ok and not e.bent:
			var n := Scrap.pro_cost(q, z)
			add(fl, Kit.guarded(Loc.f("Que lo haga el chapista · %s", Career.fmt(n)), "" if Career.free_money() >= n else Loc.f("Chapista: te faltan %s", Career.fmt(n - Career.free_money())), func() -> void:
				if Scrap.pro_zone(q, z):
					s.set_tool("")
					s.wreck.fill(z, 15)
					s.sound("martillo")
					s.refresh()
					_fill(), 22, false))
	elif not q.aligned: add(fl, _align_button(q))
	if not q.has("client") and (z == 0 or Scrap.zone_state(q, z).paint): add(fl, Kit.button("Color", m.go.bind(page_color), 22))
	return fl


func _align_button(q: Dictionary) -> Button:
	var n := 0 if Scrap.has_tool("bancada") else Scrap.align_cost(q)
	return Kit.guarded(Loc.t("Enderezar el chasis") + (" · " + Career.fmt(n) if n else ""), "" if Career.free_money() >= n else Loc.t("Enderezar: te faltan ") + Career.fmt(n - Career.free_money()), func() -> void:
		if Scrap.align(q):
			s3().sound("prensa")
			s3().refresh()
			_fill(), 23)


## Avanza la pintura: se actualizan las barras y, si cambia algo de fondo, la lista
func _painted() -> void:
	if not _on_work(): return
	var q := p()
	var sig := ""
	for z in range(1, 15):
		if not q.parts.has("z%d" % z): continue
		var e := Scrap.zone_state(q, z)
		sig += "%d%d%s%s" % [e.dents, int(e.hole > 0.0), e.steps, e.ok]
	if sig != _sig:
		_sig = sig
		SaveGame.save_game()
		_fill()
	elif part.begins_with("z"): _fill_card()


func page_color() -> void:
	var q := p()
	if q.is_empty() or not m.open_stage("shop"):
		m.back.call_deferred()
		return
	var v: VBoxContainer = m._panel(620, "Color", "" if Kit.big() else "Si no es el suyo habrá que pintarlo entero, no solo lo dañado.")
	var c: VBoxContainer = m._scroll(v)
	m.swatches(c, int(q.paint), func(i: int) -> String: return "el que llevaba" if i == int(q.old_paint) else "cambio de color", func(i: int) -> void:
		Scrap.set_paint(q, i)
		s3().refresh()
		SaveGame.save_game())
	v.add_child(Kit.button("Volver", m.back))


# --- Por lotes: comprar, desmontar y montar muchas piezas ---------------------------------------------------------------------------
func page_bulk() -> void:
	var q := p()
	if q.is_empty() or not m.open_stage("shop"):
		m.back.call_deferred()
		return
	var nm := ""
	for x in STATIONS: if x[0] == st: nm = x[1]
	var v: VBoxContainer = m._panel(600, "Por lotes", nm)
	var c: VBoxContainer = m._scroll(v)
	var off := Scrap.bad_off(q, st)
	c.add_child(Kit.flow(Kit.label("El ayudante desmonta todo lo que se sabe que está mal en este puesto, con lo que estorbe.", 20, Kit.DIM)))
	c.add_child(Kit.guarded(Loc.f("Desmontar lo malo (%d piezas)", off.size()), "" if off.size() else "Nada malo montado a la vista", func() -> void: _bulk(off, false), 24, false))
	m._gap(c, 10)
	var buy := Scrap.to_order(q)
	c.add_child(Kit.flow(Kit.label("Pide de una vez todas las piezas que faltan o que están desmontadas y no sirven, de todo el coche.", 20, Kit.DIM)))
	c.add_child(Kit.row("Calidad", Kit.option(["Usadas", "Nuevas", "Competición (donde haya)"], bulk_q - 1, func(i: int) -> void:
		bulk_q = i + 1
		m._rebuild(), 300)))
	var n := Scrap.order_cost(q, buy, bulk_q)
	c.add_child(Kit.guarded(Loc.f("Pedir %d piezas · %s", [buy.size(), Career.fmt(n)]), "No hay nada que pedir" if buy.is_empty() else (Loc.t("Te faltan ") + Career.fmt(n - Career.free_money()) if Career.free_money() < n else ""), func() -> void:
		var k := Scrap.order(q, buy, bulk_q)
		s3().sound("caja")
		s3().refresh()
		m._rebuild()
		m.toast(Loc.f("%d piezas en la bandeja", k)), 24, false))
	m._gap(c, 10)
	var on := Scrap.ready_on(q, st)
	c.add_child(Kit.flow(Kit.label("Y monta en orden todo lo que ya está en condiciones para este puesto.", 20, Kit.DIM)))
	c.add_child(Kit.guarded(Loc.f("Montar lo que está listo (%d piezas)", on.size()), "" if on.size() else "No hay piezas listas para montar", func() -> void: _bulk(on, true), 24, false))
	if st == "motor":
		if q.engine == "coche": c.add_child(Kit.button("Sacar el motor", func() -> void: _bulk(Scrap.engine_chain(p()), false), 24))
		else: c.add_child(Kit.guarded("Meter el motor", Scrap.cannot_drop_engine(q), func() -> void: _bulk(["#motor"], true), 24, false))
	v.add_child(Kit.button("Volver", m.back))


func _bulk(ks: Array, on: bool) -> void:
	m.back()
	_quick(ks, on)


# --- Papeles: diagnosis, prueba, ITV y venta --------------------------------------------------------------------------------------------
func page_papers() -> void:
	var q := p()
	if q.is_empty() or q.where != "taller" or not m.open_stage("shop"):
		m.back.call_deferred()
		return
	if q.has("client"):
		m.business.page_order()
		return
	_load(q)
	if s3().station != "chapa": s3().go("chapa")
	var sp := VehicleSpec.load_id(q.id)
	var v: VBoxContainer = m._panel(620, "Papeles", sp.display_name())
	var c: VBoxContainer = m._scroll(v)
	var ql := Scrap.quality(q)
	var val := Scrap.market(q, ql)
	m._fact(c, "Pagado por el coche", Career.fmt(int(q.paid)))
	m._fact(c, "Grúa, piezas y material", Career.fmt(int(q.spent)))
	m._fact(c, "Conservación", Loc.f("%d %%", roundi(ql * 100.0)), tint(ql))
	m._fact(c, "Valdría con la ITV, sobre", Career.fmt(val), Kit.OK if val > Scrap.invested(q) else Kit.ACC)
	c.add_child(Kit.label("Diagnosis", 27, Kit.TXT, "Bold"))
	c.add_child(Kit.button("Girar la llave", func() -> void:
		run = Scrap.start(q)
		s3().crank(run)
		m._rebuild(), 24))
	if not run.is_empty():
		c.add_child(Kit.flow(Kit.label(run.say, 22, Kit.OK if run.ok and run.sym.is_empty() else Kit.ACC, "Bold")))
		for x in run.sym: c.add_child(Kit.flow(Kit.label("· " + x[1], 20, Kit.DIM)))
	for x in [["escaner", "Pasar el escáner"], ["compresimetro", "Medir la compresión"]]:
		if x[0] == "compresimetro" and sp.is_electric(): continue
		c.add_child(Kit.guarded(x[1], "" if Scrap.has_tool(x[0]) else Loc.f("%s: te falta la herramienta", x[1]), func() -> void:
			var r := Scrap.scan(q, x[0])
			SaveGame.save_game()
			var bad := r.filter(func(k: String) -> bool: return float(q.parts[k][Scrap.C]) < 0.5)
			m._rebuild()
			m.toast("Nada nuevo: esas piezas ya estaban revisadas" if r.is_empty() else (Loc.f("%d piezas medidas, todas bien", r.size()) if bad.is_empty() else Loc.f("%d piezas medidas: %d están mal", [r.size(), bad.size()]))), 24, false))
	c.add_child(Kit.guarded("Medir la potencia", "" if Scrap.has_tool("banco") and Scrap.start(q).ok else ("Medir la potencia: te falta el banco" if not Scrap.has_tool("banco") else "Medir la potencia: el motor no arranca"), func() -> void:
		var t := Perf.tuned(q.id, Scrap.tune(q))
		power = Loc.f("%d CV en el banco, de %d que daba nuevo", [roundi(t.peak_power().x * Scrap.power_factor(q)), roundi(sp.peak_power().x)])
		s3().crank(Scrap.start(q))
		m._rebuild(), 24, false))
	if power != "": c.add_child(Kit.flow(Kit.label(power, 22, Kit.ACC, "Bold")))
	var tb := Kit.guarded("Probarlo en el circuito", _short("Probarlo", Scrap.cannot_test(q)), _test, 24, false)
	tb.set_meta("starts", true)
	c.add_child(tb)
	c.add_child(Kit.label("ITV y venta", 27, Kit.TXT, "Bold"))
	if q.itv:
		c.add_child(Kit.label("ITV pasada", 23, Kit.OK, "Bold"))
		c.add_child(Kit.guarded("Matricularlo: a mi garaje", Scrap.cannot_register(q), _register, 26))
		c.add_child(Kit.button("Subastarlo", m.go.bind(page_sell), 25))
	else:
		c.add_child(Kit.guarded(Loc.f("Pasar la ITV · %s", Career.fmt(Scrap.ITV_COST)), "" if Career.money() >= Scrap.ITV_COST else "ITV: no te llega para la tasa", func() -> void:
			var r := Scrap.itv(q)
			faults = r.faults
			s3().sound("encaje" if r.ok else "clac")
			m._rebuild()
			m.toast("¡ITV pasada!" if r.ok else Loc.f("ITV desfavorable: %d defectos", r.faults.size())), 25))
		if faults.size():
			c.add_child(Kit.label(Loc.f("Defectos: %d", faults.size()), 22, Kit.BAD, "Bold"))
			for x in faults:
				var stn: String = CarParts.of(q.id)[x[0]].st if x[0] != "" else ("motor" if "arranca" in String(x[1]) else "chapa")
				c.add_child(line(false, _go_part.bind(stn, x[0]), x[1], "", "", Kit.TXT, 52.0))
	c.add_child(Kit.label("Deshacerse de él", 27, Kit.TXT, "Bold"))
	c.add_child(Kit.button(Loc.f("Venderlo como está · %s", Career.fmt(Scrap.as_is(q))), m.go.bind(page_sure.bind("as_is")), 23))
	c.add_child(Kit.button(Loc.f("A la prensa · %s", Career.fmt(Scrap.crush_value(q))), m.go.bind(page_sure.bind("press")), 23))
	v.add_child(Kit.button("Volver", m.back))


static func _short(t: String, why: String) -> String:
	return "" if why == "" else Loc.f("%s: %s", [t, Scrap._low(why)])


func _test() -> void:
	var q := p()
	s3().save()
	m.trial_from = "#taller"
	var cfg := Game.default_config()
	cfg.merge({"mode": RaceSession.Mode.TIME_TRIAL, "vehicle": q.id, "look": Look.of(int(q.old_paint)), "uid": 0, "trial": true, "weather": 0, "hour": 12.0, "tune": Scrap.tune(q), "wreck": q}, true)
	m.start(cfg)


func _register() -> void:
	var q := p()
	var nm := VehicleSpec.peek(q.id).display_name()
	var u := Scrap.register(q)
	if u == 0: return
	_fresh()
	Kit.sound("light_go")
	m.garage.sel = u
	m.stack = [m.page_home, m.garage.page_garage]
	m._rebuild()
	m.toast(nm + Loc.t(" restaurado: ya está en tu garaje"))


func page_sell() -> void:
	var q := p()
	if q.is_empty() or not q.itv or not m.open_stage("shop"):
		m.back.call_deferred()
		return
	var v: VBoxContainer = m._panel(620, "Subasta", "Las pujas cambian cada 5 minutos")
	var c: VBoxContainer = m._scroll(v)
	m._fact(c, "Has puesto", Career.fmt(Scrap.invested(q)))
	var bs := Scrap.bids(q)
	for i in bs.size():
		var g: int = int(bs[i].n) - Scrap.invested(q)
		c.add_child(Kit.label(bs[i].who, 24, Kit.TXT, "Bold"))
		c.add_child(Kit.button(Loc.f("Vender por %s (%s%s)", [Career.fmt(int(bs[i].n)), "+" if g >= 0 else "−", Career.fmt(absi(g))]), func() -> void:
			var nm := VehicleSpec.peek(q.id).display_name()
			var n := Scrap.sell_restored(q, i)
			if n == 0: return
			Kit.sound("light_go")
			_fresh()
			m.stack = [m.page_home, page_shop]
			m._rebuild()
			m.toast(Loc.f("%s vendido por %s", [nm, Career.fmt(n)])), 25, i == 0))
		m._gap(c, 6)
	v.add_child(Kit.button("Volver", m.back))


func page_sure(what: String) -> void:
	var q := p()
	if q.is_empty() or not m.open_stage("shop"):
		m.back.call_deferred()
		return
	var press := what == "press"
	var n := Scrap.crush_value(q) if press else Scrap.as_is(q)
	var v: VBoxContainer = m._panel(600, "¿Seguro?", VehicleSpec.peek(q.id).display_name())
	v.add_child(Kit.flow(Kit.label(Loc.t("Se convierte en un cubo de chatarra. Las piezas que estén desmontadas se quedan en tu almacén." if press else "Se va tal y como está, con todas sus piezas, a otro que lo termine.") + Loc.t(" No se puede deshacer."), 23)))
	m._fact(v, "Has puesto", Career.fmt(Scrap.invested(q)))
	m._fact(v, "Te dan", Career.fmt(n))
	m._gap(v)
	v.add_child(Kit.button("A la prensa" if press else "Venderlo como está", func() -> void:
		s3().open({})
		if press: Scrap.to_press(q)
		else: Scrap.sell_as_is(q)
		_fresh()
		m.stack = [m.page_home, page_shop]
		m._rebuild()
		s3().sound("prensa" if press else "caja")
		m.toast(Loc.t("Cobrados ") + Career.fmt(n)), 27, true))
	v.add_child(Kit.button("Volver", m.back))


# --- Herramientas, plazas y almacén ------------------------------------------------------------------------------------------------------
func page_tools() -> void:
	if not m.open_stage("shop"):
		waiting("Herramientas")
		return
	var v: VBoxContainer = m._panel(680, "Herramientas")
	var c: VBoxContainer = m._scroll(v)
	var add_row := func(t: String, sub: String, b: Control) -> void:
		var h := HBoxContainer.new()
		c.add_child(h)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 0)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		a.add_child(Kit.label(t, 24, Kit.TXT, "Bold"))
		a.add_child(Kit.flow(Kit.label(sub, 18, Kit.DIM)))
		b.custom_minimum_size.x = 190
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	var bays := int(Scrap.data().bays)
	var bp := Scrap.bay_price()
	s3().set_sign(Business.title())
	add_row.call(Loc.f("Plazas del taller: %d de %d", [bays, Scrap.BAYS.size()]), "Cada plaza te deja arreglar un coche más a la vez", Kit.label("Al máximo", 22, Kit.OK, "Bold") if bp <= 0 else Kit.guarded(Career.fmt(bp), "" if Career.free_money() >= bp else Career.fmt(bp), func() -> void:
		if Scrap.buy_bay():
			m._rebuild()
			m.toast("Taller ampliado"), 23))
	for t in Scrap.TOOLS:
		var x: Array = Scrap.TOOLS[t]
		add_row.call(x[0], x[2], Kit.label("La tienes", 22, Kit.OK, "Bold") if Scrap.has_tool(t) else Kit.guarded(Career.fmt(x[1]), "" if Career.free_money() >= int(x[1]) else Career.fmt(x[1]), func() -> void:
			if Scrap.buy_tool(t):
				m._rebuild()
				m.toast(x[0] + Loc.t(" en el taller")), 23))
	v.add_child(Kit.button("Volver", m.back))


func page_store() -> void:
	if not m.open_stage("shop"):
		waiting("Almacén")
		return
	var inv: Array = Scrap.data().inv
	var v: VBoxContainer = m._panel(700, "Almacén", "Piezas que te han sobrado o que compraste sueltas")
	var c: VBoxContainer = m._scroll(v)
	if inv.is_empty(): c.add_child(Kit.flow(Kit.label("Está vacío. Aquí van las piezas viejas que cambies: puedes venderlas o montarlas en otro coche.", 22, Kit.DIM)))
	for i in inv.size():
		var x: Dictionary = inv[i]
		var h := HBoxContainer.new()
		c.add_child(h)
		var a := VBoxContainer.new()
		a.add_theme_constant_override("separation", 0)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		var nm := Kit.label(CarParts.of(x.id)[x.k].n, 23, Kit.TXT, "Bold")
		nm.clip_text = true
		a.add_child(nm)
		var su := Kit.label(Loc.f("De un %s · %s", [VehicleSpec.peek(x.id).display_name(), Loc.low(QN[int(x.q)])]), 18, Kit.DIM)
		su.clip_text = true
		a.add_child(su)
		var q := Kit.label(Loc.f("%d %%", roundi(float(x.c) * 100.0)), 22, tint(float(x.c)), "Bold")
		q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(q)
		var b := Kit.button(Loc.t("Vender · ") + Career.fmt(Scrap.scrap_value(x)), func() -> void:
			Scrap.sell_part(i)
			m._rebuild(), 21)
		b.custom_minimum_size.x = 190
		h.add_child(b)
	var junk := inv.filter(func(x: Dictionary) -> bool: return float(x.c) < 0.5)
	if junk.size(): v.add_child(Kit.button(Loc.f("Vender la chatarra (%d piezas) · %s", [junk.size(), Career.fmt(junk.reduce(func(t: int, x: Dictionary) -> int: return t + Scrap.scrap_value(x), 0))]), func() -> void:
		var n := Scrap.sell_junk()
		m._rebuild()
		m.toast(Loc.t("Chatarra vendida: +") + Career.fmt(n)), 24))
	v.add_child(Kit.button("Volver", m.back))
