class_name Transfer
extends Node
## Copia la partida de un dispositivo a otro con un código de un solo uso. Los dos juegos se conectan directamente (WebRTC);
## el buzón de presentación nunca ve la partida.
signal changed
enum { OFF, WAITING, LINKING, ASKED, SENDING, READY, DONE, FAILED }
const LEN := 6
const CHUNK := 16000
const LIMIT := 24000000            ## tamaño máximo de la partida ya descomprimida
const LIFE := 600.0                ## segundos que vale un código

var state := OFF
var code := ""
var note := ""
var sender := false
var other := ""                    ## nombre del otro dispositivo
var got := {}                      ## partida recibida, ya comprobada
var progress := 0.0
var url := Net.SERVER
var _sig := Signaling.new()
var _pc: WebRTCPeerConnection
var _ch: WebRTCDataChannel
var _box := ""
var _call := ""
var _out := PackedByteArray()
var _at := 0
var _in := PackedByteArray()
var _head := {}
var _t := 0.0
var _tries := 0
var _hello := false
var _name := ""


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	url = Net._url
	_sig.opened.connect(_on_open)
	_sig.failed.connect(func(why: String) -> void:
		if why == "ocupado" and sender and _tries < 5:
			_tries += 1
			_new_code()
		elif _ch == null or _ch.get_ready_state() != WebRTCDataChannel.STATE_OPEN: _end(FAILED, "No se ha podido llegar al servidor que pone en contacto los dispositivos. Comprueba la conexión."))
	_sig.message.connect(_on_signal)


func _exit_tree() -> void: stop()


## Este dispositivo tiene la partida buena
func give(data: Dictionary, my_name: String) -> void:
	stop()
	sender = true
	_name = my_name
	_out = JSON.stringify(data).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	_head = {"k": "cab", "n": _out.size(), "sha": _sha(_out), "ver": SaveGame.VERSION}
	_go_to(WAITING, "Creando el código…")
	_new_code()


## Este dispositivo quiere la partida del otro
func take(c: String, my_name: String) -> void:
	stop()
	sender = false
	_name = my_name
	code = c
	_go_to(LINKING, "Buscando el otro dispositivo…")
	_sig.open(url, "vertice-r%x%x" % [randi(), randi()])


func stop() -> void:
	_sig.close()
	if _ch: _ch.close()
	if _pc: _pc.close()
	_ch = null
	_pc = null
	_box = ""
	_in = PackedByteArray()
	_at = 0
	_t = 0.0
	_tries = 0
	_hello = false
	progress = 0.0
	other = ""
	got = {}
	state = OFF


## El dueño de la partida da permiso: hasta entonces no sale nada
func allow(yes: bool) -> void:
	if state != ASKED: return
	if not yes:
		_say({"k": "no"})
		_end(FAILED, "Has rechazado el envío.")
		return
	_say(_head)
	_t = 0.0
	_go_to(SENDING, "Enviando la partida…")


## El que recibe ya la ha guardado
func confirm() -> void:
	_say({"k": "ok"})
	_t = 0.0
	_go_to(DONE, "Partida copiada en este dispositivo.")


static func clean(t: String) -> String:
	var o := ""
	for ch in t.to_upper(): if ch in Net.ABC: o += ch
	return o.left(LEN)


