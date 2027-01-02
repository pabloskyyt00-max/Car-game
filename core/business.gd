class_name Business
extends RefCounted
## Taller abierto al público: clientes con coches averiados o con un encargo, presupuesto, reseñas, fama, local y mecánicos contratados.
## El coche de un cliente es un proyecto del taller como los del desguace (Scrap) con un campo «client»: se desmonta y se arregla de la misma manera.
const PERIOD := 240              ## segundos que dura cada tanda de clientes y de mecánicos en busca de trabajo
## Local: nombre, precio, fama que hace falta, coches de clientes a la vez, mecánicos, texto
const PREMISES := [
	["Sin abrir", 0, 0, 0, 0, ""],
	["Local de barrio", 9000, 0, 2, 1, "Sitio para dos coches de clientes y un mecánico en nómina."],
	["Nave en Las Forjas", 28000, 1, 3, 2, "Tres coches y dos mecánicos. Con sitio para pintar coches enteros."],
	["Nave doble", 80000, 3, 4, 3, "Cuatro coches y tres mecánicos, uno en cada puesto."],
	["Centro de preparación", 200000, 4, 6, 5, "Seis coches y cinco mecánicos. Aquí ya no se viene por casualidad."],
]
const FAME := [["Sin estrenar", 0], ["Se corre la voz", 40], ["Buen taller", 120], ["De confianza", 260], ["Con nombre propio", 480], ["Leyenda del motor", 850]]
const SPECS := {"motor": ["Motorista", "Motor y vano, más deprisa"], "bajos": ["Ruedas y frenos", "Bajos e interior, más deprisa"], "chapa": ["Chapista", "Chapa y pintura, más deprisa"], "todo": ["Polivalente", "Se defiende en todo"]}
const NAMES := ["Remedios", "Aurelio", "Noa", "Iker", "Yolanda", "Santi", "Chelo", "Marçal", "Uxía", "Tomás", "Inés", "Rufino", "Amparo", "Joel", "Lucía", "Fermín", "Naiara", "Paco", "Dolores", "Izan", "Carmela", "Bruno", "Salma", "Teo"]
const SURNAMES := ["Quintana", "Ferrer", "Olmos", "Barrios", "Lozano", "Mestre", "Ugarte", "Pardo", "Salinas", "Novoa", "Roldán", "Cuesta", "Beltrán", "Arjona", "Moya", "Tejero", "Vidal", "Zamora", "Espinosa", "Carranza"]
## Averías: fama mínima, lo que dice el cliente, posibles causas (cada una, piezas que fallan juntas), conservación con la que llegan y si son de coche con motor de explosión (1), eléctrico (2) o de los dos (0)
const FAULTS := {
	"arranca": [0, ["Esta mañana he girado la llave y nada. He llegado tarde a trabajar.", "Lo dejé aparcado el domingo y ya no ha vuelto a arrancar."], [["bateria"], ["arranque"], ["bujias"], ["bomba_comb"], ["centralita"]], [0.03, 0.10], 1],
	"fallo": [0, ["Va a tirones, como si le faltara un cilindro.", "Tiembla en los semáforos y sube las cuestas con la lengua fuera."], [["bujias"], ["inyeccion"], ["carburador"]], [0.26, 0.42], 1],
	"chirrido": [0, ["Chilla como un gato cuando acelero. Me mira todo el barrio.", "Cada mañana, un chirrido que despierta a los vecinos."], [["correa"], ["alternador"], ["polea"]], [0.18, 0.40], 1],
	"calor": [0, ["Se me ha calentado dos veces en la autovía y me da miedo.", "La aguja de la temperatura se va al rojo en cuanto hay atasco."], [["radiador"], ["bomba_agua"]], [0.15, 0.40], 1],
	"aceite": [0, ["Se me ha encendido una luz roja con una lámpara de Aladino.", "Deja manchas de aceite en el garaje y se enciende un testigo."], [["filtro_aceite", "carter"], ["bomba_aceite"]], [0.20, 0.42], 1],
	"escape": [0, ["Suena como un tractor. Mi suegra me oye llegar desde la rotonda.", "Hace un ruido horrible y dentro huele a humo."], [["linea"], ["escape"]], [0.10, 0.34], 1],
	"frena": [0, ["Al frenar chirría y el pedal se va al fondo.", "Frena poco y mal, y tengo que bajar un puerto el sábado."], [["pastilla", "disco"], ["pastilla", "pinza"], ["servofreno"]], [0.12, 0.38], 0],
	"baches": [0, ["En cada bache suena un golpe seco y el coche rebota como una cama.", "Se inclina en las curvas como un barco."], [["amort"], ["brazo"], ["amort", "brazo"]], [0.12, 0.38], 0],
	"vibra": [0, ["A partir de ochenta tiembla el volante.", "Se oye un zumbido de rodar que cada día es más fuerte."], [["neum"], ["buje"], ["llanta"]], [0.10, 0.34], 0],
	"duro": [0, ["Cuesta un mundo girar el volante, y hace un crujido.", "El volante tiene holgura: voy corrigiendo todo el rato."], [["direccion"]], [0.14, 0.40], 0],
	"dentro": [0, ["Mi perro se ha comido el coche por dentro. No es una forma de hablar.", "Me han reventado el coche para robarme una mochila vacía."], [["asiento_i", "asiento_d", "moqueta"], ["asiento_t", "guarnecido"], ["cuadro", "aro"]], [0.02, 0.16], 0],
	"noche": [0, ["Me han parado por llevar las luces rotas.", "Alguien me ha roto las luces en el aparcamiento y no ha dejado ni una nota."], [["faro_i", "faro_d"], ["piloto_i", "piloto_d"], ["faro_i", "piloto_i"]], [0.02, 0.12], 0],
	"luna": [0, ["Una piedra en la autovía y el parabrisas se ha rajado de lado a lado.", "Ha caído una rama y me ha dejado sin cristal."], [["parabrisas"], ["luneta"]], [0.0, 0.08], 0],
	"embrague": [1, ["Acelero, sube de vueltas y el coche no se entera.", "Huele a quemado en las cuestas y las marchas entran a golpes."], [["embrague"], ["embrague", "volante"], ["caja"]], [0.14, 0.38], 1],
	"silbido": [1, ["Silba raro y ya no tiene la fuerza de antes.", "Arriba no empuja nada, y hace un silbido que no hacía."], [["turbo"]], [0.14, 0.40], 1],
	"tictac": [1, ["Hace tic, tic, tic, como una máquina de coser.", "Un tecleo arriba, en el motor, que no se va ni en caliente."], [["valvulas"], ["arboles"]], [0.28, 0.44], 1],
	"cadena": [1, ["En frío suena a cadena de bicicleta suelta.", "Al arrancar cascabelea unos segundos, y cada vez más."], [["distribucion"]], [0.18, 0.42], 1],
	"humo_blanco": [2, ["Echa humo blanco y gasta agua. Antes no gastaba nada.", "Relleno el agua cada semana y no veo por dónde se va."], [["junta"], ["junta", "culata"]], [0.26, 0.38], 1],
	"humo_azul": [2, ["Humo azul al acelerar. El de detrás me pone las largas.", "Gasta un litro de aceite cada semana."], [["piston"], ["sellos"]], [0.28, 0.44], 1],
	"golpeteo": [3, ["Un golpeteo sordo abajo que va con las vueltas. Me han dicho que lo tire.", "Toc, toc, toc al acelerar. En otro taller no han querido ni mirarlo."], [["cojinetes"], ["cojinetes", "ciguenal"]], [0.18, 0.40], 1],
	"tirones": [0, ["Da tirones al salir y se enciende un aviso naranja.", "A ratos se queda sin fuerza y luego vuelve."], [["inversor"], ["centralita"]], [0.30, 0.42], 2],
	"calor_ev": [0, ["En la carga rápida se para solo por temperatura.", "Avisa de que la batería está caliente aunque haga frío."], [["refrigeracion"], ["bomba_agua"], ["radiador"]], [0.15, 0.40], 2],
	"carga": [0, ["Lo enchufo por la noche y por la mañana está igual.", "No carga en ningún sitio, ya he probado tres."], [["cargador"], ["bateria"]], [0.12, 0.28], 2],
	"zumbido": [2, ["Un zumbido que sube con la velocidad, como un avión.", "Suena un silbido eléctrico que antes no estaba."], [["rodamientos"]], [0.16, 0.40], 2],
	"autonomia": [3, ["Antes hacía cuatrocientos kilómetros y ahora no llego ni a la mitad.", "La batería se vacía en un suspiro."], [["modulo_1", "modulo_2"], ["modulo_1"]], [0.05, 0.18], 2],
}
const SERVICE := [["filtro_aceite", "filtro_aire", "bujias"], ["filtro_aceite", "filtro_aire", "correa"], ["pastilla", "disco"], ["neum"], ["filtro_aire", "bujias", "bateria"], ["filtro_aceite", "correa", "bomba_agua"]]
const SERVICE_SAY := ["Le toca la revisión. Quiero piezas nuevas, nada de apaños.", "Nos vamos de viaje y lo quiero a punto.", "Me lo han dejado en herencia y quiero empezar bien con él."]
## Preparaciones: fama, qué piden, piezas de competición, coche con motor de explosión
const PREP := {
	"frenos": [0, ["Voy a rodar en circuito este mes y quiero frenos de verdad.", "Quiero frenar más tarde que mi cuñado."], ["pinza", "pastilla"], false],
	"muelles": [0, ["Lo quiero más bajo y más firme, que pise como uno de carreras.", "En las curvas se tumba. Ponle suspensión de competición."], ["amort"], false],
	"respira": [1, ["Quiero que respire: admisión y escape de competición.", "Que suene, y que se note arriba."], ["admision", "escape", "carburador"], true],
	"turbo": [2, ["Ponle un turbo de competición. El de serie se me ha quedado corto.", "Más soplido. Tú ya me entiendes."], ["turbo"], true],
	"embrague": [1, ["Con tanta salida fuerte el embrague de serie no aguanta. Ponme uno de competición.", "Quiero un embrague que no patine nunca más."], ["embrague"], true],
	"motor": [3, ["Motor abierto y piezas de competición en todo lo que gira. Sin prisas y sin atajos.", "Me presento a una copa y quiero el motor hecho de arriba abajo."], ["piston", "arboles", "valvulas", "ciguenal", "culata"], true],
}
const PAINT_SAY := ["Me he cansado del color. Lo quiero entero en %s.", "Es un regalo y su color favorito es %s. ¿Me lo pintas entero?"]
const POWER_SAY := ["Quiero que dé %d CV como poco. Cómo lo consigas es cosa tuya.", "Me he apostado una cena a que llega a %d CV. No me falles."]
const DENT_SAY := {"frente": ["Un golpe tonto aparcando. Me duele cada vez que lo miro.", "Se me ha cruzado un jabalí. El jabalí está bien."], "zaga": ["Me han dado por detrás en un semáforo.", "He metido marcha atrás y había un bolardo."], "lado": ["Alguien me ha rascado todo el lado en el aparcamiento.", "El garaje es estrecho y la columna no se quita."]}
## Averías que el cliente no ha notado: conviene avisarle antes de tocarlas
const HIDDEN := [["correa"], ["filtro_aire"], ["pastilla"], ["linea"], ["neum"], ["amort"], ["cinturones"], ["filtro_aceite"], ["direccion"]]
const THANKS := {
	5: ["Mejor que el día que lo compré.", "Rápido, limpio y sin sorpresas. Volveré.", "Por fin un taller en el que me fío.", "Ni un ruido. Lo recomiendo a todo el mundo.", "Me lo han devuelto hasta lavado."],
	4: ["Muy bien, aunque alguna pieza no parece nueva.", "Buen trabajo. Volveré.", "Contento, en general."],
	3: ["Funciona, que no es poco.", "Ni bien ni mal. Esperaba algo más."],
	2: ["Han tardado una eternidad.", "Lo han arreglado con piezas viejas y se nota."],
	1: ["No vuelvo ni a mirar el escaparate."],
}
## Lo que se ve sin desmontar nada, con el coche en alto o el capó abierto
const SEEN := {"elevador": ["pastilla", "disco", "pinza", "neum", "llanta", "amort", "brazo", "buje", "linea", "catalizador", "direccion", "diferencial", "transmision", "carter", "filtro_aceite", "refrigeracion"],
	"vano": ["bateria", "radiador", "correa", "polea", "alternador", "servofreno", "filtro_aire", "escape", "bomba_agua", "arranque", "cargador"]}
