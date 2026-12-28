class_name SavePages
extends RefCounted
## La partida fuera de este dispositivo: copiarla a otro con un código y volver a la anterior.
var m: Control
var tr: Transfer
var _dirty := false
var _code := ""
var _bar: ProgressBar
var _cloud_dirty := false
var _ask_later := false            ## hay dos partidas distintas: se pregunta al estar en el inicio
var _key := ""
var _show := false                 ## enseñar la clave
var goo: GoogleLogin
var _goo_dirty := false


func _init(main: Control) -> void:
	m = main


func _ask_now() -> bool:
	return Cloud.exists() and not Cloud.on() and not Settings.data.cloud_asked and int(SaveGame.data.stats.races) >= 1 and Cloud.free.call() and not "--autoprueba" in OS.get_cmdline_user_args()


func tick() -> void:
	if _ask_later and m.stack.size() and m.stack[-1] == m.page_home and Cloud.free.call():
		_ask_later = false
		if Cloud.state == Cloud.CONFLICT: m.go(page_cloud)
	if _cloud_dirty:
		_cloud_dirty = false
		if m.stack.size() and m.stack[-1] in [page_cloud, page_saves, m.page_home] and m.game == null: m._rebuild()
	if m.stack.size() == 1 and m.stack[-1] == m.page_home and _ask_now(): m.go(page_ask)
	if goo and m.stack.size():
		if m.stack[-1] == page_google:
			if _goo_dirty: _goo_step()
		elif goo.state != GoogleLogin.OFF: goo.stop()      # al salir de la pantalla se deja
	if tr == null: return
	if tr.state != Transfer.OFF and not m.stack[-1] in [page_give, page_take]:      # al salir de la pantalla se corta
		tr.stop()
		return
	if is_instance_valid(_bar): _bar.value = tr.progress * 100.0
	if _dirty:
		_dirty = false
		m._rebuild()


# --- Guardar y cargar ----------------------------------------------------------------------------
const WEB := "https://pabloskyyt00-max.github.io/Car-game/"
var _from_link := false            ## la clave de la casilla ha llegado en un enlace


## El botón de la portada dice siempre si la partida está a salvo
func home_name() -> String:
	return "Guardar y cargar" if Cloud.on() or not Cloud.exists() else "Guardar en la nube"


func home_line() -> Label:
	var here := "Guardada %s" % ago(int(SaveGame.data.updated)) if int(SaveGame.data.updated) > 0 else "Partida nueva"
	if not Cloud.on(): return Kit.label(here + ("  ·  solo en este dispositivo" if int(SaveGame.data.updated) > 0 else ""), 19, Kit.DIM)
	match Cloud.state:
		Cloud.OFFLINE: return Kit.label(here + "  ·  nube sin conexión", 19, Kit.ACC)
		Cloud.CONFLICT: return Kit.label("Hay dos partidas: elige con cuál sigues", 19, Kit.ACC)
	return Kit.label("Partida en la nube" + ("  ·  copia de %s" % ago(Cloud.when) if Cloud.when > 0 else ""), 19, Kit.OK)


## Todo lo de la partida en un solo sitio: cómo está, la nube, pasarla con un código, volver a la anterior y empezar otra
func page_saves() -> void:
	var v: VBoxContainer = m._panel(820, "Guardar y cargar", "")
	var c: VBoxContainer = m._scroll(v)
	var new_: bool = Cloud.untouched() and SaveGame.data.garage.is_empty()
	if new_: c.add_child(Kit.flow(Kit.label("¿Ya jugabas? Entra y sigues donde lo dejaste.", 25, Kit.TXT, "Bold")))
	else:
		c.add_child(Kit.flow(Kit.label(SaveGame.summary(SaveGame.data), 26, Kit.TXT, "Bold")))
		c.add_child(home_line())
		c.add_child(Kit.button("Guardar ahora", func() -> void:
			SaveGame.save_game()
			if Cloud.on(): Cloud.sync()
			m.toast("Partida guardada" + (" y subiendo a la nube" if Cloud.on() else " en este dispositivo"))
			m._rebuild(), 27, Cloud.on()))
	if Cloud.exists():
		m._gap(c, 8)
		if Cloud.state == Cloud.BUSY: c.add_child(Kit.flow(Kit.label(Cloud.note, 26, Kit.TXT, "Bold")))
		elif Cloud.on() or Cloud.state == Cloud.CONFLICT:
			c.add_child(Kit.label("En la nube", 28, Kit.TXT, "Black"))
			c.add_child(Kit.flow(Kit.label("Esta partida te sigue a cualquier PC, móvil o navegador en el que entres con %s." % ("Google o con tu clave" if Cloud.linked else "tu clave"), 22, Kit.DIM)))
			if Cloud.google != "" and Cloud.on() and not Cloud.linked: c.add_child(Kit.button("Unir a mi cuenta de Google", _google, 26))
			c.add_child(Kit.button("Ver mi clave, el enlace y el QR", m.go.bind(page_cloud), 26))
		else:
			c.add_child(Kit.label("En la nube", 28, Kit.TXT, "Black"))
			_cloud_off(c)
	m._gap(c, 8)
	c.add_child(Kit.label("Sin cuenta", 28, Kit.TXT, "Black"))
	c.add_child(Kit.button("Pasar la partida a otro dispositivo", m.go.bind(page_transfer), 25))
	if SaveGame.has_previous(): c.add_child(Kit.button("Recuperar la partida anterior", m.go.bind(page_previous), 25))
	if not new_: c.add_child(Kit.button("Empezar una partida nueva", m.go.bind(m.page_new_game), 25))
	v.add_child(Kit.button("Volver", m.back))


