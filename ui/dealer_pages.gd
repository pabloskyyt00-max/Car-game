class_name DealerPages
extends RefCounted
## Concesionario: catálogo con filtros, ficha técnica, comparador, prueba y compra.
const SORTS := ["Precio: menor a mayor", "Precio: mayor a menor", "Índice de rendimiento", "Potencia", "Relación peso/potencia", "Marca"]
## Familias del catálogo para el filtro: agrupan las categorías de las fichas
const FAMILIES := {
	"Urbanos y compactos": ["Utilitario", "Kei", "Compacto deportivo"],
	"Berlinas y familiares": ["Berlina", "Berlina deportiva", "Superberlina", "Familiar", "Familiar deportivo", "Monovolumen", "Lujo", "Servicio público"],
	"Eléctricos": ["Eléctrico"],
	"Deportivos": ["Deportivo", "Coupé deportivo", "Deportivo japonés", "Descapotable", "Roadster", "Homologación"],
	"Gran turismo": ["Gran turismo"],
	"Superdeportivos": ["Superdeportivo", "Hiperdeportivo"],
	"Clásicos": ["Clásico", "Clásico familiar", "Clásico de lujo", "Clásico de preguerra", "Clásico de carreras", "Hot rod"],
	"Muscle cars": ["Muscle car"],
	"Todoterrenos y SUV": ["SUV", "SUV deportivo", "SUV de lujo", "Todoterreno", "Buggy"],
	"Pick-ups, furgonetas y camiones": ["Pick-up", "Pick-up deportiva", "Furgoneta", "Camión de raid"],
	"Rally": ["Rally", "Rallycross"],
	"Competición": ["Turismo de carreras", "GT3", "GT de carreras", "Stock car", "Time attack", "Drift", "Prototipo", "Prototipo de montaña", "Monoplaza", "Monoplaza clásico"],
	"Circuito": ["Track day", "Ligero de circuito"],
}
const BIKE_FAMILIES := {
	"Deportivas y naked": ["Moto superdeportiva", "Moto naked"],
	"Eléctricas": ["Moto eléctrica"],
	"Viaje y custom": ["Moto trail", "Moto de turismo", "Moto custom"],
	"Clásicas": ["Moto clásica"],
	"Campo y supermoto": ["Moto de campo", "Supermoto"],
	"Scooters": ["Scooter"],
	"De carreras": ["Moto de carreras"],
}
const NO_FILTER := {"brand": "", "cat": "", "cls": "", "drive": "", "price": 0, "cv": 0, "afford": false}
static var _cat: Array[VehicleSpec] = []
static var _bikes: Array[VehicleSpec] = []
var bikes := false           ## qué se está mirando: coches o motos
var m: Control
var sel := ""
var flt := NO_FILTER.duplicate()
var sort := 0
var cmp := ["", "", ""]
var paint := 0


func _init(main: Control) -> void:
	m = main


## Catálogo completo, leído una sola vez
static func catalogue() -> Array[VehicleSpec]:
	if _cat.is_empty():
		for id in VehicleSpec.list_ids(): _cat.append(VehicleSpec.load_id(id))
		_cat.sort_custom(func(a: VehicleSpec, b: VehicleSpec) -> bool: return a.price < b.price)
	return _cat


static func bike_catalogue() -> Array[VehicleSpec]:
	if _bikes.is_empty():
		for id in VehicleSpec.list_bikes(): _bikes.append(VehicleSpec.load_id(id))
		_bikes.sort_custom(func(a: VehicleSpec, b: VehicleSpec) -> bool: return a.price < b.price)
	return _bikes


static func spec(id: String) -> VehicleSpec:
	for s in catalogue(): if s.id == id: return s
	for s in bike_catalogue(): if s.id == id: return s
	return null


## Lo que hay en la sala que se está mirando
func shelf() -> Array[VehicleSpec]: return bike_catalogue() if bikes else catalogue()
func families() -> Dictionary: return BIKE_FAMILIES if bikes else FAMILIES


## Las dos pestañas de arriba: coches y motos. La usa también la lista de coches prestados
func hall_tabs(v: Container) -> void:
	var hall := HBoxContainer.new()
	v.add_child(hall)
	hall.set_meta("tabs", 1 if bikes else 0)
	for i in 2:
		var hb := Kit.button([Loc.f("Coches · %d", catalogue().size()), Loc.f("Motos · %d", bike_catalogue().size())][i], _hall.bind(i == 1), 24, bikes == (i == 1))
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		hall.add_child(hb)


