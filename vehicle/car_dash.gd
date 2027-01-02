class_name CarDash
extends Node3D
## Instrumentación del habitáculo, dibujada en tiempo real: pantalla digital, relojes de aguja o display de carreras.
var body: VehicleBody
var vp: SubViewport
var panel: DashPanel
var _acc := 0.0

class DashPanel extends Control:
	var b: VehicleBody
	var lap := ""
	func _draw() -> void:
		if b == null or b.spec == null: return
		var f := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.004, 0.006, 0.010))
		var r := clampf(b.rpm() / b.spec.limiter, 0.0, 1.0)
		var n := 30
		for i in n:
			var t := float(i) / n
			var c := Color(0.15, 0.75, 1.0) if t < 0.62 else (Color(1.0, 0.65, 0.1) if t < 0.86 else Color(1.0, 0.12, 0.08))
			draw_rect(Rect2(14 + i * 16.2, 12, 13, 34), c if t < r else Color(c, 0.13))
		var g := b.gear_label()
		draw_string(f, Vector2(196, 178), g, HORIZONTAL_ALIGNMENT_CENTER, 120, 142, Color.WHITE if b.rpm() < b.spec.redline else Color(1, 0.2, 0.1))
		draw_string(f, Vector2(14, 128), str(int(absf(b.speed) * 3.6)), HORIZONTAL_ALIGNMENT_CENTER, 170, 72, Color.WHITE)
		draw_string(f, Vector2(14, 160), "km/h", HORIZONTAL_ALIGNMENT_CENTER, 170, 22, Color(0.6, 0.7, 0.8))
		draw_string(f, Vector2(330, 90), lap, HORIZONTAL_ALIGNMENT_CENTER, 176, 34, Color(0.85, 0.95, 1.0))
		for i in 4:
			var tc := b.wheels[i].temp
			var c := Color(0.2, 0.5, 1.0).lerp(Color(0.2, 0.9, 0.35), clampf((tc - 45.0) / 25.0, 0, 1)).lerp(Color(1.0, 0.25, 0.1), clampf((tc - 95.0) / 25.0, 0, 1))
			draw_rect(Rect2(350 + (i % 2) * 74, 108 + (i / 2) * 44, 62, 38), c)
			draw_string(f, Vector2(350 + (i % 2) * 74, 136 + (i / 2) * 44), str(int(tc)), HORIZONTAL_ALIGNMENT_CENTER, 62, 24, Color(0, 0, 0))
		draw_string(f, Vector2(14, 200), Loc.f("%s  %s", ["ABS" if b.abs_on else "", "TC" if b.tc_level > 0 else ""]), HORIZONTAL_ALIGNMENT_CENTER, 170, 20, Color(1, 0.7, 0.1) if b.tc_active or b.abs_active else Color(0.4, 0.45, 0.5))

## Relojes de aguja de los clásicos: velocímetro a la izquierda y cuentavueltas a la derecha
class DialPanel extends DashPanel:
	func _dial(c: Vector2, top: float, stepv: float, minor: int, v: float, unit: String, red: float, k: float) -> void:
		var f := ThemeDB.fallback_font
		draw_circle(c, 126, Color(0.010, 0.010, 0.011))
		draw_arc(c, 122, 0, TAU, 64, Color(0.55, 0.55, 0.52), 3.0, true)
		var a0 := deg_to_rad(135.0)
		var sw := deg_to_rad(270.0)
		if red > 0.0: draw_arc(c, 109, a0 + sw * red / top, a0 + sw, 24, Color(0.85, 0.05, 0.03), 9.0, true)
		var n := roundi(top / stepv) * minor
		for i in n + 1:
			var a := a0 + sw * i / n
			var d := Vector2(cos(a), sin(a))
			var big := i % minor == 0
			draw_line(c + d * 114, c + d * (96 if big else 105), Color(0.92, 0.90, 0.82), 4.0 if big else 2.0, true)
			if big: draw_string(f, c + d * 78 + Vector2(-24, 8), str(roundi(i * stepv / minor * k)), HORIZONTAL_ALIGNMENT_CENTER, 48, 22, Color(0.92, 0.90, 0.82))
		draw_string(f, c + Vector2(-60, 62), unit, HORIZONTAL_ALIGNMENT_CENTER, 120, 17, Color(0.7, 0.68, 0.6))
		var an := a0 + sw * clampf(v / top, 0.0, 1.0)
		var q := Vector2(cos(an), sin(an))
		draw_line(c - q * 22, c + q * 104, Color(0.95, 0.20, 0.06), 6.0, true)
		draw_circle(c, 13, Color(0.05, 0.05, 0.05))
	func _draw() -> void:
		if b == null or b.spec == null: return
		var vt := ceilf(b.spec.v_max * 1.08 / 20.0) * 20.0
		_dial(Vector2(128, 128), vt, 20.0, 2, absf(b.speed) * 3.6, "km/h", 0.0, 1.0)
		var rt := ceilf(b.spec.limiter * 1.08 / 1000.0) * 1000.0
		_dial(Vector2(384, 128), rt, 1000.0, 2, b.rpm(), "rpm x 1000", b.spec.redline, 0.001)
		draw_string(ThemeDB.fallback_font, Vector2(354, 212), b.gear_label(), HORIZONTAL_ALIGNMENT_CENTER, 60, 30, Color(0.92, 0.90, 0.82))