## Se ofrece una sola vez, después de la primera carrera: perder la partida por no saber que esto existe sería peor
func page_ask() -> void:
	Settings.setv("cloud_asked", true)
	var v: VBoxContainer = m._panel(760, "¿Guardamos tu partida en la nube?", "")
	v.add_child(Kit.flow(Kit.label("Ahora mismo solo está en este dispositivo. Con una cuenta sigues la misma partida en el PC, el móvil y el navegador, y no la pierdes si cambias de aparato.", 25)))
	v.add_child(Kit.flow(Kit.label("Entra con Google o crea una clave, sin correo ni contraseña." if Cloud.google != "" else "No pide correo ni contraseña: te da una clave y ya está.", 22, Kit.DIM)))
	m._gap(v)
	if Cloud.google != "": v.add_child(Kit.button("Entrar con Google", func() -> void:
		m.stack = [m.page_home, page_saves]
		_google(), 30, true))
	v.add_child(Kit.button("Crear una clave" if Cloud.google != "" else "Guardar en la nube", func() -> void:
		_show = true
		m.stack = [m.page_home, page_saves, page_cloud]
		Cloud.create()
		m._rebuild(), 30, Cloud.google == ""))
	v.add_child(Kit.button("Ahora no", m.back, 28))


## Enlace que abre el juego en el navegador con la clave puesta. Va detrás de #, que el navegador no envía a ningún servidor.
static func link(k: String) -> String:
	return WEB + "#clave=" + k


## Abierto con ese enlace: se borra de la barra de direcciones y se pregunta antes de entrar
func from_link() -> void:
	if not Settings.is_web(): return
	var h: Variant = JavaScriptBridge.eval("(()=>{const h=location.hash;if(h.startsWith('#clave='))history.replaceState(null,'',location.pathname+location.search);return h})()")
	if not h is String or not h.begins_with("#clave="): return
	open_key(h.trim_prefix("#clave="))


func open_key(k: String) -> void:
	k = Cloud.clean(k)
	if k.length() != Cloud.LEN or not Cloud.exists(): return
	Settings.data.edition_seen = true
	if Cloud.on() and Cloud.key == k:
		m.toast("Esta cuenta ya está abierta aquí")
		return
	_key = k
	_from_link = true
	m.stack = [m.page_home, page_link]
	m._rebuild()


func page_link() -> void:
	var v: VBoxContainer = m._panel(760, "Entrar en una cuenta", "")
	v.add_child(Kit.flow(Kit.label("El enlace trae la clave de una partida guardada en la nube.", 25)))
	if Cloud.on(): v.add_child(Kit.flow(Kit.label("Este dispositivo ya está en otra cuenta. Si entras en la nueva, sal antes y apunta la clave de la actual: sin ella no podrás volver.", 23, Kit.ACC, "Bold")))
	elif not Cloud.untouched(): v.add_child(Kit.flow(Kit.label("La partida que hay aquí no se pierde: si no coinciden, eliges con cuál sigues y la otra queda apartada.", 22, Kit.DIM)))
	m._gap(v)
	if Cloud.on(): v.add_child(Kit.button("Ver la cuenta actual", func() -> void:
		m.stack = [m.page_home, page_cloud]
		m._rebuild(), 28))
	else: v.add_child(Kit.button("Entrar y cargar esa partida", func() -> void:
		m.stack = [m.page_home, page_cloud]
		_enter()
		m._rebuild(), 30, true))
	v.add_child(Kit.button("No entrar", func() -> void:
		_key = ""
		m.back(), 28))


