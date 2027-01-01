class_name Keys extends RefCounted
## Every key and mouse button, in one place. The pause menu shows this same list.

const LIST: Array = [
	["ahead", "W", [KEY_W], "Walk"],
	["left", "A", [KEY_A], ""],
	["back", "S", [KEY_S], ""],
	["right", "D", [KEY_D], ""],
	["jump", "Space", [KEY_SPACE], "Jump, swim up"],
	["run", "Shift", [KEY_SHIFT], "Run"],
	["crouch", "Ctrl or C", [KEY_CTRL, KEY_C], "Crouch, dive"],
	["use", "Left mouse", [-MOUSE_BUTTON_LEFT], "Hit, gather, dig, place"],
	["fill", "Right mouse", [-MOUSE_BUTTON_RIGHT], "Put ground back"],
	["touch", "E", [KEY_E], "Pick up, drink, cook, sleep"],
	["eat", "F", [KEY_F], "Eat your best food"],
	["turn", "Q", [KEY_Q], "Turn what you are placing"],
	["camera", "V", [KEY_V], "First or third person"],
	["slot1", "1 to 5", [KEY_1], "Choose what you hold"],
	["slot2", "", [KEY_2], ""],
	["slot3", "", [KEY_3], ""],
	["slot4", "", [KEY_4], ""],
	["slot5", "", [KEY_5], ""],
	["bag", "Tab", [KEY_TAB], "Bag and crafting"],
	["pause", "Esc", [KEY_ESCAPE], "Pause, close"],
]

static func setup() -> void:
	for k: Array in LIST:
		if InputMap.has_action(k[0]):
			InputMap.erase_action(k[0])
		InputMap.add_action(k[0], 0.3)
		for code: int in k[2]:
			InputMap.action_add_event(k[0], event(code))

## Keys are positive, mouse buttons negative. Physical keys, so WASD stays in place on any keyboard.
static func event(code: int, down := true) -> InputEvent:
	if code < 0:
		var m := InputEventMouseButton.new()
		m.button_index = (-code) as MouseButton
		m.pressed = down
		return m
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	e.pressed = down
	return e

static func code_of(action: String) -> int:
	for k: Array in LIST:
		if k[0] == action:
			return k[2][0]
	return 0
