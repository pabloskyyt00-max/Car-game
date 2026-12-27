class_name Auction
extends RefCounted
## Casa de subastas de Aldamar: cada cuarto de hora, otra sesión con ocho lotes. Aquí está todo lo que no se ve: qué sale, quién viene
## a pujar y hasta dónde llega, lo que se paga y lo que se cobra. La puja en vivo la lleva Bidding.
const PERIOD := 900
const LOTS := 8
const FEE := 0.08             ## prima del comprador, encima del martillo
const CUT := 0.10             ## comisión de la casa cuando vendes tú
const FLOOR := 0.97           ## por debajo de esto no se va ningún lote: revenderlo al día siguiente nunca da dinero solo
const SALES := {
	"general": ["Subasta general", "De todo un poco, para todos los bolsillos.", [], ["dia", "calle", "origen", "fino", "potencia"], 0.30],
	"embargo": ["Bienes embargados", "Lo que el juzgado manda vender. Precio de salida bajo y ninguna garantía.", [], ["dia", "calle", "potencia"], 0.62],
	"coleccion": ["Colección privada", "Una nave entera que se deshace, coche a coche.", ["Clásicos", "Muscle cars", "Gran turismo"], ["origen", "fino"], 0.18],
	"flota": ["Fin de contrato", "Coches de empresa y de alquiler, con sus kilómetros a la vista.", ["Urbanos y compactos", "Berlinas y familiares", "Eléctricos", "Todoterrenos y SUV", "Pick-ups, furgonetas y camiones"], ["dia", "origen"], 0.34],
	"boxes": ["Material de carreras", "Equipos que cierran, coches que siguen.", ["Rally", "Competición", "Circuito", "Deportivos"], ["pista", "potencia"], 0.40],
	"gala": ["Noche de gala", "Superdeportivos, lujo y alguna pieza que no se vuelve a ver.", ["Superdeportivos", "Gran turismo", "Deportivos"], ["fino", "origen", "calle"], 0.15],
}
const TIERS := [[0, 14000], [0, 18000], [0, 30000], [24000, 70000], [40000, 120000], [70000, 240000], [140000, 700000], [300000, 1 << 40]]
## Los habituales: nombre, dónde está (sala, teléfono), qué le gusta, cuánto dinero maneja, ritmo, salta, espera al final, se pica
const CAST := [
	["Autos Ribera", "sala", ["Urbanos y compactos", "Berlinas y familiares", "Todoterrenos y SUV"], [0, 90000], 1.5, 0.10, 0.0, 0.0],
	["Doña Remedios", "sala", ["Clásicos", "Berlinas y familiares"], [0, 260000], 2.6, 0.0, 0.7, 0.1],
	["El Zurdo", "sala", ["Muscle cars", "Deportivos", "Pick-ups, furgonetas y camiones"], [0, 140000], 1.1, 0.35, 0.0, 0.8],
	["Montalbán", "sala", ["Clásicos", "Gran turismo"], [20000, 1 << 40], 2.2, 0.15, 0.3, 0.2],
	["Kenia Duarte", "sala", ["Circuito", "Competición", "Rally", "Deportivos"], [0, 400000], 1.4, 0.20, 0.1, 0.5],
	["Teléfono 4", "telefono", ["Superdeportivos", "Gran turismo", "Clásicos"], [60000, 1 << 40], 2.9, 0.25, 0.3, 0.0],
	["Un chaval con sus ahorros", "sala", ["Urbanos y compactos", "Deportivos"], [0, 24000], 1.7, 0.0, 0.0, 0.4],
	["Hermanos Ferrán", "sala", ["Rally", "Todoterrenos y SUV", "Pick-ups, furgonetas y camiones"], [0, 110000], 1.9, 0.10, 0.2, 0.3],
	["La baronesa de Lirio", "sala", ["Superdeportivos", "Gran turismo", "Berlinas y familiares"], [50000, 1 << 40], 2.0, 0.40, 0.1, 0.6],
	["Teléfono 2", "telefono", ["Competición", "Superdeportivos", "Muscle cars"], [30000, 1 << 40], 2.7, 0.10, 0.5, 0.0],
	["Rufo el del polígono", "sala", ["Urbanos y compactos", "Pick-ups, furgonetas y camiones", "Clásicos"], [0, 45000], 1.8, 0.0, 0.4, 0.2],
	["Eventos Costa Norte", "sala", ["Clásicos", "Muscle cars", "Eléctricos"], [15000, 300000], 1.6, 0.15, 0.0, 0.0],
	["Ingrid", "sala", ["Eléctricos", "Circuito", "Superdeportivos"], [0, 500000], 1.3, 0.20, 0.2, 0.4],
]
const FROM := {
	"general": ["Lo vende su único dueño: se muda y no le cabe.", "Viene de un concesionario que lo cogió a cuenta.", "Un regalo que nunca llegó a usarse mucho."],
	"embargo": ["Embargado a un promotor de Puerto Calima que dejó de contestar al teléfono.", "Apareció en el garaje de un piso embargado. No hay papeles del taller.", "Lo retiró la grúa municipal y nadie fue a por él."],
	"coleccion": ["Dormía bajo una funda, en fila con otros treinta.", "El coleccionista lo sacaba un domingo al mes.", "Tiene hasta el recibo de la primera compra."],
	"flota": ["Cuatro años de reuniones por toda la comarca. Revisiones al día.", "Coche de cortesía de un taller. Lo ha conducido todo el mundo.", "Alquiler de playa: arena en las alfombrillas, garantizada."],
	"boxes": ["El equipo cerró en marzo y el camión ya no vuelve.", "Corrió dos temporadas y ganó más de lo que nadie esperaba.", "Era el coche de reserva: siempre listo, casi nunca estrenado."],
	"gala": ["Procede de una casa con más coches que habitaciones.", "Se entregó con guantes blancos y así se ha tratado.", "Pocas veces sale uno a la venta. Y menos, así."],
}
const HIDDEN := {"engine": "el motor quema aceite", "gearbox": "el cambio rasca", "suspension": "la dirección tira hacia un lado", "aero": "tiene un golpe mal reparado"}


