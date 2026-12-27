class_name Circuits
extends RefCounted
## Lista de circuitos para los menús (data/circuits.json, lo escribe tools/gen_circuits.py).
const HOME := "valdoria"
static var _l: Array = []


static func all() -> Array:
	if _l.is_empty(): _l = JSON.parse_string(FileAccess.get_file_as_string("res://data/circuits.json"))
	return _l


static func exists(id: String) -> bool:
	return all().any(func(q: Dictionary) -> bool: return q.id == id)


static func info(id: String) -> Dictionary:
	for q in all(): if q.id == id: return q
	return {}
