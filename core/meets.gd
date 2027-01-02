class_name Meets
extends RefCounted
## Quedadas de coches en el mundo abierto: dónde son, quién va, con qué coche, cuánto pide por él, concurso, piques y fama.
## Cada veinte minutos cambian los sitios y la gente. Todo sale de una semilla: con amigos, todos ven los mismos coches.
const PERIOD := 1200
const OPEN := 3
const FULL := 17              ## coches como mucho (según el equipo se enseñan menos)

## y: cota aproximada. bay: tu sitio [x, z, grados]. rows: filas [x, z, grados, cuántos, dx, dz]. gate: adónde se viaja. arch: el arco de entrada. path: por dónde se llega de él al pasillo.
## walk: por ahí pasea gente, que mientras dure se queda en la quedada. Grados: 0 mira al norte, 90 al oeste.
const PLACES := [
	{"id": "pista", "y": 24.0, "name": "Quedada del Aeródromo", "at": "En la plataforma, delante de los hangares", "bay": [-857.6, 272.0, 180.0], "r": 62.0, "gate": [-806.0, 286.0, 90.0],
		"rows": [[-880.0, 300.0, 0.0, 9, 5.6, 0.0], [-880.0, 272.0, 180.0, 4, 5.6, 0.0], [-852.0, 272.0, 180.0, 4, 5.6, 0.0]], "dj": [-886.0, 286.0, -90.0], "truck": [-824.0, 299.0, 90.0], "towers": [[-887.0, 307.0], [-828.0, 262.0]], "arch": [-822.0, 286.0, 90.0], "tents": [[-887.0, 278.5, -90.0], [-887.0, 293.5, -90.0]],
		"like": ["super", "musculo", "tuning", "todo"]},
	{"id": "garaje", "y": 14.0, "name": "Quedada del Garaje", "at": "En el aparcamiento de VÉRTICE, en plena ciudad", "bay": [57.0, 1110.0, 0.0], "r": 44.0, "gate": [73.0, 1124.5, 0.0],
		"rows": [[29.0, 1084.0, 180.0, 10, 5.4, 0.0], [30.0, 1110.0, 0.0, 5, 5.4, 0.0]], "dj": [86.0, 1094.0, 90.0], "truck": [26.0, 1097.0, -90.0], "towers": [[86.5, 1081.5], [24.6, 1118.0]], "arch": [73.0, 1118.0, 0.0], "path": [[72.0, 1106.0], [64.0, 1099.5]], "tents": [[86.5, 1101.5, 90.0]],
		"like": ["compactos", "japon", "todo", "super"]},
	{"id": "puerto", "y": 19.5, "name": "Quedada de los Contenedores", "at": "Entre las pilas de contenedores del polígono", "bay": [-930.0, 1184.4, 0.0], "r": 46.0, "gate": [-998.0, 1178.0, -90.0],
		"rows": [[-978.0, 1171.6, 180.0, 9, 6.0, 0.0], [-978.0, 1184.4, 0.0, 8, 6.0, 0.0]], "dj": [-917.4, 1178.0, 90.0], "truck": [-921.0, 1164.6, 180.0], "towers": [[-983.0, 1192.0], [-917.0, 1168.0]], "arch": [-990.0, 1178.0, -90.0], "tents": [[-918.0, 1186.6, 90.0]],
		"like": ["tuning", "japon", "musculo", "compactos"]},
	{"id": "paseo", "y": 5.9, "name": "Quedada del Paseo Marítimo", "at": "En batería frente al mar", "bay": [-184.4, 1494.8, 35.0], "r": 50.0, "gate": [-243.0, 1494.4, -90.0],
		"rows": [[-216.6, 1494.8, 35.0, 7, 4.6, 0.0], [-179.8, 1494.8, 35.0, 7, 4.6, 0.0]], "dj": [-143.0, 1494.8, 90.0], "truck": [-223.8, 1497.0, 0.0], "towers": [[-229.0, 1499.0], [-144.0, 1489.8]], "arch": [-234.0, 1494.4, -90.0], "path": [[-224.0, 1490.4], [-196.0, 1489.8]], "tents": [[-146.5, 1498.4, 0.0]], "walk": true,
		"like": ["clasicos", "super", "familiar", "todo"]},
	{"id": "prado", "y": 108.0, "name": "Quedada de Peñalta", "at": "En el prado, al lado del pueblo", "bay": [988.4, -1596.0, 0.0], "r": 50.0, "gate": [1011.0, -1633.0, 180.0],
		"rows": [[966.0, -1616.0, 180.0, 8, 5.6, 0.0], [966.0, -1596.0, 0.0, 4, 5.6, 0.0], [994.0, -1596.0, 0.0, 3, 5.6, 0.0]], "dj": [957.0, -1606.0, -90.0], "truck": [1019.0, -1604.0, 90.0], "towers": [[958.0, -1622.0], [1016.0, -1594.0]], "arch": [1011.0, -1624.0, 180.0], "path": [[1010.0, -1613.0], [1002.0, -1606.5]], "tents": [[957.0, -1613.5, -90.0], [957.0, -1598.5, -90.0]],
		"like": ["clasicos", "familiar", "clasicos", "todo"]},
]
## nombre, qué se busca, estilos de sus coches
const THEMES := {
	"todo": ["Puertas abiertas", "Viene quien quiere, con lo que tiene", ["calle", "origen", "fino", "pista", "dia", "potencia"]],
	"clasicos": ["Reunión de clásicos", "Coches de antes de 1990", ["origen", "origen", "fino", "potencia"]],
	"japon": ["Noche japonesa", "Coches de marcas japonesas", ["calle", "calle", "potencia", "pista", "origen"]],
	"musculo": ["Goma quemada", "Coches americanos y australianos", ["potencia", "calle", "origen", "pista"]],
	"compactos": ["Pequeños matones", "Compactos, kei y coupés ligeros", ["calle", "calle", "pista", "dia"]],
	"super": ["Noche de gala", "Deportivos, gran turismo y superdeportivos", ["fino", "fino", "origen", "pista"]],
	"tuning": ["Noche de tuning", "Coches preparados, cuanto más trabajo mejor", ["calle", "calle", "calle", "potencia"]],
	"familiar": ["Maleteros abiertos", "Familiares, furgonetas, todoterrenos y pick-ups", ["dia", "calle", "origen", "potencia"]],
	"leyendas": ["Noche de leyendas", "Solo con invitación: piezas de museo y de competición", ["origen", "fino"]],
}
## Música y color de cada ambiente
const MOOD := {"todo": ["casa", Color(0.45, 0.12, 0.85)], "clasicos": ["soul", Color(0.60, 0.10, 0.05)], "japon": ["neon", Color(0.85, 0.06, 0.28)], "musculo": ["rock", Color(0.80, 0.26, 0.02)], "compactos": ["casa", Color(0.02, 0.45, 0.65)],
	"super": ["neon", Color(0.62, 0.42, 0.05)], "tuning": ["casa", Color(0.10, 0.60, 0.10)], "familiar": ["soul", Color(0.05, 0.30, 0.55)], "leyendas": ["soul", Color(0.70, 0.48, 0.10)]}