## Pasa de la sala de coches a la de motos y al revés
func _hall(x: bool) -> void:
	if x == bikes: return
	bikes = x
	flt = NO_FILTER.duplicate()
	cmp = ["", "", ""]
	m._rebuild()


func filtered() -> Array:
	var l := shelf().filter(func(s: VehicleSpec) -> bool:
		return (flt.brand == "" or s.manufacturer == flt.brand) and (flt.cat == "" or s.category in families()[flt.cat]) and (flt.cls == "" or VehicleSpec.class_of(s.index) == flt.cls) \
			and (flt.drive == "" or s.drivetrain == flt.drive) and (int(flt.price) == 0 or s.price <= int(flt.price)) and s.peak_power().x >= float(flt.cv) and (not flt.afford or s.price <= Career.money()))
	l.sort_custom([func(a: VehicleSpec, b: VehicleSpec) -> bool: return a.price < b.price,
		func(a: VehicleSpec, b: VehicleSpec) -> bool: return a.price > b.price,
		func(a: VehicleSpec, b: VehicleSpec) -> bool: return a.index > b.index,
		func(a: VehicleSpec, b: VehicleSpec) -> bool: return a.peak_power().x > b.peak_power().x,
		func(a: VehicleSpec, b: VehicleSpec) -> bool: return a.power_to_weight() > b.power_to_weight(),
		func(a: VehicleSpec, b: VehicleSpec) -> bool: return a.display_name() < b.display_name()][sort])
	return l


func active_filters() -> int:
	var n := 0
	for k in NO_FILTER: if flt[k] != NO_FILTER[k]: n += 1
	return n


# --- Catálogo --------------------------------------------------------------------------------------
## Entrar directamente en una de las dos salas
func page_hall(x: bool) -> void:
	if x != bikes:
		bikes = x
		flt = NO_FILTER.duplicate()
		cmp = ["", "", ""]
	m.stack[-1] = page_dealer      # a partir de aquí se cambia de sala con las pestañas
	page_dealer()


func page_dealer() -> void:
	var v: VBoxContainer = m._panel(600, "Concesionario", "")
	hall_tabs(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var nf := active_filters()
	var fb := Kit.button(Loc.f("Filtros%s", (Loc.f(" (%d)", nf) if nf else "")), m.go.bind(page_filters), 24, nf > 0)
	fb.custom_minimum_size.x = 170
	h.add_child(fb)
	var so := Kit.option(SORTS, sort, func(i: int) -> void:
		sort = i
		m._rebuild())
	so.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(so)
	var l := filtered()
	var c: VBoxContainer = m._scroll(v)
	if l.is_empty():
		c.add_child(Kit.flow(Kit.label("Nada cumple esos filtros.", 24, Kit.DIM)))
		c.add_child(Kit.button("Quitar filtros", _clear, 25))
	elif not l.any(func(s: VehicleSpec) -> bool: return s.id == sel):
		sel = l[0].id
	var rows := {}
	var strip: VBoxContainer = m._strip(600, 300) if l.size() else null
	for s: VehicleSpec in l:
		var lb := Kit.list_button(s.id == sel, func() -> void:
			sel = s.id
			for k in rows: Kit.mark(rows[k], k == sel)
			_strip_fill(strip))
		rows[s.id] = lb[0]
		_row(lb[1], s, Career.fmt(s.price), Kit.TXT if s.price <= Career.money() else Kit.DIM, "En tu garaje" if Career.owns(s.id) else "")
		c.add_child(lb[0])
	v.add_child(Kit.button("Volver", m.back))
	if strip: _strip_fill(strip)


## Contenido común de las listas de coches
static func _row(h: HBoxContainer, s: VehicleSpec, right: String, col: Color, extra := "", index := 0) -> void:
	var a := VBoxContainer.new()
	a.add_theme_constant_override("separation", 0)
	a.alignment = BoxContainer.ALIGNMENT_CENTER
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := Kit.label(s.display_name(), 25, Kit.TXT, "Bold")
	nm.clip_text = true
	a.add_child(nm)
	var su := Kit.label("%s%s" % [s.category, "  ·  " + extra if extra != "" else ""], 18, Kit.DIM)
	su.clip_text = true
	a.add_child(su)
	h.add_child(a)
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 3)
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bd := Kit.badge(index if index > 0 else s.index, 18)
	bd.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.add_child(bd)
	var pr := Kit.label(right, 21, col, "Bold")
	pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_child(pr)
	h.add_child(b)


