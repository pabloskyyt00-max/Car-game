class_name Look
extends RefCounted
## Aspecto de un coche: pintura, vinilos, llantas, piezas de carrocería y detalles. Es un diccionario que se guarda con el coche.
## Las claves que faltan valen lo de serie.

const DEF := {"paint": 0, "hsv": [], "finish": -1, "pattern": 0, "c2": 0, "c3": 1, "number": -1, "rim": "", "rimc": -1, "wing": 0, "wingm": 0,
	"split": 0, "skirt": 0, "diff": 0, "tint": 0, "caliper": -1, "head": 0, "neon": -1, "plate": "", "accent": -1, "rally": {}, "ads": [], "eng": "", "art": "", "hits": []}
## nombre, metalizado, rugosidad, copos, barniz, precio
const FINISHES := [["Liso", 0.0, 0.42, 0.0, 1.0, 380], ["Metalizado", 0.62, 0.30, 0.8, 1.0, 950], ["Perlado", 0.70, 0.30, 0.85, 1.0, 1600], ["Satinado", 0.35, 0.50, 0.2, 0.25, 1200], ["Mate", 0.30, 0.72, 0.05, 0.05, 1300], ["Cromado", 1.0, 0.07, 0.0, 1.0, 5200]]
const COLORS := [
	["Blanco", Color(0.80, 0.80, 0.78)], ["Negro", Color(0.012, 0.012, 0.013)], ["Plata", Color(0.55, 0.57, 0.59)], ["Grafito", Color(0.075, 0.08, 0.085)],
	["Rojo", Color(0.60, 0.012, 0.010)], ["Granate", Color(0.16, 0.006, 0.012)], ["Naranja", Color(0.80, 0.20, 0.008)], ["Oro", Color(0.52, 0.30, 0.055)],
	["Amarillo", Color(0.85, 0.62, 0.012)], ["Lima", Color(0.36, 0.72, 0.015)], ["Verde", Color(0.010, 0.22, 0.060)], ["Menta", Color(0.25, 0.68, 0.45)],
	["Turquesa", Color(0.015, 0.42, 0.42)], ["Celeste", Color(0.16, 0.48, 0.82)], ["Azul", Color(0.012, 0.09, 0.55)], ["Marino", Color(0.008, 0.022, 0.11)],
	["Violeta", Color(0.20, 0.025, 0.50)], ["Fucsia", Color(0.75, 0.018, 0.30)], ["Rosa", Color(0.85, 0.32, 0.42)], ["Bronce", Color(0.24, 0.12, 0.045)],
]
const PATTERNS := [["Sin vinilo", 0], ["Doble franja", 900], ["Franja ancha", 900], ["Franja lateral", 700], ["Techo en contraste", 650], ["Dos tonos", 1100], ["Corte diagonal", 1200],
	["Mitad y mitad", 1000], ["Cuadros", 1500], ["Camuflaje", 1900], ["Degradado", 1700], ["Relámpago", 1300], ["Punta de flecha", 1200]]
const RIMS := [["", "De serie"], ["r_cinco", "Cinco"], ["r_diez", "Diez"], ["r_doble5", "Doble cinco"], ["r_ye", "Siete en Y"], ["r_malla", "Malla"], ["r_turbina", "Turbina"], ["r_seis", "Seis"], ["r_disco", "Perforada"],
	["r_hoja", "Hoja"], ["r_tuercacentral", "Tuerca central"], ["r_radios", "Veinte radios"], ["r_labio", "Labio ancho"]]
const WINGS := [["Sin alerón", 0], ["Labio", 450], ["Cola de pato", 900], ["Deportivo", 1900], ["De competición", 4200]]
const SPLITS := [["De serie", 0], ["Labio delantero", 700], ["Difusor delantero", 2100]]
const SKIRTS := [["De serie", 0], ["Faldones", 850]]
const DIFFS := [["De serie", 0], ["Difusor", 1600]]
const TINTS := [["Claras", 0], ["Ahumadas", 220], ["Oscuras", 320], ["Negras", 450]]
const HEADS := [["Blancos", Color(0.88, 0.94, 1.0)], ["Cálidos", Color(1.0, 0.86, 0.62)], ["Amarillos", Color(1.0, 0.78, 0.18)], ["Azul hielo", Color(0.55, 0.78, 1.0)], ["Violeta", Color(0.72, 0.50, 1.0)]]
const RIM_K := 0.032      ## parte del precio del coche que se suma a cada juego de llantas


