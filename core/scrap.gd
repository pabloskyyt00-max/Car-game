class_name Scrap
extends RefCounted
## Desguace y restauración: lotes que cambian cada 5 minutos, averías según la historia de cada coche, piezas, grúa, diagnosis, ITV y venta.
## Todo son funciones sobre SaveGame.data.scrap, sin gráficos, para poder probarlas solas.
const PERIOD := 300              ## segundos que dura cada tanda del desguace
const LOTS := 8
const ST_NONE := 0               ## la pieza falta
const ST_ON := 1                 ## montada
const ST_OFF := 2                ## desmontada, en la bandeja del taller
const C := 0                     ## campos de una pieza: estado de conservación, situación, calidad, si se conoce su estado
const M := 1
const Q := 2
const K := 3
const TOOLS := {
	"lavadora": ["Hidrolimpiadora", 320, "Lavas el doble de ancho"], "lijadora": ["Lijadora roto-orbital", 380, "Lijas el doble de ancho y levantas antes el óxido"],
	"compresimetro": ["Compresímetro", 450, "Mide cada cilindro: descubre pistones, válvulas y junta de culata sin desmontar"], "impacto": ["Llave de impacto", 900, "Los tornillos salen y entran tres veces más deprisa"],
	"soldadora": ["Soldadora MIG", 1100, "Sueldas tú la chapa picada en lugar de pagar al chapista"], "escaner": ["Escáner de diagnosis", 1200, "Lee la electrónica: centralita, inyección, cables, bomba de combustible y batería"],
	"banco": ["Banco de potencia", 3500, "Mide la potencia real del coche en el taller"], "bancada": ["Bancada de enderezado", 4500, "Enderezas tú los golpes fuertes del chasis"],
	"cabina": ["Cabina de pintura", 6000, "Pistola el doble de ancha y acabado perfecto, sin motas"],
}
const BAYS := [0, 8000, 20000, 45000]      ## precio de cada plaza del taller
## Historias: nombre, cuánto suele tocar, texto
const STORIES := {
	"abandonado": ["Abandonado", 20, "Llevaba %d años en un solar. El óxido se lo ha ido comiendo y no hay goma que no esté cuarteada."],
	"inundado": ["Inundado", 10, "Estuvo %d días bajo el agua en una riada. Por fuera engaña; por dentro huele a barro."],
	"frontal": ["Golpe frontal", 14, "Se fue recto contra un muro. El morro está hecho un acordeón."],
	"trasero": ["Alcance trasero", 9, "Le dieron por detrás parado en un semáforo. El motor ni se enteró."],
	"vuelco": ["Vuelco", 7, "Dio la vuelta entera en una cuneta. No queda un cristal sano."],
	"gripado": ["Motor gripado", 13, "Lo llevaron sin aceite hasta que se paró para siempre. La carrocería está bastante bien."],
	"correa": ["Distribución rota", 9, "Se rompió la distribución en marcha y las válvulas chocaron con los pistones."],
	"desvalijado": ["Desvalijado", 11, "Lo robaron y lo dejaron en los huesos. Lo que falta, falta."],
	"quemado": ["Quemado", 6, "Un cortocircuito prendió el vano motor. Los bomberos llegaron a medias."],
	"kilometros": ["Mucho uso", 10, "Más de %d.000 km de reparto. No hay nada roto del todo, pero todo está cansado."],
	"proyecto": ["Proyecto a medias", 9, "Alguien empezó a restaurarlo, desmontó medio motor y se cansó. Las piezas que quedan van en cajas."],
	"carreras": ["Ex-carreras", 5, "Corrió hasta que se quedó sin dinero. Muy castigado, pero lleva piezas de competición."],
	"granero": ["Hallazgo de granero", 3, "Apareció bajo una lona, con %d años de polvo y casi sin kilómetros. Esto no se ve todos los días."],
}
const PLACES := ["Valdoria", "Puerto Calima", "el polígono de Las Forjas", "Sierra Alta", "la costa norte", "un pueblo del interior", "el depósito municipal", "la autovía"]
static var clock_offset := 0      ## solo para las pruebas: adelanta el reloj


static func now() -> int:
	return int(Time.get_unix_time_from_system()) + clock_offset


static func defaults() -> Dictionary:
	return {"projects": [], "inv": [], "tools": [], "bays": 1, "slot": 0, "taken": {}, "haggle": {}, "seen": {}, "kept": {}, "next": 1, "sel": 0, "done": 0, "profit": 0, "sold": 0, "best": 0, "stories": []}


static func data() -> Dictionary:
	var d: Dictionary = SaveGame.data.get("scrap", {})
	if d.is_empty() or not d.has("projects"):
		var n := defaults()
		for k in d: n[k] = d[k]
		SaveGame.data.scrap = n
		return n
	var b := defaults()
	for k in b: if not d.has(k): d[k] = b[k]
	if not is_same(_fine, d) and Packs.has("taller"):      # en el navegador, el despiece llega con el taller
		_fine = d
		heal(d)
	return d


static var _fine := {}


## Coches que el desguace armaba antes con el motor de otro tipo: a los proyectos empezados se les ponen las piezas que les tocan
static func heal(d: Dictionary) -> void:
	if not d.get("projects") is Array: return
	for p in d.projects:
		if not p is Dictionary or not p.get("parts") is Dictionary or not VehicleSpec.list_ids().has(str(p.get("id", ""))) or VehicleSpec.peek(p.id).is_electric(): continue
		var P: Dictionary = p.parts
		var want := CarParts.motor(VehicleSpec.peek(p.id))
		var have := P.keys().filter(func(k: String) -> bool: return CarParts.ENGINE.has(CarParts.split(k)[0]))
		var c := 0.0
		for k in have: c += float(P[k][C]) / have.size()
		for k in have: if not k in want: P.erase(k)
		for k: String in want:
			if P.has(k): continue
			var like: String = CarParts.split(k)[0] + "_1"
			P[k] = (P[like] as Array).duplicate() if P.has(like) else [snappedf(c, 0.01), ST_ON, CarParts.ORIG, 0]
	if d.get("inv") is Array: d.inv = (d.inv as Array).filter(func(x: Dictionary) -> bool:
		return not CarParts.ENGINE.has(CarParts.split(x.k)[0]) or VehicleSpec.peek(x.id).is_electric() or x.k in CarParts.motor(VehicleSpec.peek(x.id)))


static func has_tool(t: String) -> bool:
	return t in data().tools


static func buy_tool(t: String) -> bool:
	if has_tool(t) or not TOOLS.has(t) or not Career.spend_extra(TOOLS[t][1], Loc.t("Herramienta: ") + TOOLS[t][0]): return false
	data().tools.append(t)
	SaveGame.save_game()
	return true


static func bay_price() -> int:
	var n := int(data().bays)
	return BAYS[n] if n < BAYS.size() else -1


static func buy_bay() -> bool:
	if bay_price() < 0 or not Career.spend_extra(bay_price(), "Plaza de taller"): return false
	data().bays = int(data().bays) + 1
	SaveGame.save_game()
	return true


# --- Desguace ------------------------------------------------------------------------------------
static func slot() -> int:
	return now() / PERIOD


static func seconds_left() -> int:
	return PERIOD - now() % PERIOD


## Al cambiar la tanda se olvidan regateos e inspecciones de la anterior
static func _roll() -> void:
	var d := data()
	if int(d.slot) == slot(): return
	d.slot = slot()
	d.taken = {}
	d.haggle = {}
	d.seen = {}


static func lot_seed(i: int, s := -1) -> int:
	return hash("lote %d %d" % [slot() if s < 0 else s, i]) & 0x7FFFFFFF


static var _lots := {}
static var _lots_slot := -1

## Lotes de la tanda actual. Los ya comprados salen como null.
static func lots() -> Array:
	_roll()
	if _lots_slot != slot():
		_lots = {}
		_lots_slot = slot()
	var used := []
	for i in LOTS:
		if not _lots.has(i): _lots[i] = make(lot_seed(i), i, used)
		used.append(_lots[i].id)
	var r := []
	for i in LOTS: r.append(null if data().taken.has(str(i)) else _lots[i])
	return r


## Coches del catálogo por tramos de precio
static func _tier(t: int) -> Array:
	var lim: Array = [[0, 24000], [0, 34000], [24000, 62000], [50000, 130000], [90000, 270000], [200000, 1 << 40]][t]
	return DealerPages.catalogue().filter(func(s: VehicleSpec) -> bool: return s.scrappable() and s.price >= lim[0] and s.price < lim[1]).map(func(s: VehicleSpec) -> String: return s.id)


## Crea un coche de desguace completo a partir de una semilla: siempre sale el mismo.
static func make(sd: int, i := 0, avoid := [], force_id := "", force_story := "") -> Dictionary:
	var g := RandomNumberGenerator.new()
	g.seed = sd
	var pool: Array = _tier([0, 1, 1, 2, 2, 3, 4, 5][i % 8])
	var id: String = pool[g.randi() % pool.size()]
	for q in 6: if id in avoid: id = pool[g.randi() % pool.size()]
	if force_id != "": id = force_id
	var sp := VehicleSpec.load_id(id)
	var story := ""
	var tot := 0
	for s in STORIES: tot += STORIES[s][1]
	var r := g.randi() % tot
	for s in STORIES:
		r -= STORIES[s][1]
		if r < 0:
			story = s
			break
	if force_story != "": story = force_story
	if sp.is_electric() and story in ["correa", "gripado"]: story = "inundado"
	var yrs := g.randi_range(4, 22)
	var tx: String = STORIES[story][2]
	if "%d" in tx: tx = tx % (g.randi_range(2, 9) if story == "inundado" else (g.randi_range(280, 640) if story == "kilometros" else (g.randi_range(18, 45) if story == "granero" else yrs)))
	var p := {"uid": 0, "seed": sd, "id": id, "story": story, "text": tx, "place": PLACES[g.randi() % PLACES.size()], "dist": g.randi_range(6, 140), "km": float(g.randi_range(2, 9) * 1000 if story == "granero" else (g.randi_range(280, 640) * 1000 if story == "kilometros" else g.randi_range(45, 260) * 1000)),
		"old_paint": sp.default_paint if g.randf() < 0.4 else g.randi() % CarVisual.PAINTS.size(), "paint": 0, "parts": {}, "body": {}, "engine": "coche", "paid": 0, "spent": 0, "where": "yard", "eta": 0, "itv": false, "finds": {}, "aligned": true}
	p.paint = p.old_paint
	_break(p, g)
	p.ask = ask(p, g)
	return p


