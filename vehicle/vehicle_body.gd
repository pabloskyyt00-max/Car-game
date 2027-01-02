class_name VehicleBody
extends RigidBody3D
## Simulación de un coche: suspensión por rueda, neumáticos con deslizamiento combinado y
## longitud de relajación, motor + embrague + caja + diferencial por impulsos, frenos,
## aerodinámica, temperaturas, desgaste y daños mecánicos.
## La usan por igual el jugador y la IA: no hay físicas "de mentira" para los rivales.

## Ayuda de derrape: cuánto corrige el ángulo, cuánto lo frena y deslizamiento máximo que pide al tren delantero (tests/drift_pad.gd)
const AID := [1.0, 0.5, 0.16]
signal engine_blown
signal gear_changed(gear: int)
signal landed(dv: float)      ## caída de un salto: velocidad con la que toca el suelo
var asleep := false          ## aparcado, sin nadie dentro: motor parado
signal collided(strength: float, local_pos: Vector3)
signal rubbed(local_pos: Vector3, v: float)      ## roza contra algo: a qué velocidad
signal mended                                    ## recién reparado

const SUB := 4
const MF_C := 1.45
const MF_B := 1.887       ## tan(PI/2/C): el pico de agarre queda en slip = 1
const AIR := 1.2
const FL := 0
const FR := 1
const RL := 2
const RR := 3

var spec: VehicleSpec
var input := DriverInput.new()
var wheels: Array[WheelState] = []

# Ayudas (0 = apagada)
var abs_on := true
var tc_level := 1.0
var esc_on := false
var auto_gears := true
var steer_assist := 1.0
var drift_aid := 0.0         ## 1: de lado, el volante pide ángulo y las ruedas delanteras se colocan solas
var _pose := 0.0
var _lean := 0.0
var _lean_v := 0.0
var damage_enabled := true
var rough := false            ## en un tramo de rally los saltos rompen cosas
var _air := 0.0
var _vfall := 0.0
var wear_enabled := true
var grease := 1.0          ## agarre del eje trasero sobre una placa deslizante de la autoescuela
var wear_k := 1.0          ## en resistencia los neumáticos se gastan más deprisa

# Estado del tren motriz
var engine_omega := 100.0
var gear := 1              ## -1 marcha atrás, 0 punto muerto
var throttle_eff := 0.0
var clutch := 0.0
var clutch_locked := false
var shift_timer := 0.0
var shift_cooldown := 0.0
var limiter_cut := 0.0
var fuel_cut := false
var steer_state := 0.0     ## -1..1 tras el filtrado
var tc_active := false
var abs_active := false
var nos := 1.0             ## lo que queda en la botella de nitro, 0..1
var nos_on := false        ## soplando ahora mismo
var nos_ok := false        ## dónde se corre deja usarlo
var strain := 0.0          ## castigo del motor por apretarlo de más; al llegar a 1 revienta
var launch := 0            ## 1: quemando rueda en parado; 2: en la línea, embragado mientras se pisa el freno
var _guard := 0.0          ## con los daños apagados, segundos que la centralita recorta para no romper
var _cv := 100.0
var _ev := false
var boost := 0.0           ## presión del turbo, 0..1

# Estado general
var speed := 0.0           ## m/s, con signo
var g_lat := 0.0
var g_long := 0.0
var damage := {"engine": 0.0, "gearbox": 0.0, "aero": 0.0, "suspension": 0.0}
var wetness := 0.0         ## lo escribe el mundo
var snow_road := 0.0       ## nieve sobre la calzada, también
var ambient_temp := 22.0
var slipstream := 0.0      ## 0..1, lo escribe el gestor de carrera
var rule_power := 1.0      ## lo que deja la regla de la carrera: el rey de la pista va perdiendo motor
var frozen_controls := false
var on_track_wheels := 4
var brake_temp := [120.0, 120.0, 120.0, 120.0]

var _cg := Vector3.ZERO
var _z_front := 0.0
var _prev_vel := Vector3.ZERO
var _inv_iw := 1.0
var _surface_cache := {}
var _query := PhysicsRayQueryParameters3D.new()
var _bump_phase := 0.0
var _hit_cooldown := 0.0
var _esc_l := 0.0
var _esc_r := 0.0


func setup(s: VehicleSpec) -> void:
	spec = s
	mass = s.mass
	_cv = maxf(20.0, s.peak_power().x)
	_ev = s.is_electric()
	_cg = Vector3(0, s.cg_height, s.front_z * s.weight_front + s.rear_z * (1.0 - s.weight_front))
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = _cg
	var d := s.dimensions
	# Los coches concentran masa entre ejes: inercia algo menor que la de un prisma macizo.
	inertia = Vector3(d.z * d.z + d.y * d.y, (d.x * d.x + d.z * d.z) * 1.02, (d.x * d.x + d.y * d.y) * 1.15) * s.mass / 12.0
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.02
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	var pm := PhysicsMaterial.new()
	pm.friction = 0.35
	pm.bounce = 0.12
	physics_material_override = pm
	_inv_iw = 1.0 / s.wheel_inertia
	_query.collision_mask = 1
	_query.exclude = [get_rid()]
	wheels.clear()
	for i in 4:
		var w := WheelState.new()
		w.idx = i
		w.front = i < 2
		w.side = -1.0 if i % 2 == 0 else 1.0
		var corner := s.mass * (s.weight_front if w.front else 1.0 - s.weight_front) * 0.5
		var f := s.freq_front if w.front else s.freq_rear
		var om := TAU * f
		w.k_spring = corner * om * om
		var c_crit := 2.0 * corner * om
		w.c_bump = c_crit * s.damp_bump
		w.c_rebound = c_crit * s.damp_rebound
		w.preload_comp = corner * 9.81 / w.k_spring  # compresión en reposo
		# Anclaje = buje con la suspensión totalmente extendida; en reposo el buje queda en su sitio del modelo.
		w.anchor = Vector3(s.track_half * w.side, s.wheel_y - w.preload_comp, s.front_z if w.front else s.rear_z)
		w.temp = 62.0
		wheels.append(w)
	_z_front = s.front_z


