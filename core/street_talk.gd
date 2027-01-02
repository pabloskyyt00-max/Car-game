class_name StreetTalk
## La gente de la calle: quién es quién, qué dicen, qué te proponen y qué ganas. Solo reglas y textos, sin gráficos, para poder probarlo aparte.
const PERIOD := 600.0          ## cada cuánto cambian de sitio los retadores
const KIND := {"meta": "Quien llegue antes", "sigue": "No me pierdas", "recta": "Los 402 metros"}

## Personajes con historia. Cada paso: lo que dicen al proponerlo, qué hay que conseguir, lo que dicen al cumplirlo y el premio.
## at: "plaza" (número de plaza y metros desde su centro), "acera" (la acera más cercana a ese punto) o "punto".
const CAST := [
	{"id": "marga", "who": "Marga", "job": "Lleva el quiosco del Paseo", "look": {"body": 1, "top": 1, "acc": 2, "pants": 1, "hair": 1, "skin": 2, "tall": 2}, "at": ["punto", 33.3, 1494.65, 0.0], "pose": 0,
		"steps": [
			{"ask": "Llevo treinta años aquí y ya nadie se para a hablar. Haz una cosa: charla con cinco personas de la ciudad y vuelve a contármelo.", "goal": ["charlas", 5], "text": "Habla con 5 personas distintas", "done": "¿Ves? Esta ciudad tiene mucho que contar. Toma, para gasolina.", "cr": 1200, "xp": 60},
			{"ask": "Por la comarca hay carteles viejos que afean el paisaje. Si te llevas diez por delante, yo no he visto nada.", "goal": ["carteles", 10], "text": "Rompe 10 carteles", "done": "Diez menos. Ahora se ve el mar desde la carretera.", "cr": 3500, "xp": 120},
			{"ask": "Me falta gente para los recados del barrio. Haz seis encargos, de los que quieras, y te invito a café para siempre.", "goal": ["encargos", 6], "text": "Termina 6 encargos más", "done": "Trato hecho: aquí el café ya no lo pagas.", "cr": 5000, "xp": 160, "gift": "cafe"}],
		"end": "Tu café, como siempre. ¿Qué tal la carretera?"},
	{"id": "nico", "who": "Nico", "job": "Colecciona multas de radar", "look": {"body": 3, "top": 5, "acc": 3, "pants": 4, "hair": 2, "skin": 1, "tall": 3}, "at": ["plaza", 0, 13.0, 4.0, 0.0], "pose": 2,
		"steps": [
			{"ask": "Tengo las fotos de todos los radares de la comarca enmarcadas. Saca plata en tres y te cuento dónde aprieto yo.", "goal": ["medalla:radar:2", 3], "text": "Plata en 3 radares", "done": "¡Qué fotos! Has salido con los ojos cerrados en una.", "cr": 2500, "xp": 100},
			{"ask": "Un radar es un segundo. Un tramo entero ya es otra cosa: plata en dos tramos de velocidad media.", "goal": ["medalla:zone:2", 2], "text": "Plata en 2 tramos de velocidad media", "done": "Eso ya es conducir, no solo pisar.", "cr": 4000, "xp": 140},
			{"ask": "Última: oro en cuatro radares. Yo tengo tres, así que ojo con humillarme.", "goal": ["medalla:radar:3", 4], "text": "Oro en 4 radares", "done": "Vale, me has humillado. Quédate con el marco bueno.", "cr": 9000, "xp": 220}],
		"end": "He puesto tu foto encima de la tele."},
	{"id": "adela", "who": "Adela", "job": "Fue copiloto de rally", "look": {"body": 4, "top": 7, "acc": 5, "pants": 3, "hair": 4, "skin": 1, "tall": 1}, "at": ["punto", -938.0, -2298.0, 90.0], "pose": 0,
		"steps": [
			{"ask": "Desde aquí arriba canté notas durante veinte años. Enséñame que sabes ir de lado: bronce en dos zonas de derrape.", "goal": ["medalla:drift:1", 2], "text": "Bronce en 2 zonas de derrape", "done": "Izquierda cinco, no cortes… Qué recuerdos.", "cr": 2500, "xp": 100},
			{"ask": "Ahora una ruta entera. Las notas te las doy yo: gas donde puedas y cabeza donde no. Bronce en dos rutas.", "goal": ["medalla:route:1", 2], "text": "Bronce en 2 rutas", "done": "Sin un solo roce. Bueno, casi.", "cr": 5000, "xp": 160},
			{"ask": "Lo difícil no es ir rápido un día. Plata en cuatro zonas de derrape y te cuento un secreto.", "goal": ["medalla:drift:2", 4], "text": "Plata en 4 zonas de derrape", "done": "El secreto: mira siempre a la salida, nunca al muro. Y toma, que esto pesa en el bolso.", "cr": 10000, "xp": 260}],
		"end": "¿Oyes el viento? Hoy la bajada estaría perfecta."},
	{"id": "tano", "who": "Tano", "job": "Reparte por media comarca", "look": {"body": 0, "top": 9, "acc": 3, "pants": 2, "hair": 0, "skin": 4, "tall": 4}, "at": ["acera", -930.0, 1140.0], "pose": 7,
		"steps": [
			{"ask": "Se me ha roto la furgoneta y tengo la agenda hasta arriba. Échame una mano con tres encargos.", "goal": ["encargos", 3], "text": "Termina 3 encargos más", "done": "Me has salvado la semana.", "cr": 1800, "xp": 80},
			{"ask": "Para repartir hay que saberse las carreteras. Recorre la mitad de la comarca y hablamos.", "goal": ["carreteras", 50], "text": "Recorre el 50 % de las carreteras", "done": "Ya conoces más atajos que yo.", "cr": 6000, "xp": 180},
			{"ask": "Me jubilo en primavera. Ocho encargos más y te dejo mis clientes: pagan bien.", "goal": ["encargos", 8], "text": "Termina 8 encargos más", "done": "Son tuyos. Trátalos bien, que son de los de antes.", "cr": 9000, "xp": 260}],
		"end": "La furgoneta sigue en el taller. Yo, en la gloria."},
	{"id": "rut", "who": "Rut", "job": "Busca coches abandonados", "look": {"body": 4, "top": 3, "acc": 1, "pants": 1, "hair": 1, "skin": 5, "tall": 2}, "at": ["acera", 60.0, 1010.0], "pose": 2,
		"steps": [
			{"ask": "Hay coches olvidados bajo una lona por toda la comarca. Te marco uno en el mapa: encuéntralo y es tuyo, solo pagas la grúa.", "goal": ["tesoros", 1], "text": "Encuentra 1 coche abandonado", "done": "¿Has visto cómo huele? A polvo y a gloria.", "cr": 1000, "xp": 100, "hint": true},
			{"ask": "Con uno le coges el gusto. Busca dos más. Suelen estar a unos metros de la carretera, donde nadie mira.", "goal": ["tesoros", 3], "text": "Encuentra 3 coches abandonados", "done": "Tienes ojo. Yo tardé años en ver tres.", "cr": 4000, "xp": 180, "hint": true},
			{"ask": "Mi libreta tiene seis apuntados. Complétala conmigo.", "goal": ["tesoros", 6], "text": "Encuentra 6 coches abandonados", "done": "Libreta completa. Ahora empieza lo bueno: arreglarlos.", "cr": 12000, "xp": 300, "hint": true}],
		"end": "He oído hablar de otro, pero será mentira. O no."},
	{"id": "kike", "who": "Kike", "job": "Vive para picarse", "look": {"body": 0, "top": 3, "acc": 1, "pants": 5, "hair": 0, "skin": 3, "tall": 3}, "at": ["plaza", 2, -12.0, -4.0, 180.0], "pose": 0,
		"steps": [
			{"ask": "¿Eso que llevas anda o es de adorno? Gana a un retador de los que paran por la carretera y te creo.", "goal": ["duelos", 1], "text": "Gana 1 reto de carretera", "done": "Vale, anda. Un poco.", "cr": 1500, "xp": 80},
			{"ask": "Uno lo gana cualquiera con suerte. Cinco ya no.", "goal": ["duelos", 5], "text": "Gana 5 retos de carretera", "done": "Me lo han contado tres personas distintas. Dos lloraban.", "cr": 5000, "xp": 180},
			{"ask": "Quince. Quince y te llamo leyenda delante de todos.", "goal": ["duelos", 15], "text": "Gana 15 retos de carretera", "done": "¡Atención todos! Aquí hay una leyenda. Ya está, lo he dicho.", "cr": 15000, "xp": 400}],
		"end": "No, conmigo no. Yo solo compito contra gente a la que pueda ganar."},
	{"id": "lia", "who": "Lía", "job": "Corre maratones", "look": {"body": 4, "top": 11, "acc": 9, "pants": 4, "hair": 2, "skin": 2, "tall": 2}, "at": ["plaza", 3, 10.0, 2.4, 30.0], "pose": 0, "run": true,
		"steps": [
			{"ask": "Mucho coche, mucho coche… ¿Y a pie? Una vuelta a la manzana contra mí. Si ganas, te respeto.", "goal": ["pie", 1], "text": "Gana 1 carrera a pie", "done": "Me he dejado ganar. Mentira, no me he dejado.", "cr": 800, "xp": 80},
			{"ask": "Gana cuatro carreras a pie por la ciudad. A quien sea. Se nota en las piernas quién va siempre sentado.", "goal": ["pie", 4], "text": "Gana 4 carreras a pie", "done": "Ya no respiras como una cafetera.", "cr": 3000, "xp": 160},
			{"ask": "Encuentra tres cosas perdidas para la gente del barrio: buscar también es ejercicio.", "goal": ["perdidos", 3], "text": "Devuelve 3 cosas perdidas", "done": "Piernas y buen corazón. Raro, en alguien de los coches.", "cr": 5000, "xp": 200}],
		"end": "Mañana a las seis, en el parque. ¿No? Ya me lo imaginaba."},
	{"id": "evaristo", "who": "Don Evaristo", "job": "Ha tenido ciento doce coches", "look": {"body": 5, "top": 8, "acc": 2, "pants": 2, "hair": 4, "skin": 1, "tall": 1}, "at": ["plaza", 1, 12.0, 4.0, 0.0], "pose": 0,
		"steps": [
			{"ask": "Tráigame un coche con historia, de los de antes de 1990, y apárquelo cerca. Solo quiero verlo.", "goal": ["coche:viejo", 1], "text": "Ven con un coche anterior a 1990", "done": "Tuve uno igual en el setenta y ocho. Bueno, parecido. Gracias.", "cr": 3000, "xp": 120},
			{"ask": "Ahora lo contrario: quiero sentir miedo. Más de quinientos caballos.", "goal": ["coche:500", 1], "text": "Ven con un coche de más de 500 CV", "done": "¡Madre mía! Mi médico no debe enterarse.", "cr": 5000, "xp": 160},
			{"ask": "Y el futuro. Dicen que los eléctricos no suenan. Tráigame uno, que lo oiga no sonar.", "goal": ["coche:electrico", 1], "text": "Ven con un coche eléctrico", "done": "Pues es verdad: no suena. Qué cosa más rara y más bonita.", "cr": 9000, "xp": 260}],
		"end": "Ciento trece. Al final me he comprado otro. No se lo diga a mi hija."}]

