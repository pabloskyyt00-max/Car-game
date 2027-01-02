class_name PhotoPage
extends RefCounted
## Modo foto: la partida se para y la cámara se mueve libre alrededor del coche. Se abre desde la pausa o con su tecla.
## Se arrastra para girar, con dos dedos o la rueda se acerca, y con el botón derecho (o tres dedos) se desplaza el encuadre.
const MIN_D := 1.2
const MAX_D := 26.0
const REACH := 9.0              ## cuánto se puede separar el encuadre del coche
## nombre, luz, contraste, saturación, tinte, sombras
const FILTERS := [["Natural", 1.0, 1.0, 1.0, Vector3.ONE, Vector3.ZERO], ["Vivo", 1.03, 1.10, 1.32, Vector3.ONE, Vector3.ZERO], ["Cálido", 1.03, 1.04, 1.05, Vector3(1.09, 1.0, 0.86), Vector3(0.02, 0.0, 0.0)],
	["Frío", 1.0, 1.06, 0.88, Vector3(0.90, 1.0, 1.12), Vector3(0.0, 0.0, 0.03)], ["Cine", 0.98, 1.14, 0.92, Vector3(1.06, 1.0, 0.92), Vector3(0.0, 0.02, 0.045)], ["Desvaído", 1.06, 0.82, 0.62, Vector3(1.03, 1.0, 0.95), Vector3(0.03, 0.03, 0.045)],
	["Blanco y negro", 1.02, 1.18, 0.0, Vector3.ONE, Vector3.ZERO], ["Sepia", 1.03, 1.05, 0.0, Vector3(1.10, 0.95, 0.74), Vector3(0.03, 0.015, 0.0)]]
var m: Control
var cam: Camera3D
var direct := false             ## abierto con la tecla, sin pasar por la pausa: al salir se sigue conduciendo
var yaw := 0.0
var pitch := 0.16
var dist := 5.5
var fov := 45.0
var roll := 0.0
var off := Vector3.ZERO
var blur := 0.0
var filt := 0
var light := 1.0
var vig := 0.25
var bars := false
var who := 0
var shots := 0                  ## fotos hechas y dónde ha quedado la última
var last := ""
var _attr: CameraAttributesPractical
var _hidden := false
var _busy := false
var _rect: ColorRect
var _pad: Control
var _fingers := {}
var _inside := false
var _moved := 0.0


func _init(main: Control) -> void:
	m = main


func button(size := 30) -> Button:
	return Kit.button("Modo foto", m.go.bind(page), size)


func can() -> bool: return m.game != null and m.game.ready_to_run and m.game.player != null


## Con la tecla: para la partida y abre; dentro del modo foto, dispara
func key() -> void:
	if cam:
		if PlayerInput.last_device != "mando": shoot()      # con el mando esa dirección mueve los controles
		return
	if not can() or m.stack.size() > 0 or m.game.stopped(): return
	m.pause()
	if m.stack.is_empty(): return
	direct = true
	m.go(page)


func cars() -> Array:
	var g: Game = m.game
	if g.replay.on: return ([g.replay.who] + g.replay.cast().filter(func(n: int) -> bool: return n != g.replay.who)).map(func(n: int) -> Node3D: return g.replay.car_of(n)).slice(0, 12)
	var l: Array = [g.player]
	var me: Node3D = (g as Roam).foot.body if g is Roam and (g as Roam).foot.on else null
	if me: l.push_front(me)
	var near: Array = (g.session.cars.duplicate() if g.session else []) + (g.mates.values() if "mates" in g else [])
	near = near.filter(func(c: Node3D) -> bool: return c != g.player and is_instance_valid(c) and c.visible and c.global_position.distance_to(g.player.global_position) < 250.0)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(g.player.global_position) < b.global_position.distance_squared_to(g.player.global_position))
	return l + near.slice(0, 11)


