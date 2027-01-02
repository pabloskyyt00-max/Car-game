class_name AuctionPages
extends WorkPages
## Subastas: los ocho lotes de la sesión, la ficha de cada uno, la puja en vivo, el recibo y sacar a la tarima un coche tuyo.
var sel := 0
var mine := 0                 ## tu coche elegido para vender
var res := 1                  ## con qué reserva
var live: Bidding             ## la puja en marcha
var end := {}                 ## cómo acabó la última
var _ed := -1
var _clock: Label
var _t := 0.0
var _w := {}                  ## lo que cambia en la página de la puja
var _feed: Array[String] = []
var _asked := false
var _hail := false


func hall() -> AuctionScene: return m.stage as AuctionScene


func tick(dt: float) -> void:
	if live and _top() == "page_live":
		_live_tick(dt)
		return
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	if is_instance_valid(_clock): _clock.text = Loc.t("Acaba en ") + clock(Auction.left())
	if _ed < 0 or _ed == Auction.edition() or _top() == "page_result": return
	_ed = Auction.edition()
	while m.stack.size() > 1 and _top() == "page_lot": m.stack.pop_back()
	sel = 0
	m._rebuild()
	m.toast(Loc.t("Empieza otra sesión: ") + Auction.SALES[Auction.sale_of(_ed)][0])


func _top() -> String: return "" if m.stack.is_empty() else String(m.stack[-1].get_method())


## Si te has ido a media puja, el lote se resuelve sin ti
func _settle() -> void:
	if live == null: return
	if not live.over(): live.rush()
	_close()
	if not end.is_empty() and end.say != "": m.toast(end.say)


# --- La sesión --------------------------------------------------------------------------------------------------------------
func page_hall() -> void:
	if not m.open_stage("auction"):
		waiting("Subastas")
		return
	_settle()
	_ed = Auction.edition()
	var sale: Array = Auction.SALES[Auction.sale_of(_ed)]
	var v: VBoxContainer = m._panel(600, "Subastas", sale[0])
	var h := HBoxContainer.new()
	v.add_child(h)
	_clock = Kit.label(Loc.t("Acaba en ") + clock(Auction.left()), 23, Kit.ACC, "Bold")
	_clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_clock)
	h.add_child(Kit.label(Loc.f("%d de %d plazas", [Career.taken(), int(SaveGame.data.slots)]), 20, Kit.DIM))
	v.add_child(Kit.flow(Kit.label(sale[1], 20, Kit.DIM)))
	var c: VBoxContainer = m._scroll(v)
	var l := Auction.lots()
	sel = clampi(sel, 0, l.size() - 1)
	var strip: VBoxContainer = m._strip(600, 292)
	var rows := {}
	for o in l:
		var i: int = o.i
		var g := Auction.gone(i)
		var sub := Loc.f("Lote %d · de %s a %s", [i + 1, _n(o.est[0]), _n(o.est[1])])
		var right := Loc.f("Sale en %s", _n(o.start))
		var col := Kit.TXT if Career.money() >= Auction.total(int(o.est[0])) else Kit.DIM
		if g.size():
			right = "Tuyo" if g[0] == "" else ("Sin vender" if int(g[1]) == 0 else _n(g[1]))
			sub = Loc.f("Lote %d · %s", [i + 1, Loc.f("te lo llevaste por %s", _n(g[1])) if g[0] == "" else ("no llegó a la reserva" if int(g[1]) == 0 else Loc.t("para ") + String(g[0]))])
			col = Kit.OK if g[0] == "" else Kit.DIM
		rows[i] = line(sel == i, func() -> void:
			sel = i
			for q in rows: Kit.mark(rows[q], q == sel)
			_strip_fill(strip), VehicleSpec.peek(o.car.id).display_name(), sub, right, col)
		c.add_child(rows[i])
	v.add_child(Kit.guarded("Vender un coche mío", "Ya has vendido uno en esta sesión" if Auction.state().mine else ("No tienes coches que vender" if Career.garage().is_empty() else ""), m.go.bind(page_consign), 25, false))
	v.add_child(Kit.button("Volver", m.back))
	_strip_fill(strip)
	if not _hail:
		_hail = true
		hall().say(["buenas"])


