class_name GoogleLogin
extends Node
## Entrar con Google. El juego nunca ve la contraseña ni los datos de Google: abre una página con el botón oficial y le pasa la huella de
## un secreto que se queda aquí; cuando la página ha terminado, recoge con ese secreto la clave de la cuenta, que es la de siempre.
signal changed
enum { OFF, WAITING, OTHER, BUSY, DONE, FAILED }
const PAGE := "https://pabloskyyt00-max.github.io/Car-game/entrar.html"
const PRIVACY := "https://pabloskyyt00-max.github.io/Car-game/privacidad.html"
const LIFE := 590.0        ## segundos que vale la petición en el servidor, menos un margen
const EVERY := 3.0

static var opener := func(u: String) -> void: OS.shell_open(u)      ## las pruebas ponen aquí su navegador
var state := OFF
var note := ""
var fresh := false         ## la cuenta se acaba de crear
var _secret := ""
var _left := 0.0
var _next := 0.0
var _asking := false


func ticket() -> String: return _secret.sha256_text()


## Seis letras que se ven aquí y en la página: si no coinciden, la página la ha abierto otro
func code() -> String:
	var o := ""
	var h := ticket().hex_decode()
	for i in 6: o += Net.ABC[h[i] % Net.ABC.length()]
	return o.left(3) + " " + o.right(3)


## En la web publicada el botón se enseña encima del juego. En las aplicaciones, y en cualquier otra dirección, en el navegador:
## Google no deja usarlo dentro de una aplicación.
static func inside() -> bool:
	return Settings.is_web() and bool(JavaScriptBridge.eval("!!(window.VTX&&VTX.google&&(%s.startsWith(location.origin+'/')||location.hostname==='127.0.0.1'))" % JSON.stringify(PAGE)))


func link() -> String:
	return PAGE + ("" if Cloud.url == Cloud.SERVER else "?api=" + Cloud.url.uri_encode()) + "#" + ticket()


func start() -> void:
	_secret = Crypto.new().generate_random_bytes(32).hex_encode()
	_left = LIFE
	_next = EVERY
	_go(WAITING, "")
	open()


func open() -> void:
	if inside(): JavaScriptBridge.eval("VTX.google(%s,%s)" % [JSON.stringify(Cloud.url), JSON.stringify(ticket())])
	else: opener.call(link())


func stop() -> void:
	if inside(): JavaScriptBridge.eval("VTX.cierra&&VTX.cierra()")
	_secret = ""
	_go(OFF, "")


func _go(s: int, n: String) -> void:
	state = s
	note = n
	changed.emit()


func _process(dt: float) -> void:
	if state != WAITING: return
	_left -= dt
	_next -= dt
	if _left <= 0.0:
		_go(FAILED, "Ha pasado demasiado tiempo. Vuelve a empezar.")
		return
	if Settings.is_web() and inside():
		var s: Variant = JavaScriptBridge.eval("VTX.gestado||''")
		if s is String and s == "cerrado":
			stop()
			return
		if s is String and s == "hecho" and _next > 0.3: _next = 0.3
	if _next <= 0.0 and not _asking: _collect(false)


func _collect(go_in: bool) -> void:
	_asking = true
	var mine := _secret
	var b := {"secreto": mine}
	if go_in: b.entrar = true
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_POST, "/google", b)
	_asking = false
	_next = EVERY
	if mine != _secret or not state in [WAITING, BUSY]: return      # se ha cancelado mientras tanto
	if r.code == 200 or r.code == 201:
		if Settings.is_web(): JavaScriptBridge.eval("window.VTX&&VTX.cierra&&VTX.cierra()")
		var k := Cloud.clean(str(r.body.get("clave", "")))
		fresh = r.code == 201
		_go(DONE, "")
		if k.length() == Cloud.LEN and k != Cloud.key:
			if Cloud.on(): Cloud.leave()
			Cloud.enter(k)
		else:
			Cloud.linked = true
			Cloud._store()
			Cloud.changed.emit()
	elif r.code == 409 and r.body.get("otra", false): _go(OTHER, "")
	elif r.code == 401:
		_go(FAILED, "La cuenta de este dispositivo ya no existe. Sal de ella y vuelve a entrar.")
	elif r.code >= 400 and r.code < 500 and r.code != 429 and r.code != 408: _go(FAILED, Cloud._why(r))
	elif state == BUSY: _go(OTHER, "No se ha podido llegar a la nube. Prueba otra vez.")


## La cuenta de Google ya tenía otra partida y se quiere seguir con esa
func switch_over() -> void:
	if state != OTHER: return
	_go(BUSY, "Entrando…")
	_collect(true)
