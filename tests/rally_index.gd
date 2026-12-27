extends Node
## Calcula el índice de rally de cada coche que sirve, de serie y con tres niveles de preparación, y lo guarda en data/rally/cars.json


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var k := int(a[0])
	var n := int(a[1])
	var out := {}
	var ids := RallyKit.eligible()
	var t0 := Time.get_ticks_msec()
	for i in range(k, ids.size(), n):
		var l := []
		for u in RallyKit.UP_LEVELS: l.append(RallyKit.index(ids[i], {"up": u, "rally": RallyKit.standard("tierra")}))
		out[ids[i]] = l
	print("ms por índice %.0f" % (float(Time.get_ticks_msec() - t0) / out.size() / 4.0))
	var f := FileAccess.open("%s/%d.json" % [a[2], k], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	get_tree().quit()