## Reparte averías según la historia
static func _break(p: Dictionary, g: RandomNumberGenerator) -> void:
	var defs := CarParts.of(p.id)
	var s: String = p.story
	var P: Dictionary = p.parts
	# conservación de partida: [motor, el resto]
	var base: Array = {"abandonado": [0.12, 0.66, 0.10, 0.62], "inundado": [0.18, 0.72, 0.15, 0.70], "frontal": [0.35, 0.86, 0.22, 0.80], "trasero": [0.42, 0.88, 0.25, 0.80], "vuelco": [0.38, 0.85, 0.20, 0.76], "gripado": [0.15, 0.62, 0.35, 0.85], "correa": [0.22, 0.72, 0.32, 0.84],
		"desvalijado": [0.25, 0.80, 0.18, 0.76], "quemado": [0.14, 0.66, 0.20, 0.76], "kilometros": [0.28, 0.62, 0.24, 0.62], "proyecto": [0.18, 0.74, 0.18, 0.78], "carreras": [0.30, 0.74, 0.22, 0.72], "granero": [0.46, 0.94, 0.48, 0.96]}[s]
	for k in defs:
		var o := 0 if defs[k].eng else 2
		P[k] = [snappedf(g.randf_range(base[o], base[o + 1]), 0.01), ST_ON, CarParts.ORIG, 1 if defs[k].st in ["chapa", "interior"] or k.begins_with("llanta") or k.begins_with("neum") else 0]
		if defs[k].has("zone"): P[k][C] = snappedf(g.randf_range(0.55, 0.9), 0.01)
		if CarParts.split(k)[0] in ["bloque", "ciguenal", "caja", "estator", "modulo"]: P[k][C] = snappedf(minf(0.95, P[k][C] + 0.18), 0.01)      # lo gordo aguanta más
	# claves que empiezan por alguna de las raíces
	var all := func(roots: Array) -> Array: return P.keys().filter(func(k: String) -> bool: return roots.any(func(q: String) -> bool: return k == q or k.begins_with(q + "_")))
	var hurt := func(roots: Array, a: float, b: float, prob := 1.0) -> void:
		for k in all.call(roots): if g.randf() < prob: P[k][C] = snappedf(minf(P[k][C], g.randf_range(a, b)), 0.01)
	var lose := func(roots: Array, prob := 1.0) -> void:
		for k in all.call(roots):
			if g.randf() < prob:
				P[k][M] = ST_NONE
				P[k][C] = 0.0
				P[k][K] = 1
	var b := {"dents": [], "crush": [0.0, 0.0, 0.0, 0.0], "roof": 0.0, "zr": [], "zh": [], "zb": {}, "age": g.randf_range(0.25, 0.6), "grime": [0.12, 0.10, 0.075, g.randf_range(0.55, 0.85)], "moss": 0.0, "burn": [0, 0, 0, 0], "mask": "", "cov": {}, "pay": {}, "pro": {}}
	for i in 16:
		b.zr.append(g.randf_range(0.0, 0.16))
		b.zh.append(0.0)
	p.body = b
	var zones: Array = CarParts.of(p.id).values().filter(func(x: Dictionary) -> bool: return x.has("zone")).map(func(x: Dictionary) -> int: return x.zone)
	var dent := func(zs: Array, n: int, r0: float, r1: float) -> void:
		var zm := ZoneMap.load_id(p.id)
		zs = zs.filter(func(z: int) -> bool: return z in zones)
		for i in n:
			if b.dents.size() >= 22 or zs.is_empty(): return
			var z: int = zs[g.randi() % zs.size()]
			var q := zm.pick(g, z)
			if q.is_empty(): continue
			var rad := g.randf_range(r0, r1)
			var h := rad * g.randf_range(0.16, 0.30)
			var v: Vector3 = q[0]
			var d: Vector3 = q[1] * h
			b.dents.append([snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001), snappedf(rad, 0.001), snappedf(d.x, 0.001), snappedf(d.y, 0.001), snappedf(d.z, 0.001), snappedf(g.randf(), 0.01), z])
	var rust := func(a: float, c: float, holes: float) -> void:
		for i in range(1, 15):
			b.zr[i] = snappedf(g.randf_range(a, c), 0.01)
			if g.randf() < holes and i in [5, 6, 7, 8, 9, 10, 11, 12, 14]: b.zh[i] = snappedf(g.randf_range(0.35, 1.0), 0.01)
	var mz: float = p.get("mz", 0.0)
	mz = float(VehicleSpec.peek(p.id).vis.get("engine_z", -1.2))
	match s:
		"abandonado":
			rust.call(0.30, 0.85, 0.35)
			b.moss = g.randf_range(0.5, 1.0)
			b.grime = [0.10, 0.09, 0.06, g.randf_range(0.80, 1.0)]
			b.age = g.randf_range(0.6, 1.0)
			hurt.call(["bateria", "neum", "bomba_comb", "correa", "bujias", "bomba_agua"], 0.0, 0.18)
			hurt.call(["pinza", "disco", "pastilla", "linea", "servofreno", "deposito", "carburador", "inyeccion"], 0.05, 0.35)
			hurt.call(["piston", "sellos", "cojinetes", "valvulas", "junta"], 0.10, 0.45, 0.45)
			hurt.call(["asiento", "moqueta", "guarnecido", "cuadro"], 0.10, 0.45)
			lose.call(["faro", "piloto", "ventana", "bateria"], 0.18)
			dent.call(zones, g.randi_range(3, 8), 0.10, 0.24)
		"inundado":
			rust.call(0.08, 0.30, 0.05)
			b.grime = [0.20, 0.145, 0.085, g.randf_range(0.85, 1.0)]
			hurt.call(["centralita", "mazo", "bateria", "alternador", "arranque", "inversor", "cargador", "modulo"], 0.0, 0.16)
			hurt.call(["asiento", "moqueta", "guarnecido", "cuadro", "cinturones"], 0.0, 0.25)
			hurt.call(["cojinetes", "piston", "sellos", "bomba_aceite", "filtro_aire", "bomba_comb", "buje", "estator", "rodamientos"], 0.05, 0.40, 0.75)
			hurt.call(["turbo", "caja", "diferencial", "embrague"], 0.15, 0.5, 0.5)
			dent.call(zones, g.randi_range(0, 3), 0.08, 0.16)
		"frontal":
			var lat := g.randf_range(-0.9, 0.9)
			b.crush = [snappedf(g.randf_range(0.45, 1.0), 0.01), snappedf(lat, 0.01), 0.0, 0.0]
			rust.call(0.0, 0.14, 0.0)
			hurt.call(["z1", "z3", "radiador", "faro"], 0.0, 0.15)
			hurt.call(["z5"], 0.05, 0.4 if lat < 0.4 else 0.8)
			hurt.call(["z6"], 0.05, 0.4 if lat > -0.4 else 0.8)
			hurt.call(["parabrisas"], 0.0, 0.2, 0.7)
			hurt.call(["direccion", "bateria", "filtro_aire", "asiento_i", "aro", "cuadro"], 0.05, 0.45, 0.6)
			hurt.call(["amort_di", "brazo_di", "llanta_di", "neum_di"] if lat < 0 else ["amort_dd", "brazo_dd", "llanta_dd", "neum_dd"], 0.0, 0.3)
			if mz < 0.0: hurt.call(["alternador", "polea", "correa", "bomba_agua", "tapa_dist", "admision", "turbo"], 0.05, 0.4, 0.6)
			lose.call(["faro", "z1"], 0.35)
			dent.call([1, 3, 5, 6, 7, 8], g.randi_range(5, 10), 0.10, 0.26)
		"trasero":
			b.crush = [0.0, 0.0, snappedf(g.randf_range(0.45, 1.0), 0.01), snappedf(g.randf_range(-0.8, 0.8), 0.01)]
			rust.call(0.0, 0.16, 0.0)
			hurt.call(["z2", "z4", "piloto", "linea"], 0.0, 0.18)
			hurt.call(["luneta", "deposito", "asiento_t"], 0.0, 0.35, 0.65)
			hurt.call(["z11", "z12"], 0.3, 0.6)
			if mz > 0.0: hurt.call(["escape", "turbo", "caja", "culata", "admision"], 0.05, 0.4, 0.6)
			hurt.call(["amort_ti", "amort_td", "brazo_ti", "brazo_td", "diferencial"], 0.05, 0.4, 0.5)
			lose.call(["piloto", "z2"], 0.4)
			dent.call([2, 4, 11, 12, 9, 10], g.randi_range(5, 10), 0.10, 0.26)
		"vuelco":
			b.roof = snappedf(g.randf_range(0.5, 1.0), 0.01)
			rust.call(0.0, 0.18, 0.0)
			hurt.call(["parabrisas", "luneta", "ventana", "faro", "piloto"], 0.0, 0.15)
			lose.call(["luneta", "ventana"], 0.4)
			hurt.call(["llanta", "neum", "amort", "brazo"], 0.05, 0.5, 0.5)
			hurt.call(["guarnecido", "direccion", "asiento_i"], 0.1, 0.5)
			b.grime[3] = 0.85
			dent.call(zones, g.randi_range(12, 18), 0.10, 0.28)
		"gripado":
			rust.call(0.02, 0.28, 0.08)
			hurt.call(["ciguenal", "cojinetes", "bomba_aceite", "excentrica", "rotor", "sellos"], 0.0, 0.10)
			hurt.call(["piston"], 0.0, 0.22, 0.7)
			hurt.call(["bloque", "arboles", "turbo", "carcasa"], 0.10, 0.42, 0.75)
			hurt.call(["filtro_aceite", "carter"], 0.0, 0.3)
			dent.call(zones, g.randi_range(0, 4), 0.07, 0.15)
		"correa":
			rust.call(0.02, 0.26, 0.06)
			hurt.call(["distribucion"], 0.0, 0.03)
			hurt.call(["valvulas"], 0.0, 0.12)
			hurt.call(["piston"], 0.05, 0.4, 0.6)
			hurt.call(["culata", "tapa_dist"], 0.15, 0.45, 0.7)
			hurt.call(["sellos", "rotor"], 0.0, 0.2)
			dent.call(zones, g.randi_range(0, 4), 0.07, 0.15)
		"desvalijado":
			rust.call(0.05, 0.40, 0.12)
			lose.call(["llanta", "neum"], 0.75)
			lose.call(["asiento", "aro", "cuadro", "bateria", "centralita", "faro", "piloto", "turbo", "catalizador"], 0.62)
			lose.call(["alternador", "arranque", "admision", "inyeccion", "carburador", "bujias", "radiador", "pinza", "disco", "inversor", "modulo"], 0.32)
			lose.call(["z1", "z2", "z3", "z4", "z7", "z8", "z9", "z10"], 0.30)
			hurt.call(["ventana", "parabrisas", "mazo"], 0.0, 0.3, 0.6)
			b.grime[3] = 0.85
			dent.call(zones, g.randi_range(1, 5), 0.08, 0.18)
		"quemado":
			rust.call(0.04, 0.22, 0.0)
			var fz := mz
			b.burn = [0.0, 0.62, snappedf(fz, 0.01), snappedf(g.randf_range(1.15, 1.75), 0.01)]
			for i in ([1, 3, 5, 6] if fz < 0.0 else [2, 4, 11, 12]): b.zr[i] = snappedf(g.randf_range(0.4, 0.8), 0.01)
			hurt.call(["mazo", "centralita", "bateria", "correa", "filtro_aire", "inyeccion", "carburador", "bujias", "servofreno", "inversor", "cargador"], 0.0, 0.08)
			hurt.call(["radiador", "admision", "alternador", "arranque", "turbo", "tapa", "bomba_agua", "bomba_comb"], 0.0, 0.3)
			hurt.call(["junta", "culata", "z3" if fz < 0.0 else "z4", "cuadro", "parabrisas" if fz < 0.0 else "luneta"], 0.05, 0.35)
			hurt.call(["faro"] if fz < 0.0 else ["piloto"], 0.0, 0.2)
			hurt.call(["neum_di", "neum_dd"] if fz < 0.0 else ["neum_ti", "neum_td"], 0.0, 0.1)
		"kilometros":
			rust.call(0.08, 0.42, 0.16)
			b.age = g.randf_range(0.55, 0.95)
			hurt.call(["neum", "pastilla", "disco", "embrague", "amort", "bujias", "filtro_aire", "filtro_aceite", "correa", "bateria"], 0.05, 0.35)
			hurt.call(["piston", "sellos", "cojinetes", "distribucion", "turbo", "brazo", "buje", "caja", "asiento_i", "modulo"], 0.18, 0.50, 0.7)
			hurt.call(["catalizador", "linea"], 0.05, 0.4)
			dent.call(zones, g.randi_range(4, 11), 0.06, 0.15)
		"proyecto":
			rust.call(0.05, 0.45, 0.12)
			p.engine = "banco"
			var eng: Array = P.keys().filter(func(k: String) -> bool: return defs[k].eng)
			for k in eng: P[k][K] = 1
			# el motor viene abierto hasta cierto punto: lo de fuera, en cajas o perdido
			for k in eng:
				if CarParts.split(k)[0] in ["bloque", "ciguenal", "cojinetes", "carcasa", "lateral", "excentrica", "rotor", "estator", "caja", "volante", "embrague"]: continue
				P[k][M] = ST_OFF
				if g.randf() < 0.24:
					P[k][M] = ST_NONE
					P[k][C] = 0.0
			for k in CarParts.engine_out_needs(p.id): P[k][M] = ST_OFF
			hurt.call(["bateria", "junta", "correa", "neum"], 0.0, 0.2)
			lose.call(["asiento", "faro", "parabrisas"], 0.2)
			for i in range(1, 11): if g.randf() < 0.3: b.zb[str(i)] = [0.27, 0.275, 0.28, 1]
			dent.call(zones, g.randi_range(0, 4), 0.07, 0.16)
		"carreras":
			rust.call(0.0, 0.16, 0.0)
			hurt.call(["neum", "pastilla", "disco", "embrague", "caja"], 0.02, 0.35)
			hurt.call(["piston", "sellos", "valvulas", "cojinetes"], 0.15, 0.5, 0.6)
			lose.call(["asiento_d", "asiento_t", "moqueta", "guarnecido", "catalizador"], 0.7)
			for k in P: if defs[k].race and P[k][M] == ST_ON and g.randf() < 0.35: P[k] = [snappedf(g.randf_range(0.5, 0.9), 0.01), ST_ON, CarParts.RACE, 0]
			dent.call(zones, g.randi_range(5, 12), 0.08, 0.20)
		"granero":
			rust.call(0.0, 0.22, 0.04)
			b.grime = [0.27, 0.25, 0.21, g.randf_range(0.85, 1.0)]
			b.age = g.randf_range(0.15, 0.4)
			hurt.call(["bateria", "neum", "correa", "bomba_comb"], 0.0, 0.12)
			hurt.call(["deposito", "pinza", "carburador", "inyeccion", "bomba_agua", "junta"], 0.15, 0.5, 0.7)
	# en todos: alguna avería suelta más, y el desgaste de la chapa
	for i in g.randi_range(1, 4):
		var k: String = P.keys()[g.randi() % P.size()]
		if P[k][M] == ST_ON and not k.begins_with("z"): P[k][C] = snappedf(minf(P[k][C], g.randf_range(0.05, 0.45)), 0.01)
	for d in b.dents:
		var k := "z%d" % int(d[8])
		if P.has(k) and P[k][M] == ST_ON: P[k][C] = snappedf(maxf(0.0, P[k][C] - float(d[3]) * 0.35), 0.01)
	# lo que falta de verdad en el aire: sin llanta no hay neumático, y nada puede seguir montado encima de lo que falta
	for k in P: if P[k][M] == ST_NONE: _drop_over(p, defs, k)
	p.aligned = b.crush[0] + b.crush[2] + b.roof < 0.05
	if g.randf() < 0.30:
		var w := [["monedas y un billete doblado", 40, 160], ["un reloj parado", 90, 380], ["una caja de herramientas antigua", 60, 240], ["el libro de mantenimiento original", 120, 420], ["una cinta de casete firmada", 50, 200]]
		var q: Array = w[g.randi() % w.size()]
		var at: String = ["asiento_i", "asiento_d", "moqueta"][g.randi() % 3]
		if P.has(at) and P[at][M] == ST_ON: p.finds[at] = [q[0], g.randi_range(q[1], q[2]) / 10 * 10]


