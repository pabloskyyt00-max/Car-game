class_name TalkPages
extends RefCounted
## Hablar con la gente de la calle: la cámara encuadra a quien tienes delante, el mundo sigue vivo y a un lado van lo que dice y lo que puedes hacer.
var m: Control
var q := {}                 ## de qué se habla (ver StreetLife.talk)
var _say := ""
var _n := 0
var _tip := {}
var _fact := {}             ## apuesta sobre la mesa
var _busy := false


func _init(main: Control) -> void: m = main
func roam() -> Roam: return m.game as Roam
func life() -> StreetLife: return roam().street
func on() -> bool: return not q.is_empty()
func root() -> bool: return on() and m.stack.size() == 1 and m.stack[0].get_object() == self


# --- Entrar y salir ---------------------------------------------------------------------------------------------------------
func enter(x: Dictionary) -> void:
	var g := roam()
	if g == null or g.session or _busy: return
	if x.kind == "meet":
		m.meets.enter(x.meet, int(x.i))
		return
	if x.kind == "snap":
		_snap(x)
		return
	q = x
	_say = ""
	_n = 0
	_tip = {}
	_fact = {}
	if g.touch: g.touch.release_all()
	m.get_tree().paused = false
	g.held = true
	m.stack.clear()
	m.go({"job": _page_job, "bench": page_bench, "find": page_find}.get(x.kind, page_talk))


## La ficha de un encargo, pedida a la persona que lo da
func _page_job() -> void:
	if q.is_empty():
		m.resume()
		return
	m.jobs.page_job(q.job, bye)


func tick() -> void:
	if q.is_empty() or _busy: return
	if roam() == null or not is_instance_valid(roam()): q = {}
	elif m.stack.is_empty(): close()


func close() -> void:
	var g := roam()
	if q.get("w") != null: g.street.bye(q.w)
	if q.get("find") != null and not q.find.get("open", false): pass
	q = {}
	if g.foot.state == OnFoot.TALK: g.foot.end_talk()


func bye() -> void:
	m.resume()
	close()


## Funde a negro, hace algo y vuelve
func _cut(cb: Callable) -> void:
	_busy = true
	var sh := ColorRect.new()
	sh.color = Color(0, 0, 0, 0)
	sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sh.mouse_filter = Control.MOUSE_FILTER_STOP
	sh.z_index = 50
	m.add_child(sh)
	await _fade(sh, 1.0, 0.28)
	if roam():
		cb.call()
		_busy = false
		for i in 6: await m.get_tree().physics_frame
		await _fade(sh, 0.0, 0.45)      # mientras aclara ya se puede empezar otra cosa: no se toca _busy al acabar
	else: _busy = false
	sh.queue_free()


func _fade(sh: ColorRect, to: float, secs: float) -> void:
	while sh.color.a != to:
		await m.get_tree().process_frame
		sh.color.a = move_toward(sh.color.a, to, m.get_process_delta_time() / secs)


# --- Armazón ------------------------------------------------------------------------------------------------------------------
func _pane(title: String, sub: String) -> VBoxContainer:
	return m._panel(minf(620.0 if Kit.big() else 560.0, m.size.x * 0.52), title, sub)


func _bubble(c: Container, who: String, t: String) -> void: m.meets._bubble(c, who, t)


func _opt(c: Container, t: String, cb: Callable, main := false, why := "") -> void:
	c.add_child(Kit.guarded(t, why, cb, 25, main))


## Una pregunta más: contesta y se vuelve a pintar
func _answer(t: String) -> void:
	_say = t
	_n += 1
	m._rebuild()


static func _money(n: int) -> String: return "Por gusto" if n == 0 else Career.fmt(n)


# --- La conversación --------------------------------------------------------------------------------------------------------------
func page_talk() -> void:
	if q.is_empty() or roam() == null:
		m.resume()
		return
	match q.kind:
		"cast": _cast()
		"foe": _foe()
		"shop": _shop()
		"back": _back()
		_: _folk()


