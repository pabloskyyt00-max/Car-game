class_name SafetyPages
extends RefCounted
## Normas, privacidad, y qué hacer con otro jugador: bloquearlo o denunciarlo.
var m: Control
var _next := Callable()
var _wait := false


func _init(main: Control) -> void:
	m = main


## Hace algo que te pone delante de otras personas; la primera vez, después de aceptar las normas
func gate(next: Callable) -> void:
	if Safety.agreed(): next.call()
	else:
		_next = next
		m.go(page_rules)


func _w(w: float) -> float: return minf(w, m.size.x - 2.0 * m.margin() - 2.0 * m._safe())


func _links(c: Container) -> void:
	c.add_child(Kit.button("Normas completas", func() -> void: GoogleLogin.opener.call(Safety.RULES_URL), 23))
	c.add_child(Kit.button("Política de privacidad", func() -> void: GoogleLogin.opener.call(GoogleLogin.PRIVACY), 23))


func page_rules() -> void:
	var v: VBoxContainer = m._panel(_w(860), "Antes de jugar con otras personas")
	var c: VBoxContainer = m._scroll(v)
	for t in ["Los nombres, matrículas y vinilos que pongas los ven los demás. Nada de insultos, odio, amenazas, sexo ni publicidad.",
		"No escribas tu nombre completo, tu dirección ni tu teléfono, ni los de nadie.",
		"No hagas trampas ni vayas a estropear la partida de otros.",
		"Si alguien se pasa, puedes bloquearlo y denunciarlo desde su nombre. Un nombre denunciado por tres personas deja de verse, y puedes perder el acceso a las funciones en línea.",
		"Si eres menor de edad, pide permiso en casa antes de jugar en línea."]: c.add_child(Kit.flow(Kit.label(t, 24)))
	_links(c)
	if Safety.agreed(): v.add_child(Kit.button("Volver", m.back, 27, true))
	else:
		v.add_child(Kit.button("Acepto las normas", func() -> void:
			Safety.agree()
			var f := _next
			_next = Callable()
			m.back()
			if f.is_valid(): f.call(), 29, true))
		v.add_child(Kit.button("Ahora no", func() -> void:
			_next = Callable()
			m.back(), 25))


## Ajustes › Partida: todo lo que toca a los demás y a tus datos
func page_privacy() -> void:
	var v: VBoxContainer = m._panel(_w(860), "Privacidad y otros jugadores")
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.flow(Kit.label("Sin cuenta, la partida no sale de este dispositivo. No hay anuncios ni seguimiento.", 24)))
	_links(c)
	if Cloud.on(): c.add_child(Kit.button("Borrar la cuenta de la nube", m.go.bind(m.saves.page_cloud_erase), 23))
	m._gap(c, 8)
	c.add_child(Kit.label("Jugadores bloqueados", 26, Kit.TXT, "Bold"))
	var b: Dictionary = Settings.data.blocked
	if b.is_empty(): c.add_child(Kit.flow(Kit.label("No has bloqueado a nadie. Se hace desde el nombre de la otra persona, en una sala, en la tabla mundial o en el mercado.", 22, Kit.DIM)))
	for k: String in b.keys(): c.add_child(Kit.row(String(b[k]), Kit.button("Desbloquear", func() -> void:
		Safety.unblock(k)
		m._rebuild(), 22)))
	v.add_child(Kit.button("Volver", m.back))


## Botón que abre las opciones de otra persona. p: {name, who, peer, rep: lo que pide Safety.report}
func button(p: Dictionary) -> Button:
	var b := Kit.button("···", m.go.bind(page_person.bind(p)), 22)
	b.tooltip_text = Loc.f("Bloquear o denunciar a %s", p.name)
	b.custom_minimum_size = Vector2(64, 52 if Kit.big() else 40)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.set_meta("skip", true)
	return b


func page_person(p: Dictionary) -> void:
	if m.game: m._dim()
	var v: VBoxContainer = m._panel(_w(640), p.name)
	var c: VBoxContainer = m._scroll(v)
	var who := String(p.get("who", ""))
	if who != "":
		if Safety.blocked(who): c.add_child(Kit.button("Desbloquear", func() -> void:
			Safety.unblock(who)
			m.toast(Loc.f("Vuelves a ver a %s", p.name))
			m.back(), 26))
		else:
			c.add_child(Kit.button("Bloquear", func() -> void:
				Safety.block(who, p.name)
				m.toast(Loc.f("Has bloqueado a %s", p.name))
				m.back()
				if p.has("peer"): Net.shut(int(p.peer)), 26))
			c.add_child(Kit.flow(Kit.label("Dejas de ver su nombre y sus vinilos, y no podrá entrar en las salas que crees. No se le avisa." if p.has("peer") else "Dejas de ver lo que publica. No se le avisa.", 21, Kit.DIM)))
	c.add_child(Kit.button("Denunciar", m.go.bind(page_report.bind(p)), 26))
	if p.has("peer") and Net.is_host(): c.add_child(Kit.button("Echar de la sala", func() -> void:
		Net.kick(int(p.peer))
		m.back(), 26))
	v.add_child(Kit.button("Volver", m.back))


func page_report(p: Dictionary) -> void:
	if m.game: m._dim()
	var v: VBoxContainer = m._panel(_w(640), Loc.f("Denunciar a %s", p.name), "¿Qué ha pasado?")
	var c: VBoxContainer = m._scroll(v)
	var kind := String(p.rep.tipo)
	for k: String in Safety.WHY:
		if (k == "vinilo" and kind != "sala") or (k == "acoso" and kind != "sala") or (k == "trampas" and kind in ["anuncio"]): continue
		c.add_child(Kit.button(Safety.WHY[k], _send.bind(p, k), 26))
	v.add_child(Kit.button("Volver", m.back))


func _send(p: Dictionary, why: String) -> void:
	if _wait: return
	_wait = true
	var bad: String = await Safety.report(p.rep, why)
	_wait = false
	if bad != "":
		m.toast(bad)
		return
	m.toast("Denuncia recibida. Si no quieres ver a esa persona, bloquéala.")
	if m.stack.size() and m.stack[-1].get_object() == self and m.stack[-1].get_method() == "page_report": m.back()
