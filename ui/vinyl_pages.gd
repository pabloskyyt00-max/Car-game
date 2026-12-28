class_name VinylPages
extends RefCounted
## Editor de vinilos: capas de formas y de letras que se colocan arrastrándolas sobre el propio coche.
## Un dedo o el ratón mueven la capa elegida; la rueda o dos dedos la agrandan y la giran; tocar otra la elige.
const VIEWS := [[-PI / 2, 0.06], [PI / 2, 0.06], [-PI / 2, 1.5], [0.0, 0.12], [PI, 0.12]]
const START := [Vector2(0.52, 0.60), Vector2(0.48, 0.60), Vector2(0.17, 0.5), Vector2(0.5, 0.45), Vector2(0.5, 0.45)]
var m: Control
var layers := []
var sel := -1
var zone := 0
var id := ""                 ## coche que se decora
var box := Vector4(0.9, 1.3, -2.1, 2.1)
var turn := false            ## arrastrar gira el coche en vez de mover la capa
var group := 0
var word := ""
var face := 0
var color := Look.COLORS[4][1].linear_to_srgb() as Color
var custom := false          ## muestrario propio abierto
var naming := ""
var gone := -1               ## diseño guardado que se va a borrar
var _out := false
var _undo: Array[String] = []
var _redo: Array[String] = []
var _tag := ""
var _tag_t := 0
var _sheet: VinylSheet
var _car: CarVisual
var _fingers := {}
var _grab := false           ## arrastrando
var _from := Vector2.ZERO     ## último punto del cursor ya aplicado
var _far := 0.0              ## lo arrastrado desde que se pulsó
var _free := Vector2.ZERO     ## por dónde iría la capa sin el tirón del eje
var _free_l := {}            ## y de qué capa se habla
var _rows := {}              ## deslizadores que hay que mover cuando se arrastra
var _info: Label


func _init(main: Control) -> void:
	m = main


## Abre el editor con el diseño que lleve puesto el borrador de personalización
func open() -> void:
	id = Career.car(m.custom.uid).id
	box = Vinyl.box_of(VehicleSpec.load_id(id))
	layers = Vinyl.decode(m.custom.draft.art)
	_undo.clear()
	_redo.clear()
	_tag = ""
	sel = -1
	zone = 0
	turn = false
	custom = false
	m.go(page)


## El editor está en pantalla
func up() -> bool:
	return m.game == null and m.stack.size() > 0 and m.stack[-1] == page and m.show3d != null


## Atrás (Esc, el gesto del teléfono o B): primero suelta la capa; luego, terminar. Nunca se tira lo hecho.
func leave() -> void:
	if sel < 0:
		_done()
		return
	sel = -1
	m._rebuild()


func leaving() -> bool: return not _out


func _done() -> void:
	sel = -1
	_close()
	m.custom.draft.art = Vinyl.encode(layers)
	_out = true
	m.back()
	_out = false


func _close() -> void:
	if m.show3d: m.show3d.pose = []
	if _car and is_instance_valid(_car): for q in _mats(): VinylPress.rest(q)
	_car = null
	if _sheet:      # se queda un momento, sin el recuadro, hasta que esté impresa la buena
		_sheet.later(layers, -1)
		m.get_tree().create_timer(1.5).timeout.connect(_sheet.queue_free)
		_sheet = null


# --- El coche, en directo --------------------------------------------------------------------------------------------------
func _mats() -> Array:
	var o := []
	if _car.paint_mat: o.append(_car.paint_mat)
	if _car.far: o.append(_car.far.mat)
	if _car._mats.has("Livery"): o.append(_car._mats["Livery"])
	return o


## Pone la lámina en el coche del expositor. Si el modelo completo llega después, se le vuelve a poner.
func _live() -> void:
	if _sheet == null:
		_sheet = VinylSheet.new(1024 if Lite.on() or Settings.is_mobile() else 2048)
		_sheet.box = box
		m.add_child(_sheet)
	if _car != m.show3d.visual:
		_car = m.show3d.visual
		for q in _mats(): VinylPress.live(q, _sheet.get_texture())
	_sheet.later(layers, sel if not turn else -1)


func tick(dt: float) -> void:
	if _sheet == null: return
	if m.show3d == null or m.game: _close()
	elif _car != m.show3d.visual: _live()
	if up() and sel >= 0:
		for d in PlayerInput.pads():
			var z := Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT)
			if absf(z) > 0.15 and not turn: scale_by(exp(z * dt * 1.3))


## Con el mando, la palanca derecha lleva la capa
func moving() -> bool:
	return up() and sel >= 0 and not turn