const SMALL := ["Kei", "Compacto deportivo", "Utilitario", "Rally", "Homologación", "Coupé deportivo", "Ligero de circuito", "Roadster", "Descapotable"]
const FAST := ["Superdeportivo", "Hiperdeportivo", "Gran turismo", "Deportivo", "Deportivo japonés", "Track day", "Roadster", "Berlina deportiva", "Superberlina", "Lujo", "Clásico de lujo"]
const ROOMY := ["Furgoneta", "Familiar", "Familiar deportivo", "Todoterreno", "SUV", "SUV de lujo", "SUV deportivo", "Pick-up", "Pick-up deportiva", "Monovolumen", "Berlina", "Clásico familiar", "Buggy"]

const FAME := [["Cara nueva", 0], ["Gente conocida", 40], ["Habitual", 120], ["Figura del ambiente", 300], ["Leyenda local", 700]]
const PRIZE := [3200, 1600, 800]
const PRIZE_XP := [90, 55, 30]
const PRIZE_FAME := [30, 18, 10]
const DUEL := {"D": 700, "C": 1000, "B": 1600, "A": 2600, "S": 4200, "R": 6500}
const FOLK := ["Nuria", "Iker", "Toño", "Marisa", "Yago", "Lola", "Bruno", "Aitana", "Chema", "Vega", "Rufo", "Carla", "Dani", "Ofelia", "Santi", "Greta", "Manu", "Ilse", "Paco", "Noa", "Ramiro", "Kenia", "Tito", "Alba", "Ximo", "Irune", "Leo", "Merche", "Omar", "Pili", "Quique", "Sole"]
const NICK := ["«Biela»", "«Turbo»", "«Tuercas»", "«la Llave»", "«Lija»", "«Ralentí»", "«Bujía»", "«Curvas»", "«Contravolante»", "«Garaje 9»", "«Aceite»", "«Cromo»"]
const CRITERIA := [["pintura", "Pintura y vinilos", 20], ["cuerpo", "Carrocería y llantas", 25], ["detalles", "Detalles", 15], ["mecanica", "Mecánica", 15], ["rareza", "Rareza", 10], ["estado", "Estado", 15], ["tema", "Encaja con la noche", 10]]


# --- Convocatorias ---------------------------------------------------------------------------------------------------------
static func edition(at := -1.0) -> int:
	return int((Time.get_unix_time_from_system() if at < 0.0 else at) / PERIOD)


static func left(at := -1.0) -> int:
	return PERIOD - int(fmod(Time.get_unix_time_from_system() if at < 0.0 else at, PERIOD))


## Las quedadas de una convocatoria: {ed, place, theme, seed, key}. fame: tu nivel de fama, que abre la noche de leyendas.
static func open_at(ed: int, fame := 0) -> Array:
	var g := RandomNumberGenerator.new()
	g.seed = hash([ed, "quedadas"])
	var ix := range(PLACES.size())
	for i in range(ix.size() - 1, 0, -1):
		var j := g.randi() % (i + 1)
		var t: int = ix[i]
		ix[i] = ix[j]
		ix[j] = t
	var o := []
	var used := []
	for i in OPEN:
		var like: Array = PLACES[ix[i]].like.filter(func(k: String) -> bool: return not k in used)
		var th: String = like[g.randi() % like.size()] if like.size() else "todo"
		used.append(th)
		o.append({"ed": ed, "place": ix[i], "theme": th, "seed": hash([ed, PLACES[ix[i]].id]), "key": "%d:%s" % [ed, PLACES[ix[i]].id]})
	if fame >= 3 and g.randf() < 0.6: o[0].theme = "leyendas"
	return o


