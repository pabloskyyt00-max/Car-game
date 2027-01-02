class_name SchoolPages
extends RefCounted
## Autoescuela: la lista de lecciones, la ficha de cada una y la nota al acabar. Las reglas y los premios están en School y Lesson.
const COLS := [Kit.DIM, Color(0.86, 0.55, 0.32), Color(0.80, 0.84, 0.90), Color(1.0, 0.80, 0.25)]
## Qué se puntúa en cada una, para enseñarlo antes de empezar
const ABOUT := {
	"pedales": ["Mantener entre 50 y 60 km/h", "Frenar con suavidad", "Parar dentro del recuadro"],
	"marcha": ["Entrar recto", "Quedar centrado", "Sin tirar conos y en menos de medio minuto"],
	"umbral": ["Distancia hasta parar", "Ruedas sin bloquear", "Frenar en línea recta"],
	"trazada": ["Pisar las nueve marcas azules", "Sin salirte de la pista", "Buen ritmo"],
	"cambio": ["Subir de marcha en la zona roja", "Reducir de una en una al frenar", "Acabar en segunda por debajo de 60"],
	"lanzada": ["De 0 a 100 km/h", "Que las ruedas no patinen"],
	"salida": ["Acelerar sin que patinen las ruedas", "Que la cola no se mueva", "Buen ritmo"],
	"trompo": ["Salvar el coche en cada placa", "Sin golpes"],
	"mojado": ["Rodar sin deslizar", "Dentro de la pista", "Buen ritmo"],
	"rebufo": ["Cinco segundos dentro del rebufo", "Adelantar antes de la llegada", "Sin roces"],
	"derrape": ["Tiempo total de lado", "Aguantar uno largo", "Sin trompos ni salidas"],
	"examen": ["Ir por la trazada", "Sin golpes ni salidas", "Suavidad", "Ritmo"],
}
const EXTRA := {"umbral": "El antibloqueo va quitado. Con teclado se hace a toques cortos y rápidos.", "pedales": "Con teclado, frena a toques.", "salida": "Sin control de tracción ni de estabilidad.", "lanzada": "Sin control de tracción. Con teclado, da el gas a toques.",
	"cambio": "Aunque juegues en automático, en esta lección cambias tú.", "derrape": "El coche lleva el kit de giro de las pruebas de derrape.", "trompo": "Sin control de estabilidad. La placa te tira hacia un lado distinto cada vez."}
var m: Control
var _last := {}


func _init(main: Control) -> void:
	m = main


func home_name() -> String:
	var n := School.count(1)
	return Loc.t("Autoescuela") + (Loc.f(" (%d/%d)", [n, School.LIST.size()]) if n > 0 and n < School.LIST.size() else "")


func page_school() -> void:
	var w := minf(1500.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe())
	var v: VBoxContainer = m._panel(w, "Autoescuela", "Lecciones cortas con una instructora al lado. Te corrige mientras conduces y te pone nota.")
	var c: VBoxContainer = m._scroll(v)
	var n := School.count(1)
	var all := School.LIST.size()
	var top := School.count(3)
	var gift := VehicleSpec.peek(School.GIFT if n < all else School.GIFT_TOP).display_name()
	c.add_child(Kit.flow(Kit.label(Loc.f("Has aprobado %d de %d. Al aprobarlas todas: diploma, licencia B y un %s.", [n, all, gift]) if n < all else Loc.f("Curso terminado. Con sobresaliente en las doce te llevas un %s: llevas %d.", [gift, top]) if top < all else "Matrícula de honor: sobresaliente en las doce.", 22, Kit.DIM if n < all else Kit.OK)))
	var next := School.next()
	for g in School.GROUPS.size():
		var l := School.group(g)
		c.add_child(Kit.label(Loc.f("%s · %d DE %d", [Loc.up(School.GROUPS[g]), l.filter(func(d: Dictionary) -> bool: return School.grade(d.id) > 0).size(), l.size()]), 18, Kit.ACC, "Bold"))
		var gr: GridContainer = m.cups._grid(c, w)
		for d: Dictionary in l:
			var k := School.grade(d.id)
			gr.add_child(m.cups._tile(VehicleSpec.peek(d.car).display_name(), School.GRADES[k] if School.best(d.id) > 0.0 else "Sin hacer", COLS[k], d.name, d.how,
				Loc.f("Tu nota: %s", Lesson._n(School.best(d.id) * 0.1)) if School.best(d.id) > 0.0 else "Empieza por aquí" if next.get("id", "") == d.id else Loc.f("Hasta %s", Career.fmt(int(School.PRIZE[g][0]) + int(School.PRIZE[g][1]) + int(School.PRIZE[g][2]))), k == 3, m.go.bind(page_lesson.bind(d.id))))
	v.add_child(Kit.button("Volver", m.back))


