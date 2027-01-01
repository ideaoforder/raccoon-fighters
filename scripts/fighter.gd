class_name Fighter
extends Node3D
## One fighter: moving, attacking, blocking, getting hit. Numbers come from
## fighters/<id>/fighter.json. Match calls step() on both fighters every physics frame.
##
## The body (fighters/<id>/body) is what the other player sees. What this fighter's own
## player sees is the hands (fighters/<id>/hands), which View shows using `state`.

signal launched(stats: Dictionary)
signal hurt(damage: float, blocked: bool)

enum State { READY, WINDUP, ACTIVE, RECOVER, BLOCK, DODGE, STUN, DIZZY, DOWN, WIN }

const GRAVITY := 18.0
const GUARD_MAX := 100.0
const METER_MAX := 100.0
const BUFFER := 0.18  ## a button pressed this early still counts
const DODGE_TIME := 0.32
const DODGE_SPEED := 8.5
const BLOCK_CHIP := 0.15  ## how much damage gets through a block

var info := {}
var pad: Pad
var opponent: Fighter
var state := State.READY
var move_id := ""  ## the attack being done: punch, fireball or giant
var stats := {}  ## that attack's numbers
var hand := "right"  ## which hand is punching
var timer := 0.0  ## seconds left in this state
var length := 1.0  ## how long this state lasts in all

var health := 100.0
var health_max := 100.0
var guard := GUARD_MAX
var meter := 0.0
var velocity := Vector3.ZERO
var walking := 0.0  ## 0..1, for animation
var body: FighterBody

var _wants := ""
var _wants_for := 0.0
var _landed_hit := false


static func create(id: String) -> Fighter:
	var f := Fighter.new()
	f.name = id.to_pascal_case()
	f.info = JSON.parse_string(FileAccess.get_file_as_string("res://fighters/%s/fighter.json" % id))
	f.info["id"] = id
	f.health_max = float(f.info["health"])
	f.body = FighterBody.new()
	f.body.setup(f)
	f.add_child(f.body)
	return f


## Ready for a new round. The fireball meter carries over.
func reset(at: Vector3) -> void:
	position = at
	velocity = Vector3.ZERO
	health = health_max
	guard = GUARD_MAX
	_wants = ""
	enter(State.READY)
	look_at_opponent()


## 0..1: how far through this state we are.
func progress() -> float:
	return clampf(1.0 - timer / maxf(length, 0.001), 0.0, 1.0)


func ahead() -> Vector3:
	var d := opponent.position - position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD


func look_at_opponent() -> void:
	var d := ahead()
	rotation.y = atan2(-d.x, -d.z)


func on_ground() -> bool:
	return position.y <= 0.001


func enter(next: State, seconds := 0.0) -> void:
	state = next
	timer = seconds
	length = seconds


func step(delta: float) -> void:
	timer -= delta
	if state == State.BLOCK:
		guard = minf(GUARD_MAX, guard + 6.0 * delta)
	elif state != State.DIZZY:
		guard = minf(GUARD_MAX, guard + 22.0 * delta)
	_remember_buttons(delta)
	match state:
		State.READY, State.BLOCK:
			_free(delta)
		State.WINDUP:
			_slide(delta, 12.0)
			if timer <= 0.0:
				_strike()
		State.ACTIVE:
			_slide(delta, 12.0)
			if move_id == "punch":
				_try_punch()
			if timer <= 0.0:
				enter(State.RECOVER, float(stats["recover"]))
		State.RECOVER, State.DODGE, State.STUN, State.DIZZY:
			_slide(delta, 4.0 if state == State.DODGE else 14.0)
			if timer <= 0.0:
				if state == State.DIZZY:
					guard = GUARD_MAX
				enter(State.READY)
		_:
			_slide(delta, 8.0)
	if not on_ground() or velocity.y > 0.0:
		velocity.y -= GRAVITY * delta
	position += velocity * delta
	if position.y <= 0.0:
		position.y = 0.0
		velocity.y = 0.0
	if state != State.DOWN:
		look_at_opponent()


