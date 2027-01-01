extends Node
## Autoload "Controls": sets up the keyboard, mouse and controller buttons in code.


func _ready() -> void:
	_bind("move_left", [KEY_A], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_bind("move_right", [KEY_D], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_bind("move_forward", [KEY_W], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0)
	_bind("move_back", [KEY_S], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_bind("look_left", [KEY_LEFT], [], JOY_AXIS_RIGHT_X, -1.0)
	_bind("look_right", [KEY_RIGHT], [], JOY_AXIS_RIGHT_X, 1.0)
	_bind("look_up", [KEY_UP], [], JOY_AXIS_RIGHT_Y, -1.0)
	_bind("look_down", [KEY_DOWN], [], JOY_AXIS_RIGHT_Y, 1.0)
	_bind("fire", [KEY_F, KEY_ENTER], [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_bind("jump", [KEY_SPACE], [JOY_BUTTON_A])
	_bind("menu", [KEY_ESCAPE, KEY_TAB, KEY_P], [JOY_BUTTON_START])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("fire", click)


func _bind(action: String, keys: Array, buttons: Array, axis := -1, direction := 0.0) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, 0.2)
	for k: Key in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b: JoyButton in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	if axis >= 0:
		var e := InputEventJoypadMotion.new()
		e.axis = axis as JoyAxis
		e.axis_value = direction
		InputMap.action_add_event(action, e)