## Nombre del sitio sin repetir «Quedada», donde ya se sabe que lo es
static func short_place(i: int) -> String:
	var n := String(PLACES[i].name)
	return Loc.t(n) if Loc.on else n.trim_prefix("Quedada ")


static func title(o: Dictionary) -> String: return THEMES[o.theme][0]


## Si un coche pega con el tema de la noche
static func fits(c: Dictionary, theme: String) -> bool:
	var sp := VehicleSpec.peek(c.id)
	if sp.bike: return false
	match theme:
		"clasicos": return sp.year < 1990
		"japon": return sp.manufacturer == "Hoshiro"
		"musculo": return sp.manufacturer in ["Dunmore", "Rourke"]
		"compactos": return sp.category in SMALL
		"super": return sp.category in FAST and sp.price >= 45000
		"familiar": return sp.category in ROOMY
		"tuning": return effort(c) >= 0.35
		"leyendas": return sp.price >= 280000
	return true


static var _pools := {}
static func pool(theme: String) -> Array:
	if _pools.has(theme): return _pools[theme]
	var l := []
	for id in VehicleSpec.list_ids():
		var sp := VehicleSpec.peek(id)
		if theme == "leyendas":
			if sp.price >= 280000: l.append(id)
			continue
		if sp.odd() and sp.category != "Hot rod" and sp.category != "Servicio público": continue
		if sp.price > (2400000 if theme == "super" else 420000): continue
		if theme == "tuning":
			if sp.takes_kit() and sp.year > 1982 and sp.price < 125000 and not sp.category in ["Pick-up", "Monovolumen", "SUV de lujo"]: l.append(id)
		elif fits({"id": id}, theme): l.append(id)
	_pools[theme] = l
	return l


## Quién va y con qué. n: cuántos coches caben según el equipo; los primeros son siempre los mismos.
static func cars_of(o: Dictionary, n := FULL) -> Array:
	var g := RandomNumberGenerator.new()
	g.seed = o.seed
	var ids := pool(o.theme).duplicate()
	var names := FOLK.duplicate()
	var out := []
	var top := 0
	for r in PLACES[o.place].rows: top += int(r[3])
	for i in mini(n, top):
		if ids.is_empty(): break
		var id: String = ids.pop_at(g.randi() % ids.size())
		var who: String = names.pop_at(g.randi() % names.size())
		if g.randf() < 0.3: who += " " + NICK[g.randi() % NICK.size()]
		var styles: Array = THEMES[o.theme][2]
		out.append(owner_of(id, styles[g.randi() % styles.size()], who, g.randi()))
	return out


static func _k(g: RandomNumberGenerator, a: Array) -> Variant: return a[g.randi() % a.size()]


## Un aficionado y su coche, que es un coche como los del garaje: con su aspecto, sus mejoras, sus kilómetros y sus golpes
## Motor cambiado de los que vienen a presumir de potencia: uno de cada dos, y siempre uno que quepa de verdad ("" si lleva el suyo)
static func _heart(sp: VehicleSpec, sd: int) -> String:
	var g := RandomNumberGenerator.new()      # sorteo aparte: el resto del coche sale igual que siempre
	g.seed = sd ^ 0x4d30
	if sp.odd() or g.randf() < 0.5: return ""
	var cv := sp.peak_power().x
	var l := Engines.ids().filter(func(e: String) -> bool:
		return Engines.power(e) > cv * 1.3 and Engines.power(e) < cv * 3.0 and Engines.of(e).price < sp.price * 1.6 and Engines.fits(sp.id, e))
	return "" if l.is_empty() else String(l[g.randi() % l.size()])


