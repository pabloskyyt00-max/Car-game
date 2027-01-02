class_name VehicleSpec
extends RefCounted
## Ficha técnica de un vehículo. Se carga de JSON para poder ampliar el catálogo sin tocar código.

var raw: Dictionary
var id: String
var manufacturer: String
var model: String
var year: int
var category: String
var stock_paint := 0          ## color con el que viene de fábrica (motos)
var price: int
var t_0_100: float         ## medidas en el banco de pruebas (tests/physics_test)
var v_max: float
var description: String
var scene_path: String
var sound_bank: String
var tone := 1.0      # carácter propio dentro de la misma familia de motor
var drivetrain: String
var awd_front_split: float

var mass: float
var weight_front: float
var cg_height: float
var dimensions: Vector3
var front_z: float
var rear_z: float
var track_half: float
var wheel_radius: float
var wheel_y: float
var wheel_inertia: float

# Solo en las motos
var bike := false
var curb := 0.0            ## lo que pesa sin piloto
var radius_f := 0.0
var tyre_wf := 0.12
var tyre_wr := 0.18
var lean_max := 0.9        ## inclinación máxima, en radianes
var lean_rate := 2.5       ## lo deprisa que cambia de lado, rad/s
var turn_min := 3.0        ## radio de giro más corto, en metros
var wheelie_at := 0.5      ## a qué ángulo aguanta el caballito
var no_wheelie := false
var launch_rpm := 0.5      ## régimen de la salida, respecto a la línea roja
var cvt := 1.0             ## recorrido del variador (scooters)
var rev_launch := 0.0      ## 1: sale con el motor alto de vueltas, patinando embrague

var idle_rpm: float
var redline: float
var limiter: float
var engine_inertia: float
var friction_base: float
var friction_rpm: float
var torque_curve: Array = []

var ratios: PackedFloat64Array
var reverse_ratio: float
var final_drive: float
var shift_time: float
var efficiency: float
var clutch_torque: float
var diff_preload: float
var diff_power: float
var diff_coast: float

var freq_front: float
var freq_rear: float
var damp_bump: float
var damp_rebound: float
var travel: float
var arb_front: float
var arb_rear: float

var brake_torque: float
var brake_bias: float
var handbrake_torque: float
var cda: float
var cla_front: float
var cla_rear: float

var mu_long: float
var mu_lat: float
var grip_front: float
var grip_rear: float
var load_sens: float
var kappa_peak: float
var alpha_peak: float
var relax_long: float
var relax_lat: float
var temp_opt: float
var tyre_bulk := 1.0       ## goma que hay que calentar, respecto a la de un coche
var temp_width: float
var wear_rate: float
var compound: String

var steer_lock: float
var wheel_turns: float
var cam_cockpit: Vector3
var cam_hood: Vector3
var chase_dist: float
var chase_height: float

var t_0_200: float
var brake_100: float
var lat_g: float
var index: int             ## índice de rendimiento de serie (sale del tiempo por vuelta calculado)
var load_k := 1.0          ## la suspensión preparada reparte mejor la carga entre las ruedas
var brake_cool := 1.0      ## refrigeración de los frenos
var turbo_share := 0.0     ## parte del par que depende del turbo
var turbo_lag := 0.0       ## segundos que tarda en soplar
var _loose: Array = LOOSE["Deportivo"]
var armour := 1.0          ## con jaula, los golpes hacen menos daño
var land_k := 1.0          ## lo que se rompe la suspensión al caer de un salto
var sump_k := 1.0          ## lo que sufren los bajos
var loose_k := 1.0         ## agarre en lo suelto gracias al recorrido
var wet_factor := 1.0      ## comportamiento del compuesto en mojado
var stock_compound := ""
var default_paint := 0     ## color de catálogo
var tech := {}
var forge := 1.15          ## cuánto se puede apretar el motor sobre lo que da montado antes de que empiece a sufrir
var map_load := 1.0        ## lo que aprieta la centralita
var nos_cv := 0.0          ## caballos que añade el nitro mientras sopla
var nos_secs := 1.0        ## segundos que dura la botella
var swapped := ""          ## motor cambiado (core/engines.gd); vacío si lleva el suyo
var vis := {}              ## datos del modelo 3D: posición de faros, cuadro, volante, colores...

