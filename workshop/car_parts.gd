class_name CarParts
extends RefCounted
## Despiece de cada coche: qué piezas lleva, cuánto valen, qué hay que quitar antes y dónde se trabajan.
## Las del motor salen del modelo 3D desmontable (data/engines.json), así que cada tipo de motor tiene las suyas.
const NEW := 2
const USED := 1
const ORIG := 0
const RACE := 3
const QUAL := ["De origen", "De desguace", "Nueva", "De competición"]
const CORNERS := ["delantera izquierda", "delantera derecha", "trasera izquierda", "trasera derecha"]
const CORNERS_M := ["delantero izquierdo", "delantero derecho", "trasero izquierdo", "trasero derecho"]
const C4 := ["di", "dd", "ti", "td"]
## clave: nombre, parte del precio del coche, mínimo, arreglo posible ("" = solo se cambia), pieza de competición
const ENGINE := {
	"bloque": ["Bloque", 0.055, 380, "Rectificar cilindros", false], "ciguenal": ["Cigüeñal", 0.028, 210, "Rectificar", true], "cojinetes": ["Casquillos de bancada", 0.006, 55, "", true],
	"piston": ["Pistón y biela", 0.030, 260, "", true], "junta": ["Junta de culata", 0.003, 38, "", false], "culata": ["Culata", 0.045, 320, "Planificar y soldar", true],
	"valvulas": ["Válvulas y muelles", 0.012, 120, "Esmerilar", true], "arboles": ["Árboles de levas", 0.016, 140, "Pulir levas", true], "tapa": ["Tapa de balancines", 0.004, 35, "Limpiar y pintar", false],
	"bujias": ["Bujías y bobinas", 0.003, 32, "", false], "escape": ["Colector de escape", 0.012, 90, "Soldar grietas", true], "turbo": ["Turbo", 0.030, 340, "Reconstruir", true],
	"admision": ["Colector de admisión", 0.012, 90, "Limpiar", true], "inyeccion": ["Inyectores", 0.012, 110, "Limpiar por ultrasonidos", false], "carburador": ["Carburadores", 0.014, 130, "Desmontar y ajustar", true],
	"distribucion": ["Cadena de distribución", 0.008, 75, "", false], "tapa_dist": ["Tapa de distribución", 0.004, 30, "Limpiar", false], "polea": ["Polea del cigüeñal", 0.003, 28, "Limpiar", false],
	"alternador": ["Alternador", 0.007, 85, "Cambiar escobillas", false], "bomba_agua": ["Bomba de agua", 0.004, 48, "", false], "correa": ["Correa de accesorios", 0.0012, 16, "", false],
	"arranque": ["Motor de arranque", 0.006, 78, "Cambiar escobillas", false], "filtro_aceite": ["Filtro de aceite", 0.0006, 9, "", false], "carter": ["Cárter de aceite", 0.006, 60, "Enderezar y limpiar", false],
	"bomba_aceite": ["Bomba de aceite", 0.006, 65, "", false], "volante": ["Volante motor", 0.006, 70, "Rectificar", true], "embrague": ["Embrague", 0.010, 95, "", true], "caja": ["Caja de cambios", 0.055, 420, "Cambiar sincronizadores", false],
	"carcasa": ["Carcasa de rotor", 0.040, 300, "Cromar de nuevo", false], "lateral": ["Tapa lateral", 0.030, 220, "Planificar", false], "rotor": ["Rotor", 0.040, 320, "", true], "sellos": ["Sellos de los rotores", 0.010, 120, "", true],
	"excentrica": ["Eje excéntrico", 0.022, 190, "Rectificar", false], "estator": ["Estator", 0.040, 420, "Rebobinar", true], "rodamientos": ["Rodamientos", 0.004, 50, "", false],
	"tapa_motor": ["Tapa del motor", 0.004, 40, "Limpiar", false], "inversor": ["Inversor", 0.040, 460, "Cambiar transistores", true], "cargador": ["Cargador de a bordo", 0.020, 240, "Reparar placa", false],
	"bandeja": ["Bandeja de la batería", 0.010, 120, "Enderezar", false], "modulo": ["Módulo de batería", 0.200, 1600, "", false], "tapa_bat": ["Tapa de la batería", 0.008, 90, "Limpiar y sellar", false],
	"refrigeracion": ["Placa de refrigeración", 0.008, 90, "Limpiar", false],
}
## clave: nombre, grupo, parte del precio, mínimo, arreglo, puesto de trabajo, tornillos
const REST := {
	"radiador": ["Radiador y ventiladores", "Vano motor", 0.007, 90, "Soldar fugas", "vano", 4], "bateria": ["Batería", "Vano motor", 0.002, 55, "", "vano", 2], "filtro_aire": ["Filtro de aire", "Vano motor", 0.001, 14, "", "vano", 3],
	"centralita": ["Centralita", "Vano motor", 0.012, 140, "Reparar placa", "vano", 2], "mazo": ["Mazo de cables", "Vano motor", 0.014, 160, "Empalmar y encintar", "vano", 4],
	"direccion": ["Cremallera de dirección", "Bajos", 0.010, 130, "Cambiar retenes", "elevador", 2], "linea": ["Línea de escape", "Bajos", 0.010, 110, "Soldar", "elevador", 3], "catalizador": ["Catalizador", "Bajos", 0.012, 190, "", "elevador", 2],
	"transmision": ["Árbol de transmisión", "Bajos", 0.010, 120, "Cambiar crucetas", "elevador", 2], "diferencial": ["Diferencial y palieres", "Bajos", 0.020, 240, "Ajustar y cambiar guardapolvos", "elevador", 8],
	"deposito": ["Depósito de combustible", "Bajos", 0.008, 95, "Limpiar y sellar", "elevador", 4], "bomba_comb": ["Bomba de combustible", "Bajos", 0.004, 60, "", "elevador", 2], "servofreno": ["Servofreno y latiguillos", "Vano motor", 0.005, 70, "", "vano", 4],
	"asiento_i": ["Asiento del conductor", "Interior", 0.012, 90, "Tapizar", "interior", 4], "asiento_d": ["Asiento del acompañante", "Interior", 0.012, 90, "Tapizar", "interior", 4], "asiento_t": ["Asientos traseros", "Interior", 0.010, 80, "Tapizar", "interior", 4],
	"aro": ["Volante", "Interior", 0.005, 45, "Forrar de cuero", "interior", 1], "cuadro": ["Salpicadero y relojes", "Interior", 0.018, 170, "Reparar relojes", "interior", 6], "moqueta": ["Moqueta", "Interior", 0.005, 40, "Lavar a fondo", "interior", 4],
	"guarnecido": ["Paneles de puerta y techo", "Interior", 0.006, 55, "Tapizar", "interior", 8], "cinturones": ["Cinturones", "Interior", 0.005, 60, "", "interior", 4],
	"parabrisas": ["Parabrisas", "Cristales y luces", 0.007, 95, "", "chapa", 1], "luneta": ["Luneta trasera", "Cristales y luces", 0.005, 70, "", "chapa", 1], "ventana_i": ["Ventanillas izquierdas", "Cristales y luces", 0.003, 42, "", "chapa", 2], "ventana_d": ["Ventanillas derechas", "Cristales y luces", 0.003, 42, "", "chapa", 2],
	"faro_i": ["Faro izquierdo", "Cristales y luces", 0.010, 70, "Pulir", "chapa", 3], "faro_d": ["Faro derecho", "Cristales y luces", 0.010, 70, "Pulir", "chapa", 3], "piloto_i": ["Piloto izquierdo", "Cristales y luces", 0.004, 34, "", "chapa", 2], "piloto_d": ["Piloto derecho", "Cristales y luces", 0.004, 34, "", "chapa", 2],
}
const CORNER := {"llanta": ["Llanta", 0.007, 65, "Enderezar y pintar", 5], "neum": ["Neumático", 0.004, 48, "", 1], "pinza": ["Pinza de freno", 0.004, 55, "Cambiar retenes", 2], "pastilla": ["Pastillas", 0.0012, 14, "", 1],
	"disco": ["Disco de freno", 0.003, 36, "Rectificar", 1], "amort": ["Amortiguador y muelle", 0.005, 58, "", 3], "brazo": ["Brazo de suspensión", 0.003, 40, "Cambiar silentblocks", 2], "buje": ["Buje y rodamiento", 0.003, 42, "", 1]}