func _open() -> void:
	var g: Game = m.game
	cam = Camera3D.new()
	cam.process_mode = Node.PROCESS_MODE_ALWAYS
	cam.near = 0.05
	cam.far = 9000.0
	_attr = CameraAttributesPractical.new()
	cam.attributes = _attr
	m.add_child(cam)
	cam.make_current()
	_inside = g.rig.is_inside() and not g.replay.on
	if g.replay.on: g.replay.cam.away = true
	if _inside:
		g.player.visual.set_inside(false)
	who = 0
	off = Vector3.ZERO
	yaw = 0.7
	pitch = 0.14
	roll = 0.0
	_hidden = false
	_place()


func close() -> void:
	if cam == null: return
	cam.queue_free()
	cam = null
	_fingers.clear()
	direct = false
	if m.game and m.game.replay and m.game.replay.on: return      # la cámara vuelve a la repetición, que se rehace sola
	if m.game and is_instance_valid(m.game.rig):
		m.game.rig.cam.make_current()
		if _inside: m.game.player.visual.set_inside(true)


func leave() -> void: m.back()


## Se llama en cada fotograma: con el mando gira con el stick derecho y se acerca con los gatillos
func tick(dt: float) -> void:
	if cam == null: return
	if m.game == null or m.stack.is_empty() or m.stack[-1] != page:
		close()
		return
	for d in PlayerInput.pads():
		var x := PlayerInput.dead(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), 0.15)
		var y := PlayerInput.dead(Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y), 0.15)
		if x != 0.0 or y != 0.0: turn(Vector2(x, y) * dt * 420.0)
		var z := Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) - Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT)
		if absf(z) > 0.1: zoom(exp(z * dt * 1.4))
	_place()


func turn(px: Vector2) -> void:
	var k := clampf(cam.fov / 60.0, 0.15, 1.2)
	yaw = wrapf(yaw - px.x * 0.0052 * k, -PI, PI)
	pitch = clampf(pitch + px.y * 0.0040 * k, -0.35, 1.5)


func zoom(k: float) -> void: dist = clampf(dist * k, MIN_D, MAX_D)


func pan(px: Vector2) -> void:
	var k := dist * tan(deg_to_rad(cam.fov * 0.5)) * 2.0 / maxf(1.0, m.size.y)
	off -= cam.global_basis.x * px.x * k
	off += cam.global_basis.y * px.y * k
	off = off.limit_length(REACH)


func _place() -> void:
	var l := cars()
	who = clampi(who, 0, l.size() - 1)
	var c: Node3D = l[who]
	var x := c.get_global_transform_interpolated()
	var t := x.origin + Vector3(0, 1.0 if c is Walker else 0.62, 0) + off
	var a := (atan2(x.basis.z.x, x.basis.z.z) if not c is Walker else (c as Walker).yaw + PI) + yaw
	var p := t + Vector3(sin(a) * cos(pitch), sin(pitch), cos(a) * cos(pitch)) * dist
	# Ni bajo tierra ni al otro lado de una pared
	var sp := cam.get_world_3d().direct_space_state
	if sp:
		var q := PhysicsRayQueryParameters3D.create(t, p)
		q.exclude = l.filter(func(b: Node3D) -> bool: return b is CollisionObject3D).map(func(b: CollisionObject3D) -> RID: return b.get_rid())
		var h := sp.intersect_ray(q)
		if h: p = h.position + (t - p).normalized() * 0.18
		q.from = p + Vector3(0, 1.5, 0)
		q.to = p - Vector3(0, 0.28, 0)
		h = sp.intersect_ray(q)
		if h and h.normal.y > 0.4 and h.position.y < t.y + 0.4: p.y = maxf(p.y, h.position.y + 0.28)
	cam.global_position = p
	if p.distance_squared_to(t) > 0.01: cam.look_at(t, Vector3.UP if absf((t - p).normalized().y) < 0.998 else x.basis.z)
	cam.rotate_object_local(Vector3.BACK, deg_to_rad(roll))
	cam.fov = fov
	var f := p.distance_to(t)
	_attr.dof_blur_far_enabled = blur > 0.01
	_attr.dof_blur_near_enabled = blur > 0.01
	_attr.dof_blur_amount = blur * 0.16
	_attr.dof_blur_far_distance = f + lerpf(6.0, 1.6, blur)
	_attr.dof_blur_far_transition = lerpf(14.0, 3.0, blur)
	_attr.dof_blur_near_distance = maxf(0.05, f - lerpf(4.0, 1.7, blur))
	_attr.dof_blur_near_transition = 1.2


