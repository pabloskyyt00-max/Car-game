class_name Atmosphere
extends Node3D
## Hora del día, meteorología, iluminación, lluvia y agua acumulada en la pista.

enum W { CLEAR, CLOUDY, LIGHT_RAIN, STORM, FOG, VARIABLE }
const W_NAMES := ["Despejado", "Nublado", "Lluvia ligera", "Tormenta", "Niebla", "Variable"]
## cobertura, oscuridad, lluvia, niebla
const W_PARAM := [[0.16, 0.0, 0.0, 0.00006], [0.72, 0.15, 0.0, 0.00012], [0.90, 0.45, 0.45, 0.0005], [1.0, 0.95, 1.0, 0.0011], [0.80, 0.10, 0.0, 0.0085]]

var hour := 17.0
var hour_speed := 0.0        ## horas de juego por segundo real
var weather := 0
var cover := 0.2
var dark := 0.0
var rain := 0.0
var snow := false        ## lo que cae es nieve: no moja el camino
var season := -1         ## estación del mundo abierto; -1 en circuitos y tramos
var road_snow := 0.0     ## nieve sobre la calzada: cuaja mientras cae y luego pasa la quitanieves
var _leaves: GPUParticles3D
static var _dec := 17.0  ## declinación del sol
static var _last: Atmosphere        ## el último cielo montado: solo él devuelve el paisaje a su sitio al irse
var shelter := 0.0            ## bajo techo (túneles): ni llueve ni llega la luz del cielo
var fog := 0.0001
var wetness := 0.0
var night := 0.0
var lamps := 0.0            # cuánto están encendidas las luces: empiezan un poco antes de ponerse el sol, como las de verdad
var urban := 0.45            # cuánto resplandor de ciudad tiene el cielo de noche: 1 en el mundo abierto
var bounce := 0.0            ## luz que devuelven fachadas y suelo: en la ciudad las sombras no son solo azul de cielo
var moonlight := 1.0         ## claridad de la noche: el campo abierto necesita más que un circuito
var cabin := 1.0          ## claridad que entra en el habitáculo
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var we: WorldEnvironment
var sky_mat: ShaderMaterial
var _rain_p: GPUParticles3D
var _splash: GPUParticles3D
var _var_t := 0.0
var _var_target := 0
var _rng := RandomNumberGenerator.new()
var _t0 := -1.0
var _done := 0.0
var _flash := 0.0
var _next_flash := 6.0
var _rain_snd: AudioStreamPlayer
var _sky_t := 0.0
var _sky_wait := 0.0
var lite := Lite.on()


func _ready() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = Lite.shader("sky")
	if not lite: sky_mat.set_shader_parameter("noise", load("res://assets/tex/noise.png"))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32 if lite else Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = 8.0
	env.glow_enabled = not lite
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.35
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = not lite
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = not lite
	if lite: sun.light_cull_mask = 1
	sun.light_angular_distance = 0.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.74, 1.0)
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)
	_make_rain()
	_rain_snd = AudioStreamPlayer.new()
	_rain_snd.stream = CarAudio.looped("res://assets/audio/rain.wav")
	_rain_snd.bus = "Efectos"
	_rain_snd.volume_db = -80
	add_child(_rain_snd)
	_rain_snd.play()
	apply_quality()
	Settings.changed.connect(apply_quality)


func setup(w: int, h: float, speed := 0.0) -> void:
	_rng.randomize()
	weather = w
	hour = h
	hour_speed = speed
	_var_target = 1
	var p: Array = W_PARAM[w if w < 5 else 1]
	cover = p[0]; dark = p[1]; rain = p[2]; fog = p[3]
	_last = self
	Season.paint(season)
	_dec = Season.SUN[season] if season >= 0 else 17.0
	snow = snow or season == Season.WINTER
	if snow: _to_snow()
	if season == Season.AUTUMN: _make_leaves()
	road_snow = clampf(0.42 + rain * 0.48, 0.0, 0.9) if season == Season.WINTER and rain > 0.0 else 0.0
	wetness = 0.0 if rain <= 0.0 or snow else clampf(0.35 + rain * 0.6, 0.0, 1.0)
	_apply(0.0)


func _exit_tree() -> void:
	if _last == self and season >= 0: Season.paint(-1)


