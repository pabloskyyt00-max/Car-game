extends Node
## Ajustes persistentes: calidad gráfica, controles, ayudas y audio.

signal changed

const PATH := "user://ajustes.cfg"
## Las tres ediciones del juego: mismos coches, física, circuitos y progreso; cambia lo que se dibuja.
enum Q { LOW, MEDIUM, ULTRA }
const Q_NAMES := ["Baja", "Media", "Ultra"]
const Q_ABOUT := [
	"Para móviles y ordenadores flojos. Coches y árboles sencillos, sin sombras y 3 rivales de entrada.",
	"Equilibrada. Coches completos, sombras, vegetación y público, con el detalle justo para ir fluida.",
	"Los mejores gráficos. Reflejos del entorno en la pintura, sombras largas y suaves, sombreado de contacto y todo el detalle a la vista.",
]
const CFG_VER := 3

## Cada edición rellena los valores finos, que luego se pueden cambiar uno a uno.
const PRESETS := {
	"pc": [
		{"scale": 0.8, "msaa": 0, "taa": false, "shadow_size": 512, "shadow_dist": 30.0, "shadow_filter": 0, "ssao": false, "ssil": false, "ssr": false, "gi": false, "volfog": false, "mirror": false, "beams": false, "lamps": 0, "draw_dist": 420.0, "foliage": 0.0, "crowd": 0.0, "particles": 0.12, "lod": 8.0},
		{"scale": 0.85, "msaa": 0, "taa": true, "shadow_size": 2048, "shadow_dist": 170.0, "shadow_filter": 1, "ssao": true, "ssil": false, "ssr": false, "gi": false, "volfog": false, "mirror": false, "beams": false, "lamps": 10, "draw_dist": 1600.0, "foliage": 0.6, "crowd": 0.6, "particles": 0.7, "lod": 1.5},
		{"scale": 1.0, "msaa": 1, "taa": true, "shadow_size": 8192, "shadow_dist": 340.0, "shadow_filter": 4, "ssao": true, "ssil": true, "ssr": true, "gi": false, "volfog": true, "mirror": true, "beams": true, "lamps": 16, "draw_dist": 5000.0, "foliage": 1.0, "crowd": 1.0, "particles": 1.0, "lod": 0.5},
	],
	"mobile": [
		{"scale": 0.7, "msaa": 0, "taa": false, "shadow_size": 512, "shadow_dist": 30.0, "shadow_filter": 0, "ssao": false, "ssil": false, "ssr": false, "gi": false, "volfog": false, "mirror": false, "beams": false, "lamps": 0, "draw_dist": 380.0, "foliage": 0.0, "crowd": 0.0, "particles": 0.1, "lod": 8.0},
		{"scale": 0.7, "msaa": 0, "taa": false, "shadow_size": 1024, "shadow_dist": 70.0, "shadow_filter": 0, "ssao": false, "ssil": false, "ssr": false, "gi": false, "volfog": false, "mirror": false, "beams": false, "lamps": 4, "draw_dist": 900.0, "foliage": 0.3, "crowd": 0.3, "particles": 0.4, "lod": 3.0},
		{"scale": 1.0, "msaa": 1, "taa": false, "shadow_size": 4096, "shadow_dist": 180.0, "shadow_filter": 2, "ssao": false, "ssil": false, "ssr": false, "gi": false, "volfog": false, "mirror": true, "beams": false, "lamps": 6, "draw_dist": 2600.0, "foliage": 1.0, "crowd": 1.0, "particles": 1.0, "lod": 1.0},
	],
	# Navegador: WebGL 2 y un solo hilo. No existen reflejos en pantalla, luz indirecta, niebla volumétrica ni TAA.
	"web": [
		{"scale": 0.75, "msaa": 0, "taa": false, "shadow_size": 512, "shadow_dist": 30.0, "shadow_filter": 0, "ssao": false, "ssil": false, "ssr": false, "gi": false, "volfog": false, "mirror": false, "beams": false, "lamps": 0, "draw_dist": 380.0, "foliage": 0.0, "crowd": 0.0, "particles": 0.1, "lod": 8.0},
		{"scale": 1.0, "msaa": 1, "taa": false, "shadow_size": 2048, "shadow_dist": 80.0, "shadow_filter": 0, "ssao": false, "ssil": false, "ssr": false, "gi": false, "volfog": false, "mirror": false, "beams": false, "lamps": 6, "draw_dist": 1000.0, "foliage": 0.35, "crowd": 0.35, "particles": 0.4, "lod": 3.0},
		{"scale": 1.0, "msaa": 2, "taa": false, "shadow_size": 4096, "shadow_dist": 240.0, "shadow_filter": 3, "ssao": true, "ssil": false, "ssr": false, "gi": false, "volfog": false, "mirror": true, "beams": false, "lamps": 8, "draw_dist": 4000.0, "foliage": 1.0, "crowd": 1.0, "particles": 1.0, "lod": 0.6},
	],
}