## Cómo es cada persona de la calle. want: lo que puede proponerte.
const FOLK := {
	"motor": {"n": 5, "hola": ["¿Es tuyo ese {coche}? Qué maravilla.", "Vaya, un {coche}. Mi primo quería uno.", "Te he oído llegar desde dos calles más allá.", "¿Cuántos caballos tiene eso? No, no me lo digas."], "want": ["reto", "consejo"]},
	"vecino": {"n": 4, "hola": ["Buenas. ¿Otra vez con el ruido?", "Aquí se vivía mejor antes de tanto semáforo.", "Mientras no aparques en mi vado, todo bien.", "Dicen que van a arreglar la calle. Llevan diez años diciéndolo."], "want": ["consejo", "perdido"]},
	"turista": {"n": 3, "hola": ["¡Hola! ¿Tú eres de aquí? Nos hemos perdido un poco.", "¿Sabes si desde el mirador se ve el mar?", "Todo está precioso. Y todo está cuesta arriba."], "want": ["llevar", "foto"]},
	"prisa": {"n": 3, "hola": ["Perdona, voy con prisa. ¿Qué querías?", "Llego tarde. Llego siempre tarde.", "Un segundo tengo. Uno."], "want": ["llevar"]},
	"deporte": {"n": 3, "hola": ["Estoy calentando. ¿Vienes a correr?", "Diez mil pasos al día. Hoy llevo doce mil.", "¿Tú andas o solo conduces?"], "want": ["correr"]},
	"apuesta": {"n": 3, "hola": ["Tienes cara de aceptar apuestas.", "¿Conduces bien o solo caro?", "Tengo dinero en el bolsillo y ganas de perderlo."], "want": ["reto", "correr"]},
	"despiste": {"n": 3, "hola": ["Ay, espera… ¿tú no habrás visto…?", "Hoy no doy una.", "Juraría que lo llevaba encima."], "want": ["perdido"]}}
