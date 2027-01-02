class_name PadGlyph
extends Control
## Dibujo de un botón del mando con los símbolos del que esté conectado.
const BTN := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "BACK", 5: "GUIDE", 6: "START", 7: "L3", 8: "R3", 9: "LB", 10: "RB", 11: "UP", 12: "DOWN", 13: "LEFT", 14: "RIGHT", 15: "MISC", 16: "P1", 17: "P2", 18: "P3", 19: "P4", 20: "TP"}
const TXT := {
	"xbox": {"A": "A", "B": "B", "X": "X", "Y": "Y", "LB": "LB", "RB": "RB", "LT": "LT", "RT": "RT", "L3": "L3", "R3": "R3", "BACK": "", "START": "", "GUIDE": "X"},
	"ps": {"LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2", "L3": "L3", "R3": "R3", "GUIDE": "PS"},
	"nin": {"A": "B", "B": "A", "X": "Y", "Y": "X", "LB": "L", "RB": "R", "LT": "ZL", "RT": "ZR", "L3": "L3", "R3": "R3", "BACK": "−", "START": "+", "GUIDE": "⌂"},
}
const COL := {
	"xbox": {"A": Color(0.36, 0.78, 0.30), "B": Color(0.93, 0.29, 0.26), "X": Color(0.27, 0.56, 0.98), "Y": Color(0.98, 0.78, 0.18)},
	"ps": {"A": Color(0.47, 0.66, 0.98), "B": Color(0.98, 0.42, 0.45), "X": Color(0.95, 0.55, 0.85), "Y": Color(0.35, 0.85, 0.66)},
	"nin": {},
}
var code := "A"


static func make(c: String, h := 34.0) -> PadGlyph:
	var g := PadGlyph.new()
	g.code = c
	g.custom_minimum_size = Vector2(width(c, h), h)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


## Código del dibujo que corresponde a una asignación
static func code_of(b: Array) -> String:
	if b[0] == "b": return BTN.get(int(b[1]), "#%d" % int(b[1]))
	var ax := int(b[1])
	var plus := float(b[3]) > float(b[2])
	if ax == JOY_AXIS_TRIGGER_LEFT: return "LT"
	if ax == JOY_AXIS_TRIGGER_RIGHT: return "RT"
	if ax < 4: return ["LS", "LS", "RS", "RS"][ax] + [["<", ">"], ["^", "v"], ["<", ">"], ["^", "v"]][ax][1 if plus else 0]
	return Loc.f("E%d%s", [ax, "+" if plus else "−"])


static func width(c: String, h: float) -> float:
	return h * (1.45 if c in ["LB", "RB", "LT", "RT", "L3", "R3"] or c.begins_with("E") or c.begins_with("#") else 1.0)


func _draw() -> void:
	paint(self, size * 0.5, size.y, code, PlayerInput.family())