func page_qr() -> void:
	var v: VBoxContainer = m._panel(620, "Entrar con el móvil", "")
	v.add_child(Kit.flow(Kit.label("Apunta con la cámara del otro dispositivo: abre el juego en su navegador con esta partida.", 23)))
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(Qr.image(link(Cloud.key), 10))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(t)
	v.add_child(Kit.flow(Kit.label("Lleva tu clave: no lo enseñes en directos ni lo subas a ningún sitio.", 21, Kit.ACC, "Bold")))
	v.add_child(Kit.button("Volver", m.back))


func _copy_link() -> void:
	var l := link(Cloud.key)
	if Settings.is_web(): JavaScriptBridge.eval("navigator.clipboard.writeText(%s).catch(()=>prompt('Copia el enlace',%s))" % [JSON.stringify(l), JSON.stringify(l)])
	else: DisplayServer.clipboard_set(l)
	m.toast("Enlace copiado: ábrelo solo en tus dispositivos")


func _link() -> Transfer:
	if tr == null:
		tr = Transfer.new()
		tr.changed.connect(func() -> void: _dirty = true)
		m.add_child(tr)
	return tr


func _me() -> String:
	return Net.clean_name(String(Settings.data.net_name))


func page_transfer() -> void:
	var v: VBoxContainer = m._panel(760, "Pasar la partida", "Del PC al móvil, del móvil al navegador… Se copia entera: coches, dinero, taller, récords y logros.")
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.button("Enviar la partida de este dispositivo", func() -> void:
		_link().give(SaveGame.data, _me())
		m.go(page_give), 28, true))
	c.add_child(Kit.button("Traer aquí la partida de otro dispositivo", func() -> void:
		_link().stop()
		m.go(page_take), 28))
	c.add_child(Kit.flow(Kit.label("Abre el juego en los dos dispositivos a la vez, los dos con internet. La partida va directamente de uno a otro; PeerJS, un servicio gratuito ajeno al juego, solo los presenta y no la ve.", 20, Kit.DIM)))
	c.add_child(Kit.flow(Kit.label("Es una copia, no un enlace: a partir de ahí cada dispositivo sigue por su cuenta hasta que la vuelvas a pasar.", 20, Kit.DIM)))
	v.add_child(Kit.button("Volver", m.back))


func _progress(v: VBoxContainer) -> void:
	_bar = ProgressBar.new()
	_bar.custom_minimum_size.y = 26
	_bar.show_percentage = false
	_bar.value = tr.progress * 100.0
	v.add_child(_bar)


func _end(v: VBoxContainer) -> void:
	v.add_child(Kit.flow(Kit.label(tr.note, 27, Kit.OK if tr.state == Transfer.DONE else Kit.BAD, "Bold")))


func page_give() -> void:
	var v: VBoxContainer = m._panel(760, "Enviar la partida", "")
	var t := _link()
	match t.state:
		Transfer.WAITING:
			if t.note != "": v.add_child(Kit.flow(Kit.label(t.note, 26)))
			else:
				v.add_child(Kit.flow(Kit.label("En el otro dispositivo entra en Ajustes, Partida, Pasar la partida, y elige «Traer aquí». Escribe este código:", 24)))
				var k := Kit.label(t.code.left(3) + " " + t.code.substr(3), 84, Kit.ACC, "Black")
				k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(k)
				v.add_child(Kit.flow(Kit.label("Vale diez minutos y una sola vez. No cierres esta pantalla.", 21, Kit.DIM)))
		Transfer.ASKED:
			v.add_child(Kit.flow(Kit.label("«%s» quiere copiar tu partida." % t.other, 30, Kit.TXT, "Bold")))
			v.add_child(Kit.flow(Kit.label("Acepta solo si es tu otro dispositivo.", 23, Kit.DIM)))
			v.add_child(Kit.button("Sí, enviar mi partida", t.allow.bind(true), 28, true))
			v.add_child(Kit.button("No enviar", t.allow.bind(false), 28))
		Transfer.SENDING:
			v.add_child(Kit.flow(Kit.label(t.note, 26)))
			_progress(v)
		Transfer.DONE, Transfer.FAILED:
			_end(v)
			if t.state == Transfer.FAILED: v.add_child(Kit.button("Crear otro código", func() -> void: t.give(SaveGame.data, _me()), 27, true))
		_: v.add_child(Kit.button("Crear un código", func() -> void: t.give(SaveGame.data, _me()), 27, true))
	m._gap(v)
	v.add_child(Kit.button("Volver" if t.state in [Transfer.DONE, Transfer.FAILED, Transfer.OFF] else "Cancelar", m.back))


