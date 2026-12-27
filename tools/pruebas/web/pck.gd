extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	ProjectSettings.load_resource_pack(a[0])
	var out := {}
	walk("res://", out)
	var big: Array = []
	for k in out: big.append([out[k], k])
	big.sort_custom(func(x, y): return x[0] > y[0])
	var ext := {}
	for b in big:
		var e: String = b[1].get_file().get_slice(".", b[1].get_file().get_slice_count(".") - 1)
		if b[1].ends_with(".ctex"): e = "ctex:" + b[1].get_file().get_slice(".", b[1].get_file().get_slice_count(".") - 2).left(6)
		if not ext.has(e): ext[e] = [0, 0]
		ext[e][0] += 1; ext[e][1] += b[0]
	print(ext)
	for b in big.slice(0, 45): print(b[0], " ", b[1])
	quit()
func walk(d: String, out: Dictionary) -> void:
	for f in DirAccess.get_files_at(d):
		out[d.path_join(f)] = FileAccess.get_file_as_bytes(d.path_join(f)).size()
	for s in DirAccess.get_directories_at(d): walk(d.path_join(s), out)