func page_lesson(id: String) -> void:
	var d := School.by_id(id)
	var v: VBoxContainer = m._panel(minf(860.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), d.name, d.how)
	var c: VBoxContainer = m._scroll(v)
	m._fact(c, "Coche y sitio", Loc.f("%s · %s", [VehicleSpec.peek(d.car).display_name(), Circuits.info(d.track).name]))
	if School.best(id) > 0.0: m._fact(c, "Tu mejor nota", Loc.f("%s · %s", [Lesson._n(School.best(id) * 0.1), School.GRADES[School.grade(id)]]), COLS[School.grade(id)])
	m._gap(c, 6)
	c.add_child(Kit.label("QUÉ PUNTÚA", 18, Kit.ACC, "Bold"))
	for t: String in ABOUT[d.kind]: c.add_child(Kit.flow(Kit.label("·  " + t, 23)))
	if EXTRA.has(d.kind): c.add_child(Kit.flow(Kit.label(EXTRA[d.kind], 21, Color(1.0, 0.80, 0.35))))
	m._gap(c, 6)
	c.add_child(Kit.label("PREMIOS", 18, Kit.ACC, "Bold"))
	var had := School.grade(id)
	for i in 3: m._fact(c, Loc.f("%s (%s o más)", [School.GRADES[i + 1], Lesson._n(float(School.CUT[i]) * 0.1)]), "Conseguido" if had > i else "+" + Career.fmt(int(School.PRIZE[d.g][i])), COLS[i + 1] if had > i else Kit.DIM)
	var b := Kit.button("Empezar", func() -> void: m.play(School.config(id)), 30, true)
	b.set_meta("starts", true)
	v.add_child(b)
	var s := Kit.button("Ver cómo lo hace la instructora", func() -> void: m.play(School.config(id, true)), 26)
	s.set_meta("starts", true)
	v.add_child(s)
	v.add_child(Kit.button("Volver", m.back))


func pages(id: String) -> Array: return [m.page_home, page_school, page_lesson.bind(id)]


func done(r: Dictionary) -> void:
	_last = r
	m.stack.clear()
	m.go(page_result)


func page_result() -> void:
	m._dim()
	var r := _last
	var d := School.by_id(r.id)
	var g := int(r.grade)
	var v: VBoxContainer = m._panel(760, "No vale" if not r.ok else Loc.f("%s: %s", [School.GRADES[g], Lesson._n(float(r.score) * 0.1)]), d.name)
	var c: VBoxContainer = m._scroll(v)
	if not r.ok: c.add_child(Kit.flow(Kit.label(r.why + ".", 26, Color(1.0, 0.72, 0.2), "Bold")))
	else:
		if String(r.how) != "": c.add_child(Kit.flow(Kit.label(r.how + ".", 23, Kit.DIM)))
		for q: Array in r.parts:
			var f := float(q[1]) / float(q[2])
			c.add_child(Kit.bar(q[0], Loc.f("%s de %d", [Lesson._n(float(q[1])), int(q[2])]), f, Kit.OK if f >= 0.85 else Kit.ACC if f >= 0.45 else Kit.BAD))
		if String(r.tip) != "" and g < 3: c.add_child(Kit.flow(Kit.label(Loc.t("Para subir nota: ") + String(r.tip), 23, Color(1.0, 0.80, 0.35))))
		if float(r.old) > 0.0: m._fact(c, "Tu mejor nota anterior", Lesson._n(float(r.old) * 0.1), Kit.BEST if not r.best else Kit.DIM)
	for l in r.get("lines", []): m._fact(c, l[0], "+" + Career.fmt(int(l[1])) if int(l[1]) > 0 else "", Kit.OK)
	var next := _after(r.id)
	var h := HBoxContainer.new()
	v.add_child(h)
	var l := [Kit.button("Otra vez", again, 27, g == 0)]
	if g > 0 and not next.is_empty(): l.append(Kit.button("Siguiente lección", func() -> void: m.leave_game(pages(next.id)), 27, true))
	else: l.append(Kit.button("Ver cómo se hace", func() -> void: m.play(School.config(r.id, true)), 27))
	l.append(Kit.button("Salir", func() -> void: m.leave_game([m.page_home, page_school]), 27, g > 0 and next.is_empty()))
	for b: Button in l:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)


## La siguiente de la lista
func _after(id: String) -> Dictionary:
	for i in School.LIST.size() - 1: if School.LIST[i].id == id: return School.LIST[i + 1]
	return {}


func again() -> void:
	m.resume()
	m.game.skill.restart()