func apply_quality() -> void:
	var fwd := RenderingServer.get_current_rendering_method() == "forward_plus"
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	env.ssao_enabled = bool(Settings.gfx("ssao")) and (fwd or gl)
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	env.ssil_enabled = bool(Settings.gfx("ssil")) and fwd
	env.ssr_enabled = bool(Settings.gfx("ssr")) and fwd
	env.ssr_max_steps = 72
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 1.5
	env.sdfgi_enabled = bool(Settings.gfx("gi")) and fwd
	env.sdfgi_cascades = 5
	env.sdfgi_min_cell_size = 0.4
	env.sdfgi_bounce_feedback = 0.4
	env.volumetric_fog_enabled = bool(Settings.gfx("volfog")) and fwd
	env.volumetric_fog_length = 220.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	sun.directional_shadow_max_distance = float(Settings.gfx("shadow_dist"))
	var few := int(Settings.gfx("shadow_size")) <= 1024
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if few else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.45
	_rain_p.amount_ratio = 1.0
	_rain_p.amount = maxi(200, int(5200 * float(Settings.gfx("particles"))))
	_splash.amount = maxi(50, int(1100 * float(Settings.gfx("particles"))))


func _make_rain() -> void:
	_rain_p = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 1, 24)
	pm.direction = Vector3(0.10, -1, 0.05)
	pm.spread = 2.0
	pm.initial_velocity_min = 15.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3.ZERO
	pm.particle_flag_align_y = true
	_rain_p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.010, 0.62)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72, 0.78, 0.85, 0.24)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	q.material = m
	_rain_p.draw_pass_1 = q
	_rain_p.lifetime = 0.95
	_rain_p.visibility_aabb = AABB(Vector3(-30, -24, -30), Vector3(60, 30, 60))
	_rain_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain_p)
	_splash = GPUParticles3D.new()
	var sm := ParticleProcessMaterial.new()
	sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sm.emission_box_extents = Vector3(16, 0.02, 16)
	sm.direction = Vector3.UP
	sm.spread = 35.0
	sm.initial_velocity_min = 0.6
	sm.initial_velocity_max = 1.4
	sm.gravity = Vector3(0, -9, 0)
	_splash.process_material = sm
	var sq := QuadMesh.new()
	sq.size = Vector2(0.03, 0.03)
	var m2: StandardMaterial3D = m.duplicate()
	m2.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m2.albedo_color = Color(0.8, 0.86, 0.92, 0.35)
	sq.material = m2
	_splash.draw_pass_1 = sq
	_splash.lifetime = 0.22
	_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_splash)


## Copos en lugar de gotas: caen despacio y revolotean
func _to_snow() -> void:
	var pm: ParticleProcessMaterial = _rain_p.process_material
	pm.initial_velocity_min = 1.6
	pm.initial_velocity_max = 2.8
	pm.spread = 14.0
	pm.particle_flag_align_y = false
	pm.turbulence_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	pm.turbulence_noise_strength = 0.6
	pm.emission_box_extents = Vector3(24, 6, 24)
	var q: QuadMesh = _rain_p.draw_pass_1
	q.size = Vector2(0.055, 0.055)
	var m: StandardMaterial3D = q.material
	m.albedo_color = Color(0.92, 0.94, 0.98, 0.85)
	m.albedo_texture = load("res://assets/tex/smoke.png")
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_rain_p.lifetime = 5.0
	_rain_p.preprocess = 4.0


## Hojas sueltas que lleva el viento en otoño
func _make_leaves() -> void:
	if _leaves: return
	_leaves = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26, 5, 26)
	pm.direction = Vector3(0.8, -0.5, 0.45)
	pm.spread = 35.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.6
	pm.gravity = Vector3(0, -0.35, 0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -160.0
	pm.angular_velocity_max = 160.0
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(0.62, 0.36, 0.06), Color(0.55, 0.17, 0.035), Color(0.30, 0.14, 0.05)])
	gr.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	pm.color_initial_ramp = gt
	_leaves.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.085, 0.055)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if lite else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	q.material = m
	_leaves.draw_pass_1 = q
	_leaves.lifetime = 6.0
	_leaves.preprocess = 5.0
	_leaves.amount = maxi(24, int(170 * float(Settings.gfx("particles"))))
	_leaves.visibility_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 34, 80))
	_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_leaves)


## En una partida en red el tiempo corre con el reloj de la sala y el azar sale de la misma semilla: todos ven el mismo cielo.
func share(seed_: int, t0: float) -> void:
	_rng.seed = seed_
	_t0 = t0
	_done = 0.0
	_var_t = 0.0


func _process(dt: float) -> void:
	if _t0 >= 0.0:
		dt = maxf(0.0, Net.now() - _t0 - _done)
		_done += dt
		while dt > 1.0:      # al entrar tarde se recorre lo que ya ha pasado
			_step(1.0)
			dt -= 1.0
	_step(dt)
	_flash = maxf(0.0, _flash - dt * 5.0)
	if dark > 0.75 and rain > 0.7 and not snow:
		_next_flash -= dt
		if _next_flash <= 0.0:
			_next_flash = randf_range(7.0, 22.0)
			_flash = 1.0
	_apply(dt)


