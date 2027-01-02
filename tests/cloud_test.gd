extends Node
## Cuenta en la nube con el juego de verdad, por los botones. Cada paso es un arranque nuevo del juego en el dispositivo A, B o C.
##   paso=<nombre>  comun=<carpeta>  nube=http://127.0.0.1:<puerto>
var m: Control
var arg := {}
var fails := 0
var asked := false
var got := ""
var money0 := 0


func ok(c: bool, t: String) -> void:
	if not c: fails += 1
	print("%s  %s: %s" % ["bien" if c else "MAL ", arg.paso, t])


func until(f: Callable, secs := 12.0) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		if f.call(): return true
		await get_tree().process_frame
	return f.call()


func frames(n := 5) -> void:
	for i in n: await get_tree().process_frame


func press(t: String) -> void:
	var l: Array = m.layer.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with(t) and b.is_visible_in_tree())
	l.sort_custom(func(a: Button, b: Button) -> bool: return a.text.length() < b.text.length())      # si uno se llama justo así, ese
	if l.size():
		l[0].pressed.emit()
		await frames()
		if m.stack.size() and m.stack[-1] == m.safety.page_rules:      # la primera vez que se va a publicar algo
			ok(not Safety.agreed(), "antes de publicar, las normas")
			await press("Acepto las normas")
		return
	ok(false, "no hay botón «%s»" % t)


func says(t: String) -> bool:
	return m.layer.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return t in l.text)


func share(k: String, v: Variant = null) -> Variant:
	if v != null:
		var f := FileAccess.open(arg.comun + "/" + k, FileAccess.WRITE)
		f.store_string(JSON.stringify(v))
		return v
	return JSON.parse_string(FileAccess.get_file_as_string(arg.comun + "/" + k))


func idle() -> bool: return Cloud.state == Cloud.IDLE


func earn(n: int) -> void:
	SaveGame.data.money = int(SaveGame.data.money) + n
	SaveGame.save_game()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var q := a.split("=", true, 1)
		arg[q[0]] = q[1] if q.size() > 1 else ""
	Cloud.pulled.connect(func(d: String) -> void: got = d)
	money0 = int(SaveGame.data.money)      # antes de que la nube responda
	if arg.paso in ["a_crea", "c_entra", "e_funda", "f_entra"]:
		SaveGame.new_game()
		SaveGame.data.money = 500000 if arg.paso != "f_entra" else Career.START_MONEY
		Career.buy("hoshiro_mame" if arg.paso == "a_crea" else "solenne_pico", 1)
	if arg.paso == "d_perdida_y_juega": earn(777)      # antes de la primera consulta a la nube
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(1600, 900)
	await frames(6)
	await call("_" + arg.paso)
	print("fin %s fallos %d" % [arg.paso, fails])
	get_tree().quit(1 if fails else 0)


func _page() -> void:
	m.go(m.page_settings)
	await frames()
	await press("Partida")
	await press("Guardar y cargar")
	if Cloud.on() or Cloud.state == Cloud.CONFLICT: await press("Ver mi clave")


func _a_crea() -> void:
	await _page()
	await press("Crear una cuenta")
	ok(await until(idle), "cuenta creada y partida subida")
	await frames()
	ok(Cloud.rev == 1 and says("Partida al día") and says(Cloud.pretty(Cloud.key)), "la pantalla lo dice y enseña la clave")
	await press("Ocultar")
	ok(not says(Cloud.pretty(Cloud.key)), "la clave se oculta")
	share("clave", Cloud.key)
	share("dinero", SaveGame.data.money)
	SaveGame.save_game()
	Cloud._wait = 0.01
	await until(func() -> bool: return Cloud.state == Cloud.BUSY, 3.0)
	await until(idle)
	ok(Cloud.rev == 1, "guardar sin que cambie nada no sube otra copia")
	await _look_around()


