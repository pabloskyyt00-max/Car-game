class_name Kit
extends RefCounted
## Estilo común de la interfaz: tipografía, colores y piezas reutilizables.
const BG := Color(0.030, 0.036, 0.046)
const PANEL := Color(0.045, 0.054, 0.068, 0.90)
const LINE := Color(1, 1, 1, 0.09)
const TXT := Color(0.94, 0.95, 0.96)
const DIM := Color(0.60, 0.65, 0.70)
const ACC := Color(1.0, 0.42, 0.10)
const OK := Color(0.25, 0.86, 0.50)
const BAD := Color(1.0, 0.27, 0.22)
const BEST := Color(0.74, 0.42, 1.0)
static var _theme: Theme
static var _boxes := {}


static var _fonts := {}
static func font(w := "Medium") -> Font:
	if not _fonts.has(w):
		_fonts[w] = load("res://assets/fonts/InterDisplay-%s.otf" % w)
		_back(w)
	return _fonts[w]


## Letras de apoyo para los alfabetos que la tipografía del juego no tiene. «n_xx» lleva las justas para la lista de idiomas
static var _script := ""
static var _names := false
static func back_font(s: String) -> void:
	_script = s
	for w in _fonts: _back(w)


## Las letras justas para escribir el nombre de cada idioma en el suyo
static func name_fonts() -> void:
	if _names: return
	_names = true
	for w in _fonts: _back(w)


static func _back(w: String) -> void:
	var l: Array[Font] = []
	for n: String in [_script] + (Loc.LIST.map(func(l: Array) -> String: return "n_" + l[3] if l[3] != "" else "") if _names else []):
		if n == "" or not ResourceLoader.exists("res://assets/fonts/idiomas/%s.ttf" % n): continue
		var v := FontVariation.new()
		v.base_font = load("res://assets/fonts/idiomas/%s.ttf" % n)
		if w != "Medium": v.variation_embolden = 0.55 if w == "Bold" else 0.8
		l.append(v)
	(_fonts[w] as Font).fallbacks = l