func _common(c: Container) -> void:
	_opt(c, "¿Qué se cuenta?", func() -> void:
		_tip = {}
		_answer(StreetTalk.small_talk(roam(), _n + int(q.w.look))))
	_opt(c, "¿Hay algo interesante por aquí?", func() -> void:
		_tip = StreetTalk.tip(roam(), _n)
		_answer(_tip.text))
	if _tip.get("pos") != null: _opt(c, "Marcarlo en el mapa", func() -> void:
		roam().set_dest(_tip.pos)
		_tip = {}
		_answer("Hecho. No tiene pérdida."), true)


func _folk() -> void:
	var g := roam()
	var p: Dictionary = q.w.who
	if _say == "": _say = StreetTalk.hello(p, g.player.spec.model)
	var v := _pane(p.who, {"motor": "Le gustan los coches", "vecino": "Vive en el barrio", "turista": "Está de visita", "prisa": "Tiene prisa", "deporte": "Ha salido a entrenar", "apuesta": "Busca con quién apostar", "despiste": "Ha perdido algo"}[p.kind])
	var c: VBoxContainer = m._scroll(v)
	_bubble(c, p.who, _say)
	var busy := life().cannot()
	var done: bool = p.get("spent", false)
	if not _fact.is_empty(): _table(c, p.who)
	elif not done:
		match String(p.want):
			"reto": _opt(c, "¿Apostamos algo?", _offer_dare, true, busy)
			"correr":
				if g.people.block_at(g.foot.pos(), true) >= 0: _opt(c, "Te echo una carrera a pie", _offer_run, true, busy)
			"perdido": _opt(c, "¿Has perdido algo? Te ayudo a buscarlo", _lost, true, busy)
			"llevar":
				if g.jobs: _opt(c, "¿Te llevo a algún sitio?", _offer_lift, true, busy)
			"foto": _opt(c, "¿Os hago una foto?", _offer_photo, true, busy)
	_common(c)
	v.add_child(Kit.button("Adiós", bye, 27))


## Lo que hay sobre la mesa: qué hay que hacer y cuánto se juega
func _table(c: VBoxContainer, _who: String) -> void:
	for r in _fact.rows: m._fact(c, r[0], r[1])
	if _fact.has("go"):
		_opt(c, _fact.yes, _fact.go, true)
	else:
		var l: Array = StreetTalk.stakes(roam().player.spec) if StreetTalk.pays() else [0]
		for i in l.size():
			var n: int = l[i]
			_opt(c, "Acepto por gusto, sin dinero" if n == 0 else Loc.f("Me juego %s", Career.fmt(n)), (_fact.bet as Callable).bind(n), i == 1, life().cannot(n))
	_opt(c, "Mejor no", func() -> void:
		_fact = {}
		_answer("Como quieras."))


func _offer_dare() -> void:
	var g := roam()
	var d := StreetTalk.dare(g, int(q.w.who.seed) + g.goals.net.nodes.size())
	if d.is_empty():
		_answer("Por aquí no hay nada que se me ocurra. Otro día.")
		return
	_fact = {"rows": [["Hay que", {"radar": "Pasar rápido por el radar", "zone": "Mantener la media en el tramo", "drift": "Derrapar en la zona"}[d.kind]], ["Dónde", d.name], ["Mínimo", Goals.show_value(d.kind, float(d.need))], ["Tiempo para lograrlo", Loc.f("%d min %02d s", [int(d.time) / 60, int(d.time) % 60])]],
		"bet": func(n: int) -> void:
			if life().start_dare(d, q.w.who.who, n): _spent()
			bye()}
	_answer("A que no eres capaz de esto.")


func _offer_run() -> void:
	var w: People.Person = q.w
	var hard := 0.5 + 0.4 * sin(float(w.who.get("seed", 7)))
	var look := _look_of(w)
	_fact = {"rows": [["Carrera", "Una vuelta a la manzana, por la acera"], ["Contra", w.who.who]], "bet": func(n: int) -> void:
		m.stack.clear()
		_cut(func() -> void:
			roam().foot.end_talk()
			if life().start_run(w.who.who, look, n, hard): _spent()
			q = {}
			m.resume())}
	_answer("Una vuelta a la manzana. Correr gasta aliento: guárdate algo para el final.")