func _start() -> void:
	_code = Transfer.clean(_code)
	if _code.length() != Transfer.LEN:
		m.toast("El código tiene seis letras y números")
		return
	_link().take(_code, _me())


func page_take() -> void:
	var v: VBoxContainer = m._panel(760, "Traer la partida", "")
	var t := _link()
	match t.state:
		Transfer.OFF, Transfer.FAILED:
			if t.state == Transfer.FAILED: _end(v)
			v.add_child(Kit.flow(Kit.label("En el dispositivo que tiene la partida buena entra en Ajustes, Partida, Pasar la partida, y elige «Enviar». Escribe aquí el código que te dé.", 24)))
			var h := HBoxContainer.new()
			var e: Control = m.net._field(_code, "Código", 8, func(x: String) -> void: _code = x, 260)
			if e is LineEdit: e.text_submitted.connect(func(_x: String) -> void: _start())
			h.add_child(e)
			h.add_child(Kit.button("Conectar", _start, 28, true))
			v.add_child(h)
		Transfer.LINKING: v.add_child(Kit.flow(Kit.label(t.note, 27)))
		Transfer.SENDING:
			v.add_child(Kit.flow(Kit.label(t.note, 27)))
			_progress(v)
		Transfer.READY:
			v.add_child(Kit.flow(Kit.label("La que llega", 23, Kit.DIM)))
			v.add_child(Kit.flow(Kit.label(SaveGame.summary(t.got), 27, Kit.TXT, "Bold")))
			v.add_child(Kit.flow(Kit.label("La que hay ahora aquí, que se sustituye", 23, Kit.DIM)))
			v.add_child(Kit.flow(Kit.label(SaveGame.summary(SaveGame.data), 27)))
			v.add_child(Kit.button("Usar la que llega", func() -> void:
				if not SaveGame.replace(t.got): return
				t.confirm(), 28, true))
			v.add_child(Kit.flow(Kit.label("La de aquí queda apartada: puedes recuperarla en Ajustes, Partida.", 20, Kit.DIM)))
		Transfer.DONE:
			_end(v)
			v.add_child(Kit.button("Ir al menú", m.after_save_change, 28, true))
			return
	m._gap(v)
	v.add_child(Kit.button("Volver" if t.state in [Transfer.FAILED, Transfer.OFF] else "Cancelar", m.back))


# --- Cuenta en la nube --------------------------------------------------------------------------
func cloud_changed() -> void:
	_cloud_dirty = true
	if Cloud.state == Cloud.CONFLICT: _ask_later = true


func cloud_pulled(from: String) -> void:
	m.after_save_change()
	m.toast("Partida al día desde la nube · " + from)


func _copy() -> void:
	if Settings.is_web(): JavaScriptBridge.eval("navigator.clipboard.writeText(%s).catch(()=>prompt('Copia la clave',%s))" % [JSON.stringify(Cloud.key), JSON.stringify(Cloud.key)])
	else: DisplayServer.clipboard_set(Cloud.key)
	m.toast("Clave copiada")


static func ago(t: int) -> String:
	var s := maxi(0, int(Time.get_unix_time_from_system()) - t)
	if s < 90: return "ahora mismo"
	if s < 5400: return "hace %d minutos" % roundi(s / 60.0)
	if s < 129600: return "hace " + Career.n_of(roundi(s / 3600.0), "hora", "horas")
	return "hace %d días" % roundi(s / 86400.0)


func page_cloud() -> void:
	var v: VBoxContainer = m._panel(760, "Cuenta en la nube", "")
	if Cloud.state == Cloud.BUSY:
		v.add_child(Kit.flow(Kit.label(Cloud.note, 28, Kit.TXT, "Bold")))
		m._gap(v)
		v.add_child(Kit.button("Volver", m.back))
		return
	var c: VBoxContainer = m._scroll(v)
	if Cloud.state == Cloud.CONFLICT: _cloud_choose(c)
	elif Cloud.on(): _cloud_on(c)
	else: _cloud_off(c)
	v.add_child(Kit.button("Decidir más tarde" if Cloud.state == Cloud.CONFLICT else "Volver", m.back))


