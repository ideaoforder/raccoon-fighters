class_name Main
extends Node3D
## Runs the game: title screen, rounds of rivals (rounds.json), pausing, game over.

enum State { TITLE, FIGHTING, BETWEEN, OVER }

const HELP := "WASD to move  ·  mouse to look  ·  click to throw  ·  Space to jump\n" \
		+ "Controller: sticks, right trigger, A"

var state := State.TITLE
var round_number := 0
var player: Player
var hud := Hud.new()
var yard := Yard.new()

var _rounds: Array = []
var _max_at_once := 4
var _waiting: Array = []  ## rivals still to come this round
var _standing := 0  ## rivals in the yard, or on their way out of a can
var _next_spawn := 0.0
var _had_mouse := false
var _over_for := 0.0


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rounds.json"))
	_rounds = data["rounds"]
	_max_at_once = int(data.get("max_at_once", 4))
	add_child(yard)
	player = Player.new()
	player.position = Vector3(0, 0.1, 9)
	add_child(player)
	player.hurt.connect(_on_hurt)
	add_child(hud)
	var touch := TouchControls.new()
	touch.player = player
	add_child(touch)
	hud.screen("RACCOON FIGHTERS", "Click, tap, or press A to start\n\n" + HELP)


func _unhandled_input(event: InputEvent) -> void:
	var go := event.is_action_pressed("fire") or event.is_action_pressed("jump") \
			or (event is InputEventScreenTouch and event.is_pressed())
	if get_tree().paused:
		if go or event.is_action_pressed("menu"):
			_grab_mouse(event)
			get_tree().paused = false
			hud.clear()
	elif state == State.TITLE and go:
		_grab_mouse(event)
		_start_round(1)
	elif state == State.OVER and go and _over_for > 1.0:
		get_tree().reload_current_scene()
	elif event.is_action_pressed("menu") and state in [State.FIGHTING, State.BETWEEN]:
		_pause()
	elif event is InputEventMouseButton and event.is_pressed():
		_grab_mouse(event)


## Only mouse clicks grab the pointer; touch and controllers don't need it.
func _grab_mouse(event: InputEvent) -> void:
	if event is InputEventMouseButton and Time.get_ticks_msec() - TouchControls.last_touch > 1000:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _pause() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_had_mouse = false
	get_tree().paused = true
	hud.screen("PAUSED", "Click, tap, or press A to keep going\n\n" + HELP)


func _process(delta: float) -> void:
	# In a browser, Esc lets go of the mouse without telling the game. Pause when that happens.
	var has_mouse := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if _had_mouse and not has_mouse and not get_tree().paused and state != State.OVER:
		_pause()
	_had_mouse = has_mouse
	if get_tree().paused:
		return
	if state == State.OVER:
		_over_for += delta
	if state == State.FIGHTING:
		_next_spawn -= delta
		if _next_spawn <= 0.0 and not _waiting.is_empty() and _standing < _max_at_once:
			_next_spawn = 1.1
			_spawn(_waiting.pop_front())


func _start_round(number: int) -> void:
	round_number = number
	state = State.FIGHTING
	player.frozen = false
	hud.show_crosshair = true
	hud.round_text = "Round %d" % number
	hud.shout("ROUND %d" % number)
	# Past the last one in the file, repeat it with an extra scamp each time.
	_waiting = (_rounds[mini(number, _rounds.size()) - 1] as Array).duplicate()
	for i in number - _rounds.size():
		_waiting.append("scamp")
	_next_spawn = 1.0


func _spawn(id: String) -> void:
	_standing += 1
	# Any can, as long as it isn't right next to you.
	var cans := range(yard.can_tops.size()).filter(
		func(i: int) -> bool: return yard.can_tops[i].distance_to(player.global_position) > 8.0)
	var top := yard.open_can(cans.pick_random())
	await get_tree().create_timer(0.4, false).timeout
	var rival := Rival.create(id, player)
	rival.position = top
	var inward := -Vector3(top.x, 0, top.z).normalized()
	rival.velocity = inward * 4.0 + Vector3(0, 6.5, 0)
	rival.knocked_out.connect(_on_knocked_out)
	add_child(rival)
	Fireball.burst(self, top, 10, Color(0.6, 0.65, 0.6), 3.0)


func _on_knocked_out() -> void:
	_standing -= 1
	if _standing > 0 or not _waiting.is_empty() or state != State.FIGHTING:
		return
	state = State.BETWEEN
	hud.shout("YOU WIN ROUND %d!" % round_number, 2.0)
	player.hearts = mini(player.hearts + 1, Player.MAX_HEARTS)
	hud.hearts = player.hearts
	await get_tree().create_timer(2.5, false).timeout
	_start_round(round_number + 1)


func _on_hurt(hearts_left: int) -> void:
	hud.ouch(hearts_left)
	if hearts_left > 0:
		return
	state = State.OVER
	player.frozen = true
	_waiting.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.screen("SINGED!", "You made it to round %d\n\nClick, tap, or press A to try again" % round_number)