static func owner_of(id: String, style: String, who: String, sd: int) -> Dictionary:
	var g := RandomNumberGenerator.new()
	g.seed = sd
	var sp := VehicleSpec.peek(id)
	var stock_paint: int = int(sp.default_paint) if g.randf() < 0.3 else g.randi() % CarVisual.PAINTS.size()
	var c := Career.new_car(id, stock_paint)
	var l := Look.of({"paint": stock_paint})
	var kit := sp.takes_kit()
	var wing := kit and AeroKit.fits(id, "wing")
	var can := sp.upgrades().map(func(u: Array) -> String: return u[0])
	var up := {}
	var put := func(k: String, lv: int) -> void:
		if k in can and lv > 0: up[k] = mini(lv, VehicleSpec.upgrade(k)[2].size())
	c.km = g.randf_range(150.0, 1500.0)
	match style:
		"calle":
			_tint(l, g)
			l.finish = _k(g, [1, 2, 2, 3, 4, 5])
			if g.randf() < 0.45:
				l.pattern = 1 + g.randi() % (Look.PATTERNS.size() - 1)
				l.c2 = _k(g, [0, 1, 1, 3, 6, 8, 16])
				l.c3 = _k(g, [0, 1, 8, 4, 13])
			l.rim = Look.RIMS[1 + g.randi() % (Look.RIMS.size() - 1)][0]
			l.rimc = _k(g, [-1, 0, 1, 3, 7, 19])
			if kit:
				l.split = _k(g, [0, 1, 1, 2]) if AeroKit.fits(id, "split") else 0
				l.skirt = _k(g, [0, 1, 1])
				l.diff = _k(g, [0, 1]) if AeroKit.fits(id, "diff") else 0
			if wing: l.wing = _k(g, [0, 1, 2, 3, 3, 4])
			l.tint = 1 + g.randi() % 3
			l.caliper = _k(g, [-1, 4, 8, 14])
			l.neon = _k(g, [-1, 13, 16, 17, 9, 14, 6])
			l.head = _k(g, [0, 0, 3, 4])
			for k in ["engine", "susp", "width"]: put.call(k, 1 + g.randi() % 2)
			if g.randf() < 0.4: put.call("turbo", 1)
		"pista":
			l.number = 1 + g.randi() % 98
			l.pattern = _k(g, [1, 2, 3, 6])
			l.c2 = _k(g, [0, 1, 4, 14])
			l.rimc = _k(g, [-1, 0, 1, 7])
			if wing: l.wing = _k(g, [3, 4, 4])
			if kit:
				l.split = _k(g, [1, 2]) if AeroKit.fits(id, "split") else 0
				l.diff = 1 if AeroKit.fits(id, "diff") else 0
			l.caliper = _k(g, [-1, 4, 8])
			for k in ["engine", "weight", "brakes", "susp", "lsd"]: put.call(k, 2 + g.randi() % 2)
			c.compound = "Semislick"
			c.sets = {"Semislick": [0.15, 0.15, 0.2, 0.2]}
		"potencia":
			put.call("engine", 3)
			put.call("turbo", 1 + g.randi() % 2)
			put.call("gear", 2)
			put.call("lsd", 1)
			if g.randf() < 0.5: l.rim = Look.RIMS[1 + g.randi() % (Look.RIMS.size() - 1)][0]
			l.tint = _k(g, [0, 1, 2])
		"fino":
			if sp.year >= 1990 or g.randf() < 0.3: _tint(l, g)
			l.finish = _k(g, [1, 2, 3, 3])
			l.rim = Look.RIMS[1 + g.randi() % (Look.RIMS.size() - 1)][0] if sp.year >= 1990 else ""
			l.caliper = _k(g, [-1, 7, 4])
			l.accent = _k(g, [-1, 5, 7, 19])
			l.tint = _k(g, [0, 1])
			put.call("brakes", 1)
			c.km = g.randf_range(60.0, 600.0)
		"dia":
			c.km = g.randf_range(1800.0, 3000.0)
			c.dmg.aero = snappedf(g.randf_range(0.02, 0.10), 0.01)
			if g.randf() < 0.5: l.rim = Look.RIMS[1 + g.randi() % (Look.RIMS.size() - 1)][0]
			if g.randf() < 0.4: put.call("susp", 1)
			for i in 4: c.sets[c.compound][i] = snappedf(g.randf_range(0.2, 0.5), 0.01)
		_:      # de origen: ni un tornillo cambiado
			c.km = g.randf_range(40.0, 700.0)
			if g.randf() < 0.3: l.plate = Loc.f("H %04d", (g.randi() % 10000))
	if sp.year < 1985: l.neon = -1
	var h := RandomNumberGenerator.new()      # sorteo aparte: vinilos de la casa en uno de cada tres coches de calle
	h.seed = sd ^ 0x71f3
	if style in ["calle", "pista", "potencia"] and h.randf() < (0.34 if style == "calle" else 0.2):
		l.art = VinylHouse.any(h)
		if style != "pista": l.pattern = Look.DEF.pattern
	c.paint = int(l.paint)
	var keep := {}
	for k in l: if not k in ["paint", "rally", "ads", "eng"] and l[k] != Look.DEF[k]: keep[k] = l[k]
	c.look = keep
	if up.size(): c.up = up
	var spent := Look.cost(Look.of({"paint": stock_paint}), l, sp)
	var e := _heart(sp, sd) if style == "potencia" else ""
	if e != "":
		c.eng = e
		c.stock = {"up": {}, "dmg": 0.0}
	for k in up: spent += Career.upgrade_price({"id": id, "eng": e}, k, up[k])
	c.invested = spent
	var o := {"seed": sd, "who": who, "style": style, "car": c, "sells": g.randf() < {"dia": 0.85, "calle": 0.5, "potencia": 0.45, "pista": 0.35, "fino": 0.3, "origen": 0.3}[style], "swaps": g.randf() < 0.45,
		"races": sp.category != "Clásico de preguerra" and g.randf() < {"dia": 0.35, "calle": 0.8, "potencia": 1.0, "pista": 0.9, "fino": 0.4, "origen": 0.25}[style], "hood": g.randf() < 0.45}
	var v := Career.sell_value(c)
	o.ask = _round(v * g.randf_range(1.20, 1.45))
	o.floor = _round(maxf(v * 1.07, o.ask * g.randf_range(0.80, 0.95)))
	return o


static func _tint(l: Dictionary, g: RandomNumberGenerator) -> void:
	l.hsv = [snappedf(g.randf(), 0.01), snappedf(g.randf_range(0.0, 0.25) if g.randf() < 0.25 else g.randf_range(0.65, 1.0), 0.01), snappedf(g.randf_range(0.18, 0.92), 0.01)]


