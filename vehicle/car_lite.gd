class_name CarLite
extends Node3D
## Coche dibujado con dos mallas: carrocería y rueda. Es lo que se ve de los rivales lejanos, del tráfico y de todos los rivales en el modo ligero.
var mat: ShaderMaterial
var body_mesh: MeshInstance3D
var wheels: Array[MeshInstance3D] = []
var _wait := ""
static var _cache := {}


static func meshes(id: String) -> Array:
	if not _cache.has(id):
		var sc: Node = (load("res://assets/car/lite/%s.glb" % id) as PackedScene).instantiate()
		_cache[id] = [(sc.find_child("Body", true, false) as MeshInstance3D).mesh, (sc.find_child("Wheel", true, false) as MeshInstance3D).mesh]
		sc.free()
	return _cache[id]


## anchors: posición de cada rueda (delantera izquierda, delantera derecha, traseras)
func setup(sp: VehicleSpec, look: Dictionary, anchors: Array) -> void:
	var ms: Array = [null, null]
	if Packs.has(Packs.light(sp.id)): ms = meshes(sp.id)
	else:      # en el navegador aún no ha llegado: aparece en cuanto se descargue
		_wait = sp.id
		Packs.arrived.connect(_fill)
		Packs.ask(Packs.light(sp.id))
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/car_lite.gdshader")
	set_look(sp, look)
	body_mesh = MeshInstance3D.new()
	body_mesh.mesh = ms[0]
	body_mesh.material_override = mat
	add_child(body_mesh)
	for a: Vector3 in anchors:
		var w := MeshInstance3D.new()
		w.mesh = ms[1]
		w.material_override = mat
		w.position = a
		w.basis = Basis(Vector3.UP, PI if a.x < 0.0 else 0.0)
		add_child(w)
		wheels.append(w)


func _fill(key: String) -> void:
	if key != Packs.light(_wait): return
	Packs.arrived.disconnect(_fill)
	var ms := meshes(_wait)
	body_mesh.mesh = ms[0]
	for w in wheels: w.mesh = ms[1]


func set_look(sp: VehicleSpec, look: Dictionary) -> void:
	Look.apply(mat, look, sp)


func set_range(begin: float, end := 0.0) -> void:
	for m: MeshInstance3D in [body_mesh] + wheels:
		m.visibility_range_begin = begin
		m.visibility_range_end = end


## steer y angle en radianes
func pose_wheel(i: int, y: float, steer: float, angle: float) -> void:
	var w := wheels[i]
	w.position.y = y
	var side := PI if w.position.x < 0.0 else 0.0
	w.basis = Basis(Vector3.UP, steer) * Basis(Vector3.RIGHT, angle) * Basis(Vector3.UP, side)


func set_lights(head: float, brake: float) -> void:
	mat.set_shader_parameter("head", head)
	mat.set_shader_parameter("brake", brake)