const LOST := [["unas llaves", "las llaves"], ["una cartera", "la cartera"], ["un móvil", "el móvil"], ["un pendiente", "el pendiente"], ["una bufanda", "la bufanda"], ["un cuaderno", "el cuaderno"]]
const TRIP := ["al Mirador del Águila", "al paseo", "al aeródromo", "al otro lado de la ciudad"]
const WIN := ["¡Vaya manos! Te lo has ganado.", "Ni te he visto pasar. Toma.", "La próxima vez traigo otro coche.", "Un trato es un trato. Bien corrido."]
const LOSE := ["¡Otra vez será!", "Hay que madrugar más.", "Buen intento. El dinero me lo quedo.", "¿Eso era todo?"]
const FOE_HI := ["Buen coche para dar vueltas al parque. ¿Y para correr?", "Llevo toda la tarde esperando a alguien que se atreva.", "Paso por aquí buscando rival. ¿Lo eres?", "Bonito día para perder dinero. El tuyo.", "No muerdo. Adelanto, eso sí."]
const COFFEE := 5
const WAKE := 180.0            ## segundos que dura el café


# --- Lo guardado ---------------------------------------------------------------------------------------------------------
static func state() -> Dictionary:
	var w := Goals.state()
	if not w.has("calle"): w["calle"] = {}
	var s: Dictionary = w.calle
	for q in [["met", {}], ["cast", {}], ["won", 0], ["lost", 0], ["foot", 0], ["found", 0], ["finds", []], ["beat", [-1, []]], ["cups", 0], ["free", false]]: if not s.has(q[0]): s[q[0]] = q[1]
	return s