## Lo pinta sobre cualquier control, centrado en o y con altura h
static func paint(ci: CanvasItem, o: Vector2, h: float, c: String, fam: String) -> void:
	var r := h * 0.5
	var f := Kit.font("Black")
	var dark := Color(0.09, 0.10, 0.12)
	if c in ["A", "B", "X", "Y"]:
		var col: Color = COL[fam].get(c, Color(0.86, 0.88, 0.90))
		ci.draw_circle(o, r, dark, true, -1.0, true)
		ci.draw_circle(o, r - 1.0, col, false, maxf(1.5, h * 0.06), true)
		if fam == "ps":
			var k := r * 0.46
			var w := maxf(2.0, h * 0.09)
			match c:
				"A":
					ci.draw_line(o + Vector2(-k, -k) * 0.85, o + Vector2(k, k) * 0.85, col, w, true)
					ci.draw_line(o + Vector2(-k, k) * 0.85, o + Vector2(k, -k) * 0.85, col, w, true)
				"B": ci.draw_circle(o, k, col, false, w, true)
				"X": ci.draw_rect(Rect2(o - Vector2(k, k) * 0.88, Vector2(k, k) * 1.76), col, false, w)
				"Y": ci.draw_polyline(PackedVector2Array([o + Vector2(0, -k * 1.1), o + Vector2(k, k * 0.72), o + Vector2(-k, k * 0.72), o + Vector2(0, -k * 1.1), o + Vector2(k * 0.5, -k * 0.19)]), col, w, true)
			return
		_txt(ci, o, TXT[fam][c], h * 0.62, col, f)
		return
	if c in ["UP", "DOWN", "LEFT", "RIGHT", "DPAD"]:
		var a := r * 0.34
		var on := Color(0.95, 0.96, 0.97)
		var off := Color(0.34, 0.37, 0.41)
		for q in [["UP", Rect2(-a, -r, 2 * a, r - a)], ["DOWN", Rect2(-a, a, 2 * a, r - a)], ["LEFT", Rect2(-r, -a, r - a, 2 * a)], ["RIGHT", Rect2(a, -a, r - a, 2 * a)]]:
			ci.draw_rect(Rect2(q[1].position + o, q[1].size), on if c == q[0] or c == "DPAD" else off)
		ci.draw_rect(Rect2(o - Vector2(a, a), Vector2(a, a) * 2.0), on if c == "DPAD" else off)
		return
	if c.left(2) in ["LS", "RS"]:
		ci.draw_circle(o, r, dark, true, -1.0, true)
		ci.draw_circle(o, r - 1.0, Color(0.6, 0.64, 0.68), false, maxf(1.5, h * 0.05), true)
		var d: Vector2 = {"<": Vector2.LEFT, ">": Vector2.RIGHT, "^": Vector2.UP, "v": Vector2.DOWN}.get(c.right(1), Vector2.ZERO)
		ci.draw_circle(o + d * r * 0.22, r * 0.58, Color(0.30, 0.33, 0.37), true, -1.0, true)
		if d != Vector2.ZERO:
			var t := o + d * r * 0.92
			var n := d.orthogonal() * r * 0.26
			ci.draw_colored_polygon(PackedVector2Array([t, t - d * r * 0.30 + n, t - d * r * 0.30 - n]), Color.WHITE)
		_txt(ci, o + d * r * 0.22, c.left(1), h * 0.44, Color.WHITE, f)
		return
	if c in ["START", "BACK"] and fam != "nin":
		ci.draw_circle(o, r, dark, true, -1.0, true)
		ci.draw_circle(o, r - 1.0, Color(0.6, 0.64, 0.68), false, maxf(1.5, h * 0.05), true)
		if fam == "xbox" and c == "BACK":
			for q in [Vector2(-0.14, -0.10), Vector2(0.12, 0.12)]: ci.draw_rect(Rect2(o + q * h - Vector2(0.17, 0.13) * h, Vector2(0.34, 0.26) * h), Color.WHITE, false, maxf(1.5, h * 0.05))
		else:
			var n := 3 if c == "START" else 2
			for i in n: ci.draw_line(o + Vector2(-0.2 * h, (i - (n - 1) * 0.5) * h * 0.17), o + Vector2(0.2 * h, (i - (n - 1) * 0.5) * h * 0.17), Color.WHITE, maxf(1.5, h * 0.07), true)
		return
	var w2 := width(c, h) * 0.5
	var sb := Kit.dbox(dark, int(h * (0.42 if c in ["LT", "RT"] else 0.25)), Color(0.6, 0.64, 0.68))
	ci.draw_style_box(sb, Rect2(o - Vector2(w2, r * 0.86), Vector2(w2 * 2.0, r * 1.72)))
	_txt(ci, o, TXT[fam].get(c, c), h * 0.50, Color.WHITE, f)


static func _txt(ci: CanvasItem, o: Vector2, t: String, s: float, col: Color, f: Font) -> void:
	var z := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(s))
	ci.draw_string(f, o + Vector2(-z.x * 0.5, s * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(s), col)
