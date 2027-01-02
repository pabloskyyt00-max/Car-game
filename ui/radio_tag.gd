class_name RadioTag
extends Control
## El rótulo de la radio sobre el juego: emisora al cambiar, y título al empezar cada canción
var game: Game
var _t := 0.0
var _off := false
var _fb := Kit.font("Bold")
var _fk := Kit.font("Black")
var _fm := Kit.font("Medium")


func setup(g: Game) -> void:
	game = g
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	Radio.tuned.connect(show_for.bind(4.5))
	Radio.song_started.connect(show_for.bind(4.0))
	if Radio.at > 0: show_for(5.0)


func show_for(s: float) -> void:
	_off = Radio.at == 0
	_t = maxf(_t, s) if not _off else 1.8
	queue_redraw()


func _process(dt: float) -> void:
	if _t <= 0.0: return
	_t = maxf(0.0, _t - dt)
	queue_redraw()


func _draw() -> void:
	if _t <= 0.0: return
	_off = Radio.at == 0
	var a := clampf(_t * 2.5, 0.0, 1.0)
	var st := Radio.station()
	var big := "Radio apagada" if _off else String(st.name)
	var small := "" if _off or Radio.now.is_empty() else (String(Radio.now.t) if Radio.now.talk else Loc.f("%s  ·  %s", [Radio.now.t, Radio.now.a]))
	var fs := 21
	var stop := _pause_x()
	var wide := minf(size.x * 0.30, 520.0) if stop < 0.0 else maxf(190.0, stop - size.x * 0.5 - 170.0)      # con el dedo, el hueco entre el navegador y la pausa
	if small.length() > 40: fs = 19      # una locución va en dos o tres renglones
	var box := _fm.get_multiline_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, wide, fs, 3) if small != "" else Vector2.ZERO
	var dial := "" if _off else String(st.dial).replace(".", ",")
	var dw := 0.0 if _off else _fb.get_string_size(Loc.t(dial), 0, -1, 21).x + 14.0
	var w := maxf(dw + _fk.get_string_size(Loc.t(big), 0, -1, 26).x, box.x) + 44.0
	var h := 46.0 + (box.y + 4.0 if small != "" else 0.0)
	var o := spot(w, h, stop)
	var col := Kit.DIM if _off else Color(String(st.col))
	draw_style_box(Kit.dbox(Color(0.02, 0.025, 0.033, 0.66 * a), 8, Color(1, 1, 1, 0.0)), Rect2(o, Vector2(w, h)))
	draw_rect(Rect2(o + Vector2(12, 12), Vector2(5, h - 24)), Color(col, a))
	if not _off: draw_string(_fb, o + Vector2(28, 32), Loc.t(dial), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(col, a))
	draw_string(_fk, o + Vector2(28.0 + dw, 33), Loc.t(Loc.show(big)), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1, a))
	if small != "": draw_multiline_string(_fm, o + Vector2(28, 42.0 + _fm.get_ascent(fs)), Loc.t(small), HORIZONTAL_ALIGNMENT_LEFT, wide, fs, 3, Color(0.80, 0.84, 0.90, a))


## Borde izquierdo del botón de pausa de la pantalla; negativo si no se juega con el dedo
func _pause_x() -> float:
	if game.touch == null or not game.touch.visible: return -1.0
	var c := _corner()
	return c.x - game.touch.radius("pause") - 14.0


## Dónde está la pausa, o su sitio de siempre si la has movido a otra parte
func _corner() -> Vector2:
	var c := game.touch.center("pause")
	return c if c.x > size.x * 0.8 and c.y < size.y * 0.25 else TouchControls.DEF["pause"][0] * size


## A la derecha, bajo el minimapa y el nombre de la calle; con el dedo, arriba, junto a la pausa
func spot(w: float, h: float, stop: float) -> Vector2:
	if stop >= 0.0: return Vector2(stop - w, maxf(8.0, _corner().y - h * 0.5))
	var y := 292.0
	if game is Roam:
		var r := game as Roam
		y = (r.hud as RoamHud).map_rect().end.y + (90.0 if r.gps.size() > 0 and r.goals.route.is_empty() and r.session == null else 58.0)
	return Vector2(size.x - w - 31.0 - game.safe_margin(), y)
