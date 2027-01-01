class_name Hands
extends Node3D
## Your own two hands, as you see them. The model is fighters/<id>/hands (Blockbench
## "Bedrock Entity"); this poses its bones from the fighter's state.
##
## Bones: rightPaw > rightHand > rightFinger0..3 > rightTip0..3, plus rightThumb, and the
## same for left. Only Paw and Hand are required, so mittens, claws or tentacles all work.

const SIDES := ["right", "left"]
const MODEL_SCALE := 0.21
## Where each hand rests: out to the side, down, and forward from your eyes.
const REST := Vector3(0.27, -0.24, -0.46)

var fighter: Fighter
var model: BedrockModel
var squeeze := 1.0  ## below 1 makes the hands smaller and closer together, for a narrow split screen

var _now := {}  ## side -> the pose it's in, easing toward the one it wants
var _flames := {}
var _charge: Node3D
var _t := 0.0
var _walk := 0.0


func setup(owner_fighter: Fighter, layer: int) -> void:
	fighter = owner_fighter
	model = BedrockModel.from_folder("res://fighters/%s/hands" % fighter.info["id"])
	add_child(model)
	for side: String in SIDES:
		_flames[side] = Fireball.make_flame(0.032, fighter.info["fire"])
		add_child(_flames[side])
	_charge = Fireball.make_flame(0.05, fighter.info["fire"])
	add_child(_charge)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers = layer
	# A soft lamp that only lights the hands, so they never get lost in the dark.
	var lamp := OmniLight3D.new()
	lamp.light_cull_mask = layer
	lamp.light_color = Color("ffe2c0")
	lamp.light_energy = 0.55
	lamp.omni_range = 3.0
	lamp.position = Vector3(0, 0.5, 0.1)
	add_child(lamp)
	animate(1.0)


func animate(delta: float) -> void:
	_t += delta
	_walk += delta * 9.0 * fighter.walking
	for side: String in SIDES:
		var want := _pose(side)
		var fast: float = want["fast"]
		if not _now.has(side):
			_now[side] = want
		for part: String in want:
			_now[side][part] = lerp(_now[side][part], want[part], 1.0 - exp(-fast * delta))
		_apply(side, _now[side])
	var size := 0.0
	if fighter.state == Fighter.State.WINDUP and fighter.move_id != "punch":
		size = (2.2 if fighter.move_id == "giant" else 1.2) * fighter.progress()
	_charge.visible = size > 0.02
	_charge.scale = Vector3.ONE * maxf(size, 0.01)
	_charge.position = Vector3(0, -0.13, -0.5)


## What this hand wants to be doing. `at` is relative to REST, with x = away from the middle.
## pitch: whole arm. tilt: wrist (1 = palm flat out). fan, curl: fingers. flame: palm spark.
func _pose(side: String) -> Dictionary:
	var phase := 0.0 if side == "right" else PI
	var p := {"at": Vector3.ZERO, "pitch": 0.36, "tilt": 0.35, "fan": 0.07, "curl": -0.3, "flame": 1.0, "fast": 14.0}
	var mine := side == fighter.hand
	match fighter.state:
		Fighter.State.READY:
			p["at"].y = sin(_t * 1.8 + phase) * 0.006 + absf(sin(_walk + phase * 0.5)) * 0.022 * fighter.walking
			if not fighter.on_ground():
				p["at"].y -= 0.05
		Fighter.State.WINDUP:
			p["flame"] = 0.0
			p["fast"] = 22.0
			if fighter.move_id == "punch":
				if mine:
					p.merge({"at": Vector3(0.05, 0.05, 0.16), "curl": -0.9, "tilt": 0.1}, true)
			else:
				# Both hands cup the fireball.
				p.merge({"at": Vector3(-0.1, 0.0, 0.0), "tilt": 0.5, "curl": -0.15}, true)
		Fighter.State.ACTIVE:
			p["flame"] = 0.0
			p["fast"] = 45.0
			if fighter.move_id != "punch":
				p.merge({"at": Vector3(-0.13, 0.08, -0.16), "pitch": 0.25, "tilt": 0.95, "fan": 0.22, "curl": 0.12}, true)
			elif mine:
				p.merge({"at": Vector3(-0.22, 0.14, -0.28), "pitch": 0.2, "tilt": 0.15, "fan": 0.15, "curl": -0.2}, true)
		Fighter.State.RECOVER:
			p["flame"] = 0.0
			p["fast"] = 10.0
		Fighter.State.BLOCK:
			p.merge({"at": Vector3(-0.02, 0.06, 0.0), "pitch": 0.8, "tilt": 0.5, "curl": -0.35, "flame": 0.0, "fast": 25.0}, true)
		Fighter.State.STUN:
			p.merge({"at": Vector3(0.07, -0.07, 0.08), "fan": 0.2, "curl": 0.1, "flame": 0.0, "fast": 30.0}, true)
		Fighter.State.DIZZY:
			p.merge({"at": Vector3(0.02, -0.1 + sin(_t * 5.0 + phase) * 0.03, 0), "tilt": -0.3, "flame": 0.0}, true)
		Fighter.State.DOWN:
			p.merge({"at": Vector3(0.1, 0.06, 0.05), "tilt": 0.8, "fan": 0.25, "curl": 0.1, "flame": 0.0}, true)
		Fighter.State.WIN:
			p.merge({"at": Vector3(0.0, 0.16 + sin(_t * 9.0) * 0.03, 0), "pitch": 0.75, "tilt": 0.5, "curl": -0.7}, true)
	return p


func _apply(side: String, p: Dictionary) -> void:
	var out := 1.0 if side == "right" else -1.0
	var at: Vector3 = REST + p["at"]
	at.x *= out * squeeze
	at.y -= 0.16 * (1.0 - squeeze)

	var size := lerpf(0.45, 1.0, squeeze)
	var arm := _bone(side + "Paw")
	arm.basis = Basis.from_euler(Vector3(p["pitch"], 0.2 * out, -0.1 * out)).scaled(Vector3.ONE * MODEL_SCALE * size)
	# The arm pivots at the elbow end, so place it by the wrist instead.
	arm.position = at - arm.basis * Vector3(0, 0, -22.0 / 16.0)
	_bone(side + "Hand").rotation = Vector3(p["tilt"], 0.1 * out, 0)
	for i in 4:
		var wiggle := 0.1 * sin(_t * 2.2 + i * 0.7)
		_turn("%sFinger%d" % [side, i], Vector3(p["curl"] + wiggle, (i - 1.5) * out * float(p["fan"]), 0))
		_turn("%sTip%d" % [side, i], Vector3((p["curl"] + wiggle) * 1.6, 0, 0))
	_turn(side + "Thumb", Vector3(-0.1, (0.55 + float(p["fan"])) * out, 0))

	var flame: Node3D = _flames[side]
	flame.position = at + Vector3(-0.1 * out, 0.1, -0.16) * size
	flame.visible = p["flame"] > 0.05
	# A full meter makes the sparks blaze: your next fireball is a giant.
	var blaze := 1.9 + 0.3 * sin(_t * 12.0) if fighter.meter >= Fighter.METER_MAX else 1.0
	flame.scale = Vector3.ONE * maxf(0.01, p["flame"] * blaze)


func _bone(bone_name: String) -> Node3D:
	return model.bones[bone_name.to_lower()]


func _turn(bone_name: String, angles: Vector3) -> void:
	if model.bones.has(bone_name.to_lower()):
		_bone(bone_name).rotation = angles
