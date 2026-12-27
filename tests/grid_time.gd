extends Node
## Tiempo que cuesta elegir una parrilla de 11 rivales en cada circuito y lo igualada que queda
func _ready() -> void:
	for q in Circuits.all():
		if OS.get_cmdline_user_args().size() and not q.id in OS.get_cmdline_user_args(): continue
		var td := TrackData.load_id(q.id)
		var sp := VehicleSpec.load_id("hoshiro_sori")
		var t0 := Time.get_ticks_msec()
		var l := Perf.lap(sp, td)
		var t1 := Time.get_ticks_msec()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var g := GridBuilder.pick(sp, 11, GridBuilder.Kind.BALANCED, 0.0, td, rng)
		var worst := 0.0
		for r in g: worst = maxf(worst, absf(Perf.lap(Perf.tuned(r.id, r.tune), td) - l))
		print("%-11s una vuelta %d ms · parrilla %d ms · diferencia real máx %.2f s" % [q.id, t1 - t0, Time.get_ticks_msec() - t1, worst])
	get_tree().quit()
