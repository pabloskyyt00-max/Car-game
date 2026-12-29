class_name EngineDemo
extends Node
## Un acelerón de muestra con el sonido de verdad de un motor: los mismos bucles por régimen que suenan en pista.
var _l := []               ## [reproductor, régimen, con carga]
var _r := []
var _tone := 1.0
var _idle := 900.0
var _top := 6500.0
var _t := 0.0
var _rpm := 0.0
var _load := 0.0
var _live: Callable
var _score: Array = SCORE
var _turbo: AudioStreamPlayer
## [segundo en que acaba, régimen (0 ralentí, 1 corte), gas]
const SCORE := [[0.7, 0.0, 0.0], [1.05, 0.55, 1.0], [1.7, 0.04, 0.0], [2.0, 0.62, 1.0], [2.6, 0.06, 0.0], [4.6, 1.0, 1.0], [5.2, 0.97, 1.0], [7.0, 0.0, 0.0], [7.6, 0.0, 0.0]]


## d: motor de data/motores.json. live: mientras devuelva verdadero sigue sonando
## score: otro acelerón que no sea el de muestra
static func play(home: Node, d: Dictionary, live: Callable, score: Array = SCORE) -> EngineDemo:
	stop(home)
	CarAudio.ensure_buses()
	CarAudio.set_inside(false)
	var q := EngineDemo.new()
	q.name = "Acelerón"
	q._tone = d.tone
	q._idle = d.idle
	q._top = d.redline
	q._rpm = d.idle
	q._live = live
	q._score = score
	q._r = JSON.parse_string(FileAccess.get_file_as_string(CarAudio.D + String(d.bank) + ".json")).rpms
	home.add_child(q)
	for r in q._r:
		for ld in ["on", "off"]: q._l.append([q._mk(CarAudio.looped("%s%s_%d_%s.wav" % [CarAudio.D, d.bank, int(r), ld])), float(r), ld == "on"])
	if float(d.turbo[0]) > 0.0: q._turbo = q._mk(CarAudio.looped(CarAudio.D + "turbo.wav"))
	return q


static func stop(home: Node) -> void:
	for q in home.get_children(): if q is EngineDemo and not q.is_queued_for_deletion(): q.queue_free()


func _mk(s: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Motor"
	p.volume_db = -80
	add_child(p)
	p.play()
	return p


func _process(dt: float) -> void:
	_t += dt
	var a := 0.0
	var from := 0.0
	var k: Array = _score[-1]
	for q in _score:
		if _t <= q[0]:
			k = q
			break
		a = q[0]
		from = q[1]
	if _t >= _score[-1][0] or not _live.call():
		queue_free()
		return
	Radio.hush(0.6)
	var f := clampf((_t - a) / (float(k[0]) - a), 0.0, 1.0)
	_rpm = lerpf(_idle, _top, lerpf(from, k[1], sqrt(f) if k[1] < from else f))
	_load = lerpf(_load, k[2], 1.0 - exp(-dt * 18.0))
	var fade := clampf((float(_score[-1][0]) - _t) / 0.6, 0.0, 1.0) * clampf(_t / 0.12, 0.0, 1.0)
	for q in _l:
		q[0].volume_db = CarAudio._db(CarAudio.share(_r, q[1], _rpm) * (sqrt(_load) if q[2] else sqrt(1.0 - _load)) * 0.8 * fade)
		q[0].pitch_scale = clampf(_rpm / q[1] * _tone, 0.3, 2.6)
	if _turbo:
		var b := _load * clampf((_rpm - _top * 0.3) / (_top * 0.4), 0.0, 1.0)
		_turbo.volume_db = CarAudio._db(pow(b, 1.6) * 0.35 * fade)
		_turbo.pitch_scale = 0.45 + 0.75 * b
