class_name IconButton
extends Button
## A round-cornered button that shows an icon (Icons.draw) and, if set, a short number. No words.

var icon_name := ""
var tint := Icons.INK
var label := ""
var badge_actor := {}
var face := -1
var selected := false
var pulse := false
var _t := 0.0


static func make(icon_: String, size := 64.0, cb: Callable = Callable()) -> IconButton:
	var b := IconButton.new()
	b.icon_name = icon_
	b.custom_minimum_size = Vector2(size, size)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", UiKit.box(Color(1, 1, 1, 0.75), 14, 0))
	b.add_theme_stylebox_override("hover", UiKit.box(Color(1, 1, 1, 0.95), 14, 0, Color(0.95, 0.74, 0.25), 3))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color(0.9, 0.88, 0.8, 1), 14, 0))
	b.add_theme_stylebox_override("disabled", UiKit.box(Color(0.8, 0.8, 0.78, 0.4), 14, 0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _process(delta: float) -> void:
	if pulse:
		_t += delta
		queue_redraw()


func _draw() -> void:
	var sz := size
	var c := sz / 2.0
	if selected:
		draw_rect(Rect2(Vector2(3, 3), sz - Vector2(6, 6)), Color(0.95, 0.74, 0.25, 0.35), true)
		draw_rect(Rect2(Vector2(2, 2), sz - Vector2(4, 4)), Color(0.95, 0.74, 0.25), false, 3.0)
	if pulse:
		var a := 0.5 + 0.5 * sin(_t * 6.0)
		draw_rect(Rect2(Vector2(1, 1), sz - Vector2(2, 2)), Color(0.36, 0.62, 0.38, a), false, 5.0)
	var s := minf(sz.x, sz.y) * 0.3
	var mod := 1.0 if not disabled else 0.4
	var ic := c
	if label != "":
		ic = Vector2(c.x, sz.y * 0.4)
	if not badge_actor.is_empty():
		Icons.actor_badge(self, badge_actor, ic, s * 1.15)
	elif face >= 0:
		Icons.face(self, ic, s, face)
	elif icon_name != "":
		Icons.draw(self, icon_name, ic, s, Color(tint, tint.a * mod))
	if label != "" and icon_name == "" and badge_actor.is_empty() and face < 0:
		var f0 := get_theme_default_font()
		var fs0 := int(sz.y * 0.55)
		var w0 := f0.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0)
		draw_string(f0, Vector2(c.x - w0.x / 2, c.y + fs0 * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0, Color(Icons.INK, mod))
		return
	if label != "":
		var f := get_theme_default_font()
		var fs := int(maxf(13.0, sz.y * 0.2))
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(c.x - w / 2, sz.y - 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Icons.INK)