static func has_blur() -> bool: return RenderingServer.get_current_rendering_method() != "gl_compatibility"


func _paint() -> void:
	if not is_instance_valid(_rect): return
	var f: Array = FILTERS[filt]
	var s: ShaderMaterial = _rect.material
	for q in [["light", f[1] * light], ["contrast", f[2]], ["sat", f[3]], ["tint", f[4]], ["shade", f[5]], ["vignette", vig], ["bars", 0.115 if bars else 0.0]]: s.set_shader_parameter(q[0], q[1])


func page() -> void:
	if not can():
		m.back()
		return
	if cam == null: _open()
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = ShaderMaterial.new()
	(_rect.material as ShaderMaterial).shader = load("res://shaders/photo.gdshader")
	m.layer.add_child(_rect)
	_paint()
	_pad = Control.new()
	_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pad.gui_input.connect(_input)
	m.layer.add_child(_pad)
	if _hidden:
		_corner()
		return
	var v: VBoxContainer = m._panel(500, "Modo foto", "")
	var c: VBoxContainer = m._scroll(v)
	var l := cars()
	if l.size() > 1: c.add_child(Kit.row("Encuadrar", Kit.option(l.map(func(x: Node3D) -> String: return "Yo" if x is Walker else "El mío" if x == m.game.player else String(x.get("driver_name"))), who, func(i: int) -> void:
		who = i
		off = Vector3.ZERO, 230)))
	_slide(c, "Zoom", 78.0 - fov, 0.0, 68.0, 1.0, func(x: float) -> String: return Loc.f("%.0f mm", (12.0 / tan(deg_to_rad((78.0 - x) * 0.5)))), func(x: float) -> void: fov = 78.0 - x)
	_slide(c, "Inclinar", roll, -45.0, 45.0, 1.0, func(x: float) -> String: return Loc.f("%+.0f°", x) if absf(x) > 0.5 else "recta", func(x: float) -> void: roll = x)
	if has_blur(): _slide(c, "Desenfocar el fondo", blur, 0.0, 1.0, 0.05, Kit.pct, func(x: float) -> void: blur = x)
	c.add_child(Kit.row("Filtro", Kit.option(FILTERS.map(func(q: Array) -> String: return q[0]), filt, func(i: int) -> void:
		filt = i
		_paint(), 230)))
	_slide(c, "Luz", light, 0.6, 1.6, 0.05, Kit.pct, func(x: float) -> void:
		light = x
		_paint())
	_slide(c, "Oscurecer las esquinas", vig, 0.0, 1.0, 0.05, Kit.pct, func(x: float) -> void:
		vig = x
		_paint())
	c.add_child(Kit.row("Franjas de cine", Kit.toggle(bars, func(x: bool) -> void:
		bars = x
		_paint())))
	c.add_child(Kit.flow(Kit.label("Arrastra para girar y usa dos dedos para acercarte." if DisplayServer.is_touchscreen_available() else "Arrastra para girar, la rueda acerca y con el botón derecho se mueve el encuadre.", 19, Kit.DIM)))
	v.add_child(Kit.button("Hacer la foto", shoot, 28, true))
	v.add_child(Kit.button("Quitar los controles", func() -> void:
		_hidden = true
		m._rebuild(), 24))
	v.add_child(Kit.button(("Seguir andando" if m.game is Roam and (m.game as Roam).foot.on else "Seguir conduciendo") if direct else "Volver", leave, 24))


func _slide(c: Container, t: String, val: float, lo: float, hi: float, step: float, fmt: Callable, cb: Callable) -> void:
	c.add_child(Kit.label(t, 21, Kit.DIM))
	c.add_child(Kit.slider(val, lo, hi, step, fmt, cb, 300))


## Sin panel: solo el disparador y volver a los controles, en una esquina
func _corner() -> void:
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	h.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	h.grow_vertical = Control.GROW_DIRECTION_BEGIN
	h.offset_right = -m.margin() - m._safe()
	h.offset_bottom = -m.margin()
	h.modulate.a = 0.75
	m.layer.add_child(h)
	h.add_child(Kit.button("Controles", func() -> void:
		_hidden = false
		m._rebuild(), 22))
	h.add_child(Kit.button("Hacer la foto", shoot, 22, true))


