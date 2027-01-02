class_name Jobs
## Encargos por la ciudad: repartos, viajeros, coches que llevar a su dueño y fugitivos que parar. Cada pocos minutos hay una tanda nueva,
## igual en todos los aparatos de quien juega. La reputación abre los mejores y sube lo que pagan.
const PERIOD := 480.0
const TAKE := 7.5              ## metros a los que hay que parar
const KIND := {"carga": "Reparto", "viaje": "Viajero", "traslado": "Traslado", "captura": "Captura"}
const RANK := ["Recién llegado", "Conocido", "De fiar", "Imprescindible", "Leyenda de Aldamar"]
const STEP := [0, 14, 45, 110, 240]          ## reputación de cada rango
const PLAN := ["carga", "viaje", "carga", "traslado", "viaje", "captura", "carga", "viaje"]
const WHO := ["Marina", "Teo", "Aitana", "Bruno", "Nuria", "Iker", "Lola", "Damián", "Vera", "Hugo", "Candela", "Saúl", "Irene", "Óscar", "Greta", "Pau", "Olalla", "Ramiro", "Zoe", "Abel"]

## Cargas: qué es, kilos, lo que pierde por cada m/s de golpe, g que aguanta sin sufrir, lo que pierde por segundo y g de más, margen de tiempo,
## paradas, rango que pide y cuánto se paga de más.
const CARGO := [
	{"name": "Tarta de boda", "kg": 35, "hit": 14.0, "g": 0.50, "rate": 16.0, "k": 2.35, "stops": 1, "rank": 0, "pay": 1.25, "tip": "No soporta los frenazos ni las curvas fuertes."},
	{"name": "Caja de vajilla antigua", "kg": 45, "hit": 13.0, "g": 0.62, "rate": 12.0, "k": 2.2, "stops": 1, "rank": 0, "pay": 1.2, "tip": "Un golpe y se queda en trozos."},
	{"name": "Medicinas urgentes", "kg": 12, "hit": 4.0, "g": 9.0, "rate": 0.0, "k": 1.7, "stops": 1, "rank": 0, "pay": 1.15, "tip": "Lo único que importa es llegar a tiempo."},
	{"name": "Pescado fresco", "kg": 70, "hit": 4.0, "g": 1.2, "rate": 4.0, "k": 1.78, "stops": 1, "rank": 0, "pay": 1.0, "tip": "Con el calor que hace, no puede esperar."},
	{"name": "Piezas de motor", "kg": 140, "hit": 2.5, "g": 9.0, "rate": 0.0, "k": 1.92, "stops": 1, "rank": 0, "pay": 1.0, "tip": "Aguantan todo, pero pesan: el coche frenará peor."},
	{"name": "Flores para el teatro", "kg": 25, "hit": 7.0, "g": 0.72, "rate": 8.0, "k": 1.98, "stops": 1, "rank": 0, "pay": 1.05, "tip": "Se marchitan y se vuelcan."},
	{"name": "Pan de la mañana", "kg": 40, "hit": 4.0, "g": 1.0, "rate": 4.0, "k": 1.95, "stops": 3, "rank": 0, "pay": 1.1, "tip": "Tres paradas seguidas: busca la mejor línea entre ellas."},
	{"name": "Equipo de música", "kg": 90, "hit": 9.0, "g": 0.80, "rate": 7.0, "k": 2.0, "stops": 1, "rank": 1, "pay": 1.25, "tip": "Esta noche hay concierto y sin altavoces no suena."},
	{"name": "Correo del polígono", "kg": 60, "hit": 3.0, "g": 9.0, "rate": 0.0, "k": 1.82, "stops": 4, "rank": 1, "pay": 1.25, "tip": "Cuatro buzones y el reloj en marcha."},
	{"name": "Cuadro del museo", "kg": 30, "hit": 16.0, "g": 0.60, "rate": 11.0, "k": 2.2, "stops": 1, "rank": 2, "pay": 1.7, "tip": "Vale más que tu coche. Ni un roce."},
	{"name": "Un acuario con peces", "kg": 110, "hit": 12.0, "g": 0.42, "rate": 18.0, "k": 2.4, "stops": 1, "rank": 2, "pay": 1.8, "tip": "El agua se mueve más de lo que crees."},
	{"name": "Neveras del hospital", "kg": 80, "hit": 8.0, "g": 1.0, "rate": 6.0, "k": 1.58, "stops": 2, "rank": 3, "pay": 1.9, "tip": "Dos hospitales, poco tiempo y nada de golpes."}]