var data := {
	"cfg_ver": 0, "quality": -1, "edition_seen": false, "gfx": {}, "fullscreen": true, "vsync": true, "fps_cap": 0,
	"dynamic_res": false, "target_fps": 60, "thermal": true,
	"vol_master": 0.9, "vol_engine": 0.9, "vol_fx": 0.9, "vol_ui": 0.7, "vol_music": 0.7, "vol_radio": 0.55, "vol_menu": 0.5, "radio_roam": 1, "radio_race": 0,
	"auto_gears": true, "abs": true, "tc": 1.0, "esc": true, "steer_assist": 1.0, "drift_aid": true,
	"racing_line": true, "damage": true, "dents": true, "wear": true, "bike_falls": true,
	"fov": 62.0, "camera": 0, "foot_view": 0, "foot_sens": 1.0, "foot_invert": false, "units": "kmh", "ghost": true, "codriver": true, "notes_hud": true,
	"steer_device": "auto", "steer_sens": 1.0, "deadzone": 0.08, "trig_dead": 0.04, "steer_curve": 1.55, "rumble": 1.0, "pad_look": true, "pad_icons": 0, "bind_keys": {}, "bind_pad": {}, "cloud_asked": false,
	"drag_pedal": 0, "touch_mode": "wheel", "touch_sens": 1.0, "tilt_sens": 1.0, "touch_opacity": 0.55, "touch_force": false,
	"rules": 0, "open_ok": false, "own_id": "", "blocked": {},
	"touch_layout": {}, "track": "valdoria", "difficulty": 1, "rivals": 7, "rival_kind": 0, "laps": 3, "race_rule": 0, "weather": 0, "hour": 17.2, "free_start": -1, "free_season": 0, "free_traffic": 2, "free_police": 2, "free_clock": 2, "net_name": "", "lang": "",
}


func _exit_tree() -> void:
	CarVisual.close()
	RiderVisual.close()


func _ready() -> void:
	if is_web(): data.rivals = 5
	load_settings()
	var l := Loc.known(first_lang())
	if OS.has_feature("web") and FileAccess.file_exists("/packs/idiomas_%s.pck" % l): ProjectSettings.load_resource_pack("/packs/idiomas_%s.pck" % l, false)
	Loc.set_lang(l)
	if is_web(): data.fullscreen = false      # el navegador solo la admite tras una pulsación
	var old := int(data.quality)
	if old >= 0 and int(data.cfg_ver) < CFG_VER:      # antes había cuatro o cinco calidades
		if int(data.cfg_ver) < 2: old += 1
		data.quality = [Q.LOW, Q.LOW, Q.MEDIUM, Q.ULTRA, Q.ULTRA][clampi(old, 0, 4)]
		data.cfg_ver = CFG_VER
		set_quality(data.quality)
	data.cfg_ver = CFG_VER
	if old < 0: set_quality(best_for_device())
	if String(data.net_name) == "": data.net_name = Loc.f("Piloto %d", randi_range(10, 99))
	lite = int(data.quality) == Q.LOW
	apply_window()
	apply_audio()


## El elegido o, si no, el del aparato. En desarrollo, español; «idioma=xx» manda sobre todo
func first_lang() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("idioma="): return a.trim_prefix("idioma=")
	return "es" if String(data.lang) == "" and OS.has_feature("editor") else String(data.lang)


func set_lang(c: String) -> void:
	Loc.set_lang(c)
	setv("lang", c)
	if OS.has_feature("web"): JavaScriptBridge.eval("try{localStorage.setItem('vertice_idioma','%s')}catch(e){}" % Loc.code)      # para la página que lo carga


func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func is_web() -> bool:
	return OS.has_feature("web") or "--como-web" in OS.get_cmdline_user_args()


func platform() -> String:
	return "web" if is_web() else ("mobile" if is_mobile() else "pc")



## Lo menos que baja la resolución cuando no da para más: la Baja parte nítida y solo se emborrona si hace falta
func least_scale() -> float: return maxf(float(gfx("scale")) * 0.55, 0.40 if lite else 0.0)


## Edición recomendada para este equipo
func best_for_device() -> int:
	var cores := OS.get_processor_count()
	if is_web():
		var gb := 0.0
		if OS.has_feature("web"):      # memoria que declara el navegador (Chrome la da en GB, hasta 8)
			var v: Variant = JavaScriptBridge.eval("navigator.deviceMemory || 0")
			if v != null: gb = float(v)
		if cores <= 4 or (gb > 0.0 and gb <= 4.0): return Q.LOW
		return Q.MEDIUM
	if is_mobile():
		var mem: int = OS.get_memory_info().get("physical", 0)
		if mem > 10_000_000_000 and cores >= 8: return Q.ULTRA
		return Q.MEDIUM if mem > 5_000_000_000 else Q.LOW
	match int(RenderingServer.get_video_adapter_type()):      # en números: la clase RenderingDevice no existe en el navegador
		2: return Q.ULTRA      # tarjeta dedicada
		1: return Q.LOW if cores <= 4 else Q.MEDIUM       # gráfica integrada
	return Q.MEDIUM


