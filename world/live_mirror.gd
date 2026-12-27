class_name LiveMirror
extends ReflectionProbe
## Edición Ultra: la pintura refleja gradas, árboles y edificios de verdad, no solo el cielo.
## Es una sonda que viaja con el coche y se vuelve a dibujar, cara a cara, cada pocos metros.
const OWN := 4            ## capa del coche propio: se refleja el entorno, no él mismo
const OTHERS := 8

var _t := 0.0


func _init() -> void:
	update_mode = UPDATE_ONCE
	size = Vector3(90, 24, 90)
	blend_distance = 10.0
	max_distance = 260.0
	ambient_mode = AMBIENT_DISABLED
	cull_mask = 0xFFFFF & ~(OWN | 2)
	reflection_mask = OWN | OTHERS
	mesh_lod_threshold = 6.0


## Pasa las mallas de un coche a su capa (o las devuelve a la general)
static func tag(car: Node, own: bool, on: bool) -> void:
	for m: GeometryInstance3D in car.find_children("*", "GeometryInstance3D", true, false):
		var l := m.layers & ~(OWN | OTHERS)
		if on: l = ((l & ~1) | OWN) if own else (l | OTHERS)
		elif own: l |= 1
		m.layers = l


func follow(p: Vector3, dt: float) -> void:
	_t += dt
	p.y += 1.0
	var d := p.distance_to(global_position)
	if (_t > 0.3 and d > 2.5) or _t > 4.0 or d > 30.0:
		_t = 0.0
		global_position = p + Vector3(0, 0.01 if d < 0.005 else 0.0, 0)      # al moverla se vuelve a dibujar
