class_name ReplayPage
extends RefCounted
## Pantalla de las repeticiones: la barra con la línea de tiempo y los mandos, y la lista de las guardadas.
## Arrastrar sobre la imagen gira la cámara; tocar quita o pone la barra. Si se deja quieta mientras se ve, la barra se aparta sola.
const COL := {"salida": Color(0.35, 0.9, 0.5), "meta": Color(1, 1, 1), "golpe": Color(1.0, 0.4, 0.3), "sube": Color(0.4, 0.75, 1.0), "baja": Color(0.75, 0.55, 0.4), "derrape": Color(1.0, 0.75, 0.25),
	"salto": Color(0.85, 0.5, 1.0), "vuelta": Color(0.9, 0.9, 0.9)}
const SPEEDS := ["x1/8", "x1/4", "x1/2", "Normal", "x2", "x4"]
const HIDE := 4.0
var m: Control
var file := ""                ## la guardada que se está viendo, si es una de esas
var what := "todo"
var saved := false            ## esta ya está guardada
var _bar: Control
var _tag: Label
var _note: Label
var _line: HSlider
var _time: Label
var _play: Button
var _back: Button
var _speed: OptionButton
var _cam: OptionButton
var _cars: OptionButton
var _row: HFlowContainer
var _ids: Array = []
var _idle := 0.0
var _mouse := Vector2.ZERO
var _fingers := {}
var _moved := 0.0
var _note_t := 0.0
var _mid := false
var _ask := ""                ## la que se va a borrar


func _init(main: Control) -> void:
	m = main


func rep() -> Replay: return m.game.replay if m.game and is_instance_valid(m.game) else null


## Se está viendo una ahora mismo
func up() -> bool: return rep() != null and rep().on


func can() -> bool: return rep() != null and rep().can()


func button(size := 30, w := "carrera", t := "Ver la repetición") -> Button:
	var b := Kit.guarded(t, "" if can() else "Todavía no hay nada que repetir", show.bind(w), size, false)
	return b


func show(w := "carrera") -> void:
	if not can(): return
	what = w
	file = ""
	saved = false
	m.go(page)


func leave() -> void: m.back()


# --- Verla ---------------------------------------------------------------------------------------------------------------------
func page() -> void:
	var r := rep()
	if r == null:
		m.back()
		return
	if not r.on:
		r.open(what)
		r.changed.connect(_sync)
		_idle = 0.0
		_fingers.clear()
	r.cam.away = false
	r.cam.cam.make_current()
	var pad := Control.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.gui_input.connect(_input)
	m.layer.add_child(pad)
	_tag = Kit.label("", 24, Kit.TXT, "Bold")
	var tp := PanelContainer.new()
	tp.add_theme_stylebox_override("panel", Kit.box(Color(0.04, 0.045, 0.055, 0.72), 8, Color(0, 0, 0, 0), 14))
	tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tp.position = Vector2(m.margin() + m._safe(), m.margin())
	tp.add_child(_tag)
	m.layer.add_child(tp)
	_note = Kit.label("", 34, Kit.TXT, "Black")
	_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_note.offset_top = m.margin() + 52
	_note.add_theme_constant_override("outline_size", 10)
	_note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.layer.add_child(_note)
	_bar = _controls(r)
	m.layer.add_child(_bar)
	_sync()


