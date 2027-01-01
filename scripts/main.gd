class_name Main
extends Node3D
## Title screen, menus, joining, and pausing. Match does the fighting.

enum State { MENU, JOINING, FIGHTING }

## Who plays. Player 1 is first. These are folders in fighters/.
const FIGHTERS := ["raccoon", "dummy"]
const MAX_LEVEL := 6

var state := State.MENU
var fight: Match
var hud := Hud.new()
var touch := TouchControls.new()
var level := 1  ## the computer gets a bit tougher each time you beat it

var _menu := CanvasLayer.new()
var _title := Label.new()
var _subtitle := Label.new()
var _buttons := VBoxContainer.new()
var _pause_button := Button.new()
var _sources: Array[String] = []  ## who has joined, in order
var _ignore: Array[String] = []  ## still holding the button that got them here
var _camera := Camera3D.new()
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(Arena.new())
	_camera.fov = 50
	_camera.cull_mask = 1 | View.body_layer(0) | View.body_layer(1)
	add_child(_camera)
	add_child(hud)
	add_child(touch)
	_build_menu()
	show_title()


func _process(delta: float) -> void:
	_t += delta
	if state != State.FIGHTING:
		var a := _t * 0.12 + 1.2
		_camera.look_at_from_position(Vector3(sin(a) * 6.6, 2.0, cos(a) * 6.6), Vector3(0, 1.7, 0))
	if state == State.JOINING:
		_look_for_players()


func _unhandled_input(event: InputEvent) -> void:
	var start: bool = event is InputEventJoypadButton and event.is_pressed() \
			and (event as InputEventJoypadButton).button_index == JOY_BUTTON_START
	if not (start or event.is_action_pressed("ui_cancel") and not event is InputEventJoypadButton):
		return
	if state == State.JOINING:
		show_title()
	elif state == State.FIGHTING and fight.phase != Match.Phase.DONE:
		if get_tree().paused:
			resume()
		else:
			pause()


# --- Screens --------------------------------------------------------------------

func show_title() -> void:
	# Two computer fighters spar behind the menu.
	_new_fight([CpuPad.new(3), CpuPad.new(3)], 0)
	state = State.MENU
	hud.fight = null
	_screen("RACCOON FIGHTERS", "", [["1 PLAYER", start_solo], ["2 PLAYERS", start_joining]])


func start_solo() -> void:
	_start([HumanPad.new("any"), CpuPad.new(level)], 1, ["RACCOON", "%s  (LEVEL %d)" % [_name_of(1), level]])


func start_joining() -> void:
	state = State.JOINING
	_sources.clear()
	_ignore = HumanPad.all_sources().filter(HumanPad.is_pressing)
	TouchControls.wait_for_join(true)
	_show_join()


func pause() -> void:
	get_tree().paused = true
	touch.let_go()
	_screen("PAUSED", "", [["KEEP FIGHTING", resume], ["QUIT", show_title]])


func resume() -> void:
	get_tree().paused = false
	_menu.visible = false


func _on_finished(winner: int) -> void:
	if state != State.FIGHTING:
		show_title()  # the demo ended; start another
		return
	touch.visible = false
	var solo := fight.views.size() == 1
	var title := "%s WINS!" % _name_of(winner)
	var subtitle := ""
	if solo:
		title = "YOU WIN!" if winner == 0 else "SINGED!"
		if winner == 0 and level < MAX_LEVEL:
			level += 1
			subtitle = "%s learned a few things. Now it's level %d." % [_name_of(1).capitalize(), level]
	_screen(title, subtitle, [["REMATCH", start_solo if solo else _start_versus], ["MENU", show_title]])


# --- Two players joining ----------------------------------------------------------

func _look_for_players() -> void:
	for source in HumanPad.all_sources():
		if not HumanPad.is_pressing(source):
			_ignore.erase(source)
		elif source not in _ignore and source not in _sources:
			_sources.append(source)
			if _sources.size() == 2:
				_start_versus()
				return
			_show_join()