## Viajeros: qué quieren de ti
const MOOD := {
	"prisa": {"name": "Llega tarde", "k": 1.72, "start": 62.0, "rank": 0, "pay": 1.15, "tip": "Quiere llegar cuanto antes. No le importa cómo."},
	"calma": {"name": "Viaja con calma", "k": 2.7, "start": 84.0, "rank": 0, "pay": 1.0, "tip": "Conduce suave y respeta los límites."},
	"mareo": {"name": "Se marea", "k": 2.4, "start": 78.0, "rank": 0, "pay": 1.1, "tip": "Las curvas, despacio. En las rectas puedes correr."},
	"caña": {"name": "Busca emociones", "k": 2.3, "start": 22.0, "rank": 1, "pay": 1.4, "tip": "Derrapes, saltos, velocidad y adelantar por los pelos."}}
const SAY := {
	"hola": {"prisa": ["¡Arranca, que no llego!", "Pisa a fondo, por favor."], "calma": ["Buenas. Sin prisa, ¿eh?", "Qué día tan bonito para pasear."], "mareo": ["Aviso: me mareo enseguida.", "Despacito en las curvas, te lo ruego."], "caña": ["¡Enséñame lo que sabe hacer!", "Aburrirme cuesta propina."]},
	"bien": {"prisa": ["¡Así, así!", "A este paso llego."], "calma": ["Qué gusto de viaje.", "Da gusto ir contigo."], "mareo": ["Voy perfectamente.", "Ni me entero de las curvas."], "caña": ["¡Toma ya!", "¡Otra vez, otra vez!", "¡Esto sí que es conducir!"]},
	"mal": {"prisa": ["¿No puedes ir más deprisa?", "¡Nos adelantan las bicis!"], "calma": ["¡Frena un poco!", "¿Hace falta ir así?"], "mareo": ["Uf… no me encuentro bien.", "Para, para, que lo echo."], "caña": ["Mi abuela conduce mejor.", "Me estoy durmiendo."]},
	"golpe": {"prisa": ["¡Que quiero llegar entero!", "¡Cuidado!"], "calma": ["¡Ay! ¡Mira por dónde vas!", "Casi me da algo."], "mareo": ["¡El estómago!", "Ay, ay, ay…"], "caña": ["¡Eso ha dolido!", "Así no, ¡que me rompes!"]},
	"adiós": {"prisa": ["¡Justo a tiempo, gracias!"], "calma": ["Muy amable. Hasta otra."], "mareo": ["He llegado de una pieza. ¡Gracias!"], "caña": ["¡Repetimos cuando quieras!"]},
	"adiós_mal": {"prisa": ["Ya no hace falta correr. He llegado tarde."], "calma": ["La próxima vez, voy a pie."], "mareo": ["No me hables… necesito aire."], "caña": ["Vaya siesta me has dado."]}}
const TRIP := ["Al teatro", "Al mercado", "A una boda", "Al hospital a ver a su hermana", "A una entrevista de trabajo", "A la playa", "A coger el barco", "A un examen", "A casa después de un turno doble", "Al faro", "A conocer a sus suegros", "A un partido"]
const CRIME := ["Ha desvalijado una joyería del centro", "Se ha llevado la recaudación del mercado", "Conduce un coche que no es suyo", "Se ha saltado tres controles esta semana", "Lleva piezas robadas en el maletero", "Ha chocado y se ha dado a la fuga"]
const NOT_CARS := ["Monoplaza", "Monoplaza clásico", "Prototipo", "Prototipo de montaña", "Stock car", "Camión de raid", "Servicio público", "Buggy", "Hot rod"]
const BIKE_KG := 45      ## lo que cabe en la mochila y atado al asiento
const ONE_SEAT := ["Monoplaza", "Monoplaza clásico", "Prototipo", "Prototipo de montaña", "Stock car", "Time attack", "GT3", "GT de carreras", "Turismo de carreras", "Rallycross"]


# --- Lo conseguido ---------------------------------------------------------------------------------------------------------
static func state() -> Dictionary:
	var w := Goals.state()
	if not w.has("jobs"): w["jobs"] = {}
	var s: Dictionary = w.jobs
	for q in [["done", 0], ["rep", 0], ["paid", 0], ["five", 0], ["kinds", {}], ["taken", [-1, []]]]: if not s.has(q[0]): s[q[0]] = q[1]
	return s


