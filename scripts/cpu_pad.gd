class_name CpuPad
extends Pad
## The computer player. Higher levels think faster and block more. It sees what you
## see: it reacts to windups and fireballs, and doesn't peek at your buttons.

var level := 1
var me: Fighter
var them: Fighter

var _think := 0.5
var _plan := Vector2.ZERO
var _block_for := 0.0
var _noticed := false


func _init(at_level := 1) -> void:
	level = at_level


func poll(delta: float) -> void:
	clear()
	if me == null or them == null:
		return
	var distance := me.position.distance_to(them.position)
	_block_for -= delta
	_react(distance)
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(0.35, 0.75) * (1.25 - 0.13 * level)
		_decide(distance)
	block = _block_for > 0.0
	move = _plan


## Something's coming! Maybe block, jump, or step aside. One chance per attack.
func _react(distance: float) -> void:
	var danger := them.state == Fighter.State.WINDUP and (distance < 3.3 or them.move_id != "punch")
	for ball: Fireball in me.get_tree().get_nodes_in_group("fireballs"):
		danger = danger or (ball.owner_fighter == them and ball.position.distance_to(me.position) < 4.0)
	if not danger:
		_noticed = false
		return
	if _noticed:
		return
	_noticed = true
	if randf() > 0.2 + 0.13 * level:
		return
	if them.move_id == "punch" or randf() < 0.5:
		_block_for = randf_range(0.4, 0.7)
		_plan = Vector2.ZERO
	elif randf() < 0.5:
		jump = true
	else:
		_block_for = 0.1
		_plan = Vector2([-1.0, 1.0].pick_random(), 0)


func _decide(distance: float) -> void:
	_plan = Vector2(randf_range(-1, 1), 0)
	var eager := 0.35 + 0.1 * level
	if distance < 2.8:
		if them.state == Fighter.State.BLOCK and randf() < 0.4:
			_plan.y = 1.0
		elif randf() < eager + 0.15:
			punch = true
			_think = minf(_think, 0.3)
		elif randf() < 0.4:
			_plan.y = 1.0
	elif randf() < eager * (0.6 if distance < 4.0 else 1.0):
		fire = true
	else:
		_plan.y = -1.0 if randf() < 0.75 else 0.5