static var hands := 0            ## coche que está tocando el jugador: el mecánico se aparta mientras tanto
static var touched := {}         ## uid -> lo que ha cambiado un mecánico desde la última vez que se miró


static func defaults() -> Dictionary:
	return {"lv": 0, "name": "", "rep": 0, "sum": 0, "n": 0, "rev": [], "slot": 0, "taken": {}, "staff": [], "hired": {}, "done": 0, "five": 0, "earned": 0, "prep": 0}


static func data() -> Dictionary:
	var d: Dictionary = SaveGame.data.get("business", {})
	var b := defaults()
	if d.is_empty():
		SaveGame.data.business = b
		return b
	for k in b: if not d.has(k): d[k] = b[k]
	return d


static func open_() -> bool:
	return int(data().lv) > 0


static func fame(rep := -1) -> int:
	var r := int(data().rep) if rep < 0 else rep
	var f := 0
	for i in FAME.size(): if r >= int(FAME[i][1]): f = i
	return f


## Media de estrellas (0 si aún no hay reseñas)
static func stars() -> float:
	var d := data()
	return float(d.sum) / int(d.n) if int(d.n) > 0 else 0.0


static func title() -> String:
	var n := str(data().name).strip_edges()
	return n if n != "" else "Taller Vértice"


## Letras de alfabetos sin mayúsculas
static func _sign(c: int) -> bool: return (c > 0x5cf and c < 0x2000) or (c > 0x2e7f and c < 0xd7b0) or (c > 0xf8ff and c < 0xfe00)


## Nombre del local: solo letras, números y signos corrientes
static func rename(t: String) -> void:
	var r := ""
	for ch in t.strip_edges(): if ch.to_lower() != ch.to_upper() or _sign(ch.unicode_at(0)) or ch in "0123456789 .-&'": r += ch
	data().name = r.left(22).strip_edges()
	SaveGame.save_game()


static func cars() -> Array:
	return Scrap.projects().filter(func(p: Dictionary) -> bool: return p.has("client"))


static func room() -> int:
	return int(PREMISES[int(data().lv)][3])