# --- La sesión -----------------------------------------------------------------------------------------------------------
static func edition() -> int: return Scrap.now() / PERIOD
static func left() -> int: return PERIOD - Scrap.now() % PERIOD


## Lo guardado. gone: lote -> [quién, por cuánto]; seen: lotes que has mandado revisar; mine: si ya has vendido en esta sesión
static func state() -> Dictionary:
	var d: Dictionary = SaveGame.data.get("auction", {})
	for k in [["ed", 0], ["gone", {}], ["seen", {}], ["mine", false], ["bought", 0], ["sold", 0], ["best", 0]]: if not d.has(k[0]): d[k[0]] = k[1]
	SaveGame.data.auction = d
	if int(d.ed) != edition():
		d.ed = edition()
		d.gone = {}
		d.seen = {}
		d.mine = false
	return d


static func sale_of(ed: int) -> String:
	var g := RandomNumberGenerator.new()
	g.seed = hash("sesion %d" % ed)
	var k := SALES.keys()
	return k[(g.randi() % 2 + ed) % k.size()]      # nunca tres veces seguidas lo mismo


static var _made := []
static var _ed := -1
## Los ocho lotes de esta sesión
static func lots(ed := -1) -> Array:
	if ed < 0: ed = edition()
	if _ed != ed:
		_ed = ed
		_made = []
		for i in LOTS: _made.append(make(ed, i, _made.map(func(l: Dictionary) -> String: return l.car.id)))
	return _made


static func family(sp: VehicleSpec) -> String:
	for f in DealerPages.FAMILIES: if sp.category in DealerPages.FAMILIES[f]: return f
	return ""