func _cloud_off(c: Container) -> void:
	if Cloud.note != "": c.add_child(Kit.flow(Kit.label(Cloud.note, 25, Kit.ACC, "Bold")))
	c.add_child(Kit.flow(Kit.label("La misma partida en el PC, el móvil y el navegador. Se guarda sola en la nube y la encuentras al abrir el juego en cualquiera de ellos.", 24)))
	if Cloud.google != "":
		c.add_child(Kit.button("Entrar con Google", _google, 28, true))
		c.add_child(Kit.flow(Kit.label("Si esa cuenta ya guarda una partida, se abre aquí; si no, se guarda esta. El juego no recibe tu nombre ni tu correo.", 20, Kit.DIM)))
		m._gap(c, 8)
		c.add_child(Kit.label("Sin Google", 25, Kit.TXT, "Black"))
	c.add_child(Kit.button("Crear una cuenta con clave" if Cloud.google != "" else "Crear una cuenta", func() -> void:
		_show = true
		_to_cloud()
		Cloud.create(), 28, Cloud.google == ""))
	c.add_child(Kit.flow(Kit.label("No hace falta correo ni contraseña: se crea una clave y con ella entras en los demás dispositivos.", 20, Kit.DIM)))
	m._gap(c, 8)
	c.add_child(Kit.label("Ya tengo una clave", 25, Kit.TXT, "Black"))
	var h := HBoxContainer.new()
	var e: Control = m.net._field(_key, "Clave", 24, func(x: String) -> void: _key = x, 420)
	if e is LineEdit: e.text_submitted.connect(func(_x: String) -> void: _enter())
	h.add_child(e)
	h.add_child(Kit.button("Entrar", _enter, 28))
	c.add_child(h)
	m._gap(c, 8)
	c.add_child(_privacy())


func _enter() -> void:
	var k := _key
	if Cloud.clean(k).length() == Cloud.LEN:
		_key = ""
		_to_cloud()
	_show = false
	Cloud.enter(k)


## Lo que pase con la cuenta se ve en su pantalla: la clave recién creada o qué partida elegir
func _to_cloud() -> void:
	if m.stack[-1] == page_saves: m.go(page_cloud)


func _cloud_on(c: Container) -> void:
	if Cloud.state == Cloud.OFFLINE:
		c.add_child(Kit.flow(Kit.label(Cloud.note, 25, Kit.BAD, "Bold")))
		c.add_child(Kit.flow(Kit.label("Puedes seguir jugando: se guarda aquí y se subirá cuando se pueda.", 22, Kit.DIM)))
	else: c.add_child(Kit.label("Partida al día", 28, Kit.OK, "Bold"))
	if Cloud.when > 0: m._fact(c, "Última copia", "%s · %s" % [Cloud.device, ago(Cloud.when)])
	c.add_child(Kit.button("Sincronizar ahora", Cloud.sync, 26, true))
	m._gap(c, 8)
	c.add_child(Kit.label("Tu clave", 25, Kit.TXT, "Black"))
	var k := Kit.label(Cloud.pretty(Cloud.key) if _show else "•••• •••• •••• ••••", 40, Kit.ACC, "Black")
	c.add_child(k)
	var h := HBoxContainer.new()
	h.add_child(Kit.button("Ocultar" if _show else "Enseñar", func() -> void:
		_show = not _show
		m._rebuild(), 24))
	h.add_child(Kit.button("Copiar", _copy, 24))
	c.add_child(h)
	var h2 := HBoxContainer.new()
	h2.add_child(Kit.button("Copiar el enlace", _copy_link, 24))
	h2.add_child(Kit.button("Código QR", m.go.bind(page_qr), 24))
	c.add_child(h2)
	c.add_child(Kit.flow(Kit.label("Apúntala y no la enseñes: quien la tenga puede entrar en tu partida" + (". Si la pierdes, entra con Google y vuelves a verla aquí." if Cloud.linked else ", y si la pierdes nadie puede recuperarla."), 20, Kit.DIM)))
	m._gap(c, 8)
	if Cloud.linked:
		c.add_child(Kit.label("Google", 25, Kit.TXT, "Black"))
		c.add_child(Kit.flow(Kit.label("Unida a tu cuenta de Google: con ella entras en cualquier dispositivo, sin escribir la clave.", 22, Kit.OK)))
		c.add_child(Kit.button("Separar de Google", m.go.bind(page_google_off), 24))
		m._gap(c, 8)
	elif Cloud.google != "":
		c.add_child(Kit.label("Google", 25, Kit.TXT, "Black"))
		c.add_child(Kit.flow(Kit.label("Únela a tu cuenta de Google para entrar con ella en vez de con la clave, y para no perderla.", 22, Kit.DIM)))
		c.add_child(Kit.button("Unir a mi cuenta de Google", _google, 26))
		m._gap(c, 8)
	c.add_child(Kit.button("Salir de la cuenta en este dispositivo", m.go.bind(page_cloud_leave), 24))
	c.add_child(Kit.button("Borrar la cuenta de la nube", m.go.bind(page_cloud_erase), 24))
	c.add_child(_privacy())