## Coloca el coche en un punto del circuito, con todo su estado reiniciado.
func place(xf: Transform3D, initial_speed := 0.0) -> void:
	global_transform = xf
	linear_velocity = -xf.basis.z * initial_speed
	angular_velocity = Vector3.ZERO
	_prev_vel = linear_velocity
	engine_omega = spec.idle_rpm * TAU / 60.0
	gear = 1
	shift_timer = 0.0
	steer_state = 0.0
	clutch = 0.0
	boost = 0.0
	clutch_locked = initial_speed > 5.0
	for w in wheels:
		w.omega = initial_speed / spec.wheel_radius
		w.kappa = 0.0
		w.alpha = 0.0
		w.compression = w.preload_comp
		w.comp_prev = w.preload_comp
	if initial_speed > 5.0:
		for g in range(1, spec.ratios.size() + 1):
			gear = g
			if initial_speed / spec.wheel_radius * total_ratio(g) * 60.0 / TAU < spec.redline * 0.82:
				break
		engine_omega = initial_speed / spec.wheel_radius * total_ratio(gear)
	reset_physics_interpolation()


func repair() -> void:
	for k in damage: damage[k] = 0.0
	strain = 0.0
	for w in wheels: w.damage = 0.0
	mended.emit()


func fit_new_tyres() -> void:
	for w in wheels:
		w.wear = 0.0
		w.temp = 62.0


func gear_label() -> String:
	if gear < 0: return "R"
	if gear == 0: return "N"
	return "D" if spec.ratios.size() == 1 else str(gear)


func rpm() -> float:
	return engine_omega * 60.0 / TAU


func total_ratio(g: int) -> float:
	if g == 0: return 0.0
	if g < 0: return -spec.reverse_ratio * spec.final_drive
	return spec.ratios[g - 1] * spec.final_drive


## Par en la rueda que se puede dar sin que se levante el morro (solo manda en las motos)
func push_cap() -> float: return INF


## Par de retención que deja pasar el embrague al reducir
func hold_cap(_ratio: float) -> float: return INF


func total_damage() -> float:
	return clampf(maxf(damage.engine, maxf(damage.gearbox, maxf(damage.aero, absf(damage.suspension)))), 0.0, 1.0)


func _physics_process(dt: float) -> void:
	if spec == null: return
	var xf := global_transform
	var b := xf.basis
	var up := b.y
	var vel := linear_velocity
	var angv := angular_velocity
	var com := xf * _cg
	var fwd := -b.z
	speed = vel.dot(fwd)
	var acc := (vel - _prev_vel) / dt
	_prev_vel = vel
	g_long = lerpf(g_long, acc.dot(fwd) / 9.81, 0.15)
	g_lat = lerpf(g_lat, acc.dot(b.x) / 9.81, 0.15)
	_hit_cooldown = maxf(0.0, _hit_cooldown - dt)

	var thr := clampf(input.throttle, 0.0, 1.0)
	var brk := clampf(input.brake, 0.0, 1.0)
	var hb := clampf(input.handbrake, 0.0, 1.0)
	if frozen_controls:
		brk = 1.0
		hb = 1.0
		gear = 1
	# Con cambio automático, el freno mantenido en parado engrana la marcha atrás.
	if auto_gears and not frozen_controls:
		if gear == -1:
			var t := thr
			thr = brk
			brk = t
			if input.throttle > 0.1 and speed > -0.8: gear = 1
		elif input.brake > 0.5 and input.throttle < 0.1 and absf(speed) < 0.6 and hb < 0.5 and launch == 0:
			gear = -1

	if not frozen_controls and thr < 0.02 and absf(speed) < 0.4: brk = maxf(brk, 0.35)  # retención en parado

	_update_steering(dt, vel, b)
	_update_gears(dt, thr)

	# --- Suspensión y contacto -------------------------------------------------
	_contacts(dt, xf, up)

	if rough: _landing(dt, vel)
	_apply_suspension(dt, up, b)

	# --- Neumáticos y tren motriz ------------------------------------------------
	var wet := wetness
	var tyre_wet := lerpf(1.0, spec.wet_factor, wet)
	for w in wheels:
		if not w.contact:
			w.vx = 0.0
			w.vy = 0.0
			continue
		var pv := vel + angv.cross(w.point - com)
		var f := fwd
		if w.steer != 0.0: f = fwd.rotated(up, -w.steer)
		f = (f - w.normal * f.dot(w.normal)).normalized()
		var s := f.cross(w.normal)  # hacia la derecha
		w.vx = pv.dot(f)
		w.vy = pv.dot(s)
		var sn := snow_road if snow_road > 0.0 and w.surface in [Surfaces.ASPHALT, Surfaces.CONCRETE, Surfaces.KERB] else 0.0
		var soft: float = maxf(Surfaces.SOFT[w.surface], 0.9 * sn)
		w.kp = spec.kappa_peak * (1.0 + 1.3 * soft)
		w.ap = spec.alpha_peak * (1.0 + 0.9 * soft)
		w.mc = MF_C - 0.30 * soft
		w.mb = tan(PI * 0.5 / w.mc) if soft > 0.0 else MF_B
		var loose := Surfaces.loose(w.surface)
		var surf := spec.loose_grip(w.surface, wet) if loose else Surfaces.grip(w.surface, wet) * tyre_wet
		if sn > 0.0: surf = lerpf(surf, spec.loose_grip(Surfaces.SNOW, 0.0), sn)
		var tt := (w.temp - spec.temp_opt) / spec.temp_width
		var tg := 1.0 - (0.05 if loose else 0.17) * minf(tt * tt, 2.0)
		var aqua := 1.0
		if wet > 0.55 and absf(w.vx) > 42.0:
			aqua = 1.0 - minf(0.4, (wet - 0.55) * (absf(w.vx) - 42.0) * 0.03)
		w.grip = surf * tg * aqua * (1.0 - 0.28 * w.wear * w.wear) * (1.0 - 0.35 * w.damage) * (0.52 if w.flat else 1.0) * (spec.grip_front if w.front else spec.grip_rear)
		if launch == 1 and (spec.drivetrain == "AWD" or w.front == (spec.drivetrain == "FWD")): w.grip *= 0.42      # el charco de la zona de quemado
		if grease < 1.0 and not w.front: w.grip *= grease

	_simulate_drivetrain(dt, thr, brk, hb)

	for w in wheels:
		if not w.contact: continue
		var f := fwd
		if w.steer != 0.0: f = fwd.rotated(up, -w.steer)
		f = (f - w.normal * f.dot(w.normal)).normalized()
		var s := f.cross(w.normal)
		var roll := -signf(w.vx) * minf(1.0, absf(w.vx) * 2.0) * (Surfaces.ROLLING[w.surface] + (0.07 if w.flat else 0.0)) * w.load_n
		apply_force(f * (w.fx + roll) + s * w.fy, w.point - xf.origin)
		_heat_and_wear(w, dt)

	_apply_aero(xf, vel, fwd, up)


