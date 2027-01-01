class_name FighterBody
extends Node3D
## The whole fighter, as the other player sees them. Poses the model's arms, legs and
## lean from the fighter's state. Big clear windups matter: they're how you know to block.

var fighter: Fighter
var model: BedrockModel
var charge: Node3D  ## the fireball growing between their hands

var _arms := {"left": 0.0, "right": 0.0}
var _lean := 0.0
var _slide := 0.0
var _fall := 0.0
var _t := 0.0
var _flash := StandardMaterial3D.new()
var _flash_left := 0.0


func setup(owner_fighter: Fighter) -> void:
	fighter = owner_fighter
	model = BedrockModel.from_folder("res://fighters/%s/body" % fighter.info["id"])
	model.scale = Vector3.ONE * float(fighter.info["scale"])
	add_child(model)
	charge = Fireball.make_flame(0.2, fighter.info["fire"])
	charge.position = Vector3(0, 1.1, -0.85)
	add_child(charge)
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash.albedo_color = Color(1, 1, 1, 0)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _flash


## Only the other player's camera draws this body.
func set_layer(layer: int) -> void:
	for mesh: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		mesh.layers = layer


func flash(color: Color) -> void:
	_flash.albedo_color = color
	_flash_left = 0.8


func animate(delta: float) -> void:
	_t += delta
	_flash_left = maxf(0.0, _flash_left - delta * 4.0)
	_flash.albedo_color.a = _flash_left

	# Where each part wants to be. Arms: 0 hangs down, 1.6 points forward, 3 is straight up.
	var arms := {"left": 0.9, "right": 0.9}
	var lean := 0.0
	var slide := 0.0
	var fall := 0.0
	var size := 0.0
	var fast := 16.0
	match fighter.state:
		Fighter.State.WINDUP:
			if fighter.move_id == "punch":
				arms[fighter.hand] = -1.1
				lean = 0.2
			else:
				arms = {"left": 0.7, "right": 0.7}
				lean = 0.25
				size = (2.3 if fighter.move_id == "giant" else 1.0) * fighter.progress()
		Fighter.State.ACTIVE:
			fast = 45.0
			lean = -0.15
			if fighter.move_id == "punch":
				arms[fighter.hand] = 1.75
				slide = -0.15
			else:
				arms = {"left": 1.6, "right": 1.6}
		Fighter.State.BLOCK:
			arms = {"left": 2.3, "right": 2.3}
			lean = 0.1
		Fighter.State.STUN:
			arms = {"left": 0.3, "right": 0.3}
			lean = 0.45
			fast = 30.0
		Fighter.State.DIZZY:
			arms = {"left": 0.0, "right": 0.0}
			lean = sin(_t * 6.0) * 0.15
		Fighter.State.DOWN:
			arms = {"left": 2.6, "right": 2.6}
			fall = PI / 2.0
			fast = 7.0
		Fighter.State.WIN:
			var pump := 2.8 + sin(_t * 9.0) * 0.3
			arms = {"left": pump, "right": pump}

	var ease_in := 1.0 - exp(-fast * delta)
	_lean = lerpf(_lean, lean, ease_in)
	_slide = lerpf(_slide, slide, ease_in)
	_fall = lerpf(_fall, fall, ease_in)
	model.animate(delta, fighter.walking if fighter.on_ground() else 0.3)
	for side: String in _arms:
		_arms[side] = lerpf(_arms[side], arms[side], ease_in)
		var bone: Node3D = model.bones.get(side + "arm")
		if bone:
			var inward := (-0.35 if side == "right" else 0.35) * clampf(_arms[side], 0.0, 1.0)
			bone.basis = Basis(Vector3.UP, -inward) * Basis(Vector3.RIGHT, _arms[side])
	var wobble := sin(_t * 8.0) * 0.18 if fighter.state == Fighter.State.DIZZY else 0.0
	var dodge := 0.0
	if fighter.state == Fighter.State.DODGE:
		dodge = -0.35 * signf(global_basis.x.dot(fighter.velocity))
	model.rotation = Vector3(_lean + _fall, 0, wobble + dodge)
	model.position = Vector3(0, 0.25 * _fall, _slide)
	charge.visible = size > 0.02
	charge.scale = Vector3.ONE * maxf(size, 0.01)