## Con amigos se juega sin dinero
static func pays() -> bool: return Goals.real()


## Cuánto llevas de algo
static func count(what: String, roam: Roam = null, at := Vector3.INF) -> int:
	var s := state()
	var p := what.split(":")
	match p[0]:
		"charlas": return s.met.size()
		"carteles": return Goals.state().boards.size()
		"encargos": return int(Jobs.state().done)
		"duelos": return int(s.won)
		"pie": return int(s.foot)
		"perdidos": return int(s.found)
		"tesoros": return s.finds.size()
		"carreteras":
			if roam: return int(roam.goals.road_share() * 100.0)
			return 0
		"medalla":
			var n := 0
			var m: Dictionary = Goals.state().medals
			for k: String in m: if k.begins_with(p[1] + ":") and int(m[k]) >= int(p[2]): n += 1
			return n
		"coche":
			if roam == null or at == Vector3.INF or roam.player.global_position.distance_to(at) > 60.0: return 0
			return int(fits(roam.player.spec, p[1]))
	return 0


static func fits(sp: VehicleSpec, want: String) -> bool:
	if sp.bike: return false      # preguntan por coches
	match want:
		"viejo": return sp.year < 1990
		"500": return sp.peak_power().x > 500.0
		"electrico": return sp.is_electric()
	return false