static func cannot_grow() -> String:
	var n := int(data().lv) + 1
	if n >= PREMISES.size(): return "Es el local más grande"
	if fame() < int(PREMISES[n][2]): return Loc.f("Hace falta más fama: «%s»", FAME[int(PREMISES[n][2])][0])
	if Career.free_money() < int(PREMISES[n][1]): return Loc.t("Te faltan ") + Career.fmt(int(PREMISES[n][1]) - Career.free_money())
	return ""


## Abrir el taller o mudarse a un local mayor
static func grow() -> bool:
	if cannot_grow() != "": return false
	var n := int(data().lv) + 1
	if not Career.spend_extra(int(PREMISES[n][1]), Loc.t("Local: ") + PREMISES[n][0]): return false
	data().lv = n
	Career.check_achievements()
	SaveGame.save_game()
	return true


# --- Clientes que esperan -------------------------------------------------------------------------------------------------
static func slot() -> int:
	return Scrap.now() / PERIOD


static func seconds_left() -> int:
	return PERIOD - Scrap.now() % PERIOD


static func _roll() -> void:
	var d := data()
	if int(d.slot) == slot(): return
	d.slot = slot()
	d.taken = {}
	d.hired = {}


static var _board := []
static var _key := [-1, -1, -1]

## Clientes de esta tanda; los atendidos salen como null
static func board() -> Array:
	_roll()
	var k := [slot(), fame(), int(data().lv)]
	if _key != k:
		_key = k
		_board = []
		var used := []
		for i in mini(6, 3 + fame() / 2 + (1 if int(data().lv) > 1 else 0)):
			var p := make(hash("cliente %d %d" % [slot(), i]) & 0x7FFFFFFF, fame(), used)
			used.append(p.id)
			_board.append(p)
	var r := []
	for i in _board.size(): r.append(null if data().taken.has(str(i)) else _board[i])
	return r


static func _pool(f: int) -> Array:
	var lim: Array = [[0, 30000], [0, 48000], [12000, 85000], [18000, 160000], [25000, 380000], [30000, 1 << 40]][f]
	return DealerPages.catalogue().filter(func(s: VehicleSpec) -> bool: return s.scrappable() and s.price >= lim[0] and s.price < lim[1]).map(func(s: VehicleSpec) -> String: return s.id)


## Claves del despiece que corresponden a una raíz («pastilla» son las cuatro)
static func keys_of(id: String, root: String) -> Array:
	return CarParts.of(id).keys().filter(func(k: String) -> bool: return k == root or CarParts.split(k)[0] == root or k.begins_with(root + "_") and k.length() == root.length() + 3)


static func _all(id: String, roots: Array) -> Array:
	var r := []
	for q in roots: for k in keys_of(id, q): if not k in r: r.append(k)
	return r


## Un cliente entero a partir de una semilla: su coche, lo que le pasa y lo que paga
static func make(sd: int, f: int, avoid := [], force_id := "", force_kind := "", force_what := "") -> Dictionary:
	var g := RandomNumberGenerator.new()
	g.seed = sd
	var pool := _pool(f)
	var id: String = pool[g.randi() % pool.size()]
	for q in 8: if id in avoid: id = pool[g.randi() % pool.size()]
	if force_id != "": id = force_id
	var sp := VehicleSpec.load_id(id)
	var ev := sp.is_electric()
	var p := {"uid": 0, "seed": sd, "id": id, "story": "cliente", "text": "", "place": "", "dist": g.randi_range(3, 24), "km": float(g.randi_range(18, 190) * 1000),
		"old_paint": sp.default_paint if g.randf() < 0.5 else g.randi() % CarVisual.PAINTS.size(), "paint": 0, "parts": {}, "body": {}, "engine": "coche", "paid": 0, "spent": 0, "where": "yard", "eta": 0, "itv": false, "finds": {}, "aligned": true}
	p.paint = p.old_paint
	_healthy(p, g)
	var c := {"who": Loc.f("%s %s", [NAMES[g.randi() % NAMES.size()], SURNAMES[g.randi() % SURNAMES.size()]]), "kind": "", "what": "", "say": "", "keys": [], "sus": [], "zones": [], "q": 0, "paint": -1, "cv": 0, "mat": 0, "lab": 0, "pay": 0, "time": 0, "t": 0.0,
		"known": true, "extra": {}, "n": 0, "ops": 0, "cut": 0.0, "hurry": g.randf() < 0.18, "was": {}}
	p.client = c
	var kinds := [["averia", 50], ["revision", 14], ["golpe", 16], ["prep", 14 + 3 * f]]
	if f >= 1 and int(data().lv) > 1: kinds.append(["pintura", 7])
	if f >= 2 and not ev: kinds.append(["potencia", 10])
	var tot := 0
	for q in kinds: tot += int(q[1])
	var r := g.randi() % tot
	for q in kinds:
		r -= int(q[1])
		if r < 0:
			c.kind = q[0]
			break
	if force_kind != "": c.kind = force_kind
	match c.kind:
		"averia": _fault(p, g, f, force_what)
		"revision": _service(p, g, force_what)
		"golpe": _dent(p, g, force_what)
		"prep": _prep(p, g, f, force_what)
		"pintura":
			var to := g.randi() % CarVisual.PAINTS.size()
			while to == int(p.old_paint) or Career.paint_price(to) > 700 + 500 * f: to = g.randi() % CarVisual.PAINTS.size()
			c.what = "pintura"
			c.paint = to
			c.say = PAINT_SAY[g.randi() % PAINT_SAY.size()] % (Loc.f("«%s»", CarVisual.PAINTS[to][0]))
			p.paint = to
			for z in range(1, 15): if p.parts.has("z%d" % z): c.zones.append(z)
		"potencia": _power(p, g)
	if c.kind in ["averia", "revision", "golpe"] and g.randf() < 0.36: _extra(p, g)
	_quote(p, f)
	for k in p.parts: c.was[k] = [p.parts[k][Scrap.C], p.parts[k][Scrap.Q]]
	return p


static func _healthy(p: Dictionary, g: RandomNumberGenerator) -> void:
	var defs := CarParts.of(p.id)
	for k in defs:
		p.parts[k] = [snappedf(g.randf_range(0.70, 0.95), 0.01), Scrap.ST_ON, CarParts.ORIG, 1 if defs[k].st in ["chapa", "interior"] or k.begins_with("llanta") or k.begins_with("neum") else 0]
		if defs[k].has("zone"): p.parts[k][Scrap.C] = 0.9
	var b := {"dents": [], "crush": [0.0, 0.0, 0.0, 0.0], "roof": 0.0, "zr": [], "zh": [], "zb": {}, "age": snappedf(g.randf_range(0.08, 0.34), 0.01), "grime": [0.17, 0.15, 0.12, snappedf(g.randf_range(0.16, 0.48), 0.01)], "moss": 0.0, "burn": [0, 0, 0, 0], "mask": "", "cov": {}, "pay": {}, "pro": {}}
	for i in 16:
		b.zr.append(snappedf(g.randf_range(0.0, 0.05), 0.01))
		b.zh.append(0.0)
	p.body = b


static func _hurt(p: Dictionary, g: RandomNumberGenerator, ks: Array, a: float, b: float) -> void:
	for k in ks: p.parts[k][Scrap.C] = snappedf(g.randf_range(a, b), 0.01)


