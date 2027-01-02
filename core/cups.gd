class_name Cups
extends RefCounted
## Competiciones: campeonatos por puntos, resistencia, eventos especiales y el evento del día y de la semana.
## Aquí están las reglas, el calendario, los premios y el progreso; no hay nada de interfaz.

const NORMAL := 0
const ELIM := 1        ## en cada vuelta queda fuera el último
const CHASE := 2       ## salen escalonados: los lentos primero
const DUEL := 3        ## uno contra uno
const TEAM := 4        ## dos equipos: suman los puestos de todos
const LEAD := 5        ## gana quien más tiempo va en cabeza
const CLOCK := 6       ## cada sector da segundos, cada vez menos
const POINTS := [25, 18, 15, 12, 10, 8, 6, 5, 4, 3, 2, 1]
const FAST_POINT := 1
## Parte del premio final según el puesto
const SHARE := [1.0, 0.55, 0.32, 0.16, 0.08]
const AGAIN := 0.35    ## repetir lo que ya se había conseguido paga menos
const TROPHY := ["", "Campeón", "Segundo", "Tercero"]

## rounds: [circuito, vueltas, clima, hora, horas de juego por segundo]
const LIST := [
	{"id": "primer_volante", "kind": "champ", "name": "Copa Primer Volante", "about": "Coches de calle modestos y carreras cortas. Aquí empieza todo el mundo.", "limit": 300, "rivals": 5, "prize": 6000,
		"rounds": [["valdoria", 2, 0, 11.0, 0.0], ["kurohane", 3, 1, 16.0, 0.0], ["desierto", 4, 0, 18.5, 0.0]]},
	{"id": "delantera", "kind": "champ", "name": "Copa Tracción Delantera", "about": "Solo coches que tiran por delante. Gana quien sabe soltar el freno a tiempo.", "limit": 620, "filter": {"drive": ["FWD"]}, "rivals": 5, "prize": 16000,
		"rounds": [["kurohane", 3, 0, 10.0, 0.0], ["puerto", 4, 0, 13.0, 0.0], ["valdoria", 3, 2, 17.0, 0.0]]},
	{"id": "carretera", "kind": "champ", "name": "Trofeo Carretera", "about": "Cuatro citas con coches tranquilos en sitios que no lo son.", "limit": 430, "rivals": 6, "prize": 14000,
		"rounds": [["sierra", 2, 0, 9.5, 0.0], ["valdoria", 3, 1, 12.0, 0.0], ["puerto", 4, 0, 19.0, 0.0], ["landas", 2, 0, 16.0, 0.0]]},
	{"id": "clasicos", "kind": "champ", "name": "Gran Premio de Clásicos", "about": "Cromados, volantes finos y neumáticos de otra época. Prohibido lo posterior a 1975.", "limit": 560, "filter": {"until": 1975}, "rivals": 6, "prize": 30000, "gift": "brennard_lark",
		"rounds": [["montebravo", 2, 0, 11.5, 0.0], ["valdoria", 3, 0, 17.5, 0.0], ["kurohane", 3, 1, 15.0, 0.0], ["sierra", 2, 0, 18.0, 0.0]]},
	{"id": "nacional", "kind": "champ", "name": "Trofeo Nacional", "about": "El primer campeonato serio: cinco pruebas, lluvia incluida.", "limit": 560, "rivals": 7, "prize": 34000,
		"rounds": [["valdoria", 3, 0, 10.0, 0.0], ["desierto", 6, 0, 14.0, 0.0], ["kurohane", 4, 2, 16.0, 0.0], ["puerto", 5, 1, 12.0, 0.0], ["montebravo", 3, 0, 18.0, 0.0]]},
	{"id": "hoshiro", "kind": "champ", "name": "Copa Hoshiro", "about": "La casa pone las reglas: todos en Hoshiro, del kei al gran turismo, hasta su límite.", "limit": 700, "filter": {"brand": ["Hoshiro"]}, "rivals": 7, "prize": 45000, "gift": "hoshiro_shiden",
		"rounds": [["kurohane", 4, 0, 9.0, 0.0], ["sierra", 2, 1, 12.0, 0.0], ["puerto", 5, 0, 21.0, 0.0], ["kurohane", 5, 2, 17.0, 0.0]]},
	{"id": "turismos", "kind": "champ", "name": "Campeonato de Turismos", "about": "Parrilla llena y toques de puertas. La regularidad vale más que una victoria.", "limit": 700, "rivals": 9, "prize": 70000,
		"rounds": [["valdoria", 4, 0, 11.0, 0.0], ["montebravo", 4, 1, 15.0, 0.0], ["puerto", 6, 0, 20.0, 0.0], ["sierra", 3, 0, 17.0, 0.0], ["landas", 3, 5, 13.0, 0.0]]},
	{"id": "integral", "kind": "champ", "name": "Copa Cuatro Ruedas", "about": "Tracción total y mal tiempo asegurado: niebla, lluvia y tormenta.", "limit": 800, "filter": {"drive": ["AWD"]}, "rivals": 6, "prize": 60000,
		"rounds": [["sierra", 3, 4, 8.5, 0.0], ["kurohane", 4, 3, 15.0, 0.0], ["valdoria", 4, 2, 19.5, 0.0], ["sierra", 3, 3, 22.0, 0.0]]},
	{"id": "gt", "kind": "champ", "name": "Serie Gran Turismo", "about": "Superdeportivos en los trazados más rápidos del calendario.", "limit": 860, "rivals": 9, "prize": 160000,
		"rounds": [["montebravo", 5, 0, 12.0, 0.0], ["landas", 3, 0, 17.0, 0.0], ["valdoria", 5, 5, 15.0, 0.0], ["desierto", 8, 0, 20.5, 0.0], ["kurohane", 6, 0, 10.0, 0.0]]},
	{"id": "mundial", "kind": "champ", "name": "Mundial VÉRTICE", "about": "Los siete circuitos, sin límite de prestaciones. No hay nada por encima.", "limit": 999, "rivals": 11, "prize": 450000, "gift": "tarvos_stella",
		"rounds": [["valdoria", 5, 0, 14.0, 0.0], ["kurohane", 6, 1, 11.0, 0.0], ["puerto", 7, 0, 21.0, 0.0], ["sierra", 4, 0, 17.0, 0.0], ["desierto", 10, 0, 13.0, 0.0], ["montebravo", 6, 5, 16.0, 0.0], ["landas", 5, 0, 18.5, 0.0]]},

	{"id": "res_valdoria", "kind": "endu", "name": "Atardecer de Valdoria", "about": "Diez vueltas del sol a los faros. Los neumáticos no duran toda la carrera: hay que parar al menos una vez.", "limit": 560, "rivals": 7, "prize": 26000, "stops": 1, "wear": 90.0,
		"rounds": [["valdoria", 10, 0, 18.5, 1.0 / 300.0]]},
	{"id": "res_noche", "kind": "endu", "name": "Noche de Montebravo", "about": "Doce vueltas a oscuras y a más de doscientos. Una parada obligatoria.", "limit": 700, "rivals": 9, "prize": 60000, "stops": 1, "wear": 60.0,
		"rounds": [["montebravo", 12, 1, 22.0, 1.0 / 400.0]]},
	{"id": "res_landas", "kind": "endu", "name": "24 Minutos de las Landas", "about": "Una vuelta entera al reloj en diez vueltas: amanece, se hace de noche y cambia el tiempo. Dos paradas obligatorias.", "limit": 860, "rivals": 11, "prize": 190000, "stops": 2, "wear": 50.0, "gift": "norrland_rask",
		"rounds": [["landas", 10, 5, 15.0, 1.0 / 60.0]]},

	{"id": "elim_ovalo", "kind": "event", "name": "El último, a la calle", "about": "Óvalo del Desierto. Cada vez que el grupo pasa por meta, el último queda eliminado.", "limit": 560, "rivals": 7, "prize": 12000, "rule": ELIM,
		"rounds": [["desierto", 7, 0, 18.0, 0.0]]},
	{"id": "elim_puerto", "kind": "event", "name": "Eliminación en el puerto", "about": "Lo mismo, pero de noche y entre muros.", "limit": 700, "rivals": 6, "prize": 24000, "rule": ELIM,
		"rounds": [["puerto", 6, 0, 22.0, 0.0]]},
	{"id": "caza_sierra", "kind": "event", "name": "La caza", "about": "Todos salen antes que tú, según lo lentos que sean. Alcánzalos antes de la última curva.", "limit": 700, "rivals": 6, "prize": 22000, "rule": CHASE,
		"rounds": [["sierra", 3, 0, 17.5, 0.0]]},
	{"id": "caza_landas", "kind": "event", "name": "Persecución en las Landas", "about": "La misma idea a doscientos cincuenta por hora.", "limit": 860, "rivals": 8, "prize": 60000, "rule": CHASE,
		"rounds": [["landas", 3, 1, 14.0, 0.0]]},
	{"id": "duelo_imp", "kind": "event", "name": "Duelo: el pequeño indomable", "about": "Un Brennard Imp muy bien llevado. Si le ganas, te lo quedas.", "limit": 340, "rivals": 1, "rival": "brennard_imp", "prize": 2500, "rule": DUEL, "level": 1, "gift": "brennard_imp",
		"rounds": [["kurohane", 3, 0, 16.5, 0.0]]},
	{"id": "duelo_rampart", "kind": "event", "name": "Duelo: la bestia", "about": "Siete litros y ninguna ayuda. Aguanta en las rectas y pásalo en las curvas: si ganas, es tuyo.", "limit": 500, "rivals": 1, "rival": "dunmore_rampart", "prize": 6000, "rule": DUEL, "level": 2, "gift": "dunmore_rampart",
		"rounds": [["montebravo", 3, 0, 18.0, 0.0]]},
	{"id": "duelo_furia", "kind": "event", "name": "Duelo: juicio final", "about": "El Tarvos Furia y su mejor piloto, en el puerto de montaña.", "limit": 925, "rivals": 1, "rival": "tarvos_furia", "prize": 150000, "rule": DUEL, "level": 3,
		"rounds": [["sierra", 4, 0, 19.0, 0.0]]},
	{"id": "diluvio", "kind": "event", "name": "Diluvio en Kurohane", "about": "Tormenta, de noche y sin ver el vértice. Casi todo el agarre que tengas lo pones tú.", "limit": 700, "rivals": 7, "prize": 26000,
		"rounds": [["kurohane", 5, 3, 21.5, 0.0]]},
	{"id": "equipos_valdoria", "kind": "event", "name": "Naranjas contra azules", "about": "Cuatro contra cuatro en Valdoria. De nada sirve ganar si los tuyos llegan los últimos.", "limit": 620, "rivals": 7, "prize": 20000, "rule": TEAM,
		"rounds": [["valdoria", 3, 0, 16.0, 0.0]]},
	{"id": "equipos_landas", "kind": "event", "name": "Seis contra seis", "about": "Parrilla llena en las Landas, con el rebufo repartido entre compañeros.", "limit": 860, "rivals": 11, "prize": 66000, "rule": TEAM,
		"rounds": [["landas", 3, 0, 11.0, 0.0]]},
	{"id": "rey_desierto", "kind": "event", "name": "El rey del óvalo", "about": "Ocho vueltas al Desierto y un solo sitio bueno: el primero. Guárdalo todo el tiempo que puedas.", "limit": 560, "rivals": 7, "prize": 16000, "rule": LEAD,
		"rounds": [["desierto", 8, 0, 18.0, 0.0]]},
	{"id": "rey_montebravo", "kind": "event", "name": "La corona de Montebravo", "about": "Gran turismos, rectas largas y un líder al que le va faltando motor.", "limit": 860, "rivals": 9, "prize": 62000, "rule": LEAD,
		"rounds": [["montebravo", 4, 0, 17.0, 0.0]]},
	{"id": "reloj_kurohane", "kind": "event", "name": "Kurohane contra el reloj", "about": "El tiempo se acaba para todos. La cuestión es para quién antes.", "limit": 560, "rivals": 7, "prize": 18000, "rule": CLOCK,
		"rounds": [["kurohane", 3, 0, 15.0, 0.0]]},
	{"id": "reloj_puerto", "kind": "event", "name": "Último minuto en el puerto", "about": "De noche, entre muros y con la cuenta atrás encima. Aquí un roce sale caro.", "limit": 700, "rivals": 7, "prize": 32000, "rule": CLOCK,
		"rounds": [["puerto", 4, 0, 22.5, 0.0]]},
	{"id": "reloj_sierra", "kind": "event", "name": "Sin margen", "about": "Sin límite de prestaciones en el trazado más largo. Cada sector regala menos que el anterior.", "limit": 999, "rivals": 9, "prize": 95000, "rule": CLOCK,
		"rounds": [["sierra", 3, 0, 18.5, 0.0]]},

	{"id": "moto_mouette", "kind": "moto", "bike": true, "name": "Trofeo Mouette", "about": "El mismo scooter para todos y a todo gas, que son noventa por hora. Más codos que en ninguna otra carrera.", "limit": 999, "filter": {"model": "solenne_mouette"}, "tyre": "Moto calle", "rivals": 7, "prize": 3000,
		"rounds": [["puerto", 2, 0, 11.0, 0.0], ["kurohane", 2, 0, 17.0, 0.0]]},
	{"id": "moto_primera", "kind": "moto", "bike": true, "name": "Copa Primera Moto", "about": "Clásicas, custom y de campo, sin prisas. Para aprender a frenar recto y a tumbar sin miedo.", "limit": 400, "rivals": 5, "prize": 7500,
		"rounds": [["valdoria", 2, 0, 10.5, 0.0], ["kurohane", 3, 0, 15.0, 0.0], ["puerto", 3, 1, 18.0, 0.0]]},
	{"id": "moto_jebi", "kind": "moto", "bike": true, "name": "Copa Jebi", "about": "El mismo megaescúter para todos, dos cascos bajo el asiento y ninguna excusa.", "limit": 999, "filter": {"model": "haneul_jebi"}, "tyre": "Moto deportiva", "rivals": 9, "prize": 12000,
		"rounds": [["kurohane", 3, 0, 9.5, 0.0], ["valdoria", 3, 0, 13.0, 0.0], ["puerto", 4, 0, 19.0, 0.0]]},
	{"id": "moto_media", "kind": "moto", "bike": true, "name": "Trofeo Carretera y Manta", "about": "Trail, turismo y supermoto por los trazados de curvas. Una de las citas, lloviendo.", "limit": 640, "rivals": 7, "prize": 22000,
		"rounds": [["sierra", 2, 0, 10.0, 0.0], ["kurohane", 4, 2, 16.0, 0.0], ["valdoria", 3, 0, 18.5, 0.0], ["puerto", 4, 0, 21.0, 0.0]]},
	{"id": "moto_super", "kind": "moto", "bike": true, "name": "Superbikes VÉRTICE", "about": "Doscientos caballos entre las rodillas y cinco citas. La rueda de delante toca el suelo cuando quiere.", "limit": 740, "rivals": 9, "prize": 85000,
		"rounds": [["valdoria", 4, 0, 11.0, 0.0], ["montebravo", 4, 0, 14.0, 0.0], ["kurohane", 5, 0, 17.0, 0.0], ["landas", 3, 1, 12.0, 0.0], ["sierra", 3, 0, 19.0, 0.0]]},
	{"id": "moto_gp", "kind": "moto", "bike": true, "name": "Gran Premio de Motociclismo", "about": "Prototipos sin matrícula ni límite. No hay nada más rápido sobre dos ruedas.", "limit": 999, "filter": {"from_ix": 700}, "rivals": 9, "prize": 220000,
		"rounds": [["montebravo", 5, 0, 13.0, 0.0], ["valdoria", 5, 0, 15.0, 0.0], ["kurohane", 6, 0, 10.0, 0.0], ["landas", 4, 0, 17.5, 0.0], ["puerto", 6, 0, 20.5, 0.0]]},
	{"id": "moto_duelo", "kind": "moto", "bike": true, "name": "Duelo: la Vanguard del 71", "about": "Una clásica impecable y su dueño, que no la ha soltado en la vida. Gánale en su puerto y te da las llaves.", "limit": 420, "rivals": 1, "rival": "brennard_vanguard", "prize": 3000, "rule": DUEL, "level": 1, "gift": "brennard_vanguard",
		"rounds": [["sierra", 2, 0, 18.5, 0.0]]},
	{"id": "moto_diluvio", "kind": "moto", "bike": true, "name": "Con agua y dos ruedas", "about": "Lluvia en Valdoria. Quien toque el freno de delante tumbado, al suelo.", "limit": 740, "rivals": 6, "prize": 24000,
		"rounds": [["valdoria", 4, 2, 16.5, 0.0]]},
	{"id": "moto_elim", "kind": "moto", "bike": true, "name": "Óvalo: una menos", "about": "Motos pegadas a doscientos y, en cada paso por meta, una que se va a casa.", "limit": 740, "rivals": 7, "prize": 26000, "rule": ELIM,
		"rounds": [["desierto", 7, 0, 17.0, 0.0]]},
	{"id": "moto_equipos", "kind": "moto", "bike": true, "name": "Dos colores", "about": "Cuatro motos contra cuatro en Kurohane. Mira el mono antes de meter la rueda.", "limit": 640, "rivals": 7, "prize": 24000, "rule": TEAM,
		"rounds": [["kurohane", 4, 0, 12.0, 0.0]]},
	{"id": "moto_reloj", "kind": "moto", "bike": true, "name": "Medianoche contra el reloj", "about": "El puerto, de noche y a dos ruedas. Cada sector da unos segundos; cada sector da menos.", "limit": 740, "rivals": 7, "prize": 34000, "rule": CLOCK,
		"rounds": [["puerto", 3, 0, 23.5, 0.0]]},
]