func _b_entra() -> void:
	await _page()
	m.saves._key = "aaaa bbbb"
	await press("Abrir con la clave")
	ok(says("La clave tiene 16"), "clave corta: lo explica")
	m.saves._key = "AAAABBBBCCCCDDDD"
	await press("Abrir con la clave")
	ok(await until(func() -> bool: return Cloud.state == Cloud.OFF), "clave falsa")
	await frames()
	ok(says("no corresponde a ninguna cuenta") and not Cloud.on(), "clave falsa: lo explica y no entra")
	var k: String = share("clave")
	m.saves._key = "%s-%s-%s-%s" % [k.left(4).to_lower(), k.substr(4, 4), k.substr(8, 4), k.substr(12)]
	await press("Abrir con la clave")
	ok(await until(func() -> bool: return idle() and got != ""), "entra con la clave en minúsculas y con guiones")
	ok(int(SaveGame.data.money) == int(share("dinero")) and Career.garage().size() == 1 and Career.garage()[0].id == "hoshiro_mame", "recién instalado, trae la partida sin preguntar")
	ok(m.stack.size() == 1, "vuelve al inicio con ella")
	earn(111)
	ok(await until(func() -> bool: return Cloud.rev == 2 and idle(), 15.0), "lo que gana aquí se sube solo")
	share("dinero", SaveGame.data.money)


func _a_recibe() -> void:
	ok(await until(func() -> bool: return got != ""), "al abrir, trae sola la de «%s»" % got)
	ok(int(SaveGame.data.money) == int(share("dinero")) and Cloud.rev == 2, "con el dinero ganado en el otro")
	ok(not SaveGame.has_previous(), "sin apartar nada: es la misma partida")


func _a_sin_red() -> void:      # arranca con el servicio inalcanzable
	ok(await until(func() -> bool: return Cloud.state == Cloud.OFFLINE), "sin conexión lo sabe")
	earn(7)
	await _page()
	ok(says("No se ha podido llegar") and says("Puedes seguir jugando"), "y lo explica")
	share("dinero_a", SaveGame.data.money)


func _a_vuelve() -> void:
	ok(await until(func() -> bool: return idle() and Cloud.rev == 3), "al volver la conexión sube lo pendiente")
	ok(int(SaveGame.data.money) == int(share("dinero_a")), "sin perderlo")


func _b_avanza() -> void:
	ok(await until(func() -> bool: return got != ""), "se pone al día")
	earn(1000)
	m.quit()      # sale nada más guardar: la copia se sube al cerrar
	await until(func() -> bool: return Cloud.rev == 4, 3.0)
	share("dinero", SaveGame.data.money)
	ok(Cloud.rev == 4, "al salir del juego sube lo último")


func _a_choca() -> void:
	ok(await until(func() -> bool: return Cloud.state == Cloud.CONFLICT), "los dos han jugado por su lado: lo detecta")
	ok(await until(func() -> bool: return m.stack[-1] == m.saves.page_cloud, 3.0), "y pregunta al llegar al inicio")
	await frames()
	var mine := int(SaveGame.data.money)
	ok(mine == int(share("dinero_a")) and says("Seguir") == false and says("En este dispositivo"), "sin haber tocado nada")
	await press("Seguir con la de la nube")
	ok(await until(idle), "elige la de la nube")
	ok(int(SaveGame.data.money) == int(share("dinero")) and int(SaveGame.previous().money) == mine, "la de aquí queda apartada")
	earn(5)
	await until(func() -> bool: return Cloud.rev == 5 and idle(), 15.0)
	ok(Cloud.rev == 5, "y sigue sincronizando")
	share("dinero", SaveGame.data.money)


func _a_solo_gana() -> void:      # sin red
	await until(func() -> bool: return Cloud.state == Cloud.OFFLINE)
	earn(3)
	share("dinero_a", SaveGame.data.money)
	ok(true, "juega sin conexión")


func _c_entra() -> void:
	var mine := int(SaveGame.data.money)
	await _page()
	m.saves._key = share("clave")
	await press("Abrir con la clave")
	ok(await until(func() -> bool: return Cloud.state == Cloud.CONFLICT), "un dispositivo que ya tenía partida: pregunta")
	await frames()
	await press("Seguir con la de aquí")
	ok(await until(idle), "sube la suya")
	ok(Cloud.rev == 6 and int(SaveGame.data.money) == mine and int(SaveGame.previous().money) == int(share("dinero")), "y la de la nube queda apartada aquí")
	share("dinero", SaveGame.data.money)


