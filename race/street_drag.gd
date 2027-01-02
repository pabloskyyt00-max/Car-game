class_name StreetDrag
extends StreetSession
## Reto de carretera a 402 metros: se va a la recta del aeródromo y se corre allí. La apuesta se pagó al aceptar.
var foe := {}
var stake := 0
var result := {}          ## {won, notes: [[texto, créditos], …]}


static func card(f: Dictionary) -> Dictionary:
	var r := StreetData.find("cuarto").duplicate(true)
	r.name = Loc.f("Reto con %s", f.who)
	r.night = 0
	r.traffic = 0
	r.rivals = 1
	return r


func _settle(res: Array) -> Dictionary:
	var won: bool = res[0].player and res[0].finished
	StreetTalk.mark(int(foe.ed), int(foe.i))
	foe.beat = true
	result = {"won": won, "notes": StreetTalk.settle(Loc.f("Reto con %s", foe.who), won, stake, 60 + int(120.0 * float(foe.hard)), "won")}
	return {}