func _privacy() -> Button:
	return Kit.button("Qué se guarda en la nube", func() -> void: GoogleLogin.opener.call(GoogleLogin.PRIVACY), 22)


func _cloud_choose(c: Container) -> void:
	c.add_child(Kit.flow(Kit.label("Has jugado en dos sitios sin que se pusieran de acuerdo. Elige con cuál sigues; la otra queda apartada en este dispositivo.", 25)))
	c.add_child(Kit.flow(Kit.label("En la nube, desde «%s»" % Cloud.their.get("equipo", ""), 22, Kit.DIM)))
	c.add_child(Kit.flow(Kit.label(SaveGame.summary(Cloud.theirs), 26, Kit.TXT, "Bold")))
	c.add_child(Kit.button("Seguir con la de la nube", Cloud.choose.bind(true), 27))
	m._gap(c, 6)
	c.add_child(Kit.label("En este dispositivo", 22, Kit.DIM))
	c.add_child(Kit.flow(Kit.label(SaveGame.summary(SaveGame.data), 26, Kit.TXT, "Bold")))
	c.add_child(Kit.button("Seguir con la de aquí", Cloud.choose.bind(false), 27))


# --- Entrar con Google --------------------------------------------------------------------------
func _google() -> void:
	if goo == null:
		goo = GoogleLogin.new()
		goo.changed.connect(func() -> void: _goo_dirty = true)
		m.add_child(goo)
	_show = false
	m.go(page_google)
	goo.start()


## Lo que ha pasado en la otra ventana
func _goo_step() -> void:
	_goo_dirty = false
	if goo.state == GoogleLogin.OFF:      # cancelado en la ventana de Google
		m.back()
		return
	if goo.state == GoogleLogin.DONE:
		var was_on: bool = Cloud.linked and Cloud.state == Cloud.IDLE
		goo.state = GoogleLogin.OFF
		m.stack.pop_back()
		if m.stack[-1] == page_saves and not was_on: m.stack.append(page_cloud)      # ahí se ve cómo entra y, si hace falta, se elige partida
		if was_on: m.toast("Partida unida a tu cuenta de Google")
	m._rebuild()


func page_google() -> void:
	var v: VBoxContainer = m._panel(760, "Entrar con Google", "")
	match goo.state:
		GoogleLogin.WAITING:
			if GoogleLogin.inside(): v.add_child(Kit.flow(Kit.label("Pulsa el botón de Google que ha salido encima del juego.", 25)))
			else:
				v.add_child(Kit.flow(Kit.label("Se ha abierto una página en tu navegador. Comprueba que enseña este código, entra con Google y vuelve aquí.", 25)))
				var k := Kit.label(goo.code(), 72, Kit.ACC, "Black")
				k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(k)
				v.add_child(Kit.button("Abrir la página otra vez", goo.open, 26))
				v.add_child(Kit.button("Copiar la dirección", func() -> void:
					DisplayServer.clipboard_set(goo.link())
					m.toast("Dirección copiada: pégala en un navegador"), 26))
				v.add_child(Kit.flow(Kit.label("Vale diez minutos. No cierres esta pantalla.", 21, Kit.DIM)))
		GoogleLogin.OTHER:
			if goo.note != "": v.add_child(Kit.flow(Kit.label(goo.note, 25, Kit.ACC, "Bold")))
			v.add_child(Kit.flow(Kit.label("Esa cuenta de Google ya guarda otra partida.", 28, Kit.TXT, "Bold")))
			v.add_child(Kit.flow(Kit.label("Si entras en ella, este dispositivo deja la cuenta en la que está ahora. Apunta antes su clave: sin ella no podrás volver.", 23)))
			v.add_child(Kit.label(Cloud.pretty(Cloud.key), 40, Kit.ACC, "Black"))
			v.add_child(Kit.button("Copiar la clave", _copy, 24))
			v.add_child(Kit.button("Entrar en la partida de Google", goo.switch_over, 27))
		GoogleLogin.BUSY: v.add_child(Kit.flow(Kit.label(goo.note, 27, Kit.TXT, "Bold")))
		GoogleLogin.FAILED:
			v.add_child(Kit.flow(Kit.label(goo.note, 27, Kit.BAD, "Bold")))
			v.add_child(Kit.button("Volver a empezar", goo.start, 27, true))
	m._gap(v)
	v.add_child(Kit.button("Quedarme como estoy" if goo.state == GoogleLogin.OTHER else "Cancelar" if goo.state == GoogleLogin.WAITING else "Volver", m.back, 28))


