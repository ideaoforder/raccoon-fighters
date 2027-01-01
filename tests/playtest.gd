extends Node
## A robot that plays the game: starts it, aims at the nearest rival, and throws.
## Fails (exit 1) if it can't win two rounds, or if losing doesn't end the game.
##
##   godot --headless --fixed-fps 60 res://tests/playtest.tscn
##   godot --fixed-fps 60 res://tests/playtest.tscn -- shots=/tmp/shots    # also saves screenshots

var shots := ""
var main: Main
var time := 0.0
var last_shot := -1.0


func _ready() -> void:
	seed(1)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shots="):
			shots = arg.trim_prefix("shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	_play()


func _process(delta: float) -> void:
	time += delta
	if shots == "":
		return
	# Only draw just before each screenshot; drawing is slow without a GPU. Needs --fixed-fps.
	RenderingServer.render_loop_enabled = time - last_shot >= 0.35
	if time - last_shot >= 0.45:
		last_shot = time
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%05.1f.png" % [shots, time])


func _play() -> void:
	await _wait(1.5)
	_touch(Vector2(700, 200))
	await _wait(0.1)
	_check(main.state == Main.State.FIGHTING, "tapping the screen starts round 1")
	while main.round_number < 3 and time < 120.0:
		_aim()
		await get_tree().physics_frame
	Input.action_release("fire")
	_check(main.round_number == 3, "the robot wins two rounds (took %.0fs, %d hearts left)" % [time, main.player.hearts])

	_tap("menu")
	await _wait(0.1)
	_check(get_tree().paused, "menu pauses")
	_tap("jump")
	await _wait(0.1)
	_check(not get_tree().paused, "A unpauses")

	_touch(Vector2(get_viewport().get_visible_rect().size.x - 50, 50))
	await _wait(0.1)
	_check(get_tree().paused, "the on-screen pause button pauses")
	_touch(Vector2(700, 200))
	await _wait(0.1)
	_check(not get_tree().paused, "a tap unpauses")

	# Now stand still and lose.
	var limit := time + 90.0
	while main.state != Main.State.OVER and time < limit:
		await get_tree().physics_frame
	_check(main.state == Main.State.OVER, "rivals can beat a raccoon who stands still")
	await _wait(0.6)
	print("PLAYTEST OK")
	get_tree().quit(0)


## Turn toward the nearest rival and hold fire once it's close to the crosshair.
func _aim() -> void:
	var player := main.player
	var nearest: Rival = null
	for rival: Rival in get_tree().get_nodes_in_group("rivals"):
		if nearest == null or rival.global_position.distance_to(player.global_position) \
				< nearest.global_position.distance_to(player.global_position):
			nearest = rival
	if nearest == null:
		Input.action_release("fire")
		return
	var to: Vector3 = player.camera.global_transform.affine_inverse() * (nearest.hit_zone()["at"] as Vector3)
	var turn := Vector2(atan2(to.x, -to.z), atan2(-to.y, Vector2(to.x, to.z).length()))
	player.look(turn.limit_length(0.08))
	if turn.length() < 0.15:
		Input.action_press("fire")
	else:
		Input.action_release("fire")


func _tap(action: String) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = pressed
		Input.parse_input_event(e)


## Taps a spot on the game's canvas (events arrive in window pixels, so convert).
func _touch(at: Vector2) -> void:
	at = get_viewport().get_screen_transform() * at
	for pressed: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = at
		e.pressed = pressed
		Input.parse_input_event(e)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		get_tree().quit(1)
