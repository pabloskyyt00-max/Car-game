class_name EngineFx
extends Node3D
## Lo que se ve de un motor al límite: las llamas del nitro por el escape y la humareda cuando revienta.
static var _pipes := {}
var body: VehicleBody
var _flames: Array[MeshInstance3D] = []
var _smoke: GPUParticles3D
var _k := 0.0


## Salidas de escape de un modelo: [x, y, radio]
static func pipes(id: String) -> Array:
	if _pipes.is_empty(): _pipes = JSON.parse_string(FileAccess.get_file_as_string("res://data/escapes.json"))
	return _pipes.get(id, [[0.42, 0.30, 0.04], [-0.42, 0.30, 0.04]])


func setup(c: VehicleBody) -> void:
	body = c
	c.engine_blown.connect(_blow)
	if c.blown(): _blow()


func _process(dt: float) -> void:
	if _k == 0.0 and not body.nos_on and _smoke == null: return
	if body.nos_on and _flames.is_empty(): _build()
	_k = move_toward(_k, 1.0 if body.nos_on else 0.0, dt * (14.0 if body.nos_on else 7.0))
	for i in _flames.size():
		var f := _flames[i]
		f.visible = _k > 0.02
		if not f.visible: continue
		var j := _k * randf_range(0.72, 1.12)
		f.scale = Vector3(lerpf(0.7, 1.0, j), j, lerpf(0.7, 1.0, j))
	if _smoke: _smoke.emitting = body.blown()


func _build() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := Gradient.new()
	g.set_color(0, Color(0.10, 0.22, 1.0, 0.0))      # la punta
	g.add_point(0.45, Color(0.16, 0.42, 1.0, 0.75))
	g.set_color(g.get_point_count() - 1, Color(0.85, 0.95, 1.0, 1.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 0.5)      # el lateral del cilindro ocupa la mitad de arriba de la textura
	gt.width = 4
	gt.height = 64
	m.albedo_texture = gt
	for p in pipes(body.spec.id):
		var c := CylinderMesh.new()
		var l := 0.55
		c.top_radius = 0.004
		c.bottom_radius = maxf(0.028, float(p[2]) * 0.8)
		c.height = l
		c.cap_top = false
		c.cap_bottom = false
		c.radial_segments = 10
		c.rings = 3
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hold := Node3D.new()      # la base se queda en el tubo y la llama crece hacia atrás
		hold.position = Vector3(p[0], p[1], float(body.spec.vis.z_rear) + 0.01)
		hold.rotation.x = PI * 0.5
		add_child(hold)
		var piv := Node3D.new()
		hold.add_child(piv)
		mi.position.y = l * 0.5
		var s := MeshInstance3D.new()
		s.visible = false
		piv.add_child(s)
		s.add_child(mi)
		_flames.append(s)


func _blow() -> void:
	if _smoke: return
	var p := TyreEffects.puffs(0, Color(0.17, 0.17, 0.18), 0.55, 46)
	p.position = Vector3(0, 0.75, float(body.spec.vis.engine_z))
	add_child(p)
	_smoke = p
