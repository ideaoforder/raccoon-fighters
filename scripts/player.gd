class_name Player
extends CharacterBody3D
## You: a raccoon, seen from behind your own paws.

signal hurt(hearts_left: int)

const SPEED := 6.0
const JUMP := 7.0
const GRAVITY := 18.0
const EYE_HEIGHT := 1.0
const MAX_HEARTS := 5
const FIRE_EVERY := 0.26
const FIREBALL_SPEED := 24.0
## Fireballs bend toward a rival this close to the crosshair (degrees). 0 turns it off.
const AIM_HELP := 5.0
const MOUSE_SPEED := 0.0025
const TOUCH_SPEED := 0.006
const STICK_SPEED := 2.8

var hearts := MAX_HEARTS
var frozen := true
var camera := Camera3D.new()
var paws := Paws.new()

var _next_paw := "right"
var _cooldown := 0.0
var _safe := 0.0  ## seconds left where nothing can hurt you


func _ready() -> void:
	add_to_group("player")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45  # a bit wide, so your paws don't poke through walls
	capsule.height = 1.2
	shape.shape = capsule
	shape.position.y = 0.6
	add_child(shape)
	camera.position.y = EYE_HEIGHT
	camera.fov = 70
	camera.near = 0.03
	add_child(camera)
	camera.make_current()
	camera.add_child(paws)
	paws.setup("raccoon")


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		look((event as InputEventMouseMotion).relative * MOUSE_SPEED)


## Turn by an amount in radians: x = right, y = down.
func look(turn: Vector2) -> void:
	rotation.y -= turn.x
	camera.rotation.x = clampf(camera.rotation.x - turn.y, -1.4, 1.4)
	paws.sway(Vector2(-turn.x, turn.y))


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	_safe -= delta
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick != Vector2.ZERO:
		look(stick * stick.length() * Vector2(STICK_SPEED, STICK_SPEED * 0.7) * delta)

	var input := Vector2.ZERO
	if not frozen:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if Input.is_action_pressed("fire") and _cooldown <= 0.0:
			_throw_fireball()
	var goal := basis * Vector3(input.x, 0, input.y) * SPEED
	velocity.x = move_toward(velocity.x, goal.x, 50.0 * delta)
	velocity.z = move_toward(velocity.z, goal.z, 50.0 * delta)
	if is_on_floor():
		if Input.is_action_just_pressed("jump") and not frozen:
			velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	paws.animate(delta, input.length() if is_on_floor() else 0.0)


func _throw_fireball() -> void:
	_cooldown = FIRE_EVERY
	var from := paws.palm(_next_paw)
	# Don't let the throw start on the far side of a wall you're pressed against.
	if _ray(camera.global_position, from):
		from = camera.global_position
	Fireball.launch(get_parent(), from, _aim_point(), FIREBALL_SPEED, true)
	paws.throw(_next_paw)
	_next_paw = "left" if _next_paw == "right" else "right"


## What the crosshair is on, nudged onto a rival if one's close to it.
func _aim_point() -> Vector3:
	var eye := camera.global_position
	var forward := -camera.global_basis.z
	var best := deg_to_rad(AIM_HELP)
	var point := eye + forward * 40.0
	var wall := _ray(eye, point)
	if wall:
		point = wall["position"]
	for rival: Rival in get_tree().get_nodes_in_group("rivals"):
		var at: Vector3 = rival.hit_zone()["at"]
		# Lead the target: aim at where they'll be when it lands.
		at += rival.velocity * (eye.distance_to(at) / FIREBALL_SPEED) * 0.8
		var angle := forward.angle_to(at - eye)
		if angle < best and not _ray(eye, at):
			best = angle
			point = at
	return point


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


func hit_zone() -> Dictionary:
	return {"at": global_position + Vector3(0, 0.7, 0), "radius": 0.4}


func take_hit(push: Vector3) -> void:
	if _safe > 0.0 or hearts <= 0 or frozen:
		return
	hearts -= 1
	_safe = 1.0
	velocity += push * 5.0
	paws.hit_shake = 1.0
	hurt.emit(hearts)