# --- Consulta ------------------------------------------------------------------------------------------------------------
static func by_id(id: String) -> Dictionary:
	if id.begins_with("dia:"): return daily(id.substr(4))
	if id.begins_with("semana:"): return weekly(id.substr(7))
	for d in LIST:
		if d.id == id: return d
	for d in CupGroups.all():
		if d.id == id: return d
	return {}


static func of_kind(k: String) -> Array:
	return LIST.filter(func(d: Dictionary) -> bool: return d.kind == k)


static func state() -> Dictionary:
	var s: Dictionary = SaveGame.data.cups
	for q in [["active", {}], ["best", {}], ["skill", {}], ["skill_gift", 0], ["today", ""], ["week", ""]]:
		if not s.has(q[0]): s[q[0]] = q[1]
	return s


static func active(id: String) -> Dictionary:
	return state().active.get(id, {})


## Mejor puesto final conseguido (0 = nunca terminado)
static func best(id: String) -> int:
	return int(state().best.get(id, 0))


## Campeonato por puntos, sea de coches, de un grupo o de motos
static func series(d: Dictionary) -> bool: return d.kind in ["champ", "group"] or d.kind == "moto" and d.rounds.size() > 1


static func rule(d: Dictionary) -> int:
	return int(d.get("rule", NORMAL))


