class_name ReplayStore
extends RefCounted
## Repeticiones guardadas en el dispositivo: un archivo por cada una, con su ficha delante para poder hacer la lista sin abrirlas enteras.
const DIR := "user://repeticiones/"
const MAGIC := 0x31505256      ## VRP1
const MAX := 12


static func list() -> Array:
	var out := []
	for f in DirAccess.get_files_at(DIR) if DirAccess.dir_exists_absolute(DIR) else PackedStringArray():
		if not f.ends_with(".vrp"): continue
		var h := head(f)
		if not h.is_empty(): out.append([f, h])
	out.sort_custom(func(x: Array, y: Array) -> bool: return int(x[1].when) > int(y[1].when))
	return out


static func count() -> int:
	var n := 0
	if DirAccess.dir_exists_absolute(DIR): for f in DirAccess.get_files_at(DIR): n += int(f.ends_with(".vrp"))
	return n


static func head(f: String) -> Dictionary:
	var a := FileAccess.open(DIR + f, FileAccess.READ)
	if a == null or a.get_length() < 16 or a.get_32() != MAGIC: return {}
	var n := a.get_32()
	if n > 65536 or n > a.get_length(): return {}
	var h: Variant = bytes_to_var(a.get_buffer(n))
	return h if h is Dictionary and h.has("when") and h.has("raw") else {}


## Guarda la cinta. Devuelve el nombre del archivo, o "" si no hay sitio.
static func save(t: Tape, h: Dictionary) -> String:
	if count() >= MAX: return ""
	DirAccess.make_dir_recursive_absolute(DIR)
	var now := int(Time.get_unix_time_from_system())
	var raw := t.raw()
	h = h.duplicate()
	h.when = now
	h.raw = raw.size()
	h.secs = t.length()
	var hb := var_to_bytes(h)
	var f := "r_%d_%03d.vrp" % [now, randi() % 1000]
	var a := FileAccess.open(DIR + f, FileAccess.WRITE)
	if a == null: return ""
	a.store_32(MAGIC)
	a.store_32(hb.size())
	a.store_buffer(hb)
	a.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))
	var bad := a.get_error() != OK
	a.close()
	if bad:
		DirAccess.remove_absolute(DIR + f)
		return ""
	return f


static func read(f: String) -> Tape:
	var h := head(f)
	if h.is_empty(): return null
	var a := FileAccess.open(DIR + f, FileAccess.READ)
	a.get_32()
	a.seek(8 + a.get_32())
	return Tape.from_bytes(a.get_buffer(a.get_length() - a.get_position()), int(h.raw))


static func erase(f: String) -> void:
	DirAccess.remove_absolute(DIR + f)
