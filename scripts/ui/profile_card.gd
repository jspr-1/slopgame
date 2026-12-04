class_name ProfileCard
extends Control
## A villager's profile (E on a person): portrait, name, age, family, job, home,
## income class, education, mood and traits. Mostly icons. Business owners also
## show how they feel about the mayors and what you can ask them.

signal action(a: Dictionary)
signal closed

var person_id := -1
var data := {}
var _box: VBoxContainer
var _panel: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.15, 0.3, 0.25)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: close_panel())
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(620, 0)
	cc.add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	_panel.add_child(_box)


func open(id: int) -> void:
	person_id = id
	data = {}
	visible = true
	_rebuild()


func close_panel() -> void:
	if visible:
		visible = false
		person_id = -1
		closed.emit()


func show_profile(p: Dictionary) -> void:
	if not visible or p.get("id", -2) != person_id:
		return
	data = p
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_rebuild()


func _row(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	_box.add_child(h)
	return h


func _icons(parent: Control, icon: String, n: int, of: int, col: Color) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	parent.add_child(h)
	for i in of:
		h.add_child(UITheme.sym(icon, 22, col if i < n else Color(0.8, 0.82, 0.86)))


func _face(id: int, sz: float, age: float, mood: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.draw.connect(func(): People.draw_face(c, id, Vector2(sz, sz) * 0.5, sz * 0.47, age, mood))
	c.clip_contents = true
	return c


func _rebuild() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	if data.is_empty():
		_box.add_child(UITheme.label("...", 22, UITheme.MUTED))
		return
	var p := data
	# head: portrait, name, age, class and education
	var head := _row(14)
	head.add_child(_face(p["id"], 96, p["age"], p["happy"]))
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 6)
	head.add_child(nv)
	var nh := HBoxContainer.new()
	nh.add_theme_constant_override("separation", 10)
	nv.add_child(nh)
	nh.add_child(UITheme.label(p["name"], 26))
	nh.add_child(UITheme.label(str(p["age"]), 22, UITheme.MUTED))
	if p.get("key", false):
		nh.add_child(UITheme.sym("star", 24))
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 18)
	nv.add_child(ch)
	_icons(ch, "coin", p["cls"] + 1, 3, People.CLASS_COLOR[p["cls"]])
	_icons(ch, "cap", p["edu"] + 1, 3, Color("2e3450"))
	var h: float = p["happy"]
	ch.add_child(UITheme.chip("smile" if h >= 0.55 else ("frown" if h < 0.35 else "meh"), "%d%%" % roundi(h * 100), 18, UITheme.GOOD if h >= 0.55 else (UITheme.BAD if h < 0.35 else UITheme.WARN)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var close := UITheme.ibtn("cross", "", true)
	close.pressed.connect(close_panel)
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(close)
	# what they do all day
	var job := _row(10)
	if p["owns"] != "":
		job.add_child(UITheme.sym("star", 26))
		job.add_child(UITheme.sym(p["owns_type"], 26))
		job.add_child(UITheme.label(p["owns_name"], 19))
	elif p["child"]:
		job.add_child(UITheme.sym("cap", 26))
		if p["study"] != "":
			job.add_child(UITheme.sym("check", 22, UITheme.GOOD))
		elif p["age"] >= People.SCHOOL_FROM:
			job.add_child(UITheme.sym("cross", 22, UITheme.BAD))
	elif p["retired"]:
		job.add_child(UITheme.sym("sun", 26))
		job.add_child(UITheme.chip("coin", UITheme.money(p["pay"]) + "/d", 17, UITheme.MUTED))
	elif p["job"] != "":
		job.add_child(UITheme.sym(p["job_type"], 26))
		job.add_child(UITheme.label(p["job_name"], 19))
		_icons(job, "star", p["rank"] + 1, 4, Color("e8b923"))
		job.add_child(UITheme.chip("coin", UITheme.money(p["pay"]) + "/d", 17, UITheme.MUTED))
	else:
		job.add_child(UITheme.sym("briefcase", 26))
		job.add_child(UITheme.sym("cross", 22, UITheme.BAD))
		job.add_child(UITheme.chip("clock", "%dd" % p["jobless_days"], 17, UITheme.MUTED))
	# home and family
	var fam := _row(8)
	fam.add_child(UITheme.sym(p["home_kind"], 26))
	fam.add_child(UITheme.label(p["home"], 17, UITheme.MUTED))
	var g := Control.new()
	g.custom_minimum_size = Vector2(14, 1)
	fam.add_child(g)
	for m in p["fam"]:
		var mv := VBoxContainer.new()
		mv.add_theme_constant_override("separation", 0)
		mv.add_child(_face(m["id"], 40, m["age"], 0.6))
		mv.add_child(UITheme.label(str(m["age"]), 13, UITheme.MUTED))
		mv.tooltip_text = m["name"]
		mv.mouse_filter = Control.MOUSE_FILTER_PASS
		fam.add_child(mv)
	# traits
	var tr := _row(14)
	for t in p["traits"]:
		tr.add_child(UITheme.chip(People.TRAIT_ICON.get(t, "star"), t.capitalize(), 15, UITheme.MUTED))
	_extra_rows(p)
	_actions(p)


## Rows added by later systems.
func _extra_rows(p: Dictionary) -> void:
	if not p.has("vote") and p.get("lobby", "") == "":
		return
	var r := _row(10)
	if p.has("vote"):
		var vt: float = p["vote"]
		r.add_child(UITheme.sym("vote", 24))
		r.add_child(UITheme.bar(vt, UITheme.GOOD if vt >= 0.55 else (UITheme.BAD if vt < 0.4 else UITheme.WARN), 120, 12))
		r.add_child(UITheme.sym("check" if vt >= 0.55 else ("cross" if vt < 0.4 else "meh"), 20, UITheme.GOOD if vt >= 0.55 else (UITheme.BAD if vt < 0.4 else UITheme.WARN)))
		var top := Politics.top_issue(int(p.get("group", 0)))
		r.add_child(UITheme.sym(Politics.ISSUES[top]["icon"], 22))
	if p.get("lobby", "") != "" and Politics.LOBBIES.has(p["lobby"]):
		var lb: Dictionary = Politics.LOBBIES[p["lobby"]]
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(12, 1)
		r.add_child(sp)
		r.add_child(UITheme.sym("handshake", 22))
		r.add_child(UITheme.chip(lb["icon"], lb["name"], 16, lb["color"]))


func _actions(p: Dictionary) -> void:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 8)
	r.add_theme_constant_override("v_separation", 8)
	if p.get("key", false):
		var rel := _row(10)
		rel.add_child(UITheme.sym("heart", 24))
		rel.add_child(UITheme.bar(p["rel"], UITheme.GOOD if p["rel"] >= 0.5 else (UITheme.WARN if p["rel"] >= 0.3 else UITheme.BAD), 160, 12))
		if p["owns"] != "":
			_btn(r, "smile", "", {"type": "ask", "id": p["id"], "what": "chat"})
			_btn(r, "briefcase", "+1", {"type": "ask", "id": p["id"], "what": "jobs"})
			_btn(r, "down", "", {"type": "ask", "id": p["id"], "what": "cheap"})
	for hb in p.get("hire", []):
		_btn(r, hb["type"], "+", {"type": "hire_person", "id": p["id"], "biz": hb["id"]})
	if p.get("can_fire", false):
		_btn(r, "cross", "", {"type": "fire_person", "id": p["id"]}, UITheme.BAD)
	if r.get_child_count() > 0:
		_box.add_child(r)
	else:
		r.queue_free()


func _btn(parent: Control, icon: String, txt: String, a: Dictionary, col := Color(0, 0, 0, 0)) -> void:
	var b := UITheme.ibtn(icon, txt, true, true, 16, col)
	b.pressed.connect(func(): action.emit(a))
	parent.add_child(b)