func _controls(r: Replay) -> Control:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = m.margin() + m._safe()
	p.offset_right = -p.offset_left
	p.offset_bottom = -m.margin() * 0.6
	p.offset_top = p.offset_bottom
	p.add_theme_stylebox_override("panel", Kit.box(Color(0.045, 0.05, 0.06, 0.88), 10, Color(1, 1, 1, 0.10), 12 if Kit.big() else 16))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	_line = HSlider.new()
	_line.min_value = r.a
	_line.max_value = r.b
	_line.step = 0.02
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.custom_minimum_size.y = 48 if Kit.big() else 38
	_line.value_changed.connect(func(x: float) -> void:
		r.reel = []
		r.seek(x))
	_line.gui_input.connect(func(ev: InputEvent) -> void:      # con las flechas o la cruceta, de dos en dos segundos
		for q in [["ui_left", -2.0], ["ui_right", 2.0]]: if ev.is_action_pressed(q[0], true):
			r.reel = []
			r.seek(r.t + q[1])
			_line.accept_event())
	_line.draw.connect(_marks)
	h.add_child(_line)
	_time = Kit.label("", 21, Kit.TXT, "Bold")
	_time.custom_minimum_size.x = 158
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(_time)
	_row = HFlowContainer.new()
	_row.add_theme_constant_override("h_separation", 8)
	_row.add_theme_constant_override("v_separation", 6)
	v.add_child(_row)
	var z := 22
	_play = Kit.button("Reproducir", func() -> void: r.play(r.rate == 0.0), z, true)
	_play.custom_minimum_size.x = 148
	_row.add_child(_play)
	_back = Kit.button("Rebobinar", func() -> void: r.rewind(r.rate >= 0.0), z)
	_back.custom_minimum_size.x = 138
	_row.add_child(_back)
	_speed = Kit.option(SPEEDS, Replay.RATES.find(r.speed), func(i: int) -> void: r.set_speed(Replay.RATES[i]), 132)
	_row.add_child(_speed)
	_cam = Kit.option(ReplayCam.NAMES, r.cam.mode, func(i: int) -> void:
		r.cam.set_mode(i)
		if r.cam.mode != i: m.toast(Loc.f("Con este coche no se puede: %s", Loc.low(ReplayCam.NAMES[r.cam.mode])))
		_cam.selected = r.cam.mode, 210)
	_row.add_child(_cam)
	_ids = []
	_cars = null
	_cast(r)
	_row.add_child(Kit.button("Mejores momentos", r.best, z))
	if PhotoPage.new(m).can(): _row.add_child(Kit.button("Foto", func() -> void:
		r.play(false)
		m.go(m.photo.page), z))
	if file == "": _row.add_child(Kit.guarded("Guardada" if saved else "Guardar", "", _keep, z, false) if not saved else _done(z))
	_row.add_child(Kit.button("Salir", leave, z))
	return p


func _done(z: int) -> Control:
	var l := Kit.label("Guardada", z, Kit.OK, "Bold")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


## Los coches que se pueden seguir en este momento
func _cast(r: Replay) -> void:
	var l := r.cast()
	if l == _ids: return
	_ids = l
	var at := 4
	if _cars:
		at = _cars.get_index()
		_row.remove_child(_cars)
		_cars.queue_free()
		_cars = null
	if l.size() < 2: return
	_cars = Kit.option(l.map(func(n: int) -> String: return _name(r, n)), maxi(0, l.find(r.who)), func(i: int) -> void: r.follow(_ids[i]), 190)
	_row.add_child(_cars)
	_row.move_child(_cars, at)


func _name(r: Replay, n: int) -> String:
	var q: Dictionary = r.tape.actors[n]
	return "Tú" if q.me else (Loc.f("Patrulla %d", (int(q.cop) + 1)) if int(q.cop) >= 0 else String(q.name))


## Lo que ha pasado, sobre la línea de tiempo
func _marks() -> void:
	var r := rep()
	if r == null or r.b <= r.a: return
	var w := _line.size.x - 20.0
	for e in r.tape.events:
		var u: float = e[0]
		if u < r.a or u > r.b or (e[1] == "golpe" and float(e[4]) < 2.5): continue
		var x := 10.0 + w * (u - r.a) / (r.b - r.a)
		_line.draw_rect(Rect2(x - 1.5, _line.size.y * 0.5 - 13.0, 3.0, 9.0), COL.get(e[1], Color.WHITE))


func _sync() -> void:
	var r := rep()
	if r == null or not r.on or not is_instance_valid(_play): return
	_play.text = "Reproducir" if r.rate == 0.0 else "Pausa"
	_back.text = "Adelante" if r.rate < 0.0 else "Rebobinar"
	_speed.selected = Replay.RATES.find(r.speed)
	_cam.selected = r.cam.mode


func _clock(x: float) -> String: return "%d:%04.1f" % [int(x) / 60, fmod(x, 60.0)]