func _c_grande() -> void:
	await until(idle)
	for k in 60:
		var g := []
		for i in 6000: g.append(snappedf(randf_range(-900, 900), 0.01))
		SaveGame.data.records["pista%d|solenne_pico|seco" % k] = {"time": 90.0 + k, "sectors": [30.0, 30.0, 30.0], "date": "2026-12-%02d" % (1 + k / 3), "ghost": g}
	SaveGame.save_game()
	var raw := JSON.stringify(SaveGame.data).length()
	var t := Time.get_ticks_msec()
	var w := Cloud._wrap(SaveGame.data)
	print("     partida de %.1f MB, %.2f MB en la nube, %d ms" % [raw / 1e6, w.length() / 1e6, Time.get_ticks_msec() - t])
	ok(w.length() <= Cloud.LIMIT and w != "", "una partida enorme se recorta hasta que cabe")
	var rev := Cloud.rev
	ok(await until(func() -> bool: return Cloud.rev == rev + 1 and idle(), 20.0), "y se sube")
	var full := func() -> int: return SaveGame.data.records.values().filter(func(r: Dictionary) -> bool: return r.ghost.size() == 6000).size()
	ok(full.call() == 60, "aquí conserva todos los fantasmas")
	var d := await Cloud._fetch()
	var n: int = d.records.values().filter(func(r: Dictionary) -> bool: return r.ghost.size() == 6000).size()
	ok(d.records.size() == 60 and n > 5 and n < 60 and d.records["pista59|solenne_pico|seco"].ghost.size() == 6000 and d.records["pista0|solenne_pico|seco"].ghost.is_empty(), "en la nube, todos los tiempos y los %d fantasmas más recientes" % n)
	Cloud._take(d)
	ok(full.call() == 60, "y al traerla de vuelta no se pierde ninguno")
	await until(func() -> bool: return Cloud._wait < 0.0 and idle(), 15.0)
	ok(Cloud.rev == rev + 1, "ni la vuelve a subir")


func _b_borra() -> void:
	ok(await until(func() -> bool: return got != "", 20.0), "se pone al día")
	await _page()
	await press("Borrar la cuenta de la nube")
	await press("Borrar la cuenta")
	ok(await until(func() -> bool: return Cloud.state == Cloud.OFF), "cuenta borrada")
	await frames()
	ok(says("Cuenta borrada") and SaveGame.data.records.size() == 60, "y la partida sigue aquí")


func _a_huerfano() -> void:
	ok(await until(func() -> bool: return Cloud.state == Cloud.OFF), "la cuenta ya no existe: sale de ella")
	ok(int(SaveGame.data.money) == int(share("dinero_a")) and not Cloud.on(), "y conserva su partida")
	await _page()
	ok(says("ya no existe"), "lo explica")


# --- Entrar con Google ----------------------------------------------------------------------------------------------------
var opened := ""


## Lo que hace la página del navegador cuando quien juega pulsa el botón de Google
func _page_does(sub: String) -> int:
	var h := HTTPRequest.new()
	add_child(h)
	h.request("%s/token?sub=%s&nonce=%s" % [arg.google, sub, opened.get_slice("#", 1)])
	var t: Array = await h.request_completed
	h.request(Cloud.url + "/google/entrega", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify({"token": (t[3] as PackedByteArray).get_string_from_utf8(), "vale": opened.get_slice("#", 1)}))
	var r: Array = await h.request_completed
	h.queue_free()
	return r[1]


func _to_google(first := "Entrar con Google") -> void:
	GoogleLogin.opener = func(u: String) -> void: opened = u
	ok(await until(func() -> bool: return Cloud.google != "" and Cloud.state in [Cloud.OFF, Cloud.IDLE]), "el servicio dice que se puede entrar con Google")
	await _page()
	opened = ""
	await press(first)
	ok(opened.begins_with(GoogleLogin.PAGE + "?api=http%3A%2F%2F127.0.0.1") and opened.get_slice("#", 1).length() == 64 and says(m.saves.goo.code()), "abre la página y enseña el código %s" % m.saves.goo.code())
	ok(not m.saves.goo._secret in opened, "sin el secreto en la dirección")


