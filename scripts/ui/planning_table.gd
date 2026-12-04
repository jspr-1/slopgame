class_name PlanningTable
extends Control
## The planning table in the Town Hall: a top-down map of the village. Click an area to zone it,
## make it strict or mixed, release its plots to NPC developers and hook it up to utilities.
## Click a planned road (orange, dashed) to build it. Work is done by a paid crew or by hand.

signal action(a: Dictionary)
signal closed

var state := {}
var selected := "west"
var selected_road := ""
var _map: Control
var _side: VBoxContainer
var _jobs: VBoxContainer
var _clock: Label
var _pending := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.15, 0.3, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	add_child(margin)
	var panel := PanelContainer.new()
	margin.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var header := HBoxContainer.new()
	v.add_child(header)
	header.add_child(UITheme.sym("zone", 32))
	header.add_child(UITheme.label("Planning", 28))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	_clock = UITheme.label("", 18, UITheme.MUTED)
	header.add_child(_clock)
	var close := UITheme.ibtn("cross", "", false)
	close.pressed.connect(close_panel)
	Tip.on(close, "Close (Q)")
	Tip.on(_clock, "Time and town money")
	header.add_child(close)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	v.add_child(body)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	_map = Control.new()
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.custom_minimum_size = Vector2(640, 380)
	_map.clip_contents = true
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_map_input)
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.set_meta("tip_fn", _map_tip)
	left.add_child(_map)
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 14)
	left.add_child(legend)
	for z in Infra.ZONES:
		var c := ColorRect.new()
		c.color = Infra.ZONE_COLOR[z]
		c.custom_minimum_size = Vector2(16, 16)
		legend.add_child(c)
		legend.add_child(UITheme.label(z.capitalize(), 14, UITheme.MUTED))
		Tip.on(c, z.capitalize() + " zone")
	var jobs_card := PanelContainer.new()
	jobs_card.theme_type_variation = "Card"
	left.add_child(jobs_card)
	_jobs = VBoxContainer.new()
	jobs_card.add_child(_jobs)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(460, 0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_constant_override("separation", 10)
	sc.add_child(_side)


func open() -> void:
	visible = true
	_rebuild()


func close_panel() -> void:
	if visible:
		visible = false
		closed.emit()


func update_state(s: Dictionary) -> void:
	state = s
	if not visible:
		return
	_map.queue_redraw()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_pending = true
		return
	_rebuild()


func _process(_d: float) -> void:
	if _pending and visible and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_pending = false
		_rebuild()


func _send(a: Dictionary) -> void:
	action.emit(a)


func _btn(text: String, a: Dictionary, enabled := true, soft := true) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	if soft:
		b.theme_type_variation = "SoftButton"
	b.pressed.connect(func(): _send(a))
	return b


func _row(parent: Control, sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h


func _card(parent: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Card"
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v


func _wrap(text: String, size := 14, color := UITheme.MUTED) -> Label:
	var l := UITheme.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ---------------------------------------------------------------- map

func _map_rect() -> Array:
	var mn := Vector2(-150, -80)
	var mx := Vector2(118, 80)
	var sz := _map.size
	var sc := minf(sz.x / (mx.x - mn.x), sz.y / (mx.y - mn.y))
	var off := (sz - (mx - mn) * sc) * 0.5
	return [mn, sc, off]


func _to_map(p: Vector2) -> Vector2:
	var r := _map_rect()
	return (p - r[0]) * r[1] + r[2]


func _from_map(p: Vector2) -> Vector2:
	var r := _map_rect()
	return (p - r[2]) / r[1] + r[0]


func _draw_map() -> void:
	if state.is_empty():
		return
	_map.draw_rect(Rect2(Vector2.ZERO, _map.size), Color("cfe8b8"))
	TownMap.draw(_map, state, _to_map, _map_rect()[1], selected, selected_road)


## Hovering the map: the area or planned road under the mouse.
func _map_tip(local: Vector2) -> Array:
	if state.is_empty():
		return []
	var p := _from_map(local)
	for k in Layout.PLANNED_ROADS:
		var pr: Dictionary = Layout.PLANNED_ROADS[k]
		if Geometry2D.get_closest_point_to_segment(p, pr["a"], pr["b"]).distance_to(p) < 4.5:
			return [pr["name"] + (": built" if state["roads"][k]["built"] else ": click to build"), []]
	var pid := Layout.parcel_at(p)
	if pid == "" or not state["parcels"].has(pid):
		return []
	var pc: Dictionary = state["parcels"][pid]
	var rows := []
	for u in Infra.UTILS:
		rows.append(["util:" + u, Infra.UTIL_NAME[u], ("%d%%" % int(pc["served"][u] * 100)) if pc["hook"][u] else "-"])
	return ["%s: %s" % [pc["name"], pc["zone"].capitalize() if pc["zone"] != "" else "no zone"], rows]


func _map_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var p := _from_map(e.position)
	selected_road = ""
	for k in Layout.PLANNED_ROADS:
		var pr: Dictionary = Layout.PLANNED_ROADS[k]
		var q := Geometry2D.get_closest_point_to_segment(p, pr["a"], pr["b"])
		if q.distance_to(p) < 4.5:
			selected_road = k
	if selected_road == "":
		var pid := Layout.parcel_at(p)
		if pid != "":
			selected = pid
	_map.queue_redraw()
	_rebuild()


# ---------------------------------------------------------------- side panel

func _rebuild() -> void:
	if state.is_empty():
		return
	_clock.text = "%s     %s" % [state["clock"], UITheme.money(state["treasury"])]
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	for c in _jobs.get_children():
		_jobs.remove_child(c)
		c.queue_free()
	if selected_road != "":
		_road_panel(selected_road)
	else:
		_parcel_panel(selected)
	_jobs_panel()
	_map.queue_redraw()


func _work_for(kind: String, key: String) -> Dictionary:
	for w in state["works"]:
		if w["kind"] == kind and w["key"] == key:
			return w
	for p in state.get("builder", {}).get("projects", []):
		if p["kind"] == kind and p["key"] == key:
			return {"mode": "crew", "progress": p["progress"], "kind": kind, "id": "", "state": p["state"]}
	return {}


func _work_controls(parent: Control, w: Dictionary) -> void:
	var r := _row(parent)
	var by_hand: bool = w["mode"] == "hand"
	r.add_child(Tip.on(UITheme.sym("hand" if by_hand else ("clock" if w.get("state", "active") == "queued" else "crane"), 20), "By hand: walk to the site and hold E" if by_hand else ("Waiting for the builders" if w.get("state", "active") == "queued" else "Builders at work")))
	r.add_child(Tip.on(UITheme.bar(w["progress"], UITheme.WARN, 120, 12), "Progress"))
	r.add_child(Tip.on(UITheme.label("%d%%" % int(w["progress"] * 100), 15, UITheme.WARN), "Progress"))
	if by_hand:
		var cost: float = _quote(w["kind"]) * maxf(0.2, 1.0 - w["progress"])
		var b := UITheme.ibtn("hammer", UITheme.money(cost), true, state["treasury"] >= cost, 14)
		Tip.on(b, "Hand the rest to the builders")
		b.pressed.connect(func(): _send({"type": "crew", "work": w["id"]}))
		r.add_child(b)


func _quote(kind: String) -> float:
	return state.get("builder", {}).get("quotes", {}).get(kind, Infra.HOOKUP_CREW_COST if kind == "hookup" else Infra.ROAD_CREW_COST)


func _eta(kind: String) -> int:
	return state.get("builder", {}).get("etas", {}).get(kind, 0)


func _ibtn(icon: String, text: String, a: Dictionary, enabled := true, soft := true) -> Button:
	var b := UITheme.ibtn(icon, text, soft, enabled, 15)
	b.pressed.connect(func(): _send(a))
	return b


func _road_panel(k: String) -> void:
	var pr: Dictionary = Layout.PLANNED_ROADS[k]
	var c := _card(_side)
	c.add_child(UITheme.chip("road", pr["name"], 24))
	var built: bool = state["roads"][k]["built"]
	if built:
		c.add_child(UITheme.sym("check", 28, UITheme.GOOD))
		return
	var lots := []
	for l in Layout.LOTS:
		if l["road"] == k:
			lots.append(l["id"])
	c.add_child(Tip.on(UITheme.chip("house", " ".join(lots), 15, UITheme.MUTED), "Lots this road opens"))
	var w := _work_for("road", k)
	if not w.is_empty():
		_work_controls(c, w)
		return
	var r := _row(c)
	r.add_child(Tip.on(_ibtn("crane", "%s  ~%dh" % [UITheme.money(_quote("road")), _eta("road")], {"type": "road", "road": k, "mode": "crew"}, state["treasury"] >= _quote("road"), false), "Hire the builders: cost and time"))
	r.add_child(Tip.on(_ibtn("hand", "Free", {"type": "road", "road": k, "mode": "hand"}), "Build it yourself: slow, free"))


func _parcel_panel(pid: String) -> void:
	var pc: Dictionary = state["parcels"][pid]
	var c := _card(_side)
	var hh := _row(c)
	hh.add_child(Tip.on(UITheme.dot(Infra.ZONE_COLOR.get(pc["zone"], UITheme.INK), 22), "Zone: " + (pc["zone"].capitalize() if pc["zone"] != "" else "none")))
	hh.add_child(UITheme.label(pc["name"], 24))
	var zone: String = pc["zone"]
	var zr := HFlowContainer.new()
	zr.add_theme_constant_override("h_separation", 6)
	zr.add_theme_constant_override("v_separation", 6)
	c.add_child(zr)
	for z in Infra.ZONES + [""]:
		zr.add_child(Tip.on(_btn(z.capitalize() if z != "" else "-", {"type": "zone", "parcel": pid, "zone": z}, z != zone), ("Zone as " + z) if z != "" else "Remove the zone"))
	var mr := _row(c)
	mr.add_child(Tip.on(_btn("Strict", {"type": "zone_mixed", "parcel": pid, "on": false}, pc["mixed"]), "Only the zoned use"))
	mr.add_child(Tip.on(_btn("Mixed", {"type": "zone_mixed", "parcel": pid, "on": true}, not pc["mixed"]), "Fitting extras allowed too"))
	var gap := Control.new()
	gap.custom_minimum_size.x = 16
	mr.add_child(gap)
	mr.add_child(Tip.on(_ibtn("hammer", "Developers" if not pc["released"] else "Developers: on", {"type": "release", "parcel": pid, "on": not pc["released"]}, true), "Let NPC developers build here at their own cost"))
	var kinds := Infra.allowed_kinds(zone, pc["mixed"])
	var kr := _row(c, 6)
	for k in kinds:
		var iv := UITheme.sym(MayorPanel.KIND_ICON.get(k, "house"), 26)
		Tip.on(iv, "Allowed: " + Infra.kind_name(k))
		kr.add_child(iv)
	var pf := HFlowContainer.new()
	pf.add_theme_constant_override("h_separation", 10)
	c.add_child(pf)
	for l in state["lots"]:
		var def := Layout.lot_by_id(l["id"])
		if Layout.parcel_at(def["pos"]) == pid:
			var icon: String = "zone" if l["kind"] == "" else MayorPanel.KIND_ICON.get(l["build_kind"] if l["kind"] == "construction" else l["kind"], "house")
			if def["road"] != "" and not state["roads"][def["road"]]["built"]:
				icon = "lock"
			pf.add_child(Tip.on(UITheme.chip(icon, l["id"], 15, UITheme.INK if l["kind"] == "" else UITheme.MUTED), "Lot %s: " % l["id"] + ("needs its road" if icon == "lock" else ("empty" if l["kind"] == "" else Infra.kind_name(l["build_kind"] if l["kind"] == "construction" else l["kind"])))))

	var uc := _card(_side)
	var utils: Dictionary = state["utils"]
	for u in Infra.UTILS:
		var row := VBoxContainer.new()
		uc.add_child(row)
		var top := _row(row)
		var nm := UITheme.chip("util:" + u, Infra.UTIL_NAME[u], 17)
		nm.custom_minimum_size.x = 140
		top.add_child(nm)
		var dem: float = pc["demand"][u]
		if pc["hook"][u]:
			var sv: float = pc["served"][u]
			top.add_child(Tip.on(UITheme.bar(sv, UITheme.GOOD if sv > 0.95 else UITheme.BAD, 120, 12), "Share of demand supplied"))
			top.add_child(Tip.on(UITheme.label("%d%%  ·  %.1f/h" % [int(sv * 100), dem], 15, UITheme.GOOD if sv > 0.95 else UITheme.BAD), "Supplied · demand per hour"))
		else:
			var w := _work_for("hookup", pid + "|" + u)
			if not w.is_empty():
				_work_controls(row, w)
			else:
				top.add_child(Tip.on(UITheme.sym("cross", 18, UITheme.BAD if dem > 0.0 and u in Infra.ESSENTIAL else UITheme.MUTED), "Not hooked up"))
				top.add_child(Tip.on(_ibtn("crane", UITheme.money(_quote("hookup")), {"type": "hookup", "parcel": pid, "util": u, "mode": "crew"}, state["treasury"] >= _quote("hookup")), "Hook up: hire the builders (~%dh)" % _eta("hookup")))
				top.add_child(Tip.on(_ibtn("hand", "", {"type": "hookup", "parcel": pid, "util": u, "mode": "hand"}), "Hook up by hand: free, hold E at the site"))
		if not utils[u]["import_on"] and pc["hook"][u]:
			var has_plant := false
			for b in state["biz"].values():
				if b.has("plant") and b["plant"]["util"] == u:
					has_plant = true
			if not has_plant:
				top.add_child(Tip.on(UITheme.sym("warn", 20), "Imports off and no plant: nothing flows"))


func _jobs_panel() -> void:
	var h := _row(_jobs, 18)
	h.add_child(Tip.on(UITheme.sym("hammer", 24), "Works in progress"))
	for w in state["works"]:
		var ch := UITheme.chip("hand" if w["mode"] == "hand" else "hammer", "%d%%" % int(w["progress"] * 100), 15)
		Tip.on(ch, w["label"] + (": by hand" if w["mode"] == "hand" else ""))
		h.add_child(ch)
	for p in state.get("builder", {}).get("projects", []):
		if p["kind"] in ["road", "hookup"]:
			var ch2 := UITheme.chip("crane", "%d%%" % int(p["progress"] * 100), 15)
			Tip.on(ch2, p["label"] + ": builders")
			h.add_child(ch2)