## Dónde pisa cada rueda y cuánto va comprimida la suspensión
func _contacts(dt: float, xf: Transform3D, up: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var r := spec.wheel_radius
	var ray_len := r + 0.03
	on_track_wheels = 0
	_bump_phase += absf(speed) * dt
	for w in wheels:
		var a := xf * w.anchor
		_query.from = a + up * 0.15
		_query.to = a - up * ray_len
		var hit := space.intersect_ray(_query)
		w.comp_prev = w.compression
		if hit.is_empty():
			w.contact = false
			w.compression = maxf(0.0, w.compression - 3.0 * dt)
			w.load_n = 0.0
			continue
		var n: Vector3 = hit.normal
		if n.dot(up) < 0.3:
			w.contact = false
			w.load_n = 0.0
			continue
		w.contact = true
		w.normal = n
		w.point = hit.position
		w.surface = _surface_of(hit.collider)
		if w.surface != Surfaces.GRASS and w.surface != Surfaces.GRAVEL: on_track_wheels += 1
		var rough: float = Surfaces.ROUGH[w.surface]
		var ph := _bump_phase * 2.1 + w.idx * 1.7 + (0.0 if w.front else 2.8 * 2.1)
		var bump := rough * (sin(ph) + 0.6 * sin(ph * 2.37 + w.side) + 0.4 * sin(ph * 5.1))
		var comp := r + bump - (a - w.point).dot(up) - (0.045 if w.flat else 0.0)
		if comp <= 0.0:
			w.contact = false
			w.compression = 0.0
			w.load_n = 0.0
			continue
		w.compression = minf(comp, spec.travel + 0.05)


## Caer de un salto castiga suspensión, llantas y bajos según la velocidad de caída contra el suelo
func _landing(dt: float, vel: Vector3) -> void:
	var on := 0
	for w in wheels: if w.contact: on += 1
	if on == 0:
		_air += dt
		return
	if _air > 0.12:
		var n := Vector3.ZERO
		for w in wheels: if w.contact: n += w.normal
		var dv := maxf(0.0, -vel.dot(n.normalized()))
		if dv > 1.2: landed.emit(dv)
		if damage_enabled and dv > 2.6:
			var a := (dv - 2.6) * 0.030
			damage.suspension = clampf(float(damage.suspension) + a * spec.land_k * (1.0 if wheels[0].load_n > wheels[1].load_n else -1.0), -1.0, 1.0)
			damage[&"engine" if float(spec.vis.engine_z) < 0.0 else &"gearbox"] = minf(1.0, float(damage[&"engine" if float(spec.vis.engine_z) < 0.0 else &"gearbox"]) + a * 0.55 * spec.sump_k)
	_air = 0.0


func _surface_of(c: Object) -> int:
	var cid := c.get_instance_id()
	if _surface_cache.has(cid): return _surface_cache[cid]
	var s: int = c.get_meta("surface", 0)
	_surface_cache[cid] = s
	return s


func _apply_suspension(dt: float, up: Vector3, _b: Basis) -> void:
	for axle in 2:
		var l := wheels[axle * 2]
		var rr := wheels[axle * 2 + 1]
		var arb := (spec.arb_front if axle == 0 else spec.arb_rear) * (l.compression - rr.compression)
		for w: WheelState in [l, rr]:
			if not w.contact: continue
			var v := (w.compression - w.comp_prev) / dt
			var c := w.c_bump if v > 0.0 else w.c_rebound
			if absf(v) > 0.25: c *= 0.25 / absf(v) + 0.45 * (1.0 - 0.25 / absf(v))  # amortiguador digresivo
			var f := w.k_spring * w.compression + c * v + arb * (1.0 if w.side < 0.0 else -1.0)
			var stop := w.compression - (spec.travel - 0.035)
			if stop > 0.0: f += stop * w.k_spring * 6.0  # tope de goma
			f = clampf(f, 0.0, spec.mass * 9.81 * 3.0)
			w.load_n = f * maxf(0.2, up.dot(w.normal))
			apply_force(w.normal * w.load_n, w.point - global_position)


func _tyre(w: WheelState, h: float) -> void:
	# Deslizamientos con longitud de relajación, integrados de forma implícita (estable a cualquier velocidad).
	var avx := absf(w.vx)
	var vs := w.omega * spec.wheel_radius - w.vx
	var rx := spec.relax_long
	var ry := spec.relax_lat
	w.kappa = clampf((w.kappa + h * vs / rx) / (1.0 + h * avx / rx), -2.5, 2.5)
	w.alpha = clampf((w.alpha + h * w.vy / ry) / (1.0 + h * avx / ry), -2.0, 2.0)
	var kn := w.kappa / w.kp
	var an := w.alpha / w.ap + w.camber
	var rho := sqrt(kn * kn + an * an)
	w.slip = rho
	if rho < 1e-5:
		w.fx = 0.0
		w.fy = 0.0
		return
	var f0 := spec.mass * 9.81 * 0.25
	var ls := clampf(1.0 - spec.load_sens * (w.load_n / f0 - 1.0), 0.55, 1.12)
	var shape := sin(w.mc * atan(w.mb * rho))
	var common := w.load_n * ls * w.grip * shape / rho
	w.fx = common * spec.mu_long * kn
	w.fy = -common * spec.mu_lat * an
	# Amortiguación de la carcasa casi en parado, para que el coche no oscile.
	if avx < 3.0:
		var k := (1.0 - avx / 3.0) * 0.06 * w.load_n
		var lim := w.load_n * spec.mu_lat * w.grip
		w.fy = clampf(w.fy - w.vy * k * 20.0, -lim, lim)
		w.fx = clampf(w.fx + vs * k * 32.0, -lim, lim)


func _simulate_drivetrain(dt: float, thr: float, brk: float, hb: float) -> void:
	var h := dt / SUB
	var iw := spec.wheel_inertia
	var ie := spec.engine_inertia
	var ratio := total_ratio(gear)
	var shifting := shift_timer > 0.0
	var max_rpm_om := spec.limiter * TAU / 60.0
	var idle_om := spec.idle_rpm * TAU / 60.0
	var share_f := 0.0
	if spec.drivetrain == "FWD": share_f = 1.0
	elif spec.drivetrain == "AWD": share_f = spec.awd_front_split
	var share_r := 1.0 - share_f

	# Control de tracción: recorta par según el exceso de deslizamiento de las ruedas motrices.
	tc_active = false
	var tc := 1.0
	if tc_level > 0.0 and gear != 0 and launch != 1:
		var worst := 0.0
		for w in wheels:
			if (w.front and share_f > 0.0) or (not w.front and share_r > 0.0):
				if w.contact:
					var kn := maxf(0.0, w.kappa * signf(ratio) / w.kp)
					var an := w.alpha / w.ap + w.camber
					if kn > 0.15: worst = maxf(worst, sqrt(kn * kn + 0.65 * an * an))
		var lim := lerpf(2.6, 1.05, tc_level) + 2.2 / (1.0 + absf(speed) * 0.35)  # en la salida se admite más deslizamiento
		# Con el control de estabilidad puesto se queda antes del máximo agarre al ganar velocidad: a la trasera le sobra sujeción lateral
		if esc_on and Surfaces.SOFT[wheels[RL].surface] == 0.0: lim -= 0.42 * tc_level * share_r * smoothstep(10.0, 28.0, speed)
		if worst > lim:
			tc = clampf(1.0 - (worst - lim) * (1.8 if esc_on and share_r > 0.0 else 0.9), 0.05, 1.0)
			tc_active = thr > 0.2
	# Control de estabilidad: si el coche rota más de lo pedido, corta gas.
	_esc_l = 0.0
	_esc_r = 0.0
	if esc_on and speed > 8.0 and not spec.bike:      # una moto no tiene lados que frenar
		var beta := atan2(linear_velocity.dot(global_basis.x), maxf(speed, 1.0))
		var b0 := 0.07 + 0.26 * float(Surfaces.SOFT[wheels[RL].surface])      # en tierra ir cruzado es lo normal: solo corta si se pasa mucho
		if absf(beta) > b0: tc *= clampf(1.0 - (absf(beta) - b0) * 7.0, 0.0, 1.0)
		# frena la rueda delantera exterior. Cuenta también lo deprisa que se va o que vuelve: así ni llega tarde ni se pasa al otro lado
		_beta_v = lerpf(_beta_v, (beta - _beta) / dt, 0.2)
		_beta = beta
		var see := beta + 0.16 * _beta_v
		var corr := clampf((absf(see) - b0) * 9.0, 0.0, 1.0) * 1500.0
		if see < 0.0: _esc_l = corr
		else: _esc_r = corr
	else:
		_beta = 0.0
		_beta_v = 0.0

	var target_thr := 0.0 if shifting else thr * tc
	throttle_eff = move_toward(throttle_eff, target_thr, dt * 20.0)
	var pwr := 1.0 - 0.6 * float(damage.engine) if not blown() else 0.15
	var extra := _press_on(dt, thr)
	if _guard > 0.0: pwr *= 0.75
	pwr *= rule_power
	if spec.turbo_share > 0.0:
		# El turbo necesita gases: sopla con gas y vueltas, tarda en cargar y se vacía enseguida al levantar.
		var gas := (throttle_eff if clutch_locked else maxf(throttle_eff, thr)) * smoothstep(spec.idle_rpm * 1.3, spec.idle_rpm * 1.3 + 1900.0, rpm())
		if gas > boost: boost += (gas - boost) * (1.0 - exp(-dt / (spec.turbo_lag * lerpf(1.6, 0.7, clampf(rpm() / spec.redline, 0.0, 1.0)))))
		else: boost = move_toward(boost, gas, dt * (1.2 if shifting else 5.0))
		pwr *= 1.0 - spec.turbo_share * (1.0 - boost)

	# Embrague automático: patina al arrancar y se cierra al ganar velocidad.
	var drv_om := 0.0
	if share_f > 0.0: drv_om += share_f * 0.5 * (wheels[FL].omega + wheels[FR].omega)
	if share_r > 0.0: drv_om += share_r * 0.5 * (wheels[RL].omega + wheels[RR].omega)
	var sync_om := drv_om * ratio
	var tcl := 0.0
	if gear == 0 or shifting or frozen_controls:
		clutch = 0.0
		clutch_locked = false
	elif launch == 2 and brk > 0.1:      # en la línea: el motor espera a medio régimen, tanto como se pise
		clutch = 0.0
		clutch_locked = false
		throttle_eff = move_toward(throttle_eff, clampf((lerpf(idle_om * 1.2, spec.redline * TAU / 60.0 * 0.62, thr) - engine_omega) * 0.02 + 0.10, 0.0, thr), dt * 40.0)
	elif clutch_locked and sync_om > idle_om * 0.95:
		clutch = move_toward(clutch, 1.0, dt * 22.0)
		tcl = spec.clutch_torque * clutch
	elif sync_om > idle_om * 1.15 and (engine_omega < sync_om * 1.12 or gear > 1) and (launch != 2 or tc_level <= 0.0 or _bite(share_f, share_r) < 1.0):
		clutch_locked = true
		tcl = spec.clutch_torque * clutch
	else:
		# Salida: el embrague patina transmitiendo justo el par que admiten los neumáticos,
		# mientras el motor se mantiene en el régimen de lanzamiento.
		clutch_locked = false
		var trac := 0.0
		var over := 0.0
		for w in wheels:
			var sh := share_f if w.front else share_r
			if sh > 0.0 and w.contact:
				trac += w.load_n * spec.mu_long * w.grip * spec.wheel_radius
				over = maxf(over, w.kappa * signf(ratio) / w.kp)
		var want := minf(trac, push_cap()) / maxf(absf(ratio), 0.1) * clampf(thr * 1.1, 0.0, 1.0)
		if launch == 1: want *= 2.4      # aquí se trata de que patinen
		elif launch == 2 and tc_level > 0.0: want *= clampf(1.05 - _bite(share_f, share_r) * 0.4 * tc_level, 0.25, 1.05)      # control de salida
		elif tc_level > 0.0 and over > 1.2: want *= clampf(1.0 - (over - 1.2) * 0.5 * tc_level, 0.35, 1.0)
		var hold := lerpf(idle_om * 1.3, spec.redline * TAU / 60.0 * spec.launch_rpm, thr)
		# No calar el motor; con turbo, además, dejarlo subir de vueltas antes de soltar el embrague.
		var tk := maxf(minf(1.0, spec.turbo_share * 1.7), spec.rev_launch) * thr
		var room := clampf((engine_omega - lerpf(idle_om * 0.9, hold * 0.62, tk)) / lerpf(idle_om * 0.35, hold * 0.35, tk), 0.0, 1.0)
		clutch = move_toward(clutch, clampf(want * room / spec.clutch_torque, 0.0, 1.0), dt * 9.0)
		tcl = spec.clutch_torque * clutch
		if thr > 0.02:
			throttle_eff = move_toward(throttle_eff, clampf((hold - engine_omega) * 0.02 + 0.45, 0.0, thr), dt * 40.0)
			tc_active = false
	var bt_front := spec.brake_torque * spec.brake_bias * 0.5 * brk
	var bt_rear := spec.brake_torque * (1.0 - spec.brake_bias) * 0.5 * brk
	abs_active = false
	var acc_fx := [0.0, 0.0, 0.0, 0.0]
	var acc_fy := [0.0, 0.0, 0.0, 0.0]
	var inv_drive := share_f * share_f * 0.5 / iw + share_r * share_r * 0.5 / iw

	var hop := hold_cap(absf(ratio))
	for _s in SUB:
		# Motor
		var erpm := engine_omega * 60.0 / TAU
		if erpm > spec.limiter: limiter_cut = 0.045
		limiter_cut = maxf(0.0, limiter_cut - h)
		fuel_cut = limiter_cut > 0.0
		var thr_e := 0.0 if fuel_cut else throttle_eff
		if engine_omega < idle_om: thr_e = maxf(thr_e, clampf((idle_om - engine_omega) / idle_om * 6.0 + 0.08, 0.0, 0.6))
		var fric := spec.friction_base + spec.friction_rpm * erpm
		var te := (spec.torque_at(erpm) * pwr + fric + (extra / maxf(engine_omega, spec.redline * 0.047) if nos_on else 0.0)) * thr_e - fric
		if thr_e > 0.0 and te > 0.0: te *= spec.efficiency
		engine_omega = maxf(engine_omega + te / ie * h, idle_om * 0.55)

		# Reacción del suelo en las ruedas
		for w in wheels:
			if w.contact: w.omega -= w.fx * spec.wheel_radius * _inv_iw * h
			else: w.omega *= 1.0 - 0.2 * h

		# Embrague como impulso limitado: iguala motor y ruedas sin inestabilidad numérica
		var axle_torque := 0.0
		if tcl > 0.0 and ratio != 0.0:
			var om_d := 0.0
			if share_f > 0.0: om_d += share_f * 0.5 * (wheels[FL].omega + wheels[FR].omega)
			if share_r > 0.0: om_d += share_r * 0.5 * (wheels[RL].omega + wheels[RR].omega)
			var rel := engine_omega - ratio * om_d
			var j := rel / (1.0 / ie + ratio * ratio * inv_drive)
			j = clampf(j, -minf(tcl, hop) * h, tcl * h)
			engine_omega -= j / ie
			var jw := j * ratio
			axle_torque = jw / h
			if share_f > 0.0:
				wheels[FL].omega += jw * share_f * 0.5 * _inv_iw
				wheels[FR].omega += jw * share_f * 0.5 * _inv_iw
			if share_r > 0.0:
				wheels[RL].omega += jw * share_r * 0.5 * _inv_iw
				wheels[RR].omega += jw * share_r * 0.5 * _inv_iw

		# Autoblocante
		var lock_t := spec.diff_preload + absf(axle_torque) * (spec.diff_power if axle_torque * signf(ratio) > 0.0 else spec.diff_coast)
		if share_f > 0.0: _lock_axle(wheels[FL], wheels[FR], lock_t * share_f * 0.6 * h)
		if share_r > 0.0: _lock_axle(wheels[RL], wheels[RR], lock_t * share_r * h)

		# Frenos con ABS por rueda
		for w in wheels:
			var bt := bt_front if w.front else bt_rear
			if launch == 1:      # solo frena el eje que no empuja
				bt = 0.0 if (share_f if w.front else share_r) > 0.0 else spec.brake_torque * 0.5
			elif brk > 0.0:
				if abs_on and absf(w.vx) > 2.5 and w.contact:
					var rel_s := -w.kappa * signf(w.vx) / w.kp
					# Reparto en curva (EBD): si el neumático ya trabaja de lado, admite menos frenada, sobre todo detrás.
					var side_use := clampf(absf(w.alpha / w.ap + w.camber), 0.0, 1.0)
					var lim_s := 1.05 * sqrt(maxf(0.02 if not w.front else 0.12, 1.0 - side_use * side_use * (0.96 if not w.front else 0.75)))
					if rel_s > lim_s:
						w.abs_cut = maxf(0.12, w.abs_cut - h * 26.0)
						abs_active = true
					else:
						w.abs_cut = minf(1.0, w.abs_cut + h * 9.0)
				else:
					w.abs_cut = 1.0
				bt *= w.abs_cut
				var bt_c: float = brake_temp[w.idx]
				if bt_c > 620.0: bt *= maxf(0.55, 1.0 - (bt_c - 620.0) * 0.0012)
			else:
				w.abs_cut = 1.0
			if not w.front: bt += spec.handbrake_torque * hb
			else: bt += _esc_l if w.side < 0.0 else _esc_r
			if bt > 0.0:
				var dj := bt * _inv_iw * h
				w.omega = 0.0 if absf(w.omega) <= dj else w.omega - signf(w.omega) * dj
				brake_temp[w.idx] += bt * absf(w.omega) * h * 0.000028
			if w.contact:
				_tyre(w, h)
				acc_fx[w.idx] += w.fx
				acc_fy[w.idx] += w.fy
			else:
				w.fx = 0.0
				w.fy = 0.0
				w.kappa = 0.0
				w.alpha = 0.0
				w.slip = 0.0
			w.angle = fposmod(w.angle + w.omega * h, TAU)

	for w in wheels:
		w.fx = acc_fx[w.idx] / SUB
		w.fy = acc_fy[w.idx] / SUB
		var bt_c: float = brake_temp[w.idx]
		brake_temp[w.idx] = bt_c - (bt_c - ambient_temp) * dt * (0.02 + 0.0016 * absf(speed)) * spec.brake_cool
	if engine_omega > max_rpm_om * 1.12 and damage_enabled:  # reducción excesiva: pasada de vueltas
		damage.engine = minf(1.0, float(damage.engine) + dt * 0.12)


## Lo que patina de más (m/s) la rueda motriz más suelta, descontando lo que le hace falta para tirar
func _bite(share_f: float, share_r: float) -> float:
	var m := 0.0
	for w in wheels: if (share_f if w.front else share_r) > 0.0 and w.contact: m = maxf(m, w.omega * spec.wheel_radius - w.vx * (1.0 + 1.1 * w.kp) - 0.35)
	return m


func blown() -> bool:
	return float(damage.engine) > 0.995


## Nitro y castigo del motor: devuelve la potencia de más (W) mientras sopla la botella
func _press_on(dt: float, thr: float) -> float:
	if _ev or frozen_controls:
		nos_on = false
		return 0.0
	var k := rpm() / spec.redline
	var hard := throttle_eff > 0.6 and thr > 0.7 and k > 0.33
	nos_on = nos_ok and input.nitro and spec.nos_cv > 0.0 and nos > 0.0 and gear > 0 and clutch > 0.6 and hard and _guard <= 0.0 and not blown()
	var out := 0.0
	var press := spec.map_load
	if nos_on:
		out = spec.nos_cv * 735.5 * lerpf(0.35, 1.0, smoothstep(0.0, 0.12, nos))      # con la botella en las últimas pierde presión
		nos = maxf(0.0, nos - dt / spec.nos_secs)
		press *= 1.0 + spec.nos_cv / _cv
	_guard = maxf(0.0, _guard - dt)
	var over := press / spec.forge - 1.0
	if over > 0.0 and hard and not blown(): strain += over * 2.2 * k * dt
	else: strain = maxf(0.0, strain - 0.10 * dt)
	if strain >= 1.0:
		if damage_enabled:
			damage.engine = 1.0
			strain = 0.0
			engine_blown.emit()
		else:
			_guard = 6.0
			strain = 0.4
	return out


func _lock_axle(a: WheelState, c: WheelState, jmax: float) -> void:
	var j := clampf((a.omega - c.omega) * 0.5 * spec.wheel_inertia, -jmax, jmax)
	a.omega -= j * _inv_iw
	c.omega += j * _inv_iw


func _update_steering(dt: float, vel: Vector3, b: Basis) -> void:
	var target := clampf(input.steer, -1.0, 1.0)
	var v := absf(speed)
	if steer_assist > 0.0 and not frozen_controls:
		# Limita el giro al ángulo que el tren delantero puede aprovechar y añade contravolante natural.
		var loose := Surfaces.loose(wheels[FL].surface) and Surfaces.loose(wheels[FR].surface)
		var grip_g := lerpf(1.15 * Surfaces.grip(0, wetness), spec.mu_lat * spec.loose_grip(Surfaces.SNOW, 0.0), snow_road) if not loose else spec.mu_lat * spec.loose_grip(wheels[FL].surface, wetness)
		var useful := atan(2.8 * grip_g * 9.81 / maxf(v * v, 1.0)) + atan(maxf(wheels[FL].ap, wheels[FR].ap)) * 1.05
		var lim := minf(1.0, useful / spec.steer_lock)
		target *= lerpf(1.0, lim, steer_assist)
		if v > 6.0 and speed > 0.0:
			var fpos := b * (Vector3(0, 0, _z_front) - _cg)
			var fv := vel + angular_velocity.cross(fpos)
			var beta := atan2(vel.dot(b.x), maxf(speed, 1.0))
			var slide := atan2(fv.dot(b.x), maxf(speed, 1.0))
			if absf(beta) > 0.05:
				target += clampf(slide * 0.75 * smoothstep(0.05, 0.16, absf(beta)) / spec.steer_lock, -0.8, 0.8) * steer_assist
	var aid := 0.0
	if drift_aid > 0.0 and speed > 5.0 and not frozen_controls:
		# Ayuda de derrape: el tren delantero sigue a su propio deslizamiento (contravolante) y solo empuja lo que admite el
		# neumático para llevar el coche al ángulo pedido. No hay más fuerza que la de las ruedas.
		var lean := atan2(vel.dot(b.x), maxf(speed, 1.0))
		var run := vel + angular_velocity.cross(b * (Vector3(0, 0, _z_front) - _cg))
		_lean_v = lerpf(_lean_v, (lean - _lean) / dt, 0.25)
		_lean = lean
		aid = drift_aid * maxf(smoothstep(0.07, 0.18, absf(lean)), input.handbrake)
		var ask := clampf(input.steer, -1.0, 1.0)
		# Con teclas, apretar pide ángulo deprisa y soltar lo devuelve despacio: de golpe, el coche se iría de latigazo al otro lado
		_pose = move_toward(_pose, ask, dt * (9.0 if input.analog_steer else (2.6 if ask * _pose >= 0.0 and absf(ask) > absf(_pose) else 1.5)))
		target = lerpf(target, (atan2(run.dot(b.x), maxf(speed, 1.0)) + clampf(AID[0] * (lean + _pose * (0.80 if input.analog_steer else 0.62)) + AID[1] * _lean_v, -AID[2], AID[2])) / spec.steer_lock, aid)
	else:
		_pose = 0.0
		_lean_v = 0.0
	target = clampf(target, -1.0, 1.0)
	if input.analog_steer or aid > 0.5:
		steer_state = lerpf(steer_state, target, 1.0 - exp(-dt * 30.0))
	else:
		var rate := lerpf(4.6, 2.6, clampf(v / 60.0, 0.0, 1.0))
		if absf(target) < absf(steer_state) or signf(target) != signf(steer_state): rate *= 1.8
		steer_state = move_toward(steer_state, target, rate * dt * clampf(absf(target - steer_state) * 4.0 + 0.25, 0.25, 1.0))
	var ang := steer_state * spec.steer_lock
	ang += float(damage.suspension) * 0.02  # dirección torcida tras un golpe
	if absf(ang) < 1e-5:
		wheels[FL].steer = 0.0
		wheels[FR].steer = 0.0
	else:  # geometría Ackermann parcial
		var wb := spec.rear_z - spec.front_z
		var rad := wb / tan(ang)
		var in_l := atan(wb / (rad + spec.track_half))
		var in_r := atan(wb / (rad - spec.track_half))
		wheels[FL].steer = lerpf(ang, in_l, 0.6)
		wheels[FR].steer = lerpf(ang, in_r, 0.6)


func _update_gears(dt: float, thr: float) -> void:
	shift_timer = maxf(0.0, shift_timer - dt)
	shift_cooldown = maxf(0.0, shift_cooldown - dt)
	if frozen_controls:
		input.shift_up = false
		input.shift_down = false
		return
	if input.shift_up:
		input.shift_up = false
		if gear < spec.ratios.size(): _shift(gear + 1)
	if input.shift_down:
		input.shift_down = false
		if gear > -1 and not (gear <= 1 and speed > 3.0):
			# Protección electrónica: no admite reducciones que revienten el motor.
			if gear <= 1 or speed / spec.wheel_radius * total_ratio(gear - 1) * 60.0 / TAU < spec.limiter * 1.02:
				_shift(gear - 1)
	_since_shift += dt
	if not auto_gears or gear < 1 or shift_cooldown > 0.0 or shift_timer > 0.0: return
	var road_rpm := speed / spec.wheel_radius * total_ratio(gear) * 60.0 / TAU
	# El neumático que tira siempre patina un poco y el motor llega al corte antes que la carretera: si se queda ahí con las ruedas
	# ya agarradas, sube de marcha. Si aún derrapan no, que al soltarlas en la siguiente se iría de lado.
	var spin := 0.0
	for w in wheels: if spec.drivetrain == "AWD" or w.front == (spec.drivetrain == "FWD"): spin = maxf(spin, w.kappa / w.kp)
	_cut_t = 0.0 if fuel_cut else _cut_t + dt
	_rev_t = _rev_t + dt if thr > 0.6 and spin < 0.6 and (_cut_t < 0.12 or engine_omega * 60.0 / TAU > spec.redline) else 0.0
	if gear < spec.ratios.size() and clutch > 0.7:
		var up_at := lerpf(spec.redline * 0.62, spec.redline * 0.99, smoothstep(0.25, 0.85, thr))
		# En pleno apoyo mantiene la marcha, y no deshace un cambio recién hecho.
		if absf(g_lat) > 0.55 or (_last_dir < 0 and _since_shift < 1.6): up_at = maxf(up_at, spec.redline * 0.97)
		if road_rpm > up_at or (_rev_t > (0.25 if absf(g_lat) < 0.55 else 0.7) and road_rpm > spec.redline * 0.86): _shift(gear + 1)
	if gear > 1 and (_last_dir <= 0 or _since_shift > 1.3 or input.brake > 0.25):
		var lower := speed / spec.wheel_radius * total_ratio(gear - 1) * 60.0 / TAU
		var down_at := lerpf(spec.redline * 0.40, spec.redline * 0.80, smoothstep(0.3, 0.9, maxf(thr, input.brake)))
		if lower < down_at: _shift(gear - 1)


var _since_shift := 9.0
var _rev_t := 0.0            ## segundos seguidos en la línea roja o rebotando en el corte
var _beta := 0.0             ## ángulo de deriva del paso anterior y lo deprisa que cambia
var _beta_v := 0.0
var _cut_t := 9.0            ## segundos desde el último corte de gasolina
var _last_dir := 0


func _shift(g: int) -> void:
	_last_dir = signi(g - gear)
	_since_shift = 0.0
	_rev_t = 0.0
	gear = g
	shift_timer = spec.shift_time * (1.0 + 2.5 * float(damage.gearbox))
	shift_cooldown = 0.35
	gear_changed.emit(g)


func _heat_and_wear(w: WheelState, dt: float) -> void:
	var svx := w.omega * spec.wheel_radius - w.vx
	w.slide_v = sqrt(svx * svx + w.vy * w.vy)
	var pw := absf(w.fx * svx) + absf(w.fy * w.vy)
	var flex := w.load_n * absf(w.vx) * 0.0095  # histéresis de la carcasa
	var cool := (w.temp - ambient_temp - 8.0) * (24.0 + 3.1 * absf(w.vx)) * (1.0 + 2.2 * wetness)
	if launch == 1: pw *= 3.0      # quieto sobre su propio charco de goma, el calor no se va a ningún sitio
	w.temp = clampf(w.temp + ((pw * 0.62 + flex) / spec.tyre_bulk - cool) / 13500.0 * dt, ambient_temp, 190.0)
	if wear_enabled:
		var hot := 1.0 + maxf(0.0, w.temp - spec.temp_opt - 25.0) * 0.04
		w.wear = minf(1.0, w.wear + pw * hot * spec.wear_rate * wear_k * dt * 2.6e-9)


func _apply_aero(xf: Transform3D, vel: Vector3, fwd: Vector3, up: Vector3) -> void:
	var v2 := vel.length_squared()
	if v2 < 1.0: return
	var q := 0.5 * AIR * v2
	var tow := 1.0 - 0.32 * slipstream
	var da := float(damage.aero)
	apply_force(-vel.normalized() * q * spec.cda * tow * (1.0 + 0.25 * da), xf.basis * Vector3(0, 0.52, _cg.z))
	var qf := q * clampf(vel.normalized().dot(fwd), 0.0, 1.0)
	apply_force(-up * qf * spec.cla_front * (1.0 - 0.5 * da) * (1.0 - 0.25 * slipstream), xf.basis * Vector3(0, 0.3, spec.front_z))
	apply_force(-up * qf * spec.cla_rear * (1.0 - 0.35 * da), xf.basis * Vector3(0, 0.3, spec.rear_z))


## Del último golpe: hacia dónde ha empujado (en coordenadas del coche), cuánto abarcaba y a qué velocidad rozaba
var hit_push := Vector3.ZERO
var hit_wide := 0.0
var hit_rub := 0.0
var _rub_t := 0.0


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var m := state.get_contact_count()
	if m == 0: return
	var total := 0.0
	var at := Vector3.ZERO
	var push := Vector3.ZERO
	var pts := PackedVector3Array()
	for i in m:
		var j := state.get_contact_impulse(i)
		var imp := j.length()
		var p := to_local(state.get_contact_local_position(i))
		total += imp
		at += p * imp
		push += j
		if imp > 0.0: pts.append(p)
	if total <= 0.0: return
	at /= total
	var dv := total / mass
	hit_push = (push * global_basis).normalized() if push.length_squared() > 0.01 else -at.normalized()
	hit_wide = 0.0
	for p in pts: hit_wide = maxf(hit_wide, Vector2(p.x - at.x, p.z - at.z).length())
	var rel := state.get_velocity_at_local_position(state.get_contact_local_position(0) - state.transform.origin) - state.get_contact_collider_velocity_at_position(0)
	var out := state.get_contact_local_normal(0)
	hit_rub = (rel - out * rel.dot(out)).length()
	_rub_t -= state.step
	if hit_rub > 6.0 and dv > 0.01 and _rub_t <= 0.0:
		_rub_t = 0.05
		rubbed.emit(at, hit_rub)
	if dv > 0.35 and _hit_cooldown <= 0.0:
		_hit_cooldown = 0.12
		collided.emit(dv, at)
	if damage_enabled and dv > 1.6:
		_apply_damage(dv, at)


func _apply_damage(dv: float, at: Vector3) -> void:
	var a := clampf((dv - 1.6) * 0.045, 0.0, 0.6) * spec.armour
	if at.y < 0.24: a *= spec.sump_k      # ha rozado por debajo
	var front_engine: bool = float(spec.vis.engine_z) < 0.0
	if at.z < spec.front_z * 0.7:
		damage.aero = minf(1.0, float(damage.aero) + a * 1.4)
		if front_engine and not blown(): damage.engine = minf(0.95, float(damage.engine) + a * 0.5)
		damage.suspension = clampf(float(damage.suspension) + a * 0.6 * signf(at.x + 0.001), -1.0, 1.0)
	elif at.z > spec.rear_z * 0.8:
		if not front_engine and not blown(): damage.engine = minf(0.95, float(damage.engine) + a * 0.7)
		damage.gearbox = minf(1.0, float(damage.gearbox) + a * 0.8)
	else:
		damage.suspension = clampf(float(damage.suspension) + a * 0.7 * signf(at.x + 0.001), -1.0, 1.0)
	var best: WheelState = null
	var bd := 1e9
	for w in wheels:
		var dd := w.anchor.distance_squared_to(at)
		if dd < bd:
			bd = dd
			best = w
	if best and bd < 1.6: best.damage = minf(1.0, best.damage + a)