## Compuestos: agarre longitudinal y lateral, sensibilidad a la carga, ángulo óptimo, temperatura óptima, desgaste y factor en mojado.
const TYRES := {
	"Económico": [1.02, 0.98, 0.13, 8.2, 70, 0.8, 1.05],
	"Clásico": [0.95, 0.91, 0.14, 10.0, 65, 0.9, 0.98],
	"Todoterreno": [1.00, 0.95, 0.13, 9.0, 68, 0.7, 1.08],
	"Deportivo": [1.20, 1.16, 0.11, 7.6, 80, 1.0, 1.0],
	"Altas prestaciones": [1.24, 1.20, 0.10, 7.2, 82, 1.0, 0.97],
	"Semislick": [1.38, 1.34, 0.10, 6.6, 86, 1.5, 0.82],
	"Slick": [1.56, 1.52, 0.09, 6.0, 90, 1.7, 0.60],
	"Lluvia": [1.10, 1.06, 0.12, 8.0, 55, 1.8, 1.34],
	"Invierno": [1.06, 1.02, 0.13, 8.6, 42, 1.1, 1.14],
	"Drag": [1.92, 1.02, 0.12, 9.6, 98, 2.6, 0.50],
}
## Neumáticos de rally: se compran al preparar el coche. Mismas columnas que TYRES.
const RALLY_TYRES := {
	"Rally asfalto": [1.36, 1.32, 0.10, 7.2, 76, 1.5, 0.92],
	"Tierra blanda": [1.04, 1.00, 0.13, 9.4, 62, 1.7, 1.04],
	"Tierra dura": [1.10, 1.05, 0.12, 8.8, 72, 1.0, 0.95],
	"Nieve con clavos": [0.84, 0.80, 0.14, 10.0, 50, 1.6, 0.98],
}
## Neumáticos de moto, con las mismas columnas que TYRES
const BIKE_TYRES := {
	"Moto calle": [1.12, 1.10, 0.11, 6.4, 65, 0.8, 1.04],
	"Moto deportiva": [1.26, 1.26, 0.10, 5.8, 78, 1.0, 0.94],
	"Moto slick": [1.52, 1.56, 0.09, 5.2, 90, 1.7, 0.56],
	"Moto lluvia": [1.10, 1.08, 0.12, 6.4, 50, 1.9, 1.32],
	"Moto mixta": [1.04, 1.00, 0.12, 7.4, 62, 0.8, 1.05],
	"Moto tacos": [0.92, 0.86, 0.13, 9.0, 58, 1.2, 1.02],
	"Moto custom": [1.06, 1.00, 0.13, 7.0, 62, 0.6, 1.0],
}
## Agarre lateral de cada compuesto en lo suelto: tierra seca, barro y nieve
const LOOSE := {
	"Económico": [0.66, 0.48, 0.26], "Clásico": [0.64, 0.47, 0.27], "Todoterreno": [0.82, 0.68, 0.40], "Deportivo": [0.63, 0.44, 0.22],
	"Altas prestaciones": [0.60, 0.41, 0.20], "Semislick": [0.54, 0.34, 0.16], "Slick": [0.44, 0.25, 0.12], "Lluvia": [0.68, 0.54, 0.26], "Invierno": [0.72, 0.60, 0.50], "Drag": [0.46, 0.25, 0.12],
	"Rally asfalto": [0.60, 0.42, 0.19], "Tierra blanda": [0.93, 0.86, 0.44], "Tierra dura": [0.97, 0.76, 0.38], "Nieve con clavos": [0.76, 0.64, 0.84],
	"Moto calle": [0.62, 0.45, 0.22], "Moto deportiva": [0.54, 0.36, 0.17], "Moto slick": [0.42, 0.24, 0.12], "Moto lluvia": [0.64, 0.50, 0.24], "Moto mixta": [0.78, 0.62, 0.32], "Moto tacos": [0.98, 0.88, 0.46], "Moto custom": [0.58, 0.42, 0.20],
}
## Mejoras mecánicas: clave, nombre, niveles [nombre, precio fijo, parte del precio del coche], qué hace
const UPGRADES := [
	["engine", "Motor", [["Escape y admisión", 1200, 0.05], ["Árboles de levas", 3200, 0.10], ["Motor preparado", 7500, 0.19]], "Más par en toda la gama y más régimen"],
	["turbo", "Turbo", [["Turbo de calle", 3600, 0.11], ["Turbo grande", 8200, 0.22]], "Mucha más fuerza, con retraso al soplar"],
	["gear", "Cambio", [["Embrague reforzado", 700, 0.03], ["Cambio corto", 1900, 0.06], ["Secuencial", 5200, 0.12]], "Cambia más deprisa y pierde menos fuerza"],
	["weight", "Aligerado", [["Fase 1", 900, 0.04], ["Fase 2", 2600, 0.09], ["Fase 3", 6400, 0.16]], "Menos peso: acelera, frena y gira mejor"],
	["brakes", "Frenos", [["Pastillas deportivas", 500, 0.02], ["Discos grandes", 1700, 0.05], ["De competición", 4300, 0.10]], "Muerden más y aguantan mejor el calor"],
	["susp", "Suspensión", [["Muelles cortos", 650, 0.03], ["Regulable", 2100, 0.06], ["De competición", 5000, 0.12]], "Más baja y firme: menos balanceo y más apoyo"],
	["lsd", "Diferencial", [["Autoblocante", 1600, 0.05]], "Reparte la fuerza cuando una rueda patina"],
	["width", "Vías y llantas", [["Un punto más ancha", 1500, 0.05], ["Dos puntos más", 3600, 0.10]], "Más goma en el suelo"],
	["forged", "Interiores forjados", [["Bielas reforzadas", 1500, 0.04], ["Pistones forjados", 3900, 0.09], ["Motor de drag", 8800, 0.16]], "Aguanta más: lo que hace falta para apretar la centralita o usar nitro"],
	["ecu", "Centralita", [["Programable", 1800, 0.03]], "Deja tocar turbo, encendido y tope de vueltas en el banco de potencia"],
	["nitro", "Nitro", [["Kit de 40 CV", 1100, 0.02], ["Kit de 75 CV", 2600, 0.04], ["Kit de 150 CV", 6400, 0.08]], "Un empujón de caballos mientras dura la botella"],
]
const ELECTRIC_NO := ["turbo", "gear", "forged", "ecu", "nitro"]
const IN_ENGINE := ["engine", "turbo", "forged"]      ## las mejoras que se van con el motor cuando se cambia
const NOS := [[0.0, 1.0], [40.0, 22.0], [75.0, 14.0], [150.0, 9.0]]      ## [CV, segundos de botella] de cada kit
## Lo que toca la centralita: clave, nombre, pasos, qué hace
const MAP := [
	["b", "Presión del turbo", 4, "Cada paso, un 5 % más de fuerza"],
	["s", "Avance de encendido", 4, "Cada paso, un 2 % más de fuerza"],
	["r", "Tope de vueltas", 4, "Cada paso, 150 rpm más"],
]
## Reglajes que se pueden tocar en el taller: clave, nombre, mínimo, máximo, paso, unidad, qué hace.
const SETUP := [
	["spring_f", "Muelles delanteros", -5, 5, 1, "", "Más duros: menos balanceo y más subviraje"],
	["spring_r", "Muelles traseros", -5, 5, 1, "", "Más duros: gira más y pierde tracción antes"],
	["arb_f", "Estabilizadora delantera", -5, 5, 1, "", "Más rígida: la trasera agarra más en curva"],
	["arb_r", "Estabilizadora trasera", -5, 5, 1, "", "Más rígida: el coche rota con más facilidad"],
	["damp", "Amortiguadores", -5, 5, 1, "", "Más duros: respuesta rápida, peor en los pianos"],
	["ride", "Altura", -25, 25, 5, "mm", "Más bajo: menos inercia y menos recorrido de suspensión"],
	["bias", "Reparto de frenada", -8, 8, 1, "%", "Hacia delante es más estable; hacia atrás ayuda a girar"],
	["final", "Desarrollo final", -15, 15, 1, "%", "Más corto acelera mejor; más largo corre más"],
	["diff_p", "Autoblocante al acelerar", -30, 30, 5, "%", "Más bloqueo: más tracción y más subviraje a la salida"],
	["diff_c", "Autoblocante al soltar gas", -20, 30, 5, "%", "Más bloqueo: más estable al entrar en la curva"],
	["aero_f", "Carga delantera", -5, 5, 1, "", "Más carga: más dirección en curvas rápidas"],
	["aero_r", "Carga trasera", -5, 5, 1, "", "Más carga: más apoyo detrás y menos velocidad punta"],
]