static func _n(n: Variant) -> String: return Career.fmt(int(n))


func lot() -> Dictionary: return Auction.lots()[sel]


func _show(o: Dictionary) -> void:
	hall().show_lot(o)
	var g: Array = Auction.gone(o.i) if int(o.i) >= 0 else []
	hall().board(Loc.f("LOTE %d · %s", [int(o.i) + 1, Loc.up(VehicleSpec.peek(o.car.id).display_name())]), _n(o.start) if g.is_empty() else (_n(g[1]) if int(g[1]) > 0 else "RETIRADO"),
		"Precio de salida" if g.is_empty() else ("Adjudicado" if int(g[1]) > 0 else "No llegó a la reserva"))


func _strip_fill(v: VBoxContainer) -> void:
	wipe(v)
	var o := lot()
	_show(o)
	var sp := VehicleSpec.load_id(o.car.id)
	var h := HBoxContainer.new()
	v.add_child(h)
	var nm := Kit.label(sp.display_name(), 32, Kit.TXT, "Black")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	h.add_child(nm)
	h.add_child(Kit.badge(Perf.index(Career.spec_of(o.car), m.track_ref), 22))
	v.add_child(Kit.flow(Kit.label(o.text, 21)))
	v.add_child(Kit.label(Loc.f("%d · %s · %d CV · %s km", [sp.year, sp.category, roundi(Career.spec_of(o.car).peak_power().x), YardPages._thousands(int(o.car.km))]), 19, Kit.DIM))
	v.add_child(Kit.label(Loc.f("Estimación: %s – %s   ·   Nuevo, de serie: %s", [_n(o.est[0]), _n(o.est[1]), _n(sp.price)]), 19, Kit.DIM))
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 10)
	v.add_child(b)
	add(b, Kit.button("Folleto", m.go.bind(page_lot), 25))
	add(b, Kit.guarded("Entrar a pujar", Auction.cannot_enter(o), _enter, 25))


# --- El folleto ------------------------------------------------------------------------------------------------------------
func page_lot() -> void:
	if not m.open_stage("auction"):
		m.back.call_deferred()
		return
	_settle()
	var o := lot()
	_show(o)
	var sp := VehicleSpec.load_id(o.car.id)
	var t := Career.spec_of(o.car)
	var v: VBoxContainer = m._panel(600, sp.display_name(), Loc.f("Lote %d", (int(o.i) + 1)))
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label(o.text, 22)))
	m._fact(c, "Precio de salida", _n(o.start))
	m._fact(c, "Estimación", Loc.f("%s – %s", [_n(o.est[0]), _n(o.est[1])]))
	m._fact(c, "Reserva", "Sin reserva" if int(o.reserve) == 0 else "Sí, y no se dice cuánto", Kit.OK if int(o.reserve) == 0 else Kit.TXT)
	m._fact(c, "Prima del comprador", Loc.f("%d %% encima del martillo", roundi(Auction.FEE * 100.0)))
	m._fact(c, "Nuevo, de serie", _n(sp.price))
	var r := Auction.report(o)
	c.add_child(Kit.flow(Kit.label(r[0], 21, [Kit.BAD, Kit.DIM, Kit.OK][int(r[1]) + 1], "Bold")))
	if Auction.gone(o.i).is_empty() and not Auction.checked(o):
		var n := Auction.check_price(o)
		c.add_child(Kit.guarded(Loc.f("Que lo mire un mecánico · %s", _n(n)), "" if Career.free_money() >= n else Loc.f("Te faltan %s", _n(n - Career.free_money())), func() -> void:
			if Auction.check(o):
				Kit.sound("ui_ok")
				m._rebuild(), 24, false))
	m._gap(c, 6)
	m._fact(c, "Potencia", Loc.f("%d CV", roundi(t.peak_power().x)))
	m._fact(c, "Peso", Loc.f("%d kg", roundi(t.mass)))
	m._fact(c, "Kilómetros", Loc.f("%s km", YardPages._thousands(int(o.car.km))))
	var known: Dictionary = o.car.get("up", {}).duplicate()
	if o.good != "" and not Auction.checked(o): known.erase(o.good)
	c.add_child(Kit.flow(Kit.label(Loc.f("Mejoras declaradas: %s.", ("ninguna" if known.is_empty() else Loc.list(known.keys().map(func(k: String) -> String: return Loc.low(String(VehicleSpec.upgrade(k)[1])))))), 21, Kit.DIM)))
	v.add_child(Kit.guarded("Entrar a pujar", Auction.cannot_enter(o), _enter, 27))
	v.add_child(Kit.button("Volver", m.back))