const PANEL_W := [0.0, 0.010, 0.010, 0.014, 0.012, 0.007, 0.007, 0.014, 0.014, 0.012, 0.012, 0.010, 0.010, 0.010, 0.006]
const PANEL_MIN := [0, 85, 85, 120, 110, 70, 70, 130, 130, 115, 115, 90, 90, 90, 60]
## Piezas del motor que se pueden cambiar sin sacarlo del coche
const IN_CAR := ["bujias", "alternador", "correa", "filtro_aceite", "admision", "inyeccion", "carburador", "tapa", "arranque", "bomba_agua", "polea", "escape", "turbo", "inversor", "cargador"]
## Sirven en cualquier coche con motor de combustión
const COMMON := ["bateria", "filtro_aceite", "bujias", "alternador", "arranque", "correa", "servofreno", "cinturones"]
static var _eng := {}
static var _defs := {}


static func engines() -> Dictionary:
	if _eng.is_empty(): _eng = JSON.parse_string(FileAccess.get_file_as_string("res://data/engines.json"))
	return _eng


## Tipo de motor desmontable que corresponde a la ficha
static func kind(sp: VehicleSpec) -> String:
	var e := String(sp.tech.get("engine", ""))
	if sp.is_electric(): return "ev"
	if e.begins_with("Birrotor"): return "rot"
	if "bóxer" in e: return "h6" if e.begins_with("6") else "h4"
	for k in [["V12", "v12"], ["W12", "v12"], ["V10", "v10"], ["V8", "v8"], ["V6", "v6"], ["V4", "v4"], ["H6", "h6"], ["H4", "h4"], ["8 cil", "i6"], ["6 cil", "i6"], ["5 cil", "i5"], ["4 cil", "i4"], ["3 cil", "i3"], ["2 cil", "i2"]]: if e.begins_with(k[0]): return k[1]
	return "i4"