## Edición Baja: se aplica al cargar; en mitad de una carrera cambia al salir a la siguiente.
var lite := false


func set_quality(q: int) -> void:
	data.quality = q
	lite = q == Q.LOW
	if lite: data.rivals = mini(int(data.rivals), 3)
	data.gfx = PRESETS[platform()][q].duplicate()
	if is_web() and is_mobile() and q > Q.LOW:      # el navegador de un teléfono rinde menos que el de un ordenador
		data.gfx.scale = 0.75 if q == Q.MEDIUM else 0.9
		data.gfx.msaa = 1
	data.dynamic_res = is_mobile() or is_web() or q != Q.MEDIUM
	data.target_fps = 60
	save_settings()
	changed.emit()


func gfx(key: String) -> Variant:
	var g: Dictionary = data.gfx
	if g.has(key): return g[key]
	return PRESETS[platform()][clampi(int(data.quality), 0, 2)][key]


func set_gfx(key: String, v: Variant) -> void:
	data.gfx[key] = v
	save_settings()
	changed.emit()


func setv(key: String, v: Variant) -> void:
	data[key] = v
	save_settings()
	changed.emit()


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK: return
	for k in data:
		var v: Variant = cf.get_value("ajustes", k, data[k])
		var num := typeof(v) in [TYPE_INT, TYPE_FLOAT] and typeof(data[k]) in [TYPE_INT, TYPE_FLOAT]
		if typeof(v) == typeof(data[k]) or num: data[k] = v


func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in data: cf.set_value("ajustes", k, data[k])
	cf.save(PATH)


func apply_window() -> void:
	if DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if data.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(data.fps_cap)
	if is_mobile():
		Engine.max_fps = int(data.target_fps)
	elif not OS.has_feature("editor") and not "--ventana" in OS.get_cmdline_user_args():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if data.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


## El navegador no aplica filtros a los sonidos: dentro del coche el motor se atenúa en vez de filtrarse.
var engine_trim := 0.0
const MIX_HEADROOM := -6.0      # seis coches a la vez sumaban el doble del máximo y la mezcla se distorsionaba


func apply_audio() -> void:
	for pair in [["Master", "vol_master"], ["Motor", "vol_engine"], ["Efectos", "vol_fx"], ["Interfaz", "vol_ui"], ["Musica", "vol_music"], ["Radio", "vol_radio"], ["Menus", "vol_menu"]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i >= 0: AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, float(data[pair[1]]))) + float({"Motor": engine_trim, "Master": MIX_HEADROOM - (2.0 if is_web() else 0.0)}.get(pair[0], 0.0)))


## Con qué se dibuja: el moderno (Vulkan, Metal o Direct3D) o el compatible (OpenGL), que suele ir mejor en equipos viejos.
## Godot lo elige al arrancar, así que se guarda en un archivo que lee antes que nada y se nota al volver a abrir el juego.
const ENGINE := "user://motor.cfg"
func compat_saved() -> bool: return FileAccess.file_exists(ENGINE)
func compat_now() -> bool: return RenderingServer.get_current_rendering_method() == "gl_compatibility"


func set_compat(on: bool) -> void:
	if not on:
		if compat_saved(): DirAccess.remove_absolute(ENGINE)
		return
	var f := FileAccess.open(ENGINE, FileAccess.WRITE)
	if f: f.store_string("[rendering]\n\nrenderer/rendering_method=\"gl_compatibility\"\nrenderer/rendering_method.mobile=\"gl_compatibility\"\n")


## Aplica al viewport todo lo que no depende de la escena.
func apply_viewport(vp: Viewport) -> void:
	var fwd := RenderingServer.get_current_rendering_method() == "forward_plus"
	vp.scaling_3d_scale = float(gfx("scale"))
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if vp.scaling_3d_scale < 0.99 and fwd else Viewport.SCALING_3D_MODE_BILINEAR
	vp.texture_mipmap_bias = -0.5 if lite else 0.0      # al dibujar a menos resolución, las texturas se emborronaban de más
	vp.msaa_3d = int(gfx("msaa")) as Viewport.MSAA
	vp.use_taa = bool(gfx("taa")) and fwd
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if vp.use_taa or vp.msaa_3d > 0 or gl else Viewport.SCREEN_SPACE_AA_FXAA
	vp.mesh_lod_threshold = float(gfx("lod"))
	vp.positional_shadow_atlas_size = 4096 if bool(gfx("beams")) else 2048 if int(gfx("shadow_size")) >= 2048 else 1024
	RenderingServer.directional_shadow_atlas_set_size(int(gfx("shadow_size")), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(gfx("shadow_filter")) as RenderingServer.ShadowQuality)
