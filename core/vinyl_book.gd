class_name VinylBook
extends RefCounted
## Diseños de vinilos del jugador. Van con la partida, así que también pasan por la nube.
const MAX := 24
const LAST := "Sin aplicar"


static func all() -> Array:
	var o: Array = SaveGame.data.vinyls
	return o


static func find(code: String) -> int:
	for i in all().size(): if all()[i].c == code: return i
	return -1


static func clean_name(t: String) -> String:
	var o := ""
	for ch in t.strip_edges(): if ch.unicode_at(0) >= 32 and ch.unicode_at(0) != 127: o += ch
	return o.left(24)


static func free_name() -> String:
	var n := 1
	while all().any(func(q: Dictionary) -> bool: return q.n == Loc.f("Diseño %d", n)): n += 1
	return Loc.f("Diseño %d", n)


## Guarda un diseño. Con el mismo nombre, sustituye al que había.
static func save(name: String, code: String) -> bool:
	if Vinyl.count(code) == 0: return false
	name = clean_name(name)
	if name == "": name = free_name()
	for q in all(): if q.n == name:
		q.c = code
		SaveGame.save_game()
		return true
	if all().size() >= MAX: return false
	all().append({"n": name, "c": code})
	SaveGame.save_game()
	return true


## Un diseño que se dejaba atrás sin ponerlo en el coche: se aparta para no perder el trabajo
static func keep(code: String) -> bool:
	if Vinyl.count(code) < 2 or find(code) >= 0: return false
	for i in VinylHouse.NAMES.size(): if VinylHouse.code(i) == code: return false
	return save(LAST, code)


static func erase(i: int) -> void:
	if i < 0 or i >= all().size(): return
	all().remove_at(i)
	SaveGame.save_game()