func _g_nueva() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 500000
	Career.buy("hoshiro_mame", 1)
	await _to_google()
	await press("Cancelar")
	ok(m.saves.goo.state == GoogleLogin.OFF and m.stack[-1] == m.saves.page_saves and not Cloud.on(), "se puede dejar")
	ok(await _page_does("777001") == 200, "si se entra después de cancelar")
	await get_tree().create_timer(4.0).timeout
	ok(not Cloud.on(), "no pasa nada")
	await press("Entrar con Google")
	m.saves.goo._left = 0.01
	await frames(10)
	ok(says("Ha pasado demasiado tiempo"), "si se deja pasar el plazo, lo dice")
	await press("Volver a empezar")
	ok(await _page_does("777001") == 200, "Google confirma")
	ok(await until(func() -> bool: return Cloud.on() and idle() and Cloud.rev == 1, 15.0), "cuenta creada y partida subida")
	await frames()
	ok(Cloud.linked and m.stack[-1] == m.saves.page_cloud and says("Partida al día") and says("Unida a tu cuenta de Google"), "la pantalla lo dice")
	await press("Enseñar")
	ok(says(Cloud.pretty(Cloud.key)), "y la clave también existe")
	share("g_clave", Cloud.key)
	share("g_dinero", SaveGame.data.money)


func _h_entra() -> void:
	await _to_google()
	ok(await _page_does("777001") == 200, "Google confirma")
	ok(await until(func() -> bool: return idle() and got != "", 15.0), "en otro dispositivo trae la partida")
	ok(Cloud.key == share("g_clave") and int(SaveGame.data.money) == int(share("g_dinero")) and Career.owns("hoshiro_mame") and Cloud.linked, "la misma, con la misma clave")


## Un dispositivo con cuenta de clave: la une, la separa y luego elige la partida que ya tenía Google
func _i_une() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 400000
	Career.buy("solenne_pico", 1)
	await _page()
	await press("Crear una cuenta")
	ok(await until(idle), "cuenta con clave")
	await frames()
	ok(not Cloud.linked and says("Únela a tu cuenta de Google"), "ofrece unirla")
	var mine := Cloud.key
	await _to_google("Unir a mi cuenta")
	ok(await _page_does("777002") == 200, "Google confirma")
	ok(await until(func() -> bool: return Cloud.linked and m.stack[-1] != m.saves.page_google, 15.0) and Cloud.key == mine, "unida, con la misma clave")
	await frames()
	ok(says("Unida a tu cuenta de Google"), "y lo dice")
	await press("Separar de Google")
	ok(says(Cloud.pretty(mine)), "antes de separarla enseña la clave")
	await press("Separar de Google")
	ok(await until(func() -> bool: return not Cloud.linked, 5.0) and Cloud.key == mine, "separada: sigue dentro con su clave")
	await _to_google("Unir a mi cuenta")
	ok(await _page_does("777001") == 200, "Google confirma con la cuenta del otro")
	ok(await until(func() -> bool: return m.saves.goo.state == GoogleLogin.OTHER, 15.0), "esa ya guarda otra partida: pregunta")
	await frames()
	ok(says("ya guarda otra partida") and says(Cloud.pretty(mine)) and Cloud.key == mine, "enseña la clave de la de aquí y no ha cambiado nada")
	await press("Quedarme como estoy")
	ok(Cloud.key == mine and idle(), "se puede quedar")
	await press("Unir a mi cuenta")
	await _page_does("777001")
	await until(func() -> bool: return m.saves.goo.state == GoogleLogin.OTHER, 15.0)
	await frames()
	await press("Entrar en la partida de Google")
	ok(await until(func() -> bool: return Cloud.state == Cloud.CONFLICT, 15.0) and Cloud.key == share("g_clave"), "entra en la otra y pregunta con qué partida seguir")
	await until(func() -> bool: return m.stack[-1] == m.saves.page_cloud, 3.0)
	await frames()
	await press("Seguir con la de la nube")
	ok(await until(idle) and int(SaveGame.data.money) == int(share("g_dinero")) and Cloud.linked, "y sigue con ella")


# --- El dispositivo ha perdido su copia, pero no la cuenta ---------------------------------------
## El archivo de la partida no está: nunca se sube la vacía, se trae la de la nube
func _d_perdida() -> void:
	var was: Dictionary = share("nube_ok")
	ok(Cloud.on() and SaveGame.fresh, "se abre con la cuenta y sin partida")
	await until(func() -> bool: return got != "" or Cloud.state == Cloud.CONFLICT)
	await until(idle)
	ok(got != "" and Cloud.state == Cloud.IDLE, "trae la de la nube sin preguntar")
	ok(int(SaveGame.data.money) == int(was.money) and SaveGame.data.garage.size() == int(was.cars), "con su dinero y sus coches")
	ok(Cloud.rev == int(was.rev), "y sin haber subido nada")