## Lo que se repite sin fin se cuenta desde que te lo piden; lo que se acaba (carteles, medallas), desde el principio
static func since(what: String) -> bool: return what in ["encargos"]


static func member(id: String) -> Dictionary:
	for c in CAST: if c.id == id: return c
	return {}


static func step_of(id: String) -> Dictionary:
	var s := state()
	if not s.cast.has(id): s.cast[id] = {"step": 0, "on": false, "base": 0}
	return s.cast[id]


## Lo que hay ahora con un personaje: {state: "nuevo" | "en marcha" | "hecho" | "fin", step, have, need, text}
static func story(id: String, roam: Roam = null, at := Vector3.INF) -> Dictionary:
	var c := member(id)
	var q := step_of(id)
	var k := int(q.step)
	if k >= c.steps.size(): return {"state": "fin", "text": c.end}
	var st: Dictionary = c.steps[k]
	var need := int(st.goal[1])
	var have := count(st.goal[0], roam, at) - (int(q.base) if since(st.goal[0]) else 0)
	if not q.on: return {"state": "nuevo", "step": st, "have": have, "need": need, "text": st.ask}
	return {"state": "hecho" if have >= need else "en marcha", "step": st, "have": clampi(have, 0, need), "need": need, "text": st.done if have >= need else st.ask}


static func accept(id: String) -> void:
	var q := step_of(id)
	var st: Dictionary = member(id).steps[int(q.step)]
	q.on = true
	q.base = count(st.goal[0])
	SaveGame.save_game()


## Cobra el paso cumplido. Devuelve lo que hay que enseñar: [[texto, créditos], …]
static func claim(id: String) -> Array:
	var q := step_of(id)
	var c := member(id)
	var st: Dictionary = c.steps[int(q.step)]
	q.step = int(q.step) + 1
	q.on = false
	var out := []
	if st.get("gift", "") == "cafe": state().free = true
	if pays():
		Career.earn(int(st.cr), Loc.f("%s: %s", [c.who, st.text]))
		out.append([c.who, int(st.cr)])
		out.append_array(Career.add_xp(int(st.xp)))
		out.append_array(Career.check_achievements())
	SaveGame.save_game()
	return out


# --- Quien pasa por la calle ------------------------------------------------------------------------------------------------
static func person(seed_: int) -> Dictionary:
	var g := RandomNumberGenerator.new()
	g.seed = seed_
	var tot := 0
	for k in FOLK: tot += int(FOLK[k].n)
	var r := g.randi() % tot
	var kind := "vecino"
	for k in FOLK:
		r -= int(FOLK[k].n)
		if r < 0:
			kind = k
			break
	var l: Array = FOLK[kind].want
	return {"who": Jobs.WHO[g.randi() % Jobs.WHO.size()], "kind": kind, "seed": seed_, "want": l[g.randi() % l.size()], "hola": g.randi() % 8, "ask": 0}


static func hello(w: Dictionary, car: String) -> String:
	var l: Array = FOLK[w.kind].hola
	return Loc.t(String(l[int(w.hola) % l.size()])).replace("{coche}", car)


