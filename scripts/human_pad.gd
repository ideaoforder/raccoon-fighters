class_name HumanPad
extends Pad
## Reads one person's controls. `source` says whose:
##   "keys_left"   WASD, F punch, G fireball, Shift block, Space jump
##   "keys_right"  arrows, J punch, K fireball, L block, I jump
##   "joy:0" ...   a controller
##   "touch"       the on-screen buttons
##   "any"         all of the above (one-player games)

const KEYS := {
	"keys_left": {"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S,
		"punch": KEY_F, "fire": KEY_G, "block": KEY_SHIFT, "jump": KEY_SPACE},
	"keys_right": {"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN,
		"punch": KEY_J, "fire": KEY_K, "block": KEY_L, "jump": KEY_I},
}
const DEADZONE := 0.25

var source := "any"

var _was := {"punch": true, "fire": true, "jump": true}


func _init(from := "any") -> void:
	source = from


## Everything someone could be holding right now.
static func all_sources() -> Array[String]:
	var list: Array[String] = ["keys_left", "keys_right", "touch"]
	for id in Input.get_connected_joypads():
		list.append("joy:%d" % id)
	return list


## Is this source pressing any button? (Used to join a two-player game.)
static func is_pressing(from: String) -> bool:
	var now := _read(from)
	return now["punch"] or now["fire"] or now["jump"] or now["block"]


func poll(_delta: float) -> void:
	var now := {"move": Vector2.ZERO, "punch": false, "fire": false, "jump": false, "block": false}
	for from in (all_sources() if source == "any" else [source] as Array[String]):
		var one := _read(from)
		now["move"] += one["move"]
		for button: String in ["punch", "fire", "jump", "block"]:
			now[button] = now[button] or one[button]
	move = (now["move"] as Vector2).limit_length(1.0)
	block = now["block"]
	punch = now["punch"] and not _was["punch"]
	fire = now["fire"] and not _was["fire"]
	jump = now["jump"] and not _was["jump"]
	_was = now


static func _read(from: String) -> Dictionary:
	if KEYS.has(from):
		var k: Dictionary = KEYS[from]
		return {
			"move": Vector2(_key(k["right"]) - _key(k["left"]), _key(k["down"]) - _key(k["up"])),
			"punch": _key(k["punch"]) > 0, "fire": _key(k["fire"]) > 0,
			"jump": _key(k["jump"]) > 0, "block": _key(k["block"]) > 0,
		}
	if from == "touch":
		return TouchControls.read()
	var id := from.get_slice(":", 1).to_int()
	var stick := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
	if stick.length() < DEADZONE:
		stick = Vector2(
			_joy(id, [JOY_BUTTON_DPAD_RIGHT]) - _joy(id, [JOY_BUTTON_DPAD_LEFT]),
			_joy(id, [JOY_BUTTON_DPAD_DOWN]) - _joy(id, [JOY_BUTTON_DPAD_UP]))
	return {
		"move": stick,
		"punch": _joy(id, [JOY_BUTTON_X]) > 0,
		"fire": _joy(id, [JOY_BUTTON_B, JOY_BUTTON_Y]) > 0 or Input.get_joy_axis(id, JOY_AXIS_TRIGGER_RIGHT) > 0.5,
		"jump": _joy(id, [JOY_BUTTON_A]) > 0,
		"block": _joy(id, [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]) > 0 \
				or Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT) > 0.5,
	}


static func _key(key: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(key) else 0.0


static func _joy(id: int, buttons: Array) -> float:
	return 1.0 if buttons.any(func(b: JoyButton) -> bool: return Input.is_joy_button_pressed(id, b)) else 0.0
