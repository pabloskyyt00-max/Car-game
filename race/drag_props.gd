class_name DragProps
extends StreetProps
## La pista de aceleración montada: el árbol de semáforos entre las dos calles, el charco de quemar ruedas, los haces de la línea y,
## pasada la meta, un marcador por calle con el tiempo y la velocidad.
const ON := {"pre": Color(1.0, 0.86, 0.55), "amber": Color(1.0, 0.55, 0.06), "green": Color(0.10, 1.0, 0.28), "red": Color(1.0, 0.06, 0.04)}
var d: DragSession
var _lens := []              ## por calle: {clave: [mallas]}
var _off: StandardMaterial3D
var _lit := {}
var _boards: Array[Label3D] = []
var _glow_: StandardMaterial3D


func setup(s: StreetSession) -> void:
	ses = s
	d = s as DragSession
	road = s.road
	_off = Track._std(Color(0.10, 0.09, 0.08), 0.25, 0.1)
	for k in ON:
		var m := StandardMaterial3D.new()
		m.albedo_color = ON[k]
		m.emission_enabled = true
		m.emission = ON[k]
		m.emission_energy_multiplier = 3.2
		_lit[k] = m
	_tree()
	_ground()
	_finish_boards()
	d.tree_changed.connect(_paint)
	_paint()


func _box(p: Node3D, size_: Vector3, at: Vector3, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size_
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	p.add_child(mi)
	return mi


func _stand(s: float, lat: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var f := road.forward(s)
	n.transform = Transform3D(Basis.looking_at(Vector3(f.x, 0, f.z).normalized()), ses.ground(road.frame(s, lat, 0.0)).origin)
	return n


func _tree() -> void:
	var n := _stand(road.start_s + 7.0, 0.0)
	var dark := Track._std(Color(0.045, 0.05, 0.06), 0.45, 0.4)
	var edge := Track._std(COL, 0.5, 0.1)
	_box(n, Vector3(0.90, 0.16, 0.70), Vector3(0, 0.08, 0), edge)
	_box(n, Vector3(0.13, 2.75, 0.13), Vector3(0, 1.45, 0.05), dark)
	_box(n, Vector3(0.86, 0.34, 0.12), Vector3(0, 2.62, 0.02), dark)
	_box(n, Vector3(0.94, 0.05, 0.16), Vector3(0, 2.82, 0.02), edge)
	var ball := SphereMesh.new()
	ball.radius = 0.095
	ball.height = 0.19
	ball.radial_segments = 14
	ball.rings = 7
	var small := SphereMesh.new()
	small.radius = 0.036
	small.height = 0.072
	small.radial_segments = 8
	small.rings = 4
	for side in [-1.0, 1.0]:
		var l := {}
		var add := func(k: String, m: Mesh, x: float, y: float) -> void:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.position = Vector3(x, y, 0.09)
			mi.scale.z = 0.55
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi)
			l[k] = l.get(k, []) + [mi]
		for i in 2:
			add.call("pre", small, side * (0.14 + 0.17 * i), 2.70)
			add.call("set", small, side * (0.14 + 0.17 * i), 2.55)
		_box(n, Vector3(0.30, 1.30, 0.10), Vector3(side * 0.24, 1.72, 0.02), dark)
		for i in 3: add.call("a%d" % (i + 1), ball, side * 0.24, 2.24 - 0.25 * i)
		add.call("green", ball, side * 0.24, 1.49)
		add.call("red", ball, side * 0.24, 1.24)
		_lens.append(l)
	if int(Settings.gfx("lamps")) > 0:
		var g := OmniLight3D.new()
		g.name = "Luz"
		g.omni_range = 11.0
		g.light_energy = 0.0
		g.shadow_enabled = false
		g.position = Vector3(0, 1.9, 0.9)
		n.add_child(g)
		_lamp = g


var _lamp: OmniLight3D


func _paint() -> void:
	for i in 2:
		var c: Car = ses.cars[i] if i < ses.cars.size() else null
		var s: Dictionary = d.slips.get(c, {}) if c else {}
		var on := {"pre": not s.is_empty() and int(s.stage) > 0 and d.step < DragSession.Step.RUN, "set": s.has("set") and d.step < DragSession.Step.RUN, "red": s.get("foul", false), "green": d.green and not s.get("foul", false)}
		for k in 3: on["a%d" % (k + 1)] = not s.get("foul", false) and (d.amber == 3 if d.pro else d.amber == k + 1)
		for k in on:
			var m: Material = _lit["pre" if k in ["pre", "set"] else ("amber" if k[0] == "a" else k)] if on[k] and c else _off
			for mi: MeshInstance3D in _lens[i][k]: mi.material_override = m
	if _lamp:
		var me: Dictionary = d.slips.get(d.player, {})
		var k := "red" if me.get("foul", false) else ("green" if d.green else ("amber" if d.amber > 0 else ""))
		_lamp.light_energy = 1.6 if k != "" else 0.0
		if k != "": _lamp.light_color = ON[k]


## Charco oscuro donde se quema goma y las dos rayas de la línea
func _ground() -> void:
	var wet := StandardMaterial3D.new()
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.06
	wet.metallic_specular = 0.9
	wet.render_priority = 1
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0.02, 0.022, 0.026, 0.72), Color(0.02, 0.022, 0.026, 0.60), Color(0.02, 0.022, 0.026, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	wet.albedo_texture = t
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.92, 0.92, 0.90)
	white.roughness = 0.7
	for i in 2:
		var lat := road.lane_of(i)
		_decal(road.start_s - DragSession.BOX - 0.4, lat, Vector2(4.6, 8.2), wet, 0.016)
		_decal(road.start_s, lat, Vector2(5.4, 0.16), white, 0.018)
		_decal(road.start_s - 0.55, lat, Vector2(5.4, 0.08), white, 0.018)
		_decal(road.finish - 2.0, lat, Vector2(5.4, 0.45), white, 0.018)
		for z in [-0.0, -0.55]:      # las cajas de los haces, a los lados de cada calle
			for x in [-2.75, 2.75]:
				var b := _stand(road.start_s + z, lat + x)
				_box(b, Vector3(0.12, 0.17, 0.16), Vector3(0, 0.085, 0), Track._std(COL, 0.5, 0.1))