# --- La puja ---------------------------------------------------------------------------------------------------------------
func _enter() -> void: _start(lot())


func _start(o: Dictionary) -> void:
	live = Bidding.new(o)
	live.told.connect(_told)
	end = {}
	_feed = []
	_asked = false
	m.go(page_live)
	hall().say(["abre", int(o.start)])


func _selling() -> bool: return live != null and live.o.has("mine")


func page_live() -> void:
	if live == null or not m.open_stage("auction"):
		m.back.call_deferred()
		return
	var o := live.o
	var sp := VehicleSpec.peek(o.car.id)
	hall().show_lot(o)
	var v: VBoxContainer = m._panel(560, sp.display_name(), "Tu coche" if _selling() else Loc.f("Lote %d", (int(o.i) + 1)))
	_w = {}
	_w.price = Kit.label("", 60 if not Kit.big() else 46, Kit.TXT, "Black")
	v.add_child(_w.price)
	_w.who = Kit.label("", 25, Kit.DIM, "Bold")
	v.add_child(_w.who)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	_w.dots = []
	for i in 3:
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(0, 8)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(d)
		_w.dots.append(d)
	_w.feed = Kit.flow(Kit.label("", 21, Kit.DIM))
	_w.feed.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_w.feed.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_w.feed.clip_text = true
	v.add_child(_w.feed)
	if _selling():
		m._fact(v, "Reserva", "Sin reserva" if int(o.reserve) == 0 else _n(o.reserve))
		m._fact(v, "Estimación", Loc.f("%s – %s", [_n(o.est[0]), _n(o.est[1])]))
		v.add_child(Kit.button("No quiero mirar", m.back))
	else:
		_w.cost = Kit.label("", 20, Kit.DIM)
		v.add_child(_w.cost)
		_w.bid = Kit.button("", func() -> void: _bid(live.ask), 32, true)
		v.add_child(_w.bid)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		v.add_child(r)
		_w.strong = add(r, Kit.button("", func() -> void: _bid(live.strong()), 23))
		_w.auto = add(r, Kit.button("Puja máxima", m.go.bind(page_max), 23))
		_w.leave = Kit.button("Irme", m.back)
		v.add_child(_w.leave)
	_refresh()


func _can(n: int) -> bool: return Auction.total(n) <= Career.money()


func _bid(n: int) -> void:
	if live == null or live.over() or live.leader == Bidding.ME or not _can(n): return
	live.bid(n)


