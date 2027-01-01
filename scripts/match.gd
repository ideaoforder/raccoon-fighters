class_name Match
extends Node3D
## One match between two fighters: rounds, the clock, who hit whom. Best of three.
## Pads say who's driving (HumanPad, CpuPad, ...). `views` is how many people are watching
## through a fighter's eyes: 0 for the title screen demo, 1 for solo, 2 for split screen.

signal announce(title: String, seconds: float)
signal finished(winner: int)

enum Phase { INTRO, FIGHT, ROUND_OVER, DONE }

const ROUND_TIME := 60.0
const WINS_NEEDED := 2
const CLOSEST := 1.9  ## fighters can't get nearer than this
const START := 2.3

var fighters: Array[Fighter] = []
var pads: Array[Pad] = []
var views: Array[View] = []
var wins := [0, 0]
var round_number := 0
var phase := Phase.INTRO
var clock := ROUND_TIME

var _phase_for := 0.0
var _said_fight := false
var _freeze := 0.0  ## a tiny pause when a hit lands, so it feels solid


func setup(ids: Array, with_pads: Array, view_count: int) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	pads.assign(with_pads)
	for i in 2:
		var f := Fighter.create(ids[i])
		f.pad = pads[i]
		fighters.append(f)
		add_child(f)
		f.body.set_layer(View.body_layer(i))
		f.launched.connect(_on_launched.bind(f))
		f.hurt.connect(_on_hurt.bind(i))
	for i in 2:
		fighters[i].opponent = fighters[1 - i]
		if pads[i] is CpuPad:
			(pads[i] as CpuPad).me = fighters[i]
			(pads[i] as CpuPad).them = fighters[1 - i]
	for i in view_count:
		var view := View.new()
		view.setup(fighters[i], i, view_count)
		views.append(view)
		add_child(view)
	_start_round()


func _start_round() -> void:
	round_number += 1
	clock = ROUND_TIME
	_clear_fireballs()
	fighters[0].reset(Vector3(0, 0, START))
	fighters[1].reset(Vector3(0, 0, -START))
	phase = Phase.INTRO
	_phase_for = 2.0
	_said_fight = false
	announce.emit("FINAL ROUND" if wins == [1, 1] else "ROUND %d" % (wins[0] + wins[1] + 1), 1.3)


func _physics_process(delta: float) -> void:
	for pad in pads:
		pad.poll(delta)
		if phase != Phase.FIGHT:
			pad.clear()
	if _freeze > 0.0:
		_freeze -= delta
		return
	_phase_for -= delta
	match phase:
		Phase.INTRO:
			if _phase_for <= 0.6 and not _said_fight:
				_said_fight = true
				announce.emit("FIGHT!", 0.8)
			if _phase_for <= 0.0:
				phase = Phase.FIGHT
		Phase.FIGHT:
			clock = maxf(0.0, clock - delta)
		Phase.ROUND_OVER:
			if _phase_for <= 0.0:
				_next()
	for f in fighters:
		f.step(delta)
	_keep_apart()
	_step_fireballs(delta)
	if phase == Phase.FIGHT:
		_check_round_over()
	for f in fighters:
		f.body.animate(delta)
	for view in views:
		view.animate(delta)


## Stay inside the ring, and out of each other's laps.
func _keep_apart() -> void:
	var a := fighters[0]
	var b := fighters[1]
	var gap := Vector3(b.position.x - a.position.x, 0, b.position.z - a.position.z)
	if gap.length() < CLOSEST and a.state != Fighter.State.DOWN and b.state != Fighter.State.DOWN:
		var push := a.ahead() * (CLOSEST - gap.length()) / 2.0
		a.position -= push
		b.position += push
	for f in fighters:
		var flat := Vector2(f.position.x, f.position.z).limit_length(Arena.RING)
		f.position = Vector3(flat.x, f.position.y, flat.y)


func _on_launched(stats: Dictionary, from: Fighter) -> void:
	Fireball.launch(self, from, stats)


func _step_fireballs(delta: float) -> void:
	var balls: Array = fireballs()
	for ball: Fireball in balls:
		if ball.step(delta) and ball.target.take_hit(ball.stats, ball.velocity.normalized(), ball.owner_fighter):
			ball.pop()
	# Two that meet cancel out, unless one's a giant: it eats the little one.
	for a: Fireball in balls:
		for b: Fireball in balls:
			if a.done or b.done or a.owner_fighter == b.owner_fighter:
				continue
			if a.position.distance_to(b.position) < a.size() + b.size() + 0.25:
				if not a.is_giant() or b.is_giant():
					a.pop()
				if not b.is_giant() or a.is_giant():
					b.pop()


func fireballs() -> Array:
	return get_children().filter(func(n: Node) -> bool: return n is Fireball and not (n as Fireball).done)


func _clear_fireballs() -> void:
	for ball: Fireball in fireballs():
		ball.pop()


func _on_hurt(damage: float, blocked: bool, who: int) -> void:
	_freeze = 0.03 if blocked else clampf(damage * 0.008, 0.05, 0.16)
	var f := fighters[who]
	Fireball.burst(self, f.position + f.ahead() * 0.5 + Vector3(0, 1.3, 0), 8 if blocked else 14,
		Color("9fd8ff") if blocked else Color("fff3b0"), 3.5)
	if who < views.size():
		views[who].shake(0.3 if blocked else clampf(damage / 12.0, 0.5, 1.5))


func _check_round_over() -> void:
	var down := [fighters[0].state == Fighter.State.DOWN, fighters[1].state == Fighter.State.DOWN]
	if not down[0] and not down[1] and clock > 0.0:
		return
	# Whoever has more of their health left wins. Dead even means the round doesn't count.
	var left := [fighters[0].health / fighters[0].health_max, fighters[1].health / fighters[1].health_max]
	var winner := -1
	if not is_equal_approx(left[0], left[1]):
		winner = 0 if left[0] > left[1] else 1
		wins[winner] += 1
		if fighters[winner].state != Fighter.State.DOWN:
			fighters[winner].enter(Fighter.State.WIN)
	phase = Phase.ROUND_OVER
	_phase_for = 2.6
	_clear_fireballs()
	announce.emit("DRAW!" if winner < 0 else ("TIME!" if clock <= 0.0 else "K.O.!"), 2.0)


func _next() -> void:
	for i in 2:
		if wins[i] >= WINS_NEEDED:
			phase = Phase.DONE
			finished.emit(i)
			return
	_start_round()
