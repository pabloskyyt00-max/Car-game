@tool
extends EditorScenePostImport
## Al importar un coche: endereza las pocas tangentes que salen torcidas y comprime esas superficies.
## Basta un vértice con la normal y la tangente sin formar ángulo recto para que Godot guarde la superficie entera sin comprimir.

func _post_import(scene: Node) -> Object:
	var seen := {}
	for m in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := (m as MeshInstance3D).mesh as ArrayMesh
		if mesh == null: continue
		if not seen.has(mesh): seen[mesh] = _pack(mesh)
		if seen[mesh] != mesh:
			var over: Array[Material] = []
			for i in m.get_surface_override_material_count(): over.append(m.get_surface_override_material(i))
			m.mesh = seen[mesh]
			for i in over.size(): m.set_surface_override_material(i, over[i])
	return scene


func _pack(mesh: ArrayMesh) -> ArrayMesh:
	var todo := false
	for i in mesh.get_surface_count(): todo = todo or _loose(mesh, i)
	if not todo or mesh.get_blend_shape_count() > 0: return mesh
	var out := ArrayMesh.new()
	out.resource_name = mesh.resource_name
	for i in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(i)
		if _loose(mesh, i): _square(a)
		var lods := {}
		var wide: bool = a[Mesh.ARRAY_VERTEX].size() > 65536
		for l in RenderingServer.mesh_get_surface(mesh.get_rid(), i).get("lods", []):
			var raw: PackedByteArray = l.index_data
			var ix := PackedInt32Array()
			if wide: ix = raw.to_int32_array()
			else:
				ix.resize(raw.size() / 2)
				for k in ix.size(): ix[k] = raw.decode_u16(k * 2)
			lods[float(l.edge_length)] = ix
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(i), a, [], lods, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.surface_set_name(i, mesh.surface_get_name(i))
		out.surface_set_material(i, mesh.surface_get_material(i))
	out.lightmap_size_hint = mesh.lightmap_size_hint
	return out


func _loose(mesh: ArrayMesh, i: int) -> bool:
	var f := mesh.surface_get_format(i)
	return f & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES == 0 and f & Mesh.ARRAY_FORMAT_TANGENT != 0 and f & (Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_CUSTOM0) == 0


func _square(a: Array) -> void:
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	for i in n.size():
		var nn := n[i].normalized()
		var v := Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2])
		var d := v - nn * nn.dot(v)
		if d.length() < 0.05: d = nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT)
		d = d.normalized()
		t[i * 4] = d.x
		t[i * 4 + 1] = d.y
		t[i * 4 + 2] = d.z
	a[Mesh.ARRAY_TANGENT] = t