## Algo que comentar según la hora, el tiempo y lo que has hecho
static func small_talk(roam: Roam, n: int) -> String:
	var l := []
	var a := roam.atmo
	if a.rain > 0.2: l.append_array(["Con este tiempo, mejor en casa. Y tú, ojo con los charcos.", "Llueve y todo el mundo conduce como si fuera la primera vez."])
	elif a.fog > 0.004: l.append("Con esta niebla no se ve ni el semáforo.")
	if a.road_snow > 0.2: l.append("¿Llevas neumáticos de invierno? Yo he visto a tres dar la vuelta en la glorieta.")
	if a.night > 0.5: l.append_array(["De noche la ciudad es otra cosa.", "A estas horas, los de las carreras se juntan por ahí. Yo no he dicho nada."])
	elif a.hour > 12.5 and a.hour < 15.5: l.append("Hora de comer y aquí seguimos.")
	elif a.hour < 9.0: l.append("Qué pronto. ¿Ya has tomado café? En el paseo lo ponen bueno.")
	match a.season:
		0: l.append("La primavera es para llevar la ventanilla bajada.")
		1: l.append("En verano, el paseo se llena de coches bonitos.")
		2: l.append("En otoño la carretera del bosque es una postal. Y resbala.")
		3: l.append("En invierno hay que mimar los frenos.")
	var s := SaveGame.data
	var won := int(s.stats.get("wins", 0))
	if won > 0: l.append(Loc.f("¡Tú ganaste una carrera hace poco! %s, ¿no? Lo leí en el periódico.", ("Una" if won == 1 else Loc.f("Llevas %d", won))))
	if roam.player.damage.values().any(func(v: Variant) -> bool: return float(v) > 0.25): l.append("Tu coche ha tenido días mejores, ¿eh?")
	l.append_array(["En esta ciudad todo el mundo conoce a alguien que tiene un coche debajo de una lona.", "Si te aburres, siéntate en un banco. Se piensa mejor.", "Los camiones de comida de las quedadas valen el viaje."])
	return l[n % l.size()]


## Algo por hacer cerca de aquí: {text, pos}
static func tip(roam: Roam, n: int) -> Dictionary:
	var me := roam.me()
	var l := []
	for q in Goals.list(roam.net):
		if q.kind in ["radar", "zone", "drift", "route", "limit"] and Goals.medal(q.kind, q.name) < 3:
			l.append([me.distance_to(q.pos), {"radar": "Hay un radar en %s que todavía no te ha hecho una buena foto.", "zone": "En %s te miden la media de todo el tramo.", "drift": "%s está para ir de lado.", "limit": "Dicen que nadie pasa más cerca de los coches que en «%s».", "route": "La ruta «%s» sale de aquí cerca. Cronometrada."}[q.kind] % q.name, q.pos])
	var st := Goals.state()
	var b: Array = roam.net.meta.boards
	for i in b.size():
		if not (i in st.boards or float(i) in st.boards): l.append([me.distance_to(Vector3(b[i][0], b[i][1], b[i][2])) * 1.2, "Junto a la carretera, por ahí, sigue en pie uno de esos carteles viejos.", Vector3(b[i][0], b[i][1], b[i][2])])
	for q in roam.meets.list(): l.append([me.distance_to(q.pos) * 0.8, Loc.f("Hoy hay reunión de coches: %s.", q.name), q.pos])
	if roam.street:
		for f in roam.street.foes: if not f.beat: l.append([me.distance_to(f.pos) * 0.8, Loc.f("Hay alguien con un %s buscando rival en %s.", [f.name, f.at]), f.pos])
	l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	l = l.slice(0, 6)
	if l.is_empty(): return {"text": "¿Por aquí? Ya lo has visto todo. De verdad.", "pos": null}
	var q: Array = l[n % l.size()]
	return {"text": q[1], "pos": q[2]}


# --- Apuestas ---------------------------------------------------------------------------------------------------------------
## Lo que se juega con alguien, según lo que vale tu coche
static func stakes(sp: VehicleSpec) -> Array:
	var k: int = {"D": 300, "C": 600, "B": 1200, "A": 2000, "S": 3500, "R": 5000}[VehicleSpec.class_of(sp.index)]
	return [0, k, k * 3]