func _input(ev: InputEvent) -> void:
	if cam == null: return
	if ev is InputEventScreenTouch:
		if ev.pressed: _fingers[ev.index] = ev.position
		else: _fingers.erase(ev.index)
	elif ev is InputEventScreenDrag:
		var was := _fingers.duplicate()
		_fingers[ev.index] = ev.position
		if _fingers.size() == 1: turn(ev.relative)
		elif _fingers.size() == 2 and was.has(ev.index):
			var o: Vector2 = _fingers[_fingers.keys().filter(func(k: int) -> bool: return k != ev.index)[0]]
			zoom(clampf((was[ev.index] as Vector2).distance_to(o) / maxf(20.0, ev.position.distance_to(o)), 0.8, 1.25))
		else: pan(ev.relative / 3.0)
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if ev.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE): pan(ev.relative)
		elif ev.button_mask & MOUSE_BUTTON_MASK_LEFT: turn(ev.relative)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP: zoom(0.92)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom(1.0 / 0.92)


# --- Disparar --------------------------------------------------------------------------------------------------------------
## La foto sale sin menús y a la resolución completa de la pantalla, aunque el juego esté dibujando a menos
func shoot() -> void:
	if _busy or cam == null: return
	_busy = true
	var vp := m.get_viewport()
	var sc := vp.scaling_3d_scale
	vp.scaling_3d_scale = maxf(1.0, sc)
	var hid := []
	for x in m.layer.get_children() + m.get_children():
		if x is CanvasItem and x != _rect and x != m.layer and x.visible:
			x.visible = false
			hid.append(x)
	for i in 4: await m.get_tree().process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
	var t := vp.get_texture()
	var im := t.get_image() if t else null
	for x in hid: if is_instance_valid(x): x.visible = true
	vp.scaling_3d_scale = sc
	_busy = false
	if im == null or im.is_empty():
		m.toast("No se ha podido hacer la foto")
		return
	im.convert(Image.FORMAT_RGB8)
	Kit.sound("ui_ok")
	last = _keep(im)
	if last != "": shots += 1
	m.toast(last if last != "" else "No hay sitio para guardar la foto")


static func file_name() -> String:
	var d := Time.get_datetime_dict_from_system()
	return Loc.f("VERTICE %04d-%02d-%02d %02d.%02d.%02d", [d.year, d.month, d.day, d.hour, d.minute, d.second])


static func _write(im: Image, path: String) -> bool:
	return im.save_jpg(path, 0.93) == OK and FileAccess.file_exists(path)


## Guarda en Imágenes; si el sistema no deja, en la carpeta del juego. Devuelve el aviso que se enseña.
static func _keep(im: Image) -> String:
	var nm := file_name() + ".jpg"
	if Settings.is_web():
		JavaScriptBridge.download_buffer(im.save_jpg_to_buffer(0.93), nm, "image/jpeg")
		return Loc.f("Foto descargada: %s", nm)
	if OS.get_name() != "iOS":
		var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir.path_join("VERTICE"))
			if _write(im, dir.path_join("VERTICE").path_join(nm)): return "Foto guardada en Imágenes › VERTICE"
			if _write(im, dir.path_join(nm)): return "Foto guardada en Imágenes"
		if OS.get_name() == "Android":      # sin permiso para la galería queda en la carpeta del juego que sí se ve con un gestor de archivos
			dir = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES, false)
			DirAccess.make_dir_recursive_absolute(dir)
			if dir != "" and _write(im, dir.path_join(nm)): return Loc.f("Foto guardada en %s", dir)
	DirAccess.make_dir_recursive_absolute("user://fotos")
	if not _write(im, "user://fotos/" + nm): return ""
	return "Foto guardada: app Archivos › VÉRTICE › fotos" if OS.get_name() == "iOS" else Loc.f("Foto guardada en %s", ProjectSettings.globalize_path("user://fotos"))
