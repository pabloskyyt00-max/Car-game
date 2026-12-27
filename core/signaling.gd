class_name Signaling
extends RefCounted
## Buzón de presentación: un servidor compatible con PeerJS que solo pasa a cada lado los datos para conectarse.
## Una vez conectados, la partida ya no pasa por él.
signal opened
signal failed(code: String)      ## "red", "ocupado"
signal message(type: String, src: String, payload: Dictionary)

var id := ""
var ready := false
var _ws: WebSocketPeer
var _beat := 0.0
var _wait := 0.0


func open(url: String, my_id: String) -> void:
	close()
	id = my_id
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 18
	_wait = 12.0
	if _ws.connect_to_url("%s&id=%s&token=%x&version=1.5.4" % [url, id, randi()]) != OK: _fail("red")


func close() -> void:
	ready = false
	if _ws: _ws.close()
	_ws = null


func is_open() -> bool:
	return _ws != null


func _fail(code: String) -> void:
	close()
	failed.emit(code)


func send(type: String, dst: String, payload: Dictionary) -> void:
	if _ws and ready: _ws.send_text(JSON.stringify({"type": type, "dst": dst, "payload": payload}))


func poll(dt: float) -> void:
	if _ws == null: return
	var ws := _ws
	_ws.poll()
	var st := _ws.get_ready_state()
	while _ws == ws and _ws.get_available_packet_count() > 0:
		var m: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if not m is Dictionary: continue
		match String(m.get("type", "")):
			"OPEN":
				ready = true
				opened.emit()
			"ID-TAKEN": _fail("ocupado")
			"ERROR", "INVALID-KEY": _fail("red")
			var t:
				var p: Variant = m.get("payload")
				message.emit(t, String(m.get("src", "")), p if p is Dictionary else {})
	if _ws != ws: return      # al atender el aviso se ha cerrado, o se ha abierto otro buzón
	if st == WebSocketPeer.STATE_CLOSED:
		# «ID-TAKEN» y el cierre llegan juntos y el aviso se pierde: un cierre ordenado antes de abrir el buzón es eso
		_fail("ocupado" if not ready and ws.get_close_code() != -1 else "red")
		return
	if not ready:
		_wait -= dt
		if _wait < 0.0: _fail("red")
		return
	_beat -= dt
	if _beat < 0.0:      # sin este latido el servidor borra el buzón
		_beat = 5.0
		_ws.send_text('{"type":"HEARTBEAT"}')
