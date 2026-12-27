extends Node
## Vuelta de referencia calculada (la de las medallas) en cada circuito: -- <coche> [<coche>…]
func _ready() -> void:
	for q in Circuits.all():
		var td := TrackData.load_id(q.id)
		for id in OS.get_cmdline_user_args():
			var sp := VehicleSpec.load_id(id)
			print("REF %s %s %.2f %.2f" % [q.id, id, Perf.lap(sp, td, 0.0), Perf.lap(sp, td, 1.0)])
	get_tree().quit()