func nudge(v: Vector2) -> void:
	var l: Dictionary = layers[sel]
	var a := Vinyl.area(l.z, box)
	_touch("mover")
	_push(v / a)


# --- Cambios, deshacer y rehacer ----------------------------------------------------------------------------------------------
## Antes de cambiar algo. Los cambios seguidos de lo mismo (un deslizador, un arrastre) cuentan como uno.
func _touch(tag: String) -> void:
	var now := Time.get_ticks_msec()
	var same := tag != "" and tag == _tag and now - _tag_t < 1200
	_tag = tag
	_tag_t = now
	if same: return
	_undo.append(Vinyl.encode(layers) if layers.size() else "")
	if _undo.size() > 60: _undo.pop_front()
	_redo.clear()
	_bar_state()


func _go_to(from: Array[String], to: Array[String]) -> void:
	var now := Vinyl.encode(layers) if layers.size() else ""
	while from.size() and from[-1] == now: from.pop_back()      # un gesto que lo dejó todo igual no gasta un paso
	if from.is_empty():
		m._rebuild()
		return
	to.append(now)
	layers = Vinyl.decode(from.pop_back())
	_tag = ""
	if sel >= layers.size(): sel = -1
	m._rebuild()


func undo() -> void: _go_to(_undo, _redo)
func redo() -> void: _go_to(_redo, _undo)


func _put(k: String, v: Variant, rebuild := false) -> void:
	_touch(k)
	layers[sel][k] = v
	_live()
	if rebuild: m._rebuild()


func add(l: Dictionary) -> void:
	if layers.size() >= Vinyl.MAX: return
	_touch("")
	l.z = zone
	l.x = START[zone].x
	l.y = START[zone].y
	l.c = color
	var k := 0.20 if zone < Vinyl.FRONT else 0.12
	var a := Vinyl.aspect(l)
	if l.s == Vinyl.TEXT: k = minf(0.34, k * 0.30 * a)
	l.w = k if a >= 1.0 or l.s == Vinyl.TEXT else k * a
	l.h = l.w / a
	if zone < Vinyl.TOP: l.sym = true
	if zone == Vinyl.TOP and l.s == Vinyl.TEXT: l.r = 90.0      # las letras del capó se leen de frente
	layers.append(l)
	sel = layers.size() - 1


func remove() -> void:
	if sel < 0: return
	_touch("")
	layers.remove_at(sel)
	sel = -1
	m._rebuild()


func copy() -> void:
	if sel < 0 or layers.size() >= Vinyl.MAX: return
	_touch("")
	var l: Dictionary = layers[sel].duplicate()
	l.x = minf(1.2, l.x + 0.04)
	l.y = minf(1.2, l.y + 0.04)
	layers.insert(sel + 1, l)
	sel += 1
	m._rebuild()


## d = 1: por encima de la siguiente; -1: por debajo de la anterior
func shift(d: int) -> void:
	var to := clampi(sel + d, 0, layers.size() - 1)
	if sel < 0 or to == sel: return
	_touch("orden")
	var l: Dictionary = layers.pop_at(sel)
	layers.insert(to, l)
	sel = to
	m._rebuild()


func scale_by(k: float) -> void:
	var l: Dictionary = layers[sel]
	k = clampf(k, 0.008 / minf(l.w, l.h), 1.6 / maxf(l.w, l.h)) if minf(l.w, l.h) > 0.0 else 1.0
	_touch("tamaño")
	l.w *= k
	l.h *= k
	_live()
	_sync()


func rotate_to(a: float) -> void:
	_touch("giro")
	layers[sel].r = fposmod(a, 360.0)
	_live()
	_sync()


## Se lleva la cuenta aparte del sitio sin el tirón: si no, moviéndola despacio nunca saldría del eje
func _push(d: Vector2) -> void:
	var l: Dictionary = layers[sel]
	if not is_same(_free_l, l) or _free.distance_to(Vector2(l.x, l.y)) > 0.03 and not _grab: _free = Vector2(l.x, l.y)
	_free_l = l
	_free += d
	_place(_free)


func _place(p: Vector2) -> void:
	var l: Dictionary = layers[sel]
	if l.z >= Vinyl.FRONT and absf(p.x - 0.5) < 0.012: p.x = 0.5      # el eje del coche tira un poco
	if l.z == Vinyl.TOP and absf(p.y - 0.5) < 0.014: p.y = 0.5
	l.x = clampf(p.x, -0.2, 1.2)
	l.y = clampf(p.y, -0.2, 1.2)
	_live()
	_sync()


