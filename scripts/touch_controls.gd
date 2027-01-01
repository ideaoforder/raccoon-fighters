class_name TouchControls
extends CanvasLayer
## On-screen controls for an iPad without a controller. Hidden until the screen is touched.
## A thumbstick appears wherever your left thumb lands; the buttons are on the right.
## HumanPad reads them through read(), the same way it reads a controller.

const STICK_RADIUS := 90.0

static var _stick := Vector2.ZERO
static var _held := {}  ## button -> true while a finger's on it
static var _tapped := {}  ## button -> true until it's read, so quick taps aren't missed
static var _joining := false  ## any tap counts as a button (for joining a two-player game)

var _stick_touch := -1
var _stick_base := Vector2.ZERO
var _button_touches := {}  ## touch index -> button
var _touched := false
var _canvas := Control.new()


static func read() -> Dictionary:
	var now := {"move": _stick}
	for button: String in ["punch", "fire", "jump", "block"]:
		now[button] = _held.has(button) or _tapped.has(button)
	_tapped.clear()
	return now


static func wait_for_join(on: bool) -> void:
	_joining = on
	_tapped.clear()


func _ready() -> void:
	layer = 5
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)
	let_go()


## Forget every finger (when pausing, or going back to the menu).
func let_go() -> void:
	_stick = Vector2.ZERO
	_held.clear()
	_tapped.clear()
	_button_touches.clear()
	_stick_touch = -1


func _process(_delta: float) -> void:
	_canvas.visible = _touched and visible
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_touched = true
		if not touch.pressed:
			_touch_up(touch.index)
		elif _joining:
			_tapped["punch"] = true
		elif visible and not get_tree().paused:
			_touch_down(touch.index, touch.position)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _stick_touch:
			_stick = ((drag.position - _stick_base) / STICK_RADIUS).limit_length(1.0)


func _touch_down(index: int, pos: Vector2) -> void:
	var buttons := _buttons()
	for button: String in buttons:
		if pos.distance_to(buttons[button]["at"]) < float(buttons[button]["radius"]) * 1.2:
			_button_touches[index] = button
			_held[button] = true
			_tapped[button] = true
			return
	if pos.x < _canvas.size.x * 0.5 and _stick_touch == -1:
		_stick_touch = index
		_stick_base = pos
		_stick = Vector2.ZERO


func _touch_up(index: int) -> void:
	if _button_touches.has(index):
		_held.erase(_button_touches[index])
		_button_touches.erase(index)
	elif index == _stick_touch:
		_stick_touch = -1
		_stick = Vector2.ZERO


func _buttons() -> Dictionary:
	var corner := _canvas.size
	return {
		"punch": {"at": corner - Vector2(250, 150), "radius": 62.0, "color": Color("ff5a4e"), "label": "PUNCH"},
		"fire": {"at": corner - Vector2(110, 220), "radius": 62.0, "color": Color("ffa02e"), "label": "FIRE"},
		"jump": {"at": corner - Vector2(110, 84), "radius": 54.0, "color": Color("4db4f0"), "label": "JUMP"},
		"block": {"at": corner - Vector2(380, 84), "radius": 54.0, "color": Color("8d7be0"), "label": "BLOCK"},
	}


func _draw_controls() -> void:
	var font := ThemeDB.fallback_font
	var buttons := _buttons()
	for button: String in buttons:
		var b: Dictionary = buttons[button]
		var at: Vector2 = b["at"]
		_canvas.draw_circle(at, b["radius"], Color(b["color"], 0.95 if _held.has(button) else 0.6))
		_canvas.draw_arc(at, b["radius"], 0, TAU, 48, Color(1, 1, 1, 0.7), 4.0)
		_canvas.draw_string(font, at + Vector2(-60, 7), b["label"], HORIZONTAL_ALIGNMENT_CENTER, 120, 21, Color.WHITE)
	if _stick_touch != -1:
		_canvas.draw_circle(_stick_base, STICK_RADIUS, Color(1, 1, 1, 0.18))
		_canvas.draw_circle(_stick_base + _stick * STICK_RADIUS, 42, Color(1, 1, 1, 0.6))
	else:
		_canvas.draw_arc(Vector2(170, _canvas.size.y - 190), STICK_RADIUS * 0.8, 0, TAU, 48, Color(1, 1, 1, 0.35), 4.0)