static func loan(d: Dictionary) -> String:
	return d.get("loan", "")


static func class_for(d: Dictionary) -> String:
	return VehicleSpec.class_of(mini(int(d.limit) - 1, 999))


## Lo que pide la inscripción, en palabras
static func terms(d: Dictionary) -> String:
	if loan(d) != "": return Loc.f("Coche prestado: %s", VehicleSpec.peek(loan(d)).display_name())
	if d.kind == "group": return _group_terms(d)
	if d.get("bike", false) and d.get("filter", {}).has("model"): return Loc.f("Solo %s · preparación de la copa, igual para todos", VehicleSpec.peek(d.filter.model).display_name())
	var o := [Loc.f("Índice máximo %d", int(d.limit)) if int(d.limit) < 999 else "Sin límite de prestaciones"]
	var f: Dictionary = d.get("filter", {})
	if f.has("drive"): o.append(Loc.f("tracción %s", Loc.list(f.drive.map(func(x: String) -> String: return Career.DRIVES[x]))))
	if f.has("brand"): o.append(Loc.f("solo %s", Loc.list(f.brand)))
	if f.has("until"): o.append(Loc.f("hasta %d", int(f.until)))
	if f.has("from_ix"): o.append(Loc.f("de serie, %d o más", int(f.from_ix)))
	if d.get("bike", false): o.push_front("Solo motos")
	return Loc.list(o, " · ")


