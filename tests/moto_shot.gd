extends Node3D
## Fotos de las motos con su piloto: solo=<ids> postura=parada|recta|curva|suelo|aparcada vista=lado|delante|detras|tresq|ojos|cerca ligera salida=<ruta sin .png>
var a := {}


func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var k := s.split("=")
		a[k[0]] = k[1] if k.size() > 1 else "1"
	RenderingServer.render_loop_enabled = false
	Settings.lite = a.has("ligera")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(35), 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	add_child(sun)
	var g := StaticBody3D.new()
	var gm := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(200, 200)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.32, 0.33, 0.34)
	pl.material = m
	gm.mesh = pl
	g.add_child(gm)
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	g.add_child(cs)
	add_child(g)
	var cam := Camera3D.new()
	cam.fov = 28
	add_child(cam)
	cam.make_current()
	var ids: Array = a.get("solo", ",".join(VehicleSpec.list_bikes())).split(",")
	for pose: String in String(a.get("postura", "curva")).split(","):
		var tilt := {"curva": float(a.get("grados", "0")), "aparcada": 0.0}.get(pose, 0.0) as float
		for id in ids:
			var c := Car.still(id, Look.of(VehicleSpec.load_id(id).stock_paint)) if pose == "aparcada" else Car.create(id, Look.of(VehicleSpec.load_id(id).stock_paint), not a.has("rival"))
			add_child(c)
			c.place(Transform3D(Basis(), Vector3.ZERO))
			if pose == "suelo":
				c.input.throttle = 0.0
				c.place(Transform3D(Basis(), Vector3(0, 0.02, 0)), 14.0)
				for i in 30: await get_tree().physics_frame
				(c as Moto).fall("trazada")
				for i in int(a.get("pasos", "240")): await get_tree().physics_frame
			else:
				c.freeze = true
				c.set_physics_process(false)
				var sp := c.spec
				var l := deg_to_rad(tilt if tilt != 0.0 else rad_to_deg(sp.lean_max) - 2.0) if pose == "curva" else (-0.035 if pose == "parada" else 0.0)
				c.global_transform = Transform3D(Basis(Vector3.BACK, -l), Vector3(-sin(l) * 0.09, 0.0 if l == 0.0 else 0.09 * (1.0 - cos(l)), 0))
				c.reset_physics_interpolation()
				c.linear_velocity = Vector3.ZERO
				c.speed = {"parada": 0.0, "aparcada": 0.0, "recta": 60.0}.get(pose, 25.0)
				c.throttle_eff = 1.0 if pose == "recta" else 0.0
				for w in c.wheels:
					w.compression = w.preload_comp + (0.03 if pose == "curva" else 0.0)
					w.steer = 0.05 if w.front and pose == "curva" else 0.0
				if pose == "aparcada": (c as Car).pose_still()
			for i in 150 if pose != "suelo" else 3: await get_tree().process_frame
			for v: String in String(a.get("vista", "tresq")).split(","):
				var at := c.global_position + Vector3(0, 0.72, 0)
				if pose == "suelo": at = (c.visual as BikeVisual).rider._p.lerp(c.global_position, 0.5)
				var d: Vector3 = {"lado": Vector3(1, 0.05, 0), "izq": Vector3(-1, 0.05, 0), "delante": Vector3(0.0, 0.08, -1), "detras": Vector3(0, 0.12, 1), "tresq": Vector3(0.75, 0.25, -0.8), "tresi": Vector3(-0.75, 0.25, -0.8), "atras": Vector3(0.6, 0.3, 0.9), "cerca": Vector3(0.7, 0.5, 0.35)}.get(v, Vector3(1, 0, 0))
				cam.fov = 28
				if v == "ojos":
					c.visual.set_inside(true)
					for i in 3: await get_tree().process_frame
					cam.fov = 69; print(id, " baja la vista ", (c.visual as BikeVisual).gaze())
					cam.near = 0.05
					cam.global_transform = c.global_transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad((c.visual as BikeVisual).gaze())), (c.visual as BikeVisual).eye())
				else: cam.look_at_from_position(at + d.normalized() * (9.0 if pose == "suelo" else (3.0 if v == "cerca" else 5.0)), at)
				RenderingServer.render_loop_enabled = true
				for i in 3: await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s_%s_%s_%s.png" % [a.salida, id, pose, v])
				RenderingServer.render_loop_enabled = false
				if v == "ojos": c.visual.set_inside(false)
			c.queue_free()
			await get_tree().process_frame
	print("fotos hechas")
	get_tree().quit()
