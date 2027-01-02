extends SceneTree
const BASE_BANKS := ["i4_16v", "i4_diesel"]
## Saca a paquetes sueltos lo que la versión web descarga bajo demanda: -- <carpeta de salida>
## Escribe también data/packs.json (tamaño y huella de cada uno), que viaja en el paquete base.
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var idx := {}
	for f in Array(DirAccess.get_files_at("res://data/vehicles")).map(func(q: String) -> String: return "res://data/vehicles/" + q) + Array(DirAccess.get_files_at("res://data/bikes")).map(func(q: String) -> String: return "res://data/bikes/" + q):
		if f.ends_with(".json"):
			var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f))
			idx["coches/" + String(d.id)] = _pack(out, "coches/" + String(d.id), [d.scene])
			idx["ligeros/" + String(d.id)] = _pack(out, "ligeros/" + String(d.id), ["res://assets/car/lite/%s.glb" % d.id])
	for f in DirAccess.get_files_at("res://assets/audio"):      # un paquete por motor; los que usa también el tráfico van en el paquete base
		if not f.ends_with(".json") or f.get_basename() in BASE_BANKS: continue
		var bank := f.get_basename()
		var l := []
		for r in JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/" + f)).rpms:
			for ld in ["on", "off"]: l.append("res://assets/audio/%s_%d_%s.wav" % [bank, int(r), ld])
		idx["sonidos/" + bank] = _pack(out, "sonidos/" + bank, l)
	for f in DirAccess.get_files_at("res://data/tracks"):
		if f.ends_with(".json") and not f.ends_with(".def.json"):
			var t := f.get_basename()
			var l := []
			for e in ["glb", "col.bin", "inst.bin"]:
				if FileAccess.file_exists("res://assets/track/%s/%s.%s" % [t, t, e]): l.append("res://assets/track/%s/%s.%s" % [t, t, e])
			idx["pistas/" + t] = _pack(out, "pistas/" + t, l)
	for w in DirAccess.get_directories_at("res://assets/world"):
		var l := []
		for f in DirAccess.get_files_at("res://assets/world/" + w): if f.ends_with(".bin"): l.append("res://assets/world/%s/%s" % [w, f])
		idx["mundos/" + w] = _pack(out, "mundos/" + w, l)
	var shop := []
	for f in DirAccess.get_files_at("res://assets/shop"):
		if not f.ends_with(".glb") or f == "quedada.glb": continue
		if f.begins_with("motor_"): idx["motores/" + f.get_basename().substr(6)] = _pack(out, "motores/" + f.get_basename().substr(6), ["res://assets/shop/" + f])
		else: shop.append("res://assets/shop/" + f)
	for f in DirAccess.get_files_at("res://assets/audio"): if f.begins_with("t_") and f.ends_with(".wav"): shop.append("res://assets/audio/" + f)
	idx["taller"] = _pack(out, "taller", shop)
	var meet := ["res://assets/shop/quedada.glb"]
	for f in DirAccess.get_files_at("res://assets/shop"): if f.begins_with("musica_") and f.ends_with(".ogg"): meet.append("res://assets/shop/" + f)
	idx["quedada"] = _pack(out, "quedada", meet)
	var sale := []
	for f in DirAccess.get_files_at("res://assets/auction"): if not f.ends_with(".import"): sale.append("res://assets/auction/" + f)
	idx["subasta"] = _pack(out, "subasta", sale)
	var cops := []
	for f in DirAccess.get_files_at("res://assets/police"): if not f.ends_with(".import"): cops.append("res://assets/police/" + f)
	idx["policia"] = _pack(out, "policia", cops)
	for f in DirAccess.get_files_at("res://data/i18n"):      # cada idioma con su letra de apoyo; el inglés va en el paquete base
		var c := f.get_basename()
		if c in ["claves", "en"] or not f.ends_with(".bin"): continue
		var font := "res://assets/fonts/idiomas/%s.ttf" % c
		idx["idiomas/" + c] = _pack(out, "idiomas/" + c, ["res://data/i18n/" + f] + ([font] if FileAccess.file_exists(font) else []))
	FileAccess.open("res://data/packs.json", FileAccess.WRITE).store_string(JSON.stringify(idx))
	var sum := 0
	for k in idx: sum += int(idx[k][0])
	print("paquetes ", idx.size(), " · ", snappedf(sum / 1048576.0, 0.1), " MB en total")
	quit()


func _pack(out: String, key: String, files: Array) -> Array:
	var p := out.path_join(key + ".pck")
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var k := PCKPacker.new()
	k.pck_start(p)
	for f: String in files:
		if FileAccess.file_exists(f + ".import"):
			var c := ConfigFile.new()
			c.load(f + ".import")
			k.add_file(f + ".import", f + ".import")
			k.add_file(c.get_value("remap", "path"), c.get_value("remap", "path"))
		else: k.add_file(f, f)
	k.flush()
	return [FileAccess.get_file_as_bytes(p).size(), FileAccess.get_md5(p).left(8)]
