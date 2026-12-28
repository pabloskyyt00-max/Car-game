class_name Car
extends VehicleBody
## Coche completo: físicas + aspecto + sonido + colisionador.
var visual: CarVisual
var audio: CarAudio
var driver_name := ""
var is_player := false
var track_s := 0.0      ## posición sobre el eje del circuito
var track_lat := 0.0


## tune: {"compound": nombre, "setup": {reglajes}, "damage": {...}, "wear": [4]} del coche del garaje; vacío = de serie
static func create(vehicle_id: String, look: Variant, player: bool, dname := "", tune := {}) -> Car:
	return fill(Car.new(), vehicle_id, look, player, dname, tune)


## Coche aparcado: el mismo de siempre, pero quieto, sin motor en marcha y sin gastar cálculo
static func still(vehicle_id: String, look: Variant, dname := "", tune := {}) -> Car:
	var c := fill(Car.new(), vehicle_id, look, false, dname, tune, false)
	c.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	c.freeze = true
	c.set_physics_process(false)
	c.frozen_controls = true
	c.visual.showroom = true
	c.visual.set_process(false)
	c.visual.set_physics_process(false)
	return c


## Ruedas, contacto y luces de un coche aparcado, puestos al día una sola vez
func pose_still() -> void:
	if visual.far:
		for i in 4: visual.far.pose_wheel(i, wheels[i].anchor.y + wheels[i].compression, -wheels[i].steer, -wheels[i].angle)
	visual._physics_process(0.0)
	visual._process(0.0)


static func fill(c: Car, vehicle_id: String, look: Variant, player: bool, dname: String, tune: Dictionary, sound := true) -> Car:
	c.is_player = player
	c.driver_name = dname
	var sp := VehicleSpec.load_id(vehicle_id)
	sp.apply_tune(tune)
	c.setup(sp)
	c.apply_condition(tune)
	c.set_meta("tune", tune)
	c._build_collider()
	c.visual = CarVisual.new()
	c.add_child(c.visual)
	c.visual.setup(c, look, player)
	if not sound: return c
	c.audio = CarAudio.new()
	c.add_child(c.audio)
	c.audio.setup(c, player)
	var ef := EngineFx.new()
	c.add_child(ef)
	ef.setup(c)
	return c


static var _profiles := {}      ## el cálculo tarda unas décimas: se comparte entre coches iguales

## Velocidad de referencia en cada punto del circuito para este coche tal y como está configurado
func pace_profile(d: TrackData) -> PackedFloat64Array:
	var k := hash([d.id, spec.id, spec.compound, spec.cla_front, spec.cla_rear, spec.cda, spec.final_drive, spec.mass, spec.torque_curve[1][1], spec.cg_height])
	if not _profiles.has(k): _profiles[k] = d.speed_profile(spec)
	return _profiles[k]


## Estado con el que sale del garaje: daños sin reparar y neumáticos gastados
func apply_condition(tune: Dictionary) -> void:
	if tune.has("damage"):
		for k in damage: damage[k] = float(tune.damage.get(k, 0.0))
		var dw: Array = tune.damage.get("wheels", [0, 0, 0, 0])
		for i in 4: wheels[i].damage = float(dw[i])
	if tune.has("wear"):
		for i in 4: wheels[i].wear = float(tune.wear[i])
	nos = float(tune.get("nos", 1.0))


## Dos envolventes convexas (carrocería y habitáculo) con las medidas de cada modelo
func _build_collider() -> void:
	var d := spec.dimensions
	var hx := d.x * 0.485
	var f: float = spec.vis.z_front
	var r: float = spec.vis.z_rear
	var bl: float = spec.vis.belt
	var g := spec.wheel_y * 0.45
	var gf: float = spec.vis.glass_front
	var gr: float = spec.vis.glass_rear
	var roof := bl + 0.10 if spec.vis.open else d.y - 0.02
	for pts in [
		[Vector3(hx * 0.80, g + 0.03, f), Vector3(hx, g, f + 0.55), Vector3(hx, g, r - 0.25), Vector3(hx * 0.88, g + 0.07, r), Vector3(hx * 0.80, bl * 0.65, f + 0.05), Vector3(hx, bl * 0.90, spec.front_z), Vector3(hx, bl, spec.rear_z), Vector3(hx * 0.88, bl, r)],
		[Vector3(hx * 0.86, bl * 0.92, gf - 0.25), Vector3(hx * 0.62, roof, lerpf(gf, gr, 0.30)), Vector3(hx * 0.62, roof, lerpf(gf, gr, 0.62)), Vector3(hx * 0.78, bl, gr)],
	]:
		var all := PackedVector3Array()
		for p in pts:
			all.append(p)
			all.append(Vector3(-p.x, p.y, p.z))
		var s := ConvexPolygonShape3D.new()
		s.points = all
		var cs := CollisionShape3D.new()
		cs.shape = s
		add_child(cs)
