extends Node
## Unifica teclado, mando, volante, pantalla táctil e inclinación en un único DriverInput.
## Las teclas y los botones se pueden cambiar: lo elegido se guarda en los ajustes (bind_keys y bind_pad).

signal camera_pressed
signal pause_pressed
signal reset_pressed
signal lights_pressed
signal map_pressed
signal photo_pressed
signal exit_pressed                              ## bajar del coche o subir a él
signal horn_pressed
signal radio_pressed
signal device_changed(kind: String)              ## "teclado", "mando" o "tactil"
signal pad_plugged(name: String, on: bool)

var touch := {"active": false, "steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "nitro": false, "walk": Vector2.ZERO, "look": Vector2.ZERO, "run": false}
var look_back := false
var look := Vector2.ZERO                         ## palanca derecha: mirar alrededor mientras se conduce
var last_device := "teclado"
var capture := Callable()                        ## mientras se asigna un botón, todo lo que se pulse va aquí
var _rest := {}                                  ## posición de reposo de cada eje al empezar a asignar
var _seen_look := 0.0

## acción, nombre, teclas, mando
const ACTIONS := [
	["gas", "Acelerar", [KEY_W, KEY_UP], ["a", JOY_AXIS_TRIGGER_RIGHT, 0.0, 1.0]],
	["freno", "Frenar y marcha atrás", [KEY_S, KEY_DOWN], ["a", JOY_AXIS_TRIGGER_LEFT, 0.0, 1.0]],
	["izq", "Girar a la izquierda", [KEY_A, KEY_LEFT], ["a", JOY_AXIS_LEFT_X, 0.0, -1.0]],
	["der", "Girar a la derecha", [KEY_D, KEY_RIGHT], ["a", JOY_AXIS_LEFT_X, 0.0, 1.0]],
	["freno_mano", "Freno de mano", [KEY_SPACE], ["b", JOY_BUTTON_B]],
	["nitro", "Nitro / caballito en moto", [KEY_N, KEY_TAB], ["b", JOY_BUTTON_RIGHT_SHOULDER]],
	["subir_marcha", "Subir marcha", [KEY_E, KEY_SHIFT], ["b", JOY_BUTTON_A]],
	["bajar_marcha", "Bajar marcha", [KEY_Q, KEY_CTRL], ["b", JOY_BUTTON_X]],
	["camara", "Cambiar de cámara", [KEY_C], ["b", JOY_BUTTON_Y]],
	["mirar_atras", "Mirar atrás", [KEY_V], ["b", JOY_BUTTON_LEFT_SHOULDER]],
	["recolocar", "Volver a la pista", [KEY_R], ["b", JOY_BUTTON_BACK]],
	["luces", "Luces", [KEY_L], ["b", JOY_BUTTON_DPAD_UP]],
	["mapa", "Mapa (mundo abierto)", [KEY_M], ["b", JOY_BUTTON_DPAD_DOWN]],
	["foto", "Modo foto", [KEY_F], ["b", JOY_BUTTON_DPAD_RIGHT]],
	["bajar", "Bajar del coche y subir", [KEY_G], ["b", JOY_BUTTON_DPAD_LEFT]],
	["claxon", "Claxon", [KEY_H], ["b", JOY_BUTTON_RIGHT_STICK]],
	["radio", "Radio: otra emisora", [KEY_T], ["b", JOY_BUTTON_LEFT_STICK]],
	["pausa", "Pausa", [KEY_ESCAPE, KEY_P], ["b", JOY_BUTTON_START]],
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Los menús con mando los lleva PadNav, con repetición al mantener: el motor no debe moverlos por su cuenta.
	for a in ["ui_accept", "ui_cancel", "ui_select", "ui_left", "ui_right", "ui_up", "ui_down"]:
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion: InputMap.action_erase_event(a, e)
	bind()
	Input.joy_connection_changed.connect(func(d: int, on: bool) -> void:
		_browser_ids = {}
		if not on and Input.get_connected_joypads().is_empty() and last_device == "mando": _device("teclado")
		pad_plugged.emit(nice_name(d) if on else "", on))


static func def_of(a: String) -> Array:
	for q in ACTIONS: if q[0] == a: return q
	return []


static func keys_of(a: String) -> Array:
	var own: Dictionary = Settings.data.bind_keys
	return own[a].map(func(k: Variant) -> int: return int(k)) if own.has(a) else def_of(a)[2]


## ["b", botón] o ["a", eje, reposo, a fondo]
static func pad_of(a: String) -> Array:
	var own: Dictionary = Settings.data.bind_pad
	return own[a] if own.has(a) else def_of(a)[3]


## Un eje corriente (palanca o gatillo de mando) lo atiende el motor; los pedales de un volante, que en reposo no marcan cero, se leen a mano
static func _plain(b: Array) -> bool:
	return b[0] == "b" or absf(float(b[2])) < 0.3


func bind() -> void:
	for q in ACTIONS:
		var a: String = q[0]
		if InputMap.has_action(a): InputMap.action_erase_events(a)
		else: InputMap.add_action(a, 0.1)
		for k in keys_of(a):
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		var b := pad_of(a)
		if b[0] == "b":
			var e := InputEventJoypadButton.new()
			e.button_index = int(b[1]) as JoyButton
			e.device = -1
			InputMap.action_add_event(a, e)
		elif _plain(b):
			var e := InputEventJoypadMotion.new()
			e.axis = int(b[1]) as JoyAxis
			e.axis_value = signf(float(b[3]))
			e.device = -1
			InputMap.action_add_event(a, e)


## Asigna una tecla o un botón. Si ya lo usaba otra acción, se los cambian.
func assign(a: String, kind: String, v: Variant) -> String:
	var own: Dictionary = Settings.data["bind_" + kind].duplicate(true)
	var swapped := ""
	if kind == "keys":
		var old := keys_of(a)
		for q in ACTIONS:
			if q[0] == a: continue
			var ks := keys_of(q[0]).duplicate()
			if not int(v) in ks: continue
			swapped = q[1]
			ks.erase(int(v))
			if ks.is_empty() and old.size() > 0: ks = [old[0]]
			own[q[0]] = ks
		own[a] = [int(v)]
	else:
		for q in ACTIONS:
			if q[0] != a and same(pad_of(q[0]), v):
				swapped = q[1]
				own[q[0]] = pad_of(a)
		own[a] = v
	Settings.setv("bind_" + kind, own)
	bind()
	return swapped


static func same(x: Array, y: Array) -> bool:
	if x[0] != y[0] or int(x[1]) != int(y[1]): return false
	return x[0] == "b" or signf(float(x[3]) - float(x[2])) == signf(float(y[3]) - float(y[2]))


func restore() -> void:
	Settings.data.bind_keys = {}
	Settings.setv("bind_pad", {})
	bind()


# --- Quién está jugando y con qué ----------------------------------------------------------------
func pads() -> Array:
	var l := Input.get_connected_joypads()
	return l if l.size() else [0]


var _browser_ids := {}
func pad_name(d := -1) -> String:
	if d < 0: d = pads()[0]
	if Settings.is_web():      # el motor llama a todos «Standard Gamepad»; el navegador sabe cuál es
		if not _browser_ids.has(d):
			var v: Variant = JavaScriptBridge.eval("(()=>{const g=navigator.getGamepads?navigator.getGamepads()[%d]:null;return g?g.id:''})()" % d)
			_browser_ids[d] = String(v) if v is String else ""
		if _browser_ids[d] != "": return _browser_ids[d]
	return Input.get_joy_name(d)


func nice_name(d := -1) -> String:
	var n := pad_name(d)
	if "(" in n: n = n.get_slice("(", 0)
	n = n.strip_edges()
	return n if n != "" and not n.to_lower().begins_with("standard gamepad") else {"xbox": "Mando", "ps": "Mando de PlayStation", "nin": "Mando de Nintendo"}[family(d)]


## Familia de símbolos: "xbox", "ps" o "nin"
func family(d := -1) -> String:
	var want := int(Settings.data.pad_icons)
	if want > 0: return ["xbox", "ps", "nin"][want - 1]
	var n := pad_name(d).to_lower()
	for k in ["ps3", "ps4", "ps5", "dualshock", "dualsense", "playstation", "sony", "054c"]: if k in n: return "ps"
	for k in ["nintendo", "switch", "joy-con", "pro controller", "057e"]: if k in n: return "nin"
	return "xbox"


func _device(k: String) -> void:
	if last_device == k: return
	last_device = k
	device_changed.emit(k)


func _input(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton or (ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.35 and not _resting(ev)): _device("mando")
	elif ev is InputEventScreenTouch: _device("tactil")
	elif ev is InputEventKey or (ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION): _device("teclado")
	if capture.is_valid() and _captured(ev): get_viewport().set_input_as_handled()


## Los pedales de muchos volantes descansan en un extremo: eso no es que alguien los esté pisando
func _resting(ev: InputEventJoypadMotion) -> bool:
	for a in ["gas", "freno"]:
		var b := pad_of(a)
		if b[0] == "a" and int(b[1]) == ev.axis and absf(float(b[2]) - ev.axis_value) < 0.25: return true
	return false


# --- Asignar -------------------------------------------------------------------------------------
## cb recibe ("keys", tecla), ("pad", asignación) o ("", null) si se cancela con Escape
func listen(cb: Callable) -> void:
	_rest = {}
	for ax in 8: _rest[ax] = Input.get_joy_axis(pads()[0], ax as JoyAxis)
	capture = cb


func _captured(ev: InputEvent) -> bool:
	var got := []
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		got = ["", null] if k == KEY_ESCAPE else ["keys", k]
	elif ev is InputEventJoypadButton and ev.pressed: got = ["pad", ["b", ev.button_index]]
	elif ev is InputEventJoypadMotion:
		var r: float = _rest.get(ev.axis, 0.0)
		if absf(ev.axis_value - r) < 0.6: return true
		var rest := 0.0 if absf(r) < 0.3 else signf(r)
		got = ["pad", ["a", ev.axis, rest, signf(ev.axis_value - r)]]
	if got.is_empty(): return ev is InputEventKey or ev is InputEventJoypadButton
	var cb := capture
	capture = Callable()
	cb.call_deferred(got[0], got[1])
	return true


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_echo(): return
	if ev.is_action_pressed("camara"): camera_pressed.emit()
	elif ev.is_action_pressed("pausa"): pause_pressed.emit()
	elif ev.is_action_pressed("recolocar"): reset_pressed.emit()
	elif ev.is_action_pressed("luces"): lights_pressed.emit()
	elif ev.is_action_pressed("mapa"): map_pressed.emit()
	elif ev.is_action_pressed("foto"): photo_pressed.emit()
	elif ev.is_action_pressed("bajar"): exit_pressed.emit()
	elif ev.is_action_pressed("claxon"): horn_pressed.emit()
	elif ev.is_action_pressed("radio"): radio_pressed.emit()


# --- Conducir -------------------------------------------------------------------------------------
## Fuerza de una acción, de 0 a 1
func strength(a: String) -> float:
	var v := Input.get_action_strength(a)
	var b := pad_of(a)
	if not _plain(b) and last_device == "mando":
		for d in pads(): v = maxf(v, clampf((Input.get_joy_axis(d, int(b[1]) as JoyAxis) - float(b[2])) / (float(b[3]) - float(b[2])), 0.0, 1.0))
	return v


static func dead(v: float, dz: float) -> float:
	return signf(v) * maxf(0.0, absf(v) - dz) / (1.0 - dz)


## Rellena la entrada del coche del jugador. Se llama en cada paso de físicas.
func fill(inp: DriverInput) -> void:
	inp.throttle = strength("gas")
	inp.brake = strength("freno")
	var pad := last_device == "mando"
	if pad:
		var td: float = Settings.data.trig_dead
		inp.throttle = dead(inp.throttle, td)
		inp.brake = dead(inp.brake, td)
	inp.handbrake = strength("freno_mano")
	inp.nitro = Input.is_action_pressed("nitro") or touch.active and touch.nitro
	look_back = Input.is_action_pressed("mirar_atras")
	if Input.is_action_just_pressed("subir_marcha"): inp.shift_up = true
	if Input.is_action_just_pressed("bajar_marcha"): inp.shift_down = true
	var dz: float = Settings.data.deadzone
	var s := strength("der") - strength("izq")
	inp.analog_steer = false
	look = Vector2.ZERO
	if pad:
		if Settings.data.steer_device == "wheel":
			inp.analog_steer = true
			s = clampf(s * float(Settings.data.steer_sens), -1.0, 1.0)
		else:
			s = signf(s) * pow(absf(dead(s, dz)), float(Settings.data.steer_curve)) * float(Settings.data.steer_sens)
		if Settings.data.pad_look:
			for d in pads():
				var l := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
				if l.length() > maxf(dz, 0.15) and l.length() > look.length(): look = l
	if touch.active:
		inp.throttle = maxf(inp.throttle, touch.throttle)
		inp.brake = maxf(inp.brake, touch.brake)
		inp.handbrake = maxf(inp.handbrake, touch.handbrake)
		var ts: float = touch.steer
		if Settings.data.touch_mode == "tilt" and last_device != "mando": ts = _tilt()
		if absf(ts) > absf(s):
			s = ts
			inp.analog_steer = Settings.data.touch_mode != "buttons"
	inp.steer = clampf(s, -1.0, 1.0)


func _tilt() -> float:
	var g := Input.get_gravity()
	if g.length_squared() < 1.0: g = Input.get_accelerometer()
	if g.length_squared() < 1.0: return 0.0
	# Giro del móvil sostenido en horizontal, como un volante.
	var roll := atan2(g.x, Vector2(g.y, g.z).length())
	return tilt_to_steer(roll, float(Settings.data.tilt_sens))


static func tilt_to_steer(roll: float, sens: float) -> float:
	var dead_ := deg_to_rad(1.5)
	var m := maxf(0.0, absf(roll) - dead_) / deg_to_rad(38.0) * sens
	return signf(roll) * clampf(pow(m, 1.15), 0.0, 1.0)


func rumble(weak: float, strong: float, time: float) -> void:
	var k: float = Settings.data.rumble
	if k <= 0.01: return
	if last_device == "mando":
		for j in Input.get_connected_joypads(): Input.start_joy_vibration(j, clampf(weak * k, 0, 1), clampf(strong * k, 0, 1), time)
	elif Settings.is_mobile() and strong > 0.4: Input.vibrate_handheld(int(time * 1000.0), clampf(strong * k, 0.0, 1.0))