static func _group_terms(d: Dictionary) -> String:
	var f: Dictionary = d.filter
	if f.has("model"): return Loc.f("Solo %s · preparación de la copa, igual para todos", VehicleSpec.peek(f.model).display_name())
	var cv := Loc.f("de %d a %d CV", [f.cv[0], f.cv[1]]) if int(f.cv[1]) < 1500 else Loc.f("más de %d CV", (int(f.cv[0]) - 1))
	return Loc.f("Solo %s · %s", [f.brand[0], cv]) if f.has("brand") else Loc.t("Coches de calle, ") + cv


## ¿Cumple el modelo las reglas que no dependen de cómo esté preparado?
static func fits(d: Dictionary, sp: VehicleSpec) -> bool:
	if bool(d.get("bike", false)) != sp.bike: return false
	var f: Dictionary = d.get("filter", {})
	if f.has("from_ix") and sp.index < int(f.from_ix): return false
	if f.has("drive") and not sp.drivetrain in f.drive: return false
	if f.has("brand") and not sp.manufacturer in f.brand: return false
	if f.has("until") and sp.year > int(f.until): return false
	if f.has("model") and sp.id != f.model: return false
	if f.has("street") and sp.category in CupGroups.RACE: return false
	if f.has("cv") and (CupGroups.cv(sp) < int(f.cv[0]) or CupGroups.cv(sp) > int(f.cv[1])): return false
	return true