## El aspecto de una persona de la calle, para que sea la misma la que corre
static func _look_of(w: People.Person) -> Dictionary:
	if w.who.has("cast"): return StreetTalk.member(w.who.cast).look
	var a := Avatar.checked({"body": w.body, "pants": int(w.look) % 8, "hair": int(w.look) / 8})
	var bd := INF
	for i in Avatar.TOPS.size():
		var c: Color = Avatar.TOPS[i]
		var d := Vector3(c.r - w.col.r, c.g - w.col.g, c.b - w.col.b).length()
		if d < bd:
			bd = d
			a.top = i
	bd = INF
	for i in Avatar.SKINS.size():
		if absf(Avatar.SKINS[i] - w.col.a) < bd:
			bd = absf(Avatar.SKINS[i] - w.col.a)
			a.skin = i
	return a


func _spent() -> void:
	if q.has("w") and q.w.who.has("kind"): q.w.who.spent = true


func _lost() -> void:
	if not life().start_lost(q.w):
		_answer("Déjalo, ya aparecerá.")
		return
	var b := life().bet
	_spent()
	_fact = {}
	_say = Loc.f("¡Sí! He perdido %s por esta manzana. Si te acercas lo verás brillar en la acera. Yo espero aquí.", b.what[0])
	q.kind = "back"
	m._rebuild()


func _back() -> void:
	var b := life().bet
	if b.get("kind", "") != "perdido":
		_folk()
		return
	var v := _pane(b.who, Loc.f("Ha perdido %s", b.what[0]))
	var c: VBoxContainer = m._scroll(v)
	_bubble(c, b.who, Loc.f("¡%s! No me lo puedo creer. Mil gracias, de verdad.", Loc.cap(String(b.what[1]))) if b.got else (_say if _say != "" else "¿Nada todavía? Tiene que estar en esta manzana."))
	if b.got: _opt(c, Loc.f("Devolver %s", b.what[1]), func() -> void:
		for n in life().give_back(): life().paid.emit(n[0], int(n[1]))
		life().message.emit("Buena acción del día", "record")
		bye(), true)
	else:
		_opt(c, "Voy a buscar", bye, true)
		_opt(c, "Lo dejo, lo siento", func() -> void:
			life().drop()
			bye())
	v.add_child(Kit.button("Adiós", bye, 27))


func _offer_lift() -> void:
	var g := roam()
	var o := life().make_lift(q.w)
	var why := "" if o.is_empty() else Jobs.cannot(o, g.player.spec)
	if o.is_empty() or why != "":
		_answer("No hace falta, gracias." if why == "" else "¿Los dos ahí dentro? No cabemos.")
		return
	_fact = {"rows": [["Destino", o.to[0].at], ["Distancia", Loc.f("%.1f km", float(o.km))], ["Paga", Career.fmt(Jobs.pay(o))], ["Carácter", Jobs.MOOD[o.mood].name]], "yes": "Venga, sube", "go": func() -> void:
		_spent()
		var w: People.Person = q.w
		m.resume()
		close()
		life().start_lift(w, o)}
	_answer(Loc.f("¿De verdad? %s", o.text))


func _offer_photo() -> void:
	life().start_photo(q.w)
	_spent()
	bye()


