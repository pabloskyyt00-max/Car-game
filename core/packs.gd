extends Node
## Descarga bajo demanda en el navegador: cada coche y cada circuito completo viaja en su propio paquete y se pide al elegirlo.
## En PC y móvil todo está dentro de la aplicación y nada de esto se usa: has() responde siempre que sí.
signal arrived(key: String)
const INDEX := "res://data/packs.json"      # clave -> [bytes, huella]; solo existe en la versión web
var index := {}
var _state := {}            # clave -> 1 pidiendo, 2 dentro, -1 fallido
var _seen := {}             # clave -> bytes recibidos
var _acc := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if OS.has_feature("web") and FileAccess.file_exists(INDEX): index = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	for c: String in index: if c.begins_with("idiomas/") and FileAccess.file_exists(_file(c)): _state[c] = 2      # el del idioma lo deja puesto la página
	set_process(false)


static func _file(key: String) -> String: return "/packs/%s.pck" % key.replace("/", "_")
static func car(id: String) -> String: return "coches/" + id
static func circuit(id: String) -> String: return "pistas/" + id
static func world(id: String) -> String: return "mundos/" + id
static func engine(kind: String) -> String: return "motores/" + kind
static func light(id: String) -> String: return "ligeros/" + id
static func sound(bank: String) -> String: return "sonidos/" + bank
static func lang(code: String) -> String: return "idiomas/" + code


## Lo que hace falta para ver y oír unos coches: la versión ligera y su motor. Con «full», también el modelo completo.
## eng: motor cambiado del primero de la lista (suena con otro banco)
static func need(ids: Array, full := false, eng := "") -> Array:
	var o := []
	for id: String in ids:
		for k in [light(id), sound(Engines.base(id, eng if id == ids[0] else "").sound_bank)] + ([car(id)] if full else []): if not k in o: o.append(k)
	return o


func has(key: String) -> bool:
	return not index.has(key) or int(_state.get(key, 0)) == 2


## Pide un paquete (si falta). Al llegar avisa con «arrived».
func ask(key: String) -> void:
	if has(key) or int(_state.get(key, 0)) == 1: return
	_state[key] = 1
	_seen[key] = 0
	JavaScriptBridge.eval("VTX.get('%s','datos/%s.pck?v=%s','%s')" % [key, key, index[key][1], _file(key)])
	set_process(true)


## Espera a que estén todos. limit: segundos como mucho (0 = lo que haga falta). Devuelve si han llegado todos.
func fetch(keys: Array, limit := 0.0, tick := Callable()) -> bool:
	var miss := keys.filter(func(k: String) -> bool: return not has(k))
	for k in miss: ask(k)
	var t := Time.get_ticks_msec()
	while true:
		var left := miss.filter(func(k: String) -> bool: return int(_state[k]) == 1)
		if left.is_empty() or (limit > 0.0 and Time.get_ticks_msec() - t > limit * 1000.0): break
		if tick.is_valid():
			var got := 0.0
			var all := 0.0
			for k in miss:
				all += float(index[k][0])
				got += float(index[k][0]) if int(_state[k]) == 2 else float(_seen[k])
			tick.call(got, all)
		await get_tree().process_frame
	return miss.all(func(k: String) -> bool: return has(k))


func _process(dt: float) -> void:
	_acc += dt
	if _acc < 0.08: return
	_acc = 0.0
	var jobs: Variant = JSON.parse_string(String(JavaScriptBridge.eval("VTX.estado()")))
	for k in _state.keys():
		if int(_state[k]) != 1: continue
		var j: Dictionary = jobs.get(k, {})
		_seen[k] = int(j.get("n", 0))
		match int(j.get("s", 0)):
			1:
				var ok := ProjectSettings.load_resource_pack(_file(k), false)
				_state[k] = 2 if ok else -1
				if ok: arrived.emit(k)
				else: push_warning("Paquete ilegible: " + k)
			-1: _state[k] = -1      # se podrá volver a pedir
	if not _state.values().has(1): set_process(false)      # al avisar de uno se puede haber pedido otro