static func bars(s: VehicleSpec) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 10)
	g.add_child(Kit.bar("Velocidad máxima", Loc.f("%d km/h", roundi(s.v_max)), (s.v_max - 120.0) / 240.0))
	g.add_child(Kit.bar("0-100 km/h", Loc.f("%.1f s", s.t_0_100), 1.0 - (s.t_0_100 - 2.5) / 9.5))
	g.add_child(Kit.bar("Frenada 100-0", Loc.f("%d m", roundi(s.brake_100)), 1.0 - (s.brake_100 - 25.0) / 27.0))
	g.add_child(Kit.bar("Agarre en curva", Loc.f("%.2f g", s.lat_g), (s.lat_g - 0.65) / 1.0))
	return g


func _strip_fill(v: VBoxContainer) -> void:
	for x in v.get_children():
		v.remove_child(x)
		x.queue_free()
	var s := spec(sel)
	m.show3d.show_car(sel, s.default_paint)
	var h := HBoxContainer.new()
	v.add_child(h)
	var nm := Kit.label(s.display_name(), 34, Kit.TXT, "Black")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	h.add_child(nm)
	h.add_child(Kit.badge(s.index, 24))
	v.add_child(bars(s))
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 10)
	v.add_child(b)
	for q in [Kit.button("Comprar", m.go.bind(page_buy.bind(sel)), 25, true), Kit.button("Probar", test_drive.bind(sel), 25), Kit.button("Ficha", m.go.bind(page_car.bind(sel)), 25), Kit.button("Comparar", func() -> void:
			_seed_compare(sel)
			m.go(page_compare), 25)]:
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(q)


# --- Filtros ------------------------------------------------------------------------------------------
func _clear() -> void:
	flt = NO_FILTER.duplicate()
	m._rebuild()


func page_filters() -> void:
	var v: VBoxContainer = m._panel(680, "Filtros")
	var c: VBoxContainer = m._scroll(v)
	var go_b := Kit.button("", m.back, 28, true)
	var upd := func() -> void: go_b.text = Loc.f("Ver %d de %d %s", [filtered().size(), shelf().size(), "motos" if bikes else "coches"])
	var pick := func(t: String, key: String, vals: Array, names: Array) -> void:
		c.add_child(Kit.row(t, Kit.option(["Todas"] + names, vals.find(flt[key]) + 1, func(i: int) -> void:
			flt[key] = vals[i - 1] if i > 0 else ""
			upd.call())))
	var uniq := func(f: Callable) -> Array:
		var d := {}
		for s in shelf(): d[f.call(s)] = true
		var k := d.keys()
		k.sort()
		return k
	var br: Array = uniq.call(func(s: VehicleSpec) -> String: return s.manufacturer)
	pick.call("Marca", "brand", br, br)
	pick.call("Tipo", "cat", families().keys(), families().keys())
	pick.call("Clase", "cls", Career.CLASSES, Career.CLASSES)
	if not bikes: pick.call("Tracción", "drive", ["FWD", "RWD", "AWD"], ["Delantera", "Trasera", "Total"])
	var top: int = shelf().map(func(s: VehicleSpec) -> int: return s.price).max()
	c.add_child(Kit.row("Precio máximo", Kit.slider(float(flt.price) if int(flt.price) > 0 else float(top), 10000, top, 5000, func(x: float) -> String: return "Todos" if x >= top - 4999 else Loc.f("%d mil", int(x / 1000.0)), func(x: float) -> void:
		flt.price = 0 if x >= top - 4999 else int(x)
		upd.call(), 280)))
	c.add_child(Kit.row("Potencia mínima", Kit.slider(float(flt.cv), 0, 800, 25, func(x: float) -> String: return "Todas" if x < 1.0 else Loc.f("%d CV", int(x)), func(x: float) -> void:
		flt.cv = int(x)
		upd.call(), 280)))
	c.add_child(Kit.row("Solo los que puedo pagar", Kit.toggle(bool(flt.afford), func(x: bool) -> void:
		flt.afford = x
		upd.call())))
	c.add_child(Kit.button("Quitar filtros", _clear, 25))
	upd.call()
	v.add_child(go_b)


