class_name Tarp
extends Node3D
## Un coche viejo bajo una lona: la tela se calcula encima de la carrocería, cae por los lados y arrastra por el suelo.
const NX := 22
const NZ := 40
var car: CarLite
var cloth: MeshInstance3D
var _up := -1.0


func setup(lot: Dictionary, sd: int) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = sd * 91 + 7
	var sp := VehicleSpec.load_id(lot.id)
	car = CarLite.new()
	add_child(car)
	var wh := []
	for x: float in [-1.0, 1.0]: for z: float in [sp.front_z, sp.rear_z]: wh.append(Vector3(x * sp.track_half, sp.wheel_radius * 0.86, z))
	car.position.y = -0.05
	car.setup(sp, Look.of(int(lot.paint)), wh)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/junk_lite.gdshader")
	for q in [["noise", load("res://assets/tex/noise.png")], ["color", CarVisual.PAINTS[int(lot.paint) % CarVisual.PAINTS.size()][1]], ["squash", 0.0], ["rust", 0.32], ["dust", 0.8], ["sd", g.randf()], ["high", sp.dimensions.y]]: m.set_shader_parameter(q[0], q[1])
	car.body_mesh.material_override = m
	for w in car.wheels: w.material_override = m
	car.single = false
	car.set_range(0.0, 0.0)
	cloth = MeshInstance3D.new()
	cloth.mesh = _drape(sp, g)
	var c := ShaderMaterial.new()
	c.shader = load("res://shaders/tarp.gdshader")
	c.set_shader_parameter("noise", load("res://assets/tex/noise.png"))
	c.set_shader_parameter("color", [Color(0.34, 0.33, 0.28), Color(0.16, 0.25, 0.20), Color(0.30, 0.34, 0.38), Color(0.42, 0.34, 0.24)][sd % 4])
	cloth.material_override = c
	add_child(cloth)
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var x := BoxShape3D.new()
	x.size = Vector3(sp.dimensions.x + 0.1, sp.dimensions.y, float(sp.vis.z_rear) - float(sp.vis.z_front))
	cs.shape = x
	cs.position = Vector3(0, sp.dimensions.y * 0.5, (float(sp.vis.z_rear) + float(sp.vis.z_front)) * 0.5)
	b.add_child(cs)
	add_child(b)


## Alturas de la carrocería vistas desde arriba, suavizadas, y la caída de la tela alrededor
func _drape(sp: VehicleSpec, g: RandomNumberGenerator) -> Mesh:
	var hw := sp.dimensions.x * 0.5 + 0.06
	var z0 := float(sp.vis.z_front) - 0.06
	var z1 := float(sp.vis.z_rear) + 0.06
	var px := func(i: int) -> float: return lerpf(-hw, hw, clampf((i - 3.0) / (NX - 6.0), 0.0, 1.0))
	var pz := func(j: int) -> float: return lerpf(z0, z1, clampf((j - 3.0) / (NZ - 6.0), 0.0, 1.0))
	var h := PackedFloat32Array()
	h.resize((NX + 1) * (NZ + 1))
	h.fill(0.0)
	var cx := 2.0 * hw / (NX - 6)
	var cz := (z1 - z0) / (NZ - 6)
	for s in car.body_mesh.mesh.get_surface_count():
		for v: Vector3 in car.body_mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			var fi := (v.x + hw) / cx + 3.0
			var fj := (v.z - z0) / cz + 3.0
			for i in [int(fi), int(fi) + 1]:
				for j in [int(fj), int(fj) + 1]:
					if i >= 3 and i <= NX - 3 and j >= 3 and j <= NZ - 3: h[j * (NX + 1) + i] = maxf(h[j * (NX + 1) + i], v.y)
	# la tela salta de alto en alto: nunca se hunde en los huecos
	for n in 26:
		var o := h.duplicate()
		for j in range(3, NZ - 2):
			for i in range(3, NX - 2):
				var k := j * (NX + 1) + i
				var sum := 0.0
				var cnt := 0.0
				for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
					var a: int = i + int(d[0])
					var b: int = j + int(d[1])
					if a < 3 or a > NX - 3 or b < 3 or b > NZ - 3: continue
					sum += o[b * (NX + 1) + a]
					cnt += 1.0
				h[k] = maxf(o[k], sum / cnt * (0.998 if n < 20 else 1.0))
	var pts := PackedVector3Array()
	for j in NZ + 1:
		for i in NX + 1:
			var x: float = px.call(i)
			var z: float = pz.call(j)
			var out := maxi(maxi(3 - i, i - NX + 3), maxi(maxi(3 - j, j - NZ + 3), 0))      # 0 encima; 1 a 3, cayendo
			var ci := clampi(i, 3, NX - 3)
			var cj := clampi(j, 3, NZ - 3)
			var top: float = h[cj * (NX + 1) + ci]
			var n := Vector3(signf(i - NX * 0.5) if i < 3 or i > NX - 3 else 0.0, 0, signf(j - NZ * 0.5) if j < 3 or j > NZ - 3 else 0.0)
			var fold := 0.5 + 0.5 * sin((x * 7.3 + z * 6.1) * 1.4 + sin(z * 2.3 + x * 3.1) * 1.8)
			var y := top + 0.035
			if out > 0:
				y = lerpf(top + 0.02, 0.015, [0.0, 0.42, 0.97, 1.0][out])
				var push: float = [0.0, 0.05, 0.10, 0.42][out]
				if n.length() > 0.1: n = n.normalized()
				x += n.x * push * (0.55 + 0.9 * fold)
				z += n.z * push * (0.55 + 0.9 * fold)
			else: y += 0.012 * sin(x * 5.0 + z * 3.0) + g.randf() * 0.006
			pts.append(Vector3(x, y, z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j in NZ + 1:
		for i in NX + 1:
			st.set_uv(Vector2(i, j) * 0.12)
			st.add_vertex(pts[j * (NX + 1) + i])
	for j in NZ:
		for i in NX:
			var a := j * (NX + 1) + i
			for k in [a, a + 1, a + NX + 1, a + 1, a + NX + 2, a + NX + 1]: st.add_index(k)
	st.generate_normals()
	return st.commit()


func lift() -> void: _up = 0.0


## La tela se desliza hacia atrás y cae al suelo
func _process(dt: float) -> void:
	if _up < 0.0: return
	_up += dt / 1.5
	(cloth.material_override as ShaderMaterial).set_shader_parameter("slide", clampf(_up, 0.0, 1.0))
	if _up >= 1.0:
		cloth.visible = false
		_up = -1.0