func _step(dt: float) -> void:
	hour = fposmod(hour + hour_speed * dt, 24.0)
	var tgt := weather
	if weather == W.VARIABLE:
		_var_t -= dt
		if _var_t <= 0.0:
			_var_t = _rng.randf_range(70.0, 160.0)
			_var_target = ([0, 1, 1, 2, 2, 3] if season < 0 else Season.SKY[season])[_rng.randi() % 6]
		tgt = _var_target
	var p: Array = W_PARAM[mini(tgt, 4)]
	var k := 1.0 - exp(-dt / 14.0)
	cover = lerpf(cover, p[0], k)
	dark = lerpf(dark, p[1], k)
	fog = lerpf(fog, p[3] + (0.0026 * smoothstep(5.5, 7.5, hour) * (1.0 - smoothstep(9.0, 11.0, hour)) if season == Season.AUTUMN else 0.0), k)
	rain = move_toward(rain, p[2], dt / 25.0)
	# La pista se moja con la lluvia y se seca con sol y calor.
	var dry := lerpf(1.0 / 420.0, 1.0 / 1100.0, cover)
	if season == Season.WINTER: road_snow = move_toward(road_snow, 0.42 + rain * 0.48, dt * rain / 110.0) if rain > 0.02 else maxf(0.0, road_snow - dt / 420.0)
	wetness = 0.0 if snow else clampf(wetness + (rain * dt / 45.0 if rain > 0.02 else -dry * dt), 0.0, 1.0)


func _paint_sky(zen: Color, hor: Color, suncol: Color, d: Vector3, md: Vector3, day: float, clear: float, golden: float) -> void:
	for kv in [["zenith", zen], ["horizon", hor], ["ground", hor * 0.30], ["sun_color", suncol], ["sun_dir", d], ["moon_dir", md], ["cover", cover], ["dark", dark], ["stars", (1.0 - day) * clear], ["energy", 1.0], ["golden", golden * clear], ["t", _sky_t]]:
		sky_mat.set_shader_parameter(kv[0], kv[1])


static func sun_direction(h: float) -> Vector3:
	# Latitud 40° N; la declinación, de finales de primavera o la de la estación
	var ha := (h - 13.2) / 24.0 * TAU
	var lat := deg_to_rad(40.0)
	var dec := deg_to_rad(_dec)
	var el := asin(sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(ha))
	var az := atan2(-sin(ha), tan(dec) * cos(lat) - sin(lat) * cos(ha))
	return Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))