static func _fault(p: Dictionary, g: RandomNumberGenerator, f: int, force := "") -> void:
	var c: Dictionary = p.client
	var ev := VehicleSpec.peek(p.id).is_electric()
	var l := FAULTS.keys().filter(func(q: String) -> bool:
		var x: Array = FAULTS[q]
		return int(x[0]) <= f and int(x[4]) != (1 if ev else 2) and (x[2] as Array).any(func(s: Array) -> bool: return _fits(p.id, s)))
	c.what = force if force in l else l[g.randi() % l.size()]
	var x: Array = FAULTS[c.what]
	c.say = x[1][g.randi() % (x[1] as Array).size()]
	var sets: Array = (x[2] as Array).filter(func(s: Array) -> bool: return _fits(p.id, s))
	c.keys = _all(p.id, sets[g.randi() % sets.size()])
	if c.what in ["vibra", "baches"]:      # no se rompen las cuatro a la vez: un eje o una rueda
		var ax: Array = [["_di", "_dd"], ["_ti", "_td"], ["_di"], ["_td"]][g.randi() % 4]
		c.keys = c.keys.filter(func(k: String) -> bool: return ax.any(func(e: String) -> bool: return k.ends_with(e)))
	_hurt(p, g, c.keys, x[3][0], x[3][1])
	for s in sets: for k in _all(p.id, s): if not k in c.sus: c.sus.append(k)
	c.known = c.sus.all(func(k: String) -> bool: return int(p.parts[k][Scrap.K]) == 1)


static func _fits(id: String, roots: Array) -> bool:
	return roots.all(func(q: String) -> bool: return not keys_of(id, q).is_empty())


static func _service(p: Dictionary, g: RandomNumberGenerator, force := "") -> void:
	var c: Dictionary = p.client
	var l := SERVICE.filter(func(s: Array) -> bool: return _fits(p.id, s))
	var s: Array = l[g.randi() % l.size()] if force == "" else force.split("+")
	c.what = "+".join(s)
	c.say = SERVICE_SAY[g.randi() % SERVICE_SAY.size()]
	c.keys = _all(p.id, s)
	c.q = CarParts.NEW
	_hurt(p, g, c.keys, 0.42, 0.58)
	for k in c.keys: p.parts[k][Scrap.K] = 1


static func _dent(p: Dictionary, g: RandomNumberGenerator, force := "") -> void:
	var c: Dictionary = p.client
	c.what = ["frente", "zaga", "lado"][g.randi() % 3] if force == "" else force
	c.say = DENT_SAY[c.what][g.randi() % 2]
	var side := g.randi() % 2
	var zs: Array = {"frente": [1, 5 + side, 3], "zaga": [2, 11 + side, 4], "lado": [7 + side, 11 + side, 5 + side]}[c.what]
	zs = zs.filter(func(z: int) -> bool: return p.parts.has("z%d" % z)).slice(0, g.randi_range(1, 3))
	var zm := ZoneMap.load_id(p.id)
	for z in zs:
		for i in g.randi_range(1, 3):
			var q := zm.pick(g, z)
			if q.is_empty(): continue
			var rad := g.randf_range(0.09, 0.19)
			var d: Vector3 = q[1] * rad * g.randf_range(0.15, 0.26)
			var v: Vector3 = q[0]
			p.body.dents.append([snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001), snappedf(rad, 0.001), snappedf(d.x, 0.001), snappedf(d.y, 0.001), snappedf(d.z, 0.001), snappedf(g.randf(), 0.01), z])
		p.body.zr[z] = snappedf(g.randf_range(0.14, 0.30), 0.01)      # el rascazo ha dejado la chapa al aire
		p.parts["z%d" % z][Scrap.C] = 0.6
		c.zones.append(z)
	if c.what != "lado" and g.randf() < 0.5:
		var k: String = ("faro_" if c.what == "frente" else "piloto_") + ["i", "d"][side]
		if p.parts.has(k):
			_hurt(p, g, [k], 0.0, 0.1)
			c.keys = [k]


static func _prep(p: Dictionary, g: RandomNumberGenerator, f: int, force := "") -> void:
	var c: Dictionary = p.client
	var defs := CarParts.of(p.id)
	var can := func(q: String) -> Array: return _all(p.id, PREP[q][2]).filter(func(k: String) -> bool: return defs[k].race)
	var l := PREP.keys().filter(func(q: String) -> bool: return int(PREP[q][0]) <= f and not (PREP[q][3] and VehicleSpec.peek(p.id).is_electric()) and not (can.call(q) as Array).is_empty() and (q != "respira" or keys_of(p.id, "escape").size() > 0))
	c.what = l[g.randi() % l.size()] if force == "" else force
	c.say = PREP[c.what][1][g.randi() % 2]
	c.keys = can.call(c.what)
	c.q = CarParts.RACE
	for k in c.keys: p.parts[k][Scrap.K] = 1


## Pide caballos y no dice cómo. Lo que pide sale de una preparación que ese coche admite de verdad.
static func _power(p: Dictionary, g: RandomNumberGenerator) -> void:
	var c: Dictionary = p.client
	var defs := CarParts.of(p.id)
	var race := func(roots: Array) -> Array: return _all(p.id, roots).filter(func(k: String) -> bool: return defs[k].race)
	var ways := []
	if not (race.call(["admision", "escape", "carburador"]) as Array).is_empty(): ways.append([race.call(["admision", "escape", "carburador"]), {"engine": 1}])
	if not (race.call(["turbo"]) as Array).is_empty(): ways.append([race.call(["turbo"]), {"turbo": 1}])
	if not (race.call(["piston", "arboles", "valvulas", "ciguenal", "culata", "rotor", "sellos"]) as Array).is_empty(): ways.append([race.call(["piston", "arboles", "valvulas", "ciguenal", "culata", "rotor", "sellos"]), {"engine": 2}])
	if ways.is_empty():
		_service(p, g)
		c.kind = "revision"
		return
	var w: Array = ways[g.randi() % ways.size()]
	c.what = "potencia"
	c.plan = w[0]
	c.cv = int(floorf(Perf.tuned(p.id, {"up": w[1]}).peak_power().x * Scrap.power_factor(p) * 0.97 / 5.0) * 5.0)
	c.say = POWER_SAY[g.randi() % 2] % c.cv


static func _extra(p: Dictionary, g: RandomNumberGenerator) -> void:
	var c: Dictionary = p.client
	var l := HIDDEN.filter(func(s: Array) -> bool: return _fits(p.id, s) and not _all(p.id, s).any(func(k: String) -> bool: return k in c.keys or k in c.sus))
	if l.is_empty(): return
	var ks := _all(p.id, l[g.randi() % l.size()])
	if ks.size() >= 4 and ks[0].ends_with("_di"): ks = ks.filter(func(k: String) -> bool: return k.ends_with("_di") or k.ends_with("_dd"))
	_hurt(p, g, ks, 0.22, 0.42)
	c.extra = {"keys": ks, "yes": g.randf() < 0.78, "told": 0, "pay": 0, "lab": 0}


# --- Presupuesto ---------------------------------------------------------------------------------------------------------------
static func scale_of(id: String) -> float:
	return clampf(0.85 + VehicleSpec.peek(id).price / 95000.0, 0.9, 3.6)


