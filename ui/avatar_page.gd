class_name AvatarPage
extends RefCounted
## Tu personaje: cuerpo, ropa y colores. Se ve al natural mientras lo cambias, en el expositor del menú o en plena calle.
var m: Control
var cam: Camera3D


func _init(main: Control) -> void: m = main


## En plena calle, la cámara se planta delante de ti mientras te cambias
func tick() -> void:
	if cam == null: return
	if m.game == null or m.stack.is_empty() or m.stack[-1] != page:
		var g: Game = m.game
		cam.queue_free()
		cam = null
		if g and is_instance_valid(g.rig): g.rig.cam.make_current()
		return
	_aim()


func _aim() -> void:
	var b: Walker = (m.game as Roam).foot.body
	var f := Vector3(-sin(b.yaw), 0, -cos(b.yaw))
	var at := b.global_position + Vector3(0, 0.98, 0)
	cam.global_position = (m.game as Roam).foot._clear(at, at + (f * 2.9 + Vector3(0, 0.35, 0)).rotated(Vector3.UP, 0.35), 0.2)
	cam.look_at(at)
	cam.h_offset = -0.55 * cam.global_position.distance_to(at) / 2.9


func _wear(a: Dictionary) -> void:
	SaveGame.data.avatar = a
	SaveGame.save_game()
	if m.show3d: m.show3d.show_person(a)
	if m.game is Roam: (m.game as Roam).foot.dress()
	Net.update_me()


func page() -> void:
	var a := Avatar.mine()
	if m.show3d: m.show3d.show_person(a)
	elif m.game is Roam and (m.game as Roam).foot.on and cam == null:
		cam = Camera3D.new()
		cam.fov = 42.0
		cam.process_mode = Node.PROCESS_MODE_ALWAYS
		m.add_child(cam)
		cam.make_current()
		_aim()
	var v: VBoxContainer = m._panel(minf(700.0, m.size.x * 0.58), "Tu personaje", "Así te ven cuando bajas del coche, también tus amigos en línea.")
	var c: VBoxContainer = m._scroll(v)
	_pick(c, a, "body", "Estilo", Avatar.BODIES)
	c.add_child(Kit.label("Color de arriba", 22, Kit.DIM))
	_swatches(c, a, "top", Avatar.TOPS, Avatar.TOP_NAMES)
	c.add_child(Kit.label("Color de los detalles", 22, Kit.DIM))
	_swatches(c, a, "acc", Avatar.TOPS, Avatar.TOP_NAMES)
	_pick(c, a, "pants", "Pantalón", Avatar.PANTS)
	_pick(c, a, "hair", "Pelo", Avatar.HAIRS)
	c.add_child(Kit.label("Tono de piel", 22, Kit.DIM))
	_swatches(c, a, "skin", Avatar.SKINS.map(func(k: float) -> Color: return Color(0.60, 0.37, 0.26).lerp(Color(0.135, 0.072, 0.046), k * k).linear_to_srgb()), range(1, 8).map(func(i: int) -> String: return Loc.f("Tono %d", i)))
	_pick(c, a, "tall", "Estatura", ["Muy baja", "Algo baja", "Normal", "Alta", "Muy alta"])
	var h := HBoxContainer.new()
	v.add_child(h)
	var b := Kit.button("Volver", m.back)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b)
	b = Kit.button("Al azar", func() -> void:
		var r := RandomNumberGenerator.new()
		r.randomize()
		_wear(Avatar.random(r))
		m._rebuild())
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b)


func _pick(c: Container, a: Dictionary, k: String, t: String, names: Array) -> void:
	c.add_child(Kit.row(t, Kit.option(names, int(a[k]), func(i: int) -> void:
		a[k] = i
		_wear(a))))


func _swatches(c: Container, a: Dictionary, k: String, cols: Array, names: Array) -> void:
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	c.add_child(g)
	var bs := []
	var draw := func() -> void:
		for i in bs.size():
			var col: Color = cols[i]
			for st in ["normal", "hover", "pressed"]: bs[i].add_theme_stylebox_override(st, Kit.box(col if st == "normal" else col.lightened(0.12), 6, Color.WHITE if int(a[k]) == i else Color(1, 1, 1, 0.14)))
	for i in cols.size():
		var q := Button.new()
		q.custom_minimum_size = Vector2(62 if Kit.big() else 54, 58 if Kit.big() else 46)
		q.tooltip_text = names[i]
		q.add_theme_stylebox_override("focus", Kit.box(Color(0, 0, 0, 0), 6, Kit.ACC))
		q.pressed.connect(func() -> void:
			Kit.sound("ui_ok")
			a[k] = i
			_wear(a)
			draw.call())
		bs.append(q)
		g.add_child(q)
	draw.call()