static func make(ed: int, i: int, avoid := []) -> Dictionary:
	var g := RandomNumberGenerator.new()
	g.seed = hash("lote %d/%d" % [ed, i])
	var sale := sale_of(ed)
	var want: Array = SALES[sale][2]
	var in_tier := DealerPages.catalogue().filter(func(s: VehicleSpec) -> bool: return s.price >= TIERS[i][0] and s.price < TIERS[i][1] and not s.id in avoid)
	var pool := in_tier.filter(func(s: VehicleSpec) -> bool: return want.is_empty() or family(s) in want)
	if pool.size() < 2: pool = in_tier
	var sp: VehicleSpec = pool[g.randi() % pool.size()]
	var styles: Array = SALES[sale][3]
	var w := Meets.owner_of(sp.id, styles[g.randi() % styles.size()], "", g.randi())
	var c: Dictionary = w.car
	var v := Career.sell_value(c)
	var o := {"i": i, "ed": ed, "sale": sale, "car": c, "seed": g.randi(), "text": FROM[sale][g.randi() % FROM[sale].size()], "worth": v, "bad": "", "good": ""}
	# lo que el folleto no cuenta
	var r := g.randf()
	if r < float(SALES[sale][4]):
		o.bad = HIDDEN.keys()[g.randi() % 4]
		if sp.is_electric() and o.bad == "engine": o.bad = "suspension"
		c.dmg[o.bad] = snappedf(maxf(float(c.dmg[o.bad]), g.randf_range(0.15, 0.55)), 0.01)
	elif r > 0.90:
		for k in ["engine", "lsd", "brakes", "susp"]:
			if c.get("up", {}).has(k) or not sp.upgrades().any(func(u: Array) -> bool: return u[0] == k): continue
			var up: Dictionary = c.get("up", {})
			up[k] = 1
			c.up = up
			c.invested = int(c.get("invested", 0)) + Career.upgrade_price({"id": sp.id}, k, 1)
			o.good = k
			break
	o.est = [_round(v * g.randf_range(0.92, 1.02)), _round(v * g.randf_range(1.18, 1.38))]
	var low := sale == "embargo"
	o.start = _round(v * (g.randf_range(0.30, 0.42) if low else g.randf_range(0.48, 0.66)))
	o.reserve = 0 if low or g.randf() < 0.45 else _round(v * g.randf_range(0.85, 1.04))
	o.rivals = rivals(sp, v, g)
	return o


static func _round(v: float) -> int:
	var s := step(int(v))
	return maxi(s, int(roundf(v / s) * s))


## De cuánto en cuánto se sube
static func step(n: int) -> int:
	for q in [[2000, 100], [6000, 250], [15000, 500], [40000, 1000], [80000, 2500], [200000, 5000], [500000, 10000], [1500000, 25000], [4000000, 50000]]: if n < q[0]: return q[1]
	return 100000


## Quién puja por un coche y hasta dónde. keen: ganas extra (al vender sin reserva viene más gente).
static func rivals(sp: VehicleSpec, v: int, g: RandomNumberGenerator, keen := 1.0) -> Array:
	var f := family(sp)
	var l := range(CAST.size()).filter(func(k: int) -> bool: return v >= int(CAST[k][3][0]) and v <= int(CAST[k][3][1]))
	var score := {}
	for k in l: score[k] = g.randf() + (0.8 if f in CAST[k][2] else 0.0)
	l.sort_custom(func(a: int, b: int) -> bool: return score[a] > score[b])
	l = l.slice(0, 4 + g.randi() % 3)
	var r := []
	for k in l:
		var love: bool = f in CAST[k][2]
		var x := g.randf_range(0.88, 1.18) if love else g.randf_range(0.66, 1.04)
		r.append({"k": k, "who": CAST[k][0], "where": CAST[k][1], "love": love, "cap": v * x * keen, "pace": CAST[k][4], "jump": CAST[k][5], "late": g.randf() < float(CAST[k][6]), "hot": g.randf() < float(CAST[k][7])})
	r.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cap > b.cap)
	r[0].cap = maxf(r[0].cap, v * g.randf_range(FLOOR, 1.04))      # siempre hay quien sabe lo que vale
	return r


# --- Comprar ----------------------------------------------------------------------------------------------------------------
static func total(n: int) -> int: return n + int(roundf(n * FEE / 10.0) * 10.0)


static func gone(i: int) -> Array: return state().gone.get(str(i), [])


static func check_price(o: Dictionary) -> int: return maxi(90, _round(o.worth * 0.012))


static func checked(o: Dictionary) -> bool: return state().seen.has(str(int(o.i)))


## Un mecánico lo mira antes de que salga
static func check(o: Dictionary) -> bool:
	if checked(o) or not Career.spend_extra(check_price(o), "Revisión de un lote"): return false
	state().seen[str(int(o.i))] = true
	SaveGame.save_game()
	return true


## Lo que se sabe del estado, según se haya revisado o no
static func report(o: Dictionary) -> Array:
	if not checked(o): return ["Sin garantía: si tiene algo oculto, lo descubrirás en casa.", 0]
	if o.bad != "": return ["El mecánico avisa: %s. Arreglarlo cuesta %s." % [HIDDEN[o.bad], Career.fmt(Career.repair_cost(o.car))], -1]
	if o.good != "": return ["El mecánico sonríe: lleva una mejora que no sale en el folleto (%s)." % String(VehicleSpec.upgrade(o.good)[1]).to_lower(), 1]
	return ["Revisado: no esconde nada.", 1]