## La partida del disco es anterior a la última sincronizada
func _d_atrasada() -> void:
	var was: Dictionary = share("nube_ok")
	ok(money0 != int(was.money), "se abre con una copia vieja")
	await until(func() -> bool: return got != "" or Cloud.state == Cloud.CONFLICT)
	await until(idle)
	ok(got != "" and int(SaveGame.data.money) == int(was.money) and Cloud.rev == int(was.rev), "trae la de la nube sin subir la vieja")
	ok(SaveGame.has_previous(), "y la vieja queda apartada")


## Sin partida, y se empieza a jugar antes de llegar a la nube: se pregunta
func _d_perdida_y_juega() -> void:
	var was: Dictionary = share("nube_ok")
	await until(func() -> bool: return Cloud.state == Cloud.CONFLICT or got != "")
	ok(Cloud.state == Cloud.CONFLICT and int(Cloud.their.rev) == int(was.rev), "ha jugado antes de sincronizar: pregunta y no pisa nada")


## Deja anotado lo que hay en la nube
func _d_entra() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 500000
	Career.buy("hoshiro_mame", 1)
	Cloud.create()
	await until(func() -> bool: return Cloud.state == Cloud.IDLE and Cloud.rev > 0)
	share("vieja", SaveGame.data)
	await get_tree().create_timer(2.1).timeout
	earn(4321)
	Cloud.sync()
	await until(func() -> bool: return Cloud.state == Cloud.IDLE and Cloud.rev > 1)
	ok(Cloud.rev == 2 and not Cloud.pending(), "cuenta con dos guardados")
	share("nube_ok", {"money": SaveGame.data.money, "cars": SaveGame.data.garage.size(), "rev": Cloud.rev})


## Mirar no es jugar: pasear por todas las páginas no puede dar la partida por cambiada
func _look_around() -> void:
	var seen := []
	for p: Callable in [m.rally.page_rally, m.sponsors.page_sponsors, m.cups.page_cups, m.garage.page_garage, m.shop.page_shop, m.dealer.page_dealer, m.career.page_progress, m.practice.page_practice, m.roam.page_setup, m.seasons.page_week, m.seasons.page_event.bind(0), m.times.page_table, m.times.page_me, m.market.page_market, m.market.page_mine, m.net.page_net, m.page_settings, m.page_home]:
		m.stack = [m.page_home, p]
		m._rebuild()
		await frames(3)
		if Cloud.pending(): seen.append(p.get_method())
	for t in 3:
		m.rally.tab = t
		m.stack = [m.page_home, m.rally.page_rally]
		m._rebuild()
		await frames(3)
		if Cloud.pending(): seen.append("rally %d" % t)
	ok(seen.is_empty(), "mirar las páginas no cuenta como haber jugado %s" % [seen])
	SaveGame.data.money += 10
	var a := Cloud.pending()
	SaveGame.data.money -= 10
	SaveGame.data.team.name = "X"
	var b := Cloud.pending()
	SaveGame.data.team.name = ""
	Sponsors.data().active.append({"brand": 0})
	var c := Cloud.pending()
	Sponsors.data().active.clear()
	ok(a and b and c and not Cloud.pending(), "pero ganar dinero, tener equipo o firmar un contrato sí")


## Partidas guardadas por la versión 0.15 (carpeta «viejas»): al abrirlas con esta no parece que se haya jugado
func _v_vieja() -> void:
	for f in DirAccess.get_directories_at(arg.viejas):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arg.viejas.path_join(f).path_join("partida.json")))
		var n: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arg.viejas.path_join(f).path_join("nube.json")))
		SaveGame._adopt(d.duplicate(true))
		Cloud.mark = n.mark
		Cloud.renew()
		var a := Cloud.pending()
		Team.data()
		Rally.data()
		Sponsors.refresh(true)
		Cups.state()
		Scrap.data()
		ok(not a and not Cloud.pending() and Cloud.print_of(d) == Cloud.print_of(SaveGame.data), "la partida %s de la 0.15 no se da por cambiada" % f)
		SaveGame.data.money += 1
		ok(Cloud.pending(), "y al jugar sí")


# --- Equipo de rally ------------------------------------------------------------------------------------------------------
func _team_tab() -> void:
	m.rally.tab = 2
	m.stack = [m.page_home, m.rally.page_rally]
	m._rebuild()
	await frames()


