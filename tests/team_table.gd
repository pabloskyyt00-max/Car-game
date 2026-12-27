extends Node
## Tiempos mínimos creíbles de los tramos de la semana, para el servidor: los de los coches prestados, apurando y con margen
const CARS := ["norrland_rask", "hoshiro_tenzan", "moravik_130", "tarvos_ghiro", "solenne_midi", "solenne_midi_turbo2"]      # el mismo orden que CARS en nube/src.js
func _ready() -> void:
	var l := RallyKit.eligible()
	for id in l:
		var s := VehicleSpec.peek(id)
		if "lista" in OS.get_cmdline_user_args(): print("%-22s %-24s %d %s %d" % [id, s.display_name(), s.index, s.drivetrain, int(s.peak_power().x)])
	if "lista" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	var out := {}
	for r in StageData.rallies(): for q in r.stages: for d in ["", "_r"]:
		var sid: String = String(q.id) + d
		var sd := StageData.load_stage(sid)
		var row := []
		for id in CARS:
			var sf: String = StageData.info(sid).surface
			var t := Perf.stage(Perf.tuned(id, {"compound": RallyKit.tyre_on(sf), "rally": Practice.kit(sf)}), sd)
			row.append(snappedf(t[-1], 0.1))
		out[sid] = row
		print("  %s: %s," % [sid, str(row).replace(" ", "")])
	get_tree().quit()