func page_google_off() -> void:
	var v: VBoxContainer = m._panel(720, "Separar de Google", "")
	v.add_child(Kit.flow(Kit.label("La partida sigue en la nube, pero solo podrás entrar con su clave. Apúntala antes: si la pierdes nadie puede recuperarla.", 25)))
	v.add_child(Kit.label(Cloud.pretty(Cloud.key), 40, Kit.ACC, "Black"))
	v.add_child(Kit.button("Copiar la clave", _copy, 24))
	m._gap(v)
	v.add_child(Kit.button("Volver sin cambiar nada", m.back, 28, true))
	v.add_child(Kit.button("Separar de Google", func() -> void:
		Cloud.unlink()
		m.back(), 28))


func page_cloud_leave() -> void:
	var v: VBoxContainer = m._panel(720, "Salir de la cuenta")
	v.add_child(Kit.flow(Kit.label("La partida se queda en este dispositivo y en la nube, pero dejarán de ir juntas. Para volver a entrar necesitas %s." % ("Google o la clave" if Cloud.linked else "la clave"), 25)))
	m._gap(v)
	v.add_child(Kit.button("Volver", m.back, 28, true))
	v.add_child(Kit.button("Salir de la cuenta", func() -> void:
		Cloud.leave()
		m.back(), 28))


func page_cloud_erase() -> void:
	var v: VBoxContainer = m._panel(720, "Borrar la cuenta")
	v.add_child(Kit.flow(Kit.label("Se borran para siempre la cuenta y la partida de la nube, y los demás dispositivos dejan de sincronizarse. Cada uno conserva la partida que tenga.", 25)))
	m._gap(v)
	v.add_child(Kit.button("Volver sin borrar nada", m.back, 28, true))
	if int(Market.data().ads) > 0: v.add_child(Kit.flow(Kit.label("Tienes %s en el mercado, que también se borraría. Recógelo antes si lo quieres." % Career.n_of(int(Market.data().ads), "coche", "coches"), 24, Kit.BAD, "Bold")))
	v.add_child(Kit.button("Borrar la cuenta", func() -> void:
		Cloud.erase()
		m.back(), 28))


func page_previous() -> void:
	var v: VBoxContainer = m._panel(760, "Recuperar la anterior", "")
	var d := SaveGame.previous()
	if d.is_empty():
		v.add_child(Kit.flow(Kit.label("No queda ninguna partida anterior que se pueda leer.", 25)))
	else:
		v.add_child(Kit.flow(Kit.label("La anterior", 23, Kit.DIM)))
		v.add_child(Kit.flow(Kit.label(SaveGame.summary(d), 27, Kit.TXT, "Bold")))
		v.add_child(Kit.flow(Kit.label("La de ahora", 23, Kit.DIM)))
		v.add_child(Kit.flow(Kit.label(SaveGame.summary(SaveGame.data), 27)))
		v.add_child(Kit.button("Cambiar a la anterior", func() -> void:
			SaveGame.replace(d)
			m.after_save_change(), 28))
		v.add_child(Kit.flow(Kit.label("La de ahora pasa a ser la anterior, así que puedes volver a cambiar.", 20, Kit.DIM)))
	m._gap(v)
	v.add_child(Kit.button("Volver", m.back, 28, true))
