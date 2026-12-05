class_name Tip
extends CanvasLayer
## Hover explanations. Rest the mouse on a number or symbol and one short line fades in,
## sometimes with a tiny breakdown of where a number comes from.
##
##   Tip.on(control, "Treasury", [["up", "Taxes", "+$120"], ["down", "Wages", "-$80"]])
##
## A control can also have tip_at(local_pos) -> [text, rows] for tips that depend on where
## the mouse is (charts). Symbols without a tip fall back to what the symbol means.

const DELAY := 0.35
const FADE_IN := 0.14
const FADE_OUT := 0.09
const GRACE := 0.2
const BG := Color(0.13, 0.17, 0.28, 0.94)
const SOFT := Color(0.78, 0.83, 0.93)

## What each drawn symbol means, for symbols nobody gave a tip.
const SYM_NAME := {
	"coin": "Money", "people": "Villagers", "person": "Person", "smile": "Happy", "frown": "Unhappy", "meh": "So-so",
	"bolt": "Power", "drop": "Water", "wifi": "Internet", "house": "Home", "truck": "Trucks", "cart": "Shop sales",
	"tag": "Price", "star": "Stage", "check": "Done", "cross": "No", "warn": "Problem", "clock": "Time",
	"wrench": "Repairs", "hammer": "Building", "hand": "By hand", "scissors": "Ribbon to cut", "stamp": "Sign",
	"paper": "Newspaper", "map": "Map", "sun": "Retired", "crate": "Stock", "up": "Up", "down": "Down",
	"tax": "Taxes", "zone": "Zone", "road": "Road", "gear": "Settings", "play": "Game speed", "plus": "More",
	"minus": "Less", "heart": "Relationship", "lock": "Locked", "town": "Town", "cap": "Education",
	"briefcase": "Job", "leaf": "Green", "apartments": "Apartments", "crane": "Builders", "vote": "Votes",
	"megaphone": "Rally", "handshake": "Deal", "flag": "Flag", "fist": "Protest", "shady": "Shady deal",
	"vegetables": "Vegetables", "milk": "Milk", "bread": "Bread", "household": "Household goods", "wheat": "Wheat",
	"pellets": "Pellets", "chlorine": "Chlorine", "biomass": "Biomass", "materials": "Building materials",
	"store": "Grocery", "warehouse": "Depot", "farm": "Farm", "bakery": "Bakery", "greenhouse": "Greenhouse",
	"hub": "Transport hub", "office": "Town Hall", "school": "School", "construction": "Builders",
	"util:water": "Water", "util:power": "Electricity", "util:gas": "Gas", "util:internet": "Internet", "util:phone": "Phone",
}

## The UI tree to search when the control under the mouse was just rebuilt.
var root: Control
var _panel: PanelContainer
var _title: Label
var _grid: GridContainer
var _key := ""
var _wait := 0.0
var _lost := 0.0
var _shown := false
var _tw: Tween


## Give a control a hover tip. Returns the control, so it can wrap an add_child argument.
static func on(c: Control, text: String, rows: Array = []) -> Control:
	c.set_meta("tip", text)
	c.set_meta("tip_rows", rows)
	if c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	return c


## A breakdown row: [icon, what, value].
static func row(icon: String, what: String, value: String) -> Array:
	return [icon, what, value]


## Where a day's money came from and went, biggest first, for a money tip.
static func budget_rows(b: Dictionary, limit := 6) -> Array:
	var rows := []
	for r in MayorPanel.IN_ROWS:
		if absf(b.get(r[0], 0.0)) >= 0.5:
			rows.append([r[1], r[2], "+" + UITheme.money(b[r[0]]), b[r[0]]])
	for r in MayorPanel.OUT_ROWS:
		if absf(b.get(r[0], 0.0)) >= 0.5:
			rows.append([r[1], r[2], "-" + UITheme.money(b[r[0]]), b[r[0]]])
	rows.sort_custom(func(x, y): return absf(x[3]) > absf(y[3]))
	rows = rows.slice(0, limit)
	return rows.map(func(x): return [x[0], x[1], x[2]])


static func sym_name(id: String) -> String:
	return SYM_NAME.get(id, "")


