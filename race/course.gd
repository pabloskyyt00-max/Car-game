class_name Course
extends Track
## Hace de circuito para la sesión cuando se corre por las calles del mundo abierto: solo tiene los datos y la línea de ayuda.


func lay(d: TrackData) -> void:
	data = d
	_make_line()
	line_mesh.position.y = 0.05
	line_mesh.visible = Settings.data.racing_line


func set_start_lights(_count: int) -> void:
	pass