## Un «a que no»: superar una marca cerca de aquí antes de que se acabe el tiempo
static func dare(roam: Roam, seed_: int) -> Dictionary:
	var me := roam.me()
	var l := []
	for q in Goals.list(roam.net):
		if not q.kind in ["radar", "zone", "drift"]: continue
		var d := me.distance_to(q.pos)
		if d < 4200.0: l.append([d, q])
	if l.is_empty(): return {}
	l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var q: Dictionary = l[absi(seed_) % mini(4, l.size())][1]
	var m := clampi(Goals.medal(q.kind, q.name), 1, 2)
	var far := me.distance_to(q.pos)
	return {"kind": q.kind, "name": q.name, "pos": q.pos, "need": float(q.goal[m - 1]), "medal": m, "time": roundf((60.0 + far / 11.0 + (120.0 if q.kind == "drift" else 60.0)) / 30.0) * 30.0}


# --- Retadores ---------------------------------------------------------------------------------------------------------------
static func edition(at := -1.0) -> int: return int((Time.get_unix_time_from_system() if at < 0.0 else at) / PERIOD)


## Quién espera en cada sitio en esta tanda. spots: sitios (ver StreetLife.areas); index: nivel de tu coche.
static func foes(ed: int, spots: Array, index: float) -> Array:
	var g := RandomNumberGenerator.new()
	g.seed = hash([ed, "retadores"])
	var ix := range(spots.size())
	for i in range(ix.size() - 1, 0, -1):
		var j := g.randi() % (i + 1)
		var t: int = ix[i]
		ix[i] = ix[j]
		ix[j] = t
	var out := []
	var n := mini(7, spots.size())
	for i in n:
		var lo: float = index + [-150.0, -90.0, -60.0, -40.0, -20.0, 0.0, 30.0][i]
		var ids := Jobs._cars(clampf(lo, 120.0, 880.0), clampf(lo + 90.0, 230.0, 990.0))
		var id: String = ids[g.randi() % ids.size()]
		var q: Dictionary = spots[ix[i]]
		var sd := g.randi()
		out.append({"i": i, "ed": ed, "seed": sd, "who": Jobs.WHO[g.randi() % Jobs.WHO.size()], "car": id, "name": VehicleSpec.peek(id).display_name(), "kind": ["meta", "sigue", "recta", "meta", "meta", "sigue", "recta"][i], "hard": [0.0, 0.2, 0.3, 0.45, 0.6, 0.75, 1.0][i], "pos": q.pos, "yaw": q.yaw, "at": q.at, "side": q.side, "say": FOE_HI[sd % FOE_HI.size()], "beat": beaten(ed, i)})
	return out


static func beaten(ed: int, i: int) -> bool:
	var b: Array = state().beat
	return int(b[0]) == ed and (i in b[1] or float(i) in b[1])


static func mark(ed: int, i: int) -> void:
	var s := state()
	if int(s.beat[0]) != ed: s.beat = [ed, []]
	s.beat[1].append(i)


## Resultado de un reto con dinero. La apuesta ya se pagó al aceptar. Devuelve [[texto, créditos], …]
static func settle(what: String, won: bool, stake: int, xp: int, key: String) -> Array:
	var s := state()
	if won: s[key] = int(s.get(key, 0)) + 1
	elif key == "won": s.lost = int(s.lost) + 1
	var out := []
	if pays():
		if won and stake > 0:
			Career.earn(stake * 2, what)
			out.append([what, stake * 2])
		if won: out.append_array(Career.add_xp(xp))
		out.append_array(Career.check_achievements())
	SaveGame.save_game()
	return out


static func put(stake: int, what: String) -> bool:
	return stake <= 0 or not pays() or Career.spend_extra(stake, what)