func _apply(dt: float) -> void:
	var d := sun_direction(hour)
	var el := d.y
	var day := smoothstep(-0.10, 0.20, el)
	night = 1.0 - smoothstep(-0.12, 0.09, el)
	night = maxf(night, smoothstep(0.6, 1.0, dark) * 0.35)
	lamps = maxf(1.0 - smoothstep(-0.03, 0.10, el), smoothstep(0.6, 1.0, dark) * 0.35)
	var golden := smoothstep(0.42, 0.02, el) * smoothstep(-0.16, 0.0, el)
	var clear := 1.0 - smoothstep(0.35, 0.95, cover)
	cabin = lerpf(0.02, lerpf(1.7, 3.0, clear), day)
	var suncol := Color(1.0, 0.955, 0.88).lerp(Color(1.0, 0.56, 0.24), golden)
	sun.basis = Basis.looking_at(-d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT)
	sun.light_color = suncol
	sun.light_energy = 3.3 * smoothstep(-0.02, 0.22, el) * lerpf(0.07, 1.0, clear)
	sun.visible = sun.light_energy > 0.01
	sun.light_angular_distance = lerpf(3.5, 0.5, clear)
	var md := Vector3(-d.x, maxf(0.35, -d.y), -d.z).normalized()
	moon.basis = Basis.looking_at(-md, Vector3.UP)
	moon.light_energy = 0.055 * moonlight * (1.0 - day) * lerpf(0.15, 1.0, clear)
	moon.visible = moon.light_energy > 0.002
	var zen := Color(0.075, 0.19, 0.47).lerp(Color(0.10, 0.17, 0.36), golden)
	var hor := Color(0.50, 0.65, 0.82).lerp(Color(0.95, 0.52, 0.27), golden * 0.85)
	var grey := Color(0.52, 0.56, 0.61).lerp(Color(0.20, 0.225, 0.26), dark)
	zen = zen.lerp(grey * 0.80, (1.0 - clear) * 0.9)
	hor = hor.lerp(grey, (1.0 - clear) * 0.9)
	# De noche las luces de la ciudad tiñen el horizonte, y más si hay nubes que las devuelvan
	var nz := Color(0.0032, 0.0050, 0.0115).lerp(Color(0.046, 0.056, 0.098).lerp(Color(0.125, 0.112, 0.118), 1.0 - clear), urban)
	var nh := Color(0.011, 0.014, 0.024).lerp(Color(0.250, 0.200, 0.185), urban)
	zen = nz.lerp(zen, day)
	hor = nh.lerp(hor, maxf(day, golden * 0.55))
	if _flash > 0.0:
		var fl := _flash * (0.6 + 0.4 * sin(_flash * 40.0))
		zen = zen.lerp(Color(0.8, 0.85, 1.0), fl * 0.6)
		hor = hor.lerp(Color(0.8, 0.85, 1.0), fl * 0.6)
	_sky_t += dt
	_sky_wait -= dt
	if not lite or _sky_wait <= 0.0:
		_sky_wait = 2.0      # en el modo ligero el cielo solo se recalcula de vez en cuando
		_paint_sky(zen, hor, suncol, d, md, day, clear, golden)
		var a := hor.srgb_to_linear()
		var b := zen.srgb_to_linear()
		RenderingServer.global_shader_parameter_set("sky_h", Vector3(a.r, a.g, a.b))      # los reflejos baratos de la Baja
		RenderingServer.global_shader_parameter_set("sky_z", Vector3(b.r, b.g, b.b))
	env.ambient_light_sky_contribution = 1.0 - bounce * day
	env.ambient_light_color = Color(0.86, 0.80, 0.71).lerp(Color(0.60, 0.62, 0.66), 1.0 - clear) * lerpf(0.45, 1.0, smoothstep(0.0, 0.5, el)) * lerpf(1.0, 0.45, dark)
	env.ambient_light_energy = lerpf(1.35 * moonlight, 1.0, day) * lerpf(1.0, 0.42, shelter)
	env.fog_light_color = hor.lerp(zen * 1.5 + hor * 0.28, 0.5 * golden * clear).lerp(suncol, 0.10 * golden)
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.12 * clear
	env.fog_density = fog
	env.fog_aerial_perspective = 0.55
	env.volumetric_fog_density = clampf(fog * 1.6, 0.0004, 0.02)
	env.volumetric_fog_albedo = Color(0.9, 0.92, 0.95)
	env.volumetric_fog_anisotropy = 0.5
	# adaptación de la vista
	env.tonemap_exposure = lerpf(2.1, lerpf(1.55, 1.75, 1.0 - clear), day) * (lerpf(1.0, 0.80, clear * day) if season == Season.WINTER else 1.0)      # con todo blanco y sol, la vista se cierra
	env.tonemap_exposure *= lerpf(1.0, 2.0, smoothstep(0.24, 0.02, el) * smoothstep(-0.15, 0.0, el))      # con el sol bajo la vista se abre: si no, la sombra sale negra
	RenderingServer.global_shader_parameter_set("wetness", wetness)
	RenderingServer.global_shader_parameter_set("rain", 0.0 if snow else rain)
	RenderingServer.global_shader_parameter_set("night", lamps)
	if season == Season.WINTER: RenderingServer.global_shader_parameter_set("snow_road", road_snow)
	if _leaves: _leaves.emitting = shelter < 0.4
	RenderingServer.global_shader_parameter_set("wind", Vector2(0.55, 0.3) * lerpf(0.8, 2.2, dark))
	_rain_p.emitting = rain > 0.03 and shelter < 0.4
	_rain_p.amount_ratio = clampf(rain, 0.05, 1.0)
	_splash.emitting = rain > 0.1 and not snow and shelter < 0.1
	_splash.amount_ratio = clampf(rain, 0.05, 1.0)
	_rain_snd.volume_db = linear_to_db(maxf(0.0001, (0.0 if snow else rain) * 0.55 * (1.0 - 0.85 * shelter)))


## Mantiene la caja de lluvia alrededor de la cámara, adelantada según la velocidad.
func follow(cam: Vector3, vel: Vector3, inside: bool, ground_y: float) -> void:
	_rain_p.global_position = cam + Vector3(0, 11, 0) + vel * 0.45
	_splash.global_position = Vector3(cam.x, ground_y + 0.03, cam.z) + vel * 0.2
	_rain_snd.pitch_scale = 0.8 if inside else 1.0
	if _leaves: _leaves.global_position = cam + Vector3(0, 5, 0) + vel * 1.1


func ambient_temp() -> float:
	return lerpf(12.0, 26.0, smoothstep(-0.1, 0.8, sun_direction(hour).y)) - 5.0 * cover + (float(Season.WARM[season]) if season >= 0 else 0.0)
