class_name PoliceSpikes
extends Node3D
## Cadena de pinchos de un control: pincha las ruedas que la pisen
signal bitten(n: int)
static var _mesh: ArrayMesh
var _w := 3.0
var _car: VehicleBody
var _done := false


func setup(w: float, car: VehicleBody) -> void:
	_w = w
	_car = car
	var base := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(w, 0.012, 0.42)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.55, 0.02)
	m.roughness = 0.7
	b.material = m
	base.mesh = b
	add_child(base)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cone := CylinderMesh.new()
	cone.top_radius = 0.001
	cone.bottom_radius = 0.011
	cone.height = 0.055
	cone.radial_segments = 4
	cone.rings = 0
	cone.cap_bottom = false
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.7, 0.71, 0.74)
	sm.metallic = 0.9
	sm.roughness = 0.3
	cone.material = sm
	mm.mesh = cone
	var nx := int(w / 0.11)
	mm.instance_count = nx * 4
	for i in nx: for j in 4: mm.set_instance_transform(i * 4 + j, Transform3D(Basis(), Vector3(-w * 0.5 + 0.055 + i * 0.11 + (0.05 if j % 2 else 0.0), 0.03, -0.15 + 0.1 * j)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.visibility_range_end = 90.0
	add_child(mi)


func _physics_process(_dt: float) -> void:
	if _done or _car == null or _car.global_position.distance_squared_to(global_position) > 64.0: return
	var inv := global_transform.affine_inverse()
	var n := 0
	for w in _car.wheels:
		var p := inv * (_car.global_transform * Vector3(w.anchor.x, 0.0, w.anchor.z))
		if absf(p.x) < _w * 0.5 + 0.1 and absf(p.z) < 0.35 and absf(p.y) < 0.6 and not w.flat:
			w.flat = true
			n += 1
	if n > 0:
		var s := AudioStreamPlayer3D.new()
		s.stream = load("res://assets/audio/backfire.wav")
		s.bus = "Efectos"
		s.unit_size = 9.0
		add_child(s)
		s.play()
		s.finished.connect(s.queue_free)
		bitten.emit(n)
