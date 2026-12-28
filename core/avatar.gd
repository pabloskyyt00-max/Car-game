class_name Avatar
extends RefCounted
## Cómo es tu personaje cuando bajas del coche. Se guarda con la partida.
const BODIES := ["Cazadora", "Melena y jersey", "Abrigo largo", "Gorra y mochila", "Coleta y chupa", "Barba, gafas y camisa"]
const TOPS := [Color(0.12, 0.17, 0.30), Color(0.62, 0.10, 0.09), Color(0.80, 0.78, 0.73), Color(0.10, 0.10, 0.11), Color(0.20, 0.34, 0.24), Color(0.74, 0.50, 0.12), Color(0.34, 0.50, 0.66), Color(0.46, 0.22, 0.36), Color(0.44, 0.38, 0.31), Color(0.84, 0.42, 0.24), Color(0.42, 0.44, 0.47), Color(0.16, 0.48, 0.48)]
const TOP_NAMES := ["Azul noche", "Rojo", "Crudo", "Negro", "Verde bosque", "Mostaza", "Azul cielo", "Ciruela", "Tierra", "Naranja", "Gris", "Turquesa"]
const PANTS := ["Vaquero oscuro", "Negro", "Beis", "Vaquero claro", "Gris y zapatillas", "Crudo y zapatillas"]
const HAIRS := ["Negro", "Castaño oscuro", "Castaño claro", "Rubio", "Canoso"]
const SKINS := [0.0, 0.18, 0.34, 0.5, 0.68, 0.84, 1.0]


static func mine() -> Dictionary:
	return checked(SaveGame.data.get("avatar"))


## Rellena lo que falte y descarta lo que no valga (también lo que llega de otra persona por la red)
static func checked(v: Variant) -> Dictionary:
	var d: Dictionary = v if v is Dictionary else {}
	var n := func(k: String, top: int, def: int) -> int:
		var x: Variant = d.get(k, def)
		return clampi(int(x), 0, top) if typeof(x) in [TYPE_INT, TYPE_FLOAT] else def
	return {"body": n.call("body", BODIES.size() - 1, 0), "top": n.call("top", TOPS.size() - 1, 0), "acc": n.call("acc", TOPS.size() - 1, 1), "pants": n.call("pants", PANTS.size() - 1, 0), "hair": n.call("hair", HAIRS.size() - 1, 1), "skin": n.call("skin", SKINS.size() - 1, 1), "tall": n.call("tall", 4, 2)}


static func random(rng: RandomNumberGenerator) -> Dictionary:
	return {"body": rng.randi() % BODIES.size(), "top": rng.randi() % TOPS.size(), "acc": rng.randi() % TOPS.size(), "pants": rng.randi() % PANTS.size(), "hair": rng.randi() % 4, "skin": rng.randi() % SKINS.size(), "tall": rng.randi() % 5}


static func height(a: Dictionary) -> float: return 0.94 + 0.03 * int(a.tall)


## Una persona suelta, con su propia malla: tú, tus amigos y quien habla contigo
static func figure(a: Dictionary) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.instance_count = 1
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-1.2, -0.6, -1.2), Vector3(2.4, 3.2, 2.4))
	dress(mi, a)
	return mi


static func dress(mi: MultiMeshInstance3D, a: Dictionary) -> void:
	var mm := mi.multimesh
	mm.mesh = People.close_mesh(int(a.body))
	var mat := People.close_mat(int(a.body))
	mat.set_shader_parameter("own", 1.0)
	mat.set_shader_parameter("accent", TOPS[int(a.acc)])
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Lite.on() else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var h := height(a)
	mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(h, h, h)), Vector3.ZERO))
	var c: Color = TOPS[int(a.top)]
	c.a = SKINS[int(a.skin)]
	mm.set_instance_color(0, c)
	mi.set_meta("look", float(a.pants) + 8.0 * float(a.hair))
	pose(mi, 0.0, 0.0, 0)


static func pose(mi: MultiMeshInstance3D, phase: float, gait: float, p: int, stand := 1.0) -> void:
	mi.multimesh.set_instance_custom_data(0, Color(phase, gait, float(mi.get_meta("look")), float(p)))
	(mi.material_override as ShaderMaterial).set_shader_parameter("stand", stand)
