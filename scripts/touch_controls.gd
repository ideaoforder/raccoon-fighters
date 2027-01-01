class_name TouchControls
extends CanvasLayer
## On-screen controls for an iPad without a controller. Hidden until the screen is touched.
##
##   Left half:  a thumbstick that appears wherever your thumb lands.
##   Right side: drag anywhere to look. The fire button fires while held, and
##               you can keep dragging from it to aim at the same time.

const STICK_RADIUS := 90.0
const DEADZONE := 0.15

## When the screen was last touched (msec). Browsers send a fake mouse click after a tap.
static var last_touch := -10000

var player: Player

var _stick_touch := -1
var _stick_base := Vector2.ZERO
var _stick_knob := Vector2.ZERO
var _look_touches := {}
var _button_touches := {}  ## touch index -> action name
var _canvas := Control.new()


func _ready() -> void:
	layer = 5
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_controls)
	_canvas.visible = false
	add_child(_canvas)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_canvas.visible = true
		last_touch = Time.get_ticks_msec()
		if touch.pressed:
			_touch_down(touch.index, touch.position)
		else:
			_touch_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _stick_touch:
			_stick_knob = drag.position
			_update_stick()
		elif _look_touches.has(drag.index) and not get_tree().paused:
			player.look(drag.relative * Player.TOUCH_SPEED)
	else:
		return
	_canvas.queue_redraw()


func _touch_down(index: int, pos: Vector2) -> void:
	var buttons := _buttons()
	for action: String in buttons:
		var b: Dictionary = buttons[action]
		if pos.distance_to(b["at"]) < float(b["radius"]) * 1.25:
			_button_touches[index] = action
			_press(action, true)
			if action == "fire":
				_look_touches[index] = true
			# Other taps carry on to main.gd, which uses them to start and unpause.
			get_viewport().set_input_as_handled()
			return
	if pos.x < _canvas.size.x * 0.45 and _stick_touch == -1:
		_stick_touch = index
		_stick_base = pos
		_stick_knob = pos
	else:
		_look_touches[index] = true


func _touch_up(index: int) -> void:
	_look_touches.erase(index)
	if _button_touches.has(index):
		_press(_button_touches[index], false)
		_button_touches.erase(index)
	elif index == _stick_touch:
		_stick_touch = -1
		_stick_knob = _stick_base
		_update_stick()


## Sends a real input event, so menus notice it as well as the player.
func _press(action: String, pressed: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	Input.parse_input_event(e)


func _update_stick() -> void:
	var v := ((_stick_knob - _stick_base) / STICK_RADIUS).limit_length(1.0)
	_stick_knob = _stick_base + v * STICK_RADIUS
	_set_axis("move_left", "move_right", v.x)
	_set_axis("move_forward", "move_back", v.y)


func _set_axis(negative: String, positive: String, value: float) -> void:
	for pair: Array in [[negative, -value], [positive, value]]:
		if pair[1] > DEADZONE:
			Input.action_press(pair[0], minf(1.0, pair[1]))
		else:
			Input.action_release(pair[0])


func _buttons() -> Dictionary:
	var size := _canvas.size
	return {
		"fire": {"at": Vector2(size.x - 130, size.y - 150), "radius": 78.0, "color": Color(1.0, 0.45, 0.15)},
		"jump": {"at": Vector2(size.x - 300, size.y - 80), "radius": 52.0, "color": Color(0.3, 0.7, 0.95)},
		"menu": {"at": Vector2(size.x - 50, 50), "radius": 32.0, "color": Color(0, 0, 0)},
	}


func _draw_controls() -> void:
	var buttons := _buttons()
	for action: String in buttons:
		var b: Dictionary = buttons[action]
		var at: Vector2 = b["at"]
		var down := _button_touches.values().has(action)
		_canvas.draw_circle(at, b["radius"], Color(b["color"], 0.8 if down else 0.45))
		_canvas.draw_arc(at, b["radius"], 0, TAU, 48, Color(1, 1, 1, 0.6), 4.0)
	var fire: Vector2 = buttons["fire"]["at"]
	for i in 3:
		var s: float = [60.0, 42.0, 22.0][i]
		_canvas.draw_rect(Rect2(fire - Vector2.ONE * s / 2.0, Vector2.ONE * s), [Color("ff5a1f"), Color("ffb52e"), Color("fff3b0")][i])
	var jump: Vector2 = buttons["jump"]["at"]
	_canvas.draw_polyline([jump + Vector2(-20, 10), jump + Vector2(0, -12), jump + Vector2(20, 10)], Color.WHITE, 8.0)
	var menu: Vector2 = buttons["menu"]["at"]
	for dx: int in [-7, 7]:
		_canvas.draw_line(menu + Vector2(dx, -11), menu + Vector2(dx, 11), Color.WHITE, 6.0)
	if _stick_touch != -1:
		_canvas.draw_circle(_stick_base, STICK_RADIUS, Color(1, 1, 1, 0.18))
		_canvas.draw_circle(_stick_knob, 42, Color(1, 1, 1, 0.6))
	else:
		_canvas.draw_arc(Vector2(170, _canvas.size.y - 170), STICK_RADIUS * 0.8, 0, TAU, 48, Color(1, 1, 1, 0.3), 4.0)