static func load_file(path: String) -> VehicleSpec:
	var txt := FileAccess.get_file_as_string(path)
	var d: Variant = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY:
		push_error("Ficha de vehículo no válida: " + path)
		return null
	var s := VehicleSpec.new()
	s._apply(d)
	return s


static func load_id(vehicle_id: String) -> VehicleSpec:
	return load_file("res://data/%s/%s.json" % ["bikes" if vehicle_id in list_bikes() else "vehicles", vehicle_id])


static var _ids := PackedStringArray()
static var _seen := {}
static var lock := Mutex.new()      ## los rivales se eligen en otro hilo mientras la calle sigue viva: las fichas compartidas, de uno en uno
## Coches que no pintan nada en una parrilla normal: solo corren entre ellos (o si los conduce el jugador).
const ODD := ["Monoplaza", "Monoplaza clásico", "Clásico de preguerra", "Hot rod", "Camión de raid", "Servicio público"]


static var _bikes := PackedStringArray()
static var _bikes_read := false


## Las motos van aparte: casi todo lo que recorre el catálogo (desguace, rally, copas, tráfico) es cosa de coches
static func list_bikes() -> PackedStringArray:
	lock.lock()
	if not _bikes_read:
		_bikes_read = true
		for f in DirAccess.get_files_at("res://data/bikes"): if f.ends_with(".json"): _bikes.append(f.get_basename())
	var l := _bikes
	lock.unlock()
	return l