func _ready() -> void:
	layer = 120
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 11
	sb.content_margin_right = 11
	sb.content_margin_top = 7
	sb.content_margin_bottom = 8
	sb.shadow_size = 8
	sb.shadow_color = Color(0, 0, 0, 0.18)
	sb.shadow_offset = Vector2(0, 3)
	sb.anti_aliasing = true
	_panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 5)
	_panel.add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 15)
	_title.add_theme_color_override("font_color", Color.WHITE)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_title)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 2)
	v.add_child(_grid)
	_panel.modulate.a = 0.0
	_panel.visible = false
	add_child(_panel)


## The topmost control under a point that takes the mouse (what Godot would hover).
func _pick(c: Control, p: Vector2) -> Control:
	if not c.visible or c.is_queued_for_deletion():
		return null
	var inside := c.get_global_rect().has_point(p)
	if c.clip_contents and not inside:
		return null
	for i in range(c.get_child_count() - 1, -1, -1):
		var ch := c.get_child(i) as Control
		if ch != null and not ch.top_level:
			var hit := _pick(ch, p)
			if hit != null:
				return hit
	if inside and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return c
	return null


## The tip for whatever is under the mouse: [text, rows], or [] for none.
func _find(c: Control) -> Array:
	var auto := ""
	var n: Node = c
	while n is Control:
		var ctl := n as Control
		if ctl.has_method("tip_at"):
			var t: Array = ctl.call("tip_at", ctl.get_local_mouse_position())
			if not t.is_empty():
				return t
		if ctl.has_meta("tip_fn"):
			var t2: Array = (ctl.get_meta("tip_fn") as Callable).call(ctl.get_local_mouse_position())
			if not t2.is_empty():
				return t2
		if ctl.has_meta("tip"):
			var txt: String = ctl.get_meta("tip")
			if txt != "":
				return [txt, ctl.get_meta("tip_rows", [])]
		if auto == "" and ctl.has_meta("tip_auto"):
			auto = ctl.get_meta("tip_auto")
		n = n.get_parent()
	return [auto, []] if auto != "" else []


func _process(delta: float) -> void:
	var hovered: Control = null
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		hovered = get_viewport().gui_get_hovered_control()
		# panels rebuild every second; until the mouse moves again Godot forgets what is under it
		if (not is_instance_valid(hovered) or hovered.is_queued_for_deletion()) and is_instance_valid(root):
			hovered = _pick(root, root.get_global_mouse_position())
	var t := _find(hovered) if is_instance_valid(hovered) and hovered.is_visible_in_tree() else []
	var key := str(t)
	if t.is_empty():
		# a panel rebuild can blank the hover for a frame or two: don't flicker
		_lost += delta
		if _lost > GRACE or not _shown:
			_key = ""
			_wait = 0.0
			_hide()
		return
	_lost = 0.0
	if key != _key:
		_key = key
		_fill(t[0], t[1] if t.size() > 1 else [])
		_wait = 0.0 if _shown else DELAY
	if not _shown:
		_wait -= delta
		if _wait <= 0.0:
			_show()
	_place()


func _fill(text: String, rows: Array) -> void:
	_title.text = text
	for ch in _grid.get_children():
		_grid.remove_child(ch)
		ch.queue_free()
	_grid.visible = not rows.is_empty()
	for r in rows:
		var iv := UITheme.sym(r[0], 16) if r[0] != "" else Control.new()
		iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		iv.custom_minimum_size = Vector2(16, 16)
		iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_grid.add_child(iv)
		var a := UITheme.label(r[1], 13, SOFT)
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grid.add_child(a)
		var b := UITheme.label(r[2], 13, Color.WHITE)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(b)
	_panel.reset_size()


func _place() -> void:
	var vp := _panel.get_viewport_rect().size
	var m := _panel.get_global_mouse_position()
	var sz := _panel.get_combined_minimum_size()
	var p := m + Vector2(16, 22)
	if p.x + sz.x > vp.x - 6.0:
		p.x = m.x - sz.x - 10.0
	if p.y + sz.y > vp.y - 6.0:
		p.y = m.y - sz.y - 12.0
	_panel.position = p.clamp(Vector2(6, 6), (vp - sz - Vector2(6, 6)).max(Vector2(6, 6)))


func _show() -> void:
	_shown = true
	_panel.visible = true
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(_panel, "modulate:a", 1.0, maxf(0.01, FADE_IN * (1.0 - _panel.modulate.a)))


func _hide() -> void:
	if not _shown:
		return
	_shown = false
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(_panel, "modulate:a", 0.0, FADE_OUT)
	_tw.tween_callback(func(): _panel.visible = _shown)
