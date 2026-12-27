extends Node
## Dos copias del juego en procesos distintos se pasan la partida por los botones de verdad.
##   rol=da|toma  sala=<archivo con el código>  prueba=bien|rechaza|falso|corta
var m: Control
var arg := {}
var fails := 0


func ok(c: bool, t: String) -> void:
	if not c: fails += 1
	print("%s  %s: %s" % ["bien" if c else "MAL ", arg.rol, t])


func until(f: Callable, secs: float) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		if f.call(): return true
		await get_tree().process_frame
	return f.call()


func press(t: String) -> bool:
	for b in m.layer.find_children("*", "Button", true, false):
		if b.text.begins_with(t) and b.is_visible_in_tree():
			b.pressed.emit()
			for i in 4: await get_tree().process_frame
			return true
	print("     no hay botón «%s»" % t)
	return false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var q := a.split("=", true, 1)
		arg[q[0]] = q[1] if q.size() > 1 else ""
	Settings.data.net_name = "Origen" if arg.rol == "da" else "Destino"
	SaveGame.new_game()
	var d := SaveGame.data
	if arg.rol == "da":
		d.money = 60000000
		d.slots = 6
		for id in ["brennard_fb24", "tarvos_passero", "moravik_kolos", "solenne_pico"]: Career.buy(id, 3)
		d.xp = 90000
		var ghost := []
		for i in 9000: ghost.append(snappedf(randf_range(-900, 900), 0.01))
		for k in 12: d.records["pista%d|solenne_pico|seco" % k] = {"time": 90.0 + k, "sectors": [30.0, 30.0, 30.0], "date": "2026-12-26", "ghost": ghost}
	else:
		d.money = 100000
		Career.buy("hoshiro_mame", 1)
	SaveGame.save_game()
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(1600, 900)
	for i in 6: await get_tree().process_frame
	m.go(m.saves.page_transfer)
	for i in 3: await get_tree().process_frame
	await call("_" + arg.rol)
	print("fin %s fallos %d" % [arg.rol, fails])
	get_tree().quit(1 if fails else 0)


## En JSON todos los números son decimales: se comparan las dos partidas ya leídas
func _norm(c: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(c)), "", true)


func _da() -> void:
	var before := JSON.stringify(SaveGame.data)
	ok(await press("Enviar la partida"), "botón enviar")
	var t: Transfer = m.saves.tr
	ok(await until(func() -> bool: return t.state == Transfer.WAITING and t.note == "", 12.0), "código %s" % t.code)
	ok(t.code.length() == Transfer.LEN, "seis caracteres")
	var f := FileAccess.open(arg.sala + ".tmp", FileAccess.WRITE)
	f.store_string(t.code)
	f.close()
	DirAccess.rename_absolute(arg.sala + ".tmp", arg.sala)
	if arg.prueba == "falso":
		await get_tree().create_timer(9.0).timeout
		ok(t.state == Transfer.WAITING, "con un código equivocado aquí no pasa nada")
		return
	ok(await until(func() -> bool: return t.state == Transfer.ASKED and t.other != "", 30.0), "«%s» pide permiso" % t.other)
	await get_tree().create_timer(1.0).timeout
	ok(t._at == 0, "sin permiso no ha salido nada")
	if arg.prueba == "rechaza":
		ok(await press("No enviar"), "rechazo")
		await get_tree().create_timer(2.0).timeout
		return
	ok(await press("Sí, enviar"), "doy permiso")
	if arg.prueba == "corta":
		ok(await until(func() -> bool: return t.state == Transfer.FAILED, 60.0), "me entero del corte: %s" % t.note)
		return
	ok(await until(func() -> bool: return t.state == Transfer.DONE, 40.0), "confirmado: %s · %d kB" % [t.note, t._out.size() / 1000])
	ok(JSON.stringify(SaveGame.data) == before, "mi partida sigue igual")
	f = FileAccess.open(arg.sala + ".origen", FileAccess.WRITE)
	var c := SaveGame.data.duplicate(true)
	c.erase("updated")
	f.store_string(_norm(c))
	f.close()


func _toma() -> void:
	var mine := JSON.stringify(SaveGame.data)
	var money := Career.money()
	ok(await press("Traer aquí"), "botón traer")
	await until(func() -> bool: return FileAccess.file_exists(arg.sala), 25.0)
	m.saves._code = "AB"
	await press("Conectar")
	ok(m.saves.tr.state == Transfer.OFF, "un código incompleto no se intenta")
	m.saves._code = "ZZZZZZ" if arg.prueba == "falso" else FileAccess.get_file_as_string(arg.sala).to_lower().insert(3, " ")
	ok(await press("Conectar"), "botón conectar")
	var t: Transfer = m.saves.tr
	if arg.prueba in ["falso", "rechaza"]:
		ok(await until(func() -> bool: return t.state == Transfer.FAILED, 40.0), t.note)
		ok(JSON.stringify(SaveGame.data) == mine, "mi partida no se ha tocado")
		return
	ok(await until(func() -> bool: return t.state == Transfer.READY, 60.0), "recibida")
	ok(JSON.stringify(SaveGame.data) == mine, "nada cambia hasta que acepto")
	for i in 4: await get_tree().process_frame
	if arg.prueba == "corta":
		OS.kill(OS.get_process_id())
	ok(await press("Usar la que llega"), "acepto")
	ok(Career.garage().size() == 4 and Career.level() > 10, "tengo %s" % SaveGame.summary(SaveGame.data).replace("\n", " · "))
	await get_tree().create_timer(1.5).timeout
	ok(await until(func() -> bool: return FileAccess.file_exists(arg.sala + ".origen"), 10.0), "el origen lo sabe")
	SaveGame.load_game()
	var c := SaveGame.data.duplicate(true)
	c.erase("updated")
	ok(_norm(c) == FileAccess.get_file_as_string(arg.sala + ".origen"), "leída del disco es idéntica a la de origen")
	ok(await press("Ir al menú"), "al menú")
	ok(m.stack.size() == 1, "en el inicio")
	m.go(m.saves.page_previous)
	for i in 3: await get_tree().process_frame
	ok(await press("Cambiar a la anterior"), "recupero la de antes")
	ok(Career.money() == money and Career.garage().size() == 1 and String(Career.garage()[0].id) == "hoshiro_mame", "vuelve la partida de este dispositivo")
	ok(int(SaveGame.previous().garage.size()) == 4, "y la recibida queda como anterior")