## Tamaño para que una frase traducida no ocupe mucho más que la española, que es con la que se midió cada pantalla
static func snug(t: String, size: int, w: String) -> int:
	if not Loc.on or t.length() > 60 or "\n" in t: return size
	var s := Loc.source(t)
	if s == "": return size
	var f := font(w)
	var o := Loc.t(t)
	var a := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 1.12 + size
	var b := f.get_string_size(o, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return size if b <= a else maxi(roundi(size * 0.66), int(size * a / b))


## En móvil todo crece para poder pulsarse con el dedo.
static func big() -> bool:
	return Settings.is_mobile() or bool(Settings.data.touch_force)


## Copia un texto al portapapeles. Si el navegador no deja, lo enseña con «ask» para copiarlo a mano
static func copy(t: String, ask := "Copia el enlace") -> void:
	if Settings.is_web(): JavaScriptBridge.eval("navigator.clipboard.writeText(%s).catch(()=>prompt(%s,%s))" % [JSON.stringify(t), JSON.stringify(Loc.t(ask)), JSON.stringify(t)])
	else: DisplayServer.clipboard_set(t)


## El menú de compartir del teléfono, desde el navegador
static func share(t: String, url := "") -> void:
	JavaScriptBridge.eval("navigator.share({title:'VÉRTICE',text:%s%s}).catch(()=>{})" % [JSON.stringify(t), "" if url == "" else ",url:" + JSON.stringify(url)])


static func box(c: Color, r := 6, border := Color(0, 0, 0, 0), pad := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(r)
	if border.a > 0.0:
		b.border_color = border
		b.set_border_width_all(2)
	b.set_content_margin_all(pad)
	return b


static var _dot := {}
## Círculo relleno con una textura en vez de con triángulos: muchos seguidos salen en un solo dibujo, y de borde suave
static func dot(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	var n := 32 if r < 20.0 else 256
	if not _dot.has(n):
		var im := Image.create(n, n, false, Image.FORMAT_LA8)
		for y in n: for x in n: im.set_pixel(x, y, Color(1, 1, 1, clampf(n * 0.5 - 1.0 - Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() + 0.5, 0.0, 1.0)))
		_dot[n] = ImageTexture.create_from_image(im)
	r *= n * 0.5 / (n * 0.5 - 1.0)
	c.draw_texture_rect(_dot[n], Rect2(p.x - r, p.y - r, r * 2.0, r * 2.0), false, col)


## Igual que box, pero reutiliza los estilos: es lo que se usa al dibujar en cada fotograma.
static func dbox(c: Color, r := 6, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var key := Vector3i(int(c.to_rgba32() & 0xF8F8F8F8), r, int(border.to_rgba32() & 0xF8F8F8F8))
	var b: StyleBoxFlat = _boxes.get(key)
	if b == null:
		b = box(c, r, border)
		_boxes[key] = b
	return b


static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 26
	var up := box(Color(1, 1, 1, 0.06), 6, Color(0, 0, 0, 0), 16)
	var hov := box(Color(1, 1, 1, 0.13), 6, Color(0, 0, 0, 0), 16)
	var foc := box(Color(0, 0, 0, 0), 6, ACC, 16)
	var prs := box(ACC, 6, Color(0, 0, 0, 0), 16)
	for c in ["Button", "OptionButton", "CheckButton"]:
		t.set_stylebox("normal", c, up)
		t.set_stylebox("hover", c, hov)
		t.set_stylebox("pressed", c, prs if c == "Button" else hov)
		t.set_stylebox("hover_pressed", c, prs if c == "Button" else hov)
		t.set_stylebox("focus", c, foc)
		t.set_stylebox("disabled", c, box(Color(1, 1, 1, 0.02), 6, Color(0, 0, 0, 0), 16))
		t.set_color("font_color", c, TXT)
		t.set_color("font_hover_color", c, Color.WHITE)
		t.set_color("font_pressed_color", c, Color(0.05, 0.03, 0.02) if c == "Button" else TXT)
		t.set_color("font_hover_pressed_color", c, Color(0.05, 0.03, 0.02) if c == "Button" else TXT)
		t.set_color("font_focus_color", c, Color.WHITE)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 10, LINE, 28))
	t.set_stylebox("panel", "PopupMenu", box(Color(0.07, 0.08, 0.10, 0.98), 6, LINE, 12))
	t.set_constant("v_separation", "PopupMenu", 18)
	t.set_font_size("font_size", "PopupMenu", 26)
	t.set_stylebox("slider", "HSlider", box(Color(1, 1, 1, 0.14), 4, Color(0, 0, 0, 0), 4))
	t.set_stylebox("grabber_area", "HSlider", box(ACC, 4, Color(0, 0, 0, 0), 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACC, 4, Color(0, 0, 0, 0), 4))
	t.set_stylebox("focus", "HSlider", box(Color(0, 0, 0, 0), 4, ACC, 6))
	var g := _disc(30)
	t.set_icon("grabber", "HSlider", g)
	t.set_icon("grabber_highlight", "HSlider", g)
	var on := _pill(true)
	var off := _pill(false)
	for k in ["checked", "checked_disabled", "checked_mirrored"]: t.set_icon(k, "CheckButton", on)
	for k in ["unchecked", "unchecked_disabled", "unchecked_mirrored"]: t.set_icon(k, "CheckButton", off)
	for k in ["normal", "hover", "pressed", "hover_pressed"]: t.set_stylebox(k, "CheckButton", box(Color(0, 0, 0, 0), 6, Color(0, 0, 0, 0), 10))
	t.set_stylebox("focus", "CheckButton", box(Color(0, 0, 0, 0), 24, ACC, 10))
	t.set_constant("separation", "VBoxContainer", 12)
	t.set_constant("separation", "HBoxContainer", 16)
	_theme = t
	return t


static func _disc(n: int) -> ImageTexture:
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length()
			im.set_pixel(x, y, Color(1, 1, 1, clampf(n * 0.5 - d, 0, 1)))
	return ImageTexture.create_from_image(im)


static func _pill(on: bool) -> ImageTexture:
	var w := 78
	var h := 42
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := h * 0.5
	var kx := w - r if on else r
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(Vector2(clampf(p.x, r, w - r), r))
			var c := ACC if on else Color(0.30, 0.33, 0.37)
			c.a = clampf(r - d, 0.0, 1.0)
			im.set_pixel(x, y, c.lerp(Color(1, 1, 1, c.a), clampf(r - 5.0 - p.distance_to(Vector2(kx, r)), 0.0, 1.0)))
	return ImageTexture.create_from_image(im)


static func label(t: String, size := 26, col := TXT, w := "Medium") -> Label:
	var l := Label.new()
	t = Loc.show(t)
	l.text = t
	l.add_theme_font_override("font", font(w))
	l.add_theme_font_size_override("font_size", snug(t, size, w))
	l.add_theme_color_override("font_color", col)
	return l


static func button(t: String, cb: Callable, size := 28, primary := false) -> Button:
	var b := Button.new()
	t = Loc.show(t)
	b.text = t
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", snug(t, size, "Bold"))
	b.add_theme_font_override("font", font("Bold"))
	b.custom_minimum_size.y = 84 if big() else 62
	if primary:
		b.add_theme_stylebox_override("normal", box(ACC, 6, Color(0, 0, 0, 0), 18))
		b.add_theme_stylebox_override("hover", box(ACC.lightened(0.18), 6, Color(0, 0, 0, 0), 18))
		b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), 6, Color.WHITE, 18))
		for c in ["font_color", "font_hover_color", "font_focus_color"]: b.add_theme_color_override(c, Color(0.06, 0.03, 0.01))
	b.pressed.connect(func() -> void:
		sound("ui_ok")
		cb.call())
	b.focus_entered.connect(sound.bind("ui_move"))
	return b