## Si falta una pieza, las que iban montadas encima de ella no pueden estar puestas
static func _drop_over(p: Dictionary, defs: Dictionary, k: String) -> void:
	for x in defs[k].need:
		if p.parts[x][M] == ST_ON:
			p.parts[x][M] = ST_OFF
			_drop_over(p, defs, x)


# --- Dinero: lo que cuesta, lo que vale -------------------------------------------------------------
static func fix_cost(id: String, key: String, c: float) -> int:
	return CarParts._round(maxf(6.0, CarParts.price(id, key) * 0.34 * (1.0 - c) + 4.0))


## Conservación mínima para que un arreglo sea posible
static func can_fix(id: String, key: String, c: float) -> bool:
	return CarParts.of(id)[key].fix != "" and c >= 0.12 and c < 0.90


## Forma más barata de dejar una pieza en condiciones
static func _cheapest(p: Dictionary, k: String) -> int:
	var a: Array = p.parts[k]
	if a[M] != ST_NONE and a[C] >= 0.55: return 0
	var used := CarParts.price(p.id, k, CarParts.USED)
	if CarParts.split(k)[0] in ["neum", "bateria", "correa", "filtro_aceite", "filtro_aire", "junta", "pastilla"]: used = CarParts.price(p.id, k)
	return mini(used, fix_cost(p.id, k, a[C])) if a[M] != ST_NONE and can_fix(p.id, k, a[C]) else used


static func body_scale(id: String) -> float:
	return clampf(0.75 + VehicleSpec.peek(id).price / 160000.0, 0.8, 4.0)


## Material de cada paso de chapa en un panel: masilla, lijado, imprimación, pintura
static func step_cost(p: Dictionary, step: int) -> int:
	var t: float = [6.0, 11.0, 18.0, 34.0 * (0.6 + Career.paint_price(int(p.paint)) / 950.0)][step]
	return CarParts._round(t * body_scale(p.id))


static func pro_cost(p: Dictionary, z: int) -> int:
	var s := zone_state(p, z)
	var t: float = 3.2 * (step_cost(p, 1) + step_cost(p, 2) + step_cost(p, 3)) * (1.0 if s.todo else 0.0) + (45.0 * s.dents + 130.0 * s.hole) * body_scale(p.id)
	return CarParts._round(t)


## Lo que costaría, a ojo y haciéndolo uno mismo, dejar el coche listo
static func estimate(p: Dictionary) -> int:
	var t := 0
	for k in p.parts:
		if k.begins_with("z"):
			var z := int(k.substr(1))
			var a: Array = p.parts[k]
			if a[M] == ST_NONE or a[C] < 0.25 and z <= 10: t += CarParts.price(p.id, k, CarParts.USED)
			var s := zone_state(p, z)
			if s.todo: t += step_cost(p, 1) + step_cost(p, 2) + step_cost(p, 3)
			if s.hole > 0.0: t += pro_cost(p, z) if not has_tool("soldadora") else step_cost(p, 2)
			t += int(s.dents) * step_cost(p, 0)
		else: t += _cheapest(p, k)
	if not p.aligned: t += align_cost(p)
	return t


static func align_cost(p: Dictionary) -> int:
	return CarParts._round((220.0 + VehicleSpec.peek(p.id).price * 0.012) * clampf(float(p.body.crush[0]) + float(p.body.crush[2]) + float(p.body.roof), 0.3, 1.6))


## Precio de mercado de un coche restaurado con una calidad media q (0 a 1)
static func market(p: Dictionary, q: float) -> int:
	var v := float(VehicleSpec.peek(p.id).price)
	return CarParts._round(v * (0.30 + 0.60 * clampf(q, 0.0, 1.05)) * (1.12 if p.story == "granero" else 1.0) * (1.0 - 0.10 * clampf((float(p.km) - 60000.0) / 500000.0, 0.0, 1.0)))


## Media de todas las piezas, según lo que vale cada una
static func quality(p: Dictionary) -> float:
	var s := 0.0
	var w := 0.0
	var defs := CarParts.of(p.id)
	for k in p.parts:
		var d: Dictionary = defs[k]
		w += d.w
		if p.parts[k][M] != ST_ON: continue
		s += d.w * (zone_quality(p, d.zone) if d.has("zone") else minf(1.12, p.parts[k][C] * (1.10 if int(p.parts[k][Q]) == CarParts.RACE else 1.0)))
	return s / w