## Operaciones de quitar y poner que lleva un trabajo; sacar y meter el motor cuenta como varias
static func ops(p: Dictionary, ks: Array) -> int:
	var s := {}
	for k in ks: for x in Scrap.chain_off(p, k): s[x] = 1
	return 2 * s.size() + (10 if s.has("#motor") else 0)


static func _money(p: Dictionary, ks: Array, zs: Array, q: int, f: int) -> Array:
	var mat := 0.0
	for k in ks: mat += CarParts.price(p.id, k, CarParts.RACE if q == CarParts.RACE else CarParts.NEW)
	for z in zs: mat += Scrap.step_cost(p, 1) + Scrap.step_cost(p, 2) + Scrap.step_cost(p, 3) + Scrap.zone_state(p, z).dents * Scrap.step_cost(p, 0)
	var n := ops(p, ks)
	var lab := (70.0 + 38.0 * n + 135.0 * zs.size()) * scale_of(p.id) * (1.0 + 0.10 * f)
	return [mat + minf(mat * 0.12, 900.0 * scale_of(p.id)), lab, n + 4 * zs.size()]


static func _quote(p: Dictionary, f: int) -> void:
	var c: Dictionary = p.client
	var m := _money(p, c.get("plan", c.keys), c.zones, CarParts.RACE if c.cv > 0 else int(c.q), f)
	var k := 1.35 if c.hurry else 1.0
	c.mat = CarParts._round(m[0])
	c.lab = roundi(m[1] * k * (1.15 if c.cv > 0 else 1.0) / 10.0) * 10
	c.pay = c.mat + c.lab
	c.adv = CarParts._round(c.mat * 0.6) if c.mat >= 1500 else 0      # con mucho material, el cliente adelanta una parte
	c.n = maxi(1, int(m[2]))
	c.time = roundi((420.0 + 17.0 * c.n) * (0.6 if c.hurry else 1.0) / 60.0) * 60
	if not c.extra.is_empty():
		var e := _money(p, c.extra.keys, [], 0, f)
		c.extra.lab = roundi(maxf(30.0, e[1] * 0.75) / 10.0) * 10
		c.extra.pay = CarParts._round(e[0]) + c.extra.lab
		c.extra.n = int(e[2])


## Lo que ha pedido, en pocas palabras
static func brief(p: Dictionary) -> String:
	var c: Dictionary = p.client
	match str(c.kind):
		"revision": return Loc.f("Revisión: %s", list(p, c.keys))
		"golpe": return Loc.f("Chapa y pintura: %s", list(p, zones(p).map(func(z: int) -> String: return "z%d" % z) + c.keys))
		"prep": return Loc.f("Competición: %s", list(p, c.keys))
		"pintura": return Loc.f("Pintar entero: %s", CarVisual.PAINTS[int(c.paint)][0])
		"potencia": return Loc.f("Preparación: %d CV o más", int(c.cv))
	return "Avería por descubrir" if not known(p) else Loc.f("Avería: %s", list(p, c.keys))


## Piezas por su nombre corto y sin repetir: «pastillas, discos de freno»
static func list(p: Dictionary, ks: Array) -> String:
	var l := []
	for k in ks:
		var n: String
		if String(k).begins_with("z"): n = Scrap._low(CarParts.of(p.id)[k].n)
		else:
			var s: Array = CarParts.split(k)
			var root: String = s[0]
			for q in CarParts.CORNER: if String(k).begins_with(q + "_"): root = q
			n = Scrap._low(CarParts.CORNER[root][0] if CarParts.CORNER.has(root) else (CarParts.ENGINE[root][0] if CarParts.ENGINE.has(root) else CarParts.of(p.id)[k].n))
		if not n in l: l.append(n)
	return Loc.list(l)


static func cannot_take(i: int) -> String:
	if not open_(): return "El taller aún no está abierto"
	if board()[i] == null: return "Ya se ha ido"
	if cars().size() >= room(): return "No te queda sitio para otro coche de cliente"
	return ""


## Acepta un encargo: el coche llega por su pie o en la grúa si no anda
static func take(i: int) -> int:
	if cannot_take(i) != "": return 0
	var l: Dictionary = board()[i]
	data().taken[str(i)] = 1
	return adopt(l)


static func adopt(l: Dictionary) -> int:
	var d := Scrap.data()
	var p: Dictionary = l.duplicate(true)
	p.uid = int(d.next)
	d.next = p.uid + 1
	p.how = "rodando" if Scrap.start(p).ok and Scrap._no_road(p) == "" else "grua"
	p.where = "llega"
	d.projects.append(p)
	d.sel = p.uid
	Career.earn_sale(int(p.client.adv), Loc.t("Adelanto para material: ") + VehicleSpec.peek(p.id).display_name())
	SaveGame.save_game()
	return p.uid


## Mira un puesto sin desmontar: se conoce el estado de lo que queda a la vista. Devuelve lo que ha encontrado mal.
static func look(p: Dictionary, st: String) -> Array:
	var r := Scrap.reveal(p, func(k: String) -> bool:
		if not Scrap.on(p, k): return false
		return SEEN[st].any(func(q: String) -> bool: return k in keys_of(p.id, q)))
	SaveGame.save_game()
	return r.filter(func(k: String) -> bool: return float(p.parts[k][Scrap.C]) < 0.5)


## Paneles del encargo (al cargar una partida los números vuelven con decimales)
static func zones(p: Dictionary) -> Array:
	return (p.client.zones as Array).map(func(z: Variant) -> int: return int(z))


## Calidad que se ha pedido para una pieza: lo que se añade después puede ser de cualquiera
static func want(c: Dictionary, k: String) -> int:
	return 0 if k in c.extra.get("keys", []) else int(c.q)


# --- Cómo va el trabajo ------------------------------------------------------------------------------------------------------------
## Si ya se sabe qué tiene (o si vino diciendo qué quería)
static func known(p: Dictionary) -> bool:
	var c: Dictionary = p.client
	if c.known: return true
	if (c.keys as Array).all(func(k: String) -> bool: return int(p.parts[k][Scrap.K]) == 1): c.known = true
	return c.known


## Una pieza del encargo, ¿está como tiene que estar?
static func good(p: Dictionary, k: String) -> bool:
	return Scrap.on(p, k) and _fine(p, k)


static func _fine(p: Dictionary, k: String) -> bool:
	var a: Array = p.parts[k]
	if int(a[Scrap.M]) == Scrap.ST_NONE: return false
	var q := want(p.client, k)
	if q == CarParts.RACE and k in p.client.keys: return int(a[Scrap.Q]) == CarParts.RACE and float(a[Scrap.C]) >= 0.6
	if q == CarParts.NEW and k in p.client.keys: return int(a[Scrap.Q]) >= CarParts.NEW and float(a[Scrap.C]) >= 0.9
	return float(a[Scrap.C]) >= 0.6


static func cv(p: Dictionary) -> int:
	return roundi(Perf.tuned(p.id, Scrap.tune(p)).peak_power().x * Scrap.power_factor(p))