## Coches y motos
static func list_all() -> PackedStringArray: return list_ids() + list_bikes()
static func exists(vehicle_id: String) -> bool: return vehicle_id in list_ids() or vehicle_id in list_bikes()
static func is_bike(vehicle_id: String) -> bool: return vehicle_id in list_bikes()


## Solo coches
static func list_ids() -> PackedStringArray:
	lock.lock()
	if _ids.is_empty():
		for f in DirAccess.get_files_at("res://data/vehicles"): if f.ends_with(".json"): _ids.append(f.get_basename())
	var l := _ids
	lock.unlock()
	return l


## Ficha de serie compartida, solo para consultar: quien vaya a tocarla tiene que pedir la suya con load_id().
static func peek(vehicle_id: String) -> VehicleSpec:
	lock.lock()
	if not _seen.has(vehicle_id): _seen[vehicle_id] = load_id(vehicle_id)
	var s: VehicleSpec = _seen[vehicle_id]
	lock.unlock()
	return s


func odd() -> bool: return category in ODD


## Los coches sin parachoques ni maletero normales (monoplazas, hot rods, de preguerra, camiones) no admiten el kit aerodinámico.
func takes_kit() -> bool: return not (odd() and category != "Servicio público") and id != "brennard_skiff"


## En el desguace no aparecen los de museo ni los de competición con la carrocería de una pieza: no hay capó que abrir ni pieza de catálogo que pedir.
func scrappable() -> bool: return takes_kit()


## De una lista de modelos, los que hacen buena pareja con este en una parrilla; el resto, detrás.
func mates(ids: Array) -> Array:
	return ids.filter(func(q: String) -> bool: return peek(q).odd() == odd()) + ids.filter(func(q: String) -> bool: return peek(q).odd() != odd())