## Los deslizadores siguen a lo que se hace con el dedo
func _sync() -> void:
	if sel < 0: return
	var l: Dictionary = layers[sel]
	for q in [["x", l.x], ["y", l.y], ["size", maxf(l.w, l.h)], ["w", l.w], ["h", l.h], ["r", _signed(l.r)]]:
		var h: HBoxContainer = _rows.get(q[0])
		if h and is_instance_valid(h):
			(h.get_child(0) as HSlider).set_value_no_signal(q[1])
			(h.get_child(1) as Label).text = (h.get_meta("fmt") as Callable).call(q[1])


static func _signed(a: float) -> float:
	return a - 360.0 if a > 180.0 else a


# --- Con el dedo o el ratón, sobre el coche -------------------------------------------------------------------------------------
## Punto del lado que se está pintando que queda bajo el cursor
func _hit(p: Vector2, z := -1) -> Variant:
	if z < 0: z = zone
	var c: Camera3D = m.show3d.cam
	var o := c.project_ray_origin(p)
	var d := c.project_ray_normal(p)
	var ax := 0
	var at := -box.x * 0.94
	match z:
		Vinyl.RIGHT: at = box.x * 0.94
		Vinyl.TOP:
			ax = 1
			at = box.y * 0.78
		Vinyl.FRONT:
			ax = 2
			at = box.z * 0.95
		Vinyl.REAR:
			ax = 2
			at = box.w * 0.95
	if absf(d[ax]) < 0.05: return null
	var t := (at - o[ax]) / d[ax]
	return Vinyl.at(z, o + d * t, box) if t > 0.0 else null


## La capa de más arriba que hay en ese punto, o -1
func layer_at(q: Vector2) -> int:
	var a := Vinyl.area(zone, box)
	var L := box.w - box.z
	for i in range(layers.size() - 1, -1, -1):
		for c in Vinyl.copies(layers[i]):
			if c.z != zone: continue
			var d := ((q - Vector2(c.x, c.y)) * a).rotated(-deg_to_rad(c.r))
			if absf(d.x) < maxf(c.w * L * 0.5, 0.03) and absf(d.y) < maxf(c.h * L * 0.5, 0.03): return i
	return -1


## Devuelve true si el gesto era para el editor
func input(ev: InputEvent) -> bool:
	if not up(): return false
	if ev is InputEventScreenTouch:
		if ev.pressed: _fingers[ev.index] = ev.position
		else: _fingers.erase(ev.index)
		if _fingers.size() >= 2: _grab = false
		return false
	if ev is InputEventScreenDrag:
		if _fingers.size() == 2 and _fingers.has(ev.index) and moving():
			var o := Vector2.ZERO
			for k in _fingers: if k != ev.index: o = _fingers[k]
			var a: Vector2 = (_fingers[ev.index] as Vector2) - o
			var b: Vector2 = ev.position - o
			_fingers[ev.index] = ev.position
			if a.length() > 8.0 and b.length() > 8.0:
				scale_by(b.length() / a.length())
				var s := -1.0 if zone != layers[sel].z else 1.0
				rotate_to(layers[sel].r + rad_to_deg(a.angle_to(b)) * s)
			return true
		if _fingers.has(ev.index): _fingers[ev.index] = ev.position
		return _fingers.size() == 2 and not turn
	if ev is InputEventKey and ev.pressed:
		if ev.keycode == KEY_Z and ev.is_command_or_control_pressed():
			if ev.shift_pressed: redo()
			else: undo()
			return true
		if ev.keycode == KEY_Y and ev.is_command_or_control_pressed():
			redo()
			return true
		if ev.keycode == KEY_DELETE and sel >= 0:
			remove()
			return true
		return false
	if turn: return false
	if ev is InputEventMouseButton:
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if sel < 0: return false
			if ev.pressed:
				var up_: bool = ev.button_index == MOUSE_BUTTON_WHEEL_UP
				if ev.shift_pressed: rotate_to(layers[sel].r + (5.0 if up_ else -5.0))
				else: scale_by(1.06 if up_ else 1.0 / 1.06)
			return true
		if ev.button_index != MOUSE_BUTTON_LEFT: return false
		if ev.pressed:
			_grab = true
			_far = 0.0
			_from = ev.position
			_free_l = {}
			_tag = ""
		elif _grab:
			_grab = false
			if _far < 7.0: _tap(ev.position)
		return true
	if ev is InputEventMouseMotion:
		if not _grab or not ev.button_mask & MOUSE_BUTTON_MASK_LEFT or _fingers.size() > 1: return _fingers.size() > 1
		_far += ev.relative.length()
		if _far < 7.0: return true
		if sel < 0:      # sin nada elegido, se coge lo que haya debajo
			var h: Variant = _hit(_from)
			var i := layer_at(h) if h != null else -1
			if i < 0:
				_grab = false
				return true
			sel = i
			m._rebuild()
		var p: Variant = _hit(ev.position)
		var o: Variant = _hit(_from)
		_from = ev.position
		if p == null or o == null: return true
		var l: Dictionary = layers[sel]
		var d: Vector2 = p - o
		if l.z != zone: d.x = -d.x      # se está moviendo el reflejo
		_touch("mover")
		_push(d)
		return true
	return false