func _ready_team() -> bool: return not Team.busy and not Team.live.is_empty()


func _e_funda() -> void:
	SaveGame.data.money = 1900000
	SaveGame.save_game()
	await _team_tab()
	ok(says("hace falta una cuenta"), "sin cuenta lo explica")
	await press("Crear la cuenta")
	await press("Crear una cuenta")
	ok(await until(idle), "cuenta creada")
	await _team_tab()
	ok(await until(_ready_team), "pregunta por su equipo")
	await frames()
	await press("Fundar mi equipo")
	m.team._name = "Puta madre"
	m.team._alias = "Marta"
	m.team._c1 = 6
	m.team._c2 = 1
	var cash := Career.money()
	await press("Fundarlo")
	ok(await until(func() -> bool: return not Team.busy and Team.data().pend.is_empty()) and Career.money() == cash and Team.team().is_empty(), "nombre prohibido: no se funda y devuelve los créditos (%s)" % Career.fmt(Career.money()))
	await frames()
	m.team._name = "Escudería Ámbar"
	await press("Fundarlo")
	ok(await until(func() -> bool: return not Team.busy and not Team.team().is_empty()), "fundado")
	await frames()
	ok(Career.money() == cash - Team.PRICE and m.stack[-1] == m.rally.page_rally and says("Escudería Ámbar") and says("PILOTOS · 1 de 4"), "cuesta %s y se abre su página" % Career.fmt(Team.PRICE))
	share("codigo", Team.data().code)
	m.team._gift = 3
	m._rebuild()
	await frames()
	await press("Poner en la caja")
	ok(await until(func() -> bool: return not Team.busy and int(Team.team().caja) == 400000), "aporta 250.000 a la caja")
	await frames()
	await press("Nivel 1")
	ok(await until(func() -> bool: return not Team.busy and Team.level("service") == 1) and is_equal_approx(Team.perk("service"), 0.25) and int(Team.team().caja) == 220000, "sube los mecánicos a nivel 1")
	ok(Career.money() == cash - Team.PRICE - 250000, "de su bolsillo solo salió lo aportado")
	await until(func() -> bool: return idle() and not Cloud.pending(), 20.0)
	share("clave", Cloud.key)


func _f_entra() -> void:
	await _team_tab()
	await press("Crear la cuenta")
	await press("Crear una cuenta")
	await until(idle)
	Settings.data.net_name = "Iker"
	await _team_tab()
	await until(_ready_team)
	await frames()
	m.team._code = "ZZZZ ZZZZ"
	await press("Abrir con la clave")
	ok(await until(func() -> bool: return not Team.busy) and Team.team().is_empty(), "código falso: no entra")
	var c: String = share("codigo")
	m.team._code = c.left(4).to_lower() + " " + c.substr(4)
	await press("Abrir con la clave")
	ok(await until(func() -> bool: return not Team.busy and not Team.team().is_empty()), "entra con el código")
	await frames()
	ok(says("PILOTOS · 2 de 4") and says("Marta") and says("Iker") and Career.money() == Career.START_MONEY - _spent(), "ve a los demás y no le cuesta nada")
	ok(Rally.entry_fee(0) == int(Rally.LEVELS[0].entry) and is_equal_approx(Team.perk("service"), 0.25), "disfruta de las mejoras del equipo")


func _spent() -> int: return int(SaveGame.data.stats.spent)


## Corre un tramo de la semana de verdad: sale, se salta el medio y llega
func _run_stage(i: int, t0: float) -> void:
	await _team_tab()
	await until(_ready_team)
	m.go(m.team.page_week.bind(i))
	await frames()
	await press("Salir al tramo")
	ok(await until(func() -> bool: return m.game != null and m.game.ready_to_run, 60.0), "tramo cargado: %s con %s" % [m.game.cfg.stage, m.game.player.spec.display_name()])
	var ses := m.game.session as RallySession
	await until(func() -> bool: return ses.state == RaceSession.State.RUNNING, 20.0)
	await get_tree().create_timer(1.0).timeout
	var lt: StageTimer = ses.timers[ses.player]
	while lt.next < ses.sd.gates.size() - 1:
		lt.splits.append(t0 * (lt.next + 1) / 3.0)
		lt.next += 1
	lt.time = t0
	ses.player.place(ses.sd.frame(ses.sd.finish - 60.0, 0.0, 0.1), 15.0)
	ses.player.track_s = ses.sd.finish - 60.0
	ses._give_ai(ses.player, 0.8, 0.3, 1.0, 3)
	ok(await until(func() -> bool: return m.stack.size() > 0, 40.0), "llega: %s" % LapTimer.fmt(lt.last))
	await frames()


