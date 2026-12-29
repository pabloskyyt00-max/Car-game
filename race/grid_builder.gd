class_name GridBuilder
extends RefCounted
## Elige los coches rivales del catálogo. En carreras equilibradas monta los neumáticos adecuados y ajusta potencia y lastre
## de cada modelo, como hace un reglamento de equilibrio de prestaciones, hasta igualar la vuelta de referencia del jugador.
enum Kind { BALANCED, ONE_MAKE, OPEN }
const KIND_NAMES := ["Equilibrados", "Copa monomarca", "Sin equilibrar"]
const RANGE := {"Clásico": ["Clásico", "Económico", "Deportivo"], "Todoterreno": ["Todoterreno", "Económico", "Deportivo"], "Slick": ["Slick", "Semislick"], "Semislick": ["Semislick", "Slick"]}
const BIKE := ["Moto calle", "Moto deportiva", "Moto slick"]
const ROAD := ["Económico", "Deportivo", "Altas prestaciones", "Semislick", "Slick"]


## Compuestos que montaría un equipo en ese coche
static func compounds(sp: VehicleSpec, wet: float) -> Array:
	var l: Array = (BIKE + ([] if sp.stock_compound in BIKE else [sp.stock_compound])) if sp.bike else RANGE.get(sp.stock_compound, ROAD).duplicate()
	if wet > 0.25: l = l.filter(func(c: String) -> bool: return VehicleSpec.tyre(c)[6] > 0.9) + [sp.rain_tyre()]
	return l


## Reparte potencia y lastre según x: -1 el máximo freno, +1 la máxima ayuda
static func bop(x: float) -> Dictionary:
	return {"power": 1.0 + (0.32 if x > 0.0 else 0.42) * x, "mass": 1.0 - (0.09 if x > 0.0 else 0.15) * x}


## Tune equilibrado para que «id» dé la vuelta en «target» segundos; {} si ese modelo no puede acercarse.
## Con «near» devuelve lo más parecido que se consiga en lugar de rendirse.
static func balance(id: String, target: float, td: TrackData, wet: float, near := false) -> Dictionary:
	var base := VehicleSpec.load_id(id)
	var best := {}
	var gap := INF
	for c in compounds(base, wet):
		var t := Perf.lap(Perf.tuned(id, {"compound": c}), td, wet)
		if absf(t - target) < gap:
			gap = absf(t - target)
			best = {"compound": c, "lap": t}
	if gap > 15.0 and not near: return {}
	best.bop = bop(0.0)
	if gap < 0.12: return best
	# Falsa posición: la vuelta varía casi en línea recta con el equilibrado, así que bastan dos o tres pasos.
	var x0 := 0.0
	var e0: float = best.lap - target
	var x1 := signf(e0)
	var e1 := INF
	for i in 5:
		var x := x1 if i == 0 else clampf(x0 - e0 * (x1 - x0) / (e1 - e0), -1.0, 1.0)
		var t := Perf.lap(Perf.tuned(id, {"compound": best.compound, "bop": bop(x)}), td, wet)
		var e := t - target
		if absf(e) < absf(best.lap - target):
			best.lap = t
			best.bop = bop(x)
		if absf(e) < 0.12: break
		if i == 0:
			if signf(e) == signf(e0): break      # ni con todo el margen llega
			e1 = e
			x1 = x
		elif signf(e) == signf(e0):
			x0 = x
			e0 = e
		else:
			x1 = x
			e1 = e
	return {} if absf(best.lap - target) > 0.9 and not near else best


## Coches de una competición: cada piloto lleva siempre el mismo modelo, puesto a punto para rendir a su índice en este circuito.
## «home» es el circuito con el que se miden los índices. Devuelve [{id, tune, lap}] en el orden de la lista de inscritos.
static func field(me: VehicleSpec, entries: Array, wet: float, td: TrackData, home: TrackData, progress := Callable(), same := {}) -> Array:
	td = td.coarse()
	var mine := Perf.lap(me, td, wet)
	var mine_home := Perf.lap(me, home.coarse())
	var out := []
	for e in entries:
		var target := mine * VehicleSpec.lap_from(float(e.ix)) / mine_home
		if e.has("slow"): target = mine * (1.0 + float(e.slow))
		if same.has("compound"):      # copa monomarca: el mismo coche con lo mismo, sin equilibrar nada
			out.append({"id": e.id, "tune": same.duplicate(), "lap": mine})
			continue
		var b := balance(e.id, target, td, wet, true)
		out.append({"id": e.id, "tune": {"compound": b.compound, "bop": b.bop}, "lap": b.lap})
		if progress.is_valid(): progress.call(float(out.size()) / entries.size())
	return out


## n rivales para el coche del jugador (spec ya con sus neumáticos y reglajes). Devuelve [{id, tune, lap}].
static func pick(me: VehicleSpec, n: int, kind: int, wet: float, td: TrackData, rng: RandomNumberGenerator, progress := Callable()) -> Array:
	td = td.coarse()
	var target := Perf.lap(me, td, wet)
	var pool := []
	if kind == Kind.ONE_MAKE:
		pool.append({"id": me.id, "tune": {"compound": me.compound}, "lap": target})
	else:
		var ids := Array(VehicleSpec.list_bikes() if me.bike else VehicleSpec.list_ids())      # las motos corren con motos
		_shuffle(ids, rng)
		# Primero los que andan cerca de por sí; en cuanto hay un modelo distinto por rival, no hace falta seguir probando.
		var near := {}
		for id in ids: near[id] = absi(VehicleSpec.peek(id).index - me.index) < 230
		ids = me.mates(ids.filter(func(id: String) -> bool: return near[id])) + me.mates(ids.filter(func(id: String) -> bool: return not near[id]))
		for i in ids.size():
			if pool.size() >= n: break
			var e := {}
			if kind == Kind.BALANCED:
				var b := balance(ids[i], target, td, wet)
				if not b.is_empty(): e = {"id": ids[i], "tune": {"compound": b.compound, "bop": b.bop}, "lap": b.lap}
			else:
				var sp := VehicleSpec.load_id(ids[i])
				var comp := sp.stock_compound if wet < 0.25 or sp.wet_factor > 0.9 else sp.rain_tyre()
				sp = Perf.tuned(ids[i], {"compound": comp})
				var t := Perf.lap(sp, td, wet)
				if absf(t - target) < target * 0.075: e = {"id": ids[i], "tune": {"compound": comp}, "lap": t}
			if not e.is_empty(): pool.append(e)
			if progress.is_valid(): progress.call(minf(1.0, float(pool.size()) / n))
		if pool.is_empty(): pool.append({"id": me.id, "tune": {"compound": me.compound}, "lap": target})
		_shuffle(pool, rng)
	var out := []
	for i in n: out.append(pool[i % pool.size()])
	return out


## Baraja con el generador de la carrera
static func _shuffle(l: Array, rng: RandomNumberGenerator) -> void:
	for i in range(l.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x: Variant = l[i]
		l[i] = l[j]
		l[j] = x
