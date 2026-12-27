class_name ShopProps
extends RefCounted
## Materiales de las piezas de motor, de los bajos y del mobiliario del taller y del desguace, por nombre.
## nombre: color, metal, rugosidad, luz propia
const M := {
	"EngAlu": [Color(0.60, 0.61, 0.62), 0.85, 0.42], "EngIron": [Color(0.17, 0.17, 0.175), 0.55, 0.62], "EngSteel": [Color(0.66, 0.67, 0.69), 1.0, 0.26], "EngBlack": [Color(0.035, 0.035, 0.038), 0.0, 0.55],
	"EngRubber": [Color(0.018, 0.018, 0.018), 0.0, 0.85], "EngPaint": [Color(0.46, 0.022, 0.016), 0.1, 0.36], "EngCopper": [Color(0.72, 0.32, 0.14), 1.0, 0.32], "EngGasket": [Color(0.09, 0.085, 0.08), 0.2, 0.8],
	"EngHot": [Color(0.30, 0.22, 0.17), 0.8, 0.55], "EngBrass": [Color(0.70, 0.52, 0.20), 1.0, 0.30], "EngWhite": [Color(0.85, 0.85, 0.83), 0.0, 0.45], "EngOrange": [Color(0.85, 0.25, 0.02), 0.0, 0.5], "EngCell": [Color(0.10, 0.16, 0.30), 0.3, 0.45],
	"SYellow": [Color(0.75, 0.46, 0.02), 0.0, 0.48], "SRed": [Color(0.50, 0.02, 0.015), 0.0, 0.40], "SBlue": [Color(0.03, 0.12, 0.34), 0.0, 0.45], "SDark": [Color(0.045, 0.047, 0.052), 0.1, 0.60], "SWood": [Color(0.32, 0.18, 0.085), 0.0, 0.70],
	"SPlastic": [Color(0.06, 0.06, 0.065), 0.0, 0.50], "SCard": [Color(0.44, 0.30, 0.17), 0.0, 0.90], "SChrome": [Color(0.75, 0.76, 0.78), 1.0, 0.16], "SGreen": [Color(0.03, 0.20, 0.08), 0.0, 0.5], "SWhite": [Color(0.72, 0.72, 0.70), 0.0, 0.5],
	"SOrange": [Color(0.80, 0.24, 0.02), 0.0, 0.5], "SGlass": [Color(0.03, 0.04, 0.05), 0.3, 0.08], "SGlassLit": [Color(0.9, 0.8, 0.55), 0.0, 0.3, 1.6], "SLight": [Color(1.0, 0.96, 0.88), 0.0, 0.4, 5.0], "SRedLight": [Color(1.0, 0.04, 0.02), 0.0, 0.4, 2.0],
	"SBeacon": [Color(1.0, 0.45, 0.02), 0.0, 0.3, 3.0], "SSteel": [Color(0.42, 0.43, 0.45), 0.9, 0.38], "SGray": [Color(0.24, 0.25, 0.26), 0.2, 0.6], "SFloor": [Color(0.30, 0.30, 0.295), 0.0, 0.42], "SWall": [Color(0.56, 0.56, 0.54), 0.0, 0.88],
	"SCeil": [Color(0.30, 0.31, 0.32), 0.0, 0.9], "SSky": [Color(0.62, 0.76, 0.95), 0.0, 1.0, 1.1], "SShutter": [Color(0.40, 0.42, 0.44), 0.6, 0.5], "SFacade": [Color(0.42, 0.36, 0.30), 0.0, 0.9], "SSheet": [Color(0.36, 0.40, 0.42), 0.5, 0.6],
	"SRust": [Color(0.20, 0.075, 0.03), 0.1, 0.9], "SContainer": [Color(0.05, 0.15, 0.20), 0.1, 0.65],
	# quedadas: las que cambian con cada una se duplican antes de teñirlas
	"MLed": [Color(0.55, 0.15, 1.0), 0.0, 0.4, 4.0], "MCloth": [Color(0.02, 0.02, 0.025), 0.0, 0.92], "MCloth2": [Color(0.55, 0.05, 0.04), 0.0, 0.85], "MScreen": [Color(0.25, 0.55, 0.9), 0.0, 0.2, 1.2],
	"MFlood": [Color(1.0, 0.95, 0.86), 0.0, 0.3, 0.2], "MTent": [Color(0.80, 0.79, 0.76), 0.0, 0.8], "MTentIn": [Color(0.42, 0.41, 0.40), 0.0, 0.9], "MTent2": [Color(0.60, 0.05, 0.04), 0.0, 0.8],
	"MInflate": [Color(0.03, 0.03, 0.035), 0.0, 0.42], "MInflate2": [Color(0.45, 0.12, 0.85), 0.0, 0.42], "MGold": [Color(0.95, 0.68, 0.22), 1.0, 0.18], "MSilver": [Color(0.86, 0.87, 0.89), 1.0, 0.16], "MBronze": [Color(0.72, 0.42, 0.22), 1.0, 0.24],
}
const RUSTY := {"SSheet": 0.45, "SRust": 0.7, "SContainer": 0.35, "SFloor": 0.0}
static var _c := {}
static var _hi := {}
static var _lib := {}