func _refresh() -> void:
	if live == null or not _w.has("price") or not is_instance_valid(_w.price): return
	var o := live.o
	var p := live.price
	var me := live.leader == Bidding.ME
	_w.price.text = _n(p if p > 0 else live.ask)
	_w.price.add_theme_color_override("font_color", Kit.OK if me else Kit.TXT)
	_w.who.text = "Precio de salida" if p == 0 else ("Vas ganando tú" if me else Loc.f("Manda %s", live.who()))
	_w.who.add_theme_color_override("font_color", Kit.OK if me else Kit.DIM)
	_w.feed.text = "\n".join(_feed.slice(-5 if Kit.big() else -8))
	for i in 3: _w.dots[i].color = Kit.ACC if live.phase != Bidding.OPEN and i < mini(live.phase, 3) else Color(1, 1, 1, 0.14)
	var head := Loc.f("LOTE %d · %s", [int(o.i) + 1, Loc.up(VehicleSpec.peek(o.car.id).display_name())]) if not _selling() else Loc.up(VehicleSpec.peek(o.car.id).display_name())
	hall().board(head, _n(p if p > 0 else live.ask), "Precio de salida" if p == 0 else [live.who(), Loc.f("%s · a la una", live.who()), Loc.f("%s · a las dos", live.who()), Loc.t("ADJUDICADO · ") + live.who(), "RETIRADO"][live.phase], Color(0.55, 1.0, 0.70) if me else Color.WHITE)
	if _selling(): return
	_w.bid.text = "Tu puja manda" if me else (Loc.f("Pujar %s", _n(live.ask)) if _can(live.ask) else Loc.f("No te llega para %s", _n(live.ask)))
	_w.bid.disabled = me or live.over() or not _can(live.ask)
	_w.strong.text = Loc.f("Fuerte: %s", _n(live.strong()))
	_w.strong.disabled = _w.bid.disabled or not _can(live.strong()) or p == 0
	_w.auto.text = Loc.f("Máxima: %s", _n(live.limit)) if live.limit >= live.ask else "Puja máxima"
	_w.cost.text = Loc.f("Con la prima, %s   ·   Tienes %s", [_n(Auction.total(p if me else live.ask)), _n(Career.money())])
	_w.leave.text = "Irme (mi puja se queda)" if me or live.limit >= live.ask else "Irme"


func _told(kind: String, x: Dictionary) -> void:
	if end.has("quiet"): return
	var h := hall()
	match kind:
		"puja":
			_feed.append(Loc.f("%s  %s", ["Tú pujas" if x.i == Bidding.ME else x.who, _n(x.n)]))
			_asked = false
			if h and _top() in ["page_live", "page_max"]:
				h.raise(x.who, x.n)
				h.say([int(x.n)] + (["telefono"] if x.where == "telefono" else (["suyo"] if x.i == Bidding.ME and live.bids % 3 == 0 else [])))
				if x.i == Bidding.ME: Kit.sound("ui_ok")
		"fuera": _feed.append(Loc.f("%s se planta", x.who))
		"pica": _feed.append(Loc.f("%s se pica contigo", x.who))
		"una", "dos":
			_feed.append("A la una…" if kind == "una" else "A las dos…")
			if h: h.say([kind] if kind == "una" or live.bids % 2 == 0 else ["dos", "ultima"])
		"vendido", "retirado":
			if h and _top() in ["page_live", "page_max"]:
				h.hammer()
				h.say(["vendido"] if kind == "vendido" else (["nadie"] if live.bids == 0 else ["retirado"]))
				if kind == "vendido": h.clap()
	_refresh()


func _live_tick(dt: float) -> void:
	if live.over():
		_t -= dt
		if _t > 0.0: return
		_close()
		m.stack.pop_back()
		m.go(page_result)
		return
	live.tick(dt)
	if live.over(): _t = 1.6      # un momento para ver caer el martillo
	if not _asked and live.phase == Bidding.OPEN and live.quiet > 1.5 and live.price > 0 and hall() and not hall().speaking():
		_asked = true
		hall().say([["quien", "mas", "animo", "quien"][live.bids % 4]])


## Se cierran las cuentas del lote. Deja en «end» cómo acabó.
func _close() -> void:
	var b := live
	live = null
	var o := b.o
	var nm := VehicleSpec.peek(o.car.id).display_name()
	var sold := b.phase == Bidding.SOLD
	end = {"o": o, "n": b.price, "who": b.who(), "kind": "", "say": ""}
	if o.has("mine"):
		end.kind = "cobro" if sold else "vuelve"
		if sold: end.net = Auction.sold(o, b.price)
		end.say = Loc.f("%s vendido por %s", [nm, _n(b.price)]) if sold else Loc.f("%s vuelve contigo: no llegó a la reserva", nm)
	elif b.leader == Bidding.ME and sold:
		end.uid = Auction.win(o, b.price)
		end.kind = "tuyo" if end.uid > 0 else "perdido"
		end.say = Loc.f("%s es tuyo por %s", [nm, _n(Auction.total(b.price))])
	elif b.leader == Bidding.ME: end.kind = "reserva"
	else:
		Auction.lose(o, b.who(), b.price if sold else 0)
		end.kind = "perdido" if sold else "retirado"


