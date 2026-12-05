class_name UiKit
extends RefCounted
## Shared look for the game's panels: warm paper cards with fat rounded corners and a soft shadow.

const PAPER := Color(0.98, 0.96, 0.9, 0.97)
const SAGE := Color(0.56, 0.69, 0.54)
const INK := Color(0.17, 0.18, 0.17)


static func box(col: Color, radius := 22, shadow := 10, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 8
	sb.shadow_size = shadow
	sb.shadow_color = Color(0, 0, 0, 0.22)
	sb.shadow_offset = Vector2(0, 4)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


static func card(col := PAPER) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(col))
	return p


static func number(txt: String, size := 28, col := INK) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## A Control that draws one icon (or an arrow/face) at its size.
static func glyph(icon_: String, size := 40.0, tint := Icons.INK) -> Glyph:
	var g := Glyph.new()
	g.icon_name = icon_
	g.tint = tint
	g.custom_minimum_size = Vector2(size, size)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


static func hbox(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	return h


static func vbox(sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v
