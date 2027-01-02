class_name PaceNotes
extends RefCounted
## Las notas del copiloto: cómo se escriben, cómo se cantan y cuándo.
## Nota: [desde, hasta, clase, lado, grado, detalles, metros hasta la siguiente]. Grado 0 es horquilla; de 1 (lenta) a 6 (a fondo).
const DIST := [30, 40, 50, 60, 70, 80, 100, 120, 150, 200, 250, 300, 400]
const NUM := ["", "uno", "dos", "tres", "cuatro", "cinco", "seis"]
const MODS := {"cierra": "cierra", "abre": "abre", "larga": "larga", "corta": "corta", "cuidado": "cuidado", "nocortes": "no cortes"}


static func side(n: Array) -> String:
	return "derecha" if int(n[3]) > 0 else "izquierda"


static func title(n: Array) -> String:
	match n[2]:
		"c": return Loc.t("Horquilla ") + side(n) if int(n[4]) == 0 else Loc.f("%s %d", [Loc.cap(side(n)), int(n[4])])
		"salto": return "Salto largo" if int(n[4]) > 0 else "Salto"
		"rasante": return "Rasante"
		"a_tierra": return "A tierra"
		"a_asfalto": return "A asfalto"
	return "Meta"


static func detail(n: Array) -> String:
	return Loc.list((n[5] as Array).map(func(m: String) -> String: return MODS.get(m, m)))


## Lo que dice el copiloto: nombres de las grabaciones, en orden
static func words(n: Array, link := true) -> Array:
	var o := []
	if "cuidado" in n[5]: o.append("cuidado")
	match n[2]:
		"c": o.append(("horquilla_" if int(n[4]) == 0 else "") + side(n) + ("" if int(n[4]) == 0 else "_%d" % int(n[4])))
		"salto": o.append("salto_largo" if int(n[4]) > 0 else "salto")
		"rasante", "a_tierra", "a_asfalto", "meta": o.append(n[2])
	for m in n[5]: if m != "cuidado": o.append(m)
	if link and n[2] != "meta":
		var d := int(n[6])
		if d < 25: o.append("y")
		else: o.append("d%d" % near(d))
	return o


static func near(d: int) -> int:
	var b: int = DIST[0]
	for x: int in DIST: if absi(x - d) < absi(b - d): b = x
	return b


## Color de cada grado, del rojo de la horquilla al verde de a fondo
static func color(n: Array) -> Color:
	if n[2] == "c": return [Color(0.93, 0.16, 0.12), Color(0.95, 0.30, 0.12), Color(0.97, 0.46, 0.12), Color(0.98, 0.66, 0.15), Color(0.90, 0.82, 0.22), Color(0.58, 0.82, 0.30), Color(0.30, 0.80, 0.42)][int(n[4])]
	return {"salto": Color(0.95, 0.55, 0.12), "rasante": Color(0.75, 0.78, 0.82)}.get(n[2], Color(0.85, 0.87, 0.90))
