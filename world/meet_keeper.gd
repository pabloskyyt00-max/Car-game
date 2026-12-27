class_name MeetKeeper
extends Node
## Lleva la agenda de las quedadas: cuáles están abiertas ahora, cuáles hay que montar porque estás cerca y cuáles se recogen.
signal wanted(m: Meet)
const NEAR := 300.0
const FAR := 420.0
var roam: Roam
var open: Array = []           ## convocatorias de ahora
var live := {}                 ## clave -> Meet
var ed := -1
var _t := 0.0


func setup(r: Roam) -> void:
	roam = r
	roam.player.collided.connect(func(dv: float, p: Vector3) -> void:
		for m: Meet in live.values(): if m.near() < 90.0: m.bumped(roam.player.to_global(p), dv))
	refresh()


## Con amigos, la convocatoria sale de la sala: todos ven lo mismo
func clock() -> float:
	if roam.online: return float(int(roam.cfg.seed) % 100000) * Meets.PERIOD + Net.now() - float(roam.cfg.t0)
	return Time.get_unix_time_from_system()


func edition_now() -> int: return Meets.edition(clock())


func left() -> int: return Meets.left(clock())


func refresh() -> void:
	ed = Meets.edition(clock())
	open = Meets.open_at(ed, 0 if roam.online else Meets.fame_level())


## Para los mapas: las que están abiertas
func list() -> Array:
	return open.map(func(q: Dictionary) -> Dictionary:
		var pl: Dictionary = Meets.PLACES[q.place]
		return {"kind": "meet", "name": pl.name, "pos": Vector3(pl.bay[0], pl.y, pl.bay[1]), "o": q})


func here(r := 0.0) -> Meet:
	for m: Meet in live.values(): if m.near() < (r if r > 0.0 else float(m.place.r)): return m
	return null


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or not roam.ready_to_run: return
	_t = 0.5
	step()


func step() -> void:
	var e := Meets.edition(clock())
	if e != ed:
		refresh()
		if roam.session == null: roam.hud.show_message("Hay quedadas nuevas: míralas en el mapa", "info")
	var p := roam.player.global_position
	for k in live.keys():
		var m: Meet = live[k]
		var gone := not open.any(func(q: Dictionary) -> bool: return q.key == k)
		if m.near() > (140.0 if gone else FAR):      # mientras estés allí, nadie se va
			live.erase(k)
			m.queue_free()
	if roam.session: return
	for q in open:
		if live.has(q.key): continue
		var b: Array = Meets.PLACES[q.place].bay
		if Vector2(b[0] - p.x, b[1] - p.z).length() > NEAR: continue
		if live.values().any(func(m: Meet) -> bool: return m.o.place == q.place): continue      # la de antes aún no se ha recogido
		if not _solid(Meets.PLACES[q.place]): continue
		var miss := missing(q)
		if miss.size():
			for k in miss: Packs.ask(k)
			continue
		_mount(q)


func _solid(pl: Dictionary) -> bool:
	for a in [pl.bay, pl.dj, pl.truck, pl.arch] + pl.towers: if not roam.world.solid_at(Vector3(a[0], 0, a[1])): return false
	return true


func _mount(q: Dictionary) -> Meet:
	var m := Meet.new()
	roam.add_child(m)
	m.setup(q, roam)
	m.asked.connect(func(x: Meet) -> void: wanted.emit(x))
	live[q.key] = m
	return m


func missing(q: Dictionary) -> Array:
	return [] if Packs.index.is_empty() else Meet.needs(q).filter(func(k: String) -> bool: return not Packs.has(k))


## En el navegador, espera a lo que falte de las que haya cerca de un punto (con la pantalla de carga delante)
func fetch(p: Vector3, tick: Callable) -> void:
	for q in open:
		var b: Array = Meets.PLACES[q.place].bay
		if Vector2(b[0] - p.x, b[1] - p.z).length() < NEAR and missing(q).size(): await Packs.fetch(missing(q), 45.0, tick)


## Deja montadas del todo las que haya cerca (al empezar y al viajar)
func fill() -> void:
	step()
	for m: Meet in live.values(): m.finish()


## Dónde aparecer al viajar a una
func gate(q: Dictionary) -> Transform3D: return Meet.spot(Meets.PLACES[q.place].gate, Meets.PLACES[q.place].y)