## Dejar encargado hasta dónde llegas: la sala puja por ti lo justo
func page_max() -> void:
	if live == null or live.over():
		m.back.call_deferred()
		return
	var v: VBoxContainer = m._panel(560, "Puja máxima", "La sala pujará por ti lo mínimo que haga falta, sin pasar de aquí.")
	var c: VBoxContainer = m._scroll(v)
	var n := live.ask
	var shown := 0
	for i in 40:
		if shown >= 9 or not _can(n): break
		if i % (1 if i < 4 else 2) == 0:
			var k := n
			c.add_child(Kit.button(Loc.f("%s   (%s con la prima)", [_n(k), _n(Auction.total(k))]), func() -> void:
				if live and not live.over(): live.auto(k)
				m.back(), 25, false))
			shown += 1
		n = live.after(n)
	if shown == 0: c.add_child(Kit.flow(Kit.label("No te llega para la siguiente puja.", 23, Kit.DIM)))
	if live.limit > 0: v.add_child(Kit.button("Quitar la que dejé", func() -> void:
		live.auto(0)
		m.back(), 24))
	v.add_child(Kit.button("Volver", m.back))


# --- El recibo ---------------------------------------------------------------------------------------------------------------
func page_result() -> void:
	if end.is_empty() or not m.open_stage("auction"):
		m.back.call_deferred()
		return
	var o: Dictionary = end.o
	var sp := VehicleSpec.peek(o.car.id)
	var title: String = {"tuyo": "¡Es tuyo!", "perdido": "Vendido", "retirado": "Sin vender", "reserva": "No llega a la reserva", "cobro": "¡Vendido!", "vuelve": "Vuelve contigo"}[end.kind]
	var v: VBoxContainer = m._panel(560, title, sp.display_name())
	var c: VBoxContainer = m._scroll(v)
	var n := int(end.n)
	match end.kind:
		"tuyo":
			m._fact(c, "Martillo", _n(n))
			m._fact(c, "Prima del comprador", _n(Auction.total(n) - n))
			m._fact(c, "Pagado", _n(Auction.total(n)), Kit.ACC)
			m._fact(c, "Nuevo, de serie", _n(sp.price))
			if o.bad != "": c.add_child(Kit.flow(Kit.label(Loc.f("%s: %s. Arreglarlo cuesta %s.", ["Ya lo sabías" if Auction.checked(o) else "Al arrancarlo se nota", Auction.HIDDEN[o.bad], _n(Career.repair_cost(o.car))]), 22, Kit.BAD, "Bold")))
			elif o.good != "": c.add_child(Kit.flow(Kit.label(Loc.f("Y trae regalo: una mejora que no salía en el folleto (%s).", Loc.low(String(VehicleSpec.upgrade(o.good)[1]))), 22, Kit.OK, "Bold")))
			v.add_child(Kit.button("Verlo en mi garaje", func() -> void:
				m.garage.sel = int(end.uid)
				m.stack = [m.page_home, m.garage.page_garage]
				m._rebuild(), 27, true))
		"perdido":
			m._fact(c, "Se lo lleva", String(end.who))
			m._fact(c, "Martillo", _n(n))
		"retirado": c.add_child(Kit.flow(Kit.label(Loc.f("Las pujas se quedaron en %s y su dueño no lo suelta por eso.", _n(n)) if n > 0 else "Nadie ha levantado la mano.", 23, Kit.DIM)))
		"reserva":
			var r := int(o.reserve)
			c.add_child(Kit.flow(Kit.label(Loc.f("Tu puja de %s era la mejor, pero el dueño pide más. Te lo deja en su reserva, si lo quieres.", _n(n)), 23)))
			m._fact(c, "Reserva", _n(r))
			m._fact(c, "Con la prima", _n(Auction.total(r)), Kit.ACC)
			v.add_child(Kit.guarded("Pagarle la reserva", "" if _can(r) else Loc.f("Te faltan %s", _n(Auction.total(r) - Career.money())), func() -> void:
				var u := Auction.win(o, r)
				if u == 0: return
				Kit.sound("light_go")
				hall().clap()
				end.merge({"kind": "tuyo", "n": r, "uid": u}, true)
				m._rebuild(), 27))
		"cobro":
			m._fact(c, "Se lo lleva", String(end.who))
			m._fact(c, "Martillo", _n(n))
			m._fact(c, "Comisión de la sala", _n(end.net - n))
			m._fact(c, "Cobras", _n(end.net), Kit.OK)
			m._fact(c, "En el concesionario te daban", _n(o.worth))
		"vuelve": c.add_child(Kit.flow(Kit.label(Loc.f("Las pujas se quedaron en %s, por debajo de tu reserva. Sigue en tu garaje.", _n(n)) if n > 0 else "Nadie ha pujado. Sigue en tu garaje.", 23, Kit.DIM)))
	v.add_child(Kit.button("Volver a la sala", func() -> void:
		if end.get("kind", "") == "reserva": Auction.lose(o, "su dueño", 0)
		end = {}
		m.stack = [m.page_home, page_hall]
		m._rebuild(), 27, not end.kind in ["tuyo", "reserva"]))


