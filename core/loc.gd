class_name Loc
extends RefCounted
## Idiomas. El texto original del juego es el español: cada frase hace de clave y las traducciones están en data/i18n.
## Los controles se traducen solos si su texto es una frase entera; lo que se monta por piezas pasa por «f» (con huecos) o «t».
## [código, nombre en su idioma, separador de miles, letra de apoyo que necesita]
const LIST := [["es", "Español", ".", ""], ["en", "English", ",", ""], ["pt", "Português", ".", ""], ["fr", "Français", "\u202F", ""], ["de", "Deutsch", ".", ""], ["it", "Italiano", ".", ""],
	["ca", "Català", ".", ""], ["gl", "Galego", ".", ""], ["eu", "Euskara", ".", ""], ["nl", "Nederlands", ".", ""], ["pl", "Polski", "\u202F", ""], ["ro", "Română", ".", ""],
	["cs", "Čeština", "\u202F", ""], ["sk", "Slovenčina", "\u202F", ""], ["hu", "Magyar", "\u202F", ""], ["hr", "Hrvatski", ".", ""], ["sl", "Slovenščina", ".", ""], ["sv", "Svenska", "\u202F", ""],
	["da", "Dansk", ".", ""], ["no", "Norsk", "\u202F", ""], ["fi", "Suomi", "\u202F", ""], ["et", "Eesti", "\u202F", ""], ["lv", "Latviešu", "\u202F", ""], ["lt", "Lietuvių", "\u202F", ""],
	["el", "Ελληνικά", ".", ""], ["tr", "Türkçe", ".", ""], ["ru", "Русский", "\u202F", ""], ["uk", "Українська", "\u202F", ""], ["bg", "Български", "\u202F", ""], ["id", "Bahasa Indonesia", ".", ""],
	["ms", "Bahasa Melayu", ",", ""], ["vi", "Tiếng Việt", ".", ""], ["ja", "日本語", ",", "ja"], ["ko", "한국어", ",", "ko"], ["zh", "简体中文", ",", "zh"], ["zh_hant", "繁體中文", ",", "zh_hant"],
	["ar", "العربية", ",", "ar"], ["hi", "हिन्दी", ",", "hi"], ["th", "ไทย", ",", "th"]]
const BY_HAND := ["es", "en"]      ## los demás los hace una máquina, con los textos cortos repasados
const DIR := "res://data/i18n/"
static var on := false            ## hay que traducir (cualquier idioma que no sea el español)
static var code := "es"
static var dot := "."             ## separador de miles
static var _tr: Translation
static var _swap: RegEx


static func t(s: String) -> String:
	return String(TranslationServer.translate(s)) if on and s != "" else s


## «Te faltan %s» con sus huecos: se traduce la frase y también cada hueco que sea a su vez una frase del juego
static func f(s: String, a: Variant) -> String:
	if not on: return s % a
	var was: Variant = a
	if a is Array:
		var b := []
		for x in a: b.append(_hole(String(x)) if typeof(x) == TYPE_STRING or typeof(x) == TYPE_STRING_NAME else x)
		a = b
	elif typeof(a) == TYPE_STRING or typeof(a) == TYPE_STRING_NAME: a = _hole(String(a))
	var o := t(s)
	o = _reorder(o, a) if "$" in o else o % a
	if _src.size() > 1500: _src.clear()
	_src[o] = s % was
	return o


## Un texto montado por piezas («Coupé deportivo  ·  el tuyo», «Primera frase. Segunda frase.»): se traduce cada pieza que sea una frase del
## juego. Si entero ya lo es, se deja como está, que el propio control lo traduce y así cambia solo con el idioma.
static var _shown := {}
static func show(s: String) -> String:
	if not on or s.length() < 2 or _src.has(s) or t(s) != s: return s
	if _shown.has(s): return _shown[s]
	var o := _bits(s, 0)
	if _shown.size() > 2500: _shown.clear()
	_shown[s] = o
	_shown[o] = o
	if o != s: _src[o] = s
	return o


const SEPS := ["\n", "  ·  ", " · ", ". ", ": ", ", ", ""]
static func _bits(s: String, k: int) -> String:
	if s.strip_edges() == "" or s.is_valid_float(): return s
	if k == 0 and s != s.strip_edges() and t(s) == s: return s.left(s.length() - s.strip_edges(true, false).length()) + _bits(s.strip_edges(), 0) + s.right(s.length() - s.strip_edges(false, true).length())      # los espacios de los lados, aparte
	for q: Array in [["", ""], ["  ·  ", ""], [" · ", ""], ["", " · "], [" ", ""], ["", "\n"], ["", "."], ["", ": "]]:      # en la lista puede estar con su separador puesto
		var a := String(q[0]) + s + String(q[1])
		var b := t(a)
		if b != a: return b.trim_prefix(q[0]).trim_suffix(q[1])
	if s.begins_with("·  "): return "·  " + _bits(s.substr(3), 0)
	for e: String in [".", ":", ",", "…"]:
		if s.ends_with(e) and t(s.trim_suffix(e)) != s.trim_suffix(e): return t(s.trim_suffix(e)) + e
	while k < SEPS.size() - 1 and not SEPS[k] in s: k += 1
	if SEPS[k] == "": return s
	var o: PackedStringArray = []
	for x in s.split(SEPS[k]): o.append(_bits(x, k + 1))
	return SEPS[k].join(o)


## La frase española de la que sale un texto ya montado, para saber cuánto ocupaba ("" si no se sabe)
static var _src := {}
static func source(o: String) -> String:
	if _src.has(o): return _src[o]
	return o if String(TranslationServer.translate(o)) != o else ""