static func sound(n: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return
	var p: AudioStreamPlayer = tree.root.get_node_or_null("UiSound")
	if p == null:
		p = AudioStreamPlayer.new()
		p.name = "UiSound"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		if AudioServer.get_bus_index("Interfaz") >= 0: p.bus = "Interfaz"
		tree.root.add_child(p)
	p.stream = load("res://assets/audio/%s.wav" % n)
	p.play()


## Fila «etiqueta + control» de los menús
static func row(t: String, c: Control, help := "") -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size.y = 76 if big() else 58
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(flow(label(t, 25)))
	if help != "":
		var l := label(help, 18, DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	h.add_child(v)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(c)
	return h


static func option(items: Array, cur: int, cb: Callable, w := 320) -> OptionButton:
	var o := OptionButton.new()
	for i in items: o.add_item(Loc.show(str(i)))
	o.selected = cur
	o.custom_minimum_size = Vector2(w, 68 if big() else 52)
	o.item_selected.connect(func(i: int) -> void:
		sound("ui_ok")
		cb.call(i))
	return o


static func toggle(v: bool, cb: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = v
	c.custom_minimum_size = Vector2(98, 68 if big() else 52)
	c.toggled.connect(func(x: bool) -> void:
		sound("ui_ok")
		cb.call(x))
	return c


## Deslizador con su valor escrito al lado
static func slider(v: float, lo: float, hi: float, step: float, fmt: Callable, cb: Callable, w := 340) -> HBoxContainer:
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = v
	s.custom_minimum_size = Vector2(w, 60 if big() else 44)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := label(fmt.call(v), 24, TXT, "Bold")
	l.custom_minimum_size.x = 118
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(x: float) -> void:
		l.text = fmt.call(x)
		cb.call(x))
	h.add_child(s)
	h.add_child(l)
	return h


static func pct(v: float) -> String:
	return Loc.f("%d %%", roundi(v * 100.0))


static func hhmm(v: float) -> String:
	return "%02d:%02d" % [int(v) % 24, int(fposmod(v, 1.0) * 60.0 + 0.01)]


const CLASS_COL := {"D": Color(0.52, 0.58, 0.64), "C": Color(0.20, 0.68, 0.42), "B": Color(0.16, 0.55, 0.95), "A": Color(0.62, 0.38, 0.98), "S": Color(1.0, 0.60, 0.10), "R": Color(0.95, 0.18, 0.20)}


## Placa con la clase y el índice de rendimiento
static func badge(index: int, size := 21) -> Control:
	var k := VehicleSpec.class_of(index)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for q in [[k, CLASS_COL[k], Color.WHITE], [str(index), Color(1, 1, 1, 0.10), TXT]]:
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b := box(q[1], 0)
		b.content_margin_left = 10
		b.content_margin_right = 10
		b.content_margin_top = 2
		b.content_margin_bottom = 2
		p.add_theme_stylebox_override("panel", b)
		p.add_child(label(q[0], size, q[2], "Black"))
		h.add_child(p)
	return h


## Barra con nombre y valor. f de 0 a 1.
static func bar(t: String, val: String, f: float, col := ACC, w := 0.0) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if w > 0.0: v.custom_minimum_size.x = w
	var h := HBoxContainer.new()
	var a := label(t, 20, DIM)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(label(val, 21, TXT, "Bold"))
	v.add_child(h)
	var p := ProgressBar.new()
	p.show_percentage = false
	p.max_value = 1.0
	p.step = 0.001
	p.value = clampf(f, 0.0, 1.0)
	p.custom_minimum_size.y = 8
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("background", box(Color(1, 1, 1, 0.12), 4))
	p.add_theme_stylebox_override("fill", box(col, 4))
	v.add_child(p)
	return v


## Fila pulsable de una lista: contenido a medida dentro de un botón
static func list_button(selected: bool, cb: Callable, h := 0.0) -> Array:
	var b := Button.new()
	b.custom_minimum_size.y = h if h > 0.0 else (96.0 if big() else 78.0)
	mark(b, selected)
	b.pressed.connect(func() -> void:
		sound("ui_ok")
		cb.call())
	b.focus_entered.connect(sound.bind("ui_move"))
	var row_ := HBoxContainer.new()
	row_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row_.offset_left = 16
	row_.offset_right = -16
	row_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row_)
	return [b, row_]


static func mark(b: Button, on: bool) -> void:
	b.add_theme_stylebox_override("normal", box(Color(ACC, 0.22) if on else Color(1, 1, 1, 0.05), 6, Color(ACC, 0.8) if on else Color(0, 0, 0, 0), 12))


static func flow(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Botón que explica por qué no se puede pulsar
static func expand(b: Control) -> Control:
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


static func guarded(t: String, why: String, cb: Callable, size := 28, primary := true) -> Button:
	var b := button(t if why == "" else why, cb, size, primary and why == "")
	b.disabled = why != ""
	b.add_theme_color_override("font_disabled_color", Color(1.0, 0.62, 0.45))
	return b


## Muestrario de los colores lisos. stock: nombre de la primera casilla, «de serie» (vale -1)
static func palette(b: Container, cur: int, cb: Callable, stock := "") -> void:
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	b.add_child(g)
	var bs := {}
	var now := [cur]
	var draw := func() -> void:
		for i in bs:
			var on: bool = now[0] == i
			var col: Color = Color(0.10, 0.11, 0.13) if i < 0 else (Look.COLORS[i][1] as Color).linear_to_srgb()
			for st in ["normal", "hover", "pressed"]: bs[i].add_theme_stylebox_override(st, box(col if st == "normal" else col.lightened(0.12), 6, Color.WHITE if on else Color(1, 1, 1, 0.14)))
	for i in range(-1 if stock != "" else 0, Look.COLORS.size()):
		var q := Button.new()
		q.custom_minimum_size = Vector2(112 if i < 0 else 54, 58 if big() else 46)
		q.text = stock if i < 0 else ""
		q.add_theme_font_size_override("font_size", 19)
		q.tooltip_text = stock if i < 0 else Look.COLORS[i][0]
		q.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), 6, ACC))
		q.pressed.connect(func() -> void:
			sound("ui_ok")
			now[0] = i
			cb.call(i)
			draw.call())
		bs[i] = q
		g.add_child(q)
	draw.call()