# --- Vender ------------------------------------------------------------------------------------------------------------------------
func page_consign() -> void:
	if not m.open_stage("auction"):
		m.back.call_deferred()
		return
	_settle()
	var v: VBoxContainer = m._panel(600, "Vender en la sala", "Uno por sesión")
	var l := Career.garage()
	if Career.car(mine).is_empty(): mine = int(l[0].uid) if l.size() else 0
	var c: VBoxContainer = m._scroll(v)
	var strip: VBoxContainer = m._strip(600, 330)
	var rows := {}
	for q in l:
		var u := int(q.uid)
		rows[u] = line(u == mine, func() -> void:
			mine = u
			for k in rows: Kit.mark(rows[k], k == mine)
			_consign_fill(strip), VehicleSpec.peek(q.id).display_name(), Career.cannot_sell(q), _n(Career.sell_value(q)), Kit.TXT)
		c.add_child(rows[u])
	v.add_child(Kit.button("Volver", m.back))
	_consign_fill(strip)


func _consign_fill(v: VBoxContainer) -> void:
	wipe(v)
	var c := Career.car(mine)
	if c.is_empty(): return
	var w := Career.sell_value(c)
	var sp := VehicleSpec.load_id(c.id)
	hall().show_lot({"i": -1, "seed": mine, "car": c})
	hall().board(Loc.up(sp.display_name()), _n(w), "Lo que te daría el concesionario")
	v.add_child(Kit.label(sp.display_name(), 30, Kit.TXT, "Black"))
	var fits := Auction.SALES[Auction.sale_of(Auction.edition())][2] as Array
	v.add_child(Kit.flow(Kit.label(Loc.f("La sala se queda el %d %% del martillo.%s", [roundi(Auction.CUT * 100.0), "" if fits.is_empty() else (" Pega con esta sesión: habrá más interés." if Auction.family(sp) in fits else " No es lo que busca la gente de hoy.")]), 19, Kit.DIM)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	for i in Auction.RESERVES.size():
		add(h, Kit.button(Auction.RESERVES[i][0], func() -> void:
			res = i
			_consign_fill(v), 22, i == res))
	v.add_child(Kit.flow(Kit.label(Auction.RESERVES[res][3], 20, Kit.DIM)))
	v.add_child(Kit.guarded(Loc.f("Sacarlo a la tarima · inscripción %s", _n(Auction.entry(c))), Auction.cannot_sell(c), func() -> void:
		var o := Auction.consign(c, res)
		if o.is_empty(): return
		m.stack.pop_back()
		_start(o), 26))