## Lo que falta para poder entregarlo: [pieza o "", texto, puesto]
static func left(p: Dictionary) -> Array:
	var c: Dictionary = p.client
	var defs := CarParts.of(p.id)
	var r := []
	if not known(p): return [["", "Todavía no has dado con la avería", "ficha"]]
	for k in c.keys: if not good(p, k): r.append([k, ("Cambia: " if want(c, k) != CarParts.RACE else "Pon de competición: ") + Scrap._low(defs[k].n) if int(p.parts[k][Scrap.M]) != Scrap.ST_OFF or not _fine(p, k) else Loc.t("Monta: ") + Scrap._low(defs[k].n), defs[k].st])
	var zs := zones(p)
	for z in zs:
		if not Scrap.zone_state(p, z).ok: r.append(["z%d" % z, Loc.f("%s: %s", [defs["z%d" % z].n, Scrap._low(Scrap.zone_text(p, z))]), "chapa"])
	for k in p.parts:
		if k in c.keys: continue
		if not Scrap.on(p, k): r.append([k, Loc.t("Falta montar: ") + Scrap._low(defs[k].n), defs[k].st])
		elif c.was.has(k) and not (k.begins_with("z") and int(k.substr(1)) in zs) and (float(p.parts[k][Scrap.C]) < float(c.was[k][0]) - 0.02 or int(p.parts[k][Scrap.Q]) < int(c.was[k][1])): r.append([k, Loc.t("Traía una pieza mejor: ") + Scrap._low(defs[k].n), defs[k].st])
	if p.engine != "coche": r.append(["", "El motor sigue fuera del coche", "motor"])
	elif r.is_empty():
		var s := Scrap.start(p)
		if not s.ok: r.append(["", s.say, "motor"])
		elif int(c.cv) > 0 and cv(p) < int(c.cv): r.append(["", Loc.f("Da %d CV y ha pedido %d: monta piezas de competición en el motor", [cv(p), int(c.cv)]), "motor"])
	return r


## Lo mismo, como «qué hacer ahora» para la cabecera del taller
static func next_step(p: Dictionary) -> Array:
	var c: Dictionary = p.client
	if not known(p):
		var x := next_check(p)
		return [Loc.f("Dice: «%s» Gira la llave en Papeles o revisa: %s.", [c.say, Scrap._low(CarParts.of(p.id)[x].n)]), CarParts.of(p.id)[x].st, x]
	var l := left(p)
	if l.is_empty(): return [Loc.f("Está listo: entrégaselo a %s.", String(c.who).get_slice(" ", 0)), "ficha", ""]
	for q in l: if q[0] != "" and not Scrap.on(p, q[0]) and Scrap.cannot_mount(p, q[0]) == "": return [q[1] + ".", q[2], q[0]]
	return [l[0][1] + ".", l[0][2], l[0][0]]


## Primera pieza sospechosa sin revisar: antes las que cuesta menos mirar
static func next_check(p: Dictionary) -> String:
	var best := ""
	var n := 1 << 20
	for k in p.client.sus:
		if int(p.parts[k][Scrap.K]) == 1: continue
		var q := Scrap.chain_off(p, k).size()
		if q < n:
			n = q
			best = k
	return best if best != "" else p.client.keys[0]


## ¿Hay que enseñar esta pieza en «solo pendiente»?
static func pending(p: Dictionary, k: String) -> bool:
	var c: Dictionary = p.client
	if k.begins_with("z"): return int(k.substr(1)) in zones(p) and not Scrap.zone_state(p, int(k.substr(1))).ok or not Scrap.on(p, k)
	if not Scrap.on(p, k): return true
	if int(p.parts[k][Scrap.K]) == 0: return not known(p) and k in c.sus
	return k in c.keys and not good(p, k) or float(p.parts[k][Scrap.C]) < 0.5


## De 0 a 1
static func progress(p: Dictionary) -> float:
	var c: Dictionary = p.client
	if not known(p): return 0.0
	var ks: Array = c.get("plan", c.keys)
	var n: int = 1.0 + ks.size() + 2.0 * c.zones.size()
	var ok := 0.0
	for k in ks: ok += 1.0 if _planned(p, k) and Scrap.on(p, k) else (0.5 if _planned(p, k) else 0.0)
	for z in zones(p): ok += 2.0 if Scrap.zone_state(p, z).ok else 0.0
	return clampf((ok + (1.0 if left(p).is_empty() else 0.0)) / n, 0.0, 1.0)


# --- Avisar, entregar o devolver ---------------------------------------------------------------------------------------------
## Se ha visto algo que el cliente no sabe
static func can_tell(p: Dictionary) -> bool:
	var e: Dictionary = p.client.extra
	return not e.is_empty() and int(e.told) == 0 and (e.keys as Array).any(func(k: String) -> bool: return int(p.parts[k][Scrap.K]) == 1 and float(p.parts[k][Scrap.C]) < 0.5)


## Llama al cliente. Si dice que sí, entra en el encargo y en la factura.
static func tell(p: Dictionary) -> bool:
	var c: Dictionary = p.client
	if c.extra.is_empty() or int(c.extra.told) != 0: return false
	c.extra.told = 1 if c.extra.yes else 2
	if c.extra.yes:
		c.keys = c.keys + c.extra.keys
		c.pay = int(c.pay) + int(c.extra.pay)
		c.lab = int(c.lab) + int(c.extra.lab)
		c.n = int(c.n) + int(c.extra.n)
		c.time = int(c.time) + 180
		if c.has("plan"): c.plan = c.plan + c.extra.keys
		for k in c.extra.keys: p.parts[k][Scrap.K] = 1
	SaveGame.save_game()
	return c.extra.yes


## Nota que pondría el cliente y por qué: {stars, why: [textos]}
static func rate(p: Dictionary) -> Dictionary:
	var c: Dictionary = p.client
	var s := 5.0
	var why := []
	var t := 0.0
	var ks: Array = c.get("plan", c.keys) if int(c.cv) == 0 else []
	for k in ks: t += float(p.parts[k][Scrap.C]) / ks.size()
	if ks.size() and t < 0.90:
		s -= 1.0 if t >= 0.78 else 2.0
		why.append(Loc.f("Piezas usadas o reparadas (%d %%)", roundi(t * 100.0)))
	var fin := 1.0
	for z in zones(p): fin = minf(fin, Scrap.zone_quality(p, z))
	if fin < 0.85:
		s -= 1.0
		why.append("La pintura no ha quedado fina")
	if float(c.t) > float(c.time):
		s -= 2.0 if float(c.t) > float(c.time) * 2.0 else 1.0
		why.append("Fuera de plazo")
	if not c.extra.is_empty() and int(c.extra.told) == 0:
		s -= 1.0
		why.append(Loc.f("No le avisaste: %s en mal estado", list(p, c.extra.keys)))
	if washed(p):
		s += 1.0
		why.append("+ Se lo lleva lavado")
	return {"stars": clampi(roundi(s), 1, 5), "why": why}


static func washed(p: Dictionary) -> bool:
	for z in range(1, 15): if p.parts.has("z%d" % z) and not Scrap.zone_state(p, z).steps[0]: return false
	return true


