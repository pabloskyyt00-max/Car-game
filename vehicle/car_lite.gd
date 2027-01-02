class_name CarLite
extends Node3D
## Coche dibujado con dos mallas: carrocería y rueda. Es lo que se ve de los rivales lejanos, del tráfico y de todos los rivales en el modo ligero.
## Más lejos todavía se dibuja de una vez, con las ruedas puestas y seis veces menos triángulos.
var mat: ShaderMaterial
var body_mesh: MeshInstance3D
var wheels: Array[MeshInstance3D] = []
var whole: MeshInstance3D      ## el coche de una pieza, para cuando está lejos
var _wait := ""
var single := true      ## un coche tapado con una lona o a medio desmontar no puede cambiarse por el de una pieza
var _from := 0.0
var _to := 0.0
static var _cache := {}


static func meshes(id: String) -> Array:
	if not _cache.has(id):
		var sc: Node = (load("res://assets/car/lite/%s.glb" % id) as PackedScene).instantiate()
		_cache[id] = ["Body", "Wheel", "Far"].map(func(n: String) -> Mesh:
			var m := sc.find_child(n, true, false) as MeshInstance3D
			return m.mesh if m else null)
		sc.free()
	return _cache[id]


## A partir de cuántos metros basta con el coche de una pieza
static func whole_dist() -> float: return [30.0, 70.0, 160.0][clampi(int(Settings.data.quality), 0, 2)]


## anchors: posición de cada rueda (delantera izquierda, delantera derecha, traseras)
func setup(sp: VehicleSpec, look: Dictionary, anchors: Array) -> void:
	var ms: Array = [null, null, null]
	if Packs.has(Packs.light(sp.id)): ms = meshes(sp.id)
	else:      # en el navegador aún no ha llegado: aparece en cuanto se descargue
		_wait = sp.id
		Packs.arrived.connect(_fill)
		Packs.ask(Packs.light(sp.id))
	mat = ShaderMaterial.new()
	mat.shader = Lite.shader("car_lite")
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
	whole = MeshInstance3D.new()
	whole.mesh = ms[2]
	whole.material_override = mat
	add_child(whole)
	set_range(0.0)


func _fill(key: String) -> void:
	if key != Packs.light(_wait): return
	Packs.arrived.disconnect(_fill)
	var ms := meshes(_wait)
	body_mesh.mesh = ms[0]
	for w in wheels: w.mesh = ms[1]
	whole.mesh = ms[2]
	set_range(_from, _to)


func set_look(sp: VehicleSpec, look: Dictionary) -> void:
	Look.apply(mat, look, sp)


## Entre qué distancias se ve este coche. Dentro de ellas, cerca va por piezas y lejos de una vez.
func set_range(begin: float, end := 0.0) -> void:
	_from = begin
	_to = end
	var cut := maxf(begin + 1.0, whole_dist()) if whole and whole.mesh and single else 0.0
	if end > 0.0 and cut >= end: cut = 0.0
	for m: MeshInstance3D in [body_mesh] + wheels:
		m.visibility_range_begin = begin
		m.visibility_range_end = cut if cut > 0.0 else end
	if whole:
		whole.visible = cut > 0.0
		whole.visibility_range_begin = cut
		whole.visibility_range_end = end


## steer y angle en radianes
func pose_wheel(i: int, y: float, steer: float, angle: float) -> void:
	var w := wheels[i]
	w.position.y = y
	var side := PI if w.position.x < 0.0 else 0.0
	w.basis = Basis(Vector3.UP, steer) * Basis(Vector3.RIGHT, angle) * Basis(Vector3.UP, side)


func set_lights(head: float, brake: float) -> void:
	mat.set_shader_parameter("head", head)
	mat.set_shader_parameter("brake", brake)