func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _apply(d: Dictionary) -> void:
	raw = d
	id = d.id; manufacturer = d.manufacturer; model = d.model; year = int(d.year)
	category = d.category; price = int(d.price); description = d.description
	var me: Dictionary = d.measured
	t_0_100 = float(me.t_0_100); v_max = float(me.v_max); t_0_200 = float(me.t_0_200)
	brake_100 = float(me.brake); lat_g = float(me.lat_g); index = int(me.index)
	tech = d.tech; vis = d.visual
	turbo_share = d.engine.turbo_share; turbo_lag = d.engine.turbo_lag
	default_paint = int(d.paint)
	scene_path = d.scene; sound_bank = d.sound_bank; tone = float(d.get("tone", 1.0))
	drivetrain = d.drivetrain; awd_front_split = d.awd_front_split
	mass = d.mass; weight_front = d.weight_front; cg_height = d.cg_height; dimensions = _v3(d.dimensions)
	front_z = d.wheelbase_front_z; rear_z = d.wheelbase_rear_z; track_half = d.track_half
	wheel_radius = d.wheel_radius; wheel_y = d.wheel_y; wheel_inertia = d.wheel_inertia
	var e: Dictionary = d.engine
	idle_rpm = e.idle; redline = e.redline; limiter = e.limiter; engine_inertia = e.inertia
	friction_base = e.friction_base; friction_rpm = e.friction_rpm; torque_curve = e.torque
	var g: Dictionary = d.gearbox
	ratios = PackedFloat64Array(g.ratios); reverse_ratio = g.reverse; final_drive = g.final
	shift_time = g.shift_time; efficiency = g.efficiency; clutch_torque = g.clutch_torque
	diff_preload = d.differential.preload; diff_power = d.differential.power_lock; diff_coast = d.differential.coast_lock
	var s: Dictionary = d.suspension
	freq_front = s.freq_front; freq_rear = s.freq_rear; damp_bump = s.damp_bump; damp_rebound = s.damp_rebound
	travel = s.travel; arb_front = s.arb_front; arb_rear = s.arb_rear
	brake_torque = d.brakes.torque; brake_bias = d.brakes.bias; handbrake_torque = d.brakes.handbrake
	cda = d.aero.cda; cla_front = d.aero.cla_front; cla_rear = d.aero.cla_rear
	var t: Dictionary = d.tyres
	compound = t.compound; stock_compound = compound
	wet_factor = (BIKE_TYRES if BIKE_TYRES.has(compound) else TYRES)[compound][6]
	_loose = LOOSE[compound]
	mu_long = t.mu_long; mu_lat = t.mu_lat; grip_front = t.grip_front; grip_rear = t.grip_rear; load_sens = t.load_sens
	kappa_peak = t.slip_ratio_peak; alpha_peak = tan(deg_to_rad(t.slip_angle_peak_deg))
	relax_long = t.relax_long; relax_lat = t.relax_lat
	temp_opt = t.temp_opt; temp_width = t.temp_width; wear_rate = t.wear_rate
	steer_lock = deg_to_rad(d.steering.lock_deg); wheel_turns = deg_to_rad(d.steering.wheel_turns_deg)
	bike = str(d.get("kind", "")) == "moto"
	stock_paint = int(d.get("paint", 0))
	if bike:
		curb = d.curb
		radius_f = d.radius_front; tyre_wf = d.tyre_front; tyre_wr = d.tyre_rear
		lean_max = deg_to_rad(d.moto.lean_max); lean_rate = d.moto.lean_rate; turn_min = d.moto.turn_min
		no_wheelie = float(d.moto.wheelie_deg) <= 0.0
		rev_launch = 0.9
		wheelie_at = deg_to_rad(d.moto.wheelie_deg)
		tyre_bulk = 0.20
		launch_rpm = d.moto.get("launch", 0.5)
		cvt = d.moto.get("cvt", 1.0)
	cam_cockpit = _v3(d.cameras.cockpit); cam_hood = _v3(d.cameras.hood)
	chase_dist = d.cameras.chase_dist; chase_height = d.cameras.chase_height


## Monta otro compuesto. El reparto de anchura entre ejes es del coche y no cambia.
func fit_compound(c: String) -> void:
	var from: Dictionary = BIKE_TYRES if bike else (TYRES if TYRES.has(c) else RALLY_TYRES)
	if not from.has(c): return
	var t: Array = from[c]
	_loose = LOOSE[c]
	compound = c
	mu_long = t[0]; mu_lat = t[1]; load_sens = t[2] * load_k; alpha_peak = tan(deg_to_rad(t[3])); kappa_peak = 0.105 * t[3] / 7.2
	temp_opt = t[4]; wear_rate = t[5]; wet_factor = t[6]
	if bike:
		mu_lat = minf(mu_lat, tan(lean_max) * 0.99)      # por mucho que agarre, no tumba más de lo que da la moto
		kappa_peak = 0.105 * float(t[3]) / 6.4


## Agarre en tierra o nieve respecto al que da este neumático en asfalto seco
func loose_grip(surface: int, wet: float) -> float:
	return (float(_loose[2]) if surface == Surfaces.SNOW else lerpf(float(_loose[0]), float(_loose[1]), clampf(wet * 1.4, 0.0, 1.0))) * loose_k / mu_lat


## Agarre en una calzada con agua o con nieve; 1 es asfalto seco
func road_k(wet: float, snow := 0.0) -> float:
	var k := lerpf(1.0, wet_factor, wet) * Surfaces.grip(Surfaces.ASPHALT, wet)
	return k if snow <= 0.0 else lerpf(k, loose_grip(Surfaces.SNOW, 0.0), snow)


## Lo mismo para cualquier piso: 1 es asfalto seco
func surface_k(surface: int, wet: float) -> float:
	if Surfaces.loose(surface): return loose_grip(surface, wet)
	return lerpf(1.0, wet_factor, wet) * Surfaces.grip(surface, wet)


func has_aero() -> bool:
	return cla_front + cla_rear > 0.15