func _e_corre() -> void:
	var cash := Career.money()
	var st := JSON.stringify(SaveGame.data.garage) + str(SaveGame.data.xp) + str(SaveGame.data.records.keys())
	await _run_stage(0, 300.0)
	ok(says("¡Mejoras tu tiempo!"), "la llegada lo cuenta")
	ok(await until(func() -> bool: return Team.data().times.is_empty() and not Team.busy) and Team.times_of(0).size() == 1, "el tiempo está en el servidor")
	await press("Salir")
	ok(m.game == null and says("TIEMPOS DEL EQUIPO") and says("Marta"), "y sale en la ficha del tramo")
	ok(Career.money() == cash and JSON.stringify(SaveGame.data.garage) + str(SaveGame.data.xp) + str(SaveGame.data.records.keys()) == st, "sin dinero, experiencia ni récords para el piloto")


func _f_corre() -> void:
	await _run_stage(0, 290.0)
	ok(m._results.size() == 2 and not m._results[1].player and m._results[1].name == "Marta" and says("Marta"), "corre contra el tiempo de Marta y le gana")
	await until(func() -> bool: return Team.data().times.is_empty() and not Team.busy)
	await _team_tab()
	ok(says("1 de 3 tramos") and int(Team.week().tabla[0].ms) == int(Team.times_of(0)[0].ms) and Team.pilot(int(Team.times_of(0)[0].hueco)) == "Iker", "en la clasificación cuenta el mejor de los dos")


## Sin conexión: las mejoras valen, y lo pagado y lo corrido esperan
func _e_sin_red() -> void:
	ok(Team.level("service") == 1 and is_equal_approx(Team.perk("service"), 0.25), "sin red conserva las mejoras")
	var cash := Career.money()
	await Team.ask("aportar", {"cantidad": 50000}, 50000, "Caja del equipo de rally")
	ok(Career.money() == cash - 50000 and Team.data().pend.size() == 1, "lo aportado queda apuntado")
	Team.data().times.append({"semana": float(share("semana")), "tramo": 1.0, "ms": 280500.0, "p1": 90000.0, "p2": 190000.0})
	SaveGame.save_game()


func _e_vuelve() -> void:
	ok(await until(func() -> bool: return idle() and not Team.waiting(), 20.0), "al volver lo manda todo solo")
	await until(_ready_team)
	ok(int(Team.team().caja) == 270000 and Team.times_of(1).size() == 1, "la caja tiene %s y el tiempo está" % Career.fmt(int(Team.team().caja)))


func _f_semana() -> void:
	await _team_tab()
	await until(_ready_team)
	share("semana", int(Team.week().n))


func _f_deja() -> void:
	await _team_tab()
	await until(_ready_team)
	await frames()
	await press("Dejar el equipo")
	await press("Dejar el equipo")
	ok(await until(func() -> bool: return not Team.busy and Team.team().is_empty()), "sale")
	await frames()
	ok(says("Fundar un equipo") and Team.perk("service") == 0.0, "y pierde las mejoras")


func _e_acaba() -> void:
	await _team_tab()
	await until(_ready_team)
	await frames()
	ok(says("PILOTOS · 1 de 4"), "se queda solo")
	await press("Nombre y colores")
	m.team._name = "Los Últimos"
	m.team._c1 = 4
	await press("Guardar")
	ok(await until(func() -> bool: return not Team.busy and String(Team.data().name) == "Los Últimos" and int(Team.data().c1) == 4), "cambia nombre y colores")
	await frames()
	await press("Dejar el equipo")
	ok(says("el equipo desaparece"), "avisa de que desaparece")
	await press("Dejar el equipo")
	ok(await until(func() -> bool: return not Team.busy and Team.team().is_empty()), "y desaparece")
	Cloud.erase()
	await until(func() -> bool: return Cloud.state == Cloud.OFF)


func _e_borra() -> void: await _f_acaba()


func _f_acaba() -> void:
	Cloud.erase()
	ok(await until(func() -> bool: return Cloud.state == Cloud.OFF), "cuenta de prueba borrada")
