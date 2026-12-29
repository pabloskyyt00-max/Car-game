class_name BikeLite
extends CarLite
## Moto de lejos: cuerpo, dos ruedas distintas y el piloto ya sentado.
var rider: MeshInstance3D
var rider_mat: ShaderMaterial
var _at := [Vector3.ZERO, Vector3.ZERO]
static var _bikes := {}


static func parts(id: String) -> Array:
	if not _bikes.has(id):
		var sc: Node = (load("res://assets/car/lite/%s.glb" % id) as PackedScene).instantiate()
		_bikes[id] = ["Body", "Wheel", "WheelR", "Rider"].map(func(n: String) -> Mesh: return (sc.find_child(n, true, false) as MeshInstance3D).mesh)
		sc.free()
	return _bikes[id]


func setup(sp: VehicleSpec, look: Dictionary, _anchors: Array) -> void:
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/car_lite.gdshader")
	rider_mat = RiderVisual.cloth()
	var e: Array = sp.vis.eye_head
	rider_mat.set_shader_parameter("head", Vector4(e[0], e[1], e[2], 0.21))
	set_look(sp, look)
	_at = [Vector3(0, sp.radius_f, sp.front_z), Vector3(0, sp.wheel_radius, sp.rear_z)]
	body_mesh = _mesh(mat, Vector3.ZERO)
	for p: Vector3 in _at: wheels.append(_mesh(mat, p))
	rider = _mesh(rider_mat, Vector3.ZERO)
	if Packs.has(Packs.light(sp.id)): _dress(sp.id)
	else:      # en el navegador aún no ha llegado: aparece en cuanto se descargue
		_wait = sp.id
		Packs.arrived.connect(_fill)
		Packs.ask(Packs.light(sp.id))


func _mesh(m: Material, p: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.material_override = m
	mi.position = p
	add_child(mi)
	return mi


func _dress(id: String) -> void:
	var ms := parts(id)
	for i in 4: ([body_mesh, wheels[0], wheels[1], rider][i] as MeshInstance3D).mesh = ms[i]


func _fill(key: String) -> void:
	if key != Packs.light(_wait): return
	Packs.arrived.disconnect(_fill)
	_dress(_wait)


func set_range(begin: float, end := 0.0) -> void:
	super(begin, end)
	rider.visibility_range_begin = begin
	rider.visibility_range_end = end


## Llegan las cuatro medias ruedas de la física: cuentan la 0 y la 2. y: altura del buje sobre la de reposo.
func pose_wheel(i: int, y: float, steer: float, angle: float) -> void:
	if i % 2 == 1: return
	var w := wheels[i / 2]
	w.position.y = _at[i / 2].y + y
	w.basis = Basis(Vector3.UP, steer) * Basis(Vector3.RIGHT, angle)