func _show_join() -> void:
	var who := "PLAYER %d" % (_sources.size() + 1)
	var lines := "%s: press any attack button\n\n" % who
	lines += "Controller: any face button      Touch: tap the screen\n"
	lines += "Keyboard, left side: F or G      Keyboard, right side: J or K"
	_screen("YOU'RE THE %s" % _name_of(_sources.size()), lines, [])


func _start_versus() -> void:
	_start([HumanPad.new(_sources[0]), HumanPad.new(_sources[1])], 2, ["P1  %s" % _name_of(0), "P2  %s" % _name_of(1)])


# --- Plumbing ---------------------------------------------------------------------

func _start(pads: Array, view_count: int, names: Array) -> void:
	_new_fight(pads, view_count)
	state = State.FIGHTING
	hud.names = names
	hud.fight = fight
	hud.tip = "Block + left or right = sidestep.   Jump over fireballs.   Too much blocking makes you dizzy!"
	_menu.visible = false
	_pause_button.visible = true
	touch.visible = true
	_camera.current = false


func _new_fight(pads: Array, view_count: int) -> void:
	get_tree().paused = false
	TouchControls.wait_for_join(false)
	touch.let_go()
	touch.visible = false
	_pause_button.visible = false
	hud.shout("", 0.0)
	if fight:
		fight.queue_free()
	fight = Match.new()
	fight.setup(FIGHTERS, pads, view_count)
	if view_count > 0:
		fight.announce.connect(hud.shout)
		hud.shout("ROUND 1", 1.3)
	else:
		_camera.make_current()
	fight.finished.connect(_on_finished, CONNECT_DEFERRED)
	add_child(fight)


func _name_of(index: int) -> String:
	return str(fight.fighters[index].info["name"]).to_upper()


func _build_menu() -> void:
	_menu.layer = 10
	add_child(_menu)
	var shade := ColorRect.new()
	shade.color = Color(0.09, 0.05, 0.18, 0.5)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 26)
	_menu.add_child(box)
	for label: Label in [_title, _subtitle]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	Hud.style(_title, 92)
	Hud.style(_subtitle, 26)
	_buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_buttons.add_theme_constant_override("separation", 14)
	box.add_child(_buttons)

	var corner := CanvasLayer.new()
	corner.layer = 6
	add_child(corner)
	_pause_button.text = "II"
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.custom_minimum_size = Vector2(56, 48)
	_pause_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_pause_button.offset_left = -28
	_pause_button.offset_right = 28
	_pause_button.offset_top = 88
	_pause_button.pressed.connect(pause)
	_paint(_pause_button, 20)
	corner.add_child(_pause_button)


## choices: [[text, what to do], ...]. The first one is picked to begin with.
func _screen(title: String, subtitle: String, choices: Array) -> void:
	_menu.visible = true
	_title.text = title
	_subtitle.text = subtitle
	_subtitle.visible = subtitle != ""
	for old in _buttons.get_children():
		_buttons.remove_child(old)
		old.queue_free()
	for choice: Array in choices:
		var button := Button.new()
		button.text = choice[0]
		button.custom_minimum_size = Vector2(360, 72)
		button.pressed.connect(choice[1], CONNECT_DEFERRED)
		_paint(button, 32)
		_buttons.add_child(button)
	if not choices.is_empty():
		(_buttons.get_child(0) as Button).grab_focus()


func _paint(button: Button, font_size: int) -> void:
	Hud.style(button, font_size)
	for look: Array in [["normal", "4a3670"], ["hover", "6a4fa0"], ["pressed", "e0463a"], ["focus", "ffb52e"]]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(look[1])
		if look[0] == "focus":
			box.draw_center = false
			box.border_color = Color(look[1])
			box.set_border_width_all(5)
		button.add_theme_stylebox_override(look[0], box)