static func _round(v: float) -> int:
	return int(roundf(v / 50.0) * 50.0) if v < 20000.0 else int(roundf(v / 500.0) * 500.0)


## Ajustes con los que sale a la carretera
static func tune_of(c: Dictionary) -> Dictionary: return Career.tune_of(c)


# --- Estilo --------------------------------------------------------------------------------------------------------------------
## Cuánto trabajo lleva encima un coche, de 0 a 1
static func effort(c: Dictionary) -> float:
	var s := score(c, "")
	return clampf((s.pintura - 7.0 + s.cuerpo - 6.0 + s.detalles + s.mecanica) / 45.0, 0.0, 1.0) if not s.get("epoca", false) else 0.0


## Puntos de estilo, apartado por apartado. Vale igual para ti que para los demás.
static func score(c: Dictionary, theme: String) -> Dictionary:
	var sp := VehicleSpec.peek(c.id)
	var l := Look.of_car(c)
	var stock: bool = l.pattern == 0 and l.finish < 0 and l.hsv.is_empty() and l.rim == "" and l.rimc < 0 and l.wing + l.split + l.skirt + l.diff == 0 and l.number < 0 and l.neon < 0
	var old: bool = sp.year < 1990 and stock      # a un clásico se le premia que siga como salió de fábrica
	var r := {"epoca": old}
	r.pintura = 16.0 if old else 7.0 + ([0, 3, 6, 5, 5, 7][maxi(0, l.finish)] if l.finish >= 0 else (2 if CarVisual.PAINTS[l.paint][3] > 0.5 else 0)) + (2 if l.hsv.size() == 3 else 0) + (5 if l.pattern > 0 else 0)
	r.cuerpo = 20.0 if old else 6.0 + (7 if l.rim != "" else 0) + (2 if l.rimc >= 0 else 0) + (0 if l.wing == 0 else 3) + (3 if l.split > 0 else 0) + (2 if l.skirt > 0 else 0) + (2 if l.diff > 0 else 0) + (0 if sp.takes_kit() else 8)
	var d := 0
	for q in [l.tint > 0, l.caliper >= 0, l.head > 0, l.neon >= 0, l.plate != "", l.accent >= 0]: if q: d += 3
	r.detalles = minf(15.0, d + (8 if old else 0))
	var up := 0.0
	for u in sp.upgrades(): up += float(Career.upgrade_level(c, u[0])) / u[2].size()
	r.mecanica = minf(15.0, up / sp.upgrades().size() * 24.0 + (3 if old else 0))
	r.rareza = clampf(log(maxf(1.0, sp.price / 5000.0)) / log(10.0) * 3.4 + (1.5 if sp.year < 1975 else 0.0), 0.0, 10.0)
	var wear := 0.0
	for w in c.sets.get(c.compound, [0, 0, 0, 0]): wear += float(w) * 0.25
	r.estado = 15.0 * clampf(1.0 - Career.damage_level(c) * 1.4, 0.0, 1.0) * (1.0 - 0.3 * wear)
	r.tema = 10.0 if theme != "" and theme != "tuning" and fits(c, theme) else 0.0
	if theme == "tuning": r.tema = roundf(10.0 * clampf((r.pintura - 7.0 + r.cuerpo - 6.0 + r.detalles + r.mecanica) / 32.0, 0.0, 1.0)) if not old else 0.0
	if theme == "todo": r.tema = 6.0
	r.total = 0.0
	for q in CRITERIA: r.total += r[q[0]]
	return r


# --- Fama y memoria --------------------------------------------------------------------------------------------------------------
## Lo guardado de las quedadas. Solo se escribe cuando pasa algo: mirar no cambia la partida.
static func st() -> Dictionary: return Goals.state().get("meets", {})


static func _edit(o: Dictionary) -> Dictionary:
	var w := Goals.state()
	if not w.has("meets"): w.meets = {}
	var s: Dictionary = w.meets
	if int(s.get("ed", -1)) != int(o.ed):      # lo de otras convocatorias ya no hace falta
		s.ed = o.ed
		s.done = []
	return s


static func fame() -> int: return int(st().get("fame", 0))


static func fame_level(f := -1) -> int:
	if f < 0: f = fame()
	var k := 0
	for i in FAME.size(): if f >= int(FAME[i][1]): k = i
	return k


static func add_fame(o: Dictionary, n: int) -> int:
	var s := _edit(o)
	var a := fame_level()
	s.fame = maxi(0, int(s.get("fame", 0)) + n)
	return fame_level() if fame_level() > a else 0


static func done(o: Dictionary, what: String) -> bool:
	var s := st()
	return int(s.get("ed", -1)) == int(o.ed) and (o.key + "/" + what) in s.get("done", [])


static func mark(o: Dictionary, what: String) -> void:
	var s := _edit(o)
	if not s.has("done"): s.done = []
	if not done(o, what): s.done.append(o.key + "/" + what)


static func _count(o: Dictionary, k: String, n := 1) -> void:
	var s := _edit(o)
	s[k] = int(s.get(k, 0)) + n


