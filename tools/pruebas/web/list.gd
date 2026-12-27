extends SceneTree
func _init() -> void:
	ProjectSettings.load_resource_pack(OS.get_cmdline_user_args()[0])
	for d in ["res://assets/audio/copiloto", "res://assets/tex", "res://data", "res://rally", "res://data/rally", "res://shaders", "res://tests", "res://nube"]: print(d, " ", DirAccess.get_files_at(d).size(), " ", Array(DirAccess.get_files_at(d)).slice(0, 5))
	quit()