static func rank(rep := -1) -> int:
	var r := int(state().rep) if rep < 0 else rep
	var k := 0
	for i in STEP.size(): if r >= int(STEP[i]): k = i
	return k


static func edition(at := -1.0) -> int: return int((Time.get_unix_time_from_system() if at < 0.0 else at) / PERIOD)


static func left(at := -1.0) -> int: return int(PERIOD - fmod(Time.get_unix_time_from_system() if at < 0.0 else at, PERIOD))


static func take(o: Dictionary) -> void:
	var s := state()
	if int(s.taken[0]) != int(o.ed): s.taken = [int(o.ed), []]
	s.taken[1].append(int(o.i))


static func taken(o: Dictionary) -> bool:
	var t: Array = state().taken
	return int(t[0]) == int(o.ed) and (int(o.i) in t[1] or float(o.i) in t[1])


# --- La tanda ----------------------------------------------------------------------------------------------------------------
## Los encargos de una tanda. Los que piden más rango del que tienes salen igual, cerrados: así se ve lo que espera.
static func list(net: RoadNet, ed: int) -> Array:
	var g := RandomNumberGenerator.new()
	g.seed = hash([ed, "encargos"])
	var used: Array[Vector3] = []
	var goods := []
	var out := []
	for i in PLAN.size():
		var kind: String = PLAN[i]
		var o := {"ed": ed, "i": i, "kind": kind, "who": WHO[g.randi() % WHO.size()], "rank": 0}
		var from := {}
		for t in 40:
			from = _spot(net, g, i % 4 != 2 or kind == "viaje")
			if not used.any(func(p: Vector3) -> bool: return p.distance_to(from.pos) < 260.0): break
		used.append(from.pos)
		o.from = from
		var stops := 1
		match kind:
			"carga":
				var c: Dictionary = CARGO[g.randi() % CARGO.size()]
				while c.name in goods or (i == 0 and c.rank > 0): c = CARGO[g.randi() % CARGO.size()]
				goods.append(c.name)
				o.merge({"cargo": c, "name": c.name, "rank": c.rank, "text": c.tip}, true)
				stops = c.stops
			"viaje":
				var l := MOOD.keys()
				if i == 1: l = ["prisa", "calma", "mareo"]
				var k: String = l[g.randi() % l.size()]
				o.merge({"mood": k, "name": Loc.f("%s · %s", [o.who, Loc.low(String(MOOD[k].name))]), "rank": MOOD[k].rank, "text": Loc.f("%s. %s", [TRIP[g.randi() % TRIP.size()], MOOD[k].tip])}, true)
			"traslado":
				var r := g.randi() % 4      # cuanto más valioso, más rango
				var ids := _cars([380, 520, 640, 760][r], [560, 680, 800, 960][r])
				var id: String = ids[g.randi() % ids.size()]
				o.merge({"car": id, "name": VehicleSpec.peek(id).display_name(), "rank": r, "text": Loc.f("Llévaselo a %s sin un rasguño. El tuyo te espera en el garaje.", o.who)}, true)
			"captura": o.merge({"name": Loc.f("Fugitivo en %s", from.at), "rank": 1, "text": Loc.f("%s. Alcánzalo, golpéalo o enciérralo hasta que se pare.", CRIME[g.randi() % CRIME.size()]), "seed": g.randi() % 100000}, true)
		o.to = []
		if kind != "captura":
			var last: Dictionary = from
			for q in stops:
				var to := {}
				for t in 60:
					to = _spot(net, g, stops > 1 or g.randf() < 0.55)
					var d: float = (to.pos as Vector3).distance_to(last.pos)
					if d > (260.0 if stops > 1 else 750.0) and d < (900.0 if stops > 1 else 3600.0) and not used.any(func(p: Vector3) -> bool: return p.distance_to(to.pos) < 60.0): break
				used.append(to.pos)
				o.to.append(to)
				last = to
		o.km = _length(net, o) / 1000.0
		out.append(o)
	return out


## Lo que se paga sin contar la propina
static func pay(o: Dictionary, r := -1) -> int:
	var k := 1.0
	match o.kind:
		"carga": k = o.cargo.pay
		"viaje": k = MOOD[o.mood].pay
		"traslado": k = 1.15 + 0.28 * int(o.rank)
		"captura": return roundi((2300.0 + 450.0 * rank(r)) / 50.0) * 50
	return roundi((330.0 + 390.0 * float(o.km) + 110.0 * (o.to.size() - 1)) * k * (1.0 + 0.12 * rank(r)) / 10.0) * 10