# --- Ficha técnica --------------------------------------------------------------------------------------
static func drive_name(d: String) -> String:
	return {"FWD": "Delantera", "RWD": "Trasera", "AWD": "Total"}[d]


## Datos técnicos de un coche. Con «mine» usa el del garaje tal y como está montado.
func page_car(id: String, uid := 0) -> void:
	var mine := Career.car(uid)
	var s := Career.spec_of(mine) if not mine.is_empty() else VehicleSpec.load_id(id)
	m.show3d.show_car(id, Look.of_car(mine) if not mine.is_empty() else s.default_paint)
	var v: VBoxContainer = m._panel(620, s.display_name(), Loc.f("%s · %d", [s.category, s.year]), true)
	var c: VBoxContainer = m._scroll(v)
	c.add_child(Kit.badge(Perf.index(s, m.track_ref) if uid else s.index, 26))
	c.add_child(Kit.flow(Kit.label(s.description, 22)))
	c.add_child(PowerGraph.new(s))
	var pp := s.peak_power()
	var pt := s.peak_torque()
	if s.swapped != "": m._fact(c, "Motor cambiado", Engines.name_of(s.swapped))
	for q in [["Motor", s.tech.engine], ["Alimentación", s.tech.aspiration], ["Situación", s.tech.position], ["Potencia", Loc.f("%d CV a %d rpm", [roundi(pp.x), roundi(pp.y)])], ["Par máximo", Loc.f("%d Nm a %d rpm", [roundi(pt.x), roundi(pt.y)])],
		["Corte de encendido", Loc.f("%d rpm", roundi(s.limiter))], ["Peso", Loc.f("%d kg", roundi(s.weight()))], ["Peso / potencia", Loc.f("%.2f kg/CV", (s.weight() / pp.x))], ["Reparto de pesos", Loc.f("%d / %d", [roundi(s.weight_front * 100), 100 - roundi(s.weight_front * 100)])],
		["Tracción", drive_name(s.drivetrain)], ["Cambio", s.tech.gearbox], ["Neumáticos", s.compound], ["Longitud", Loc.f("%.2f m", s.dimensions.z)], ["Carga a 200 km/h", Loc.f("%d kg", roundi(0.6125 * 3086.0 * (s.cla_front + s.cla_rear) / 9.81))],
		["0-100 km/h", Loc.f("%.1f s", s.t_0_100)], ["0-200 km/h", Loc.f("%.1f s", s.t_0_200) if s.t_0_200 > 0.0 else "no llega"], ["Velocidad máxima", Loc.f("%d km/h", roundi(s.v_max))], ["Frenada 100-0", Loc.f("%.1f m", s.brake_100)], ["Agarre en curva", Loc.f("%.2f g", s.lat_g)]]:
		m._fact(c, q[0], q[1])
	c.add_child(Kit.flow(Kit.label("Prestaciones medidas en el banco de pruebas del juego, tal y como sale de fábrica.", 18, Kit.DIM)))
	if uid == 0:
		m._fact(v, "Precio", Career.fmt(s.price))
		var h := HBoxContainer.new()
		v.add_child(h)
		for b in [Kit.button("Comprar", m.go.bind(page_buy.bind(id)), 26, true), Kit.button("Probar", test_drive.bind(id), 26)]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(b)
	v.add_child(Kit.button("Volver", m.back))


# --- Comparador ------------------------------------------------------------------------------------------
func _seed_compare(id: String) -> void:
	cmp[0] = id
	if VehicleSpec.is_bike(id) != bikes: bikes = not bikes
	var cur: String = Career.current().get("id", "")
	if cur != "" and VehicleSpec.is_bike(cur) != bikes: cur = ""
	if cmp[1] == "" or cmp[1] == id: cmp[1] = cur if cur != "" and cur != id else shelf().filter(func(s: VehicleSpec) -> bool: return s.id != id)[0].id


