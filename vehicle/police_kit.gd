class_name PoliceKit
extends Node3D
## Coche patrulla de la policía de Aldamar: librea con sus rótulos y puente de luces en el techo. La forma del techo sale de la malla del coche.
const LOOK := {"paint": 5, "pattern": 20, "c2": 14, "c3": 8, "ads": [1, 4, 0, 12]}
const PATH := "res://assets/police/"
static var _roofs := {}
static var _tex: Texture2D
static var _dark: StandardMaterial3D
static var _boxes := {}
var on := false
var _mats: Array[StandardMaterial3D] = []
var _lamp: OmniLight3D
var _t := 0.0


## Aspecto de un coche patrulla; n: número de la unidad
static func look(n: int) -> Dictionary:
	var l := Look.of(LOOK)
	l.ads[1] = 4 + n % 6
	l.plate = "PMA %03d" % (100 + n * 37 % 900)
	return l


## Rótulos propios en lugar de las pegatinas de los patrocinadores
static func paint(mats: Array) -> void:
	if _tex == null: _tex = load(PATH + "rotulos.png")
	for m: ShaderMaterial in mats: if m: m.set_shader_parameter("ads", _tex)


## Punto más alto del techo, hacia la mitad delantera: ahí va el puente
static func roof(sp: VehicleSpec) -> Vector3:
	if _roofs.has(sp.id): return _roofs[sp.id]
	var z := lerpf(float(sp.vis.glass_front), float(sp.vis.glass_rear), 0.42)
	var p := Vector3(0, sp.dimensions.y, z)
	if not Packs.has(Packs.light(sp.id)): return p
	var tm: TriangleMesh = (CarLite.meshes(sp.id)[0] as Mesh).generate_triangle_mesh()
	var y := INF
	for x in [0.05, 0.42]:
		var h := tm.intersect_ray(Vector3(x, 3.0, z), Vector3.DOWN)
		if not h.is_empty(): y = minf(y, h.position.y)
	if y < INF: p.y = y
	_roofs[sp.id] = p
	return p


static func fit(car: Node3D, sp: VehicleSpec, light := false) -> PoliceKit:
	var k := PoliceKit.new()
	car.add_child(k)
	k._build(sp, light)
	return k


static func _box(s: Vector3) -> BoxMesh:
	if not _boxes.has(s):
		var b := BoxMesh.new()
		b.size = s
		_boxes[s] = b
	return _boxes[s]


func _part(s: Vector3, p: Vector3, m: Material) -> void:
	var q := MeshInstance3D.new()
	q.mesh = _box(s)
	q.material_override = m
	q.position = p
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.visibility_range_end = 700.0
	add_child(q)


func _build(sp: VehicleSpec, light: bool) -> void:
	position = roof(sp)
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = Color(0.03, 0.03, 0.035)
		_dark.roughness = 0.5
	_part(Vector3(1.10, 0.035, 0.20), Vector3(0, 0.045, 0), _dark)
	for s in [-1.0, 1.0]: _part(Vector3(0.05, 0.06, 0.12), Vector3(0.40 * s, 0.015, 0), _dark)
	_part(Vector3(0.20, 0.08, 0.20), Vector3(0, 0.10, 0), _dark)
	for i in 2:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.01, 0.05, 0.42)
		m.roughness = 0.12
		m.emission_enabled = true
		m.emission = Color(0.05, 0.22, 1.0)
		m.emission_energy_multiplier = 0.0
		_mats.append(m)
		_part(Vector3(0.44, 0.09, 0.22), Vector3(0.325 * (i * 2 - 1), 0.105, 0), m)
	if light:
		_lamp = OmniLight3D.new()
		_lamp.light_color = Color(0.12, 0.30, 1.0)
		_lamp.omni_range = 17.0
		_lamp.omni_attenuation = 1.2
		_lamp.light_energy = 0.0
		_lamp.position = Vector3(0, 0.6, 0)
		_lamp.distance_fade_enabled = true
		_lamp.distance_fade_begin = 90.0
		add_child(_lamp)
	set_process(false)


func set_on(v: bool) -> void:
	if v == on: return
	on = v
	set_process(v)
	if v: _t = randf()
	else:
		for m in _mats: m.emission_energy_multiplier = 0.0
		if _lamp: _lamp.light_energy = 0.0


## Dos destellos a cada lado, por turnos
func _process(dt: float) -> void:
	_t = fposmod(_t + dt, 0.72)
	var lit := 0.0
	for i in 2:
		var u := fposmod(_t - 0.36 * i, 0.72)
		var q := 1.0 if u < 0.08 or (u > 0.14 and u < 0.22) else 0.0
		_mats[i].emission_energy_multiplier = 7.0 * q
		lit += q
	if _lamp: _lamp.light_energy = 3.2 * lit
