extends Node
## Robots that test the fight. Exits 1 if anything's wrong.
##
##   godot --headless --fixed-fps 60 res://tests/playtest.tscn
##   godot --fixed-fps 60 res://tests/playtest.tscn -- shots=/tmp/shots    # also saves screenshots

var main: Main
var shots := ""
var failed := false


## A pad the test presses buttons on.
class TestPad extends Pad:
	var hold_block := false
	var hold_move := Vector2.ZERO
	var press := ""

	func poll(_delta: float) -> void:
		clear()
		block = hold_block
		move = hold_move
		if press:
			set(press, true)
			press = ""


func _ready() -> void:
	seed(1)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shots="):
			shots = arg.trim_prefix("shots=")
			DirAccess.make_dir_recursive_absolute(shots)
			RenderingServer.render_loop_enabled = false  # only draw for screenshots; needs --fixed-fps
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _wait(3.5)
	await _shot("title")
	await _rules()
	await _menus()
	await _levels()
	print("PLAYTEST FAILED" if failed else "PLAYTEST OK")
	get_tree().quit(1 if failed else 0)


func _rules() -> void:
	var a := TestPad.new()
	var b := TestPad.new()
	main._start([a, b], 2, ["P1  RACCOON", "P2  PRACTICE DUMMY"])
	var fight := main.fight
	var p1 := fight.fighters[0]
	var p2 := fight.fighters[1]
	await _wait(2.3)
	_check(fight.phase == Match.Phase.FIGHT, "the round starts")
	_check(fight.views.size() == 2, "two players get two views")
	await _shot("split_ready")

	a.press = "fire"
	await _wait(0.28)
	await _shot("split_windup")
	await _wait(0.25)
	await _shot("split_fireball")
	await _wait(1.2)
	_check(p2.health < p2.health_max, "a fireball hits someone standing still")

	_place(p1, p2, 5.0)
	a.press = "fire"
	await _wait(0.5)
	b.press = "jump"
	await _wait(1.0)
	_check(p2.health == p2.health_max, "you can jump over a fireball")

	_place(p1, p2, 5.0)
	a.press = "fire"
	await _wait(0.6)
	b.hold_block = true
	b.hold_move = Vector2(1, 0)
	await _wait(0.1)
	b.hold_block = false
	b.hold_move = Vector2.ZERO
	await _wait(1.0)
	_check(p2.health == p2.health_max, "you can sidestep a fireball")

	_place(p1, p2, 5.0)
	a.press = "fire"
	await _wait(0.1)
	b.press = "fire"
	await _wait(1.5)
	_check(p1.health == p1.health_max and p2.health == p2.health_max, "fireballs cancel out")

	_place(p1, p2, 2.0)
	a.press = "punch"
	await _wait(0.17)
	await _shot("split_punch")
	await _wait(0.5)
	_check(p2.health < p2.health_max, "a punch lands up close")
	_place(p1, p2, 5.0)
	a.press = "punch"
	await _wait(0.6)
	_check(p2.health == p2.health_max, "a punch misses from far away")

	_place(p1, p2, 2.0)
	b.hold_block = true
	await _wait(0.1)
	a.press = "punch"
	await _wait(0.2)
	await _shot("split_block")
	_check(p2.health > p2.health_max - 2.0 and p2.health < p2.health_max, "blocking stops most of a punch")
	for i in 20:
		_close(p1, p2, 2.0)
		a.press = "punch"
		await _wait(0.45)
		if p2.state == Fighter.State.DIZZY:
			break
	_check(p2.state == Fighter.State.DIZZY, "blocking too much makes you dizzy")
	b.hold_block = false

	_place(p1, p2, 5.0)
	p1.meter = 100.0
	a.press = "fire"
	await _wait(0.95)
	await _shot("split_giant")
	await _wait(1.0)
	_check(p2.health < p2.health_max - 20.0, "a full meter throws a giant fireball")

	for i in 2:
		while fight.phase != Match.Phase.FIGHT:
			await get_tree().physics_frame
		p2.health = 1.0
		_close(p1, p2, 2.0)
		a.press = "punch"
		await _wait(1.0)
		if i == 0:
			await _shot("split_ko")
	await _wait(2.5)
	_check(fight.phase == Match.Phase.DONE and fight.wins == [2, 0], "two knockouts win the match")
	await _shot("win_screen")


func _menus() -> void:
	main.show_title()
	await _wait(0.2)
	_key(KEY_ENTER)
	await _wait(0.2)
	_check(main.state == Main.State.FIGHTING and main.fight.views.size() == 1, "Enter on the title starts a solo game")
	_key(KEY_ESCAPE)
	await _wait(0.1)
	_check(get_tree().paused, "Esc pauses")
	_key(KEY_ESCAPE)
	await _wait(0.1)
	_check(not get_tree().paused, "Esc unpauses")
	await _wait(2.0)
	_finger(0, Vector2(250, 150), true)
	await _wait(0.1)
	_check(main.fight.fighters[0].state == Fighter.State.WINDUP, "the on-screen punch button punches")
	await _shot("solo_touch")
	_finger(0, Vector2(250, 150), false)

	main.show_title()
	await _wait(0.1)
	main.start_joining()
	await _wait(0.1)
	await _shot("join")
	_key(KEY_F)
	await _wait(0.1)
	_check(main._sources == (["keys_left"] as Array[String]), "left keyboard joins as player 1")
	_key(KEY_K)
	await _wait(0.1)
	_check(main.fight.views.size() == 2, "right keyboard joins as player 2, and the fight starts")


## Computer against computer: matches end, and higher levels are better.
func _levels() -> void:
	var tough := 0
	var longest := 0.0
	for i in 9:
		main._start([CpuPad.new(1), CpuPad.new(6)], 1, ["LEVEL 1", "LEVEL 6"])
		main.fight.finished.disconnect(main._on_finished)
		var took := 0.0
		while main.fight.phase != Match.Phase.DONE and took < 240.0:
			await get_tree().physics_frame
			took += 1.0 / 60.0
			if i == 0 and is_equal_approx(fmod(took, 4.0), 0.0):
				await _shot("cpu_%02d" % int(took))
		longest = maxf(longest, took)
		tough += 1 if main.fight.wins[1] >= 2 else 0
	_check(longest < 240.0, "every match ends (longest took %.0fs)" % longest)
	_check(tough >= 6, "level 6 beats level 1 (%d of 9)" % tough)


# --- Helpers ----------------------------------------------------------------------

## Full health, nothing in the air, this far apart.
func _place(p1: Fighter, p2: Fighter, gap: float) -> void:
	for ball: Fireball in main.fight.fireballs():
		ball.pop()
	main.fight.clock = 60.0
	p1.reset(Vector3(0, 0, gap / 2.0))
	p2.reset(Vector3(0, 0, -gap / 2.0))


func _close(p1: Fighter, p2: Fighter, gap: float) -> void:
	p1.position = Vector3(0, 0, gap / 2.0)
	p2.position = Vector3(0, 0, -gap / 2.0)


func _key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = pressed
		Input.parse_input_event(e)
		await get_tree().create_timer(0.05).timeout


## Touch a spot, measured back from the bottom right corner.
func _finger(index: int, from_corner: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = pressed
	e.position = get_viewport().get_screen_transform() * (get_viewport().get_visible_rect().size - from_corner)
	Input.parse_input_event(e)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(title: String) -> void:
	if shots == "":
		return
	get_tree().paused = true
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, title])
	RenderingServer.render_loop_enabled = false
	get_tree().paused = false


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	failed = failed or not ok
