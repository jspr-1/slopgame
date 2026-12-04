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
	header.add_child(UITheme.label("Planning Table", 28))
	var hint := UITheme.label("   Click an area to zone it and hook it up. Click an orange dashed road to build it.", 15, UITheme.MUTED)
	header.add_child(hint)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	_clock = UITheme.label("", 18, UITheme.MUTED)
	header.add_child(_clock)
	var close := Button.new()
	close.text = "  Close (Esc)  "
	close.pressed.connect(close_panel)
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
	var font := ThemeDB.fallback_font
	_map.draw_rect(Rect2(Vector2.ZERO, _map.size), Color("cfe8b8"))
	var r := _map_rect()
	var sc: float = r[1]
	var parcels: Dictionary = state["parcels"]
	for p in Layout.PARCELS:
		var pc: Dictionary = parcels[p["id"]]
		var rect: Array = p["rect"]
		var a := _to_map(Vector2(rect[0], rect[1]))
		var b := _to_map(Vector2(rect[2], rect[3]))
		var col: Color = Infra.ZONE_COLOR.get(pc["zone"], Color.WHITE)
		_map.draw_rect(Rect2(a, b - a), Color(col, 0.35))
		var sel: bool = p["id"] == selected and selected_road == ""
		_map.draw_rect(Rect2(a, b - a), Color("26324d") if sel else Color(col.darkened(0.3), 0.8), false, 3.0 if sel else 1.5)

	for rd in Layout.ROADS:
		_map.draw_line(_to_map(rd[0]), _to_map(rd[1]), Color("5d6476"), maxf(3.0, 6.0 * sc))
	var roads: Dictionary = state["roads"]
	for k in Layout.PLANNED_ROADS:
		var pr: Dictionary = Layout.PLANNED_ROADS[k]
		var pa := _to_map(pr["a"])
		var pb := _to_map(pr["b"])
		if roads[k]["built"]:
			_map.draw_line(pa, pb, Color("5d6476"), maxf(3.0, 6.0 * sc))
		else:
			_map.draw_dashed_line(pa, pb, Color("f0a040") if selected_road != k else Color("c0602a"), maxf(3.0, 5.0 * sc), 10.0)
			_map.draw_string(font, (pa + pb) * 0.5 + Vector2(6, -6), pr["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("a0602a"))
	for b in [Layout.OFFICE, Layout.STORE, Layout.WAREHOUSE, Layout.FARM]:
		var s: Vector3 = b["size"]
		var half := Vector2(s.x, s.z) * 0.5
		if absf(sin(b["rot"])) > 0.5:
			half = Vector2(half.y, half.x)
		var c := _to_map(b["pos"])
		_map.draw_rect(Rect2(c - half * sc, half * 2.0 * sc), Color("f5f2ea"))
		_map.draw_rect(Rect2(c - half * sc, half * 2.0 * sc), Color("6a7590"), false, 1.0)
	for h in Layout.HOUSES:
		var c2 := _to_map(h["pos"])
		_map.draw_rect(Rect2(c2 - Vector2(4, 4) * sc, Vector2(8, 8) * sc), Color("e2645a"))
	var lots := {}
	for l in state["lots"]:
		lots[l["id"]] = l
	for def in Layout.LOTS:
		var l: Dictionary = lots.get(def["id"], {})
		var half2: Vector2 = (Layout.LARGE_LOT if def["size"] == "large" else Vector2(8, 8)) * 0.5
		if absf(sin(def["rot"])) > 0.5:
			half2 = Vector2(half2.y, half2.x)
		var c3 := _to_map(def["pos"])
		var rr := Rect2(c3 - half2 * sc, half2 * 2.0 * sc)
		var kind: String = l.get("kind", "")
		if kind == "":
			_map.draw_rect(rr, Color(1, 1, 1, 0.5))
			_map.draw_rect(rr, Color("a07a50"), false, 1.0)
		elif Infra.is_plant(kind):
			var u: String = Infra.PLANTS[kind]["util"]
			_map.draw_rect(rr, Infra.UTIL_COLOR[u])
			_map.draw_string(font, rr.position + Vector2(2, rr.size.y * 0.5 + 5), Infra.PLANTS[kind]["name"], HORIZONTAL_ALIGNMENT_LEFT, rr.size.x + 40, 11, Color("26324d"))
		else:
			_map.draw_rect(rr, Color("f0a040") if kind == "construction" else Color("e2645a") if kind == "house" else Color("d9953f"))
		_map.draw_string(font, rr.position + Vector2(1, -2), def["id"], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("26324d"))
	# area labels last, on a light tag so roads don't cover them
	for p in Layout.PARCELS:
		var pc2: Dictionary = parcels[p["id"]]
		var rect2: Array = p["rect"]
		var a2 := _to_map(Vector2(rect2[0], rect2[1])) + Vector2(4, 4)
		var line2: String = "not zoned" if pc2["zone"] == "" else "%s%s" % [pc2["zone"], ", mixed" if pc2["mixed"] else ""]
		if pc2["released"]:
			line2 += ", developers"
		var w1 := maxf(font.get_string_size(p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, font.get_string_size(line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x)
		var hooked := 0
		for u in Infra.UTILS:
			if pc2["hook"][u]:
				hooked += 1
		w1 = maxf(w1, hooked * 12.0)
		_map.draw_rect(Rect2(a2, Vector2(w1 + 8, 46)), Color(1, 1, 1, 0.85))
		_map.draw_string(font, a2 + Vector2(4, 14), p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("26324d"))
		_map.draw_string(font, a2 + Vector2(4, 28), line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Infra.ZONE_COLOR.get(pc2["zone"], UITheme.MUTED).darkened(0.4))
		var x := a2.x + 9
		for u in Infra.UTILS:
			if pc2["hook"][u]:
				_map.draw_circle(Vector2(x, a2.y + 38), 4.5, Infra.UTIL_COLOR[u])
				x += 12
	for w in state["works"]:
		var wp: Vector3 = w["pos"]
		var m := _to_map(Vector2(wp.x, wp.z))
		_map.draw_circle(m, 7, Color("f0803c"))
		_map.draw_string(font, m + Vector2(9, 4), "%d%%" % int(w["progress"] * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("a0401c"))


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
	_clock.text = "%s     Treasury %s" % [state["clock"], UITheme.money(state["treasury"])]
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
	return {}


func _work_controls(parent: Control, w: Dictionary) -> void:
	var r := _row(parent)
	var by_hand: bool = w["mode"] == "hand"
	r.add_child(UITheme.label("In progress: %d%% %s" % [int(w["progress"] * 100), "(by hand: go to the work site and hold E)" if by_hand else "(crew working 7:00-19:00)"], 15, UITheme.WARN))
	if by_hand:
		var cost: float = (Infra.HOOKUP_CREW_COST if w["kind"] == "hookup" else Infra.ROAD_CREW_COST) * (1.0 - w["progress"])
		r.add_child(_btn("Hire a crew to finish (%s)" % UITheme.money(cost), {"type": "crew", "work": w["id"]}, state["treasury"] >= cost))


func _road_panel(k: String) -> void:
	var pr: Dictionary = Layout.PLANNED_ROADS[k]
	var c := _card(_side)
	c.add_child(UITheme.label(pr["name"], 24))
	var built: bool = state["roads"][k]["built"]
	if built:
		c.add_child(UITheme.label("Built. The plots along it can be used.", 16, UITheme.GOOD))
		return
	var lots := []
	for l in Layout.LOTS:
		if l["road"] == k:
			lots.append(l["id"])
	c.add_child(_wrap("Planned road. Building it opens plots %s." % ", ".join(lots), 15))
	var w := _work_for("road", k)
	if not w.is_empty():
		_work_controls(c, w)
		return
	var r := _row(c)
	r.add_child(_btn("Hire a road crew (%s, %d work hours)" % [UITheme.money(Infra.ROAD_CREW_COST), int(Infra.ROAD_HOURS)], {"type": "road", "road": k, "mode": "crew"}, state["treasury"] >= Infra.ROAD_CREW_COST, false))
	r.add_child(_btn("Build it by hand (free, slow)", {"type": "road", "road": k, "mode": "hand"}))
	c.add_child(_wrap("By hand: a work site appears on the road. Walk there and hold E to lay paving. Any mayor can help, and you can still hire a crew later.", 14))


func _parcel_panel(pid: String) -> void:
	var pc: Dictionary = state["parcels"][pid]
	var c := _card(_side)
	c.add_child(UITheme.label(pc["name"], 24))
	var zone: String = pc["zone"]
	c.add_child(UITheme.label("Zone: " + (zone.capitalize() if zone != "" else "not zoned") + ("" if zone == "" else ("  ·  mixed use" if pc["mixed"] else "  ·  strict")), 17, Infra.ZONE_COLOR.get(zone, UITheme.INK).darkened(0.35)))
	var zr := HFlowContainer.new()
	zr.add_theme_constant_override("h_separation", 6)
	zr.add_theme_constant_override("v_separation", 6)
	c.add_child(zr)
	for z in Infra.ZONES + [""]:
		zr.add_child(_btn(z.capitalize() if z != "" else "Unzoned", {"type": "zone", "parcel": pid, "zone": z}, z != zone))
	var mr := _row(c)
	mr.add_child(_btn("Strict", {"type": "zone_mixed", "parcel": pid, "on": false}, pc["mixed"]))
	mr.add_child(_btn("Mixed use", {"type": "zone_mixed", "parcel": pid, "on": true}, not pc["mixed"]))
	c.add_child(_wrap("Strict: only the zoned use. Mixed: the zoned use dominates, but fitting extras are allowed and NPC developers may open them when there is demand.", 13))
	var kinds := Infra.allowed_kinds(zone, pc["mixed"])
	c.add_child(_wrap("Allowed here: " + (", ".join(kinds.map(func(k): return Infra.kind_name(k))) if not kinds.is_empty() else "nothing until it is zoned"), 14, UITheme.INK))
	var dr := _row(c)
	dr.add_child(UITheme.label("Empty plots: " + ("released to NPC developers" if pc["released"] else "kept for the mayors"), 15))
	dr.add_child(_btn("Keep them" if pc["released"] else "Release to developers", {"type": "release", "parcel": pid, "on": not pc["released"]}))
	c.add_child(_wrap("Developers build at their own cost on released plots, once the area has water and electricity hookups.", 13))
	var plots := []
	for l in state["lots"]:
		var def := Layout.lot_by_id(l["id"])
		if Layout.parcel_at(def["pos"]) == pid:
			var st: String = "empty" if l["kind"] == "" else ("building %s" % Infra.kind_name(l["build_kind"]).to_lower() if l["kind"] == "construction" else Infra.kind_name(l["kind"]).to_lower())
			if def["road"] != "" and not state["roads"][def["road"]]["built"]:
				st += ", needs " + Layout.PLANNED_ROADS[def["road"]]["name"]
			plots.append("%s%s: %s" % [l["id"], " (large)" if def["size"] == "large" else "", st])
	if not plots.is_empty():
		c.add_child(_wrap("Plots: " + ";  ".join(plots), 14, UITheme.INK))

	var uc := _card(_side)
	uc.add_child(UITheme.label("Utility hookups", 20))
	uc.add_child(_wrap("A hooked-up area gets its share of what local plants and imports supply. Poles, hydrants and boxes appear in the street.", 13))
	var utils: Dictionary = state["utils"]
	for u in Infra.UTILS:
		var row := VBoxContainer.new()
		uc.add_child(row)
		var top := _row(row)
		var dot := ColorRect.new()
		dot.color = Infra.UTIL_COLOR[u]
		dot.custom_minimum_size = Vector2(14, 14)
		top.add_child(dot)
		var nm := UITheme.label(Infra.UTIL_NAME[u], 17)
		nm.custom_minimum_size.x = 100
		top.add_child(nm)
		var dem: float = pc["demand"][u]
		if pc["hook"][u]:
			var s: float = pc["served"][u]
			top.add_child(UITheme.label("Connected · %d%% supplied · uses %.1f/h" % [int(s * 100), dem], 15, UITheme.GOOD if s > 0.95 else UITheme.BAD))
		else:
			var w := _work_for("hookup", pid + "|" + u)
			if not w.is_empty():
				_work_controls(row, w)
			else:
				top.add_child(UITheme.label("No hookup", 15, UITheme.BAD if dem > 0.0 and u in Infra.ESSENTIAL else UITheme.MUTED))
				top.add_child(_btn("Crew " + UITheme.money(Infra.HOOKUP_CREW_COST), {"type": "hookup", "parcel": pid, "util": u, "mode": "crew"}, state["treasury"] >= Infra.HOOKUP_CREW_COST))
				top.add_child(_btn("By hand", {"type": "hookup", "parcel": pid, "util": u, "mode": "hand"}))
		if not utils[u]["import_on"] and pc["hook"][u]:
			var has_plant := false
			for b in state["biz"].values():
				if b.has("plant") and b["plant"]["util"] == u:
					has_plant = true
			if not has_plant:
				row.add_child(UITheme.label("    No supply: build a plant or switch on imports (dashboard, Utilities tab).", 13, UITheme.WARN))


func _jobs_panel() -> void:
	_jobs.add_child(UITheme.label("Work in progress", 18))
	if state["works"].is_empty():
		_jobs.add_child(UITheme.label("Nothing being built. Roads and hookups can be built by a paid crew or by hand.", 14, UITheme.MUTED))
		return
	for w in state["works"]:
		var lb: String = w["label"]
		_jobs.add_child(UITheme.label("%s: %d%%  %s" % [lb.left(1).to_upper() + lb.substr(1), int(w["progress"] * 100), "by hand (hold E at the work site)" if w["mode"] == "hand" else "crew"], 15))