## Por qué no puede correr ese coche ("" si puede). ix: índice tal y como está montado
static func why_not(d: Dictionary, car: Dictionary, ix: int) -> String:
	if loan(d) != "": return ""
	if car.is_empty(): return "Necesitas una moto" if d.get("bike", false) else "Necesitas un coche"
	if d.get("bike", false) != Career.is_bike(car): return "Es una carrera de motos" if d.get("bike", false) else "Es una carrera de coches"
	var sp := VehicleSpec.peek(car.id) if d.get("filter", {}).has("model") else Engines.base_of(car)      # en una monomarca la organización pone el motor
	if not fits(d, sp):
		if d.kind != "group" and not d.get("filter", {}).has("model"): return Loc.f("No cumple: %s", Loc.low(terms(d)))
		var g: Dictionary = d.filter
		if g.has("model"): return Loc.f("Hace falta un %s", VehicleSpec.peek(g.model).display_name())
		if g.has("brand") and not sp.manufacturer in g.brand: return Loc.f("No es un %s", g.brand[0])
		return "Es un coche de competición" if sp.category in CupGroups.RACE else Loc.f("Da %d CV: no es de este grupo", CupGroups.cv(sp))
	if d.get("filter", {}).has("cv"):      # las mejoras cuentan: un motor preparado puede sacarlo del grupo
		var p := roundi(Career.spec_of(car).peak_power().x)
		if p > int(d.filter.cv[1]): return Loc.f("Preparado da %d CV y el máximo son %d", [p, int(d.filter.cv[1])])
	if ix > int(d.limit): return Loc.f("Pasa del índice máximo: %d de %d", [ix, int(d.limit)])
	var k := VehicleSpec.class_of(sp.index)
	if not Career.has_licence(k): return Loc.f("Te falta la licencia %s", k)
	return ""