# --- Personajes ----------------------------------------------------------------------------------------------------------------------
func _cast() -> void:
	var g := roam()
	var id: String = q.w.who.cast
	var c0 := StreetTalk.member(id)
	var s := StreetTalk.story(id, g, q.w.pos)
	var v := _pane(c0.who, c0.job)
	var c: VBoxContainer = m._scroll(v)
	_bubble(c, c0.who, _say if _say != "" else s.text)
	var paid := StreetTalk.pays()
	if not _fact.is_empty(): _table(c, c0.who)
	else:
		if s.has("step"):
			var st: Dictionary = s.step
			c.add_child(Kit.bar(st.text, Loc.f("%d de %d", [int(s.have), int(s.need)]) if int(s.need) > 1 else ("Hecho" if int(s.have) >= 1 else "Pendiente"), float(s.have) / float(s.need)))
			if paid: m._fact(c, "Te da", Loc.f("%s  ·  %d XP%s", [Career.fmt(int(st.cr)), int(st.xp), "  ·  café gratis para siempre" if st.get("gift", "") == "cafe" else ""]), Kit.OK)
			match s.state:
				"nuevo": _opt(c, "Cuenta conmigo", func() -> void:
					StreetTalk.accept(id)
					if st.get("hint", false): _hint()
					_answer("Pues aquí estaré." if not st.get("hint", false) else "Te he marcado la zona en el mapa. El sitio exacto lo buscas tú."), true, "Con amigos las historias no avanzan" if not paid else "")
				"en marcha":
					if st.get("hint", false) and paid: _opt(c, "¿Me das otra pista?", func() -> void:
						_hint()
						_answer("Mira el mapa: por esa zona, a unos metros de la carretera."), true)
				"hecho": _opt(c, "Aquí lo tienes", func() -> void:
					for n in StreetTalk.claim(id): life().paid.emit(n[0], int(n[1]))
					Kit.sound("ui_ok")
					_say = ""
					m._rebuild(), true, "Con amigos las historias no avanzan" if not paid else "")
		if c0.get("run", false) and g.people.block_at(g.foot.pos(), true) < 0: c.add_child(Kit.flow(Kit.label("Para correr contra ella, búscala junto a la acera de una manzana.", 19, Kit.DIM)))
		if c0.get("run", false): _opt(c, "Te echo una carrera a pie", _offer_run, false, life().cannot() if g.people.block_at(g.foot.pos(), true) >= 0 else "Aquí no hay manzana a la que dar la vuelta")
		if id == "marga": _coffee(c)
		_common(c)
	v.add_child(Kit.button("Adiós", bye, 27))


func _hint() -> void:
	var p: Variant = life().hint()
	if p != null: roam().set_dest(p)


# --- El quiosco -------------------------------------------------------------------------------------------------------------------------
func _coffee(c: VBoxContainer) -> void:
	var free: bool = StreetTalk.state().free or not StreetTalk.pays()
	_opt(c, Loc.t("Un café") + Loc.t(" · invita la casa" if free else Loc.f(" · %s", Career.fmt(StreetTalk.COFFEE))), func() -> void:
		if not free and not Career.spend_extra(StreetTalk.COFFEE, "Un café"): return
		life().wake = StreetTalk.WAKE
		StreetTalk.state().cafes = int(StreetTalk.state().get("cafes", 0)) + 1
		life().message.emit("Café: corres un poco más durante 3 minutos", "go")
		_answer("Aquí tienes. Cuidado, que quema."), false, "" if free or Career.free_money() >= StreetTalk.COFFEE else "No te llega ni para un café")


func _shop() -> void:
	var p: Dictionary = q.w.who
	var v := _pane(p.who, "Atiende el quiosco")
	var c: VBoxContainer = m._scroll(v)
	_bubble(c, p.who, _say if _say != "" else ["Buenas. ¿Qué te pongo?", "¡Dime!", "Recién hecho lo tengo."][int(q.w.look) % 3])
	_coffee(c)
	_common(c)
	v.add_child(Kit.button("Adiós", bye, 27))