## Display de competición: testigos de cambio, marcha enorme, vuelta y temperaturas
class RacePanel extends DashPanel:
	func _draw() -> void:
		if b == null or b.spec == null: return
		var f := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.002, 0.002, 0.003))
		var r := clampf((b.rpm() / b.spec.redline - 0.72) / 0.27, 0.0, 1.0)
		var flash := b.rpm() > b.spec.redline * 0.985
		for i in 12:
			var c := Color(0.1, 0.9, 0.2) if i < 5 else (Color(1.0, 0.75, 0.05) if i < 9 else Color(1.0, 0.08, 0.05))
			if flash: c = Color(0.2, 0.4, 1.0)
			draw_circle(Vector2(36 + i * 40, 24), 14, c if i < r * 12.0 or flash else Color(c, 0.10))
		draw_string(f, Vector2(186, 190), b.gear_label(), HORIZONTAL_ALIGNMENT_CENTER, 140, 168, Color(1.0, 0.85, 0.1))
		draw_string(f, Vector2(10, 108), str(int(absf(b.speed) * 3.6)), HORIZONTAL_ALIGNMENT_CENTER, 176, 64, Color.WHITE)
		draw_string(f, Vector2(10, 146), "%d rpm" % (roundi(b.rpm() / 50.0) * 50), HORIZONTAL_ALIGNMENT_CENTER, 176, 26, Color(0.4, 0.95, 0.6))
		draw_string(f, Vector2(10, 190), Loc.t("TC" if b.tc_active else ("ABS" if b.abs_active else "")), HORIZONTAL_ALIGNMENT_CENTER, 176, 30, Color(1, 0.6, 0.1))
		draw_string(f, Vector2(330, 92), lap, HORIZONTAL_ALIGNMENT_CENTER, 176, 36, Color(0.85, 0.95, 1.0))
		for i in 4: draw_string(f, Vector2(334 + (i % 2) * 88, 142 + (i / 2) * 44), Loc.f("%d°", int(b.wheels[i].temp)), HORIZONTAL_ALIGNMENT_CENTER, 84, 30, Color(1, 0.35, 0.2) if b.wheels[i].temp > 110.0 else (Color(0.4, 0.65, 1.0) if b.wheels[i].temp < 60.0 else Color(0.35, 0.95, 0.45)))


var _aspect := 208.0 / 512.0


func setup(v: CarVisual) -> void:
	body = v.body
	var vs: Dictionary = body.spec.vis
	var d: Array = vs.dash
	if String(vs.dash_type).begins_with("moto"):
		_moto(String(vs.dash_type), d)
		return
	var classic: bool = vs.dash_type == "classic"
	var tall := 256 if classic else 208
	_aspect = tall / 512.0
	vp = SubViewport.new()
	vp.size_2d_override = Vector2i(512, tall)
	vp.size_2d_override_stretch = true
	vp.transparent_bg = classic
	_fit()
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	panel = DialPanel.new() if classic else (RacePanel.new() if vs.dash_type == "race" else DashPanel.new())
	panel.b = body
	panel.size = Vector2(512, tall)
	vp.add_child(panel)
	var w := float(d[4])
	for i in (2 if classic else 1):
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(w, w) if classic else Vector2(w, w * _aspect)
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = vp.get_texture()
		m.albedo_color = Color(0.85, 0.85, 0.85) if classic else Color(1.25, 1.25, 1.25)
		if classic:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.uv1_scale = Vector3(0.5, 1, 1)
			m.uv1_offset = Vector3(0.5 * i, 0, 0)
		q.material = m
		mi.position = Vector3(float(d[0]) + (0.085 * (2 * i - 1) if classic else 0.0), d[1], d[2])
		mi.rotation.x = deg_to_rad(float(d[3]))
		mi.layers = 3
		add_child(mi)
		mi.name = "Pantalla%d" % i