## Aplica los reglajes del taller sobre la ficha de serie. Todos cambian la física de verdad.
func apply_setup(st: Dictionary) -> void:
	if st.is_empty(): return
	var v := func(k: String) -> float: return float(st.get(k, 0))
	freq_front *= 1.0 + 0.045 * v.call("spring_f")
	freq_rear *= 1.0 + 0.045 * v.call("spring_r")
	arb_front *= 1.0 + 0.14 * v.call("arb_f")
	arb_rear *= 1.0 + 0.14 * v.call("arb_r")
	damp_bump *= 1.0 + 0.08 * v.call("damp")
	damp_rebound *= 1.0 + 0.08 * v.call("damp")
	var mm: float = v.call("ride") / 1000.0
	cg_height += mm
	wheel_y -= mm
	var pre := 9.81 / pow(TAU * minf(freq_front, freq_rear), 2.0)
	travel = maxf(travel + mm, pre + 0.075)
	brake_bias = clampf(brake_bias + v.call("bias") / 100.0, 0.35, 0.88)
	final_drive *= 1.0 + v.call("final") / 100.0
	diff_power = clampf(diff_power + v.call("diff_p") / 100.0, 0.0, 0.95)
	diff_coast = clampf(diff_coast + v.call("diff_c") / 100.0, 0.0, 0.95)
	if has_aero():
		var ground := 1.0 - mm * 4.0      # más cerca del suelo, más carga
		var total := cla_front + cla_rear
		cla_front = cla_front * ground * (1.0 + 0.08 * v.call("aero_f"))
		cla_rear = cla_rear * ground * (1.0 + 0.08 * v.call("aero_r"))
		cda *= 1.0 + 0.016 * total * (v.call("aero_f") * 0.6 + v.call("aero_r"))


## Equilibrio de prestaciones: brida o suplemento de potencia y lastre (solo lo llevan los rivales de carreras equilibradas)
func apply_bop(b: Dictionary) -> void:
	var p := float(b.get("power", 1.0))
	for q in torque_curve: q[1] = float(q[1]) * p
	mass *= float(b.get("mass", 1.0))


func is_electric() -> bool:
	return tech.aspiration == "Eléctrico"


## Mejoras que admite este coche: un eléctrico no lleva turbo ni caja que preparar
func upgrades() -> Array:
	if bike: return _bike_upgrades()
	if not is_electric(): return UPGRADES
	var r := []
	for u in UPGRADES:
		if u[0] in ELECTRIC_NO: continue
		if u[0] == "engine":
			r.append(["engine", "Motor eléctrico", [["Inversor revisado", 1200, 0.05], ["Batería de alta descarga", 3200, 0.10], ["Bobinado especial", 7500, 0.19]], "Más par en toda la gama y más régimen"])
		else: r.append(u)
	return r


## Lo que se le hace a una moto. Las claves y los niveles son los mismos que en un coche; cambian las piezas.
const BIKE_UPGRADES := {
	"engine": ["Motor", ["Línea de escape", "Árboles de levas", "Motor preparado"], "Más par en toda la gama y más régimen"],
	"gear": ["Cambio", ["Embrague reforzado", "Cambio rápido", "Cambio de carreras"], "Sube marchas sin soltar el gas y pierde menos fuerza"],
	"weight": ["Aligerado", ["Batería y tornillería", "Llantas forjadas", "Carbono"], "Cada kilo se nota el triple que en un coche"],
	"brakes": ["Frenos", ["Pastillas deportivas", "Bomba radial", "De competición"], "Muerden más y aguantan mejor el calor"],
	"susp": ["Suspensión", ["Muelles progresivos", "Regulable", "Cartucho de carreras"], "Más firme: aguanta la trazada y se hunde menos al frenar"],
	"width": ["Goma", ["Un punto más ancha", "Dos puntos más"], "Más neumático apoyado cuando vas tumbado"],
	"forged": ["Interiores forjados", ["Bielas reforzadas", "Pistones forjados", "Motor de carreras"], "Aguanta más: lo que hace falta para apretar la centralita"],
	"ecu": ["Centralita", ["Programable"], "Deja tocar encendido y tope de vueltas en el banco de potencia"],
}


func _bike_upgrades() -> Array:
	var r := []
	for u in UPGRADES:
		if not BIKE_UPGRADES.has(u[0]) or is_electric() and u[0] in ELECTRIC_NO: continue
		var b: Array = BIKE_UPGRADES[u[0]]
		var nm: Array = b[1]
		if is_electric() and u[0] == "engine": nm = ["Inversor revisado", "Batería de alta descarga", "Bobinado especial"]
		var ls := []
		for i in u[2].size(): ls.append([nm[i], int(u[2][i][1] * 0.055) * 10, u[2][i][2]])
		r.append([u[0], b[0], ls, b[2]])
	return r