# --- Retadores ----------------------------------------------------------------------------------------------------------------------------
func _foe() -> void:
	var g := roam()
	var f: Dictionary = q.foe
	var sp := VehicleSpec.peek(f.car)
	var v := _pane(f.who, Loc.f("%s  ·  %s", [sp.display_name(), VehicleSpec.class_of(sp.index)]))
	var c: VBoxContainer = m._scroll(v)
	_bubble(c, f.who, _say if _say != "" else f.say)
	if not f.has("tune"): f.tune = Police.kit_for(f.car, float(g.player.spec.index) * lerpf(0.86, 1.04, float(f.hard)))
	var t := Perf.tuned(f.car, f.tune)
	m._fact(c, "Su coche", Loc.f("%d CV  ·  %d kg", [roundi(t.peak_power().x), roundi(t.mass)]))
	m._fact(c, "El tuyo", Loc.f("%d CV  ·  %d kg", [roundi(g.player.spec.peak_power().x), roundi(g.player.spec.mass)]))
	m._fact(c, "Nivel", "★".repeat(1 + roundi(4.0 * float(f.hard))) + "☆".repeat(4 - roundi(4.0 * float(f.hard))))
	var to := life().plan_for(f) if f.kind != "recta" else {}
	var no := ""
	if f.kind == "recta": m._fact(c, StreetTalk.KIND.recta, "En la recta del aeródromo")
	elif to.is_empty(): no = "Aquí no hay sitio para salir"
	else:
		m._fact(c, StreetTalk.KIND[f.kind], Loc.f("%s  ·  %.1f km", [to.name, float(to.len) / 1000.0]))
		c.add_child(Kit.flow(Kit.label("Tráfico abierto: tú eliges el camino." if f.kind == "meta" else Loc.f("Sal detrás y no te quedes a más de %d metros hasta el final.", roundi(Dash.NEAR)), 19, Kit.DIM)))
	var l: Array = StreetTalk.stakes(g.player.spec) if StreetTalk.pays() else [0]
	for i in l.size():
		var n: int = l[i]
		_opt(c, "Acepto por gusto, sin dinero" if n == 0 else Loc.f("Me juego %s", Career.fmt(n)), _duel.bind(f, n), i == 1, no if no != "" else life().cannot(n))
	_opt(c, "Bonito coche. ¿Qué lleva?", func() -> void: _answer(Loc.f("%d caballos y muchas horas de garaje. %s", [roundi(t.peak_power().x), ["No preguntes cuánto me ha costado.", "Todo hecho en casa.", "Y lo que le queda."][int(f.seed) % 3]])))
	v.add_child(Kit.button("Adiós", bye, 27))


func _duel(f: Dictionary, stake: int) -> void:
	m.stack.clear()
	if f.kind != "recta":
		_cut(func() -> void:
			var w: People.Person = q.w
			life().bye(w)
			q = {}
			if not life().start_dash(f, stake): roam().hud.show_message("Hay demasiado tráfico para salir de aquí", "warn")
			m.resume())
		return
	if not StreetTalk.put(stake, Loc.f("Apuesta con %s", f.who)): return
	life().bye(q.w)
	q = {}
	await _strip(f, stake)


func _strip(f: Dictionary, stake: int) -> void:
	m.stack.clear()
	m._rebuild()
	m._show_loading(Loc.f("Reto con %s", f.who))
	m.get_tree().paused = false
	roam().held = false
	await roam().start_street_drag(f, stake)
	m._loaded()


func again() -> void:
	var s := roam().session as StreetDrag
	_strip(s.foe, 0)


