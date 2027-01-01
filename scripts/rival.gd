class_name Rival
extends CharacterBody3D
## A rival raccoon. Hops out of a trash can, circles you, and throws purple fireballs.
## Its stats come from fighters/<id>/fighter.json and its looks from the model beside it.

signal knocked_out

const GRAVITY := 18.0
const WINDUP := 0.65  ## seconds its paws are up before it throws: your cue to dodge

var info := {}
var player: Player
var health := 1
var model: BedrockModel

var _size := 1.0
var _throw_in := 0.0
var _circle := 1.0
var _circle_for := 0.0
var _stunned := 0.0
var _landed := false
var _flash: StandardMaterial3D


static func create(id: String, target: Player) -> Rival:
	var r := Rival.new()
	r.info = JSON.parse_string(FileAccess.get_file_as_string("res://fighters/%s/fighter.json" % id))
	r.model = BedrockModel.from_folder("res://fighters/" + id)
	r.player = target
	return r


func _ready() -> void:
	add_to_group("rivals")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 4
	collision_mask = 1 | 4
	health = int(info.get("health", 1))
	_size = float(info.get("scale", 1.0))
	_throw_in = randf_range(1.2, 2.5)
	add_child(model)
	model.scale = Vector3.ONE * _size
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35 * _size
	capsule.height = 1.3 * _size
	shape.shape = capsule
	shape.position.y = capsule.height / 2.0
	add_child(shape)
	_flash = StandardMaterial3D.new()
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash.albedo_color = Color(1, 1, 1, 0)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _flash


func _physics_process(delta: float) -> void:
	velocity.y -= GRAVITY * delta
	_landed = _landed or is_on_floor()
	_stunned -= delta
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	var ahead := to_player.normalized()
	if _landed and _stunned <= 0.0:
		_walk(delta, ahead, distance)
		_maybe_throw(delta)
	move_and_slide()
	if _landed and is_on_wall() and _throw_in > WINDUP:
		_circle_for = 0.0
		if is_on_floor():
			velocity.y = 6.0  # hop over whatever's in the way

	rotation.y = lerp_angle(rotation.y, atan2(-ahead.x, -ahead.z), minf(1.0, 8.0 * delta))
	model.animate(delta, clampf(Vector2(velocity.x, velocity.z).length() / 3.0, 0.0, 1.0))
	_raise_arms()
	if global_position.y < -10.0:
		global_position = Vector3(0, 2, 0)


func _walk(delta: float, ahead: Vector3, distance: float) -> void:
	_circle_for -= delta
	if _circle_for <= 0.0:
		_circle = -_circle
		_circle_for = randf_range(1.2, 3.0)
	# Come closer when far, back off when near, and circle in between.
	var closer := clampf((distance - 7.0) / 3.0, -1.0, 1.0)
	var go := (ahead * closer + ahead.cross(Vector3.UP) * _circle * 0.8).limit_length(1.0)
	if _throw_in < WINDUP:
		go = Vector3.ZERO
	go *= float(info.get("speed", 3.0))
	velocity.x = move_toward(velocity.x, go.x, 20.0 * delta)
	velocity.z = move_toward(velocity.z, go.z, 20.0 * delta)


func _maybe_throw(delta: float) -> void:
	_throw_in -= delta
	if _throw_in > 0.0 or player.frozen:
		return
	_throw_in = float(info.get("throw_every", 2.5)) * randf_range(0.8, 1.3)
	var from := global_position + Vector3(0, 1.5 * _size, 0) - global_basis.z * 0.5 * _size
	Fireball.launch(get_parent(), from, player.hit_zone()["at"], float(info.get("fireball_speed", 9)), false)


func _raise_arms() -> void:
	if _throw_in > WINDUP or not _landed:
		return
	var up := 1.0 - clampf(_throw_in / WINDUP, 0.0, 1.0)
	for bone: String in ["leftarm", "rightarm"]:
		if model.bones.has(bone):
			(model.bones[bone] as Node3D).basis = Basis(Vector3.RIGHT, 2.7 * minf(1.0, up * 2.0))
	_flash.albedo_color = Color(0.75, 0.4, 1.0, 0.3 * up)


func hit_zone() -> Dictionary:
	return {"at": global_position + Vector3(0, 0.75 * _size, 0), "radius": 0.5 * _size}


func take_hit(push: Vector3) -> void:
	health -= 1
	_stunned = 0.25
	_throw_in = maxf(_throw_in, WINDUP)
	velocity = push * 5.0 / _size + Vector3(0, 3, 0)
	_flash.albedo_color = Color(1, 1, 1, 0.85)
	create_tween().tween_property(_flash, "albedo_color:a", 0.0, 0.25)
	if health <= 0:
		_knock_out(push)


## Flips over backwards, then vanishes in a puff of stars. Nobody's really hurt.
func _knock_out(push: Vector3) -> void:
	remove_from_group("rivals")
	set_physics_process(false)
	collision_layer = 0
	var tween := create_tween().set_parallel()
	tween.tween_property(model, "rotation:x", TAU * 0.75, 0.55)
	tween.tween_property(self, "position", position + push * Vector3(1.6, 0, 1.6), 0.55)
	tween.tween_property(model, "position:y", 1.1, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(model, "position:y", 0.3, 0.27).set_delay(0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(_puff)
	knocked_out.emit()


func _puff() -> void:
	var at := global_position + Vector3(0, 0.4, 0)
	Fireball.burst(get_parent(), at, 18, Color(0.85, 0.85, 0.9), 3.5)
	Fireball.burst(get_parent(), at, 10, Color(1.0, 0.9, 0.3), 5.0)
	queue_free()