## Cuadros de moto: pantalla con la inclinación, un reloj o dos
func _moto(kind: String, d: Array) -> void:
	var dials := {"moto": 0, "moto1": 1, "moto2": 2}[kind] as int
	var r := float(d[5]) / 1.6 * 0.90
	_aspect = float(d[5]) / float(d[4]) if dials == 0 else (1.0 if dials == 1 else 0.5)
	vp = SubViewport.new()
	var tall := roundi(512 * _aspect)
	vp.size_2d_override = Vector2i(512, tall)
	vp.size_2d_override_stretch = true
	vp.transparent_bg = dials > 0
	_fit()
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	panel = MotoPanel.new() if dials == 0 else (OneDial.new() if dials == 1 else DialPanel.new())
	panel.b = body
	panel.size = Vector2(512, tall)
	vp.add_child(panel)
	var gap := float(d[4]) / 1.7 * 0.62
	for i in maxi(1, dials):
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(float(d[4]) * 0.94, float(d[5]) * 0.94) if dials == 0 else Vector2(r, r) * 2.0
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = vp.get_texture()
		m.albedo_color = Color(0.85, 0.85, 0.85) if dials > 0 else Color(1.25, 1.25, 1.25)
		if dials > 0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			if dials == 2:
				m.uv1_scale = Vector3(0.5, 1, 1)
				m.uv1_offset = Vector3(0.5 * i, 0, 0)
		q.material = m
		mi.position = Vector3(float(d[0]) + (gap * (2 * i - 1) if dials == 2 else 0.0), d[1], d[2])
		mi.rotation.x = deg_to_rad(-float(d[3]))
		mi.layers = 3
		add_child(mi)


## Pantalla de moto: régimen, marcha, velocidad e inclinación
class MotoPanel extends DashPanel:
	func _draw() -> void:
		if b == null or b.spec == null: return
		var f := ThemeDB.fallback_font
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.004, 0.006, 0.010))
		var r := clampf(b.rpm() / b.spec.limiter, 0.0, 1.0)
		var top := b.spec.redline / b.spec.limiter
		for i in 32:
			var t := float(i) / 32
			var c := Color(0.95, 0.97, 1.0) if t < top - 0.16 else (Color(1.0, 0.65, 0.1) if t < top else Color(1.0, 0.12, 0.08))
			var k := 0.10 + 0.10 * t
			draw_rect(Rect2(14 + i * 15.2, h * 0.26 - h * k, 12, h * k), c if t < r else Color(c, 0.13))
		draw_string(f, Vector2(190, h * 0.84), b.gear_label(), HORIZONTAL_ALIGNMENT_CENTER, 132, int(h * 0.54), Color.WHITE if b.rpm() < b.spec.redline else Color(1, 0.2, 0.1))
		draw_string(f, Vector2(326, h * 0.66), str(int(absf(b.speed) * 3.6)), HORIZONTAL_ALIGNMENT_CENTER, 176, int(h * 0.30), Color.WHITE)
		draw_string(f, Vector2(326, h * 0.80), "km/h", HORIZONTAL_ALIGNMENT_CENTER, 176, int(h * 0.09), Color(0.6, 0.7, 0.8))
		var ln: float = (b.get("visual") as BikeVisual).lean if b.get("visual") is BikeVisual else 0.0
		var c0 := Vector2(100, h * 0.86)
		draw_arc(c0, h * 0.40, PI * 1.12, PI * 1.88, 30, Color(0.35, 0.42, 0.5), 4.0, true)
		var a := -PI * 0.5 + clampf(ln, -1.2, 1.2)
		draw_line(c0, c0 + Vector2(cos(a), sin(a)) * h * 0.40, Color(0.15, 0.75, 1.0), 7.0, true)
		draw_string(f, Vector2(20, h * 0.60), Loc.f("%d°", int(absf(rad_to_deg(ln)))), HORIZONTAL_ALIGNMENT_CENTER, 160, int(h * 0.17), Color(0.85, 0.95, 1.0))
		draw_string(f, Vector2(326, h * 0.95), Loc.t(lap if lap != "" else ("TC" if b.tc_active else ("ABS" if b.abs_active else ""))), HORIZONTAL_ALIGNMENT_CENTER, 176, int(h * 0.12), Color(1, 0.7, 0.1))


## Un solo reloj, con la marcha dentro
class OneDial extends DialPanel:
	func _draw() -> void:
		if b == null or b.spec == null: return
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
		_dial(Vector2(128, 128), ceilf(b.spec.v_max * 1.08 / 20.0) * 20.0, 20.0, 2, absf(b.speed) * 3.6, "km/h", 0.0, 1.0)
		draw_string(ThemeDB.fallback_font, Vector2(98, 218), b.gear_label(), HORIZONTAL_ALIGNMENT_CENTER, 60, 30, Color(0.92, 0.90, 0.82))


## La textura se dibuja al tamaño que ocupa de verdad en la ventana, para que los números salgan nítidos.
func _fit() -> void:
	var w := clampi(int(DisplayServer.window_get_size().x * 0.18), 200, 640)
	if vp.size.x != w: vp.size = Vector2i(w, roundi(w * _aspect))


func _process(dt: float) -> void:
	_acc += dt
	if _acc > 0.033:
		_acc = 0.0
		_fit()
		panel.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
