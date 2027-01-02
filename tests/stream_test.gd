extends Node3D
## Recorre el mapa a toda velocidad cruzando losetas: el mapa lejano no puede dibujarse donde la calle ya está montada, ni faltar donde no lo está.
## Uso: -- ed=0 (edición gráfica)
var fails := 0


func ok(c: bool, t: String) -> void:
	if not c: fails += 1
	print("%s  %s" % ["bien" if c else "MAL ", t])


func _ready() -> void:
	var o := {"ed": "0"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Settings.set_quality(int(o.ed))
	var w := OpenWorld.new()
	add_child(w)
	w.set_process(false)
	await w.load_world("aldamar", Vector3(0, 10, 1040))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for kmh: float in [90.0, 180.0, 330.0]:
		var n := 0
		var over := 0
		var hole := 0
		var late := 0
		var cross := 0
		for run in 4:
			var p := Vector3(rng.randf_range(-900, 900), 0, rng.randf_range(-900, 900))
			var v: Vector3 = Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf() * TAU) * (kmh / 3.6)
			w.update(p)
			while not w._queue.is_empty(): w._step(99)
			for c: Variant in w.chunks.values(): w._collide(c)
			var was := w.key_of(p)
			for i in 30 * 14:
				p += v / 30.0
				if absf(p.x) > w._half - 400.0 or absf(p.z) > w._half - 400.0: break
				w.update(p + v * 0.8)
				w._process(1.0 / 30.0)
				var k := w.key_of(p)
				if k != was: cross += 1
				was = k
				var q: Vector4 = w.mats.farground.get_shader_parameter("cerca")
				var inside := p.x >= q.x and p.z >= q.y and p.x <= q.z and p.z <= q.w
				var there: bool = w.chunks.has(k) and w.chunks[k].ready
				n += 1
				if there and not inside: over += 1
				if inside and not there: hole += 1
				if not there: late += 1
			if run % 2 == 1: await get_tree().process_frame
		print("     %d km/h: %d fotogramas, %d cambios de loseta" % [kmh, n, cross])
		ok(cross >= 4, "se cruzan losetas de verdad")
		ok(over == 0, "el mapa lejano tapa la calle en %d fotogramas" % over)
		ok(hole == 0, "sin suelo dibujado en %d fotogramas" % hole)
		ok(late == 0, "la loseta del coche sin montar en %d fotogramas" % late)
	print("fallos: %d" % fails)
	get_tree().quit(1 if fails else 0)