## Acepta el número de pintura de siempre o un aspecto completo, y devuelve uno completo
static func of(v: Variant) -> Dictionary:
	var d := DEF.duplicate(true)
	if v is Dictionary: d.merge(v, true)
	else: d.paint = int(v)
	for k in DEF:      # al leer una partida, los enteros llegan como decimales
		if typeof(DEF[k]) == TYPE_INT: d[k] = int(d[k])
	d.paint = clampi(d.paint, 0, CarVisual.PAINTS.size() - 1)
	var r := {}
	for k in d.rally: if d.rally[k] is int or d.rally[k] is float: r[String(k)] = int(d.rally[k])
	d.rally = r
	var ad := []
	for x in d.ads.slice(0, 4): ad.append(clampi(int(x), -1, 15) if x is int or x is float else -1)
	while ad.size() < 4 and ad.size() > 0: ad.append(-1)
	d.eng = d.eng if d.eng is String and Engines.exists(d.eng) else ""      # motor cambiado: para saber cómo suena y qué se ve al abrir el capó
	if not d.art is String: d.art = ""
	d.hits = Crash.checked(d.hits)
	d.ads = [] if ad.max() == null or int(ad.max()) < 0 else ad
	return d


## Un aspecto que llega de otro ordenador: cada valor, dentro de su lista
static func checked(v: Dictionary) -> Dictionary:
	var ok := {}
	for k in DEF:      # lo que no sea del tipo que toca, como si no hubiera venido
		if not v.has(k): continue
		var num: bool = typeof(v[k]) == TYPE_INT or (typeof(v[k]) == TYPE_FLOAT and is_finite(v[k]) and absf(v[k]) < 1e9)
		if num if typeof(DEF[k]) in [TYPE_INT, TYPE_FLOAT] else typeof(v[k]) == typeof(DEF[k]): ok[k] = v[k]
	var d := of(ok)
	var top := {"finish": FINISHES.size(), "pattern": PATTERNS.size(), "c2": COLORS.size(), "c3": COLORS.size(), "number": 1000, "rimc": COLORS.size(), "wing": WINGS.size(), "wingm": 2, "split": SPLITS.size(), "skirt": SKIRTS.size(),
		"diff": DIFFS.size(), "tint": TINTS.size(), "caliper": COLORS.size(), "head": HEADS.size(), "neon": COLORS.size(), "accent": COLORS.size()}
	for k in top: d[k] = clampi(d[k], -1 if int(DEF[k]) < 0 else 0, int(top[k]) - 1)
	d.hsv = d.hsv.map(func(x: Variant) -> float: return clampf(float(x), 0.0, 1.0) if x is float or x is int else 0.0) if d.hsv.size() == 3 else []
	if not RIMS.any(func(q: Array) -> bool: return q[0] == d.rim): d.rim = ""
	d.plate = String(d.plate).left(8)
	d.art = Vinyl.checked(d.art)
	var r := {}
	for p in RallyKit.PARTS: if d.rally.has(p[0]): r[p[0]] = clampi(d.rally[p[0]], 0, p[2].size())
	if d.rally.has("flapc"): r.flapc = clampi(d.rally.flapc, 0, COLORS.size() - 1)
	d.rally = r
	return d


static func of_car(c: Dictionary, rally := false) -> Dictionary:
	var d := of(c.get("look", {}))
	d.paint = int(c.get("paint", 0))
	if RallyKit.has_kit(c) and (rally or bool(c.rally.get("on", false))): d.rally = RallyKit.worn(c)
	else: d.rally = {}
	d.ads = Sponsors.stickers(int(c.get("uid", 0)))
	d.eng = Engines.mounted(c)
	d.hits = Crash.checked(c.get("hits", []))
	return d


## [color, color a contraluz, metalizado, rugosidad, copos, barniz]
static func paint_of(l: Dictionary) -> Array:
	var p: Array = CarVisual.PAINTS[l.paint]
	var col: Color = p[1]
	var edge: Color = p[2]
	var o := [col, edge, p[3], p[4], p[5], 0.12 if p[4] > 0.6 else 1.0]
	var own: bool = l.hsv.size() == 3
	if own:
		col = Color.from_hsv(float(l.hsv[0]), float(l.hsv[1]), float(l.hsv[2])).srgb_to_linear()
		o = [col, col * 0.62, 0.0, 0.42, 0.0, 1.0]
	if l.finish >= 0 or own:
		var f: Array = FINISHES[maxi(0, l.finish)]
		edge = col * [0.62, 0.30, 0.30, 0.45, 0.60, 0.75][maxi(0, l.finish)]
		if l.finish == 2:      # perlado: el tono gira a contraluz
			var s := col.linear_to_srgb()
			edge = Color.from_hsv(fposmod(s.h + 0.16, 1.0), minf(1.0, s.s + 0.15), s.v * 0.72).srgb_to_linear() * 0.6
		if l.finish == 5: col = col.lerp(Color(0.9, 0.9, 0.9), 0.35)
		o = [col, edge, f[1], f[2], f[3], f[4]]
	return o


static var _digits: Texture2D
static var _ads: Texture2D


