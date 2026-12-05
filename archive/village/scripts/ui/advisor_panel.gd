class_name AdvisorPanel
extends Control
## An advisor's report in their Town Hall office: their 2 to 3 most important things,
## each with suggested actions.

signal action(a: Dictionary)
signal closed
signal stamp(form: Dictionary, a: Dictionary)
signal ui(what: String)

var state := {}
var advisor := "econ"
var _box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.15, 0.3, 0.3)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: close_panel())
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(760, 0)
	cc.add_child(p)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	p.add_child(_box)


func open(id: String) -> void:
	advisor = id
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


func _rebuild() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var adv: Dictionary = Council.ADVISORS[advisor]
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	_box.add_child(head)
	var face := Control.new()
	face.custom_minimum_size = Vector2(70, 70)
	face.draw.connect(func():
		face.draw_circle(Vector2(35, 35), 33, adv["color"])
		face.draw_circle(Vector2(24, 29), 5, Color.WHITE)
		face.draw_circle(Vector2(46, 29), 5, Color.WHITE)
		face.draw_arc(Vector2(35, 38), 14, 0.4, PI - 0.4, 10, Color.WHITE, 4.0, true))
	head.add_child(face)
	var nv := VBoxContainer.new()
	head.add_child(nv)
	nv.add_child(UITheme.label(adv["name"], 28))
	nv.add_child(Tip.on(UITheme.chip(adv["icon"], adv["role"], 17, UITheme.MUTED), "%s advisor: their top worries" % adv["role"]))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var close := UITheme.ibtn("cross", "", true)
	close.pressed.connect(close_panel)
	Tip.on(close, "Close (Q)")
	head.add_child(close)
	var issues: Array = state.get("council", {}).get("advisors", {}).get(advisor, {}).get("issues", [])
	for it in issues:
		var card := PanelContainer.new()
		card.theme_type_variation = "Card"
		_box.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		h.add_child(Tip.on(UITheme.dot([UITheme.GOOD, UITheme.WARN, UITheme.BAD][it["sev"]], 18), ["Fine", "Worth a look", "Urgent"][it["sev"]]))
		h.add_child(UITheme.chip(it["icon"], it["text"], 22, UITheme.INK, 34))
		var s2 := Control.new()
		s2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(s2)
		for ac in it["acts"]:
			var b := UITheme.ibtn(ac["icon"], ac["label"], false, true, 16)
			var a: Dictionary = ac["a"]
			Tip.on(b, "Opens the right screen" if a.has("ui") else ("Sign it: needs your stamp" if ac.get("stamp", false) else "Do it now"))
			if a.has("ui"):
				b.pressed.connect(func(): close_panel(); ui.emit(a["ui"]))
			elif ac.get("stamp", false):
				b.pressed.connect(func(): stamp.emit({"icon": ac["icon"], "title": ac["label"], "lines": [[it["icon"], it["text"]]]}, a))
			else:
				b.pressed.connect(func(): action.emit(a))
			h.add_child(b)