static func ask(p: Dictionary, g: RandomNumberGenerator) -> int:
	var v := float(VehicleSpec.peek(p.id).price)
	var e := float(estimate(p))
	var a := market(p, 0.76) - e * 1.10 - (v * 0.035 + 500.0)      # quien lo trabaja bien gana algo; el que compra a ciegas, no
	a *= g.randf_range(0.86, 1.10)
	return CarParts._round(clampf(a, v * 0.03 + 150.0, v * 0.5))


## Precio que pide ahora el desguace por un lote, ya regateado
static func lot_price(i: int) -> int:
	var h: Dictionary = data().haggle.get(str(i), {})
	return int(h.price) if h.has("price") else int(lots()[i].ask)


## Regateo: el vendedor tiene un mínimo que no dice y poca paciencia. Devuelve lo que contesta.
static func haggle(i: int, cut: float) -> Dictionary:
	var l: Variant = lots()[i]
	if l == null: return {"ok": false, "say": "Ese ya no está.", "end": true}
	var h: Dictionary = data().haggle.get(str(i), {"n": 0})
	if int(h.n) >= 3 or h.has("price"): return {"ok": false, "say": "No hay más que hablar.", "end": true}
	var g := RandomNumberGenerator.new()
	g.seed = int(l.seed) ^ 0x5A5A
	var floor_ := g.randf_range(0.76, 0.95) - (0.05 if data().seen.has(str(i)) else 0.0)
	h.n = int(h.n) + 1
	data().haggle[str(i)] = h
	if 1.0 - cut >= floor_:
		h.price = CarParts._round(int(l.ask) * (1.0 - cut))
		SaveGame.save_game()
		return {"ok": true, "say": ["Venga, trato hecho.", "Me estás robando… llévatelo.", "Hecho, pero te lo llevas hoy."][g.randi() % 3], "end": true}
	SaveGame.save_game()
	if int(h.n) >= 3: return {"ok": false, "say": "Mira, el precio es el que es. Lo tomas o lo dejas.", "end": true}
	return {"ok": false, "say": ["Con eso no pago ni la grúa.", "¿Tú has visto cómo está el hierro? Sube.", "Ni hablar. Prueba otra vez, que me pillas de buenas."][(int(h.n) + int(l.seed)) % 3], "end": false}


static func inspect_cost(l: Dictionary) -> int:
	return CarParts._round(40.0 + VehicleSpec.peek(l.id).price * 0.0022)


## Un mecánico mira el lote: se conoce el estado de todo lo que no se ve
static func inspect(i: int) -> bool:
	var l: Variant = lots()[i]
	if l == null or data().seen.has(str(i)) or not Career.spend_extra(inspect_cost(l), "Inspección en el desguace"): return false
	data().seen[str(i)] = 1
	reveal(l, func(_k: String) -> bool: return true)
	SaveGame.save_game()
	return true


static func reveal(p: Dictionary, f: Callable) -> Array:
	var r := []
	for k in p.parts:
		if int(p.parts[k][K]) == 0 and f.call(k):
			p.parts[k][K] = 1
			r.append(k)
	return r


## Los coches de los clientes tienen su propio sitio
static func bays_used() -> int:
	return data().projects.filter(func(p: Dictionary) -> bool: return not p.has("client")).size()


static func cannot_buy(i: int, tow: int) -> String:
	if bays_used() >= int(data().bays): return "No te queda plaza en el taller"
	var n := lot_price(i) + tow
	if Career.free_money() < n: return Loc.t("Te faltan ") + Career.fmt(n - Career.free_money())
	return ""


## Grúa: precio y segundos según la distancia
static func tow_cost(l: Dictionary, fast := false) -> int:
	var sp := VehicleSpec.load_id(l.id)
	return CarParts._round((38.0 + 1.15 * int(l.dist)) * clampf(sp.mass / 1400.0, 0.8, 1.7) * (2.2 if fast else 1.0))


static func tow_time(l: Dictionary) -> int:
	return 40 + int(l.dist)


## how: "grua", "urgente" o "rodando"
static func buy(i: int, how: String) -> int:
	var l: Variant = lots()[i]
	if l == null: return 0
	var extra := 25 if how == "rodando" else tow_cost(l, how == "urgente")
	if how == "rodando" and not can_drive_home(l): return 0
	if cannot_buy(i, extra) != "": return 0
	var n := lot_price(i)
	var nm := VehicleSpec.peek(l.id).display_name()
	if not Career.spend_extra(n + extra, Loc.f("Desguace: %s y %s", [nm, "gasolina" if how == "rodando" else "grúa"])): return 0
	data().taken[str(i)] = 1
	return _adopt(l, n, extra, how)


static func _adopt(l: Dictionary, n: int, extra: int, how: String) -> int:
	var d := data()
	var p: Dictionary = l.duplicate(true)
	p.uid = int(d.next)
	d.next = p.uid + 1
	p.paid = n
	p.spent = extra
	p.where = "camino" if how == "grua" else "llega"
	p.how = how
	p.eta = now() + (tow_time(l) if how == "grua" else 0)
	d.projects.append(p)
	d.sel = p.uid
	if not p.story in d.stories: d.stories.append(p.story)
	Career.check_achievements()
	SaveGame.save_game()
	return p.uid


## Reservar un lote: se paga una señal y no desaparece al cambiar la tanda
static func keep_cost(i: int) -> int:
	return CarParts._round(maxf(60.0, lot_price(i) * 0.06))


static func keep(i: int) -> bool:
	var l: Variant = lots()[i]
	if l == null or not data().kept.is_empty() or not Career.spend_extra(keep_cost(i), "Señal en el desguace"): return false
	data().kept = {"lot": l.duplicate(true), "price": lot_price(i) - keep_cost(i), "until": now() + 3600}
	data().taken[str(i)] = 1
	SaveGame.save_game()
	return true


static func kept() -> Dictionary:
	var k: Dictionary = data().kept
	if not k.is_empty() and int(k.until) < now():
		data().kept = {}
		return {}
	return k


static func buy_kept(how: String) -> int:
	var k := kept()
	if k.is_empty() or bays_used() >= int(data().bays): return 0
	if how == "rodando" and not can_drive_home(k.lot): return 0
	var extra := 25 if how == "rodando" else tow_cost(k.lot, how == "urgente")
	if not Career.spend_extra(int(k.price) + extra, Loc.t("Desguace: ") + VehicleSpec.peek(k.lot.id).display_name()): return 0
	data().kept = {}
	return _adopt(k.lot, int(k.price), extra, how)


# --- Taller: proyectos ------------------------------------------------------------------------------
static func projects() -> Array:
	return data().projects


static func project(uid: int) -> Dictionary:
	for p in projects(): if int(p.uid) == uid: return p
	return {}


## Pasa a «llega» los que ya han llegado con la grúa
static func arrivals() -> Array:
	var r := []
	for p in projects():
		if p.where == "camino" and now() >= int(p.eta): p.where = "llega"
		if p.where == "llega": r.append(p)
	return r


static func hurry(uid: int) -> bool:
	var p := project(uid)
	if p.is_empty() or p.where != "camino" or not pay(p, tow_cost(p, true) - tow_cost(p), "Grúa urgente"): return false
	p.eta = now()
	arrivals()
	SaveGame.save_game()
	return true


static func pay(p: Dictionary, n: int, what: String) -> bool:
	if n <= 0: return true
	if not Career.spend_extra(n, what): return false
	p.spent = int(p.spent) + n
	return true


static func on(p: Dictionary, k: String) -> bool:
	return p.parts.has(k) and int(p.parts[k][M]) == ST_ON


static func cond(p: Dictionary, k: String) -> float:
	return float(p.parts[k][C]) if on(p, k) else 0.0


## Por qué no se puede quitar una pieza ("" si se puede)
static func cannot_remove(p: Dictionary, k: String) -> String:
	var d: Dictionary = CarParts.of(p.id)[k]
	if not on(p, k): return "No está montada"
	if d.get("weld", false): return "Va soldado al chasis: se arregla en su sitio"
	for x in d.need: if on(p, x): return Loc.t("Antes quita: ") + _low(CarParts.of(p.id)[x].n)
	if d.eng and not CarParts.in_car(k) and p.engine == "coche": return "Hay que sacar el motor del coche"
	return ""


static func cannot_mount(p: Dictionary, k: String) -> String:
	var defs := CarParts.of(p.id)
	var d: Dictionary = defs[k]
	if int(p.parts[k][M]) != ST_OFF: return "No tienes esa pieza" if int(p.parts[k][M]) == ST_NONE else "Ya está montada"
	for x in d.need: if on(p, x): return Loc.t("Estorba: ") + _low(defs[x].n)
	for x in d.under: if not on(p, x): return Loc.t("Antes monta: ") + _low(defs[x].n)
	if d.eng and not CarParts.in_car(k) and p.engine == "coche": return "Hay que sacar el motor del coche"
	if not d.eng and k in CarParts.engine_out_needs(p.id) and p.engine != "coche": return "Primero vuelve a meter el motor"
	return ""


static func _low(s: String) -> String:
	s = Loc.t(s)
	return s.left(1).to_lower() + s.substr(1) if not TranslationServer.get_locale().begins_with("de") else s


## Quita una pieza. Devuelve lo que se ha encontrado debajo, si había algo.
static func remove(p: Dictionary, k: String) -> Dictionary:
	if cannot_remove(p, k) != "": return {"ok": false}
	p.parts[k][M] = ST_OFF
	p.parts[k][K] = 1
	p.itv = false
	var r := {"ok": true}
	if p.finds.has(k):
		r.find = p.finds[k]
		p.finds.erase(k)
		Career.earn_sale(int(r.find[1]), Loc.t("Hallazgo: ") + r.find[0])
	return r


static func mount(p: Dictionary, k: String) -> bool:
	if cannot_mount(p, k) != "": return false
	p.parts[k][M] = ST_ON
	p.parts[k][K] = 1
	p.itv = false
	return true


## Compra una pieza y la deja en la bandeja; la que hubiera desmontada pasa al almacén.
static func cannot_get(p: Dictionary, k: String) -> String:
	if on(p, k): return "Antes desmonta la que lleva"
	return ""


