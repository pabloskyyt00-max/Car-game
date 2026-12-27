class_name Perf
extends RefCounted
## Rendimiento de un coche tal y como está montado: vuelta de referencia calculada e índice.


## Tiempo por vuelta de referencia (s). wet: agua en la pista, de 0 a 1.
static func lap(sp: VehicleSpec, td: TrackData, wet := 0.0) -> float:
	var a := sp.mu_lat
	var b := sp.mu_long
	var k := lerpf(1.0, sp.wet_factor, wet) * Surfaces.grip(0, wet)
	sp.mu_lat = a * k
	sp.mu_long = b * k
	var t := td.lap_time(td.speed_profile(sp))
	sp.mu_lat = a
	sp.mu_long = b
	return t * td.pace * (1.0 + 0.055 * wet)      # con agua nadie apura tanto como predice el cálculo (medido con la IA)


## Segundos en cada parcial y en la meta de un tramo de rally, apurando el coche al máximo (ya cuenta piso y agua)
static func stage(sp: VehicleSpec, sd: StageData, k := 1.0) -> PackedFloat64Array:
	var c: StageData = sd.coarse()
	return c.times(sp, c.speed_profile(sp), k)


static func index(sp: VehicleSpec, td: TrackData) -> int:
	return VehicleSpec.index_from(lap(sp, td))


## Ficha con los neumáticos, reglajes y equilibrado aplicados
static func tuned(id: String, tune: Dictionary) -> VehicleSpec:
	var sp := VehicleSpec.load_id(id)
	sp.apply_tune(tune)
	return sp