## Por qué no se puede aceptar ahora con ese coche ("" si se puede)
static func cannot(o: Dictionary, sp: VehicleSpec) -> String:
	if rank() < int(o.rank): return Loc.f("Pide rango «%s»", RANK[int(o.rank)])
	if taken(o): return "Ya lo has hecho"
	if sp.bike:
		if o.kind == "viaje": return "En moto no: tu viajero no lleva casco"
		if o.kind == "captura": return "En moto no: hay que cerrarle el paso con un coche"
		if o.kind == "carga" and int(o.cargo.kg) > BIKE_KG: return Loc.f("No cabe en la moto: son %d kg y como mucho lleva %d", [int(o.cargo.kg), BIKE_KG])
	if o.kind == "viaje" and sp.category in ONE_SEAT: return "Tu coche no lleva asiento para nadie más"
	return ""


## Trayecto entero, parada a parada, para medirlo y poner el tiempo
static func legs(net: RoadNet, o: Dictionary) -> Array:
	var l := []
	var last: Vector3 = o.from.pos
	for t in o.to:
		l.append(net.trace(net.route(last, t.pos), 10.0))
		last = t.pos
	return l


## Lo que se tarda sin pasarse del límite en ningún tramo
static func legal(net: RoadNet, o: Dictionary) -> float:
	var s := 0.0
	var last: Vector3 = o.from.pos
	for t in o.to:
		for q in net.route(last, t.pos): s += absf(float(q[2]) - float(q[1])) / q[0].limit
		last = t.pos
	return s


static func _length(net: RoadNet, o: Dictionary) -> float:
	var d := 0.0
	for t: PackedVector3Array in legs(net, o): for k in t.size() - 1: d += t[k].distance_to(t[k + 1])
	return d


## Un sitio donde arrimarse a la acera
static func _spot(net: RoadNet, g: RandomNumberGenerator, city: bool) -> Dictionary:
	var out := {}
	for t in 5000:
		if t >= 200 and not out.is_empty(): break      # nada perfecto en doscientos intentos: vale lo último que se vio
		var e: RoadNet.Edge = net.edges[g.randi() % net.edges.size()]
		if e.lanes.is_empty() or (e.type > RoadNet.AVENUE if city else e.type != RoadNet.RURAL) or e.length < 70.0: continue
		var s := g.randf_range(e.ia + 16.0, e.length - e.ib - 16.0) if e.length > e.ia + e.ib + 40.0 else e.length * 0.5
		var way := 1 if g.randf() < 0.5 else -1
		var p := RoadNet.level(e, e.side(s, float(e.lanes[-1]) * way))
		out = {"pos": p, "e": e.i, "s": s, "way": way, "at": e.name}
		if _busy(net, p) or net.meta.get("spans", []).any(func(q: Dictionary) -> bool: return int(q.edge) == e.i and s > float(q.s0) - 25.0 and s < float(q.s1) + 25.0): continue
		break
	return out


## Cerca de una quedada, de una carrera o de una ruta no: los círculos se pisarían
static func _busy(net: RoadNet, p: Vector3) -> bool:
	for q in Meets.PLACES: if Vector2(q.bay[0] - p.x, q.bay[1] - p.z).length() < float(q.r) + 35.0: return true
	for r in StreetData.index() + Outlaw.index(): if Vector2(r.pos[0] - p.x, r.pos[2] - p.z).length() < 40.0: return true
	for r in net.meta.routes: if net.via_point(r.via[0]).distance_to(p) < 60.0: return true
	return false


## Coches de calle de una talla, para los traslados
static func _cars(lo: float, hi: float) -> Array:
	var l := Array(VehicleSpec.list_ids()).filter(func(id: String) -> bool:
		var sp := VehicleSpec.peek(id)
		return sp.index >= lo and sp.index <= hi and not sp.category in NOT_CARS)
	return l if l.size() else ["tarvos_seren_gt"]


## Dónde se pone quien espera: en la acera, mirando a la calzada
static func kerb(net: RoadNet, q: Dictionary) -> Array:
	var e := net.edges[int(q.e)]
	var a := RoadNet.level(e, e.side(float(q.s), (e.hw + 1.5) * int(q.way)))
	return [a, (q.pos - a).normalized(), q.pos.y]


## Coche parado junto a la acera, en el sentido de la marcha
static func pose(net: RoadNet, q: Dictionary) -> Transform3D:
	var e := net.edges[int(q.e)]
	return Transform3D(Basis.looking_at(e.dir(float(q.s)) * int(q.way)), q.pos)
