class_name Safety
extends RefCounted
## Jugar con desconocidos sin llevarse disgustos: las normas que se aceptan antes, los nombres feos que no pasan, y bloquear y denunciar.
## Quien bloqueas deja de verse en este dispositivo: no entra en tus salas, y en las de otros sale sin nombre, matrícula ni vinilos.
const RULES := 1                  ## si cambian las normas, se vuelven a aceptar
const RULES_URL := "https://pabloskyyt00-max.github.io/Car-game/normas.html"
const HIDDEN := "Bloqueado"
const WHY := {"nombre": "El nombre ofende", "vinilo": "La matrícula o los vinilos ofenden", "acoso": "Molesta a propósito", "trampas": "Hace trampas", "otro": "Otra cosa"}
const BAD := ["puta", "puto", "putas", "polla", "cono", "zorra", "verga", "nazi", "kkk", "shit", "cunt", "rape", "dick", "cock", "pene", "sexo", "fuck", "whore", "bitch", "pussy"]
const BAD_IN := ["mierda", "follar", "follad", "maricon", "subnormal", "retrasad", "gilipoll", "cabron", "pendej", "chinga", "culiao", "hitler", "nigg", "negrata", "fagg", "violad", "fuck", "bitch", "porn", "pedof", "vagina", "suicid"]
const FLAT := {"á": "a", "à": "a", "ä": "a", "â": "a", "ã": "a", "å": "a", "é": "e", "è": "e", "ë": "e", "ê": "e", "í": "i", "ì": "i", "ï": "i", "î": "i", "ó": "o", "ò": "o", "ö": "o", "ô": "o", "õ": "o",
	"ú": "u", "ù": "u", "ü": "u", "û": "u", "ñ": "n", "ç": "c", "0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t"}


static func agreed() -> bool: return int(Settings.data.rules) >= RULES


static func agree() -> void: Settings.setv("rules", RULES)


## Número al azar de esta instalación: no dice nada de quien juega. El que ven los demás sale de él y no permite volver atrás.
static func _own() -> String:
	if String(Settings.data.own_id).length() != 16:
		Settings.data.own_id = Crypto.new().generate_random_bytes(8).hex_encode()
		Settings.save_settings()
	return Settings.data.own_id


static func pid() -> String: return ("publico:" + _own()).sha256_text().left(16)


static func is_pid(t: String) -> bool: return t.length() == 16 and t.is_valid_hex_number() and t == t.to_lower()


# --- Nombres --------------------------------------------------------------------------------------------------------------
## El mismo filtro que tiene el servidor: palabras feas enteras, otras aunque vayan dentro, números que hacen de letra y letras sueltas
static func rude(t: String) -> bool:
	var words: Array[String] = []
	for w in t.to_lower().replace(".", " ").replace("'", " ").replace("-", " ").split(" ", false):
		var o := ""
		for ch in w:
			var q: String = FLAT.get(ch, ch)
			if (q >= "a" and q <= "z") or (q >= "0" and q <= "9"): o += q
		words.append(o)
	var loose := ""
	for w in words: loose += w if w.length() < 3 else " "
	for w: String in words + Array(loose.split(" ", false)):
		if w in BAD or w.trim_suffix("s") in BAD: return true
		for b: String in BAD_IN: if b in w: return true
	return false


## Aspecto de otra persona sin lo escrito que no deba verse
static func clean_look(l: Dictionary) -> Dictionary:
	if rude(l.plate): l.plate = ""
	if l.art != "":
		var a := Vinyl.decode(l.art)
		var b := a.filter(func(q: Dictionary) -> bool: return not (int(q.s) == Vinyl.TEXT and rude(String(q.get("t", "")))))
		if b.size() != a.size(): l.art = Vinyl.encode(b) if b.size() else ""
	return l


# --- Bloquear -------------------------------------------------------------------------------------------------------------
## Quién es: «c:» y la señal pública de su cuenta, o «p:» y el número que enseña en las salas
static func blocked(who: String) -> bool: return Settings.data.blocked.has(who)


static func block(who: String, name: String) -> void:
	if who.length() < 6: return
	var b: Dictionary = Settings.data.blocked
	b[who] = name.left(22)
	while b.size() > 200: b.erase(b.keys()[0])
	Settings.save_settings()


static func unblock(who: String) -> void:
	Settings.data.blocked.erase(who)
	Settings.save_settings()


# --- Denunciar ------------------------------------------------------------------------------------------------------------
## d: {tipo, n | ref, apodo}. Devuelve "" o por qué no ha llegado.
static func report(d: Dictionary, why: String) -> String:
	var q := d.duplicate()
	q.merge({"motivo": why, "de": _own()}, true)
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_POST, "/denuncia", q)
	return "" if r.code == 200 else Cloud._why(r)