func _decal(s: float, lat: float, size_: Vector2, m: Material, up: float) -> void:
	var q := PlaneMesh.new()
	q.size = size_
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n := _stand(s, lat)
	mi.position.y = up
	n.add_child(mi)


## Dos marcadores pasada la meta, uno por calle, mirando a los que llegan
func _finish_boards() -> void:
	var dark := Track._std(Color(0.045, 0.05, 0.06), 0.5, 0.3)
	for i in 2:
		var n := _stand(road.finish + 26.0, signf(road.lane_of(i)) * (road.sample(road.half_width, road.finish) + 2.6))
		for x in [-1.5, 1.5]: _box(n, Vector3(0.16, 3.0, 0.16), Vector3(x, 1.5, 0), dark)
		_box(n, Vector3(3.9, 1.9, 0.22), Vector3(0, 3.6, 0), dark)
		_box(n, Vector3(3.9, 0.10, 0.26), Vector3(0, 4.58, 0), Track._std(COL, 0.5, 0.1))
		var l := Label3D.new()
		l.font = Kit.font("Black")
		l.font_size = 96
		l.pixel_size = 0.0088
		l.outline_size = 0
		l.modulate = Color(1.0, 0.66, 0.16)
		l.line_spacing = -18.0
		l.double_sided = false
		l.position = Vector3(0, 3.6, 0.13)
		l.text = "--.---"
		n.add_child(l)
		_boards.append(l)


func _process(_dt: float) -> void:
	for i in mini(2, ses.cars.size()):
		var s: Dictionary = d.slips[ses.cars[i]]
		if s.t.size() > d.to and not s.has("shown"):
			s.shown = true
			_boards[i].text = Loc.f("%.3f\n%d km/h", [float(s.t[d.to]), roundi(float(s.v[d.to]))])
