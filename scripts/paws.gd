class_name Paws
extends Node3D
## The two paws you see in front of you: idle sway, walk bob, and the throw.
## The model is paws/<id>/ (Blockbench "Bedrock Entity"); this script poses its bones.

const SIDES := ["right", "left"]
const MODEL_SCALE := 0.21
const PAW_LAYER := 2
const THROW_TIME := 0.3
## Where each paw rests: out to the side, down, and forward from your eyes.
const REST := Vector3(0.27, -0.23, -0.46)

var model: BedrockModel
var hit_shake := 0.0

var _throw := {"right": 1.0, "left": 1.0}  ## 0 = just threw .. 1 = back at rest
var _flames := {}
var _t := 0.0
var _walk := 0.0
var _lag := Vector2.ZERO


func setup(id: String) -> void:
	model = BedrockModel.from_folder("res://paws/" + id)
	add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers = PAW_LAYER
	# A soft lamp that only lights the paws, so they never get lost in the dark.
	var lamp := OmniLight3D.new()
	lamp.light_cull_mask = PAW_LAYER
	lamp.light_color = Color("ffe2c0")
	lamp.light_energy = 1.1
	lamp.omni_range = 3.0
	lamp.position = Vector3(0, 0.5, 0.1)
	add_child(lamp)
	for side: String in SIDES:
		var flame := Fireball.make_flame(0.032)
		add_child(flame)
		_flames[side] = flame
	_pose(0.0)


## Punch one paw forward.
func throw(side: String) -> void:
	_throw[side] = 0.0


## Where that paw's fireball starts, in the world.
func palm(side: String) -> Vector3:
	return (_flames[side] as Node3D).global_position


## The paws trail behind a little when you look around.
func sway(turn: Vector2) -> void:
	_lag = (_lag + turn * 0.25).limit_length(0.12)


func animate(delta: float, moving: float) -> void:
	_t += delta
	_walk += delta * 9.0 * moving
	_lag = _lag.lerp(Vector2.ZERO, minf(1.0, 9.0 * delta))
	hit_shake = maxf(0.0, hit_shake - delta * 3.0)
	for side: String in SIDES:
		_throw[side] = minf(1.0, _throw[side] + delta / THROW_TIME)
	_pose(moving)


func _pose(moving: float) -> void:
	for side: String in SIDES:
		var out := 1.0 if side == "right" else -1.0
		var phase := 0.0 if side == "right" else PI
		var t: float = _throw[side]
		# Snaps forward fast, drifts back slowly.
		var punch := sin(PI * pow(t, 0.45)) if t < 1.0 else 0.0

		var pos := REST
		pos.x = pos.x * out + _lag.x - 0.09 * out * punch
		pos.y += sin(_t * 1.8 + phase) * 0.006 + absf(sin(_walk + phase * 0.5)) * 0.022 * moving
		pos.y += -_lag.y + 0.07 * punch + sin(_t * 60.0) * 0.012 * hit_shake
		pos.z -= 0.2 * punch

		var paw := _bone(side + "Paw")
		paw.scale = Vector3.ONE * MODEL_SCALE
		paw.basis = Basis.from_euler(Vector3(0.36 - 0.14 * punch, 0.2 * out, -0.1 * out)).scaled(Vector3.ONE * MODEL_SCALE)
		# The paw pivots at the elbow end, so place it by the wrist instead.
		paw.position = pos - paw.basis * Vector3(0, 0, -22.0 / 16.0)
		# Cupped at rest; palm flat out with the fingers spread on a throw.
		_bone(side + "Hand").rotation = Vector3(0.35 + 0.55 * punch, 0.1 * out, 0)
		for i in 4:
			var fan := (i - 1.5) * out * (0.07 + 0.16 * punch)
			var curl := -0.3 + 0.12 * sin(_t * 2.2 + i * 0.7 + phase) + 0.45 * punch
			_bone("%sFinger%d" % [side, i]).rotation = Vector3(curl, fan, 0)
			_bone("%sTip%d" % [side, i]).rotation = Vector3(curl * 1.6, 0, 0)
		_bone(side + "Thumb").rotation = Vector3(-0.1, (0.55 + 0.35 * punch) * out, 0)

		var flame: Node3D = _flames[side]
		flame.position = pos + Vector3(-0.1 * out, 0.1, -0.16)
		# The flame goes out as it's thrown and grows back.
		flame.scale = Vector3.ONE * maxf(0.01, smoothstep(0.35, 1.0, t)) * (1.0 + 0.1 * sin(_t * 17.0 + phase))


func _bone(bone_name: String) -> Node3D:
	return model.bones[bone_name.to_lower()]