static func _hole(s: String) -> String:
	var o := t(s)
	return o if o != s or not " " in s else show(s)


## Hay idiomas que dicen las cosas en otro orden: «%2$s … %1$s» coge primero el segundo hueco
static func _reorder(s: String, a: Variant) -> String:
	if _swap == null: _swap = RegEx.create_from_string("%([1-9])\\$")
	var b := []
	for m in _swap.search_all(s): b.append((a as Array)[int(m.get_string(1)) - 1])
	return _swap.sub(s, "%", true) % b


## Traducido y en mayúsculas, en minúsculas (salvo en alemán, donde los nombres las conservan) o con la primera en mayúscula
static func up(s: String) -> String: return t(s).to_upper()
static func low(s: String) -> String: return t(s) if code == "de" else t(s).to_lower()
static func cap(s: String) -> String:
	s = t(s)
	return s.left(1).to_upper() + s.substr(1)


## Las frases de una lista, traducidas y unidas
static func list(a: Array, sep := ", ") -> String: return sep.join(a.map(func(x: Variant) -> String: return t(str(x))))


## Tamaño con el que una frase cabe en un hueco: en otros idiomas salen más largas
static func fit(f_: Font, s: String, size: int, wide: float) -> int:
	if not on or wide <= 0.0: return size
	var w := f_.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return size if w <= wide else maxi(10, int(size * wide / w))


## Contar: en las lenguas eslavas y bálticas hay una forma para «dos coches» y otra para «cinco coches»
static func n_of(n: int, one: String, many: String) -> String:
	if not on: return "%d %s" % [n, one if n == 1 else many]
	var w := t(one if n == 1 else many)
	match _plural(n):
		1: w = t(one)
		2:
			var few := t(many + "#2")
			if few != many + "#2": w = few
		5: w = t(many)
	return "%d%s%s" % [n, "" if code in ["ja", "ko", "zh", "zh_hant"] else " ", w]


static func _plural(n: int) -> int:
	var u := n % 10
	var d := n % 100
	match code:
		"ru", "uk": return 1 if u == 1 and d != 11 else (2 if u >= 2 and u <= 4 and (d < 12 or d > 14) else 5)
		"hr": return 1 if u == 1 and d != 11 else (2 if u >= 2 and u <= 4 and (d < 12 or d > 14) else 5)
		"pl": return 1 if n == 1 else (2 if u >= 2 and u <= 4 and (d < 12 or d > 14) else 5)
		"cs", "sk": return 1 if n == 1 else (2 if n >= 2 and n <= 4 else 5)
		"sl": return 1 if d == 1 else (2 if d >= 2 and d <= 4 else 5)
		"lt": return 1 if u == 1 and d != 11 else (2 if u >= 2 and (d < 11 or d > 19) else 5)
		"lv": return 1 if u == 1 and d != 11 else 5
		"ro": return 1 if n == 1 else (2 if n == 0 or (d > 0 and d < 20) else 5)
		"ar": return 1 if n == 1 else (2 if d >= 3 and d <= 10 else 5)
		"fr", "pt": return 1 if n < 2 else 5
	return 0


# --- Elegir ------------------------------------------------------------------------------------------
static func row(c: String) -> Array:
	for l in LIST: if l[0] == c: return l
	return []


## El idioma del aparato, si el juego lo tiene; si no, inglés
static func of_device() -> String:
	var l := OS.get_locale()
	var c := l.get_slice("_", 0).to_lower()
	if c == "zh": return "zh_hant" if "Hant" in l or l.ends_with("_TW") or l.ends_with("_HK") or l.ends_with("_MO") else "zh"
	c = {"nb": "no", "nn": "no", "in": "id", "bs": "hr", "sr": "hr", "mo": "ro"}.get(c, c)
	return c if row(c).size() else "en"


## Un código que el juego tiene: «» es el del aparato
static func known(c: String) -> String: return c if row(c).size() else of_device()


## Pone un idioma: «» es el del aparato
static func set_lang(c: String) -> void:
	c = known(c)
	if c == code and (c == "es" or _tr): return
	if _tr: TranslationServer.remove_translation(_tr)
	_tr = null
	code = c
	on = false
	if c != "es":
		_tr = _read(c)
		if _tr == null and c != "en":      # en el navegador puede no haber llegado todavía
			code = "en"
			_tr = _read(code)
		if _tr == null: code = "es"
		else:
			on = true
			TranslationServer.add_translation(_tr)
	dot = row(code)[2]
	TranslationServer.set_locale("zh_TW" if code == "zh_hant" else ("nb" if code == "no" else code))
	Kit.back_font(row(code)[3])
	_forget()


static func _lines(f_: String) -> PackedStringArray:
	var b := FileAccess.get_file_as_bytes(DIR + f_ + ".bin")
	return b.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8().split("\n") if b.size() else PackedStringArray()


static func _read(c: String) -> Translation:
	var k := _lines("claves")
	var v := _lines(c)
	if k.is_empty() or k.size() != v.size(): return null
	var o := Translation.new()
	o.locale = "zh_TW" if c == "zh_hant" else ("nb" if c == "no" else c)
	for i in k.size(): if v[i] != "": o.add_message(k[i].c_unescape(), v[i].c_unescape())
	return o


## Lo que se guarda ya montado con sus textos se rehace en el idioma nuevo
static func _forget() -> void:
	_shown.clear()
	_src.clear()
	CarParts._defs.clear()
	Scrap._lots_slot = -1
	Business._key = [-1, -1, -1]
	Weekly._made.clear()
	Auction._ed = -1