static func buy_part(p: Dictionary, k: String, q: int) -> bool:
	if cannot_get(p, k) != "": return false
	if q == CarParts.RACE and not CarParts.of(p.id)[k].race: return false
	if not pay(p, CarParts.price(p.id, k, q), Loc.t("Pieza: ") + CarParts.of(p.id)[k].n): return false
	var g := RandomNumberGenerator.new()
	g.seed = hash("%d %s %d" % [int(p.uid), k, now() / 60])
	_stow(p, k)
	p.parts[k] = [snappedf(g.randf_range(0.62, 0.84), 0.01) if q == CarParts.USED else 1.0, ST_OFF, q, 1]
	_fresh_zone(p, k, q)
	SaveGame.save_game()
	return true


## Monta en el proyecto una pieza del almacén
static func take(p: Dictionary, i: int) -> bool:
	var inv: Array = data().inv
	if i < 0 or i >= inv.size() or cannot_get(p, inv[i].k) != "" or not CarParts.fits(inv[i].k, inv[i].id, p.id): return false
	var x: Dictionary = inv[i]
	inv.remove_at(i)
	_stow(p, x.k)
	p.parts[x.k] = [float(x.c), ST_OFF, int(x.q), 1]
	_fresh_zone(p, x.k, int(x.q), x.get("col", []))
	SaveGame.save_game()
	return true


## Un panel que llega de fuera no trae las abolladuras del viejo
static func _fresh_zone(p: Dictionary, k: String, q: int, col := []) -> void:
	var d: Dictionary = CarParts.of(p.id)[k]
	if not d.has("zone"): return
	var z: int = d.zone
	p.body.dents = p.body.dents.filter(func(x: Array) -> bool: return int(x[8]) != z)
	p.body.zr[z] = 0.0 if q >= CarParts.NEW else 0.10
	p.body.zh[z] = 0.0
	p.body.cov.erase(str(z))
	p.body.pro.erase(str(z))
	p.body.pay.erase(str(z))
	if q >= CarParts.NEW: p.body.zb[str(z)] = [0.27, 0.275, 0.28, 1]
	elif col.size() == 4: p.body.zb[str(z)] = col
	else:
		var c: Color = CarVisual.PAINTS[hash("%s%d%d" % [k, int(p.uid), now() / 60]) % CarVisual.PAINTS.size()][1]
		p.body.zb[str(z)] = [c.r, c.g, c.b, 2]


static func _stow(p: Dictionary, k: String) -> void:
	var a: Array = p.parts[k]
	if int(a[M]) == ST_NONE: return
	var x := {"k": k, "id": p.id, "c": a[C], "q": a[Q]}
	if k.begins_with("z"):
		var c: Color = CarVisual.PAINTS[int(p.old_paint)][1]
		x.col = p.body.zb.get(k.substr(1), [c.r, c.g, c.b, 2])
	data().inv.append(x)
	a[M] = ST_NONE
	a[C] = 0.0


static func scrap_value(x: Dictionary) -> int:
	var n := CarParts.price(x.id, x.k)
	var c := float(x.c)
	return maxi(1, CarParts._round(n * (0.03 if c < 0.25 else 0.05 + 0.20 * c) * (1.5 if int(x.q) == CarParts.RACE else 1.0)))


static func sell_part(i: int) -> int:
	var inv: Array = data().inv
	if i < 0 or i >= inv.size(): return 0
	var n := scrap_value(inv[i])
	Career.earn_sale(n, Loc.t("Pieza usada: ") + CarParts.of(inv[i].id)[inv[i].k].n)
	inv.remove_at(i)
	SaveGame.save_game()
	return n


## Vende de golpe todo lo que no llega a la conservación indicada
static func sell_junk(limit := 0.5) -> int:
	var t := 0
	var left := []
	for x in data().inv:
		if float(x.c) < limit: t += scrap_value(x)
		else: left.append(x)
	if t > 0: Career.earn_sale(t, "Chatarra del almacén")
	data().inv = left
	SaveGame.save_game()
	return t


static func repair(p: Dictionary, k: String) -> bool:
	var a: Array = p.parts[k]
	if int(a[M]) == ST_NONE or not can_fix(p.id, k, a[C]): return false
	var d: Dictionary = CarParts.of(p.id)[k]
	if d.eng and on(p, k) and cannot_remove(p, k) != "" and not k in ["bloque", "caja"]: return false
	if not pay(p, fix_cost(p.id, k, a[C]), Loc.f("%s: %s", [d.fix, d.n])): return false
	a[C] = snappedf(clampf(0.80 + 0.12 * a[C], a[C], 0.92), 0.01)
	a[K] = 1
	p.itv = false
	SaveGame.save_game()
	return true


# --- Ayudas: en qué orden se desmonta y se monta, qué falta, siguiente paso --------------------------------------
## Todo lo que hay que quitar, en orden, para poder quitar k (incluida). «#motor» significa sacar el motor.
static func chain_off(p: Dictionary, k: String) -> Array:
	var r := []
	_need_off(p, k, r)
	return r


static func _need_off(p: Dictionary, k: String, r: Array) -> void:
	if k in r or not on(p, k): return
	var d: Dictionary = CarParts.of(p.id)[k]
	if d.get("weld", false): return
	if d.eng and not CarParts.in_car(k) and p.engine == "coche" and not "#motor" in r: engine_chain(p, r)
	for x in d.need: _need_off(p, x, r)
	if not k in r: r.append(k)


static func engine_chain(p: Dictionary, r := []) -> Array:
	for x in CarParts.engine_out_needs(p.id): _need_off(p, x, r)
	r.append("#motor")
	return r


## Lo que hay que montar, en orden, para poder montar k. {keys, miss: piezas que no se tienen}
static func chain_on(p: Dictionary, k: String) -> Dictionary:
	var r := {"keys": [], "miss": []}
	_need_on(p, k, r)
	return r


static func _need_on(p: Dictionary, k: String, r: Dictionary) -> void:
	if k in r.keys or k in r.miss or on(p, k): return
	var defs := CarParts.of(p.id)
	if not defs[k].eng and k in CarParts.engine_out_needs(p.id) and p.engine != "coche" and not "#motor" in r.keys: engine_back(p, r)
	for x in defs[k].under: _need_on(p, x, r)
	if int(p.parts[k][M]) == ST_NONE: r.miss.append(k)
	else: r.keys.append(k)


static func engine_back(p: Dictionary, r := {"keys": [], "miss": []}) -> Dictionary:
	var defs := CarParts.of(p.id)
	for x in defs: if defs[x].eng and not CarParts.in_car(x): _need_on(p, x, r)
	r.keys.append("#motor")
	return r


## Piezas desmontadas y en condiciones de un puesto, en orden de montaje
static func ready_on(p: Dictionary, st: String, limit := 0.5) -> Array:
	var defs := CarParts.of(p.id)
	var r := []
	var go := true
	while go:
		go = false
		for k in p.parts:
			if k in r or int(p.parts[k][M]) != ST_OFF or float(p.parts[k][C]) < limit or defs[k].st != st: continue
			if defs[k].under.any(func(x: String) -> bool: return not on(p, x) and not x in r) or defs[k].need.any(func(x: String) -> bool: return on(p, x)): continue
			if defs[k].eng and not CarParts.in_car(k) and p.engine == "coche": continue
			if not defs[k].eng and k in CarParts.engine_out_needs(p.id) and p.engine != "coche": continue
			r.append(k)
			go = true
	return r


## Piezas montadas de un puesto que se sabe que están mal, con todo lo que estorba, en orden
static func bad_off(p: Dictionary, st: String, limit := 0.5) -> Array:
	var defs := CarParts.of(p.id)
	var r := []
	for k in p.parts: if defs[k].st == st and on(p, k) and int(p.parts[k][K]) == 1 and float(p.parts[k][C]) < limit and not k.begins_with("z"): _need_off(p, k, r)
	return r


## Piezas que faltan o que están desmontadas y no sirven
static func to_order(p: Dictionary, limit := 0.5) -> Array:
	return p.parts.keys().filter(func(k: String) -> bool: return not on(p, k) and (int(p.parts[k][M]) == ST_NONE or float(p.parts[k][C]) < limit) and not CarParts.of(p.id)[k].get("weld", false))


## Compra de una vez todo lo que falta. Devuelve cuántas piezas.
static func order(p: Dictionary, keys: Array, q: int) -> int:
	var n := 0
	for k in keys:
		var qq := q
		if q == CarParts.RACE and not CarParts.of(p.id)[k].race: qq = CarParts.NEW
		if buy_part(p, k, qq): n += 1
		else: break
	return n


static func order_cost(p: Dictionary, keys: Array, q: int) -> int:
	var t := 0
	for k in keys: t += CarParts.price(p.id, k, CarParts.NEW if q == CarParts.RACE and not CarParts.of(p.id)[k].race else q)
	return t


## Lo hecho en un puesto, de 0 a 1: piezas montadas y en condiciones, y paneles acabados
static func share(p: Dictionary, st: String) -> float:
	var defs := CarParts.of(p.id)
	var n := 0
	var ok := 0
	for k in p.parts:
		if defs[k].st != st: continue
		n += 1
		if defs[k].has("zone"): ok += 1 if zone_state(p, defs[k].zone).ok else 0
		elif on(p, k) and float(p.parts[k][C]) >= 0.5: ok += 1
	return float(ok) / n if n else 1.0


