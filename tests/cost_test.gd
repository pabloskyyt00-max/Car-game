extends Node
## Cuánto trabajo de procesador cuesta cada fotograma. Sin pantalla y a 60 fotogramas fijos, lo que se mide es lógica, física y preparación del dibujo.
## -- sitio=carrera|mundo|pie calidad=0 pista=sierra rivales=3 seg=8 en=0 partes=1
func _ready() -> void:
	var o := {"sitio": "carrera", "calidad": "0", "pista": "sierra", "rivales": "3", "seg": "8", "en": "0", "partes": "0", "hora": "15"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.data = SaveGame._defaults()
	Settings.data.dynamic_res = false
	Settings.set_quality(int(o.calidad))
	var g: Game
	if o.sitio == "carrera":
		g = Game.new()
		add_child(g)
		var cfg := Game.default_config()
		cfg.merge({"track": o.pista, "rivals": int(o.rivales), "laps": 9, "hour": float(o.hora), "seed": 5, "weather": 0, "trial": true, "uid": 0}, true)
		await g.build(cfg)
		g.session._give_ai(g.player, 0.9, 0.5, 1.0, 3)
	else:
		g = Roam.new()
		add_child(g)
		var cfg := Roam.default_roam()
		cfg.merge({"vehicle": "tarvos_seren_gt", "trial": true, "uid": 0, "start": int(o.en), "seed": 5, "traffic": 1.0, "weather": 0, "hour": float(o.hora), "hour_speed": 0.0}, true)
		await g.build(cfg)
		(g as Roam).pilot = true
	await _run(2.0 if o.sitio == "mundo" else 7.0)
	var r := await _run(float(o.seg))
	print("COSTE %s calidad=%s · %.2f ms por fotograma · el 5 %% peor %.2f · el peor %.1f" % [o.sitio, o.calidad, r[0], r[1], r[2]])
	if o.partes == "1":      # qué se ahorra apagando cada cosa
		var by := {}
		for n in get_tree().root.find_children("*", "Node", true, false):
			var sc: Script = n.get_script()
			if sc and n != self and (n.is_processing() or n.is_physics_processing()): by.get_or_add(sc.resource_path, []).append(n)
		var out := []
		for k in by:
			var was := []
			for n in by[k]: was.append([n.is_processing(), n.is_physics_processing(), n.visible if n is Control else true] if is_instance_valid(n) else [])
			var on: PackedFloat64Array = []
			var off: PackedFloat64Array = []
			for turn in 16:      # a ratos encendido y a ratos apagado, para que lo que cambia en la escena no engañe
				var live := turn % 2 == 0
				for m in by[k].size():
					if not is_instance_valid(by[k][m]): continue      # el tráfico y la gente van y vienen
					by[k][m].set_process(live and was[m][0])
					by[k][m].set_physics_process(live and was[m][1])
					if by[k][m] is Control: by[k][m].visible = live and was[m][2]
				await _run(0.05)
				for i in 24:
					var t := Time.get_ticks_usec()
					await get_tree().process_frame
					(on if live else off).append((Time.get_ticks_usec() - t) / 1000.0)
			for m in by[k].size():
				if not is_instance_valid(by[k][m]): continue
				by[k][m].set_process(was[m][0])
				by[k][m].set_physics_process(was[m][1])
				if by[k][m] is Control: by[k][m].visible = was[m][2]
			on.sort()
			off.sort()
			out.append([on[on.size() / 2] - off[off.size() / 2], k.get_file(), by[k].size()])
		out.sort()
		out.reverse()
		for q in out.slice(0, 14): print("  sin %-22s ahorra %.2f ms (%d)" % [q[1], q[0], q[2]])
	get_tree().quit()


func _run(sec: float) -> Array:
	var l: PackedFloat64Array = []
	await get_tree().process_frame
	for i in int(sec * 60.0):
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		l.append((Time.get_ticks_usec() - t) / 1000.0)
	l.sort()
	var s := 0.0
	for v in l: s += v
	return [s / l.size(), l[int(l.size() * 0.95)], l[-1], (l[l.size() / 2] + l[l.size() * 2 / 5] + l[l.size() * 3 / 5]) / 3.0]