func _tap(p: Vector2) -> void:
	var h: Variant = _hit(p)
	var i := layer_at(h) if h != null else -1
	if i == sel: return
	sel = i
	Kit.sound("ui_move")
	m._rebuild()


# --- Páginas ----------------------------------------------------------------------------------------------------------------------
func _wide() -> float: return 610.0 if Kit.big() else 660.0


func page() -> void:
	m.show3d.show_car(id, m.custom.draft)
	_rows.clear()
	if sel >= layers.size(): sel = -1
	_live()
	if not turn: m.show3d.pose = VIEWS[zone]
	var v: VBoxContainer = m._panel(_wide(), "Vinilos", "%d de %d capas" % [layers.size(), Vinyl.MAX], true)
	var tabs := HFlowContainer.new()
	tabs.set_meta("tabs", zone)
	v.add_child(tabs)
	for i in Vinyl.ZONES.size():
		var b := Kit.button(Vinyl.ZONES[i], func() -> void:
			zone = i
			turn = false
			if sel >= 0 and not _seen(layers[sel]): sel = -1
			m._rebuild(), 19 if Kit.big() else 20, i == zone)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(98 if Kit.big() else 108, 56 if Kit.big() else 46)
		tabs.add_child(b)
	var o: VBoxContainer = m._scroll(v)
	if sel < 0: _list(o)
	else: _one(o)
	var h: BoxContainer = HBoxContainer.new()
	v.add_child(h)
	if sel >= 0:
		h.add_child(Kit.expand(Kit.button("Listo con esta capa", func() -> void:
			sel = -1
			m._rebuild(), 25, true)))
	else: h.add_child(Kit.expand(Kit.button("Terminar", _done, 27, true)))
	_tools()


## Se ve en el lado de ahora, ella o su reflejo
func _seen(l: Dictionary) -> bool:
	return Vinyl.copies(l).any(func(q: Dictionary) -> bool: return q.z == zone)


## Botones sobre el coche: qué hace el dedo, deshacer y rehacer
func _tools() -> void:
	var h := HBoxContainer.new()
	h.name = "Barra"
	h.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	h.grow_vertical = Control.GROW_DIRECTION_BEGIN
	h.offset_left = m.margin() + m._safe()
	h.offset_bottom = -m.margin()
	h.offset_top = h.offset_bottom
	m.layer.add_child(h)
	var add_ := func(t: String, why: bool, cb: Callable, on := false) -> void:
		var b := Kit.button(t, cb, 22, on)
		b.disabled = why
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(120, 66 if Kit.big() else 52)
		if not on: b.add_theme_stylebox_override("normal", Kit.box(Color(0.045, 0.05, 0.06, 0.9), 6, Color(1, 1, 1, 0.16), 14))
		h.add_child(b)
	add_.call("Deshacer", _undo.is_empty(), undo)
	add_.call("Rehacer", _redo.is_empty(), redo)
	add_.call("Girar el coche" if not turn else "Volver a colocar", false, func() -> void:
		turn = not turn
		if turn: m.show3d.pose = []
		m._rebuild(), turn)
	_info = Kit.label(_help(), 19, Kit.DIM)
	_info.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_info.offset_left = h.offset_left
	_info.offset_bottom = h.offset_bottom - (78 if Kit.big() else 62)
	_info.offset_top = _info.offset_bottom
	m.layer.add_child(_info)


func _help() -> String:
	if turn: return "Arrastra para girar el coche"
	if layers.is_empty(): return "Añade una forma o un texto para empezar"
	if sel < 0: return "Toca un vinilo del coche para elegirlo"
	if PlayerInput.last_device == "mando": return "Palanca derecha: mover  ·  Gatillos: tamaño"
	if Kit.big(): return "Un dedo: mover  ·  Dos dedos: tamaño y giro"
	return "Arrastrar: mover  ·  Rueda: tamaño  ·  Mayús y rueda: giro"