static func cannot_enter(o: Dictionary) -> String:
	if gone(o.i).size(): return "Ya se ha vendido"
	if Career.garage().size() >= int(SaveGame.data.slots): return "Garaje lleno"
	if Career.money() < total(int(o.start)): return "Te faltan %s para la salida" % Career.fmt(total(int(o.start)) - Career.money())
	return ""


## El lote se lo lleva otro, o se retira
static func lose(o: Dictionary, who: String, n: int) -> void:
	state().gone[str(int(o.i))] = [who, n]
	SaveGame.save_game()


## Es tuyo: se paga el martillo más la prima y pasa al garaje. Devuelve su número, o 0.
static func win(o: Dictionary, n: int) -> int:
	if gone(o.i).size() or Career.garage().size() >= int(SaveGame.data.slots): return 0
	var sp := VehicleSpec.peek(o.car.id)
	if not Career.spend(total(n), "Subasta: " + sp.display_name()): return 0
	var c: Dictionary = o.car.duplicate(true)
	c.uid = int(SaveGame.data.next_uid)
	c.paid = total(n)
	SaveGame.data.next_uid = c.uid + 1
	Career.garage().append(c)
	SaveGame.data.current = c.uid
	SaveGame.data.stats.bought = int(SaveGame.data.stats.bought) + 1
	var s := state()
	s.gone[str(int(o.i))] = ["", n]
	s.bought = int(s.bought) + 1
	s.best = maxi(int(s.best), sp.price - total(n))
	Career.check_achievements()
	SaveGame.save_game()
	return c.uid


# --- Vender ------------------------------------------------------------------------------------------------------------------
## Sin reserva viene más gente; con reserva alta, menos, y puede volver a casa
const RESERVES := [["Sin reserva", 0.0, 1.07, "Se vende por lo que den. Atrae a más gente."], ["Reserva prudente", 0.90, 1.0, "Si no llega al 90 % de su valor, vuelve contigo."], ["Reserva alta", 1.08, 0.97, "Solo se va si pagan de más. Puede volver contigo."]]


static func entry(c: Dictionary) -> int: return maxi(60, _round(Career.sell_value(c) * 0.015))


static func cannot_sell(c: Dictionary) -> String:
	if state().mine: return "Ya has vendido uno en esta sesión"
	if Career.garage().size() <= 1 and Career.money() - entry(c) < Career.cheapest(): return "Es tu único coche y no podrías comprar otro"
	var why := Career.cannot_sell(c)
	if why != "": return why
	if Career.money() < entry(c): return "La inscripción cuesta %s" % Career.fmt(entry(c))
	return ""


## Tu coche, hecho lote. Se paga la inscripción, se venda o no.
static func consign(c: Dictionary, res: int) -> Dictionary:
	if cannot_sell(c) != "" or not Career.spend(entry(c), "Inscripción en la subasta"): return {}
	var s := state()
	s.mine = true
	SaveGame.save_game()
	var g := RandomNumberGenerator.new()
	g.seed = hash("venta %d %d" % [edition(), int(c.uid)])
	var sp := VehicleSpec.peek(c.id)
	var v := Career.sell_value(c)
	var fits: bool = SALES[sale_of(edition())][2].is_empty() or family(sp) in SALES[sale_of(edition())][2]
	return {"i": -1, "ed": edition(), "sale": sale_of(edition()), "car": c, "seed": g.randi(), "text": "Lo trae su dueño, aquí presente.", "worth": v, "bad": "", "good": "", "est": [_round(v * 0.95), _round(v * 1.28)],
		"start": _round(v * (0.42 if res == 0 else 0.60)), "reserve": _round(v * float(RESERVES[res][1])) if res > 0 else 0, "rivals": rivals(sp, v, g, float(RESERVES[res][2]) * (1.09 if fits else 1.02)), "mine": true}


static func net(n: int) -> int: return n - int(roundf(n * CUT / 10.0) * 10.0)


## Adjudicado: el coche se va y cobras el martillo menos la comisión
static func sold(o: Dictionary, n: int) -> int:
	var c: Dictionary = o.car
	if Career.car(int(c.uid)).is_empty(): return 0
	Career.earn_sale(net(n), "Subasta: " + VehicleSpec.peek(c.id).display_name())
	Career.garage().erase(c)
	if int(SaveGame.data.current) == int(c.uid): SaveGame.data.current = int(Career.garage()[0].uid) if Career.garage().size() else 0
	SaveGame.data.stats.sold = int(SaveGame.data.stats.sold) + 1
	var s := state()
	s.sold = int(s.sold) + 1
	Career.check_achievements()
	SaveGame.save_game()
	return net(n)
