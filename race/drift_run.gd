class_name DriftRun
extends Skill
## Prueba de derrape en marcha: pinta las zonas de paso (interior en el vértice, exterior a la salida), cuenta la cadena y decide.
const TODO := Color(0.95, 0.16, 0.0)
const DONE_COL := Color(0.0, 0.75, 0.25)
const LOCK := 48.0                 ## grados de giro del kit que monta la organización a todos
const REAR := 0.72                 ## agarre de la goma trasera respecto a la delantera
const ZONE := 2.6                  ## ancho de una zona, en metros
var score := DriftScore.new()
var zones: Array = []              ## {a, b, side, hit, mesh}
var flash := ""                    ## aviso corto del HUD
var flash_t := 0.0
var flash_col := Color.WHITE
var _far := 0.0
var _grass := 0.0
var _turns := 0.0
var _hw := 6.0


func setup(g: Game, id: String) -> void:
	game = g
	def = Drift.by_id(id)
	var td := _data()
	for c in td.corners: _corner(td, float(c[0]), float(c[1]))
	g.player.collided.connect(_hit)
	kit(g.player.spec)
	trim()
	super(g, id)


## Lo que la organización monta a todos, prestados y propios: más giro, diferencial casi bloqueado y goma trasera dura
static func kit(sp: VehicleSpec) -> void:
	sp.steer_lock = maxf(sp.steer_lock, deg_to_rad(LOCK))
	sp.diff_power = maxf(sp.diff_power, 0.92)
	sp.diff_coast = maxf(sp.diff_coast, 0.80)
	sp.diff_preload = maxf(sp.diff_preload, 220.0)
	sp.grip_rear = sp.grip_front * REAR


## Sin ayudas que corten el derrape, digan lo que digan los ajustes
func trim() -> void:
	game.player.esc_on = false
	game.player.tc_level = 0.0
	if game.track.line_mesh: game.track.line_mesh.visible = false      # la trazada buena en carrera no sirve de lado
	game.player.drift_aid = 1.0 if Settings.data.drift_aid else 0.0


func _corner(td: TrackData, c0: float, c1: float) -> void:
	var a := wrapf(c0 - float(def.s), 0.0, td.length)
	var n := wrapf(c1 - c0, 0.0, td.length)
	if a + n * 0.6 > float(def.d) or a > td.length - 40.0: return
	_turns += minf(n, float(def.d) - a)
	var mid := a + n * 0.5
	var sd := signf(td.sample(td.curv, float(def.s) + mid))      # positivo: curva a la derecha
	_zone(mid - 7.0, mid + 7.0, sd)
	var out := a + n + 6.0
	if out + 14.0 < float(def.d) - 4.0: _zone(out, out + 14.0, -sd)


func _zone(a: float, b: float, sd: float) -> void:
	var z := {"a": a, "b": b, "side": sd, "hit": false, "mesh": null}
	var td := _data()
	var l := []
	var s0 := float(def.s)
	for i in 7:
		var s := lerpf(a, b, (i + 0.5) / 7.0)
		var hw := td.sample(td.half_width, s0 + s)
		l.append([s0 + s, minf(sd * (hw - ZONE), sd * hw), maxf(sd * (hw - ZONE), sd * hw), (b - a) / 7.0 * 0.62])
	z.mesh = _paint(l, TODO)
	add_child(z.mesh)
	for s in [a, b]:      # banderín en cada punta, por fuera: se ve de lejos y no estorba
		var p := MeshInstance3D.new()
		p.mesh = _post()
		p.material_override = z.mesh.material_override
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		p.global_position = td.point(s0 + s, sd * (td.sample(td.half_width, s0 + s) + 1.3)) + Vector3(0, 0.75, 0)
	zones.append(z)


static func _post() -> Mesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.07
	c.bottom_radius = 0.07
	c.height = 1.5
	c.radial_segments = 8
	return c


func restart() -> void:
	score = DriftScore.new()
	_far = 0.0
	_grass = 0.0
	flash_t = 0.0
	for z in zones: _tint(z, false)
	super()
	trim()


func _tint(z: Dictionary, hit: bool) -> void:
	z.hit = hit
	var c := DONE_COL if hit else TODO
	z.mesh.material_override.albedo_color = c
	z.mesh.material_override.emission = c
	z.mesh.material_override.emission_energy_multiplier = 0.6


func _say(t: String, col := Color.WHITE) -> void:
	flash = t
	flash_col = col
	flash_t = 1.3


func _hit(dv: float, _at: Vector3) -> void:
	if state != RUN or dv < 2.2: return
	if score.drop(): _say("¡Golpe! Cadena perdida", Kit.BAD)


func _run(dt: float, p: Car) -> void:
	if pilot.is_valid(): pilot.call(dt)
	clock += dt
	flash_t = maxf(0.0, flash_t - dt)
	var L := _data().length
	gone += wrapf(p.track_s - _prev, -L * 0.5, L * 0.5)
	_prev = p.track_s
	var fresh := maxf(0.0, gone - _far)
	_far = maxf(_far, gone)
	if gone < -12.0: return _finish(false, "Por ahí no era")
	if clock > float(def.d) / 6.0 + 15.0: return _finish(false, "Demasiado tiempo")
	var vel := p.linear_velocity
	vel.y = 0.0
	var fwd := -p.global_basis.z
	var beta := atan2(vel.dot(p.global_basis.x), vel.dot(fwd)) if vel.length() > 2.0 else 0.0
	_hw = _data().sample(_data().half_width, p.track_s)
	_grass = _grass + dt if p.on_track_wheels == 0 or absf(p.track_lat) > _hw + 1.8 else 0.0      # la escapatoria asfaltada también es fuera
	if _grass > 0.35:
		var n := score.spoil()
		if n > 0.0: _say(Loc.f("Fuera: solo +%s", points(n)), Kit.BAD)
	match score.step(dt, fresh, vel.length(), beta, p.on_track_wheels >= 2):
		"cambio": _say("Cambio de lado", Kit.ACC)
		"cierra": _say(Loc.f("+%s", points(score.best)), Kit.OK)
		"trompo": _say("Trompo: cadena perdida", Kit.BAD)
	for z in zones:
		if z.hit or gone < z.a or gone > z.b or absf(score.angle) < DriftScore.MIN or absf(score.angle) > DriftScore.SPIN: continue
		if p.on_track_wheels < 1 or absf(p.track_lat - z.side * (_hw - ZONE * 0.5)) > ZONE * 0.5 + p.spec.track_half: continue
		_tint(z, true)
		score.clip()
		_say("Zona pisada", Kit.OK)
	value = score.now()
	text = points(value)
	hint = Loc.f("%d m", maxi(0, int(float(def.d) - gone)))
	if gone >= float(def.d):
		score.bank()
		value = score.total
		_finish(value >= 1.0, "Ni un derrape" if value < 1.0 else "")


static func points(v: float) -> String: return Career.fmt(int(v)).trim_suffix(" Cr")


func _pay() -> Dictionary:
	var nt := score.notes(_turns, zones.size())
	var r := Drift.settle(def.id, value, score, game.player.spec.id, nt)
	r.merge({"notes": nt, "chain": score.best, "top": score.top, "clips": score.clips, "zones": zones.size(), "links": score.links, "lost": score.lost, "angle": rad_to_deg(score.mean_angle()), "speed": score.mean_speed() * 3.6})
	return r