static func _sha(b: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish().hex_encode()


func _go_to(s: int, t: String) -> void:
	state = s
	note = t
	changed.emit()


func _end(s: int, t: String) -> void:
	_sig.close()
	_go_to(s, t)


func _new_code() -> void:
	code = ""
	var r := Crypto.new().generate_random_bytes(LEN)
	for i in LEN: code += Net.ABC[r[i] % Net.ABC.length()]
	_sig.open(url, "vertice-paso-" + code.to_lower())


func _on_open() -> void:
	if sender:
		_go_to(WAITING, "")
		return
	_offer()


func _offer() -> void:
	_box = "vertice-paso-" + code.to_lower()
	_call = "dc_%x%x" % [randi(), randi()]
	if _peer(): _pc.create_offer()


func _peer() -> bool:
	if _pc: _pc.close()
	_pc = WebRTCPeerConnection.new()
	if _pc.initialize(Net.ICE) != OK:
		_end(FAILED, "Este dispositivo no admite la conexión directa (WebRTC).")
		return false
	_ch = _pc.create_data_channel("paso", {"negotiated": true, "id": 1})
	_pc.session_description_created.connect(func(type: String, sdp: String) -> void:
		_pc.set_local_description(type, sdp)
		var p := {"sdp": {"type": type, "sdp": sdp}, "type": "data", "connectionId": _call}
		if type == "offer": p.merge({"label": _call, "reliable": true, "serialization": "binary", "metadata": {"ver": Net.version()}})
		_sig.send(type.to_upper(), _box, p))
	_pc.ice_candidate_created.connect(func(media: String, index: int, cand: String) -> void:
		_sig.send("CANDIDATE", _box, {"candidate": {"candidate": cand, "sdpMid": media, "sdpMLineIndex": index}, "type": "data", "connectionId": _call}))
	return true


func _on_signal(type: String, src: String, p: Dictionary) -> void:
	match type:
		"OFFER":
			if not sender or state != WAITING or _box != "": return      # uno solo por código
			_box = src
			_call = String(p.get("connectionId", "")).left(64)
			_t = 0.0
			if _peer(): _pc.set_remote_description("offer", String(Net._dict(p, "sdp").get("sdp", "")))
		"ANSWER":
			if not sender and src == _box and _pc: _pc.set_remote_description("answer", String(Net._dict(p, "sdp").get("sdp", "")))
		"CANDIDATE":
			var c := Net._dict(p, "candidate")
			if src == _box and _pc and String(c.get("candidate", "")) != "": _pc.add_ice_candidate(str(c.get("sdpMid", "0")), int(c.get("sdpMLineIndex", 0)), String(c.candidate))
		"EXPIRE":
			if not sender and state == LINKING and not _hello: _end(FAILED, Loc.f("Nadie contesta con el código %s. Compruébalo y deja abierta la pantalla del código en el otro dispositivo.", code))


func _say(d: Dictionary) -> void:
	if _ch and _ch.get_ready_state() == WebRTCDataChannel.STATE_OPEN: _ch.put_packet(PackedByteArray([0]) + JSON.stringify(d).to_utf8_buffer())


func _process(dt: float) -> void:
	_sig.poll(dt)
	if state in [OFF, FAILED, DONE] and _pc == null: return
	_t += dt
	if _pc:
		_pc.poll()
		var open := _ch.get_ready_state() == WebRTCDataChannel.STATE_OPEN
		if open and not _hello:
			_hello = true
			_t = 0.0
			_sig.close()
			_say({"k": "hola", "name": _name})
			if not sender: _go_to(LINKING, "Conectado. Da permiso en el otro dispositivo.")
		while _ch and _ch.get_available_packet_count() > 0:
			_read(_ch.get_packet())
		if _ch and _hello and not open and state not in [DONE, FAILED, READY]:
			_end(FAILED, "Se ha cortado la conexión con el otro dispositivo.")
			return
	match state:
		WAITING:
			if _box != "" and _t > 25.0:      # quien llamó no ha conseguido conectar: el código sigue valiendo para otro intento
				_box = ""
				_t = 0.0
			elif _box == "" and _t > LIFE: _end(FAILED, "El código ha caducado. Crea otro.")
		LINKING: if not _hello and _t > 30.0: _end(FAILED, "No se ha podido conectar. Puede que una de las dos redes no permita la conexión directa: prueba con los dos dispositivos en la misma wifi.")
		SENDING:
			if sender:
				while _at < _out.size() and _ch.get_buffered_amount() < 200000:
					_ch.put_packet(PackedByteArray([1]) + _out.slice(_at, _at + CHUNK))
					_at = mini(_at + CHUNK, _out.size())
				progress = float(_at) / maxi(1, _out.size())
				if _at >= _out.size():
					_t = 0.0      # a partir de aquí decide quien recibe, sin prisa
					if note.begins_with("Enviando"): _go_to(SENDING, "Enviada. Acéptala en el otro dispositivo.")
			if _t > 90.0: _end(FAILED, "El envío se ha quedado parado.")


func _read(b: PackedByteArray) -> void:
	if b.size() < 1: return
	if b[0] == 1:
		if sender or state != SENDING or _in.size() + b.size() > int(_head.n) + 1: return
		_in.append_array(b.slice(1))
		_t = 0.0
		progress = float(_in.size()) / maxi(1, int(_head.n))
		if _in.size() >= int(_head.n): _open()
		return
	var m: Variant = JSON.parse_string(b.slice(1).get_string_from_utf8())
	if not m is Dictionary: return
	match String(m.get("k", "")):
		"hola":
			other = Net.clean_name(String(m.get("name", "")))
			if sender and state == WAITING: _go_to(ASKED, "")
			else: changed.emit()
		"cab":
			if sender or state != LINKING: return
			_head = {"n": int(m.get("n", 0)), "sha": String(m.get("sha", "")), "ver": int(m.get("ver", 0))}
			if _head.ver > SaveGame.VERSION: _end(FAILED, "La partida es de una versión más nueva del juego: actualiza este dispositivo.")
			elif _head.n < 2 or _head.n > LIMIT: _end(FAILED, "La partida recibida no es válida.")
			else:
				_t = 0.0
				_go_to(SENDING, "Recibiendo la partida…")
		"no": _end(FAILED, "En el otro dispositivo han rechazado el envío.")
		"ok": if sender: _end(DONE, "Partida copiada en el otro dispositivo. Aquí la sigues teniendo igual.")


func _open() -> void:
	if _sha(_in) != _head.sha:
		_end(FAILED, "La partida ha llegado dañada. Prueba otra vez.")
		return
	var raw := _in.decompress_dynamic(LIMIT, FileAccess.COMPRESSION_GZIP)
	var d: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not SaveGame.valid(d):
		_end(FAILED, "La partida recibida no es válida.")
		return
	got = d
	_go_to(READY, "")