## Cobra, deja la reseña y se lleva el coche. {pay, tip, cut, net, stars, text, why, rep, up}
static func deliver(p: Dictionary) -> Dictionary:
	if not p.has("client") or not left(p).is_empty(): return {}
	var c: Dictionary = p.client
	var d := data()
	var r := rate(p)
	var st: int = r.stars
	var tip := 0
	if st == 5: tip = roundi(int(c.lab) * (0.22 if float(c.t) < float(c.time) * 0.5 else 0.12) / 10.0) * 10
	var cut := roundi(int(c.lab) * float(c.cut) * clampf(float(c.ops) / int(c.n), 0.0, 1.0))
	var g := RandomNumberGenerator.new()
	g.seed = hash("%d %d" % [int(p.seed), st])
	var tx: String = THANKS[st][g.randi() % (THANKS[st] as Array).size()]
	if st == 5 and washed(p) == false and "lavado" in tx: tx = THANKS[5][0]
	if st < 5 and not c.extra.is_empty() and int(c.extra.told) == 0: tx = "A la semana he tenido que volver por otra cosa. Podrían haber avisado."
	elif st < 5 and float(c.t) > float(c.time): tx = THANKS[2][0]
	var size := clampf(0.7 + int(c.lab) / 1800.0, 0.8, 2.4)
	var gain := roundi([0, -16, -8, 1, 5, 10][st] * size)
	var was := fame()
	d.rep = maxi(0, int(d.rep) + gain)
	d.sum = int(d.sum) + st
	d.n = int(d.n) + 1
	d.done = int(d.done) + 1
	if st == 5: d.five = int(d.five) + 1
	if c.kind in ["prep", "potencia"]: d.prep = int(d.prep) + 1
	var net := int(c.pay) + tip - cut - int(p.spent)
	d.earned = int(d.earned) + net
	d.rev.push_front({"who": c.who, "st": st, "tx": tx, "id": p.id})
	if d.rev.size() > 14: d.rev.resize(14)
	Career.earn(int(c.pay) + tip - cut - int(c.adv), Loc.t("Cliente: ") + VehicleSpec.peek(p.id).display_name())
	Career.add_xp(40 + mini(260, int(c.lab) / 12))
	_gone(p)
	var got := Career.check_achievements()
	SaveGame.save_game()
	return {"done": got, "pay": int(c.pay), "adv": int(c.adv), "tip": tip, "cut": cut, "spent": int(p.spent), "net": net, "stars": st, "text": tx, "why": r.why, "rep": gain, "up": fame() if fame() > was else -1, "who": c.who}


static func _gone(p: Dictionary) -> void:
	for s in data().staff: if int(s.uid) == int(p.uid): _free(s)
	var d := Scrap.data()
	d.projects.erase(p)
	d.sel = int(d.projects[0].uid) if d.projects.size() else 0


## Lo que cuesta devolver un coche a medias: piezas que faltan, desmontadas o peores que las suyas
static func harm(p: Dictionary) -> int:
	var t := 0.0
	for k in p.parts:
		var a: Array = p.parts[k]
		var w: Array = p.client.was.get(k, [0.8, 0])
		var full := CarParts.price(p.id, k, CarParts.RACE if int(w[1]) == CarParts.RACE else CarParts.NEW)
		if int(a[Scrap.M]) == Scrap.ST_NONE: t += full * maxf(0.4, float(w[0]))
		else:
			if int(a[Scrap.M]) == Scrap.ST_OFF: t += 18.0
			t += full * maxf(0.0, float(w[0]) - float(a[Scrap.C]))
	return CarParts._round(t) if t > 0.0 else 0


## Para devolverlo hay que poder pagar los daños y el adelanto
static func cannot_give_back(p: Dictionary) -> String:
	var n := harm(p) + int(p.client.adv)
	return "" if Career.money() >= n else Loc.f("Te faltan %s para responder por el coche", Career.fmt(n - Career.money()))


## Se lo lleva sin arreglar: no paga, cobra los daños y lo cuenta. Devuelve lo pagado, o -1 si no se ha podido.
static func give_back(p: Dictionary) -> int:
	if cannot_give_back(p) != "": return -1
	var n := harm(p) + int(p.client.adv)
	var d := data()
	if n > 0: Career.spend(n, "Coche de cliente sin terminar")
	var hard := harm(p) > 0 or float(p.client.t) > float(p.client.time)
	d.rep = maxi(0, int(d.rep) - (14 if hard else 5))
	if hard:
		d.sum = int(d.sum) + 1
		d.n = int(d.n) + 1
		d.rev.push_front({"who": p.client.who, "st": 1, "tx": Loc.t("Me lo han devuelto sin arreglar. ") + Loc.t(THANKS[1][0]), "id": p.id})
		if d.rev.size() > 14: d.rev.resize(14)
	_gone(p)
	SaveGame.save_game()
	return n


## El plazo solo corre mientras se juega
static func tick(dt: float) -> void:
	for p in cars(): if p.where == "taller": p.client.t = float(p.client.t) + dt


# --- Mecánicos ----------------------------------------------------------------------------------------------------------------------
static func staff() -> Array:
	return data().staff


static func staff_max() -> int:
	return int(PREMISES[int(data().lv)][4])


## Tres personas buscan trabajo en cada tanda
static func applicants() -> Array:
	_roll()
	var r := []
	for i in 3:
		var g := RandomNumberGenerator.new()
		g.seed = hash("mecánico %d %d" % [slot(), i])
		var lv := clampi(1 + g.randi() % (1 + mini(4, 1 + fame() * 2 / 3)), 1, 5)
		var s := {"id": hash("%d %d" % [slot(), i]) & 0x7FFFFFFF, "n": Loc.f("%s %s", [NAMES[g.randi() % NAMES.size()], SURNAMES[g.randi() % SURNAMES.size()]]), "spec": SPECS.keys()[g.randi() % 4], "lv": lv, "xp": 0, "uid": 0, "t": 0, "say": "", "jobs": 0}
		r.append(null if data().hired.has(str(i)) else s)
	return r


static func fee(s: Dictionary) -> int:
	return 400 + 600 * int(s.lv) * int(s.lv)


## Parte de la mano de obra que se lleva
static func cut_of(s: Dictionary) -> float:
	return 0.20 + 0.04 * int(s.lv)


static func cannot_hire(i: int) -> String:
	if applicants()[i] == null: return "Ya trabaja aquí"
	if staff().size() >= staff_max(): return "No cabe nadie más en este local"
	var n := fee(applicants()[i])
	if Career.free_money() < n: return Loc.t("Te faltan ") + Career.fmt(n - Career.free_money())
	return ""


static func hire(i: int) -> bool:
	if cannot_hire(i) != "": return false
	var s: Dictionary = applicants()[i]
	if not Career.spend_extra(fee(s), Loc.t("Contrato: ") + s.n): return false
	data().hired[str(i)] = 1
	staff().append(s)
	Career.check_achievements()
	SaveGame.save_game()
	return true


static func fire(s: Dictionary) -> void:
	staff().erase(s)
	SaveGame.save_game()


static func worker(uid: int) -> Dictionary:
	for s in staff(): if int(s.uid) == uid and uid > 0: return s
	return {}


static func assign(s: Dictionary, p: Dictionary) -> void:
	var o := worker(int(p.uid))
	if not o.is_empty(): _free(o)
	s.uid = int(p.uid)
	s.t = Scrap.now()
	s.say = "Se pone con ello"
	s.stuck = false
	p.client.cut = cut_of(s)
	if p.where == "llega": p.where = "taller"      # lo mete en el taller quien se va a poner con él
	SaveGame.save_game()


static func _free(s: Dictionary) -> void:
	s.uid = 0
	s.say = ""
	s.stuck = false


static func release(s: Dictionary) -> void:
	_free(s)
	SaveGame.save_game()


