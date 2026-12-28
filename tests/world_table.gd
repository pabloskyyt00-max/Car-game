extends Node
## Lo que el servidor necesita saber de cada trazado para la tabla mundial: largo, si es cerrado, dónde se sale y el tiempo más bajo
## que puede hacer un coche de cada clase (el mejor del catálogo, de serie y con todas las mejoras, apurado al máximo). parte=0..3
func _ready() -> void:
	var part := 0
	var what := "pistas"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("parte="): part = int(a.trim_prefix("parte="))
		if a.begins_with("que="): what = a.trim_prefix("que=")
	if what == "precios":
		var o := []
		for id in VehicleSpec.list_ids(): o.append("  %s: %d," % [id, VehicleSpec.load_id(id).price])
		print("export const PRICES = {\n%s\n};" % "\n".join(o))
		get_tree().quit()
		return
	var home := TrackData.load_id(Circuits.HOME)
	var ids := VehicleSpec.list_ids()
	var tracks := []
	if what == "pistas": for q in Circuits.all(): tracks.append(TrackData.load_id(q.id))
	else: for r in StageData.rallies(): for q in r.stages: for d in ["", "_r"]: tracks.append(StageData.load_stage(String(q.id) + d))
	var low := {}
	for i in (0 if "solo=trazados" in OS.get_cmdline_user_args() else ids.size()):
		if i % 4 != part: continue
		var ups := {}
		for u in VehicleSpec.load_id(ids[i]).upgrades(): ups[u[0]] = u[2].size()
		for full in 2:
			if what == "pistas":
				for comp in ([""] if full == 0 else ["Semislick", "Slick"]):
					var t := {} if full == 0 else {"up": ups, "compound": comp}
					var sp := Perf.tuned(ids[i], t)
					var k := VehicleSpec.class_of(Perf.index(sp, home))
					for td: TrackData in tracks:
						var key := "%s %s" % [td.id, k]
						low[key] = minf(low.get(key, INF), Perf.lap(sp, td))
			elif ids[i] in RallyKit.eligible():
				for td: StageData in tracks:
					var t := {"compound": RallyKit.tyre_on(td.surface), "rally": Practice.kit(td.surface)}
					if full == 1: t.up = ups
					var sp := Perf.tuned(ids[i], t)
					var k := RallyKit.group_of(RallyKit.index(ids[i], t))
					var key := "%s %s" % [td.id, k]
					low[key] = minf(low.get(key, INF), Perf.stage(sp, td)[-1])
	for k in low: print("BAJO %s %.2f" % [k, low[k]])
	if part == 0:
		for td in tracks:
			var st := td is StageData
			var p: Vector3 = td.frame(td.start_s, 0.0, 0.0).origin
			print("TRAZADO %s %d %d %d %d" % [td.id, roundi(td.finish - td.start_s) if st else roundi(td.length), 0 if st else 1, roundi(p.x), roundi(p.z)])
	get_tree().quit()
