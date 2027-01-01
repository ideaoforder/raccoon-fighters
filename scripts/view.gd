class_name View
extends SubViewportContainer
## The world through one fighter's eyes, always looking at the other fighter.
## Each fighter's body and hands are on their own render layers, so you see your
## hands and their body, and never the other way around.

const FOV := 62.0

var fighter: Fighter
var camera := Camera3D.new()
var hands := Hands.new()

var _shake := 0.0
var _look := Vector3.ZERO


static func body_layer(index: int) -> int:
	return 4 << (index * 2)


static func hands_layer(index: int) -> int:
	return 8 << (index * 2)


func setup(through: Fighter, index: int, view_count: int) -> void:
	fighter = through
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	anchor_left = float(index) / view_count
	anchor_right = float(index + 1) / view_count
	if view_count > 1:  # a thin line down the middle
		offset_left = 2.0 * index
		offset_right = -2.0 * (1 - index)
	var port := SubViewport.new()
	port.handle_input_locally = false
	add_child(port)
	camera.fov = FOV
	camera.near = 0.03
	camera.cull_mask = 1 | body_layer(1 - index) | hands_layer(index)
	port.add_child(camera)
	camera.add_child(hands)
	hands.setup(fighter, hands_layer(index))


func _ready() -> void:
	camera.make_current()


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func animate(delta: float) -> void:
	hands.squeeze = clampf(size.x / maxf(size.y, 1.0) / 1.5, 0.55, 1.0)
	_shake = maxf(0.0, _shake - delta * 4.0)
	var eye := fighter.position + Vector3(0, float(fighter.info["eye_height"]), 0)
	var tilt := 0.0
	match fighter.state:
		Fighter.State.DOWN:
			eye.y = maxf(0.4, eye.y - 1.2 * minf(1.0, -fighter.timer * 2.5))
			tilt = 0.5 * minf(1.0, -fighter.timer * 2.5)
		Fighter.State.DIZZY:
			tilt = sin(fighter.timer * 7.0) * 0.08
		Fighter.State.DODGE:
			tilt = -0.06 * signf(camera.global_basis.x.dot(fighter.velocity))
	var them := fighter.opponent
	var at := them.position + Vector3(0, 1.15 if them.state != Fighter.State.DOWN else 0.6, 0)
	_look = at if _look == Vector3.ZERO else _look.lerp(at, 1.0 - exp(-14.0 * delta))
	var wobble := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.045 * _shake
	camera.look_at_from_position(eye + wobble, _look)
	camera.rotate_object_local(Vector3.BACK, tilt + wobble.x * 0.6)
	hands.animate(delta)