## Modelos del catálogo que cumplen las reglas, del más cercano al límite al más lejano
static func eligible(d: Dictionary) -> Array:
	var l := []
	for id in VehicleSpec.list_bikes() if d.get("bike", false) else VehicleSpec.list_ids():
		var sp := VehicleSpec.peek(id)
		if fits(d, sp) and sp.index <= int(d.limit): l.append([int(d.limit) - sp.index, id])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return l.map(func(q: Array) -> String: return q[1])


# --- Evento del día y de la semana ---------------------------------------------------------------------------------------
static func day_key() -> String:
	return Time.get_date_string_from_system()


static func week_key() -> String:
	return str(int((Time.get_unix_time_from_datetime_string(day_key()) / 86400.0 + 3.0) / 7.0))      # semanas que empiezan en lunes


## El mismo día sale lo mismo en todos los dispositivos: solo depende de la fecha.
static func daily(key: String) -> Dictionary:
	return _dated("dia:" + key, "Evento del día", hash("vertice-dia-" + key), 1, 4000)


static func weekly(key: String) -> Dictionary:
	return _dated("semana:" + key, "Evento de la semana", hash("vertice-semana-" + key), 2, 15000)


static func _dated(id: String, name_: String, seed_: int, level: int, prize: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var ids := Array(VehicleSpec.list_ids())
	ids.sort()
	var car: String = ids[rng.randi_range(0, ids.size() - 1)]
	var sp := VehicleSpec.load_id(car)
	var t: Dictionary = Circuits.all()[rng.randi_range(0, Circuits.all().size() - 1)]
	var r: int = [NORMAL, NORMAL, ELIM, CHASE, DUEL, TEAM, LEAD, CLOCK][rng.randi_range(0, 7)]
	var w := rng.randi_range(0, 5)
	var laps := clampi(roundi((420.0 if level == 2 else 260.0) / (float(t.ref) * 92.0 / 110.0 * VehicleSpec.lap_from(sp.index) / 92.0)), 2, 9)
	var n: int = {NORMAL: 7, ELIM: 5, CHASE: 5, DUEL: 1, TEAM: 7, LEAD: 7, CLOCK: 7}[r]
	if r == ELIM: laps = n
	var what: String = {NORMAL: Loc.t("Carrera de ") + Career.n_of(laps, "vuelta", "vueltas"), ELIM: "Eliminación: cada vuelta, el último fuera", CHASE: "Persecución: sales el último", DUEL: Loc.t("Duelo a ") + Career.n_of(laps, "vuelta", "vueltas"),
		TEAM: "Carrera por equipos", LEAD: "Rey de la pista: gana quien más tiempo va primero", CLOCK: "Contra el reloj: cada sector da segundos"}[r]
	return {"id": id, "kind": "dated", "name": name_, "about": Loc.f("%s en %s con un %s prestado. Se cobra una vez; mañana habrá otro.", [what, t.name, sp.display_name()]) if level == 1 else Loc.f("%s en %s con un %s prestado y rivales de nivel Profesional. Se cobra una vez por semana.", [what, t.name, sp.display_name()]),
		"limit": 999, "loan": car, "rivals": n, "prize": prize, "rule": r, "level": level, "rounds": [[t.id, laps, w, snappedf(rng.randf_range(8.0, 23.0), 0.5), 0.0]]}


static func dated_done(id: String) -> bool:
	return state().today == id or state().week == id


# --- Inscripción y rivales -----------------------------------------------------------------------------------------------
## Se apunta con un nivel de rivales. Los mismos pilotos y coches corren todas las rondas.
static func enter(id: String, difficulty: int) -> void:
	var d := by_id(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SaveGame.data.id, id, SaveGame.data.stats.races]) if loan(d) == "" else hash(id)
	var pool := _pool(d, rng)
	var lv := clampi(int(d.get("level", difficulty)), 0, 3)
	var q: Array = RaceSession.DIFF[lv]
	var names := RaceSession.NAMES.duplicate()
	GridBuilder._shuffle(names, rng)
	var f := []
	var paints := []
	for i in int(d.rivals):
		var l := Look.random(rng)
		for k in 40:
			if not l.paint in paints: break
			l.paint = rng.randi() % CarVisual.PAINTS.size()
		paints.append(l.paint)
		l.number = (i * 13 + rng.randi() % 9) % 98 + 1
		var top := int(d.limit)
		if loan(d) != "": top = VehicleSpec.peek(loan(d)).index + 3
		elif d.has("rival"): top = VehicleSpec.peek(d.rival).index
		if d.has("match") and not Career.current().is_empty(): top = Perf.index(Career.spec_of(Career.current()), _home()) + 6
		var ix := top - 4 - rng.randi_range(0, 18)
		if d.has("rival"): ix = top
		f.append({"id": pool[i % pool.size()], "name": names[i % names.size()], "look": l, "ix": ix,
			"skill": snappedf(clampf(q[1] + rng.randf_range(-1.0, 1.0) * q[2], 0.3, 1.0), 0.001), "aggr": snappedf(clampf(q[3] + rng.randf_range(-0.15, 0.15), 0.1, 1.0), 0.001), "cons": q[4]})
		if rule(d) == CHASE: f[-1].slow = 0.012 + 0.008 * i      # en la persecución todos son más lentos que tú, lleves lo que lleves
	var n := f.size() + 1
	state().active[id] = {"round": 0, "level": lv, "field": f, "pts": _zeros(n), "wins": _zeros(n), "hist": [], "seed": rng.randi() % 1000000 + 1}
	SaveGame.save_game()


