class_name Newspaper
extends Control
## The Village Times, delivered every evening. Opens with N, or at the paper box by the Town Hall.

signal closed
signal stamp(form: Dictionary, a: Dictionary)

var state := {}
var _box: VBoxContainer
var _seen := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.15, 0.3, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: close_panel())
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f6f1e4")
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 28
	sb.content_margin_bottom = 30
	sb.shadow_size = 18
	sb.shadow_color = Color(0, 0, 0, 0.25)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(860, 0)
	cc.add_child(p)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	p.add_child(_box)


func has_unread() -> bool:
	return int(state.get("council", {}).get("paper", {}).get("n", 0)) > _seen


func open() -> void:
	visible = true
	_rebuild()


func close_panel() -> void:
	if visible:
		visible = false
		closed.emit()


func update_state(s: Dictionary) -> void:
	state = s
	if visible and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_rebuild()


func _rule() -> void:
	var r := ColorRect.new()
	r.color = Color("26324d")
	r.custom_minimum_size = Vector2(0, 3)
	_box.add_child(r)


func _rebuild() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var paper: Dictionary = state.get("council", {}).get("paper", {})
	var top := HBoxContainer.new()
	_box.add_child(top)
	var mast := UITheme.label("The Village Times", 46)
	mast.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(mast)
	var close := UITheme.ibtn("cross", "", true)
	close.pressed.connect(close_panel)
	top.add_child(close)
	if paper.is_empty():
		_rule()
		_box.add_child(Tip.on(UITheme.chip("clock", "%02d:00" % Council.PAPER_HOUR, 22, UITheme.MUTED), "First paper comes out at this hour"))
		return
	_seen = maxi(_seen, int(paper["n"]))
	var sub := HBoxContainer.new()
	sub.add_theme_constant_override("separation", 18)
	_box.add_child(sub)
	sub.add_child(UITheme.label("Day %d" % paper["day"], 17, UITheme.MUTED))
	sub.add_child(Tip.on(UITheme.chip("star", Council.stage_name(paper.get("stage", 0)), 17, UITheme.MUTED), "Village stage"))
	_rule()
	var lead := HBoxContainer.new()
	lead.add_theme_constant_override("separation", 16)
	_box.add_child(lead)
	lead.add_child(UITheme.sym(paper["lead"]["icon"], 64))
	var ll := UITheme.label(paper["lead"]["text"], 34)
	ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ll.custom_minimum_size.x = 680
	lead.add_child(ll)
	for st in paper["stories"]:
		_box.add_child(UITheme.chip(st["icon"], st["text"], 21, UITheme.INK, 30))
	_rule()
	var nums := HBoxContainer.new()
	nums.add_theme_constant_override("separation", 40)
	nums.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(nums)
	for n in paper["numbers"]:
		nums.add_child(Tip.on(UITheme.chip(n["icon"], n["v"], 24, UITheme.GOOD if n["good"] else UITheme.BAD, 30),
			{"cart": "Shop prices since the last paper", "people": "Villagers since the last paper", "coin": "Town money since the last paper", "smile": "Average mood"}.get(n["icon"], "")))
	var dec: Dictionary = state.get("council", {}).get("decision", {})
	if not dec.is_empty():
		_rule()
		var dh := HBoxContainer.new()
		dh.add_theme_constant_override("separation", 12)
		_box.add_child(dh)
		dh.add_child(Tip.on(UITheme.chip("warn", dec["text"] + "?", 22, UITheme.INK, 30), "Pick one: you sign it with a stamp"))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dh.add_child(sp)
		for i in dec["opts"].size():
			var o: Dictionary = dec["opts"][i]
			var cost: float = o.get("cost", 0)
			var b := UITheme.ibtn(o["icon"], o["label"] + ("  " + UITheme.money(cost) if cost > 0 else ""), false, state.get("treasury", 0.0) >= cost, 16)
			var form := {"icon": o["icon"], "title": o["label"], "lines": [["warn", dec["text"]]] + ([["coin", UITheme.money(cost)]] if cost > 0 else [])}
			var a := {"type": "decide", "id": dec["id"], "opt": i}
			b.pressed.connect(func(): stamp.emit(form, a))
			dh.add_child(b)
