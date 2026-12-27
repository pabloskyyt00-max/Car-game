class_name WorkPages
extends RefCounted
## Lo común a las páginas del desguace y del taller: trabajan sobre una escena propia en vez del expositor.
var m: Control


func _init(main: Control) -> void:
	m = main


func tick(_dt: float) -> void:
	pass


## Vacía un contenedor para volver a llenarlo
static func wipe(v: Node) -> void:
	for x in v.get_children():
		v.remove_child(x)
		x.queue_free()


static func clock(s: int) -> String:
	return "%d:%02d" % [maxi(0, s) / 60, maxi(0, s) % 60]


static func tint(c: float) -> Color:
	return Kit.OK if c >= 0.75 else (Kit.TXT if c >= 0.5 else (Kit.ACC if c >= 0.25 else Kit.BAD))


## Fila con título, detalle y un dato a la derecha
static func line(sel: bool, cb: Callable, t: String, sub: String, right: String, col := Kit.TXT, h := 0.0) -> Button:
	var lb := Kit.list_button(sel, cb, h)
	var a := VBoxContainer.new()
	a.add_theme_constant_override("separation", 0)
	a.alignment = BoxContainer.ALIGNMENT_CENTER
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := Kit.label(t, 23 if h > 0.0 else 25, Kit.TXT, "Bold")
	nm.clip_text = true
	a.add_child(nm)
	if sub != "":
		var su := Kit.label(sub, 18, Kit.DIM)
		su.clip_text = true
		a.add_child(su)
	lb[1].add_child(a)
	if right != "":
		var r := Kit.label(right, 20, col, "Bold")
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lb[1].add_child(r)
	return lb[0]


static func flowbox(v: Container) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 10)
	f.add_theme_constant_override("v_separation", 10)
	v.add_child(f)
	return f


static func add(f: Container, b: Button, grow := true) -> Button:
	if grow: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	f.add_child(b)
	return b


## Lo que se ve si todavía no ha llegado el paquete del taller (versión del navegador)
func waiting(t: String) -> void:
	var v: VBoxContainer = m._panel(560, t, "Descargando…")
	m._gap(v)
	v.add_child(Kit.button("Volver", m.back))