func page_compare() -> void:
	if cmp[0] == "": _seed_compare(shelf()[0].id)
	var v: VBoxContainer = m._panel(minf(1240.0, m.size.x - 2.0 * m.margin()), "Comparador")
	var ids := shelf().map(func(s: VehicleSpec) -> String: return s.id)
	var names := shelf().map(func(s: VehicleSpec) -> String: return s.model)
	var h := HBoxContainer.new()
	v.add_child(h)
	var lw := 250.0
	var cw: float = (minf(1240.0, m.size.x - 2.0 * m.margin()) - 74.0 - lw - 48.0) / 3.0
	var sp0 := Control.new()
	sp0.custom_minimum_size.x = lw
	h.add_child(sp0)
	for i in 3:
		var o := Kit.option((["Ninguno"] if i == 2 else []) + names, ids.find(cmp[i]) + (1 if i == 2 else 0), func(k: int) -> void:
			cmp[i] = ids[k] if i < 2 else (ids[k - 1] if k > 0 else "")
			m._rebuild(), cw)
		o.clip_text = true
		h.add_child(o)
	var l: Array = cmp.map(func(id: String) -> VehicleSpec: return spec(id))
	var c: VBoxContainer = m._scroll(v)
	# etiqueta, valor numérico, texto, +1 si más es mejor, -1 si menos es mejor, 0 si no se compara
	var bg := false
	for q in [
		["Precio", func(s: VehicleSpec) -> float: return s.price, func(s: VehicleSpec) -> String: return Career.fmt(s.price), -1],
		["Clase e índice", func(s: VehicleSpec) -> float: return s.index, func(s: VehicleSpec) -> String: return Loc.f("%s %d", [VehicleSpec.class_of(s.index), s.index]), 1],
		["Potencia", func(s: VehicleSpec) -> float: return s.peak_power().x, func(s: VehicleSpec) -> String: return Loc.f("%d CV", roundi(s.peak_power().x)), 1],
		["Par máximo", func(s: VehicleSpec) -> float: return s.peak_torque().x, func(s: VehicleSpec) -> String: return Loc.f("%d Nm", roundi(s.peak_torque().x)), 1],
		["Peso", func(s: VehicleSpec) -> float: return s.weight(), func(s: VehicleSpec) -> String: return Loc.f("%d kg", roundi(s.weight())), -1],
		["Peso / potencia", func(s: VehicleSpec) -> float: return s.weight() / s.peak_power().x, func(s: VehicleSpec) -> String: return Loc.f("%.2f kg/CV", (s.weight() / s.peak_power().x)), -1],
		["0-100 km/h", func(s: VehicleSpec) -> float: return s.t_0_100, func(s: VehicleSpec) -> String: return Loc.f("%.1f s", s.t_0_100), -1],
		["0-200 km/h", func(s: VehicleSpec) -> float: return s.t_0_200 if s.t_0_200 > 0.0 else 999.0, func(s: VehicleSpec) -> String: return Loc.f("%.1f s", s.t_0_200) if s.t_0_200 > 0.0 else "no llega", -1],
		["Velocidad máxima", func(s: VehicleSpec) -> float: return s.v_max, func(s: VehicleSpec) -> String: return Loc.f("%d km/h", roundi(s.v_max)), 1],
		["Frenada 100-0", func(s: VehicleSpec) -> float: return s.brake_100, func(s: VehicleSpec) -> String: return Loc.f("%.1f m", s.brake_100), -1],
		["Agarre en curva", func(s: VehicleSpec) -> float: return s.lat_g, func(s: VehicleSpec) -> String: return Loc.f("%.2f g", s.lat_g), 1],
		["Vuelta de referencia", func(s: VehicleSpec) -> float: return float(s.raw.measured.lap), func(s: VehicleSpec) -> String: return LapTimer.fmt(float(s.raw.measured.lap)), -1],
		["Tracción", Callable(), func(s: VehicleSpec) -> String: return drive_name(s.drivetrain), 0],
		["Motor", Callable(), func(s: VehicleSpec) -> String: return s.tech.engine, 0],
		["Situación", Callable(), func(s: VehicleSpec) -> String: return s.tech.position, 0],
		["Neumáticos de serie", Callable(), func(s: VehicleSpec) -> String: return s.stock_compound, 0],
		["Año", Callable(), func(s: VehicleSpec) -> String: return str(s.year), 0],
	]:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Kit.box(Color(1, 1, 1, 0.045 if bg else 0.0), 4, Color(0, 0, 0, 0), 6))
		bg = not bg
		c.add_child(p)
		var r := HBoxContainer.new()
		p.add_child(r)
		var a := Kit.label(q[0], 22, Kit.DIM)
		a.custom_minimum_size.x = lw - 6.0
		r.add_child(a)
		var best := INF
		if int(q[3]) != 0:
			for s: VehicleSpec in l: if s: best = minf(best, -int(q[3]) * float(q[1].call(s)))
		for s: VehicleSpec in l:
			var t := Kit.label(q[2].call(s) if s else "", 23, Kit.TXT, "Bold")
			if s and int(q[3]) != 0 and is_equal_approx(-int(q[3]) * float(q[1].call(s)), best): t.add_theme_color_override("font_color", Kit.OK)
			t.custom_minimum_size.x = cw
			t.clip_text = true
			r.add_child(t)
	v.add_child(Kit.button("Volver", m.back))