## wear: 0 nueva … 4 destrozada
static func mat(n: String, wear := 0) -> ShaderMaterial:
	var k := "%s%d" % [n, wear]
	if _c.has(k): return _c[k]
	var a: Array = M.get(n, M.SGray)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/mech.gdshader")
	m.set_shader_parameter("noise", load("res://assets/tex/noise.png"))
	m.set_shader_parameter("albedo", a[0])
	m.set_shader_parameter("metal", a[1])
	m.set_shader_parameter("rough", a[2] + 0.04 * wear)
	var soft := n in ["EngRubber", "EngGasket", "EngWhite", "EngOrange", "EngCell", "EngBlack"]
	m.set_shader_parameter("rusty", float(RUSTY.get(n, 0.0)) if n.begins_with("S") else [0.0, 0.0, 0.18, 0.50, 0.85][wear] * (0.15 if soft else (0.45 if n in ["EngAlu", "EngCopper", "EngBrass"] else 1.0)))
	m.set_shader_parameter("oily", 0.12 if n == "SFloor" else ([0.0, 0.15, 0.35, 0.55, 0.75][wear] if n.begins_with("E") else 0.0))
	m.set_shader_parameter("scl", 0.35 if n in ["SFloor", "SWall", "SCeil", "SFacade", "SSheet", "SContainer"] else 5.0)
	if a.size() > 3:
		m.set_shader_parameter("glow", a[0])
		m.set_shader_parameter("glow_e", a[3])
	_c[k] = m
	return m


static func wear_of(c: float) -> int:
	return 0 if c >= 0.95 else (1 if c >= 0.72 else (2 if c >= 0.5 else (3 if c >= 0.25 else 4)))


static func dress(n: Node, wear := 0) -> void:
	var l := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D: l.append(n)
	for q: MeshInstance3D in l:
		for i in q.mesh.get_surface_count():
			var s := q.mesh.surface_get_material(i)
			q.set_surface_override_material(i, mat(s.resource_name if s else "", wear))


## Velo de color encima de una pieza: elegida, pendiente o fantasma
static func veil(c: Color, solid := false) -> StandardMaterial3D:
	var k := c.to_html() + str(solid)
	if _hi.has(k): return _hi[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_BACK
	if not solid: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_hi[k] = m
	return m


## Pieza suelta de un archivo del taller, con sus materiales puestos
static func piece(file: String, node: String, wear := 0) -> MeshInstance3D:
	if not _lib.has(file):
		var d := {}
		var sc: Node = (load("res://assets/shop/%s.glb" % file) as PackedScene).instantiate()
		for q: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false): d[String(q.name)] = [q.mesh, q.transform]
		sc.free()
		_lib[file] = d
	var r := MeshInstance3D.new()
	r.name = node
	if not _lib[file].has(node): return r
	r.mesh = _lib[file][node][0]
	r.transform = _lib[file][node][1]
	dress(r, wear)
	return r


static func names(file: String) -> Array:
	piece(file, "")
	return _lib[file].keys()


## El navegador descarga los modelos del taller la primera vez; al salir se suelta la memoria
static func forget() -> void:
	_lib = {}


static func bolt_mesh() -> Mesh:
	if _hi.has("bolt"): return _hi.bolt
	var c := CylinderMesh.new()
	c.top_radius = 0.0085
	c.bottom_radius = 0.0095
	c.height = 0.011
	c.radial_segments = 6
	c.rings = 1
	_hi.bolt = c
	return c
