class_name Hud
extends CanvasLayer
## Health bars, guard, fireball meter, round wins, the clock, and the big messages.

const INK := Color("2a1a3c")
const CREAM := Color("fff2d0")
const BAR_HEIGHT := 30.0

var fight: Match  ## null hides the bars
var names := ["", ""]
var tip := ""

var _canvas := Control.new()
var _message := Label.new()
var _message_for := 0.0
var _ghost := [1.0, 1.0]  ## the pale bit of the bar that drains after a hit
var _t := 0.0


func _ready() -> void:
	layer = 2
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)
	_message.set_anchors_preset(Control.PRESET_FULL_RECT)
	_message.anchor_top = 0.14
	_message.anchor_bottom = 0.4
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style(_message, 96)
	add_child(_message)


static func style(label: Control, font_size: int) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", CREAM)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", int(font_size / 3.5))


func shout(text: String, seconds: float) -> void:
	_message.text = text
	_message_for = seconds


func _process(delta: float) -> void:
	_t += delta
	_message_for -= delta
	if _message_for <= 0.0:
		_message.text = ""
	if fight:
		for i in 2:
			var now := fight.fighters[i].health / fight.fighters[i].health_max
			_ghost[i] = maxf(now, move_toward(_ghost[i], now, delta * 0.35))
	_canvas.queue_redraw()


func _draw_hud() -> void:
	if fight == null:
		return
	var size := _canvas.size
	if fight.views.size() == 2:
		_canvas.draw_rect(Rect2(size.x / 2.0 - 2, 0, 4, size.y), INK)
	var width := minf(size.x * 0.4, 560.0)
	for i in 2:
		_draw_side(i, size.x / 2.0, width)
	# Clock
	var text := str(ceili(fight.clock))
	_canvas.draw_rect(Rect2(size.x / 2.0 - 44, 16, 88, 62), INK)
	_text(text, Vector2(size.x / 2.0 - 44, 62), 88, HORIZONTAL_ALIGNMENT_CENTER, 44,
		Color("ff6a5e") if fight.clock < 10.0 else CREAM)
	if tip and fight.round_number == 1 and fight.clock > Match.ROUND_TIME - 10.0:
		_text(tip, Vector2(0, size.y - 20), size.x, HORIZONTAL_ALIGNMENT_CENTER, 20, CREAM)


## Bars grow out from the clock, so player 2's are a mirror image of player 1's.
func _draw_side(i: int, middle: float, width: float) -> void:
	var f := fight.fighters[i]
	var now := f.health / f.health_max
	_bar(i, middle, 20, width, BAR_HEIGHT, 1.0, INK, 4)
	_bar(i, middle, 20, width, BAR_HEIGHT, _ghost[i], Color("ffe9c9"))
	_bar(i, middle, 20, width, BAR_HEIGHT, now, Color("ff5a4e") if now < 0.3 else Color("7ed957"))
	# Guard: runs out if you block too much.
	_bar(i, middle, 56, width * 0.6, 8, 1.0, INK, 3)
	_bar(i, middle, 56, width * 0.6, 8, f.guard / Fighter.GUARD_MAX,
		Color("ff5a4e") if f.state == Fighter.State.DIZZY else Color("8fd3ff"))

	var side := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	var left := middle - 52 - width if i == 0 else middle + 52
	_text(names[i], Vector2(left, 84), width, side, 22, CREAM)
	for w in Match.WINS_NEEDED:
		var x := middle + (-66 - w * 26 if i == 0 else 66 + w * 26)
		_canvas.draw_rect(Rect2(x - 10, 72, 20, 20), INK)
		_canvas.draw_rect(Rect2(x - 7, 75, 14, 14), Color("ffc93c") if fight.wins[i] > w else Color(1, 1, 1, 0.15))

	# Fireball meter.
	var full := f.meter >= Fighter.METER_MAX
	var meter_width := width * 0.6
	var x := middle - 52 - width if i == 0 else middle + 52 + width - meter_width
	var y := 100.0
	_canvas.draw_rect(Rect2(x - 4, y - 4, meter_width + 8, 22), INK)
	var fill := meter_width * f.meter / Fighter.METER_MAX
	var color := Color(f.info["fire"][1])
	if full:
		color = color.lerp(Color.WHITE, 0.5 + 0.5 * sin(_t * 10.0))
	_canvas.draw_rect(Rect2(x if i == 0 else x + meter_width - fill, y, fill, 14), color)
	if full:
		_text("GIANT FIREBALL READY!", Vector2(left, y + 40), width, side, 20, CREAM)


func _bar(i: int, middle: float, y: float, width: float, height: float, amount: float, color: Color, grow := 0.0) -> void:
	var w := width * clampf(amount, 0.0, 1.0)
	var x := middle - 52 - w if i == 0 else middle + 52
	_canvas.draw_rect(Rect2(x, y, w, height).grow(grow), color)


func _text(text: String, at: Vector2, width: float, side: HorizontalAlignment, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	_canvas.draw_string_outline(font, at, text, side, width, size, int(size / 3.0), INK)
	_canvas.draw_string(font, at, text, side, width, size, color)