static var _td: TrackData
static func _home() -> TrackData:
	if _td == null: _td = TrackData.load_id(Circuits.HOME)
	return _td


static func _zeros(n: int) -> Array:
	var a := []
	a.resize(n)
	a.fill(0)
	return a


static func _pool(d: Dictionary, rng: RandomNumberGenerator) -> Array:
	if d.has("rival"): return [d.rival]
	var l := eligible(d)
	var common := l.filter(func(id: String) -> bool: return not VehicleSpec.peek(id).odd())
	if common.size() > int(d.rivals) / 2: l = common
	if loan(d) != "":      # contra coches de la misma talla que el prestado
		var me := VehicleSpec.peek(loan(d)).index
		l = Array(VehicleSpec.list_ids()).filter(func(id: String) -> bool: return absi(VehicleSpec.peek(id).index - me) < 130 and not VehicleSpec.peek(id).odd())
	elif rule(d) == CHASE and not Career.current().is_empty():      # coches que de verdad puedan ir algo más despacio que el tuyo
		var me := Engines.base_of(Career.current()).index
		l.sort_custom(func(a: String, b: String) -> bool: return absi(VehicleSpec.peek(a).index - me) < absi(VehicleSpec.peek(b).index - me))
		l = l.slice(0, int(d.rivals) + 3)
	elif d.has("match") and not Career.current().is_empty():      # los más parecidos al tuyo, dentro del grupo
		var me := Engines.base_of(Career.current()).index
		l.sort_custom(func(a: String, b: String) -> bool: return absi(VehicleSpec.peek(a).index - me) < absi(VehicleSpec.peek(b).index - me))
		l = l.slice(0, int(d.rivals) + 2)
	elif not d.has("filter"): l = l.slice(0, maxi(int(d.rivals) + 3, 8))      # de motos hay menos: se repiten modelos
	GridBuilder._shuffle(l, rng)
	return l


static func quit(id: String) -> void:
	state().active.erase(id)
	SaveGame.save_game()


## Orden del campeonato: índices de piloto (0 = tú), por puntos, victorias y último resultado
static func table(a: Dictionary) -> Array:
	var o := range(a.pts.size())
	var last: Array = a.hist[-1] if a.hist.size() else []
	o.sort_custom(func(x: int, y: int) -> bool:
		if int(a.pts[x]) != int(a.pts[y]): return int(a.pts[x]) > int(a.pts[y])
		if int(a.wins[x]) != int(a.wins[y]): return int(a.wins[x]) > int(a.wins[y])
		return _at(last, x) < _at(last, y))
	return o


static func _at(l: Array, x: int) -> int:
	for i in l.size(): if int(l[i]) == x: return i
	return 99 + x


static func driver(a: Dictionary, i: int) -> String:
	return "Tú" if i == 0 else a.field[i - 1].name


## Partida que corresponde a la ronda pendiente
static func config(id: String) -> Dictionary:
	var d := by_id(id)
	var a := active(id)
	var r: Array = d.rounds[int(a.round)]
	var c := Game.default_config()
	var n: int = a.pts.size()
	# Parrilla: sorteada en la primera ronda; después, al revés que la clasificación. En la persecución y el duelo sales el último.
	var g := []
	if int(a.round) > 0:
		g = table(a)
		g.reverse()
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(a.seed)
		g = range(1, n)
		GridBuilder._shuffle(g, rng)
		g.insert(n - 1 if rule(d) in [CHASE, DUEL] else n / 2, 0)
	c.merge({"mode": RaceSession.Mode.RACE, "track": r[0], "laps": int(r[1]), "weather": int(r[2]), "hour": float(r[3]), "hour_speed": float(r[4]), "rivals": n - 1, "difficulty": int(a.level),
		"seed": int(a.seed) + int(a.round) * 77, "cup": id, "field": a.field, "order": g, "rule": rule(d), "stops": int(d.get("stops", 0)), "wear_k": float(d.get("wear", 1.0))}, true)
	if rule(d) == ELIM: c.laps = n - 1
	if d.has("tyre"): c.same = CupGroups.same(d, int(r[2]))
	if loan(d) != "": c.merge({"vehicle": loan(d), "look": Look.of({"paint": VehicleSpec.peek(loan(d)).default_paint}), "uid": 0, "trial": true}, true)
	return c


