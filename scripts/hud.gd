class_name Hud
extends CanvasLayer
## Hearts, round counter, crosshair, and the big messages in the middle.

const HEART := [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
const PIXEL := 6.0

var hearts := Player.MAX_HEARTS
var round_text := ""
var show_crosshair := false

var _canvas := Control.new()
var _shade := ColorRect.new()
var _title := Label.new()
var _subtitle := Label.new()
var _ouch := 0.0
var _message_for := 0.0


func _ready() -> void:
	_shade.color = Color(0.09, 0.05, 0.18, 0.55)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)
	_style(_title, 84, 0.16, 0.34)
	_style(_subtitle, 28, 0.35, 0.62)


func _style(label: Label, size: int, top: float, bottom: float) -> void:
	label.anchor_right = 1.0
	label.anchor_top = top
	label.anchor_bottom = bottom
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if label == _title else VERTICAL_ALIGNMENT_TOP
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("fff2d0"))
	label.add_theme_color_override("font_outline_color", Color("2a1a3c"))
	label.add_theme_constant_override("outline_size", int(size / 3.5))
	add_child(label)


## A message that stays until the next one (title screen, pause, game over).
func screen(title: String, subtitle: String) -> void:
	_shade.visible = true
	_title.text = title
	_subtitle.text = subtitle
	_message_for = INF


## A message that goes away by itself.
func shout(title: String, seconds := 1.6) -> void:
	clear()
	_title.text = title
	_message_for = seconds


func clear() -> void:
	_shade.visible = false
	_title.text = ""
	_subtitle.text = ""
	_message_for = 0.0


func ouch(hearts_left: int) -> void:
	hearts = hearts_left
	_ouch = 1.0


func _process(delta: float) -> void:
	_ouch = maxf(0.0, _ouch - delta * 2.0)
	if _message_for > 0.0 and _message_for != INF:
		_message_for -= delta
		if _message_for <= 0.0:
			clear()
	_canvas.queue_redraw()


func _draw_hud() -> void:
	var size := _canvas.size
	if _ouch > 0.0:
		_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.7, 0.3, 1.0, _ouch * 0.35))
	if not show_crosshair:
		return
	for i in Player.MAX_HEARTS:
		_draw_heart(Vector2(28 + i * (8 * PIXEL), 26), Color("ff4d5e") if i < hearts else Color(0, 0, 0, 0.45))
	var font := ThemeDB.fallback_font
	var at := Vector2(28, 102)
	_canvas.draw_string_outline(font, at, round_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, Color("2a1a3c"))
	_canvas.draw_string(font, at, round_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("fff2d0"))
	var middle := size / 2.0
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_canvas.draw_line(middle + d * 6, middle + d * 17, Color(0.1, 0.05, 0.2, 0.6), 6.0)
		_canvas.draw_line(middle + d * 7, middle + d * 16, Color(1, 1, 1, 0.9), 3.0)


func _draw_heart(at: Vector2, color: Color) -> void:
	for y in HEART.size():
		for x in HEART[y].length():
			if HEART[y][x] == "#":
				_canvas.draw_rect(Rect2(at + Vector2(x, y) * PIXEL, Vector2.ONE * PIXEL), color)