## Reglajes que tiene: una moto no lleva estabilizadoras ni diferencial
func setups() -> Array:
	if not bike: return SETUP.filter(func(q: Array) -> bool: return has_aero() or not String(q[0]).begins_with("aero"))
	var r := []
	for q in SETUP:
		if not q[0] in ["spring_f", "spring_r", "damp", "ride", "bias", "final"]: continue
		var c: Array = q.duplicate()
		c[1] = {"spring_f": "Horquilla", "spring_r": "Muelle trasero"}.get(q[0], q[1])
		c[6] = {"spring_f": "Más dura: se hunde menos al frenar", "spring_r": "Más duro: se agacha menos al acelerar", "ride": "Más baja: le cuesta más levantar la rueda"}.get(q[0], q[6])
		r.append(c)
	return r


## Neumáticos de calle y de circuito que se le pueden montar
func tyres() -> Dictionary: return BIKE_TYRES if bike else TYRES
## El de agua que le toca
func rain_tyre() -> String: return "Moto lluvia" if bike else "Lluvia"


## Datos de cualquier compuesto
static func tyre(c: String) -> Array:
	for t: Dictionary in [TYRES, RALLY_TYRES, BIKE_TYRES]: if t.has(c): return t[c]
	return TYRES["Deportivo"]


static func upgrade(k: String) -> Array:
	for u in UPGRADES:
		if u[0] == k: return u
	return []


## Monta las mejoras compradas: cambian la ficha antes de los reglajes, así que todo lo demás (IA, índice, física) las ve.
func apply_upgrades(u: Dictionary) -> void:
	var lv := func(k: String) -> int: return clampi(int(u.get(k, 0)), 0, (upgrade(k)[2] as Array).size())
	var e: int = lv.call("engine")
	var t: int = lv.call("turbo")
	var f: float = [1.0, 1.07, 1.15, 1.25][e]
	if t > 0:
		if turbo_share <= 0.0:
			f *= [1.0, 1.18, 1.36][t]
			turbo_share = [0.0, 0.26, 0.42][t]
			turbo_lag = [0.0, 0.35, 0.60][t]
		else:
			f *= [1.0, 1.10, 1.23][t]
			turbo_share = minf(0.75, turbo_share + [0.0, 0.07, 0.15][t])
			turbo_lag += [0.0, 0.10, 0.25][t]
	if e + t > 0:
		var up: float = 1.0 + [0.0, 0.02, 0.045, 0.08][e]      # con más régimen, la curva se estira
		var c := []
		for q in torque_curve: c.append([float(q[0]) * (up if float(q[0]) > redline * 0.45 else 1.0), float(q[1]) * f])
		torque_curve = c
		redline *= up
		limiter *= up
		clutch_torque *= f * 1.05
	var g: int = lv.call("gear")
	shift_time *= [1.0, 0.72, 0.48, 0.28][g]
	efficiency = minf(0.97, efficiency + 0.006 * g)
	var w: int = lv.call("weight")
	if bike:      # el piloto pesa lo que pesa
		mass -= curb * [0.0, 0.03, 0.065, 0.11][w]
		curb *= [1.0, 0.97, 0.935, 0.89][w]
	else: mass *= [1.0, 0.96, 0.92, 0.87][w]
	cg_height -= 0.004 * w
	var b: int = lv.call("brakes")
	brake_torque *= [1.0, 1.10, 1.22, 1.36][b]
	brake_cool = [1.0, 1.15, 1.45, 1.9][b]
	var s: int = lv.call("susp")
	if s > 0:
		var mm: float = [0.0, 0.012, 0.022, 0.034][s]
		freq_front *= [1.0, 1.10, 1.20, 1.34][s]
		freq_rear *= [1.0, 1.10, 1.20, 1.34][s]
		arb_front *= [1.0, 1.15, 1.35, 1.6][s]
		arb_rear *= [1.0, 1.15, 1.35, 1.6][s]
		damp_bump *= [1.0, 1.05, 1.12, 1.2][s]
		damp_rebound *= [1.0, 1.05, 1.12, 1.2][s]
		cg_height -= mm
		wheel_y -= mm
		load_k = [1.0, 0.98, 0.95, 0.92][s]
		load_sens *= load_k
		travel = maxf(travel - mm, 9.81 / pow(TAU * minf(freq_front, freq_rear), 2.0) + 0.075)
	if lv.call("lsd") > 0:
		diff_preload = maxf(diff_preload, 95.0)
		diff_power = maxf(diff_power, 0.46)
		diff_coast = maxf(diff_coast, 0.22)
	var wd: int = lv.call("width")
	grip_front *= 1.0 + 0.018 * wd
	grip_rear *= 1.0 + 0.018 * wd
	forge = [1.15, 1.32, 1.52, 1.85][lv.call("forged")]
	var nk: int = lv.call("nitro")
	if nk > 0 and not is_electric():
		nos_cv = NOS[nk][0]
		nos_secs = NOS[nk][1]
		clutch_torque *= 1.0 + 0.8 * nos_cv / maxf(40.0, peak_power().x)


