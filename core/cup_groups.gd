class_name CupGroups
extends RefCounted
## Copas por grupos de coches: monomarca (todos con el mismo modelo y la misma preparación), de una casa y por caballos.
## Aquí solo están los grupos; el calendario sale de la semilla de cada copa y las reglas comunes siguen en Cups.

## modelo, nombre, descripción, neumático de la copa, rivales, rondas, premio
const MAKE := [
	["solenne_pico", "Copa Pico", "88 caballos, el mismo coche para todos y ni una excusa. La escuela de media parrilla.", "Deportivo", 7, 3, 5500],
	["hoshiro_koi", "Copa Koi", "Kei de 63 caballos con tracción trasera: se gana por fuera y se pierde por dentro.", "Deportivo", 7, 3, 7500],
	["brennard_lark", "Trofeo Lark", "Clásicos de 1966 idénticos hasta en el volante de madera.", "Clásico", 7, 3, 9000],
	["solenne_rivage", "Copa Rivage", "El compacto de los ochenta que se levanta de una rueda en cada curva.", "Deportivo", 7, 3, 9000],
	["hoshiro_aoi", "Copa Aoi", "Descapotables ligeros, sin techo y sin contacto… en teoría.", "Semislick", 9, 4, 14000],
	["kessin_r30", "Trofeo R30", "Biplazas de 1999: motor delante, tracción detrás y 193 caballos bien aprovechados.", "Semislick", 7, 4, 15000],
	["haneul_nari", "Copa Nari", "Tracción delantera y 204 caballos: parrilla apretada y mucho roce.", "Semislick", 9, 4, 16000],
	["hoshiro_kanna", "Copa Kanna RS", "El pequeño de cuatro ruedas motrices, todos de serie y todos a fondo.", "Semislick", 9, 4, 20000],
	["hoshiro_sori", "Copa Sori", "Propulsión, atmosférico y peso justo. Gana quien mejor conduce, y ya está.", "Semislick", 9, 4, 20000],
	["kessin_130h", "Trofeo 130", "Compactos de tres puertas con reglamento cerrado.", "Semislick", 9, 4, 19000],
	["kessin_340c", "Copa 340", "Coupés de 374 caballos con slicks. Aquí ya se frena de verdad.", "Slick", 9, 5, 38000],
	["dunmore_talon", "Desafío Talon", "Ocho cilindros, motor central y mucho ruido.", "Slick", 9, 5, 52000],
	["kessin_k90s", "Supercopa K90", "Motor detrás del eje y once rivales que se lo saben de memoria.", "Slick", 11, 5, 60000],
	["tarvos_vento", "Desafío Vento", "640 caballos por cabeza. La copa que se corre los domingos por la tarde.", "Slick", 9, 5, 90000],
	["kessin_k90_gt3", "Copa de las Naciones GT3", "El mismo coche de carreras para todos. Solo queda el piloto.", "Slick", 11, 5, 150000],
]
## clave, casa, nombre, descripción, CV mínimos y máximos, rivales, rondas, premio
const BRAND := [
	["solenne_pop", "Solenne", "Copa Solenne Popular", "Lo que se ve en cualquier aparcamiento, pero sin levantar el pie.", 80, 160, 6, 3, 9000],
	["hoshiro_kei", "Hoshiro", "Hoshiro Mini", "Los tres kei de la casa: ninguno pasa de 64 caballos.", 30, 64, 5, 3, 6500],
	["norrland_ret", "Norrland", "Trofeo Norrland de Antaño", "Los suecos de toda la vida, cuadrados y tozudos.", 50, 170, 5, 3, 8500],
	["brennard_brit", "Brennard", "Copa Brennard Ligera", "Hasta 240 caballos y ni un gramo de más.", 70, 240, 7, 4, 17000],
	["arrizu_casa", "Arrizu", "Trofeo Arrizu", "Del clásico al eléctrico: la casa entera en la misma parrilla.", 200, 450, 5, 3, 24000],
	["hoshiro_sport", "Hoshiro", "Hoshiro Sport", "Deportivos de la casa entre 180 y 340 caballos: de tres puertas, coupés y familiares.", 180, 340, 9, 4, 28000],
	["haneul_n", "Haneul", "Copa Haneul", "La marca joven, de 200 a 370 caballos.", 200, 370, 6, 3, 22000],
	["kessin_club", "Kessin", "Kessin Club", "Entre 190 y 280 caballos, de 1955 a 2007.", 190, 280, 7, 4, 26000],
	["kessin_auto", "Kessin", "Trofeo Kessin Autobahn", "De 350 a 520 caballos con el maletero todavía en su sitio.", 350, 520, 9, 5, 56000],
	["dunmore_v8", "Dunmore", "Dunmore V8", "Ocho cilindros en uve, de 340 a 500 caballos. Las curvas son un trámite.", 340, 500, 9, 5, 46000],
	["brennard_gt", "Brennard", "Brennard Gran Turismo", "Más de 500 caballos y tapicería de cuero.", 500, 650, 7, 5, 70000],
	["tarvos_corsa", "Tarvos", "Tarvos Corsa", "Motor central, mucho rojo y de 450 a 720 caballos.", 450, 720, 9, 5, 98000],
]
## clave, nombre, descripción, CV mínimos y máximos, rivales, rondas, premio
const POWER := [
	["cv70", "Copa 70 CV", "Coches de menos de 70 caballos: aquí la inercia es un tesoro.", 20, 70, 7, 3, 5000],
	["cv110", "Copa 110 CV", "Utilitarios y clásicos menudos. Nadie se escapa.", 71, 110, 7, 3, 7500],
	["cv170", "Copa 170 CV", "Compactos con ganas y berlinas con prisa.", 111, 170, 7, 4, 13000],
	["cv250", "Copa 250 CV", "El punto justo: potencia de sobra y frenos de menos.", 171, 250, 9, 4, 22000],
	["cv350", "Copa 350 CV", "Deportivos de verdad con matrícula de calle.", 251, 350, 9, 4, 32000],
	["cv480", "Copa 480 CV", "Todo lo que hay entre un buen deportivo y un superdeportivo.", 351, 480, 9, 5, 52000],
	["cv650", "Copa 650 CV", "Berlinas, coupés y superdeportivos con más motor que sensatez.", 481, 650, 11, 5, 80000],
	["cvmax", "Copa Sin Tregua", "De 651 caballos para arriba, de calle y sin límite.", 651, 1500, 9, 5, 170000],
]
const SECTIONS := [["make", "UN SOLO MODELO · TODOS IGUALES"], ["brand", "UNA SOLA CASA"], ["power", "POR CABALLOS"]]
## Coches de competición: en las copas de calle no entran
const RACE := ["Monoplaza", "Monoplaza clásico", "Prototipo", "Prototipo de montaña", "GT3", "GT de carreras", "Turismo de carreras", "Stock car", "Time attack", "Track day", "Clásico de carreras", "Rally", "Rallycross", "Camión de raid", "Hot rod"]
static var _l := []


