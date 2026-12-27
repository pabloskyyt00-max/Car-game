class_name Practice
extends RefCounted
## Conducir sin que cuente: ni dinero, ni experiencia, ni desgaste, ni récords. Lo usan el entrenamiento y las salas con amigos.
const BASIC := "solenne_pico"


## Con qué se sale. pick: modelo del catálogo, prestado ("" = el coche en uso). stage: tramo de rally ("" = circuito o carretera).
## El coche propio va con sus mejoras, pero nuevo: el del garaje no se toca.
static func ride(pick := "", stage := "") -> Dictionary:
	var c := Career.current()
	if stage != "": return _rally(pick, String(StageData.info(stage).get("surface", "tierra")), c)
	if pick != "" or c.is_empty():
		var id := pick if pick != "" else BASIC
		return {"vehicle": id, "look": Look.of(VehicleSpec.peek(id).default_paint), "tune": {}, "loan": true}
	return {"vehicle": String(c.id), "look": Look.of_car(c), "tune": _new(Career.tune_of(c)), "loan": false}


static func _rally(pick: String, surface: String, c: Dictionary) -> Dictionary:
	if pick == "" and not c.is_empty() and RallyKit.has_kit(c) and RallyKit.why_not(VehicleSpec.peek(c.id)) == "":
		var t := _new(Career.tune_of(c, true))
		t.compound = RallyKit.tyre_on(surface)
		return {"vehicle": String(c.id), "look": Look.of_car(c, true), "tune": t, "loan": false}
	var id := pick if pick in RallyKit.eligible() else Rally.SCHOOL
	var r := kit(surface)
	return {"vehicle": id, "look": Look.of({"paint": VehicleSpec.peek(id).default_paint, "rally": r, "number": 1}), "tune": {"compound": RallyKit.tyre_on(surface), "rally": r}, "loan": true}


## Preparación de los coches prestados para tramos, con focos por si es de noche
static func kit(surface: String) -> Dictionary:
	var r := RallyKit.standard(surface)
	r.pods = 2
	return r


## Preparación de un coche del garaje como si saliera del taller: sin desgaste ni golpes
static func fresh(t: Dictionary) -> Dictionary: return _new(t.duplicate(true))


static func _new(t: Dictionary) -> Dictionary:
	t.erase("wear")
	t.erase("damage")
	return t


## Entrenamiento en solitario. o: {pick, stage, rivals, level, weather, hour, speed, tyre}
static func cfg(o: Dictionary) -> Dictionary:
	var stage := String(o.get("stage", ""))
	var r := ride(String(o.get("pick", "")), stage)
	if String(o.get("tyre", "")) != "": r.tune.compound = o.tyre
	var c := Game.default_config()
	c.merge({"practice": true, "trial": true, "uid": 0, "vehicle": r.vehicle, "look": r.look, "tune": r.tune, "mode": RaceSession.Mode.PRACTICE, "rivals": int(o.get("rivals", 0)), "kind": GridBuilder.Kind.BALANCED,
		"difficulty": int(o.get("level", 1)), "weather": int(o.get("weather", 0)), "hour": float(o.get("hour", 12.0)), "hour_speed": float(o.get("speed", 0.0)), "options": o.duplicate()}, true)
	if stage != "": c.merge({"mode": RaceSession.Mode.TIME_TRIAL, "stage": stage, "rivals": 0, "laps": 1}, true)
	return c