func _remember_buttons(delta: float) -> void:
	_wants_for -= delta
	if _wants_for <= 0.0:
		_wants = ""
	for button: String in ["punch", "fire"]:
		if pad.get(button):
			_wants = button
			_wants_for = BUFFER


## Able to do anything: walk, block, sidestep, jump, attack.
func _free(delta: float) -> void:
	var forward := ahead()
	var right := forward.cross(Vector3.UP)
	if pad.block and on_ground():
		if state != State.BLOCK:
			enter(State.BLOCK)
		if absf(pad.move.x) > 0.6:
			velocity = right * signf(pad.move.x) * DODGE_SPEED
			enter(State.DODGE, DODGE_TIME)
			return
	elif state == State.BLOCK:
		enter(State.READY)

	if state == State.READY and _wants != "" and (on_ground() or _wants == "punch"):
		_attack("punch" if _wants == "punch" else ("giant" if meter >= METER_MAX else "fireball"))
		return
	if pad.jump and on_ground():
		velocity.y = float(info["jump"])

	var speed := float(info["speed"]) * (0.35 if state == State.BLOCK else 1.0)
	var go := (right * pad.move.x - forward * pad.move.y) * speed
	var grip := 45.0 if on_ground() else 10.0
	velocity.x = move_toward(velocity.x, go.x, grip * delta)
	velocity.z = move_toward(velocity.z, go.z, grip * delta)
	walking = clampf(Vector2(velocity.x, velocity.z).length() / float(info["speed"]), 0.0, 1.0)


func _slide(delta: float, drag: float) -> void:
	walking = 0.0
	if not on_ground():
		drag *= 0.2
	velocity.x = move_toward(velocity.x, 0.0, drag * delta)
	velocity.z = move_toward(velocity.z, 0.0, drag * delta)


func _attack(id: String) -> void:
	_wants = ""
	move_id = id
	stats = info["moves"][id]
	_landed_hit = false
	if id == "punch":
		hand = "left" if hand == "right" else "right"
	elif id == "giant":
		meter = 0.0
	enter(State.WINDUP, float(stats["windup"]))


func _strike() -> void:
	enter(State.ACTIVE, float(stats["active"]))
	if move_id == "punch":
		# Step into it, unless we're already nose to nose.
		if position.distance_to(opponent.position) > 2.1:
			velocity += ahead() * 4.0
	else:
		velocity -= ahead() * 1.5
		launched.emit(stats)


func _try_punch() -> void:
	if _landed_hit:
		return
	var gap := opponent.position - position
	if absf(gap.y) > 1.1 or Vector2(gap.x, gap.z).length() > float(stats["range"]):
		return
	_landed_hit = opponent.take_hit(stats, ahead(), self)


## Something hit us. Returns false if it missed because we were dodging or already down.
func take_hit(hit: Dictionary, push: Vector3, from: Fighter) -> bool:
	if state in [State.DODGE, State.DOWN, State.WIN]:
		return false
	var blocked := state == State.BLOCK
	var damage := float(hit["damage"]) * (BLOCK_CHIP if blocked else 1.0)
	health = maxf(0.0, health - damage)
	velocity = push * float(hit["push"]) * (0.6 if blocked else 1.0)
	from.meter = minf(METER_MAX, from.meter + float(hit["meter"]) * (0.4 if blocked else 1.0))
	meter = minf(METER_MAX, meter + float(hit["meter"]) * 0.5)
	if health <= 0.0:
		velocity += Vector3(0, 4, 0)
		enter(State.DOWN)
	elif blocked:
		guard -= float(hit["guard"])
		if guard <= 0.0:
			guard = 0.0
			enter(State.DIZZY, 1.4)
	else:
		enter(State.STUN, float(hit["stun"]))
	body.flash(Color(0.5, 0.8, 1.0) if blocked else Color.WHITE)
	hurt.emit(damage, blocked)
	return true
