class_name PoliceUnit
extends Chauffeur
## Un coche de policía en una persecución. Conduce un coche de verdad con volante, gas y freno: sigue tu rastro si te ve, llega por carretera si no,
## y de cerca te adelanta para frenarte, te empuja por la aleta o te encajona, según lo seria que se haya puesto la cosa.
var boss: Police
var kit: PoliceKit
var siren: AudioStreamPlayer3D
var sees := false
var dist := 1e9
var leaving := false
var hits := 0
var goal := Vector3.INF      ## adonde va cuando no te sigue


func setup(b: Police, id: String, n: int, tune: Dictionary) -> void:
	boss = b
	ix = n
	make(b.net, id, PoliceKit.look(n), "Policía", tune)
	PoliceKit.paint([car.visual.paint_mat, car.visual.far.mat if car.visual.far else null])
	kit = PoliceKit.fit(car, car.spec, int(Settings.gfx("lamps")) > 4)
	siren = AudioStreamPlayer3D.new()
	siren.bus = "Efectos"
	siren.unit_size = 11.0
	siren.max_distance = 420.0
	siren.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	car.add_child(siren)
	car.collided.connect(func(_dv: float, _p: Vector3) -> void: hits += 1)


func lights(v: bool) -> void:
	kit.set_on(v)
	if not v: siren.stop()


## Sonido de la sirena: cada unidad, el suyo
func wail(kind: int) -> void:
	var s: AudioStream = boss.sirens[kind % boss.sirens.size()]
	if siren.stream == s and siren.playing: return
	siren.stream = s
	siren.pitch_scale = 0.97 + 0.02 * (ix % 4)
	siren.volume_db = 3.0
	siren.play(randf() * s.get_length())


func _around() -> Array: return boss.obstacles(self)


# --- Decidir ---------------------------------------------------------------------------------------------------------------
func _think() -> void:
	var p := car.global_position
	var t := boss.player
	grip = boss.grip
	nerve = boss.level()
	var v := maxf(car.speed, 0.0)
	dist = p.distance_to(t.global_position)
	var l := car.global_transform.affine_inverse() * t.global_position
	if not leaving and l.z > 7.0 and absf(l.x) < 7.0 and dist < 140.0 and t.speed < 9.0 and _walled(p):      # se ha pasado de largo y en la autovía no se puede dar la vuelta
		mode = REVERSE
		_path = PackedVector3Array()
		_by = TRAIL
		_aim = t.global_position
		_want = -clampf((dist - 6.5) * 0.6, 0.0, 12.0)
		return
	if leaving or (boss.phase == Police.SEARCH and not sees):
		_by_road(goal, v)
		if leaving: _want = minf(_want, 16.0)
	elif sees and dist >= 26.0 and t.speed > 9.0 and t.linear_velocity.normalized().dot((p - t.global_position) / dist) > 0.75:      # vienes hacia él: te espera rodando delante
		_by_road(p + t.linear_velocity.normalized() * 140.0, v)
		_want = minf(_want, t.speed * (0.75 if dist > 90.0 else 0.6))
	elif sees and dist < 26.0 and absf(p.y - t.global_position.y) < 4.0: _close_in(p, t, v)
	else:
		var i := boss.crumb_near(p, 11.0)
		if i >= 0:
			mode = TRAIL
			_by = TRAIL
			_path = boss.crumbs.slice(i)
			_path.append(t.global_position)
			_k = 0
			_want = _pace(v)
			if dist < 70.0: _want = minf(_want, maxf(t.speed, 0.0) + 3.0 + (dist - 12.0) * 0.42)
			_aim = _ahead_on(v)
		else: _by_road(t.global_position + t.linear_velocity * 1.2, v)
	_dodge(p, v)


func _walled(p: Vector3) -> bool:
	var h := net.locate(p, 30.0)
	return not h.is_empty() and h[0].type == RoadNet.HIGHWAY


## A menos de treinta metros y viéndote
func _close_in(p: Vector3, t: VehicleBody, v: float) -> void:
	mode = AIM
	_by = TRAIL
	_path = PackedVector3Array()
	var tv := t.linear_velocity.length()
	var l := t.global_transform.affine_inverse() * p      # dónde está respecto a ti: +z, detrás
	var off := Vector3.ZERO
	var level := boss.level()
	if tv < 8.0:      # casi parado: cada uno ocupa un lado para que no salgas
		var spots := [Vector3(0, 0, 6.2), Vector3(0, 0, -6.0), Vector3(-2.7, 0, -1.0), Vector3(2.7, 0, -1.0), Vector3(-2.8, 0, 5.0)]
		if level < 2 and boss.phase == Police.STOP: spots[0].z = 8.0
		off = spots[ix % spots.size()]
		_aim = t.global_transform * off
		var d := p.distance_to(_aim)
		_want = clampf(d * 0.7, 0.0, 10.0) if d > 2.2 else 0.0
		return
	var lead := t.linear_velocity * clampf(0.28 + dist * 0.012, 0.0, 0.6)
	if level <= 1:      # solo sirena y espejo
		_aim = t.global_position + lead
		_want = tv + (dist - 11.0) * 0.55
	elif level == 2 or ix % 3 == 1:      # se pone delante y frena
		var s := 1.0 if l.x >= 0.0 else -1.0
		if l.z < -4.5:
			off = Vector3(0, 0, -14.0)
			_want = tv * (0.62 if level < 4 else 0.45)
		else:
			off = Vector3(2.5 * s, 0, -9.0)
			_want = tv + 7.0
		_aim = t.global_transform * off + lead
	else:      # empujón en la aleta trasera
		var s2 := (1.0 if l.x >= 0.0 else -1.0) if absf(l.x) > 0.4 else (1.0 if ix % 2 == 0 else -1.0)
		off = Vector3(0.75 * s2, 0, 1.0) if l.z < 7.5 else Vector3(1.5 * s2, 0, 3.5)
		_aim = t.global_transform * off + lead
		_want = tv + 4.0 + level + maxf(0.0, dist - 9.0) * 0.5