## Primera charla con cada persona: te vas haciendo un nombre
static func greet(o: Dictionary, w: Dictionary) -> int:
	if done(o, "hola%d" % w.seed): return 0
	mark(o, "hola%d" % w.seed)
	_count(o, "met")
	var up := add_fame(o, 1)
	SaveGame.save_game()
	return up


# --- Charla ----------------------------------------------------------------------------------------------------------------------
static func _mods(c: Dictionary) -> Array:
	var r := []
	if Engines.mounted(c) != "": r.append(Loc.f("un motor %s de %s", [Engines.of(c.eng).name, Engines.of(c.eng).maker]))
	for k in ["engine", "turbo", "gear", "weight", "brakes", "susp", "lsd", "width"]:
		var lv := Career.upgrade_level(c, k)
		if lv > 0: r.append(Loc.low(String(VehicleSpec.upgrade(k)[2][lv - 1][0])))
	var l := Look.of_car(c)
	if l.rim != "": r.append("llantas nuevas")
	if l.wing > 0: r.append("alerón")
	if l.neon >= 0: r.append("luz por debajo")
	if l.pattern > 0: r.append("vinilo")
	return r


static func _join(l: Array) -> String:
	return "" if l.is_empty() else String(l[0]) if l.size() == 1 else Loc.list(l.slice(0, -1)) + " y " + String(l[-1])


## Lo que contesta cada cual, con los datos de verdad de su coche. topic: hola, hecho, corre, venta
static func talk(w: Dictionary, topic: String, o: Dictionary) -> String:
	var g := RandomNumberGenerator.new()
	g.seed = int(w.seed) ^ hash(topic)
	var c: Dictionary = w.car
	var sp := VehicleSpec.peek(c.id)
	var t := Perf.tuned(c.id, tune_of(c))
	var cv := roundi(t.peak_power().x)
	var name_ := sp.model
	match topic:
		"hola":
			var a: String = {"origen": _k(g, ["Este %s está tal cual salió de fábrica en %d. No le falta ni una tapa.", "Me ha costado años tener un %s así. Es de %d y todo lo que ves es original."]) % [name_, sp.year],
				"calle": _k(g, ["Aquí está mi %s. Lo compré de serie y mira en qué ha acabado.", "Cada mes le pongo algo al %s. Creo que ya no me queda dónde."]) % name_,
				"pista": _k(g, ["Con el %s voy a tandas siempre que puedo. Hoy le he dejado descansar.", "Este %s nació para circuito. Los domingos lo saco para que respire."]) % name_,
				"potencia": _k(g, ["Por fuera, un %s normal. Por dentro es otra historia.", "La gente mira el %s y no dice nada… hasta que lo arranco."]) % name_,
				"fino": _k(g, ["El %s, siempre limpio y sin una raya. Es la norma de la casa.", "No me gustan los excesos: el %s ya es bonito, solo le ayudo un poco."]) % name_,
				"dia": _k(g, ["Con este %s voy a trabajar, a la compra y a donde haga falta. Y aquí sigue.", "No es el más bonito, pero mi %s nunca me ha dejado tirado."]) % name_}[w.style]
			return a + " " + ["¡Me alegro de verte por aquí!", "¿Y tú, con cuál has venido?", "Pregunta lo que quieras.", "Mira, mira, sin tocar mucho."][g.randi() % 4]
		"hecho":
			var l := _mods(c)
			if l.is_empty(): return _k(g, ["Nada. De serie y así se queda.", "Solo mantenimiento: aceite, filtros y mucho mimo.", "Ni un tornillo que no sea suyo."])
			return Loc.f("%s %s. %s", [_k(g, ["Lleva", "De momento, lleva", "Le he montado"]), _join(l), (Loc.f("Se me han ido unos %s.", Career.fmt(int(c.invested)))) if int(c.invested) > 0 else ""])
		"corre":
			var kg := roundi(t.mass)
			var b := Loc.f("Son %d CV para %d kilos, con tracción %s.", [cv, kg, Career.DRIVES[sp.drivetrain]])
			return b + " " + Loc.t(_k(g, ["Si quieres te lo enseño en la pista del aeródromo.", "¿Te atreves con una recta?"]) if w.races else _k(g, ["Pero yo no lo aprieto, que me duele.", "Para correr ya hay otros: este es para pasear."]))
		"venta":
			if done(o, "v%d" % w.seed): return "Ya es tuyo. ¡Cuídamelo!"
			if w.sells: return _k(g, ["Todo tiene un precio, y el suyo son %s.", "Me da pena, pero si alguien llega a %s se lo lleva hoy."]) % Career.fmt(int(w.ask))
			if w.swaps: return _k(g, ["Por dinero no. Ahora, si me ofreces un cambio que me guste…", "Venderlo, no. Cambiarlo por otro, lo hablamos."])
			return _k(g, ["Ni aunque me ofrezcas el doble.", "Este se queda en casa. Pero gracias por preguntar.", "¿Venderlo? Antes vendo la casa."])
	return ""


# --- Compraventa -----------------------------------------------------------------------------------------------------------------
static func price(w: Dictionary, o: Dictionary) -> int:
	var d: Dictionary = st().get("deals", {}).get("%s/%d" % [o.key, int(w.seed)], {})
	return int(d.get("price", w.ask))


static func haggles(w: Dictionary, o: Dictionary) -> int:
	return int(st().get("deals", {}).get("%s/%d" % [o.key, int(w.seed)], {}).get("n", 0))


