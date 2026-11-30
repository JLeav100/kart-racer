# Input: Xbox controllers plus two keyboard layouts for testing. Every device produces
# the same simple state, so the rest of the game never cares where input came from.
class_name InputDevices
extends RefCounted

const DEAD_ZONE := 0.15
const BUTTONS = ["left", "right", "up", "down", "gas", "brake", "drift", "item", "confirm", "back", "assist", "start"]

const KEYBOARD_LAYOUTS = [
	{id = "kb1", label = "Keyboard 1",
		left = [KEY_A], right = [KEY_D], up = [KEY_W], down = [KEY_S],
		gas = [KEY_W], brake = [KEY_S], drift = [KEY_SPACE, KEY_SHIFT], item = [KEY_E],
		confirm = [KEY_SPACE], back = [KEY_X], assist = [KEY_Q], start = [KEY_ESCAPE]},
	{id = "kb2", label = "Keyboard 2",
		left = [KEY_LEFT], right = [KEY_RIGHT], up = [KEY_UP], down = [KEY_DOWN],
		gas = [KEY_UP], brake = [KEY_DOWN], drift = [KEY_SLASH, KEY_CTRL], item = [KEY_PERIOD],
		confirm = [KEY_ENTER], back = [KEY_BACKSPACE], assist = [KEY_APOSTROPHE], start = [KEY_ESCAPE]},
]

var devices := {} # id -> {id, label, type, index, connected, cur, prev}
var fake := {}    # id -> state, for automated tests

static func empty_state() -> Dictionary:
	var s := {steer = 0.0, gas_amt = 0.0, brake_amt = 0.0, aim_y = 0.0}
	for b in BUTTONS: s[b] = false
	return s

func _store(id: String, label: String, type: String, index: int, state: Dictionary) -> void:
	var d = devices.get(id)
	if d == null:
		d = {id = id, label = label, type = type, index = index, connected = true, cur = empty_state(), prev = empty_state()}
		devices[id] = d
	d.prev = d.cur
	d.cur = state
	d.connected = true
	d.index = index

func poll() -> void:
	var focused := DisplayServer.window_is_focused() if DisplayServer.get_name() != "headless" else true
	for l in KEYBOARD_LAYOUTS:
		var s := empty_state()
		if focused:
			for b in BUTTONS:
				for code in l[b]:
					if Input.is_physical_key_pressed(code): s[b] = true
		s.steer = (1.0 if s.right else 0.0) - (1.0 if s.left else 0.0)
		s.gas_amt = 1.0 if s.gas else 0.0
		s.brake_amt = 1.0 if s.brake else 0.0
		# keyboards aim with the brake key: hold it while using an item to drop it behind
		s.aim_y = -1.0 if s.brake else 0.0
		_store(l.id, l.label, "keyboard", -1, s)

	var seen := {}
	for j in Input.get_connected_joypads():
		var id := "gp%d" % j
		seen[id] = true
		var ax := Input.get_joy_axis(j, JOY_AXIS_LEFT_X)
		ax = 0.0 if abs(ax) < DEAD_ZONE else (ax - sign(ax) * DEAD_ZONE) / (1.0 - DEAD_ZONE)
		var ay := Input.get_joy_axis(j, JOY_AXIS_LEFT_Y)
		var btn := func(b): return Input.is_joy_button_pressed(j, b)
		var s := empty_state()
		s.left = btn.call(JOY_BUTTON_DPAD_LEFT) or ax < -0.6
		s.right = btn.call(JOY_BUTTON_DPAD_RIGHT) or ax > 0.6
		s.up = btn.call(JOY_BUTTON_DPAD_UP) or ay < -0.6
		s.down = btn.call(JOY_BUTTON_DPAD_DOWN) or ay > 0.6
		s.aim_y = -ay if (abs(ay) > 0.7 and abs(ay) > abs(ax) * 1.2) else 0.0
		s.steer = clampf(ax + (1.0 if btn.call(JOY_BUTTON_DPAD_RIGHT) else 0.0) - (1.0 if btn.call(JOY_BUTTON_DPAD_LEFT) else 0.0), -1, 1)
		s.gas_amt = max(1.0 if btn.call(JOY_BUTTON_A) else 0.0, Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT))
		s.brake_amt = max(1.0 if btn.call(JOY_BUTTON_B) else 0.0, Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT))
		s.gas = s.gas_amt > 0.1
		s.brake = s.brake_amt > 0.1
		s.drift = btn.call(JOY_BUTTON_LEFT_SHOULDER) or btn.call(JOY_BUTTON_RIGHT_SHOULDER)
		s.item = btn.call(JOY_BUTTON_X)
		s.assist = btn.call(JOY_BUTTON_Y)
		s.confirm = btn.call(JOY_BUTTON_A)
		s.back = btn.call(JOY_BUTTON_B)
		s.start = btn.call(JOY_BUTTON_START)
		_store(id, "Controller %d" % (j + 1), "gamepad", j, s)
	for id in fake:
		seen[id] = true
		_store(id, "Test " + id, "gamepad", -1, fake[id].duplicate())
	for d in devices.values():
		if d.type == "gamepad" and not seen.has(d.id) and d.connected:
			d.connected = false
			d.prev = d.cur
			d.cur = empty_state()

# true when a controller that was connected has dropped out (battery, Bluetooth sleep)
func dropped(id: String) -> bool:
	var d = devices.get(id)
	return d != null and not d.connected

func ids() -> Array:
	var out := []
	for d in devices.values():
		if d.connected: out.append(d.id)
	return out

func state(id: String) -> Dictionary:
	var d = devices.get(id)
	return d.cur if d != null else empty_state()

func pressed(id: String, button: String) -> bool:
	var d = devices.get(id)
	return d != null and d.cur[button] and not d.prev[button]

func any_pressed(button: String):
	for d in devices.values():
		if d.cur[button] and not d.prev[button]: return d.id
	return null

func label(id: String) -> String:
	var d = devices.get(id)
	return d.label if d != null else ""

func rumble(id: String, strong := 0.5, weak := 0.5, ms := 120) -> void:
	var d = devices.get(id)
	if d == null or d.type != "gamepad" or d.index < 0: return
	Input.start_joy_vibration(d.index, weak, strong, ms / 1000.0)