## Pone pintura, vinilo y dorsal en cualquiera de los tres sombreadores de carrocería
static func apply(m: ShaderMaterial, l: Dictionary, sp: VehicleSpec) -> void:
	var p := paint_of(l)
	for i in 6: m.set_shader_parameter(["color", "color_edge", "metallic", "roughness", "flake", "clearcoat"][i], p[i])
	m.set_shader_parameter("pattern", l.pattern)
	m.set_shader_parameter("color2", COLORS[l.c2][1])
	m.set_shader_parameter("color3", COLORS[l.c3][1])
	m.set_shader_parameter("number", l.number)
	m.set_shader_parameter("box", Vector4(sp.dimensions.x * 0.5, sp.dimensions.y, float(sp.vis.z_front), float(sp.vis.z_rear)))
	m.set_shader_parameter("belt", float(sp.vis.belt))
	m.set_shader_parameter("number_z", (sp.front_z + sp.rear_z) * 0.5 + 0.02)
	if l.number >= 0:
		if _digits == null: _digits = load("res://assets/tex/digits.png")
		m.set_shader_parameter("digits", _digits)
	VinylPress.dress(m, l.art, sp)
	m.set_shader_parameter("ads_on", l.ads.size() == 4)
	if l.ads.size() == 4:
		if _ads == null: _ads = load("res://assets/tex/ads.png")
		m.set_shader_parameter("ads", _ads)
		m.set_shader_parameter("ad_n", Vector4(l.ads[0], l.ads[1], l.ads[2], l.ads[3]))
		var q := Sponsors.spots(sp)
		m.set_shader_parameter("ad_z", q[0])
		m.set_shader_parameter("ad_w", q[1])


static func scale_of(sp: VehicleSpec) -> float:
	return clampf(0.8 + sp.price / 160000.0, 0.8, 3.0)


static func rim_price(sp: VehicleSpec) -> int:
	return int(roundf((900.0 + sp.price * RIM_K) / 10.0) * 10.0)


## Lo que cuesta pasar de un aspecto a otro: solo se paga lo que cambia. Quitar una pieza es gratis.
static func cost(a: Dictionary, b: Dictionary, sp: VehicleSpec) -> int:
	var t := 0.0
	var k := scale_of(sp)
	if a.paint != b.paint or a.hsv != b.hsv or a.finish != b.finish:
		t += FINISHES[maxi(0, b.finish)][5] if b.finish >= 0 or b.hsv.size() == 3 else Career.paint_price(b.paint)
	if b.pattern > 0 and (a.pattern != b.pattern or a.c2 != b.c2 or a.c3 != b.c3): t += PATTERNS[b.pattern][1]
	if a.art != b.art: t += Vinyl.price(b.art)
	if b.number >= 0 and a.number != b.number: t += 150
	if a.rim != b.rim and b.rim != "": t += rim_price(sp)
	if a.rimc != b.rimc: t += 280
	for q in [["wing", WINGS], ["split", SPLITS], ["skirt", SKIRTS], ["diff", DIFFS]]:
		if a[q[0]] != b[q[0]] and b[q[0]] > 0: t += q[1][b[q[0]]][1] * k
	if b.wing > 0 and a.wing == b.wing and a.wingm != b.wingm: t += 250
	if a.tint != b.tint: t += TINTS[b.tint][1]
	if a.caliper != b.caliper: t += 180
	if a.head != b.head: t += 240
	if a.neon != b.neon and b.neon >= 0: t += 650
	if a.plate != b.plate: t += 90
	if a.accent != b.accent: t += 520
	return int(roundf(t / 10.0) * 10.0)


## Efecto real de las piezas de carrocería: [carga delantera, carga trasera, resistencia]
static func aero(l: Dictionary) -> Array:
	var f: float = [0.0, 0.05, 0.13][l.split] + 0.015 * l.skirt
	var r: float = [0.0, 0.03, 0.06, 0.15, 0.36][l.wing] + 0.015 * l.skirt + 0.05 * l.diff
	var d: float = [0.0, 0.003, 0.006, 0.018, 0.052][l.wing] + [0.0, 0.003, 0.010][l.split] - 0.002 * l.skirt - 0.003 * l.diff
	return [f, r, d]


## Un aspecto cualquiera para rivales y tráfico: variado pero creíble
static func random(rng: RandomNumberGenerator, race := true) -> Dictionary:
	var d := {"paint": rng.randi() % CarVisual.PAINTS.size()}
	if race:
		d.number = 1 + rng.randi() % 98
		if rng.randf() < 0.7: d.pattern = 1 + rng.randi() % (PATTERNS.size() - 1)
		d.c2 = rng.randi() % COLORS.size()
		d.c3 = [0, 1, 1, 8, 4][rng.randi() % 5]
	return of(d)
