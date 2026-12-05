class_name CityHallHud
extends CanvasLayer
## Minimal overlay for the City Hall showcase: five stage pips (key P), a sun/moon (key N),
## a centre dot, and a home button while the mouse is free. No words.

signal home_pressed

const INK := Color(0.16, 0.17, 0.16, 0.85)
const PAPER := Color(0.97, 0.95, 0.9, 0.82)
const SAGE := Color(0.45, 0.6, 0.47)

var _stage := 3
var _night := false
var _draw: Control
var _home: Button


func _ready() -> void:
	layer = 6
	_draw = Control.new()
	_draw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_paint)
	add_child(_draw)
	_home = Button.new()
	_home.text = "⌂"
	_home.add_theme_font_size_override("font_size", 28)
	_home.custom_minimum_size = Vector2(56, 56)
	_home.position = Vector2(24, 24)
	_home.visible = false
	_home.pressed.connect(func(): home_pressed.emit())
	add_child(_home)


func set_stage(s: int) -> void:
	_stage = s
	if _draw:
		_draw.queue_redraw()


func set_night(n: bool) -> void:
	_night = n
	if _draw:
		_draw.queue_redraw()


func set_free(free: bool) -> void:
	# no home screen while the City Hall is the whole game (the village menu is archived)
	pass


func _key(at: Vector2, k: String) -> void:
	var r := Rect2(at, Vector2(26, 26))
	_draw.draw_rect(r, PAPER, true)
	_draw.draw_rect(r, INK, false, 1.5)
	var f := ThemeDB.fallback_font
	_draw.draw_string(f, at + Vector2(7, 19), k, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)


func _paint() -> void:
	var vs := _draw.get_viewport_rect().size
	# centre dot
	_draw.draw_circle(vs / 2, 2.5, Color(1, 1, 1, 0.85))
	_draw.draw_arc(vs / 2, 3.5, 0, TAU, 16, Color(0, 0, 0, 0.35), 1.0)
	# stage pips: five growing building silhouettes (office, town office, loggia, + one wing, + both wings)
	var base := Vector2(28, vs.y - 34)
	_draw.draw_rect(Rect2(base - Vector2(10, 52), Vector2(318, 64)), Color(0.08, 0.09, 0.09, 0.35), true)
	_key(base + Vector2(0, -38), "P")
	for i in 5:
		var x := base.x + 46 + i * 54
		var on := i + 1 == _stage
		var col := SAGE if on else Color(1, 1, 1, 0.55)
		var w := 12.0 + mini(i, 2) * 6.0
		var h := 14.0 + mini(i, 2) * 8.0
		var bot := base.y
		_draw.draw_rect(Rect2(x, bot - h, w, h), col, true)
		if i == 1:
			_draw.draw_rect(Rect2(x - 4, bot - h - 3, w + 8, 3), col, true)
		if i >= 2:
			_draw.draw_rect(Rect2(x - 3, bot - h - 4, w + 6, 4), col, true)
		if i >= 3:
			_draw.draw_rect(Rect2(x - 11, bot - 10, 9, 10), col, true)
		if i >= 4:
			_draw.draw_rect(Rect2(x + w + 2, bot - 10, 9, 10), col, true)
		if on:
			_draw.draw_rect(Rect2(x - 10, bot + 4, w + 20, 3), col, true)
	# day / night
	var sp := Vector2(vs.x - 70, vs.y - 50)
	_draw.draw_rect(Rect2(sp - Vector2(44, 28), Vector2(94, 64)), Color(0.08, 0.09, 0.09, 0.35), true)
	_key(sp + Vector2(-36, -12), "N")
	var c := sp + Vector2(22, 2)
	if _night:
		_draw.draw_circle(c, 13, Color(0.95, 0.92, 0.8))
		_draw.draw_circle(c + Vector2(6, -5), 11, Color(0.2, 0.22, 0.26))
	else:
		_draw.draw_circle(c, 9, Color(1.0, 0.85, 0.45))
		for k in 8:
			var a := TAU * k / 8.0
			_draw.draw_line(c + Vector2(cos(a), sin(a)) * 12, c + Vector2(cos(a), sin(a)) * 17, Color(1.0, 0.85, 0.45), 2.0)
