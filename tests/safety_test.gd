extends Node
## Normas, nombres que no pasan, bloquear y denunciar.  frases=<json hecho con el filtro del servidor>  nube=http://127.0.0.1:N
var fails := 0
var m: Control


func ok(c: bool, t: String) -> void:
	if not c: fails += 1
	print("%s  %s" % ["bien" if c else "MAL ", t])


func _press(t: String) -> bool:
	for b in m.layer.find_children("*", "Button", true, false): if b.text == t and b.is_visible_in_tree():
		b.pressed.emit()
		return true
	return false


func _has(t: String) -> bool: return m.layer.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return t in l.text and l.is_visible_in_tree())


func _ready() -> void:
	var arg := {}
	for a in OS.get_cmdline_user_args(): arg[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	var said: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arg.frases))
	var odd := said.keys().filter(func(k: String) -> bool: return Safety.rude(k) != said[k])
	ok(odd.is_empty() and said.size() > 30, "mismo criterio que el servidor en %d nombres %s" % [said.size(), odd])
	ok(Net.clean_name("P.u.t.a") == "Piloto" and Net.clean_name("  Ana ") == "Ana", "un nombre feo se queda en «Piloto»")
	var p := Safety.pid()
	ok(Safety.is_pid(p) and p == Safety.pid() and p != Settings.data.own_id, "número propio, siempre el mismo")
	ok(not Safety.is_pid("../../etc/passwd") and not Safety.is_pid("") and not Safety.is_pid("ABCDEF0123456789"), "los raros no valen")
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(1600, 900)
	for i in 5: await get_tree().process_frame
	# Normas
	var ran := [0]
	m.safety.gate(func() -> void: ran[0] += 1)
	await get_tree().process_frame
	ok(ran[0] == 0 and m.stack[-1] == m.safety.page_rules, "la primera vez, las normas")
	_press("Ahora no")
	await get_tree().process_frame
	ok(ran[0] == 0 and not Safety.agreed() and m.stack[-1] != m.safety.page_rules, "sin aceptar no sigue")
	m.safety.gate(func() -> void: ran[0] += 1)
	await get_tree().process_frame
	_press("Acepto las normas")
	ok(ran[0] == 1 and Safety.agreed(), "al aceptar, sigue")
	m.safety.gate(func() -> void: ran[0] += 1)
	ok(ran[0] == 2, "y ya no vuelve a preguntar")
	# Tabla mundial y mercado, con datos de mentira
	var row := {"puesto": 1, "n": 5, "quien": "aaaabbbbcccc", "apodo": "Molesto", "coche": "hoshiro_kanna", "clase": "D", "ms": 120000, "fecha": 1, "fantasma": false, "tuyo": false}
	var t: WorldPages = m.times
	t.track = "valdoria"
	t._got[t._key()] = {"t": Time.get_ticks_msec() / 1000.0 + 500.0, "code": 200, "why": "", "body": {"lista": [row, row.merged({"puesto": 2, "quien": "ddddeeeeffff", "apodo": "Majo"}, true)], "total": 2, "yo": null}}
	m.go(t.page_table)
	await get_tree().process_frame
	ok(_has("Molesto") and _press("···"), "tabla: opciones junto a cada nombre")
	await get_tree().process_frame
	ok(_press("Denunciar"), "denunciar")
	await get_tree().process_frame
	ok(not _has("Echar") and _press(Safety.WHY.nombre), "motivos")
	await get_tree().create_timer(1.5).timeout
	ok(m.stack[-1].get_method() == "page_report", "de un tiempo que no existe, el servidor dice que no")
	m.back()
	await get_tree().process_frame
	ok(_press("Bloquear"), "bloquear")
	await get_tree().process_frame
	ok(not _has("Molesto") and _has(Safety.HIDDEN) and _has("Majo"), "deja de verse, y solo ese")
	m.go(m.safety.page_privacy)
	await get_tree().process_frame
	ok(_has("Molesto") and _press("Desbloquear"), "está en la lista de bloqueados")
	await get_tree().process_frame
	ok(not _has("Molesto") and not Safety.blocked("c:aaaabbbbcccc"), "y se puede deshacer")
	# Denuncias de verdad contra el servicio local
	var who := "0123456789abcdef"
	var got := []
	for i in 3:
		Settings.data.own_id = "%016x" % (i + 100)
		got.append(await Safety.report({"tipo": "sala", "ref": who, "apodo": "Molesto"}, "acoso"))
	ok(got == ["", "", ""], "tres denuncias llegan %s" % [got])
	ok(await Safety.report({"tipo": "sala", "ref": Safety.pid(), "apodo": "Yo"}, "acoso") != "", "a uno mismo no")
	Cloud.url = "http://127.0.0.1:1"
	ok(await Safety.report({"tipo": "sala", "ref": who}, "acoso") != "", "sin conexión lo dice")
	Settings.data.blocked = {}
	for i in 230: Safety.block("p:%016x" % i, "N%d" % i)
	ok(Settings.data.blocked.size() == 200 and Safety.blocked("p:%016x" % 229) and not Safety.blocked("p:%016x" % 3), "la lista no crece sin fin")
	print("fin fallos %d" % fails)
	get_tree().quit(1 if fails else 0)
