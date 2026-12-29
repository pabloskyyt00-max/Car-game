class_name Codriver
extends Node
## La voz del copiloto: encadena grabaciones sueltas por el intercomunicador. Si se acumulan, se salta lo que ya no sirve.
const DIR := "res://assets/audio/copiloto/%s.ogg"
var session: RallySession
var _q: Array = []                 ## palabras pendientes: [grabación, nota]
var _p := AudioStreamPlayer.new()
var said := 0                      ## grabaciones reproducidas (para las pruebas)


func setup(s: RallySession) -> void:
	session = s
	_p.bus = "Efectos"
	_p.volume_db = 5.0
	add_child(_p)
	_p.finished.connect(_next)
	s.called.connect(_on_note)
	s.lights.connect(func(k: int) -> void: say(["ya"] if k == 0 else ["n%d" % k] if k < 4 else []))
	s.split_done.connect(func(i: int, t: float) -> void:
		if s.best_splits.size() > i: say(["bien" if t + float(s.penalties[s.player]) < float(s.best_splits[i]) else "mal"], true))
	s.rescued.connect(func() -> void:
		_q.clear()
		say(["fuera"]))
	s.timers[s.player].lap_completed.connect(func(_t: float, _o: bool, _s: Array) -> void:
		_q.clear()
		say(["final"]))


## polite: solo si hay hueco hasta la próxima nota
func say(words: Array, polite := false) -> void:
	if not Settings.data.codriver: return
	if polite and (_p.playing or _q.size() > 0): return
	for w in words: _q.append([w, -1])
	if not _p.playing: _next()


func _on_note(i: int) -> void:
	if not Settings.data.codriver: return
	for w in PaceNotes.words(session.sd.notes[i]): _q.append([w, i])
	if not _p.playing: _next()


func _next() -> void:
	while not _q.is_empty():
		var w: Array = _q.pop_front()
		# nota que ya ha quedado atrás: no se canta
		if int(w[1]) >= 0 and float(session.sd.notes[w[1]][0]) < session.player.track_s - 4.0 and session.state == RaceSession.State.RUNNING: continue
		var f: String = DIR % w[0]
		if not ResourceLoader.exists(f): continue
		_p.stream = load(f)
		_p.play()
		Radio.hush(_p.stream.get_length() + 0.5)
		said += 1
		return