## Ofrecer menos. Cada cual tiene un mínimo que no dice; con fama se baja un poco más. Tres intentos.
static func haggle(w: Dictionary, o: Dictionary, cut: float) -> Dictionary:
	var k := "%s/%d" % [o.key, int(w.seed)]
	var n := haggles(w, o)
	if n >= 3 or price(w, o) < int(w.ask): return {"ok": false, "say": "No hay más que hablar."}
	var s := _edit(o)
	var all: Dictionary = s.get("deals", {})
	for q in all.keys(): if not String(q).begins_with("%d:" % int(o.ed)): all.erase(q)
	s.deals = all
	var d: Dictionary = all.get(k, {})
	d.n = n + 1
	all[k] = d
	var offer := _round(int(w.ask) * (1.0 - cut))
	var low := maxf(int(w.floor) * (1.0 - 0.015 * fame_level()), Career.sell_value(w.car) * 1.05)
	var r := {"ok": offer >= low}
	if r.ok:
		d.price = offer
		r.say = ["Venga, trato hecho.", "Para ti, sí. Llévatelo.", "Me convences. Es tuyo por eso."][int(w.seed) % 3]
	elif n + 1 >= 3: r.say = "Lo siento, no bajo más."
	else: r.say = ["Uf, por eso no puedo.", "Sube un poco y hablamos.", "Con todo lo que lleva, imposible."][(int(w.seed) + n) % 3]
	SaveGame.save_game()
	return r


static func cannot_buy(w: Dictionary, o: Dictionary) -> String:
	if done(o, "v%d" % w.seed): return "Ya es tuyo"
	if not w.sells: return "No lo vende"
	if Career.full(): return "Garaje lleno"
	if Career.money() < price(w, o): return Loc.f("Te faltan %s", Career.fmt(price(w, o) - Career.money()))
	return ""


static func _adopt(w: Dictionary, paid: int) -> int:
	var c: Dictionary = w.car.duplicate(true)
	c.uid = int(SaveGame.data.next_uid)
	c.paid = paid
	SaveGame.data.next_uid = c.uid + 1
	Career.garage().append(c)
	SaveGame.data.stats.bought = int(SaveGame.data.stats.bought) + 1
	return c.uid


## Compra el coche tal y como está, con todo lo que lleva puesto
static func buy(w: Dictionary, o: Dictionary) -> int:
	if cannot_buy(w, o) != "": return 0
	var n := price(w, o)
	if not Career.spend(n, Loc.f("Quedada: %s de %s", [VehicleSpec.peek(w.car.id).model, String(w.who).get_slice(" ", 0)])): return 0
	var uid := _adopt(w, n)
	mark(o, "v%d" % w.seed)
	add_fame(o, 5)
	Career.check_achievements()
	SaveGame.save_game()
	return uid


## Cambio: lo que tendrías que poner tú (o, si es negativo, lo que te dan encima)
static func swap_diff(w: Dictionary, o: Dictionary, mine: Dictionary) -> int:
	return _round(int(w.ask) - Career.sell_value(mine) * (1.03 + 0.01 * fame_level())) if absf(int(w.ask) - Career.sell_value(mine)) > 1.0 else 0


static func cannot_swap(w: Dictionary, o: Dictionary, mine: Dictionary) -> String:
	if done(o, "v%d" % w.seed): return "Ya es tuyo"
	if not w.swaps: return "No lo cambia"
	if mine.has("gift"): return "Un premio no se cambia"
	if Rally.locked(int(mine.uid), true): return "Está inscrito en un rally"
	if not Sponsors.of_car(int(mine.uid)).is_empty(): return "Lleva publicidad contratada"
	if Career.damage_level(mine) > 0.25: return "Está demasiado roto"
	var d := swap_diff(w, o, mine)
	if d < -0.35 * int(w.ask): return "Vale mucho más que el suyo"
	if d > 0.6 * int(w.ask): return "No llega a lo que pide"
	if d > Career.money(): return Loc.f("Te faltan %s", Career.fmt(d - Career.money()))
	return ""


static func swap(w: Dictionary, o: Dictionary, mine: Dictionary) -> int:
	if mine.is_empty() or cannot_swap(w, o, mine) != "": return 0
	var d := swap_diff(w, o, mine)
	var what := Loc.f("Cambio: %s por %s", [VehicleSpec.peek(mine.id).model, VehicleSpec.peek(w.car.id).model])
	if d > 0 and not Career.spend(d, what): return 0
	if d < 0: Career.earn_sale(-d, what)
	var uid := _adopt(w, maxi(0, int(mine.get("paid", 0)) + d))
	var i := Career.garage().find(mine)
	Career.garage().remove_at(i)
	if int(SaveGame.data.current) == int(mine.uid): SaveGame.data.current = uid
	mark(o, "v%d" % w.seed)
	add_fame(o, 8)
	_count(o, "swaps")
	Career.check_achievements()
	SaveGame.save_game()
	return uid