## Deshacer se enciende en cuanto hay algo que deshacer, sin rehacer la página en mitad de un arrastre
func _bar_state() -> void:
	var h: Node = m.layer.get_node_or_null("Barra") if m.layer else null
	if h == null: return
	(h.get_child(0) as Button).disabled = _undo.is_empty()
	(h.get_child(1) as Button).disabled = _redo.is_empty()


static func thumb(l: Dictionary, r: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = r
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var q := VinylSheet.Cut.new()
	var d := l.duplicate()
	if (d.c as Color).get_luminance() < 0.10: d.c = (d.c as Color).lerp(Color(0.62, 0.66, 0.72), 0.55)      # las negras no se verían en el menú
	q.thumb(d, r)
	c.add_child(q)
	return c


func _list(o: VBoxContainer) -> void:
	var full := layers.size() >= Vinyl.MAX
	var h := HBoxContainer.new()
	o.add_child(h)
	h.add_child(Kit.expand(Kit.guarded("+ Forma", "" if not full else "Máximo %d" % Vinyl.MAX, func() -> void:
		sel = -1
		m.go(page_shapes), 26)))
	h.add_child(Kit.expand(Kit.guarded("+ Texto", "" if not full else "Máximo %d" % Vinyl.MAX, func() -> void:
		sel = -1
		word = ""
		m.go(page_text), 26)))
	o.add_child(Kit.button("Diseños y código para compartir", func() -> void: m.go(page_designs), 24))
	var any := false
	for i in range(layers.size() - 1, -1, -1):
		var l: Dictionary = layers[i]
		if not _seen(l): continue
		any = true
		var lb := Kit.list_button(false, func() -> void:
			sel = i
			m._rebuild(), 66.0)
		(lb[1] as HBoxContainer).add_theme_constant_override("separation", 16)
		lb[1].add_child(thumb(l, Vector2(84, 48)))
		var t := Kit.label(Vinyl.name_of(l), 22, Kit.TXT, "Bold")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		lb[1].add_child(t)
		if l.sym: lb[1].add_child(Kit.label("los dos lados" if zone < Vinyl.TOP else "simétrica", 18, Kit.DIM))
		o.add_child(lb[0])
	if not any: o.add_child(Kit.flow(Kit.label("Este lado está limpio." if layers.size() else "El coche está limpio. Cada capa es una forma o un texto: se ponen unas encima de otras.", 22, Kit.DIM)))
	if layers.size(): o.add_child(Kit.button("Quitar todas las capas", func() -> void:
		_touch("")
		layers = []
		sel = -1
		m._rebuild(), 23))


## fmt: cómo se escribe; el deslizador se guarda para moverlo al arrastrar
func _slide(o: VBoxContainer, k: String, t: String, v: float, lo: float, hi: float, step: float, fmt: Callable, cb: Callable) -> void:
	var s := Kit.slider(v, lo, hi, step, fmt, cb, 236 if Kit.big() else 300)
	s.set_meta("fmt", fmt)
	_rows[k] = s
	o.add_child(Kit.row(t, s))


func _one(o: VBoxContainer) -> void:
	var l: Dictionary = layers[sel]
	var L := box.w - box.z
	var cm := func(x: float) -> String: return "%d cm" % roundi(x * L * 100.0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	o.add_child(h)
	h.add_child(thumb(l, Vector2(96, 56)))
	var t := Kit.label(Vinyl.name_of(l), 25, Kit.TXT, "Bold")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.clip_text = true
	h.add_child(t)
	h.add_child(Kit.button("Cambiar", func() -> void:
		if l.s == Vinyl.TEXT:
			word = l.t
			face = l.f
			m.go(page_text)
		else: m.go(page_shapes), 22))
	_slide(o, "size", "Tamaño", maxf(l.w, l.h), 0.01, 1.2, 0.002, cm, func(x: float) -> void: scale_by(x / maxf(maxf(l.w, l.h), 0.001)))
	_slide(o, "r", "Giro", _signed(l.r), -180, 180, 1, func(x: float) -> String: return "%d°" % roundi(x), func(x: float) -> void: rotate_to(x))
	_head(o, "Color")
	_color(o, "c")
	_slide(o, "a", "Opacidad", l.a, 0.05, 1.0, 0.01, Kit.pct, func(x: float) -> void: _put("a", x))
	if l.s != Vinyl.FADE and l.s != Vinyl.GLOW:
		o.add_child(Kit.row("Borde", Kit.slider(l.o, 0, 60, 1, func(x: float) -> String: return "Sin borde" if x < 1.0 else "%.1f cm" % (x * 0.03 * L), func(x: float) -> void:
			var was: int = l.o
			_put("o", int(x))
			if (was == 0) != (int(x) == 0): m._rebuild.call_deferred(), 236 if Kit.big() else 300)))
		if l.o > 0: Kit.palette(o, _near(l.oc), func(i: int) -> void: _put("oc", (Look.COLORS[i][1] as Color).linear_to_srgb()))
	_head(o, "Forma y sitio")
	_slide(o, "w", "Ancho", l.w, 0.008, 1.6, 0.002, cm, func(x: float) -> void:
		_put("w", x)
		_sync())
	_slide(o, "h", "Alto", l.h, 0.008, 1.6, 0.002, cm, func(x: float) -> void:
		_put("h", x)
		_sync())
	_slide(o, "x", "A lo largo" if l.z <= Vinyl.TOP else "A lo ancho", l.x, -0.2, 1.2, 0.002, Kit.pct, func(x: float) -> void: _put("x", x))
	_slide(o, "y", "A lo ancho" if l.z == Vinyl.TOP else "Altura", l.y, -0.2, 1.2, 0.002, func(x: float) -> String: return Kit.pct(1.0 - x), func(x: float) -> void: _put("y", x))
	o.add_child(Kit.row("En los dos lados del coche" if l.z < Vinyl.TOP else "Simétrica: repetida al otro lado del eje", Kit.toggle(l.sym, func(x: bool) -> void:
		if not x and l.z != zone:      # se deja la que se está viendo
			_touch("")
			layers[sel] = Vinyl.copies(l)[1]
			layers[sel].sym = false
			_live()
			m._rebuild.call_deferred()
			return
		_put("sym", x))))
	if l.s != Vinyl.TEXT: o.add_child(Kit.row("Del revés, como en un espejo", Kit.toggle(l.flip, func(x: bool) -> void: _put("flip", x))))
	var g := GridContainer.new()
	g.columns = 2
	o.add_child(g)
	for q in [["Traer delante", "" if sel < layers.size() - 1 else "Ya está delante", shift.bind(1)], ["Llevar detrás", "" if sel > 0 else "Ya está detrás", shift.bind(-1)],
		["Duplicar", "" if layers.size() < Vinyl.MAX else "Máximo %d" % Vinyl.MAX, copy], ["Quitar", "", remove]]:
		g.add_child(Kit.expand(Kit.guarded(q[0], q[1], q[2], 23, false)))
	var a := Vinyl.aspect(l)
	var b := Kit.guarded("Quitar deformación", "" if absf(l.w / maxf(l.h, 0.001) / a - 1.0) > 0.02 else "Sin deformar", func() -> void:
		_touch("")
		l.h = clampf(l.w / a, 0.008, 1.6)
		m._rebuild(), 23, false)
	o.add_child(b)


func _head(o: VBoxContainer, t: String) -> void:
	o.add_child(Kit.label(t, 24, Kit.TXT, "Bold"))


static func _near(c: Color) -> int:
	for i in Look.COLORS.size():
		var q := (Look.COLORS[i][1] as Color).linear_to_srgb()
		if absf(q.r - c.r) + absf(q.g - c.g) + absf(q.b - c.b) < 0.02: return i
	return -2


func _color(o: VBoxContainer, k: String) -> void:
	var l: Dictionary = layers[sel]
	Kit.palette(o, _near(l[k]), func(i: int) -> void:
		color = (Look.COLORS[i][1] as Color).linear_to_srgb()
		_put(k, color, custom))
	o.add_child(Kit.row("Mezclar un color propio", Kit.toggle(custom, func(x: bool) -> void:
		custom = x
		m._rebuild.call_deferred())))
	if not custom: return
	var c: Color = l[k]
	var hsv := [c.h, c.s, c.v]
	var chip := ColorRect.new()
	chip.custom_minimum_size = Vector2(0, 26)
	chip.color = c
	o.add_child(chip)
	for q in [[0, "Tono"], [1, "Viveza"], [2, "Luz"]]:
		o.add_child(Kit.row(q[1], Kit.slider(hsv[q[0]], 0.0, 1.0, 0.01, Kit.pct, func(x: float) -> void:
			hsv[q[0]] = x
			color = Color.from_hsv(hsv[0], hsv[1], hsv[2])
			chip.color = color
			_put(k, color), 236 if Kit.big() else 300)))


# --- Elegir forma, escribir texto ------------------------------------------------------------------------------------------------------
func page_shapes() -> void:
	m.show3d.show_car(id, m.custom.draft)
	_live()
	var v: VBoxContainer = m._panel(_wide(), "Formas", "", true)
	var names := ["Fundidos"]
	for q in VinylShapes.ALL: if not q[1] in names: names.insert(names.size() - 1, q[1])
	var tabs := HFlowContainer.new()
	tabs.set_meta("tabs", group)
	v.add_child(tabs)
	for i in names.size():
		var b := Kit.button(names[i], func() -> void:
			group = i
			m._rebuild(), 20, i == group)
		b.custom_minimum_size = Vector2(96, 56 if Kit.big() else 46)
		tabs.add_child(b)
	var o: VBoxContainer = m._scroll(v)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	o.add_child(g)
	var ids := [Vinyl.FADE, Vinyl.GLOW] if group == names.size() - 1 else range(VinylShapes.ALL.size()).filter(func(i: int) -> bool: return VinylShapes.ALL[i][1] == names[group])
	for s: int in ids:
		var l := Vinyl.layer(s)
		var b := Kit.button("", _pick.bind(s))
		var r := Vector2(118, 96) if Kit.big() else Vector2(138, 104)
		b.custom_minimum_size = r
		b.tooltip_text = Vinyl.name_of(l)
		var c := thumb(l, r - Vector2(26, 26))
		c.position = Vector2(13, 13)
		b.add_child(c)
		g.add_child(b)
	v.add_child(Kit.button("Volver", m.back, 25))


func _pick(s: int) -> void:
	if sel >= 0:
		_touch("")
		var l: Dictionary = layers[sel]
		l.s = s
		if s >= Vinyl.FADE: l.o = 0
		l.h = clampf(l.w / Vinyl.aspect(l), 0.008, 1.6)
	else: add(Vinyl.layer(s))
	m.back()


func page_text() -> void:
	m.show3d.show_car(id, m.custom.draft)
	_live()
	var v: VBoxContainer = m._panel(_wide(), "Texto", "", true)
	var ok := Vinyl.clean_text(word).strip_edges() != ""
	v.add_child(m.net._field(word, "Hasta %d letras" % Vinyl.LETTERS, Vinyl.LETTERS, func(t: String) -> void:
		word = Vinyl.clean_text(t)
		_preview(), _wide() - 60.0))
	_head(v, "Letra")
	var o: VBoxContainer = m._scroll(v)
	_faces.clear()
	for i in Vinyl.FONTS.size():
		var lb := Kit.list_button(i == face, func() -> void:
			face = i
			m._rebuild(), 78.0)
		var l := Kit.label(word if ok else Vinyl.FONTS[i][0], 40)
		l.add_theme_font_override("font", Vinyl.font(i))
		l.clip_text = true
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_faces.append(l)
		lb[1].add_child(l)
		lb[1].add_child(Kit.label(Vinyl.FONTS[i][0], 18, Kit.DIM))
		o.add_child(lb[0])
	_ok = Kit.guarded("Poner en el coche" if sel < 0 else "Cambiar", "" if ok or _typing() else "Escribe algo", _write, 26)
	v.add_child(_ok)
	v.add_child(Kit.button("Volver", m.back, 25))


var _faces: Array[Label] = []
var _ok: Button
func _typing() -> bool: return not (Settings.is_web() and DisplayServer.is_touchscreen_available())


func _preview() -> void:
	var t := word.strip_edges()
	for i in _faces.size(): if is_instance_valid(_faces[i]): _faces[i].text = t if t != "" else Vinyl.FONTS[i][0]


func _write() -> void:
	var t := Vinyl.clean_text(word).strip_edges()
	if t == "":
		m.toast("Escribe algo primero")
		return
	if sel >= 0:
		_touch("")
		var l: Dictionary = layers[sel]
		l.t = t
		l.f = face
		l.w = clampf(l.h * Vinyl.aspect(l), 0.008, 1.6)
	else:
		var l := Vinyl.layer(Vinyl.TEXT)
		l.t = t
		l.f = face
		add(l)
	m.back()


# --- Diseños guardados, de la casa y compartidos ---------------------------------------------------------------------------------------
func _use(code: String) -> void:
	_touch("")
	layers = Vinyl.decode(code)
	sel = -1
	zone = 0
	turn = false
	m.back()


func page_designs() -> void:
	m.show3d.show_car(id, m.custom.draft)
	_live()
	var v: VBoxContainer = m._panel(_wide(), "Diseños", "", true)
	var o: VBoxContainer = m._scroll(v)
	var code := Vinyl.encode(layers)
	_head(o, "Compartir")
	var h := HBoxContainer.new()
	o.add_child(h)
	h.add_child(Kit.expand(Kit.guarded("Copiar enlace", "" if code != "" else "No hay capas", func() -> void: _share(code), 24)))
	h.add_child(Kit.expand(Kit.button("Pegar un código", _paste, 24)))
	o.add_child(Kit.flow(Kit.label("El enlace abre el juego con tu diseño. También vale pegar aquí el mensaje entero que te hayan mandado.", 19, Kit.DIM)))
	_head(o, "Mis diseños · %d de %d" % [VinylBook.all().size(), VinylBook.MAX])
	if code != "" and VinylBook.find(code) < 0:
		var full := VinylBook.all().size() >= VinylBook.MAX
		var r := HBoxContainer.new()
		o.add_child(r)
		if naming == "": naming = VinylBook.free_name()
		r.add_child(m.net._field(naming, "Nombre", 24, func(t: String) -> void: naming = t, 280))
		r.add_child(Kit.expand(Kit.guarded("Guardar este", "" if not full else "Lista llena", func() -> void:
			if VinylBook.save(naming, code): m.toast("Diseño guardado")
			naming = ""
			m._rebuild(), 24)))
	for i in VinylBook.all().size():
		var q: Dictionary = VinylBook.all()[i]
		var r := HBoxContainer.new()
		o.add_child(r)
		r.add_child(Kit.expand(Kit.button("%s  ·  %d capas" % [q.n, Vinyl.count(q.c)], _use.bind(q.c), 23)))
		r.add_child(Kit.button("¿Seguro?" if gone == i else "Borrar", func() -> void:
			if gone == i:
				VinylBook.erase(i)
				gone = -1
			else: gone = i
			m._rebuild(), 21))
	if VinylBook.all().is_empty(): o.add_child(Kit.flow(Kit.label("Aún no has guardado ninguno.", 21, Kit.DIM)))
	_head(o, "De la casa")
	var g := GridContainer.new()
	g.columns = 2
	o.add_child(g)
	for i in VinylHouse.NAMES.size(): g.add_child(Kit.expand(Kit.button(VinylHouse.NAMES[i], _use.bind(VinylHouse.code(i)), 23)))
	v.add_child(Kit.button("Volver", func() -> void:
		gone = -1
		m.back(), 25))


static func link(code: String) -> String:
	var base := Net.PAGE
	if Settings.is_web():
		var u: Variant = JavaScriptBridge.eval("location.origin+location.pathname")
		if u is String and u.begins_with("http"): base = u
	return "%s#vinilo=%s" % [base, code]


func _share(code: String) -> void:
	var u := link(code)
	if Settings.is_web(): JavaScriptBridge.eval("navigator.clipboard.writeText(%s).catch(()=>prompt('Copia el enlace',%s))" % [JSON.stringify(u), JSON.stringify(u)])
	else: DisplayServer.clipboard_set(u)
	m.toast("Enlace copiado: pégalo donde quieras")


func _paste() -> void:
	if Settings.is_web():
		var r: Variant = JavaScriptBridge.eval("prompt('Pega aquí el enlace o el código','')")
		_receive(String(r) if r is String else "")
	else: _receive(DisplayServer.clipboard_get())


func _receive(t: String) -> void:
	var code := Vinyl.find(t)
	if code == "":
		m.toast("Ahí no hay ningún diseño, o está cortado" if t.strip_edges() != "" else "No hay nada copiado")
		return
	m.toast("Diseño puesto: %d capas" % Vinyl.count(code))
	_use(code)


## La página se ha abierto con un diseño en el enlace: se guarda en la lista
func from_link() -> void:
	if not Settings.is_web(): return
	var h: Variant = JavaScriptBridge.eval("(()=>{const h=location.hash;if(h.startsWith('#vinilo='))history.replaceState(null,'',location.pathname+location.search);return h})()")
	if not h is String or not String(h).begins_with("#vinilo="): return
	var code := Vinyl.find(h)
	if code == "": m.toast("El enlace del diseño está cortado")
	elif VinylBook.find(code) >= 0: m.toast("Ese diseño ya lo tenías guardado")
	elif VinylBook.save("Recibido %d" % (VinylBook.all().size() + 1), code): m.toast("Diseño guardado: está en Garaje, Personalizar, Vinilos")
	else: m.toast("No cabe: borra antes alguno de tus diseños")
