class_name DynoGraph
extends Control
## Medición en los rodillos: potencia y par en rueda durante una acelerada, con el turbo cargando como en la carretera. La anterior queda en gris.
const TIME := 5.2            ## lo que dura la acelerada
static var last := {}        ## coche -> última medición
var run := {}
var old := {}
var part := 1.0              ## cuánto se ha dibujado ya


## {"n": [rpm], "p": [CV en rueda], "t": [Nm del motor], "cv", "cv_n", "nm", "nm_n", "top", "red"}
static func pull(sp: VehicleSpec) -> Dictionary:
	var o := {"n": [], "p": [], "t": [], "cv": 0.0, "cv_n": 0.0, "nm": 0.0, "nm_n": 0.0, "top": sp.limiter, "red": sp.redline, "loss": 1.0 - sp.efficiency}
	var from := maxf(sp.idle_rpm * 1.15, sp.redline * 0.16)
	var boost := 0.0
	var k := 260
	var dt := TIME / k
	for i in k + 1:
		var n := lerpf(from, sp.limiter * 0.998, float(i) / k)
		if sp.turbo_share > 0.0:
			var gas := smoothstep(sp.idle_rpm * 1.3, sp.idle_rpm * 1.3 + 1900.0, n)
			boost += (gas - boost) * (1.0 - exp(-dt / maxf(0.01, sp.turbo_lag * lerpf(1.6, 0.7, clampf(n / sp.redline, 0.0, 1.0)))))
		var t := sp.torque_at(n) * (1.0 - sp.turbo_share * (1.0 - boost))
		var p := t * n * TAU / 60.0 / 735.5
		if i % 4 == 0:
			o.n.append(n)
			o.p.append(p * sp.efficiency)
			o.t.append(t)
		if p > o.cv:
			o.cv = p
			o.cv_n = n
		if t > o.nm:
			o.nm = t
			o.nm_n = n
	return o


func _init() -> void:
	custom_minimum_size.y = 236
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var f := Kit.font("Medium")
	var r := Rect2(6, 30, size.x - 12, size.y - 62)
	draw_style_box(Kit.dbox(Color(1, 1, 1, 0.04), 6), r)
	draw_string(f, Vector2(8, 20), Loc.t("CV en rueda"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Kit.ACC)
	draw_string(f, Vector2(126, 20), Loc.t("Par (Nm)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.45, 0.70, 1.0))
	if not old.is_empty(): draw_string(f, Vector2(222, 20), Loc.t("Apagado, la medición anterior"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Kit.DIM)
	if run.is_empty():
		draw_string(f, Vector2(r.position.x, r.get_center().y + 8), Loc.t("Todavía sin medir"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Kit.DIM)
		return
	var top := ceilf(maxf(float(run.top), float(old.get("top", 0.0))) / 1000.0) * 1000.0
	var p0 := maxf(run.p.max(), old.p.max() if not old.is_empty() else 0.0) * 1.08
	var t0 := maxf(run.t.max(), old.t.max() if not old.is_empty() else 0.0) * 1.35
	for k in range(1, int(top / 1000.0)):
		if top > 11000.0 and k % 2: continue
		var x := r.position.x + r.size.x * k * 1000.0 / top
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 1, 1, 0.07), 1.0)
		draw_string(f, Vector2(x - 20, r.end.y + 22), str(k), HORIZONTAL_ALIGNMENT_CENTER, 40, 17, Kit.DIM)
	draw_string(f, Vector2(size.x - 130, 20), Loc.t("rpm × 1000"), HORIZONTAL_ALIGNMENT_RIGHT, 124, 17, Kit.DIM)
	var red := r.position.x + r.size.x * float(run.red) / top
	draw_rect(Rect2(red, r.position.y, r.end.x - red, r.size.y), Color(1.0, 0.15, 0.1, 0.12))
	for q: Dictionary in ([run] if old.is_empty() else [old, run]):
		var a := PackedVector2Array()
		var b := PackedVector2Array()
		var n: int = q.n.size() if is_same(q, old) else maxi(2, int(q.n.size() * part))
		for i in mini(n, q.n.size()):
			var x := r.position.x + r.size.x * float(q.n[i]) / top
			a.append(Vector2(x, r.end.y - r.size.y * float(q.p[i]) / p0))
			b.append(Vector2(x, r.end.y - r.size.y * float(q.t[i]) / t0))
		var dim := is_same(q, old)
		draw_polyline(b, Color(0.45, 0.70, 1.0, 0.32 if dim else 1.0), 2.0 if dim else 3.0, true)
		draw_polyline(a, Color(Kit.ACC, 0.32 if dim else 1.0), 2.0 if dim else 3.5, true)
		if not dim and part < 1.0: draw_circle(a[-1], 6.0, Color.WHITE, true, -1.0, true)