## Centralita: más presión, más avance y más vueltas a cambio de que el motor trabaje más cerca del límite
func apply_map(m: Dictionary) -> void:
	if is_electric(): return
	var b := clampi(int(m.get("b", 0)), 0, 4) if turbo_share > 0.0 else 0
	var s := clampi(int(m.get("s", 0)), 0, 4)
	var r := clampi(int(m.get("r", 0)), 0, 4)
	var f := (1.0 + 0.05 * b) * (1.0 + 0.02 * s)
	map_load = f * (1.0 + 0.015 * r)
	if b + s + r == 0: return
	var up := 1.0 + 150.0 * r / redline
	var c := []
	for q in torque_curve: c.append([float(q[0]) * (up if float(q[0]) > redline * 0.6 else 1.0), float(q[1]) * f])
	torque_curve = c
	redline *= up
	limiter *= up
	clutch_torque *= f


## Carga y resistencia de alerones, labios y difusores montados
func apply_look(l: Dictionary) -> void:
	var a := Look.aero(Look.of(l))
	cla_front += a[0]
	cla_rear += a[1]
	cda += a[2]


## Motor, neumáticos, mejoras, reglajes y equilibrado de una vez
func apply_tune(t: Dictionary) -> void:
	if t.has("eng"): Engines.apply(self, t.eng)
	if t.has("up"): apply_upgrades(t.up)
	if t.has("map") and int(t.get("up", {}).get("ecu", 0)) > 0: apply_map(t.map)
	if t.has("look"): apply_look(t.look)
	if t.has("rally"): RallyKit.apply(self, t.rally)
	if t.has("compound"): fit_compound(t.compound)
	if t.has("setup"): apply_setup(t.setup)
	if t.has("bop"): apply_bop(t.bop)


## Índice de rendimiento a partir del tiempo por vuelta calculado en Valdoria (sube al bajar el tiempo)
static func index_from(lap: float) -> int:
	return clampi(roundi(1000.0 * (1.0 - (lap - 92.0) / 75.0)), 50, 999)


## Vuelta en el circuito de casa que corresponde a un índice
static func lap_from(i: float) -> float:
	return 92.0 + 75.0 * (1.0 - i / 1000.0)


## Clase de rendimiento a partir del índice
static func class_of(i: int) -> String:
	for c in [[860, "R"], [700, "S"], [560, "A"], [430, "B"], [300, "C"]]:
		if i >= c[0]: return c[1]
	return "D"


## Falso en los descapotables
func body_roof() -> bool:
	return not bool(vis.get("open", false))


func power_to_weight() -> float:
	return peak_power().x / (mass / 1000.0)


## «coche» o «moto», para los textos
func noun() -> String: return "moto" if bike else "coche"


## Lo que pone en la ficha: en una moto, sin contar a quien la lleva
func weight() -> float: return curb if bike else mass


func display_name() -> String:
	return Loc.f("%s %s", [manufacturer, model])


## Par máximo a plena carga (Nm) para unas rpm dadas.
func torque_at(rpm: float) -> float:
	var c := torque_curve
	if rpm <= c[0][0]:
		return c[0][1] * clampf(rpm / c[0][0], 0.0, 1.0)
	for i in range(1, c.size()):
		if rpm <= c[i][0]:
			var t: float = (rpm - c[i - 1][0]) / (c[i][0] - c[i - 1][0])
			return lerpf(c[i - 1][1], c[i][1], t)
	return maxf(0.0, c[-1][1] * (1.0 - (rpm - c[-1][0]) / 600.0))


func peak_power() -> Vector2:  # CV, rpm
	var best := Vector2.ZERO
	var r := 1000.0
	while r <= limiter:
		var cv := torque_at(r) * r * TAU / 60.0 / 735.5
		if cv > best.x: best = Vector2(cv, r)
		r += 50.0
	return best


func peak_torque() -> Vector2:
	var best := Vector2.ZERO
	for p in torque_curve:
		if p[1] > best.x: best = Vector2(p[1], p[0])
	return best