static func turbos(sp: VehicleSpec) -> int:
	var a := String(sp.tech.get("aspiration", ""))
	return 2 if a.begins_with("Biturbo") else (1 if "Turbo" in a else 0)


## Raíz y número: "piston_3" -> ["piston", 3]
static func split(key: String) -> Array:
	var i := key.rfind("_")
	if i > 0 and key.substr(i + 1).is_valid_int(): return [key.left(i), int(key.substr(i + 1))]
	return [key, 0]


static func in_car(key: String) -> bool:
	return split(key)[0] in IN_CAR


## Piezas del motor que lleva de verdad este coche: con turbo o sin él, de carburador o de inyección
static func motor(sp: VehicleSpec) -> Array:
	return pieces(kind(sp), turbos(sp), String(sp.tech.get("aspiration", "")).begins_with("Carburador"))


static func pieces(k: String, tb: int, carb: bool) -> Array:
	return (engines().get(k, {}) as Dictionary).keys().filter(func(q: String) -> bool: return not _skip(q, tb, carb))


static func _skip(q: String, tb: int, carb: bool) -> bool:
	var s := split(q)
	if s[0] == "turbo": return s[1] > tb and not (tb == 1 and s[1] == 1)
	if carb and q in ["admision", "inyeccion"]: return true
	return not carb and q == "carburador"