## Qué hacer ahora: [texto, puesto, pieza]
static func next_step(p: Dictionary) -> Array:
	var defs := CarParts.of(p.id)
	if p.has("client"): return Business.next_step(p)
	if p.itv: return ["Ya tiene la ITV: matricúlalo para tu garaje o véndelo en la subasta.", "ficha", ""]
	if not p.aligned: return ["El chasis está doblado: pásalo por la bancada antes de tocar la chapa.", "chapa", ""]
	if p.engine != "coche":
		for k in p.parts:
			if not defs[k].eng: continue
			if int(p.parts[k][M]) == ST_NONE: return [Loc.f("Falta una pieza del motor: %s.", _low(defs[k].n)), "motor", k]
			if float(p.parts[k][C]) < 0.5 and int(p.parts[k][K]) == 1: return [Loc.f("Arregla o cambia: %s.", _low(defs[k].n)), "motor", k]
		var off := ready_on(p, "motor", 0.0)
		if off.size(): return [Loc.f("Ve montando el motor: %s.", _low(defs[off[0]].n)), "motor", off[0]]
		return ["El motor está completo: vuelve a meterlo en el coche.", "motor", ""]
	for k in p.parts: if defs[k].eng and int(p.parts[k][M]) == ST_NONE: return [Loc.f("Falta una pieza del motor: %s.", _low(defs[k].n)), "motor", k]
	var s := start(p)
	if not s.ok and s.crank: return [s.say, "motor", ""]
	for st in ["vano", "elevador", "interior"]:
		for k in p.parts:
			if defs[k].st != st or defs[k].has("zone"): continue
			if int(p.parts[k][M]) == ST_NONE: return [Loc.f("Falta: %s.", _low(defs[k].n)), st, k]
			if float(p.parts[k][C]) < 0.5: return [Loc.f("Cambia o arregla: %s." if int(p.parts[k][K]) == 1 else "Revisa: %s.", _low(defs[k].n)), st, k]
			if not on(p, k) and cannot_mount(p, k) == "": return [Loc.f("Monta: %s.", _low(defs[k].n)), st, k]
	if not s.ok: return [s.say, "motor", ""]
	for k in p.parts:
		if defs[k].st != "chapa": continue
		if defs[k].has("zone"):
			var z := zone_state(p, defs[k].zone)
			if not z.ok: return [Loc.f("%s: %s.", [defs[k].n, _low(zone_text(p, defs[k].zone))]), "chapa", k]
		elif not on(p, k) or float(p.parts[k][C]) < 0.5: return [Loc.f("Cambia: %s.", _low(defs[k].n)), "chapa", k]
	if itv_faults(p).is_empty(): return ["Está listo: llévalo a la ITV.", "ficha", ""]
	return ["Pásale la ITV para ver qué le falta.", "ficha", ""]


## Estado de un panel en palabras
static func zone_text(p: Dictionary, z: int) -> String:
	var s := zone_state(p, z)
	if not s.here: return "Falta" if int(p.parts["z%d" % z][M]) == ST_NONE else "Desmontado"
	if s.bent: return "Doblado: necesita la bancada"
	if s.dents > 0: return "1 abolladura" if s.dents == 1 else Loc.f("%d abolladuras", s.dents)
	if s.hole > 0.0: return "Chapa picada"
	if s.ok: return "Acabado"
	if not s.paint: return "Solo le falta un lavado"
	if not s.steps[0]: return "Sucio"
	if not s.steps[1]: return "Por lijar"
	if not s.steps[2]: return "Por imprimar"
	return "Por pintar"


# --- Motor fuera y dentro -----------------------------------------------------------------------------
static func cannot_lift_engine(p: Dictionary) -> String:
	if p.engine != "coche": return "El motor ya está fuera"
	for k in CarParts.engine_out_needs(p.id): if on(p, k): return Loc.t("Antes suelta: ") + _low(CarParts.of(p.id)[k].n)
	return ""


static func lift_engine(p: Dictionary) -> bool:
	if cannot_lift_engine(p) != "": return false
	p.engine = "banco"
	p.itv = false
	SaveGame.save_game()
	return true


static func cannot_drop_engine(p: Dictionary) -> String:
	if p.engine == "coche": return "El motor ya está en el coche"
	var defs := CarParts.of(p.id)
	for k in defs: if defs[k].eng and not CarParts.in_car(k) and not on(p, k): return Loc.t("Falta por montar: ") + _low(defs[k].n)
	return ""


static func drop_engine(p: Dictionary) -> bool:
	if cannot_drop_engine(p) != "": return false
	p.engine = "coche"
	SaveGame.save_game()
	return true


# --- Chapa y pintura ------------------------------------------------------------------------------------
## Cómo está un panel: abolladuras, picado, óxido, lo cubierto en cada paso y si queda trabajo
static func zone_state(p: Dictionary, z: int) -> Dictionary:
	var b: Dictionary = p.body
	var n := 0
	for d in b.dents: if int(d[8]) == z: n += 1
	var zb: Array = b.zb.get(str(z), [])
	var base := int(zb[3]) if zb.size() == 4 else 0
	var pro: bool = b.pro.has(str(z))
	var cov: Array = [1.0, 1.0, 1.0, 1.0] if pro else b.cov.get(str(z), [0.0, 0.0, 0.0, 0.0])
	var rust := float(b.zr[z])
	# un panel con la pintura sana y del mismo color solo necesita un lavado
	var paint: bool = rust > 0.12 or base > 0 or int(p.paint) != int(p.old_paint) or float(b.age) > 0.5 or n > 0 or float(b.zh[z]) > 0.0 or b.get("hit", {}).has(str(z)) or float(cov[1]) > 0.02
	var steps := [float(cov[0]) >= 0.9, float(cov[1]) >= 0.9 or base == 1, float(cov[2]) >= 0.9 or base == 1, float(cov[3]) >= 0.9]
	var here: bool = not p.parts.has("z%d" % z) or on(p, "z%d" % z)
	var bent: bool = z in [1, 3, 5, 6] and float(b.crush[0]) > 0.05 or z in [2, 4, 11, 12] and float(b.crush[2]) > 0.05 or z == 13 and float(b.roof) > 0.05
	var todo: bool = not steps[3] if paint else not steps[0]
	return {"dents": n, "hole": float(b.zh[z]), "rust": rust, "cov": cov, "paint": paint, "steps": steps, "here": here, "bent": bent, "todo": todo and paint, "wash": not steps[0], "base": base, "ok": here and n == 0 and float(b.zh[z]) == 0.0 and not bent and (steps[3] if paint else steps[0])}


static func zone_quality(p: Dictionary, z: int) -> float:
	var s := zone_state(p, z)
	if not s.here: return 0.0
	if s.ok: return float(p.body.get("fin", {}).get(str(z), 0.95)) if s.paint else 0.94 - 0.3 * float(p.body.age)
	return clampf(0.72 - 0.09 * s.dents - 0.45 * s.rust * (1.0 - s.cov[1]) - 0.3 * s.hole - (0.25 if s.bent else 0.0), 0.05, 0.75)


## Cobra una vez el material de un paso en un panel. Devuelve false si no hay dinero.
static func pay_step(p: Dictionary, z: int, step: int) -> bool:
	var k := str(z)
	var done := int(p.body.pay.get(k, 0))
	if step == 0 or done & (1 << step): return true
	if not pay(p, step_cost(p, step), Loc.f("%s: %s", [["", "Discos de lija", "Imprimación", "Pintura"][step], ZoneMap.NAMES[z]])): return false
	p.body.pay[k] = done | (1 << step)
	return true


static func fix_dent(p: Dictionary, i: int) -> bool:
	if i < 0 or i >= p.body.dents.size() or not pay(p, step_cost(p, 0), "Masilla"): return false
	var z := int(p.body.dents[i][8])
	p.body.dents.remove_at(i)
	if not p.body.has("hit"): p.body.hit = {}
	p.body.hit[str(z)] = 1
	p.itv = false
	return true


static func weld(p: Dictionary, z: int) -> bool:
	if not has_tool("soldadora") or float(p.body.zh[z]) <= 0.0 or not pay(p, step_cost(p, 2), "Chapa y soldadura"): return false
	p.body.zh[z] = 0.0
	if not p.body.has("hit"): p.body.hit = {}
	p.body.hit[str(z)] = 1
	return true


## Lo hace un mecánico en nómina: solo se paga el material
static func staff_zone(p: Dictionary, z: int) -> bool:
	var s := zone_state(p, z)
	var n := (step_cost(p, 1) + step_cost(p, 2) + step_cost(p, 3) if s.todo else 0) + int(s.dents) * step_cost(p, 0) + (step_cost(p, 2) if s.hole > 0.0 else 0)
	return pro_zone(p, z, n)


## El chapista deja un panel listo: abolladuras, picado, imprimación y pintura
static func pro_zone(p: Dictionary, z: int, cost := -1) -> bool:
	var s := zone_state(p, z)
	if not s.here or s.bent or s.ok or not pay(p, pro_cost(p, z) if cost < 0 else cost, Loc.t("Chapista: ") + ZoneMap.NAMES[z]): return false
	p.body.dents = p.body.dents.filter(func(x: Array) -> bool: return int(x[8]) != z)
	p.body.zh[z] = 0.0
	p.body.pro[str(z)] = 1
	set_finish(p, z, 0.97)
	if p.parts.has("z%d" % z): p.parts["z%d" % z][C] = maxf(p.parts["z%d" % z][C], 0.9)
	p.itv = false
	SaveGame.save_game()
	return true


static func set_finish(p: Dictionary, z: int, f: float) -> void:
	if not p.body.has("fin"): p.body.fin = {}
	p.body.fin[str(z)] = f
	if p.parts.has("z%d" % z): p.parts["z%d" % z][C] = maxf(p.parts["z%d" % z][C], 0.88)


static func align(p: Dictionary) -> bool:
	if p.aligned: return false
	if not pay(p, 0 if has_tool("bancada") else align_cost(p), "Bancada de enderezado"): return false
	p.body.crush = [0.0, 0.0, 0.0, 0.0]
	p.body.roof = 0.0
	p.aligned = true
	if not p.body.has("hit"): p.body.hit = {}
	p.itv = false
	SaveGame.save_game()
	return true


static func set_paint(p: Dictionary, i: int) -> void:
	if int(p.paint) == i: return
	p.paint = i
	# otro color: hay que volver a pintar lo que ya estaba pintado
	for z in p.body.cov: p.body.cov[z][3] = 0.0
	for z in p.body.pro: p.body.cov[z] = [1.0, 1.0, 1.0, 0.0]
	p.body.pro = {}
	for z in p.body.pay: p.body.pay[z] = int(p.body.pay[z]) & ~8
	p.itv = false


# --- Diagnosis -------------------------------------------------------------------------------------------
static func _avg(p: Dictionary, roots: Array, def := 1.0) -> float:
	var s := 0.0
	var n := 0
	for k in p.parts:
		if CarParts.split(k)[0] in roots or k in roots:
			s += cond(p, k)
			n += 1
	return s / n if n else def


static func _low_of(p: Dictionary, roots: Array, def := 1.0) -> float:
	var m := def
	for k in p.parts: if CarParts.split(k)[0] in roots or k in roots: m = minf(m, cond(p, k))
	return m


