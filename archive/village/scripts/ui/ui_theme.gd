class_name UITheme
extends RefCounted
## Soft, rounded UI style to match the clay-like world.

const INK := Color("26324d")
const MUTED := Color("6a7590")
const ACCENT := Color("4f7fc4")
const GOOD := Color("3f9e6e")
const BAD := Color("d9534f")
const WARN := Color("e89a3c")


static func _box(bg: Color, radius := 14, margin := 12.0, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.75
	s.content_margin_bottom = margin * 0.75
	if shadow > 0:
		s.shadow_size = shadow
		s.shadow_color = Color(0.1, 0.15, 0.3, 0.18)
		s.shadow_offset = Vector2(0, 4)
	s.anti_aliasing = true
	return s


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17
	t.set_stylebox("panel", "PanelContainer", _box(Color(0.97, 0.98, 1.0, 0.97), 22, 18.0, 16))
	t.set_stylebox("panel", "Panel", _box(Color(0.97, 0.98, 1.0, 0.97), 22, 18.0, 16))
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", _box(Color(1, 1, 1, 1), 16, 14.0, 6))
	t.set_type_variation("Tile", "PanelContainer")
	t.set_stylebox("panel", "Tile", _box(Color("eef4fd"), 14, 12.0))
	t.set_type_variation("Hud", "PanelContainer")
	t.set_stylebox("panel", "Hud", _box(Color(1, 1, 1, 0.82), 16, 12.0, 6))
	t.set_type_variation("Toast", "PanelContainer")
	t.set_stylebox("panel", "Toast", _box(Color(0.15, 0.2, 0.32, 0.82), 12, 10.0))

	t.set_stylebox("normal", "Button", _box(ACCENT, 10, 10.0))
	t.set_stylebox("hover", "Button", _box(ACCENT.lightened(0.15), 10, 10.0))
	t.set_stylebox("pressed", "Button", _box(ACCENT.darkened(0.2), 10, 10.0))
	t.set_stylebox("disabled", "Button", _box(Color("c9d1e0"), 10, 10.0))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("f4f6fb"))
	t.set_type_variation("SoftButton", "Button")
	t.set_stylebox("normal", "SoftButton", _box(Color("e3ebf8"), 10, 8.0))
	t.set_stylebox("hover", "SoftButton", _box(Color("d3e0f5"), 10, 8.0))
	t.set_stylebox("pressed", "SoftButton", _box(Color("bfd0ee"), 10, 8.0))
	t.set_stylebox("disabled", "SoftButton", _box(Color("4f7fc4"), 10, 8.0))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "SoftButton", INK)
	t.set_color("font_disabled_color", "SoftButton", Color.WHITE)

	t.set_color("font_color", "Label", INK)
	t.set_stylebox("normal", "LineEdit", _box(Color.WHITE, 10, 10.0))
	t.set_stylebox("focus", "LineEdit", _box(Color("eef4fd"), 10, 10.0))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", MUTED)

	t.set_stylebox("tab_selected", "TabContainer", _box(ACCENT, 12, 14.0))
	t.set_stylebox("tab_unselected", "TabContainer", _box(Color("e3ebf8"), 12, 14.0))
	t.set_stylebox("tab_hovered", "TabContainer", _box(Color("d3e0f5"), 12, 14.0))
	t.set_stylebox("panel", "TabContainer", _box(Color(0, 0, 0, 0), 0, 6.0))
	t.set_color("font_selected_color", "TabContainer", Color.WHITE)
	t.set_color("font_unselected_color", "TabContainer", INK)
	t.set_color("font_hovered_color", "TabContainer", INK)
	t.set_constant("side_margin", "TabContainer", 0)
	return t


static func money(v: float) -> String:
	var neg := v < 0.0
	var s := str(int(round(absf(v))))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-$" if neg else "$") + s + out


static func label(text: String, size := 17, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## A drawn symbol (see Sym) as a Control.
static func sym(id: String, sz := 22.0, col := Color(0, 0, 0, 0)) -> IconView:
	var v := IconView.make("sym", id, sz, col if col.a > 0.0 else Color.WHITE)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.set_meta("tip_auto", Tip.sym_name(id))
	return v


## Icon and a short text side by side.
static func chip(icon: String, text: String, size := 17, color := INK, icon_size := 0.0) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.set_meta("tip_auto", Tip.sym_name(icon))
	if icon != "":
		var iv := sym(icon, icon_size if icon_size > 0.0 else size * 1.3)
		iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(iv)
	if text != "":
		var l := label(text, size, color)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(l)
	return h


## A button with a symbol and an optional short word.
static func ibtn(icon: String, text := "", soft := true, enabled := true, size := 16, icon_col := Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	if soft:
		b.theme_type_variation = "SoftButton"
	b.disabled = not enabled
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6)
	b.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var isz := size * 1.35
	if text == "":
		b.set_meta("tip_auto", Tip.sym_name(icon))
	if icon != "":
		var iv := sym(icon, isz, icon_col)
		iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(iv)
	var tw := 0.0
	if text != "":
		var col := INK if soft else Color.WHITE
		if soft and not enabled:
			col = Color.WHITE
		var l := label(text, size, col)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(l)
		tw = ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 6.0
	if not enabled:
		h.modulate = Color(1, 1, 1, 0.75)
	b.custom_minimum_size = Vector2((isz if icon != "" else 0.0) + tw + 22.0, isz + 14.0)
	return b


## A thin horizontal bar, frac 0..1.
static func bar(frac: float, col: Color, w := 110.0, h := 10.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("e3ebf8"))
		c.draw_rect(Rect2(Vector2.ZERO, Vector2(c.size.x * clampf(frac, 0.0, 1.0), c.size.y)), col))
	return c


## Green / amber / red for a 0..1 score where higher is better.
static func light(score: float) -> Color:
	return GOOD if score >= 0.66 else (WARN if score >= 0.4 else BAD)


static func dot(col: Color, sz := 14.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): c.draw_circle(c.size * 0.5, sz * 0.45, col))
	return c
