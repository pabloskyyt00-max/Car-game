class_name MeetDrag
extends StreetSession
## Pique de una quedada: los 402 metros de la pista del aeródromo contra un coche de la reunión. El premio lo pone Meets, y solo la primera vez.
const LEVEL := 1
var meet := {}            ## convocatoria
var rival := {}           ## persona y coche (ver Meets.owner_of)
var prize := 0
var result := {}          ## {won, money, fame, xp, notes, again}


## Ficha de la carrera: la recta de siempre, a la hora que sea y sin tráfico
static func card(w: Dictionary) -> Dictionary:
	var r := StreetData.find("cuarto").duplicate(true)
	r.name = Loc.f("Pique con %s", String(w.who).get_slice(" ", 0))
	r.night = 0
	r.traffic = 0
	r.rivals = 1
	return r


func _settle(res: Array) -> Dictionary:
	var won: bool = res[0].player and res[0].finished
	result = {"won": won, "money": 0, "fame": 0, "xp": 0, "notes": [], "again": true}
	var r := Meets.duel_done(meet, rival, won, prize)
	if not r.is_empty():
		result.merge(r, true)
		result.again = false
	return {}