func page_drag_end() -> void:
	var s := roam().session as StreetDrag
	m._dim()
	var rows: Array = m._results
	var won: bool = s.result.get("won", false)
	var v: VBoxContainer = m._panel(minf(760.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "¡Has ganado!" if won else Loc.f("Ha ganado %s", s.foe.who), "402 metros en el aeródromo")
	var c: VBoxContainer = m._scroll(v)
	for r in rows: m._fact(c, Loc.f("%s  ·  %s", ["Tú" if r.player else s.foe.who, r.model]), LapTimer.fmt(r.time) if r.finished else "No llega", Kit.OK if r == rows[0] else Kit.TXT)
	_bubble(c, s.foe.who, StreetTalk.WIN[int(s.foe.seed) % 4] if won else StreetTalk.LOSE[int(s.foe.seed) % 4])
	if s.stake > 0 and not won: m._fact(c, "Apuesta perdida", "−" + Career.fmt(s.stake), Kit.BAD)
	for n in s.result.get("notes", []): m._fact(c, n[0], "+" + Career.fmt(int(n[1])), Kit.OK)
	m.meets._buttons(v, [Kit.button("Revancha por gusto", again, 27), Kit.button("Seguir conduciendo", m.roam.keep_driving, 27, true)])
	v.add_child(m.replays.button(25))


# --- Sentarse ------------------------------------------------------------------------------------------------------------------------------
func page_bench() -> void:
	var g := roam()
	var h: float = g.atmo.hour
	var v := _pane("Un rato en el banco", Loc.f("Son las %02d:%02d", [int(h), int(fposmod(h, 1.0) * 60.0)]))
	var c: VBoxContainer = m._scroll(v)
	if g.online: c.add_child(Kit.flow(Kit.label("Con amigos el reloj es el mismo para todos: no se puede adelantar.", 20, Kit.DIM)))
	else:
		for z in [["Esperar una hora", 1.0], ["Esperar tres horas", 3.0], ["Hasta el amanecer", 7.0], ["Hasta mediodía", 12.5], ["Hasta el atardecer", 19.5], ["Hasta la noche", 22.5]]:
			var to: float = fposmod(h + float(z[1]), 24.0) if z[1] < 4.0 else float(z[1])
			_opt(c, Loc.f("%s  ·  %02d:%02d", [z[0], int(to), int(fposmod(to, 1.0) * 60.0)]), _wait.bind(to), z[1] == 1.0)
	m.meets._buttons(v, [Kit.button("Seguir sentado", bye, 26), Kit.button("Levantarte", func() -> void:
		bye()
		g.foot.stand_up(), 26, true)])


func _wait(to: float) -> void:
	m.stack.clear()
	_cut(func() -> void:
		var g := roam()
		g.atmo.hour = to
		q = {}
		m.resume()
		g.hud.show_message(Loc.f("Las %02d:%02d", [int(to), int(fposmod(to, 1.0) * 60.0)]), "info"))


# --- Coches olvidados -------------------------------------------------------------------------------------------------------------------------
func page_find() -> void:
	var f: Dictionary = q.find
	var l: Dictionary = f.lot
	var sp := VehicleSpec.peek(l.id)
	var v := _pane(sp.display_name(), Loc.f("%d  ·  %s", [sp.year, sp.category]))
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label(Loc.f("Bajo la lona hay un coche entero, o casi. %s", l.text), 22)))
	var miss := 0
	var bad := 0
	for k in l.parts:
		if int(l.parts[k][Scrap.M]) == Scrap.ST_NONE: miss += 1
		elif int(l.parts[k][Scrap.K]) == 1 and float(l.parts[k][Scrap.C]) < 0.5: bad += 1
	m._fact(c, "Kilómetros", Career.fmt(int(l.km)).trim_suffix(" Cr") + Loc.t(" km"))
	m._fact(c, "Faltan", Loc.f("%d piezas", miss) if miss else "Está entero", Kit.BAD if miss > 8 else Kit.TXT)
	m._fact(c, "Mal a la vista", Loc.f("%d piezas", bad))
	m._fact(c, "Vale arreglado, sobre", Career.fmt(Scrap.market(l, 0.76)), Kit.OK)
	if StreetTalk.pays():
		m._fact(c, "Grúa hasta tu taller", Career.fmt(Scrap.tow_cost(l)))
		_opt(c, "Llevártelo al taller", func() -> void:
			if life().take(f):
				Kit.sound("ui_ok")
				life().message.emit("Coche rescatado: te espera en el taller", "record")
			bye(), true, life().cannot_take(f))
	else: c.add_child(Kit.flow(Kit.label("Vuelve en una partida a solas para llevártelo.", 20, Kit.DIM)))
	v.add_child(Kit.button("Dejarlo donde está", bye, 27))


# --- La foto ------------------------------------------------------------------------------------------------------------------------------------
## Hace la foto de verdad, sin nada en pantalla, y la guarda como las del modo foto
func _snap(x: Dictionary) -> void:
	_busy = true
	var g := roam()
	var vp := m.get_viewport()
	var im: Image
	if DisplayServer.get_name() != "headless":
		var hid := []
		for o in m.layer.get_children() + m.get_children() + g.ui.get_children():
			if o is CanvasItem and o != m.layer and o.visible:
				o.visible = false
				hid.append(o)
		for i in 3: await m.get_tree().process_frame
		await RenderingServer.frame_post_draw
		im = vp.get_texture().get_image()
		for o in hid: if is_instance_valid(o): o.visible = true
	_busy = false
	var t := ""
	if im and not im.is_empty():
		im.convert(Image.FORMAT_RGB8)
		t = PhotoPage._keep(im)
	life().shot(x.mark)
	if t != "": m.toast(t)