## Alguien del público se ha encaprichado de tu coche: {who, offer}, o vacío
static func suitor(o: Dictionary, mine: Dictionary) -> Dictionary:
	if mine.is_empty() or done(o, "oferta") or mine.has("gift"): return {}
	var g := RandomNumberGenerator.new()
	g.seed = hash([int(o.seed), int(mine.uid), "oferta"])
	var s := float(score(mine, o.theme).total)
	if g.randf() > clampf((s - 38.0) / 45.0, 0.0, 0.85): return {}
	return {"who": FOLK[g.randi() % FOLK.size()], "offer": _round(Career.sell_value(mine) + minf(Career.sell_value(mine) * g.randf_range(0.02, 0.12), 9000.0))}


static func cannot_sell(o: Dictionary, mine: Dictionary) -> String:
	if Career.garage().size() <= 1: return "Es tu único coche: te quedarías a pie"
	return Career.cannot_sell(mine)


static func sell_mine(o: Dictionary, mine: Dictionary) -> int:
	var q := suitor(o, mine)
	if q.is_empty() or cannot_sell(o, mine) != "": return 0
	Career.earn_sale(int(q.offer), Loc.f("Quedada: vendido el %s", VehicleSpec.peek(mine.id).model))
	Career.garage().erase(mine)
	if int(SaveGame.data.current) == int(mine.uid): SaveGame.data.current = int(Career.garage()[0].uid)
	SaveGame.data.stats.sold = int(SaveGame.data.stats.sold) + 1
	mark(o, "oferta")
	add_fame(o, 3)
	SaveGame.save_game()
	return int(q.offer)


# --- Concurso --------------------------------------------------------------------------------------------------------------------
## Vota el público, persona a persona: a más puntos de estilo, más votos, pero cada cual tiene su gusto.
static func contest(o: Dictionary, list: Array, mine: Dictionary, you := "Tú") -> Array:
	var rows := []
	for w in list: rows.append({"who": w.who, "id": w.car.id, "score": float(score(w.car, o.theme).total), "votes": 0, "you": false, "seed": int(w.seed)})
	if not mine.is_empty(): rows.append({"who": you, "id": mine.id, "score": float(score(mine, o.theme).total) + fame_level(), "votes": 0, "you": true, "seed": 0})
	var g := RandomNumberGenerator.new()
	g.seed = hash([int(o.seed), "votos", int(mine.get("uid", 0))])
	var n := 60 + g.randi() % 60
	for i in n:
		var ws := []
		var sum := 0.0
		for r in rows:
			sum += exp(float(r.score) / 13.0) * g.randf_range(0.3, 1.7)
			ws.append(sum)
		var x := g.randf() * sum
		for k in rows.size():
			if x <= ws[k]:
				rows[k].votes += 1
				break
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.votes > b.votes or a.votes == b.votes and a.score > b.score)
	return rows


## Cierra el concurso y paga. Una vez por quedada.
static func enter(o: Dictionary, list: Array, mine: Dictionary) -> Dictionary:
	if done(o, "concurso") or mine.is_empty(): return {}
	var rows := contest(o, list, mine)
	var pos := 0
	for i in rows.size(): if rows[i].you: pos = i
	var r := {"rows": rows, "pos": pos, "money": 0, "xp": 10, "fame": 4, "notes": []}
	if pos < 3:
		r.money = int(roundf(PRIZE[pos] * (1.0 + 0.15 * fame_level()) * (4.0 if o.theme == "leyendas" else 1.0) / 50.0) * 50.0)
		r.xp = PRIZE_XP[pos]
		r.fame = PRIZE_FAME[pos]
	mark(o, "concurso")
	var s := _edit(o)
	s.last = {"key": o.key, "rows": rows.slice(0, 6), "me": rows[pos], "pos": pos, "money": r.money, "fame": r.fame}
	if pos == 0: _count(o, "wins")
	_reward(o, r, Loc.t("Concurso: ") + title(o))
	return r


static func _reward(o: Dictionary, r: Dictionary, what: String) -> void:
	if r.money > 0: Career.earn(r.money, what)
	r.up = add_fame(o, r.fame)
	if r.up > 0:
		var gift: int = [0, 2000, 6000, 15000, 50000][r.up]
		Career.earn(gift, Loc.t("Fama: ") + FAME[r.up][0])
		r.notes.append([Loc.f("Ahora eres: %s", FAME[r.up][0]), gift])
	r.notes += Career.add_xp(r.xp)
	r.notes += Career.check_achievements()
	SaveGame.save_game()


# --- Piques ----------------------------------------------------------------------------------------------------------------------
static func duel_prize(w: Dictionary, me: VehicleSpec) -> int:
	var t := Perf.tuned(w.car.id, tune_of(w.car))
	var k := clampf(t.power_to_weight() / maxf(20.0, me.power_to_weight()), 0.4, 2.2)
	return int(roundf(float(DUEL[VehicleSpec.class_of(Engines.base_of(w.car).index)]) * k / 50.0) * 50.0)


static func duel_done(o: Dictionary, w: Dictionary, won: bool, prize_: int) -> Dictionary:
	var r := {"money": 0, "xp": 15, "fame": 0, "notes": []}
	if done(o, "pique%d" % w.seed): return {}      # la revancha es por gusto
	mark(o, "pique%d" % w.seed)
	r.fame = 12 if won else 2
	if won:
		r.money = prize_
		r.xp = 45
		_count(o, "duels")
	_reward(o, r, Loc.t("Pique con ") + String(w.who).get_slice(" ", 0))
	return r
