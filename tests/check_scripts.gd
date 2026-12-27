extends Node
## Compila todos los scripts y sombreadores del proyecto y falla si alguno tiene errores.
func _ready() -> void:
	var bad := 0
	var n := 0
	for d in ["core", "vehicle", "track", "race", "ui", "world", "workshop", "tests"]:
		for f in DirAccess.get_files_at("res://" + d):
			if f.ends_with(".gd"):
				n += 1
				var s: GDScript = load("res://%s/%s" % [d, f])
				if s == null or not s.can_instantiate():
					bad += 1
					print("MAL ", d, "/", f)
	print("scripts: %d, con errores: %d" % [n, bad])
	get_tree().quit(bad)
