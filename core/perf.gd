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


## Arrancada en recta, calculada: [segundos de 0 a 100, segundos de 0 a 200 (0 si no llega), velocidad máxima en km/h]
static func sprint(sp: VehicleSpec) -> Array:
	var v := 0.5
	var t := 0.0
	var acc := 0.0
	var out := [0.0, 0.0, 0.0]
	var wb := sp.rear_z - sp.front_z
	var gear := 0
	var cut := 0.0
	var best := sp.peak_power().y
	while t < 90.0:
		var w := v / sp.wheel_radius * sp.final_drive * 60.0 / TAU
		if gear < sp.ratios.size() - 1 and w * sp.ratios[gear] > sp.redline:
			gear += 1
			cut = sp.shift_time
		var ratio := sp.ratios[gear] * (clampf(best * 0.98 / maxf(w, 1.0), 1.0, sp.cvt) if sp.cvt > 1.0 else 1.0)
		var n := maxf(w * ratio, minf(sp.idle_rpm * 2.6, sp.redline * 0.55) if gear == 0 else 0.0)      # al salir, el embrague patina
		var f := 0.0 if cut > 0.0 or n > sp.limiter else sp.torque_at(n) * ratio * sp.final_drive * sp.efficiency / sp.wheel_radius
		var down := 0.6125 * v * v
		var front := sp.weight_front * sp.mass * 9.81 - sp.mass * acc * sp.cg_height / wb
		var rear := (1.0 - sp.weight_front) * sp.mass * 9.81 + sp.mass * acc * sp.cg_height / wb
		# agarre de cada eje con lo que pesa en ese momento, como en pista: el neumático cargado de más rinde menos
		var half := sp.mass * 9.81 * 0.5
		var gf := maxf(0.0, front + down * sp.cla_front)
		var gr := maxf(0.0, rear + down * sp.cla_rear)
		gf *= sp.grip_front * clampf(1.0 - sp.load_sens * (gf / half - 1.0), 0.55, 1.12)
		gr *= sp.grip_rear * clampf(1.0 - sp.load_sens * (gr / half - 1.0), 0.55, 1.12)
		var on := gf if sp.drivetrain == "FWD" else gr
		if sp.drivetrain == "AWD":      # el reparto es fijo: manda el eje que antes se queda sin agarre
			var q := clampf(sp.awd_front_split, 0.05, 0.95)
			on = minf(gf / q, gr / (1.0 - q))
		f = minf(f, maxf(0.0, on) * sp.mu_long)
		if sp.bike: f = minf(f, sp.mass * 9.81 * wb * sp.weight_front / sp.cg_height * 1.02 + down * sp.cda)      # si tira más, se levanta
		acc = (f - down * sp.cda - sp.mass * 9.81 * 0.013) / sp.mass
		if acc < 0.02 and cut <= 0.0 and v > 5.0: break
		cut -= 0.02
		v = maxf(0.5, v + acc * 0.02)
		t += 0.02
		if out[0] == 0.0 and v >= 27.78: out[0] = t
		if out[1] == 0.0 and v >= 55.56: out[1] = t
	out[2] = v * 3.6
	return out


## Ficha con el motor, los neumáticos, reglajes y equilibrado aplicados
static func tuned(id: String, tune: Dictionary) -> VehicleSpec:
	var sp := VehicleSpec.load_id(id)
	sp.apply_tune(tune)
	return sp