# --- Prueba y compra ------------------------------------------------------------------------------------------
func test_drive(id: String) -> void:
	m.trial_from = id
	var cfg := Game.default_config()
	cfg.merge({"mode": RaceSession.Mode.TIME_TRIAL, "vehicle": id, "look": Look.of(spec(id).default_paint), "uid": 0, "trial": true, "weather": 0, "hour": 12.0}, true)
	m.start(cfg)


func page_buy(id: String) -> void:
	var s := spec(id)
	paint = s.default_paint if Career.paint_surcharge(s.default_paint) == 0 else _plain_near(s.default_paint)
	m.show3d.show_car(id, paint)
	var v: VBoxContainer = m._panel(620, s.display_name(), "" if Kit.big() else "Elige el color. Los lisos van incluidos en el precio.", true)
	var c: VBoxContainer = m._scroll(v)
	var box := VBoxContainer.new()
	m.swatches(c, paint, func(i: int) -> String: return "incluido" if Career.paint_surcharge(i) == 0 else "+" + Career.fmt(Career.paint_surcharge(i)), func(i: int) -> void:
		paint = i
		m.show3d.visual.set_look(Look.of(i))
		_buy_total(box, s))
	v.add_child(box)
	_buy_total(box, s)
	if not Kit.big(): v.add_child(Kit.button("Volver", m.back))


## Color liso más parecido al de catálogo, para no ofrecer de entrada un extra que se paga
static func _plain_near(i: int) -> int:
	var c: Color = CarVisual.PAINTS[i][1]
	var best := 0
	var d := INF
	for k in CarVisual.PAINTS.size():
		if Career.paint_surcharge(k) > 0: continue
		var q: Color = CarVisual.PAINTS[k][1]
		var e := absf(angle_difference(c.h * TAU, q.h * TAU)) * c.s + absf(c.s - q.s) + absf(c.v - q.v)
		if e < d:
			d = e
			best = k
	return best


func _buy_total(v: VBoxContainer, s: VehicleSpec) -> void:
	for x in v.get_children():
		v.remove_child(x)
		x.queue_free()
	var ex := Career.paint_surcharge(paint)
	var tot := s.price + ex
	m._fact(v, "Coche", Career.fmt(s.price))
	m._fact(v, "Pintura", Career.fmt(ex) if ex > 0 else "Incluida")
	if not Kit.big(): m._fact(v, "Tu saldo", Career.fmt(Career.money()))
	if Career.money() >= tot: m._fact(v, "Te quedaría", Career.fmt(Career.money() - tot), Kit.OK)
	var why := Career.cannot_buy(s.id, ex)
	var h: BoxContainer = m.foot(v, m.back)
	h.add_child(Kit.expand(Kit.guarded(Loc.f("Comprar por %s", Career.fmt(tot)), why, buy.bind(s.id))))
	if why == "Garaje lleno": h.add_child(Kit.button("Ir al garaje", func() -> void:
		m.stack = [m.page_home, m.garage.page_garage]
		m._rebuild(), 25))


func buy(id: String) -> void:
	var u := Career.buy(id, paint)
	if u == 0: return
	Kit.sound("light_go")
	m.garage.sel = u
	m.stack = [m.page_home, m.garage.page_garage]
	m._rebuild()
	m.toast(Loc.f("%s ya es tuyo", spec(id).display_name()))
