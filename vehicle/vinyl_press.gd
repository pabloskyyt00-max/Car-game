class_name VinylPress
extends Node
## Imprenta: pinta cada diseño una sola vez y lo pone en los coches que lo llevan en cuanto está seco. Un coche sin vinilos no le cuesta nada.
const KEEP := 10             ## láminas guardadas aunque ya no las lleve nadie
static var _me: VinylPress
static var _done := {}       ## clave -> textura
static var _wait := {}       ## clave -> [diseño, medidas, tamaño]
static var _worn := {}       ## clave -> materiales que la llevan o la esperan (referencias débiles)
static var _order: Array[String] = []
var _busy := false


## El coche del jugador y el del expositor se imprimen con más detalle (marca «own» en su material)
static func dress(m: ShaderMaterial, code: String, sp: VehicleSpec) -> void:
	if m.has_meta("live"): return      # lo está pintando el editor
	if code == "" or Vinyl.count(code) == 0:
		if m.has_meta("art"):
			m.remove_meta("art")
			m.set_shader_parameter("art_on", false)
			m.set_shader_parameter("art", null)
		return
	var px := 2048 if m.has_meta("own") and not Lite.on() and not Settings.is_mobile() else 1024
	var key := "%s|%s|%d" % [code, sp.id, px]
	if m.has_meta("art") and m.get_meta("art") == key: return
	m.set_meta("art", key)
	if not _worn.has(key): _worn[key] = []
	_worn[key].append(weakref(m))
	if _done.has(key):
		_order.erase(key)
		_order.append(key)
		_put(m, _done[key])
		return
	if DisplayServer.get_name() == "headless": return      # sin pantalla no hay nada que imprimir
	_wait[key] = [code, Vinyl.box_of(sp), px]
	if _me == null or not is_instance_valid(_me):
		_me = VinylPress.new()
		_me.process_mode = Node.PROCESS_MODE_ALWAYS
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_me)


static func _put(m: ShaderMaterial, t: Texture2D) -> void:
	m.set_shader_parameter("art", t)
	m.set_shader_parameter("art_on", true)


## Mientras se edita: el coche lleva la lámina en directo, sin esperar a que se imprima
static func live(m: ShaderMaterial, t: Texture2D) -> void:
	m.set_meta("art", "")
	m.set_meta("live", true)
	_put(m, t)


## Se acaba de editar: el siguiente «dress» vuelve a mandar
static func rest(m: ShaderMaterial) -> void:
	if m.has_meta("live"): m.remove_meta("live")


static func pending() -> int:
	return _wait.size()


func _process(_dt: float) -> void:
	if _busy or _wait.is_empty(): return
	_busy = true
	var key: String = _wait.keys()[0]
	var q: Array = _wait[key]
	var s := VinylSheet.new(q[2])
	s.box = q[1]
	add_child(s)
	s.fill(Vinyl.decode(q[0]))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := s.get_texture().get_image()
	s.queue_free()
	_wait.erase(key)
	_busy = false
	if im == null or im.is_empty(): return
	im.generate_mipmaps()
	var t := ImageTexture.create_from_image(im)
	_done[key] = t
	_order.append(key)
	for w: WeakRef in _worn.get(key, []):
		var m: ShaderMaterial = w.get_ref()
		if m and m.has_meta("art") and m.get_meta("art") == key and not m.has_meta("live"): _put(m, t)
	_tidy()


## Tira las láminas que ya no lleva ningún coche, empezando por las más antiguas
func _tidy() -> void:
	for k in _worn.keys():
		_worn[k] = _worn[k].filter(func(w: WeakRef) -> bool:
			var m: ShaderMaterial = w.get_ref()
			return m != null and m.has_meta("art") and m.get_meta("art") == k)
		if _worn[k].is_empty(): _worn.erase(k)
	for k in _order.duplicate():
		if _order.size() <= KEEP: return
		if _worn.has(k): continue
		_order.erase(k)
		_done.erase(k)