## Se llama en cada fotograma
func tick(dt: float) -> void:
	var r := rep()
	if r == null or not r.on: return
	var here: bool = m.stack.size() > 0 and m.stack[-1] == page
	if not here:
		if m.stack.has(page):      # hay algo encima, como el modo foto
			r.cam.away = true
			return
		r.changed.disconnect(_sync)
		r.close()
		return
	if not is_instance_valid(_bar): return
	var real := minf(dt / maxf(Engine.time_scale, 0.001), 0.1)
	var c := r.car_of(r.who)
	_time.text = Loc.f("%s / %s", [_clock(r.t - r.a), _clock(r.b - r.a)])
	if absf(_line.value - r.t) > 0.01: _line.set_value_no_signal(r.t)
	var mph: bool = Settings.data.units == "mph"
	_tag.text = Loc.f("%s  ·  %s  ·  %d %s%s", [_name(r, r.who), c.spec.display_name(), roundi(absf(c.speed) * (2.23694 if mph else 3.6)), "mph" if mph else "km/h", "  ·  a cámara lenta" if Engine.time_scale < 0.9 else ""])
	_cast(r)
	_captions(r, real)
	for d in PlayerInput.pads():
		var x := PlayerInput.dead(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), 0.15)
		var y := PlayerInput.dead(Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y), 0.15)
		if x != 0.0 or y != 0.0:
			_turn(Vector2(x, y) * real * 420.0)
			_idle = 0.0
		var z := Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) - Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT)
		if absf(z) > 0.1:
			r.cam.grab()
			r.cam.zoom(exp(z * real * 1.4))
			_cam.selected = r.cam.mode
	var at := m.get_viewport().get_mouse_position()
	if at.distance_to(_mouse) > 3.0 or Input.is_anything_pressed() or r.rate == 0.0: _wake()
	_mouse = at
	_idle += real
	if _idle > HIDE and _bar.visible and not _busy():
		_bar.visible = false


## Con una lista desplegada no se aparta
func _busy() -> bool:
	for o: OptionButton in [_speed, _cam, _cars]: if o and o.get_popup().visible: return true
	return false


func _wake() -> void:
	_idle = 0.0
	if _bar.visible: return
	_bar.visible = true
	if not Kit.big() or PlayerInput.last_device == "mando": _play.grab_focus()


## El rótulo de lo que acaba de pasar
func _captions(r: Replay, dt: float) -> void:
	var t := ""
	for e in r.tape.events:
		if float(e[0]) > r.t: break
		if r.t - float(e[0]) < 1.8 and e[2] != "" and int(e[3]) == r.who: t = e[2]
	_note_t = move_toward(_note_t, 1.0 if t != "" else 0.0, dt * 4.0)
	if t != "": _note.text = t
	_note.modulate.a = _note_t


func _turn(px: Vector2) -> void:
	var c := rep().cam
	c.grab()
	c.turn(px)
	_cam.selected = c.mode


func _input(ev: InputEvent) -> void:
	if not up(): return
	var c := rep().cam
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if _fingers.is_empty(): _moved = 0.0
			_fingers[ev.index] = ev.position
		else:
			_fingers.erase(ev.index)
			if _fingers.is_empty() and _moved < 12.0: _tap()
	elif ev is InputEventScreenDrag:
		var was := _fingers.duplicate()
		_fingers[ev.index] = ev.position
		_moved += ev.relative.length()
		if _moved < 12.0: return
		if _fingers.size() == 1: _turn(ev.relative)
		elif _fingers.size() == 2 and was.has(ev.index):
			var o: Vector2 = _fingers[_fingers.keys().filter(func(k: int) -> bool: return k != ev.index)[0]]
			c.grab()
			c.zoom(clampf((was[ev.index] as Vector2).distance_to(o) / maxf(20.0, ev.position.distance_to(o)), 0.8, 1.25))
			_cam.selected = c.mode
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if ev.button_mask & MOUSE_BUTTON_MASK_LEFT: _turn(ev.relative)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			c.grab()
			c.zoom(0.92 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.92)
			_cam.selected = c.mode


func _tap() -> void:
	if _bar.visible: _bar.visible = false
	else: _wake()


# --- Guardar -------------------------------------------------------------------------------------------------------------------
func _keep() -> void:
	var r := rep()
	if ReplayStore.count() >= ReplayStore.MAX:
		m.toast(Loc.f("Ya tienes %d guardadas: borra alguna en Repeticiones", ReplayStore.MAX))
		return
	var g: Game = m.game
	var t := r.tape.slice(r.a, r.b)
	t.info = {"cfg": base_cfg(g, r)}
	var place: String = "Comarca de Aldamar"
	if g is Roam:
		if not (g as Roam).race.is_empty(): place = String((g as Roam).race.name)
	else: place = g.track.data.name
	var pos := 0
	if g.session and g.session.state == RaceSession.State.FINISHED: for i in m._results.size(): if m._results[i].player: pos = i + 1
	var h := {"title": place, "car": g.player.spec.display_name(), "pos": pos if g.session and g.session.cars.size() > 1 else 0, "of": g.session.cars.size() if g.session else 0}
	if ReplayStore.save(t, h) == "":
		m.toast("No hay sitio para guardarla")
		return
	saved = true
	m.toast("Guardada en Repeticiones")
	m._rebuild()