## Giro de llave. boost: con arrancador (en el desguace lo prestan). {ok, crank, snd, say, sym: síntomas}
static func start(p: Dictionary, boost := false) -> Dictionary:
	var defs := CarParts.of(p.id)
	var no := func(crank: bool, say: String) -> Dictionary: return {"ok": false, "crank": crank, "snd": "arranque_falla" if crank else "clac", "say": say, "sym": []}
	if p.engine != "coche": return no.call(false, "No hay motor en el coche.")
	for k in defs: if defs[k].eng and not on(p, k) and not CarParts.split(k)[0] in ["alternador", "correa", "tapa_dist", "escape", "turbo", "tapa", "cargador"]: return no.call(false, Loc.f("Falta una pieza del motor: %s.", _low(defs[k].n)))
	if cond(p, "mazo") < 0.2: return no.call(false, "Ni una luz en el cuadro: los cables están muertos.")
	if not boost and cond(p, "bateria") < 0.3: return no.call(false, "Clac, clac… no hay batería.")
	if p.parts.has("modulo_1"):
		if _avg(p, ["modulo"]) < 0.35: return no.call(false, "El sistema de alta tensión no se activa: batería muy degradada.")
		if cond(p, "inversor") < 0.25 or cond(p, "estator") < 0.2 or cond(p, "centralita") < 0.25: return no.call(false, "Aviso rojo en el cuadro: fallo del sistema eléctrico.")
		return {"ok": true, "crank": true, "snd": "arranque_ev", "say": "El cuadro se enciende y pone «LISTO».", "sym": _ev_sym(p)}
	if cond(p, "arranque") < 0.2: return no.call(false, "Un clic seco: el motor de arranque no gira.")
	if _low_of(p, ["ciguenal", "cojinetes", "excentrica", "rotor"]) < 0.12 or _low_of(p, ["piston"]) < 0.06: return no.call(false, "¡Clonc! El arranque empuja y el motor no se mueve: está agarrotado.")
	if _low_of(p, ["distribucion"]) < 0.12: return no.call(true, "Gira muy suelto y sin resistencia: no hay compresión, la distribución está rota.")
	if minf(_avg(p, ["piston", "sellos"]), minf(_avg(p, ["valvulas"]), _avg(p, ["junta"]))) < 0.24: return no.call(true, "Gira, pero apenas comprime. El problema está dentro del motor.")
	if _avg(p, ["bomba_comb", "deposito"]) < 0.25 or _low_of(p, ["bomba_comb"]) < 0.12: return no.call(true, "Gira con ganas y no llega a prender: no huele a combustible.")
	if _avg(p, ["inyeccion", "carburador"]) < 0.2: return no.call(true, "Petardea y se ahoga: la gasolina llega mal.")
	if cond(p, "bujias") < 0.2 or cond(p, "centralita") < 0.25: return no.call(true, "Gira y huele a gasolina cruda: no hay chispa.")
	var s := []
	if _avg(p, ["piston", "sellos"]) < 0.55: s.append(["humo_azul", "Humo azul por el escape: quema aceite (pistones y segmentos)"])
	if _avg(p, ["junta", "culata"]) < 0.5 or _avg(p, ["junta"]) < 0.40: s.append(["humo_blanco", "Humo blanco y dulce: pasa agua al motor (junta de culata)"])
	if _low_of(p, ["cojinetes", "ciguenal", "excentrica"]) < 0.5: s.append(["golpeteo", "Golpeteo sordo abajo: casquillos o cigüeñal"])
	if _low_of(p, ["valvulas", "arboles"]) < 0.5: s.append(["tictac", "Tic, tic, tic arriba: válvulas o árboles de levas"])
	if _low_of(p, ["bujias", "inyeccion", "carburador"]) < 0.5: s.append(["fallo", "Le falla un cilindro: bujías o alimentación"])
	if _low_of(p, ["correa", "polea", "alternador"]) < 0.5: s.append(["chirrido", "Chirrido al acelerar: correa, polea o alternador"])
	if _low_of(p, ["bomba_aceite", "filtro_aceite", "carter"]) < 0.5: s.append(["aceite", "Luz roja de presión de aceite: bomba, filtro o cárter"])
	if _low_of(p, ["radiador", "bomba_agua"]) < 0.5: s.append(["calor", "La temperatura sube sin parar: radiador o bomba de agua"])
	if p.parts.has("turbo_1") and _low_of(p, ["turbo"]) < 0.5: s.append(["silbido", "Silbido raro y sin fuerza arriba: turbo tocado"])
	if _low_of(p, ["escape", "linea"]) < 0.4: s.append(["escape", "Suena como un tractor: el escape está picado"])
	if _low_of(p, ["distribucion"]) < 0.5: s.append(["cadena", "Cascabeleo en frío: la cadena de distribución está dada de sí"])
	if p.parts.has("catalizador") and cond(p, "catalizador") < 0.5: s.append(["catalizador", "Luz de avería encendida: catalizador"])
	return {"ok": true, "crank": true, "snd": "arranque_ok", "say": "¡Arranca!" if s.is_empty() else "Arranca, pero no suena bien.", "sym": s}


static func _ev_sym(p: Dictionary) -> Array:
	var s := []
	if _avg(p, ["modulo"]) < 0.6: s.append(["bateria", "Autonomía muy baja: hay módulos de batería cansados"])
	if _low_of(p, ["rodamientos", "caja"]) < 0.5: s.append(["zumbido", "Zumbido que sube con la velocidad: rodamientos o reductora"])
	if _low_of(p, ["refrigeracion", "bomba_agua", "radiador"]) < 0.5: s.append(["calor", "La batería se calienta: refrigeración"])
	if _low_of(p, ["inversor", "cargador"]) < 0.5: s.append(["fallo", "Tirones al acelerar: electrónica de potencia"])
	return s


## ¿Se puede traer conduciendo desde el desguace?
static func can_drive_home(l: Dictionary) -> bool:
	return start(l, true).ok and _no_road(l) == ""


static func _no_road(l: Dictionary) -> String:
	for c in CarParts.C4: if cond(l, "llanta_" + c) < 0.05 or cond(l, "neum_" + c) < 0.10: return "ruedas"
	if _low_of(l, ["direccion"]) < 0.12 or cond(l, "servofreno") < 0.08 or _brakes(l) < 0.18: return "frenos o dirección"
	for k in ["caja", "embrague", "diferencial", "transmision"]: if l.parts.has(k) and cond(l, k) < 0.10: return "transmisión"
	if float(l.body.crush[0]) + float(l.body.crush[2]) > 0.6: return "chasis"
	for k in ["parabrisas", "asiento_i", "aro"]: if not on(l, k): return Loc.t("falta ") + k
	return ""


static func _brakes(p: Dictionary) -> float:
	var s := 0.0
	for c in CarParts.C4: for q in ["pinza_", "disco_", "pastilla_"]: s += cond(p, q + c) / 12.0
	return s


## Piezas que descubre cada herramienta
static func scan(p: Dictionary, t: String) -> Array:
	var set_: Array = {"escaner": ["centralita", "mazo", "bateria", "inyeccion", "bomba_comb", "alternador", "inversor", "cargador", "modulo", "estator", "catalizador"], "compresimetro": ["piston", "sellos", "valvulas", "junta", "culata", "bujias"]}[t]
	return reveal(p, func(k: String) -> bool: return CarParts.split(k)[0] in set_ or k in set_)


# --- Prestaciones con averías ------------------------------------------------------------------------------
static func power_factor(p: Dictionary) -> float:
	if p.parts.has("modulo_1"): return clampf(0.25 + 0.45 * _avg(p, ["modulo"]) + 0.18 * cond(p, "inversor") + 0.17 * cond(p, "estator"), 0.0, 1.0)
	var f := 1.0
	for q in [[["piston", "sellos"], 0.22], [["valvulas"], 0.12], [["junta", "culata"], 0.12], [["arboles", "distribucion"], 0.08], [["bujias"], 0.08], [["inyeccion", "carburador"], 0.12], [["admision", "filtro_aire"], 0.05], [["escape", "linea", "catalizador"], 0.06], [["turbo"], 0.25 if p.parts.has("turbo_1") else 0.0], [["cojinetes", "ciguenal"], 0.05]]:
		f *= 1.0 - q[1] * clampf((0.82 - _avg(p, q[0])) / 0.82, 0.0, 1.0)
	return f


## Lo mismo que le pasa al coche en pista: daños de motor, cambio, carrocería, suspensión y ruedas
static func damage(p: Dictionary) -> Dictionary:
	var bad := func(roots: Array) -> float: return clampf((0.75 - _avg(p, roots)) / 0.75, 0.0, 1.0)
	var w := []
	for c in CarParts.C4: w.append(snappedf(clampf(0.55 * bad.call(["neum_" + c]) + 0.30 * bad.call(["amort_" + c, "brazo_" + c]) + 0.15 * bad.call(["buje_" + c, "disco_" + c]), 0.0, 1.0), 0.01))
	var gone_ := 0
	for z in range(1, 11): if p.parts.has("z%d" % z) and not on(p, "z%d" % z): gone_ += 1
	return {"engine": snappedf(clampf((1.0 - power_factor(p)) / 0.6, 0.0, 1.0), 0.01), "gearbox": snappedf(bad.call(["caja", "embrague", "diferencial", "transmision"]), 0.01), "aero": snappedf(clampf(gone_ * 0.12 + float(p.body.crush[0]) * 0.5 + float(p.body.crush[2]) * 0.4, 0.0, 1.0), 0.01), "suspension": snappedf(clampf((float(p.body.crush[1]) * float(p.body.crush[0]) + 0.4 * bad.call(["direccion"])), -1.0, 1.0), 0.01), "wheels": w}


## Mejoras que corresponden a las piezas de competición montadas
static func upgrades(p: Dictionary) -> Dictionary:
	var race := func(roots: Array) -> float:
		var n := 0
		var t := 0
		for k in p.parts:
			if CarParts.split(k)[0] in roots or roots.any(func(q: String) -> bool: return k.begins_with(q + "_") and k.length() == q.length() + 3):
				t += 1
				if on(p, k) and int(p.parts[k][Q]) == CarParts.RACE: n += 1
		return float(n) / t if t else 0.0
	var u := {}
	var e: float = race.call(["piston", "arboles", "valvulas", "ciguenal", "culata", "rotor", "sellos", "estator"])
	var a: float = race.call(["admision", "escape", "carburador"])
	var lv := (2 if e > 0.95 else (1 if e > 0.45 else 0)) + (1 if a > 0.95 else 0)
	if lv > 0: u.engine = lv
	if race.call(["turbo"]) > 0.95: u.turbo = 1
	if race.call(["embrague"]) > 0.95: u.gear = 1
	if race.call(["amort"]) > 0.95: u.susp = 2
	if race.call(["pinza", "pastilla"]) > 0.95: u.brakes = 2
	return u