# --- Resultados y premios ------------------------------------------------------------------------------------------------
static func prize(d: Dictionary, pos: int) -> int:
	if pos < 1 or pos > SHARE.size(): return 0
	return int(roundf(int(d.prize) * SHARE[pos - 1] / 50.0) * 50.0)


## Lo que se cobraría hoy por terminar en ese puesto: la primera vez entero, después una parte
static func payout(d: Dictionary, pos: int) -> int:
	if d.kind == "dated": return 0 if dated_done(d.id) else prize(d, pos)
	var had := best(d.id)
	var p := prize(d, pos)
	if had == 0: return p
	return int(maxf(p * AGAIN, p - prize(d, had) if pos < had else 0.0))


## Apunta una ronda. order: índices de piloto en orden de llegada; fast: quién hizo la vuelta rápida (-1 nadie); out: no terminaron.
## place: puesto que cuenta, si no es el de llegada (por equipos). Devuelve {lines, final: puesto final o 0, points: puntos de cada uno en esta ronda}
static func round_done(id: String, order: Array, fast := -1, out := [], place := 0) -> Dictionary:
	var d := by_id(id)
	var a := active(id)
	var res := {"lines": [], "final": 0, "points": _zeros(a.pts.size()), "gift": ""}
	if a.is_empty(): return res
	for i in order.size():
		var who: int = order[i]
		if who in out: continue
		var p: int = POINTS[i] if i < POINTS.size() else 0
		if who == fast and i < 10 and d.rounds.size() > 1: p += FAST_POINT
		res.points[who] = p
		a.pts[who] = int(a.pts[who]) + p
		if i == 0: a.wins[who] = int(a.wins[who]) + 1
	a.hist.append(order.duplicate())
	a.round = int(a.round) + 1
	if int(a.round) < d.rounds.size():
		SaveGame.save_game()
		return res
	# Última ronda: puesto final, premio y trofeo
	var pos := table(a).find(0) + 1
	if 0 in out and d.rounds.size() == 1: pos = 0
	elif place > 0 and d.rounds.size() == 1: pos = place
	res.final = pos if pos > 0 else 99
	if pos > 0:
		var n := payout(d, pos)
		if n > 0:
			Career.earn(n, Loc.f("%s · %dº", [d.name, pos]))
			res.lines.append([Loc.f("%s: %dº final", [d.name, pos]) if d.rounds.size() > 1 else Loc.f("%s: %dº", [d.name, pos]), n])
		var first: bool = pos == 1 and best(id) != 1 and d.kind != "dated"
		if d.kind == "dated":
			state()["today" if id.begins_with("dia:") else "week"] = id
		elif best(id) == 0 or pos < best(id): state().best[id] = pos
		if first and d.has("gift"): res.lines += _give(d.gift, d.name)
		if first: res.gift = d.get("gift", "")
		var st: Dictionary = SaveGame.data.stats
		if d.kind == "group" and pos == 1 and first: st.group_titles = int(st.get("group_titles", 0)) + 1
		if series(d) and pos == 1: st.titles = int(st.titles) + 1
		if d.kind == "endu" and pos <= 3: st.endurance = int(st.endurance) + 1
	res.table = table(a)
	res.done = a.duplicate(true)
	state().active.erase(id)
	SaveGame.save_game()
	return res


## Coche de premio. Con el garaje lleno se cobra parte de su precio. Un coche regalado se revende por la cuarta parte.
static func _give(car: String, from: String, look := {}) -> Array:
	var sp := VehicleSpec.load_id(car)
	if Career.full():
		var n := int(roundf(sp.price * 0.2 / 100.0) * 100.0)
		Career.earn(n, Loc.f("Garaje lleno: valor del %s", sp.model))
		return [[Loc.f("Garaje lleno: en lugar del %s cobras", sp.display_name()), n]]
	var c := Career.new_car(car, int(look.get("paint", sp.default_paint)))
	c.uid = int(SaveGame.data.next_uid)
	c.gift = from
	if look.size() > 1:
		c.look = look.duplicate()
		c.look.erase("paint")
	SaveGame.data.next_uid = c.uid + 1
	Career.garage().append(c)
	return [[Loc.f("¡Coche nuevo! %s, en tu garaje", sp.display_name()), 0]]


static func titles() -> int:
	return (of_kind("champ") + of_kind("moto").filter(series) + CupGroups.all()).filter(func(d: Dictionary) -> bool: return best(d.id) == 1).size()
