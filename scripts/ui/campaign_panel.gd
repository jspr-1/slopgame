class_name CampaignPanel
extends Control
## The campaign office in the Town Hall: the poll, the voter groups (income x education),
## the lobbies, the staff's suggestions and the campaign budget. Icons and a few numbers.

signal action(a: Dictionary)
signal open_ui(tab: String)
signal closed

var pol := {}
var _box: VBoxContainer
var _sel := -1
var _key := ""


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
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	cc.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	panel.add_child(_box)


func open() -> void:
	visible = true
	_key = ""
	_rebuild()


func close_panel() -> void:
	if visible:
		visible = false
		closed.emit()


func update_state(s: Dictionary) -> void:
	pol = s.get("politics", {})
	if not visible or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	var k := str([pol.get("poll"), pol.get("groups"), pol.get("budget"), pol.get("deal"), pol.get("promises"), pol.get("suggest"), pol.get("lobbies"), pol.get("ticket"), int(pol.get("days_left", 0) * 4)])
	if k != _key:
		_rebuild()


func _row(parent: Control, sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h


func _gap(parent: Control) -> void:
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(sp)


func _btn(parent: Control, icon: String, txt: String, a: Dictionary, enabled := true, col := Color(0, 0, 0, 0)) -> Button:
	var b := UITheme.ibtn(icon, txt, true, enabled, 16, col)
	b.pressed.connect(func(): action.emit(a))
	parent.add_child(b)
	return b


func _face(id: int, sz: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.draw.connect(func(): People.draw_face(c, id, Vector2(sz, sz) * 0.5, sz * 0.47, 40.0, 0.6))
	return c


func _rebuild() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	if pol.is_empty():
		return
	_key = str([pol.get("poll"), pol.get("groups"), pol.get("budget"), pol.get("deal"), pol.get("promises"), pol.get("suggest"), pol.get("lobbies"), pol.get("ticket"), int(pol.get("days_left", 0) * 4)])
	var poll: float = pol["poll"]
	# head: the poll against the opponent, days left, campaign money
	var head := _row(_box, 14)
	head.add_child(Tip.on(UITheme.sym("vote", 34), "Your poll"))
	head.add_child(Tip.on(UITheme.label("%d%%" % roundi(poll * 100.0), 34, UITheme.GOOD if poll > 0.5 else UITheme.BAD), "Your poll: over 50% wins"))
	head.add_child(Tip.on(UITheme.bar(poll, Color("3d6bb3"), 180, 16), "You vs opponent", [["vote", "You", "%d%%" % roundi(poll * 100.0)], ["person", pol["opponent"]["name"], "%d%%" % roundi((1.0 - poll) * 100.0)]]))
	head.add_child(Tip.on(_face(int(pol["opponent"]["face"]), 40), "Your opponent"))
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 0)
	head.add_child(ov)
	ov.add_child(UITheme.label(pol["opponent"]["name"], 16, UITheme.MUTED))
	var plat := _row(ov, 4)
	for i in pol["opponent"]["platform"]:
		plat.add_child(Tip.on(UITheme.sym(Politics.ISSUES[i]["icon"], 18, Color("d9534f")), "Opponent campaigns on: " + Politics.ISSUES[i]["name"]))
	_gap(head)
	head.add_child(Tip.on(UITheme.chip("clock", "%.1fd" % maxf(0.0, pol["days_left"]), 18, UITheme.WARN if pol["season"] else UITheme.MUTED), "Days to election" + (" (campaign season)" if pol["season"] else "")))
	head.add_child(Tip.on(UITheme.chip("coin", UITheme.money(pol["budget"]), 18), "Campaign money"))
	var close := UITheme.ibtn("cross", "", true)
	close.pressed.connect(close_panel)
	Tip.on(close, "Close (Q)")
	head.add_child(close)
	_box.add_child(HSeparator.new())
	var mid := _row(_box, 22)
	_groups(mid)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(right)
	_lobbies(right)
	_deal(right)
	_staff(right)
	_box.add_child(HSeparator.new())
	_campaign()
	_promises()


## The 3x3 grid: rows are income (coins), columns education (caps).
func _groups(parent: Control) -> void:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	parent.add_child(g)
	g.add_child(Control.new())
	for e in 3:
		var hh := _row(g, 0)
		hh.alignment = BoxContainer.ALIGNMENT_CENTER
		for i in e + 1:
			hh.add_child(UITheme.sym("cap", 18, Color("2e3450")))
		Tip.on(hh, "Education: " + ["basic", "skilled", "higher"][e])
	for cls in [2, 1, 0]:
		var ch := _row(g, 0)
		for i in cls + 1:
			ch.add_child(UITheme.sym("coin", 18, People.CLASS_COLOR[cls]))
		Tip.on(ch, "Income: " + People.CLASS_NAME[cls].to_lower())
		for e in 3:
			g.add_child(_cell(Politics.group_id(cls, e)))


func _cell(gid: int) -> Control:
	var gr: Dictionary = pol["groups"][gid] if pol["groups"].size() > gid else {"size": 0, "appr": 0.0, "top": "jobs"}
	var opp: float = pol["opp"][gid] if pol.get("opp", []).size() > gid else 0.5
	if gr["size"] == 0:
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(104, 78)
		empty.add_theme_stylebox_override("panel", UITheme._box(Color(0.9, 0.92, 0.95, 0.6), 14, 6.0))
		return empty
	var b := Button.new()
	Tip.on(b, "%s income, %s education: click to target" % [People.CLASS_NAME[int(gid / 3)], ["basic", "skilled", "higher"][gid % 3]], [
		["person", "Voters", str(gr["size"])], ["vote", "For you", "%d%%" % roundi(gr["appr"] * 100.0)], ["person", "For opponent", "%d%%" % roundi(opp * 100.0)],
		[Politics.ISSUES[gr["top"]]["icon"], "Cares most", Politics.ISSUES[gr["top"]]["name"]]])
	b.custom_minimum_size = Vector2(104, 78)
	b.theme_type_variation = "SoftButton"
	b.disabled = gr["size"] == 0
	b.pressed.connect(func():
		_sel = gid if _sel != gid else -1
		_rebuild())
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	b.add_child(v)
	if gr["size"] == 0:
		return b
	var top := _row(v, 4)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(UITheme.sym("person", 16, UITheme.MUTED))
	top.add_child(UITheme.label(str(gr["size"]), 15, UITheme.MUTED))
	top.add_child(UITheme.sym(Politics.ISSUES[gr["top"]]["icon"], 18))
	var appr: float = gr["appr"]
	var lead := appr - opp
	var col := UITheme.GOOD if lead > 0.06 else (UITheme.BAD if lead < -0.06 else UITheme.WARN)
	var bar := UITheme.bar(appr, col, 84, 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bc := CenterContainer.new()
	bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc.add_child(bar)
	v.add_child(bc)
	var lbl := UITheme.label("%d%%" % roundi(appr * 100.0), 15, col)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(lbl)
	if gid == _sel:
		var sb := UITheme._box(Color("dbe7fb"), 14, 6.0)
		sb.border_color = Color("3d6bb3")
		sb.set_border_width_all(3)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
	elif absf(lead) <= 0.06:
		b.modulate = Color(1.0, 0.96, 0.82)
	return b


func _lobbies(parent: Control) -> void:
	var r := _row(parent, 12)
	for id in Politics.LOBBY_ORDER:
		var lb: Dictionary = pol["lobbies"].get(id, {"mood": 0.5})
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		Tip.on(v, "%s lobby: mood %d%%" % [Politics.LOBBIES[id]["name"], roundi(float(lb["mood"]) * 100.0)])
		r.add_child(v)
		var top := _row(v, 4)
		top.add_child(UITheme.sym(Politics.LOBBIES[id]["icon"], 22, Politics.LOBBIES[id]["color"]))
		var md: float = lb["mood"]
		top.add_child(UITheme.sym("smile" if md >= 0.55 else ("frown" if md < 0.3 else "meh"), 16, UITheme.light(md)))
		v.add_child(UITheme.bar(md, UITheme.light(md), 64, 8))


func _deal(parent: Control) -> void:
	var d: Dictionary = pol.get("deal", {})
	if d.is_empty():
		return
	var r := _row(parent, 8)
	r.add_child(Tip.on(UITheme.sym("handshake", 24), "A lobby offers a deal"))
	r.add_child(Tip.on(UITheme.sym(Politics.LOBBIES[d["lobby"]]["icon"], 22, Politics.LOBBIES[d["lobby"]]["color"]), Politics.LOBBIES[d["lobby"]]["name"] + " lobby"))
	var what: Array = {"subsidy": ["wheat", "-" + UITheme.money(d["cost"]), "They want a farm subsidy"], "tax_break": ["tax", "-2%", "They want a tax break"], "prio_dev": ["crane", "", "They want their builds first"],
		"free_price": ["bolt", "", "They want free utility prices"], "envelope": ["shady", "", "A shady envelope: risky"]}[d["kind"]]
	r.add_child(Tip.on(UITheme.chip(what[0], what[1], 15, UITheme.MUTED), what[2]))
	r.add_child(Tip.on(UITheme.sym("up", 16, UITheme.GOOD), "In return"))
	r.add_child(Tip.on(UITheme.chip("coin", UITheme.money(d["amount"]), 15, UITheme.GOOD), "Campaign money they give"))
	_gap(r)
	Tip.on(_btn(r, "check", "", {"type": "deal", "yes": true}, true, UITheme.GOOD), "Accept")
	Tip.on(_btn(r, "cross", "", {"type": "deal", "yes": false}, true, UITheme.BAD), "Refuse")


## The staffer's two or three ideas: tap to do it.
func _staff(parent: Control) -> void:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 8)
	r.add_theme_constant_override("v_separation", 8)
	parent.add_child(r)
	r.add_child(Tip.on(UITheme.sym("person", 22, Color("3d6bb3")), "Your campaign staff suggests"))
	for s in pol.get("suggest", []):
		var b := UITheme.ibtn(s["icon"], s["label"], true, true, 15)
		Tip.on(b, "Staff idea: click to do it")
		var a: Dictionary = s["a"]
		if a.has("ui"):
			b.pressed.connect(func(): open_ui.emit(a["ui"]))
		else:
			b.pressed.connect(func(): action.emit(a))
		r.add_child(b)


func _campaign() -> void:
	var r := _row(_box, 8)
	var bud: float = pol["budget"]
	for kind in ["rally", "ads", "flyers"]:
		var c: Dictionary = Politics.CAMPAIGN[kind]
		var ok: bool = bud >= c["cost"] and (c["all"] or _sel >= 0)
		var b := _btn(r, c["icon"], UITheme.money(c["cost"]), {"type": "campaign", "kind": kind, "g": _sel}, ok)
		Tip.on(b, {"rally": "Rally: all voters", "ads": "Ads: all voters", "flyers": "Flyers: the picked group"}[kind] + ("" if c["all"] or _sel >= 0 else " (pick a group first)"), [["up", "Poll boost", "+%d%%" % roundi(c["boost"] * 100.0)]])
	var dd := UITheme.chip("house", str(pol.get("doors", []).size()), 16, UITheme.MUTED)
	Tip.on(dd, "Doors knocked: walk up to houses and press E")
	r.add_child(dd)
	_gap(r)
	Tip.on(_btn(r, "coin", "+500", {"type": "campaign_fund"}), "Move $500 from the town to the campaign")
	if pol.get("mayors", {}).size() > 1:
		var tog: bool = pol["ticket"] == "together"
		Tip.on(_btn(r, "handshake" if tog else "person", "", {"type": "ticket", "ticket": "separate" if tog else "together"}), "Running together with the other mayors" if tog else "Running alone")


func _promises() -> void:
	var r := _row(_box, 8)
	r.add_child(Tip.on(UITheme.sym("check", 20, UITheme.MUTED), "Promises: checked on election day"))
	for p in pol.get("promises", []):
		var ch := UITheme.chip(Politics.PROMISES[p["kind"]]["icon"], "%d" % int(p["g"] / 3 + 1), 15, UITheme.MUTED)
		Tip.on(ch, "Promise on %s by %s, due day %d" % [Politics.ISSUES[Politics.PROMISES[p["kind"]]["issue"]]["name"].to_lower(), p["by"], p["due"]])
		r.add_child(ch)
	if _sel >= 0:
		_gap(r)
		r.add_child(Tip.on(UITheme.sym("handshake", 20), "Promise the picked group"))
		for k in Politics.PROMISES:
			Tip.on(_btn(r, Politics.PROMISES[k]["icon"], "", {"type": "promise", "kind": k, "g": _sel}), "Promise: " + Politics.ISSUES[Politics.PROMISES[k]["issue"]]["name"])