## Lo justo para volver a montar el sitio: el resto está en la cinta
static func base_cfg(g: Game, r: Replay) -> Dictionary:
	var me := {}
	for n in r.tape.actors: if r.tape.actors[n].me: me = r.tape.actors[n]
	var c := {"vehicle": me.car, "look": me.look, "tune": me.tune, "weather": int(g.cfg.weather), "hour": g.atmo.hour}
	if g is Roam:
		c.roam = true
		if not (g as Roam).race.is_empty() and g.session: c.race = ["drag" if g.session is DragSession else ("ilegal" if g.session is OutlawSession else "calle"), String((g as Roam).race.id)]
	else:
		c.track = g.cfg.track
		for k in ["stage", "skill"]: if g.cfg.has(k): c[k] = g.cfg[k]
	return c


# --- La lista ------------------------------------------------------------------------------------------------------------------
func home_name() -> String:
	var n := ReplayStore.count()
	return "Repeticiones" if n == 0 else Loc.f("Repeticiones (%d)", n)


func page_list() -> void:
	var v: VBoxContainer = m._panel(minf(900.0, m.size.x - 2.0 * m.margin() - 2.0 * m._safe()), "Repeticiones", Loc.f("%d de %d", [ReplayStore.count(), ReplayStore.MAX]))
	var c: VBoxContainer = m._scroll(v)
	var l := ReplayStore.list()
	if l.is_empty(): c.add_child(Kit.flow(Kit.label("Aquí se guardan las que tú quieras. Al terminar una carrera, o desde la pausa, elige «Ver la repetición» y dentro, «Guardar».", 23, Kit.DIM)))
	for q in l:
		var h: Dictionary = q[1]
		var box := HBoxContainer.new()
		c.add_child(box)
		var b := Kit.list_button(false, open_file.bind(q[0]))
		(b[0] as Button).set_meta("starts", true)
		(b[0] as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(b[0])
		var t := VBoxContainer.new()
		t.alignment = BoxContainer.ALIGNMENT_CENTER
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_constant_override("separation", 0)
		b[1].add_child(t)
		var d := Time.get_datetime_dict_from_unix_time(int(h.when) + int(Time.get_time_zone_from_system().bias) * 60)
		t.add_child(Kit.label(String(h.title) + ((Loc.f("  ·  %dº de %d", [int(h.pos), int(h.of)])) if int(h.pos) > 0 else ""), 25, Kit.TXT, "Bold"))
		t.add_child(Kit.label(Loc.f("%s  ·  %02d/%02d/%d %02d:%02d  ·  %s", [h.car, d.day, d.month, d.year, d.hour, d.minute, _clock(float(h.secs)).get_slice(".", 0)]), 19, Kit.DIM))
		var x := Kit.button("¿Borrar?" if _ask == q[0] else "Borrar", _erase.bind(q[0]), 22)
		x.custom_minimum_size.x = 130
		box.add_child(x)
	v.add_child(Kit.button("Volver", m.back, 26))


## Borrar pide confirmación en el mismo botón
func _erase(f: String) -> void:
	if _ask != f: _ask = f
	else:
		_ask = ""
		ReplayStore.erase(f)
		m.toast("Repetición borrada")
	m._rebuild()


## Abre una guardada: monta el sitio donde se corrió y pone la cinta
func open_file(f: String) -> void:
	var t := ReplayStore.read(f)
	var why := ""
	if t == null: why = "Esta repetición está dañada o es de otra versión del juego"
	else: for n in t.actors: if not FileAccess.file_exists("res://data/vehicles/%s.json" % t.actors[n].car): why = "Falta un coche de esta repetición"
	if why != "":
		m.toast(why)
		return
	_ask = ""
	file = f
	what = "todo"
	var c: Dictionary = t.info.cfg
	var d := Roam.default_roam() if c.has("roam") else Game.default_config()
	d.merge(c, true)
	d.merge({"trial": true, "uid": 0, "rivals": 0, "mode": RaceSession.Mode.PRACTICE, "traffic": 0.0, "police": 0, "tape": t}, true)
	d.erase("race")
	if c.has("stage"): d.mode = RaceSession.Mode.TIME_TRIAL
	if c.has("roam"):
		var me := 0
		for n in t.actors: if t.actors[n].me: me = n
		var w := t.where(me, t.start())
		if w.size(): d.at = Transform3D(Basis(w[2]), w[0])
		if c.has("race"): d.show_race = c.race
	m.watch(d)