## Despiece completo: clave -> {n nombre, g grupo, w parte del precio, f mínimo, fix, st puesto, need claves que hay que quitar antes, bolts, race, eng}
static func of(id: String) -> Dictionary:
	if _defs.has(id): return _defs[id]
	var sp := VehicleSpec.load_id(id)
	var d := {}
	var k := kind(sp)
	var e: Dictionary = engines().get(k, {})
	var tb := turbos(sp)
	var carb := String(sp.tech.get("aspiration", "")).begins_with("Carburador")
	var diesel := "diésel" in String(sp.tech.get("engine", "")) or "diésel" in String(sp.tech.get("aspiration", ""))
	var n := {}
	for q in e: n[split(q)[0]] = int(n.get(split(q)[0], 0)) + 1
	var skip := func(q: String) -> bool: return _skip(q, tb, carb)
	for q: String in e:
		if skip.call(q): continue
		var s := split(q)
		var t: Array = ENGINE.get(s[0], [Loc.t("Pieza ") + q, 0.003, 30, "", false])
		var nm: String = t[0]
		var many := int(n[s[0]])
		if s[1] > 0 and many > 1:
			if many != 2 or not s[0] in ["culata", "junta", "tapa", "valvulas", "arboles", "escape", "turbo"]: nm = Loc.f("%s %d", [nm, s[1]])
			else: nm = Loc.f("%s %s", [nm, [["izquierda", "derecha"], ["izquierdo", "derecho"]][int(s[0] in ["turbo", "escape"])][0 if s[1] == 1 else 1]])
			if s[0] in ["valvulas", "arboles"]: nm = Loc.f("%s, bancada %d", [t[0], s[1]])
		if s[0] == "turbo" and tb == 1: nm = "Turbo"
		if diesel and q == "bujias": nm = "Calentadores"
		var need := []
		for c in e[q].c: if not skip.call(c): need.append(c)
		d[q] = {"n": nm, "g": "Motor", "w": float(t[1]) / many, "f": ceilf(float(t[2]) / many), "fix": t[3], "st": "motor", "need": need, "bolts": maxi(1, mini(16, (e[q].b as Array).size())), "race": t[4], "eng": true}
	for i in 4:
		for q in CORNER:
			var t: Array = CORNER[q]
			var c: String = C4[i]
			var need: Array = {"llanta": [], "neum": ["llanta_"], "pinza": ["llanta_"], "pastilla": ["pinza_"], "disco": ["pinza_"], "amort": ["llanta_"], "brazo": ["amort_"], "buje": ["disco_"]}[q].map(func(x: String) -> String: return x + c)
			d["%s_%s" % [q, c]] = {"n": Loc.f("%s %s", [t[0], CORNERS[i] if q in ["llanta", "pinza", "pastilla"] else CORNERS_M[i]]), "g": "Ruedas y suspensión", "w": t[1], "f": t[2], "fix": t[3], "st": "elevador", "need": need, "bolts": t[4], "race": q in ["amort", "pinza", "pastilla"], "eng": false, "corner": i}
	var old := sp.year < 1980
	var rear_seats := (ZoneMap.panels(id).get("d", []) as Array).size() > 1
	for q: String in REST:
		var t: Array = REST[q]
		if sp.is_electric() and q in ["filtro_aire", "linea", "catalizador", "transmision", "deposito", "bomba_comb"]: continue
		if q == "catalizador" and sp.year < 1988: continue
		if q == "transmision" and (sp.drivetrain == "FWD" or float(sp.vis.get("engine_z", -1.0)) > 0.0): continue
		if q == "asiento_t" and not rear_seats: continue
		if not sp.body_roof() and q in ["luneta", "ventana_i", "ventana_d"]: continue
		var need: Array = {"direccion": ["llanta_di", "llanta_dd"], "transmision": ["linea", "catalizador"], "diferencial": ["transmision"], "deposito": ["linea"], "bomba_comb": ["deposito"], "mazo": ["bateria"], "cuadro": ["aro"], "moqueta": ["asiento_i", "asiento_d", "asiento_t"]}.get(q, [])
		d[q] = {"n": "Encendido y distribuidor" if old and q == "centralita" else t[0], "g": t[1], "w": t[2], "f": t[3], "fix": t[4], "st": t[5], "need": need, "bolts": t[6], "race": false, "eng": false}
	for q in d: d[q].need = (d[q].need as Array).filter(func(x: String) -> bool: return d.has(x))
	var zm := ZoneMap.load_id(id)
	if zm:
		for z in zm.list():
			d["z%d" % z] = {"n": ("Portón" if z == 4 and not ZoneMap.panels(id).get("t", []).is_empty() else ("Tapa del motor" if z == 4 and float(sp.vis.get("engine_z", -1.0)) > 0.0 else ZoneMap.NAMES[z])), "g": "Carrocería", "w": PANEL_W[z], "f": PANEL_MIN[z], "fix": "", "st": "chapa", "need": [], "bolts": 4 if z <= 10 else 0, "race": false, "eng": false, "zone": z, "weld": z > 10}
	for q in d: d[q].under = []
	for q in d: for x in d[q].need: d[x].under.append(q)
	_defs[id] = d
	return d


## Lo que hay que soltar para poder sacar el motor
static func engine_out_needs(id: String) -> Array:
	var d := of(id)
	return ["bateria", "radiador", "filtro_aire", "catalizador", "linea", "transmision"].filter(func(k: String) -> bool: return d.has(k))


## Valor del coche para calcular recambios: los de un superdeportivo son carísimos, pero no crecen sin fin
static func _value(id: String) -> float:
	return float(VehicleSpec.peek(id).price)


static func price(id: String, key: String, q := NEW) -> int:
	var t: Dictionary = of(id)[key]
	var v := maxf(float(t.f), _value(id) * float(t.w) * 2.1)
	return _round(v * [0.42, 0.42, 1.0, 1.9][q])


static func _round(v: float) -> int:
	return int(roundf(v)) if v < 100.0 else (int(roundf(v / 5.0) * 5.0) if v < 2000.0 else int(roundf(v / 50.0) * 50.0))


## Si una pieza de un coche sirve en otro
static func fits(key: String, from: String, to: String) -> bool:
	if from == to: return of(to).has(key)
	if not of(to).has(key) or not of(from).has(key): return false
	var a := VehicleSpec.load_id(from)
	var b := VehicleSpec.load_id(to)
	var s := split(key)
	if key in COMMON: return a.is_electric() == b.is_electric() or key in ["bateria", "servofreno", "cinturones"]
	if key.begins_with("neum_") or key.begins_with("llanta_"): return absf(a.wheel_radius - b.wheel_radius) < 0.008
	return of(to)[key].eng and s[0] != "" and a.manufacturer == b.manufacturer and a.tech.get("engine") == b.tech.get("engine") and a.tech.get("aspiration") == b.tech.get("aspiration")