static func all() -> Array:
	if not _l.is_empty(): return _l
	for q in MAKE:
		var sp := VehicleSpec.peek(q[0])
		_l.append({"id": "modelo_" + q[0], "kind": "group", "group": "make", "name": q[1], "about": q[2], "limit": 999, "filter": {"model": q[0]}, "tyre": q[3], "rivals": q[4], "prize": q[6], "rounds": _rounds(q[0], sp.index, q[5])})
	for q in BRAND:
		_l.append({"id": "casa_" + q[0], "kind": "group", "group": "brand", "name": q[2], "about": q[3], "limit": 999, "filter": {"brand": [q[1]], "cv": [q[4], q[5]], "street": true}, "match": true, "rivals": q[6], "prize": q[8], "rounds": _rounds(q[0], _mid(q[4], q[5], q[1]), q[7])})
	for q in POWER:
		_l.append({"id": "cv_" + q[0], "kind": "group", "group": "power", "name": q[1], "about": q[2], "limit": 999, "filter": {"cv": [q[3], q[4]], "street": true}, "match": true, "rivals": q[5], "prize": q[7], "rounds": _rounds(q[0], _mid(q[3], q[4], ""), q[6])})
	return _l


static func of(g: String) -> Array: return all().filter(func(d: Dictionary) -> bool: return d.group == g)


static func _mid(lo: int, hi: int, brand: String) -> int:
	var s := 0
	var n := 0
	for id in VehicleSpec.list_ids():
		var sp := VehicleSpec.peek(id)
		var p := cv(sp)
		if p < lo or p > hi or sp.category in RACE or (brand != "" and sp.manufacturer != brand): continue
		s += sp.index
		n += 1
	return s / maxi(n, 1)


static var _cv := {}
## Caballos sin preparar (con el motor que lleve), redondeados como en la ficha
static func cv(sp: VehicleSpec) -> int:
	var k := sp.id + sp.swapped
	if not _cv.has(k): _cv[k] = roundi(sp.peak_power().x)
	return _cv[k]


## Calendario: circuitos distintos, con vueltas para unos cuatro o cinco minutos y como mucho una cita con lluvia
static func _rounds(key: String, ix: int, n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("copa-" + key)
	var ids := Circuits.all().map(func(t: Dictionary) -> String: return t.id)
	if ix < 330: ids = ids.filter(func(t: String) -> bool: return not t in ["landas", "desierto"])      # con poca potencia, esas rectas no acaban nunca
	GridBuilder._shuffle(ids, rng)
	var wet := rng.randi_range(1, n) if n > 3 or rng.randf() < 0.5 else 0
	var out := []
	for i in n:
		var t := Circuits.info(ids[i % ids.size()])
		var lap := float(t.ref) / 110.0 * VehicleSpec.lap_from(ix)
		var laps := clampi(roundi((200.0 + 25.0 * n) / lap), 2, 10)
		out.append([t.id, laps, [2, 3, 2][rng.randi() % 3] if i == wet and i > 0 else [0, 0, 1, 0][rng.randi() % 4], [10.0, 12.5, 16.0, 18.5, 20.5][(i + rng.randi() % 2) % 5], 0.0])
	return out


## Preparación única de una copa monomarca: neumáticos de la organización (de lluvia si llueve) y todo lo demás de serie
static func same(d: Dictionary, weather: int) -> Dictionary:
	return {"compound": ("Moto lluvia" if d.get("bike", false) else "Lluvia") if weather in [2, 3] and VehicleSpec.tyre(d.tyre)[6] < 0.9 else String(d.tyre)}