static func tune(p: Dictionary) -> Dictionary:
	var sp := VehicleSpec.load_id(p.id)
	var t := {"compound": sp.stock_compound, "wear": [0.0, 0.0, 0.0, 0.0], "damage": damage(p)}
	for i in 4: t.wear[i] = clampf(1.0 - cond(p, "neum_" + CarParts.C4[i]), 0.0, 1.0)
	var u := upgrades(p)
	if not u.is_empty(): t.up = u
	return t


## Por qué no puede salir a probarse
static func cannot_test(p: Dictionary) -> String:
	var s := start(p)
	if not s.ok: return s.say
	for c in CarParts.C4: for q in ["llanta_", "neum_", "pinza_", "disco_", "pastilla_", "amort_", "brazo_", "buje_"]: if not on(p, q + c): return Loc.t("Falta: ") + _low(CarParts.of(p.id)[q + c].n)
	for q in ["direccion", "servofreno", "diferencial", "transmision", "asiento_i", "aro"]: if p.parts.has(q) and not on(p, q): return Loc.t("Falta: ") + _low(CarParts.of(p.id)[q].n)
	return ""


# --- ITV, garaje y venta -----------------------------------------------------------------------------------
const ITV_COST := 65

## Defectos que impiden pasar: [pieza o zona, texto]
static func itv_faults(p: Dictionary) -> Array:
	var r := []
	var defs := CarParts.of(p.id)
	var s := start(p)
	if not s.ok: r.append(["", Loc.t("El motor no arranca: ") + s.say])
	if not p.aligned: r.append(["", "Chasis deformado: hay que pasarlo por la bancada"])
	var lim := {"pinza": 0.5, "pastilla": 0.5, "disco": 0.5, "neum": 0.5, "llanta": 0.4, "amort": 0.45, "brazo": 0.45, "buje": 0.45}
	for k: String in p.parts:
		if k.begins_with("z"):
			var z := int(k.substr(1))
			var q := zone_state(p, z)
			if not q.here: r.append([k, Loc.t("Falta: ") + _low(defs[k].n)])
			elif q.hole > 0.0: r.append([k, Loc.t("Chapa picada: ") + _low(defs[k].n)])
			elif q.dents > 0: r.append([k, Loc.t("Abolladuras: ") + _low(defs[k].n)])
			elif not q.ok: r.append([k, ("Sin pintar: " if q.paint else "Sin lavar: ") + _low(defs[k].n)])
			continue
		if not on(p, k):
			r.append([k, Loc.t("Falta: ") + _low(defs[k].n)])
			continue
		var root := k.left(k.rfind("_")) if defs[k].has("corner") else k
		var m: float = lim.get(root, {"direccion": 0.5, "servofreno": 0.5, "cinturones": 0.5, "parabrisas": 0.5, "faro_i": 0.45, "faro_d": 0.45, "piloto_i": 0.45, "piloto_d": 0.45, "catalizador": 0.45, "linea": 0.4, "luneta": 0.35, "ventana_i": 0.35, "ventana_d": 0.35, "mazo": 0.4}.get(k, 0.30))
		if cond(p, k) < m: r.append([k, Loc.t("En mal estado: ") + _low(defs[k].n)])
	return r


static func itv(p: Dictionary) -> Dictionary:
	if not Career.spend(ITV_COST, Loc.t("ITV: ") + VehicleSpec.peek(p.id).model): return {"ok": false, "faults": [["", "No te llega para la tasa"]]}
	p.spent = int(p.spent) + ITV_COST
	var f := itv_faults(p)
	p.itv = f.is_empty()
	for x in f: if x[0] != "": p.parts[x[0]][K] = 1
	SaveGame.save_game()
	return {"ok": p.itv, "faults": f}


static func invested(p: Dictionary) -> int:
	return int(p.paid) + int(p.spent)


static func _close(p: Dictionary, income: int) -> void:
	var d := data()
	d.done = int(d.done) + 1
	d.profit = int(d.profit) + income - invested(p)
	d.best = maxi(int(d.best), income - invested(p))
	d.projects.erase(p)
	d.sel = int(d.projects[0].uid) if d.projects.size() else 0
	Career.add_xp(150 + mini(350, VehicleSpec.peek(p.id).price / 500))      # acabar un coche cuenta como una buena carrera


## Matricula el coche restaurado: pasa a tu garaje como uno más
static func cannot_register(p: Dictionary) -> String:
	if p.has("client"): return "Es de un cliente"
	if not p.itv: return "Primero tiene que pasar la ITV"
	if Career.full(): return "Garaje lleno"
	return ""


static func register(p: Dictionary) -> int:
	if cannot_register(p) != "": return 0
	var c := Career.new_car(p.id, int(p.paint))
	c.uid = int(SaveGame.data.next_uid)
	SaveGame.data.next_uid = c.uid + 1
	c.paid = invested(p)
	c.km = snappedf(float(p.km) * 0.001, 0.1) if p.story == "granero" else 0.0
	var q := quality(p)
	c.rest = {"q": snappedf(q, 0.001), "story": p.story, "spent": invested(p), "date": Time.get_date_string_from_system()}
	var dm := damage(p)
	for k in ["engine", "gearbox", "aero", "suspension"]: c.dmg[k] = dm[k] if absf(dm[k]) > 0.03 else 0.0
	c.dmg.wheels = dm.wheels.map(func(x: float) -> float: return x if x > 0.06 else 0.0)
	var u := upgrades(p)
	if not u.is_empty(): c.up = u
	Career.garage().append(c)
	SaveGame.data.current = c.uid
	_close(p, market(p, q))
	Career.check_achievements()
	SaveGame.save_game()
	return c.uid


## Tres ofertas en la subasta; cambian con cada tanda del desguace
static func bids(p: Dictionary) -> Array:
	if not p.itv or p.has("client"): return []
	var g := RandomNumberGenerator.new()
	g.seed = hash("puja %d %d" % [int(p.uid), slot()])
	var who := ["Clásicos Montalbán", "un coleccionista de la costa", "Autos Ribera", "una familia de Sierra Alta", "un taller de carreras", "un comprador por teléfono", "Garaje Duarte", "un piloto retirado"]
	var r := []
	var m := market(p, quality(p))
	for i in 3:
		var w: String = who[g.randi() % who.size()]
		who.erase(w)
		r.append({"who": w, "n": CarParts._round(m * g.randf_range(0.86, 1.07))})
	r.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.n > b.n)
	return r


static func sell_restored(p: Dictionary, i: int) -> int:
	var b := bids(p)
	if i < 0 or i >= b.size(): return 0
	Career.earn_sale(b[i].n, Loc.t("Subasta: ") + VehicleSpec.peek(p.id).display_name())
	data().sold = int(data().sold) + 1
	_close(p, b[i].n)
	Career.check_achievements()
	SaveGame.save_game()
	return b[i].n


## Lo que dan por un proyecto sin acabar
static func as_is(p: Dictionary) -> int:
	var v := float(VehicleSpec.peek(p.id).price)
	return CarParts._round(clampf((market(p, 0.76) - estimate(p) * 1.10 - v * 0.05 - 500.0) * 0.72, v * 0.02 + 60.0, v * 0.5))


static func sell_as_is(p: Dictionary) -> int:
	if p.has("client"): return 0
	var n := as_is(p)
	Career.earn_sale(n, Loc.t("Proyecto sin acabar: ") + VehicleSpec.peek(p.id).display_name())
	var d := data()
	d.projects.erase(p)
	d.sel = int(d.projects[0].uid) if d.projects.size() else 0
	SaveGame.save_game()
	return n


## A la prensa: las piezas desmontadas se quedan en el almacén y el resto se paga a peso
static func crush_value(p: Dictionary) -> int:
	return CarParts._round(VehicleSpec.peek(p.id).mass * 0.14)


static func to_press(p: Dictionary) -> int:
	if p.has("client"): return 0
	for k in p.parts: if int(p.parts[k][M]) == ST_OFF: _stow(p, k)
	var n := crush_value(p)
	Career.earn_sale(n, Loc.t("Prensa: ") + VehicleSpec.peek(p.id).display_name())
	var d := data()
	d.projects.erase(p)
	d.sel = int(d.projects[0].uid) if d.projects.size() else 0
	SaveGame.save_game()
	return n


# --- Estantería de piezas sueltas -------------------------------------------------------------------------------
## Piezas usadas a la venta en esta tanda: primero las que les faltan a tus proyectos
static func shelf() -> Array:
	_roll()
	var g := RandomNumberGenerator.new()
	var r := []
	var add := func(id: String, k: String) -> void:
		var c := snappedf(g.randf_range(0.5, 0.92), 0.01)
		r.append({"k": k, "id": id, "c": c, "q": CarParts.USED, "price": CarParts._round(CarParts.price(id, k) * (0.16 + 0.24 * c)), "n": r.size()})
	for p in projects():
		g.seed = hash("estante %d %d" % [int(p.uid), slot()])
		var want: Array = p.parts.keys().filter(func(k: String) -> bool: return not (k.begins_with("z") and int(k.substr(1)) > 10) and (int(p.parts[k][M]) == ST_NONE or int(p.parts[k][K]) == 1 and p.parts[k][C] < 0.5))
		for i in mini(4, want.size()): add.call(p.id, want.pop_at(g.randi() % want.size()))
	g.seed = hash("estante %d" % slot())
	var cat := DealerPages.catalogue()
	while r.size() < 12:
		var id: String = cat[g.randi() % mini(26, cat.size())].id
		var ks: Array = CarParts.of(id).keys().filter(func(k: String) -> bool: return not (k.begins_with("z") and int(k.substr(1)) > 10))
		add.call(id, ks[g.randi() % ks.size()])
	return r.filter(func(x: Dictionary) -> bool: return not data().taken.has("p%s%s%d" % [x.id, x.k, slot()]))


static func buy_shelf(x: Dictionary) -> bool:
	if not Career.spend_extra(int(x.price), Loc.t("Desguace: ") + CarParts.of(x.id)[x.k].n): return false
	data().taken["p%s%s%d" % [x.id, x.k, slot()]] = 1
	var y := {"k": x.k, "id": x.id, "c": x.c, "q": x.q}
	if x.k.begins_with("z"):
		var c: Color = CarVisual.PAINTS[hash(x.k + x.id + str(slot())) % CarVisual.PAINTS.size()][1]
		y.col = [c.r, c.g, c.b, 2]
	data().inv.append(y)
	SaveGame.save_game()
	return true