static func next_level(s: Dictionary) -> int:
	return 90 * int(s.lv) * int(s.lv)


## Lo siguiente que haría un mecánico: [qué, pieza o panel]. Vacío, ha terminado; «no», no puede seguir.
static func next_op(p: Dictionary) -> Array:
	var c: Dictionary = p.client
	if not known(p): return ["mirar", ""]
	var ks: Array = c.get("plan", c.keys)
	for k in ks:
		if _planned(p, k): continue      # la buena ya está puesta o en la bandeja
		if Scrap.on(p, k):
			var ch := Scrap.chain_off(p, k)
			return ["sacar", ""] if ch[0] == "#motor" else ["quitar", ch[0]]
		return ["pedir", k]
	for k in p.parts: if int(p.parts[k][Scrap.M]) == Scrap.ST_NONE: return ["pedir", k]
	var shut := false
	for k in p.parts:
		if int(p.parts[k][Scrap.M]) != Scrap.ST_OFF: continue
		var why := Scrap.cannot_mount(p, k)
		if why == "": return ["poner", k]
		if "sacar el motor" in why: shut = true
	if p.engine != "coche":
		var why := Scrap.cannot_drop_engine(p)
		return ["meter", ""] if why == "" else ["no", why]
	if shut:
		for x in Scrap.engine_chain(p): return ["sacar", ""] if x == "#motor" else ["quitar", x]
	for z in zones(p): if not Scrap.zone_state(p, z).ok: return ["pintar", str(z)]
	if left(p).size(): return ["no", left(p)[0][1]]
	if not washed(p): return ["lavar", ""]
	return []


static func _planned(p: Dictionary, k: String) -> bool:
	if p.client.has("plan") and k in p.client.plan and not k in p.client.extra.get("keys", []):
		return int(p.parts[k][Scrap.M]) != Scrap.ST_NONE and int(p.parts[k][Scrap.Q]) == CarParts.RACE
	return _fine(p, k)


static func op_time(s: Dictionary, op: Array, p: Dictionary) -> float:
	var t: float = {"mirar": 45.0, "sacar": 30.0, "meter": 30.0, "quitar": 9.0, "poner": 9.0, "pedir": 4.0, "pintar": 55.0, "lavar": 30.0}.get(op[0], 5.0)
	var st := "chapa" if op[0] in ["pintar", "lavar"] else ("motor" if op[0] in ["sacar", "meter", "mirar"] else String(CarParts.of(p.id)[op[1]].st) if op[1] != "" else "")
	var mine: bool = s.spec == "motor" and st in ["motor", "vano"] or s.spec == "bajos" and st in ["elevador", "interior"] or s.spec == "chapa" and st == "chapa"
	return t * (1.25 - 0.12 * int(s.lv)) * (0.65 if mine else (0.85 if s.spec == "todo" else 1.0))


## Hace una operación con las mismas reglas que el jugador. Devuelve lo que cuenta, o "" si no ha podido.
static func do_op(p: Dictionary, op: Array) -> String:
	var c: Dictionary = p.client
	var nm: String = Scrap._low(CarParts.of(p.id)[op[1]].n) if op[1] != "" and op[0] in ["quitar", "poner", "pedir"] else ""
	match op[0]:
		"mirar":
			for k in c.keys + c.extra.get("keys", []): p.parts[k][Scrap.K] = 1
			c.known = true
			var t := Loc.t("Ha encontrado la avería: ") + list(p, c.keys)
			if not c.extra.is_empty() and int(c.extra.told) == 0: t += Loc.t(". Y ha llamado al cliente por otra cosa: ") + Loc.t("que sí, que se arregle" if tell(p) else "que lo deje como está")
			return t
		"sacar": return "Ha sacado el motor" if Scrap.lift_engine(p) else ""
		"meter": return "Ha vuelto a meter el motor" if Scrap.drop_engine(p) else ""
		"quitar": return Loc.t("Quita: ") + nm if Scrap.remove(p, op[1]).ok else ""
		"poner": return Loc.t("Monta: ") + nm if Scrap.mount(p, op[1]) else ""
		"pedir":
			var q := CarParts.NEW
			if (want(c, op[1]) == CarParts.RACE and op[1] in c.keys or c.has("plan") and op[1] in c.plan and not op[1] in c.extra.get("keys", [])) and CarParts.of(p.id)[op[1]].race: q = CarParts.RACE
			return Loc.t("Pide: ") + nm if Scrap.buy_part(p, op[1], q) else ""
		"pintar": return Loc.t("Termina: ") + Scrap._low(ZoneMap.NAMES[int(op[1])]) if Scrap.staff_zone(p, int(op[1])) else ""
		"lavar":
			for z in range(1, 15):
				if not p.parts.has("z%d" % z) or p.body.pro.has(str(z)): continue
				var v: Array = p.body.cov.get(str(z), [0.0, 0.0, 0.0, 0.0])
				v[0] = 1.0
				p.body.cov[str(z)] = v
			return "Lo ha dejado lavado"
	return ""


## Avanza lo que hayan hecho los mecánicos desde la última vez, también con el juego cerrado. Devuelve avisos para enseñar.
static func work(limit := 60) -> Array:
	var out := []
	var d := data()
	var any := false
	for s in d.staff:
		if int(s.uid) == 0: continue
		var p := Scrap.project(int(s.uid))
		if p.is_empty() or not p.has("client"):
			_free(s)
			continue
		if p.where != "taller" or int(p.uid) == hands:
			s.t = Scrap.now()
			continue
		s.t = maxi(int(s.t), Scrap.now() - 43200)
		for i in limit:
			var op := next_op(p)
			if op.is_empty() or op[0] == "no":
				s.t = Scrap.now()
				var t := "Terminado: listo para entregar" if op.is_empty() else String(op[1])
				if s.say != t:
					s.say = t
					any = true
					if op.is_empty():
						s.jobs = int(s.jobs) + 1
						out.append(Loc.f("%s ha terminado el %s de %s", [String(s.n).get_slice(" ", 0), VehicleSpec.peek(p.id).model, p.client.who]))
				break
			var dt := ceili(op_time(s, op, p))
			if Scrap.now() - int(s.t) < dt: break
			SaveGame.hold = true
			var r := do_op(p, op)
			SaveGame.hold = false
			any = true
			if r == "":
				s.t = Scrap.now()
				if not s.get("stuck", false): out.append(Loc.f("%s no puede seguir: no hay dinero para %s", [String(s.n).get_slice(" ", 0), "pintura" if op[0] == "pintar" else "piezas"]))
				s.stuck = true
				s.say = "Esperando dinero para material"
				break
			s.stuck = false
			s.t = int(s.t) + dt
			s.say = r
			s.xp = int(s.xp) + 1
			p.client.ops = int(p.client.ops) + (1 if op[0] in ["quitar", "poner"] else (6 if op[0] in ["sacar", "meter"] else (4 if op[0] == "pintar" else 0)))
			var tz: Array = touched.get(int(p.uid), [])
			if op[0] == "pintar": tz.append(int(op[1]))
			touched[int(p.uid)] = tz
			if int(s.lv) < 5 and int(s.xp) >= next_level(s):
				s.xp = 0
				s.lv = int(s.lv) + 1
				out.append(Loc.f("%s sube a nivel %d", [String(s.n).get_slice(" ", 0), int(s.lv)]))
	if any: SaveGame.save_game()
	return out
