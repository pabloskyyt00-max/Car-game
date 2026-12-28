extends Node
## Las fichas compartidas se consultan desde el hilo que elige rivales y desde la calle a la vez: no puede romperse nada.
func _ready() -> void:
	var ids := Array(VehicleSpec.list_ids())
	var back := ids.duplicate()
	back.reverse()
	var t0 := Time.get_ticks_msec()
	var n := 0
	while Time.get_ticks_msec() - t0 < 25000:
		VehicleSpec._seen.clear()
		Engines._b.clear()
		var job := WorkerThreadPool.add_task(func() -> void: for id in ids: _use(id))
		var job2 := WorkerThreadPool.add_task(func() -> void: for id in back: _use(id))
		for id in back: _use(id)
		WorkerThreadPool.wait_for_task_completion(job)
		WorkerThreadPool.wait_for_task_completion(job2)
		if VehicleSpec._seen.size() != ids.size():
			print("RESULTADO FALLO: faltan fichas")
			get_tree().quit(1)
			return
		n += 1
	print("RESULTADO TODO CORRECTO: %d rondas" % n)
	get_tree().quit()


func _use(id: String) -> void:
	var s := VehicleSpec.peek(id)
	if s.id != id: push_error("ficha cambiada")
	RallyKit.table()
