extends RefCounted
const KEYS = {
	KEY_UP: "up",
	KEY_DOWN: "down",
	KEY_LEFT: "left",
	KEY_RIGHT: "right",
	KEY_W: "up",
	KEY_S: "down",
	KEY_A: "left",
	KEY_D: "right",
	KEY_ENTER: "accept",
	KEY_KP_ENTER: "accept",
	KEY_SPACE: "accept",
	KEY_J: "accept",
	KEY_ESCAPE: "back",
	KEY_BACKSPACE: "back",
	KEY_K: "back",
	KEY_TAB: "next",
	KEY_Q: "prev",
	KEY_E: "end",
	KEY_P: "pause",
	KEY_R: "skill",
	KEY_F: "threat",
	KEY_H: "help",
	KEY_Z: "fast",
	KEY_M: "sound",
	KEY_V: "mixer",
	KEY_C: "audit",
	KEY_F11: "screen"
}
const BUTTONS = {
	JOY_BUTTON_DPAD_UP: "up",
	JOY_BUTTON_DPAD_DOWN: "down",
	JOY_BUTTON_DPAD_LEFT: "left",
	JOY_BUTTON_DPAD_RIGHT: "right",
	JOY_BUTTON_A: "accept",
	JOY_BUTTON_B: "back",
	JOY_BUTTON_X: "threat",
	JOY_BUTTON_Y: "skill",
	JOY_BUTTON_LEFT_SHOULDER: "prev",
	JOY_BUTTON_RIGHT_SHOULDER: "next",
	JOY_BUTTON_START: "pause",
	JOY_BUTTON_RIGHT_STICK: "mixer",
	JOY_BUTTON_LEFT_STICK: "audit",
	JOY_BUTTON_BACK: "help"
}
const DELTAS = {"up": Vector2i.UP, "down": Vector2i.DOWN, "left": Vector2i.LEFT, "right": Vector2i.RIGHT}
var pad = false
var held = {}
var next_repeat = 0.0
var last_direction = ""


func read(event: InputEvent) -> String:
	if event is InputEventKey:
		if not event.pressed or event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
			return ""
		var action = KEYS.get(event.keycode, KEYS.get(event.physical_keycode, ""))
		if event.echo and not DELTAS.has(action):
			return ""
		held.clear()
		pad = false
		return action
	if event is InputEventJoypadButton:
		var action = BUTTONS.get(event.button_index, "")
		if action in DELTAS:
			return _set_button(event.button_index, action, event.pressed)
		if event.pressed:
			pad = true
			return action
	if event is InputEventJoypadMotion:
		var axis = event.axis
		var value = event.axis_value
		var action = ""
		if axis == JOY_AXIS_LEFT_X:
			action = "left" if value < 0 else "right"
		elif axis == JOY_AXIS_LEFT_Y:
			action = "up" if value < 0 else "down"
		elif axis == JOY_AXIS_TRIGGER_RIGHT:
			action = "end"
		elif axis == JOY_AXIS_TRIGGER_LEFT:
			action = "fast"
		else:
			return ""
		if absf(value) < 0.35:
			return _set_button(100 + axis, action, false)
		if absf(value) > 0.62:
			return _set_button(100 + axis, action, true)
	return ""


func _set_button(id, action, down):
	if not down:
		held.erase(id)
		return ""
	if held.get(id) == action:
		return ""
	held[id] = action
	pad = true
	last_direction = action
	next_repeat = 0.32
	return action


func repeat(delta):
	if held.is_empty():
		return ""
	if last_direction not in held.values():
		last_direction = held.values().back()
	if last_direction not in DELTAS:
		return ""
	next_repeat -= delta
	if next_repeat <= 0:
		next_repeat = 0.105
		return last_direction
	return ""
