class_name Season
extends RefCounted
## Las estaciones del mundo abierto. Cada semana toca una (la misma para todo el mundo); en solitario se puede elegir otra.
## Cambian el paisaje, la duración del día, el tiempo que hace, la temperatura y, con nieve, lo que agarra el suelo.
enum { SPRING, SUMMER, AUTUMN, WINTER }
const NAMES := ["Primavera", "Verano", "Otoño", "Invierno"]
const ABOUT := ["Prados en flor y algún chaparrón", "Días largos, campo seco y asfalto caliente", "Hojas en la cuneta, nieblas y lluvia", "Nieve en el campo, días cortos y suelo traicionero"]
const COLOR := [Color(0.98, 0.55, 0.72), Color(1.0, 0.80, 0.25), Color(1.0, 0.52, 0.16), Color(0.55, 0.82, 1.0)]
const SUN := [11.0, 22.0, -7.0, -20.0]           ## declinación del sol
const WARM := [-3.0, 4.0, -8.0, -19.0]           ## grados respecto al clima de los circuitos
## Tiempo que va saliendo con «Variable»
const SKY := [[0, 1, 1, 2, 0, 2], [0, 0, 0, 1, 0, 3], [1, 1, 2, 2, 4, 0], [0, 1, 2, 2, 1, 3]]
const SNOW_NAMES := ["Despejado", "Nublado", "Nieva", "Ventisca", "Niebla", "Variable"]
const WEEK := 604800
const DAY0 := 345600                              ## las semanas empiezan el lunes a las 0:00 UTC


static func week(at := -1.0) -> int:
	return floori(((Time.get_unix_time_from_system() if at < 0.0 else at) - DAY0) / WEEK)


## Segundos que le quedan a la semana
static func left(at := -1.0) -> int:
	var t := Time.get_unix_time_from_system() if at < 0.0 else at
	return int((week(t) + 1) * WEEK + DAY0 - t)


static func of_week(w: int) -> int: return posmod(w + 2, 4)


## La que toca al salir a conducir en solitario
static func chosen() -> int:
	var k := int(Settings.data.free_season)
	return k - 1 if k > 0 else of_week(week())


static func weather_names(s: int) -> Array: return SNOW_NAMES if s == WINTER else Atmosphere.W_NAMES


static func left_text() -> String:
	var t := left()
	if t >= 172800: return Loc.f("quedan %d días", (t / 86400))
	if t >= 86400: return Loc.f("queda 1 día y %d h", (t / 3600 - 24))
	return Loc.f("quedan %d h %d min", [t / 3600, t / 60 % 60]) if t >= 3600 else Loc.f("quedan %d min", maxi(1, t / 60))


## Lo que leen los sombreadores: x primavera, y verano, z otoño, w invierno. Fuera del mundo abierto, todo a cero.
static func paint(s: int) -> void:
	RenderingServer.global_shader_parameter_set("season", Vector4(float(s == SPRING), float(s == SUMMER), float(s == AUTUMN), float(s == WINTER)))
	if s != WINTER: RenderingServer.global_shader_parameter_set("snow_road", 0.0)
