class_name MayorPanel
extends Control
## The mayor's laptop (2D). Opened on the laptop in the mayor's office for everything, or at a
## business / building lot / plant office for just that place. Pictures and a few numbers, no prose.
## Buttons send actions to the host; big decisions go through a stamp form first.

signal action(a: Dictionary)
signal closed
signal stamp(form: Dictionary, a: Dictionary)
signal ui(what: String)

const TABS := ["Status", "Money", "Business", "Utilities", "Build"]
const MODE_ICON := {"mayor": "house", "coop": "people", "npc": "person"}
const MODE_NAME := {"mayor": "Town", "coop": "Co-op", "npc": "Private"}
const STRAT_ICON := {"cheap": "down", "balanced": "check", "premium": "star"}
const KIND_ICON := {"house": "house", "apartments": "apartments", "school": "cap", "bakery": "bread", "greenhouse": "vegetables", "transport_hub": "truck",
	"waterworks": "util:water", "power_plant": "util:power", "gasworks": "util:gas", "datacenter": "util:internet", "exchange": "util:phone"}
const IN_ROWS := [["income_tax", "person", "Income tax"], ["sales_tax", "cart", "Sales tax"], ["business_tax", "crate", "Business tax"],
	["dividends", "up", "Town firms"], ["utility_bills", "bolt", "Bills"], ["grants", "star", "Grants"]]
const OUT_ROWS := [["wages", "person", "Clerks"], ["upkeep", "road", "Upkeep"], ["building", "hammer", "Building"],
	["funding", "coin", "Invested"], ["utility_imports", "truck", "Imports"], ["subsidies", "heart", "Subsidies"], ["pensions", "person", "Pensions"]]

var state := {}
var full_access := true
var focus_biz := ""
var focus_lot := ""
var hire_open := ""
var money_day := "yday"
var _tabs: TabContainer
var _boxes := {}
var _clock: Label
var _cash: HBoxContainer
var _title: Label
var _title_icon: IconView
var _speed: HBoxContainer
var _pending := false
var _tax_drag := ""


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
		margin.add_theme_constant_override("margin_" + side, 36)
	add_child(margin)
	var panel := PanelContainer.new()
	margin.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	v.add_child(header)
	_title_icon = UITheme.sym("gear", 34)
	header.add_child(_title_icon)
	_title = UITheme.label("", 28)
	header.add_child(_title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	_speed = HBoxContainer.new()
	_speed.add_theme_constant_override("separation", 4)
	header.add_child(_speed)
	_cash = HBoxContainer.new()
	header.add_child(_cash)
	_clock = UITheme.label("", 18, UITheme.MUTED)
	header.add_child(_clock)
	var close := UITheme.ibtn("cross", "", false)
	Tip.on(close, "Close (Q)")
	close.pressed.connect(close_panel)
	header.add_child(close)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_tabs)
	for t in TABS:
		var sc := ScrollContainer.new()
		sc.name = t
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_tabs.add_child(sc)
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 12)
		sc.add_child(box)
		_boxes[t] = box
	_tabs.tab_changed.connect(func(_i): _rebuild())


func open(tab: String, biz := "", lot := "") -> void:
	full_access = tab == "Status"
	focus_biz = biz
	focus_lot = lot
	hire_open = ""
	for i in TABS.size():
		_tabs.set_tab_hidden(i, not full_access and TABS[i] != tab)
	_tabs.current_tab = TABS.find(tab)
	var b: Dictionary = state.get("biz", {}).get(biz, {})
	_title.text = "Laptop" if full_access else (b.get("name", "") if not b.is_empty() else ("Business" if lot == "" else "Lot " + lot))
	_title_icon.id = "gear" if full_access else (Sym.BIZ_ICON.get(b.get("type", ""), "hammer") if not b.is_empty() else "hammer")
	_title_icon.queue_redraw()
	_speed.visible = full_access
	visible = true
	_rebuild()


func show_tab(tab: String, biz := "") -> void:
	_tabs.current_tab = TABS.find(tab)
	if biz != "":
		hire_open = biz
	_rebuild()


func close_panel() -> void:
	if visible:
		visible = false
		closed.emit()


func update_state(s: Dictionary) -> void:
	state = s
	if not visible:
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or _tax_drag != "":
		_pending = true
		return
	_rebuild()


func _process(_d: float) -> void:
	if _pending and visible and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _tax_drag == "":
		_pending = false
		_rebuild()


func _rebuild() -> void:
	if state.is_empty():
		return
	_clock.text = state["clock"]
	for c in _cash.get_children():
		c.queue_free()
	_cash.add_child(Tip.on(UITheme.chip("coin", UITheme.money(state["treasury"]), 20, UITheme.GOOD if state["treasury"] >= 0 else UITheme.BAD), "Town money"))
	Tip.on(_clock, "Day and time")
	for c in _speed.get_children():
		c.queue_free()
	for spd in [1, 2, 5, 10]:
		var sb := UITheme.ibtn("play" if spd == 1 else "", "x%d" % spd, true, int(state["speed"]) != spd, 14)
		sb.pressed.connect(func(): _send({"type": "speed", "value": spd}))
		Tip.on(sb, "Game speed x%d" % spd)
		_speed.add_child(sb)
	var tab: String = TABS[_tabs.current_tab]
	var box: VBoxContainer = _boxes[tab]
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	match tab:
		"Status":
			_build_status(box)
		"Money":
			_build_money(box)
		"Utilities":
			_build_utilities(box)
		"Business":
			_build_businesses(box)
		"Build":
			_build_lots(box)


# ---------------------------------------------------------------- helpers

func _send(a: Dictionary) -> void:
	action.emit(a)


func _act(btn: Button, a: Dictionary, form := {}) -> Button:
	if form.is_empty():
		btn.pressed.connect(func(): _send(a))
	else:
		btn.pressed.connect(func(): stamp.emit(form, a))
	return btn


func _card(parent: Control, min_w := 0.0, expand := false) -> VBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Card"
	if expand:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if min_w > 0.0:
		p.custom_minimum_size.x = min_w
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v


func _row(parent: Control, sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h


func _flow(parent: Control, sep := 10) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", sep)
	f.add_theme_constant_override("v_separation", sep)
	parent.add_child(f)
	return f


func _gap(parent: Control, w := 12.0) -> void:
	var c := Control.new()
	c.custom_minimum_size.x = w
	parent.add_child(c)


func _spacer(parent: Control) -> void:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)


func _hist(key: String) -> Array:
	return state["hist"].get(key, [])


func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


func _signed(v: float) -> String:
	return ("+" if v >= 0 else "-") + UITheme.money(absf(v))


# ---------------------------------------------------------------- status

func _build_status(box: VBoxContainer) -> void:
	var s := state
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(grid)
	var y: Dictionary = s["budget_yday"] if not s["budget_yday"].is_empty() else s["budget_today"]
	var net := 0.0
	for r in IN_ROWS:
		net += y.get(r[0], 0.0)
	for r in OUT_ROWS:
		net -= y.get(r[0], 0.0)
	var idx: float = s.get("price_idx", 1.0)
	_sector(grid, "coin", "Economy", clampf(0.5 + net / 400.0, 0.0, 1.0) * 0.5 + clampf(1.6 - idx, 0.0, 1.0) * 0.5, [
		["coin", UITheme.money(s["treasury"]), "Town money"], [("up" if net >= 0 else "down"), _signed(net) + "/d", "Yesterday's net", Tip.budget_rows(y)],
		["cart", _pct(idx), "Shop prices vs fair (100% = fair)"]])
	var sup := 1.0
	for u in Infra.ESSENTIAL:
		var ut: Dictionary = s["utils"][u]
		if ut["demand"] > 0.0:
			sup = minf(sup, 1.0 - ut["unserved"] / ut["demand"])
	var broken := 0
	for b in s["biz"].values():
		if b.has("plant") and b["plant"]["broken"]:
			broken += 1
	var sup_rows := []
	for u in Infra.ESSENTIAL:
		var ut2: Dictionary = s["utils"][u]
		sup_rows.append(["util:" + u, Infra.UTIL_NAME[u], _pct(1.0 - ut2["unserved"] / ut2["demand"]) if ut2["demand"] > 0.0 else "100%"])
	_sector(grid, "bolt", "Infrastructure", sup - broken * 0.3, [["util:power", _pct(sup), "Water and power supplied", sup_rows], ["wrench", str(broken), "Broken plants"], ["hammer", str(s["works"].size()), "Works in progress"]])
	var happy: float = s["happiness"]
	var jobless: int = s["pop"] - s["employed"]
	_sector(grid, "people", "Citizens", happy * 1.2 - jobless * 0.03, [["people", "%d/%d" % [s["pop"], s["cap"]], "Villagers / homes"], ["smile" if happy >= 0.5 else "frown", _pct(happy), "Average mood"], ["person", "%d" % jobless, "Without a job"]])
	var ships: Array = s["region"]["ships"]
	var late := ships.filter(func(x): return x["status"] != "ok").size()
	var wh: Dictionary = s["biz"]["warehouse"]
	var fill := 0.0
	for g in wh["targets"]:
		fill += minf(1.5, wh["stock"].get(g, 0.0) / maxf(1.0, wh["targets"][g]))
	fill /= maxf(1, wh["targets"].size())
	_sector(grid, "truck", "Trade", fill - late * 0.15, [["truck", str(ships.size()), "Trade trucks on the road"], ["clock", str(late), "Delayed trucks"], ["crate", _pct(fill), "Depot stock vs target"]])
	for c in grid.get_children():
		(c as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var row := _row(box, 12)
	var gc := _card(row, 0.0, true)
	var co: Dictionary = s.get("council", {})
	var gh := _row(gc)
	gh.add_child(Tip.on(UITheme.chip("star", Council.stage_name(co.get("stage", 0)), 20, UITheme.INK, 28), "Village stage: meet every wish to grow (+%s)" % UITheme.money(Council.STAGE_GRANT)))
	var gf := _flow(gc, 14)
	for g in co.get("goals", []):
		var ch := UITheme.chip(g["icon"], g["text"], 16, UITheme.INK if not g["done"] else UITheme.GOOD)
		ch.add_child(UITheme.sym("check" if g["done"] else "clock", 18, UITheme.GOOD if g["done"] else UITheme.MUTED))
		Tip.on(ch, "Village wish: " + ("done" if g["done"] else "not yet"))
		gf.add_child(ch)
	var pc := _card(row, 460)
	var paper: Dictionary = co.get("paper", {})
	var ph := _row(pc)
	ph.add_child(Tip.on(UITheme.sym("paper", 30), "Today's newspaper"))
	if paper.is_empty():
		ph.add_child(UITheme.label("...", 18, UITheme.MUTED))
	else:
		var l := UITheme.label(paper["lead"]["text"], 18)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 300
		ph.add_child(l)
		var rb := UITheme.ibtn("paper", "Read")
		rb.pressed.connect(func(): ui.emit("paper"))
		ph.add_child(rb)
	if not co.get("decision", {}).is_empty():
		pc.add_child(Tip.on(UITheme.chip("warn", co["decision"]["text"], 15, UITheme.WARN), "Waiting for your decision in the newspaper"))

	var ac := _card(box)
	var af := _flow(ac, 18)
	for id in Council.ADVISOR_ORDER:
		var adv: Dictionary = Council.ADVISORS[id]
		var issues: Array = co.get("advisors", {}).get(id, {}).get("issues", [])
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		h.add_child(UITheme.dot(adv["color"], 18))
		h.add_child(UITheme.label(adv["name"], 16, UITheme.MUTED))
		if not issues.is_empty():
			h.add_child(UITheme.chip(issues[0]["icon"], issues[0]["text"], 16, [UITheme.GOOD, UITheme.WARN, UITheme.BAD][issues[0]["sev"]]))
		Tip.on(h, "%s advisor: top worry. Visit their office for more" % adv["role"])
		af.add_child(h)

	var charts := _row(box, 12)
	charts.add_child(LineChart.new().setup("", [{"values": _hist("treasury"), "color": UITheme.ACCENT, "label": "$"}], "$"))
	charts.add_child(LineChart.new().setup("", [
		{"values": _hist("pop"), "color": Color("e2645a"), "label": "pop"},
		{"values": _hist("happiness"), "color": UITheme.GOOD, "label": "mood"}]))


func _sector(parent: Control, icon: String, name: String, score: float, kpis: Array) -> void:
	var c := _card(parent, 0.0, true)
	var h := _row(c, 8)
	h.add_child(UITheme.sym(icon, 30))
	h.add_child(UITheme.label(name, 19))
	_spacer(h)
	var sc := score
	h.add_child(Tip.on(UITheme.dot(UITheme.light(sc), 22), "Overall: " + ("good" if sc >= 0.66 else ("so-so" if sc >= 0.4 else "needs attention"))))
	var k := _row(c, 18)
	for kp in kpis:
		var ch := UITheme.chip(kp[0], kp[1], 20)
		if kp.size() > 2:
			Tip.on(ch, kp[2], kp[3] if kp.size() > 3 else [])
		k.add_child(ch)


# ---------------------------------------------------------------- money

func _build_money(box: VBoxContainer) -> void:
	var top := _row(box, 8)
	for d in [["today", "Today"], ["yday", "Yesterday"]]:
		var b := UITheme.ibtn("clock" if d[0] == "today" else "", d[1], true, money_day != d[0], 15)
		b.pressed.connect(func(): money_day = d[0]; _rebuild())
		top.add_child(b)
	var bud: Dictionary = state["budget_today"] if money_day == "today" or state["budget_yday"].is_empty() else state["budget_yday"]
	var tin := 0.0
	var tout := 0.0
	var mx := 1.0
	for r in IN_ROWS:
		tin += bud.get(r[0], 0.0)
		mx = maxf(mx, bud.get(r[0], 0.0))
	for r in OUT_ROWS:
		tout += bud.get(r[0], 0.0)
		mx = maxf(mx, bud.get(r[0], 0.0))
	var flow := _row(box, 16)
	var left := _card(flow, 0.0, true)
	left.add_child(Tip.on(UITheme.chip("up", _signed(tin), 22, UITheme.GOOD), "Money in"))
	for r in IN_ROWS:
		_flow_row(left, r, bud.get(r[0], 0.0), mx, UITheme.GOOD)
	var mid := _card(flow, 220)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	var cc := CenterContainer.new()
	cc.add_child(Tip.on(UITheme.sym("coin", 64), "Town money"))
	mid.add_child(cc)
	var tl := UITheme.label(UITheme.money(state["treasury"]), 26)
	Tip.on(tl, "Town money")
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(tl)
	var nl := UITheme.label(_signed(tin - tout), 22, UITheme.GOOD if tin >= tout else UITheme.BAD)
	Tip.on(nl, "Net: in minus out")
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(nl)
	var right := _card(flow, 0.0, true)
	right.add_child(Tip.on(UITheme.chip("down", _signed(-tout), 22, UITheme.BAD), "Money out"))
	for r in OUT_ROWS:
		_flow_row(right, r, bud.get(r[0], 0.0), mx, UITheme.BAD)

	var tc := _card(box)
	tc.add_child(Tip.on(UITheme.chip("tax", "Taxes", 20), "Drag a slider to set a tax"))
	for k in ["income", "sales", "business"]:
		_tax_row(tc, k)
	var office: Dictionary = state["biz"]["office"]
	var oc := _row(tc, 8)
	oc.add_child(Tip.on(UITheme.chip("person", "Clerks  %d" % office["jobs"], 17), "Town Hall clerks: they collect taxes"))
	oc.add_child(Tip.on(_act(UITheme.ibtn("minus"), {"type": "jobs", "biz": "office", "delta": -1}), "One clerk less"))
	oc.add_child(Tip.on(_act(UITheme.ibtn("plus"), {"type": "jobs", "biz": "office", "delta": 1}), "One clerk more"))
	oc.add_child(Tip.on(UITheme.label(UITheme.money(office["wage"]) + "/d", 15, UITheme.MUTED), "Wage per clerk per day"))
	box.add_child(LineChart.new().setup("", [{"values": _hist("treasury"), "color": UITheme.ACCENT, "label": "$"}], "$"))


func _flow_row(parent: Control, r: Array, v: float, mx: float, col: Color) -> void:
	var h := _row(parent, 8)
	var ch := UITheme.chip(r[1], r[2], 16)
	ch.custom_minimum_size.x = 160
	h.add_child(ch)
	Tip.on(h, r[2] + ("" if v <= 0.0 else "  %d%% of the biggest" % roundi(v / mx * 100.0)))
	h.add_child(UITheme.bar(v / mx, col if v > 0.0 else Color("c9d1e0"), 200, 14))
	h.add_child(UITheme.label(UITheme.money(v), 16, col if v > 0.0 else UITheme.MUTED))


## Taxes are continuous numbers: a slider with a live preview of money and mood.
func _tax_row(parent: Control, k: String) -> void:
	var taxes: Dictionary = state["taxes"]
	var cur: float = taxes[k]
	var h := _row(parent, 12)
	var nm := UITheme.label(k.capitalize(), 17)
	nm.custom_minimum_size.x = 90
	h.add_child(nm)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 40.0 if k != "sales" else 25.0
	sl.step = 0.5
	sl.value = cur * 100.0
	sl.custom_minimum_size = Vector2(360, 24)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(Tip.on(sl, "%s tax: drag to change" % k.capitalize()))
	var val := UITheme.label("", 20)
	Tip.on(val, "Tax rate")
	val.custom_minimum_size.x = 70
	h.add_child(val)
	var money_l := UITheme.chip("coin", " ", 17)
	money_l.custom_minimum_size.x = 120
	h.add_child(Tip.on(money_l, "Tax money per day at this rate (estimate)"))
	var mood_l := UITheme.chip("smile", " ", 17)
	h.add_child(Tip.on(mood_l, "Mood effect of this rate"))
	var preview := func(pct: float) -> void:
		var nv := pct / 100.0
		val.text = String.num(pct, 1) + "%"
		var y: Dictionary = state["budget_yday"] if not state["budget_yday"].is_empty() else state["budget_today"]
		var key: String = {"income": "income_tax", "sales": "sales_tax", "business": "business_tax"}[k]
		var base: float = y.get(key, 0.0) / maxf(0.005, cur)
		var est := base * nv
		(money_l.get_child(1) as Label).text = "%s/d" % UITheme.money(est)
		var w: float = {"income": 2.0, "sales": 1.5, "business": 0.0}[k]
		var dm := -(nv - 0.10 if k == "income" else nv - 0.06) * w * 100.0 * 0.6 if w > 0.0 else 0.0
		var ml := mood_l.get_child(1) as Label
		ml.text = "%+d" % roundi(dm)
		ml.add_theme_color_override("font_color", UITheme.GOOD if dm >= 0.0 else UITheme.BAD)
		var mi := mood_l.get_child(0) as IconView
		mi.id = "smile" if dm >= 0.0 else "frown"
		mi.queue_redraw()
	preview.call(cur * 100.0)
	sl.value_changed.connect(func(v): preview.call(v); if _tax_drag == "": _send({"type": "tax_set", "key": k, "value": v / 100.0}))
	sl.drag_started.connect(func(): _tax_drag = k)
	sl.drag_ended.connect(func(_c): _tax_drag = ""; _send({"type": "tax_set", "key": k, "value": sl.value / 100.0}))


# ---------------------------------------------------------------- businesses

func _build_businesses(box: VBoxContainer) -> void:
	var bz: Dictionary = state["biz"]
	if focus_biz != "" and not full_access:
		if bz.has(focus_biz):
			_biz_card(box, bz[focus_biz])
		return
	for id in bz:
		if bz[id]["type"] != "office":
			_biz_card(box, bz[id])


func _biz_card(box: VBoxContainer, b: Dictionary) -> void:
	var id: String = b["id"]
	var mode: String = b["mode"]
	var npc := mode == "npc"
	var c := _card(box)
	var head := _row(c, 10)
	head.add_child(UITheme.sym(Sym.BIZ_ICON.get(b["type"], "house"), 34))
	head.add_child(UITheme.label(b["name"], 22))
	_gap(head, 10)
	head.add_child(Tip.on(UITheme.chip("coin", UITheme.money(b["cash"]), 18, UITheme.GOOD if b["cash"] > 100 else UITheme.BAD), "Business cash"))
	var pr: float = b["profit_yday"]
	head.add_child(Tip.on(UITheme.chip("up" if pr >= 0 else "down", _signed(pr) + "/d", 18, UITheme.GOOD if pr >= 0 else UITheme.BAD), "Profit yesterday"))
	head.add_child(Tip.on(UITheme.chip("person", "%d/%d" % [b["present"], b["jobs"]], 18), "At work now / jobs"))
	var f: float = b.get("factor", 1.0)
	if f < 0.99:
		head.add_child(Tip.on(UITheme.chip("warn", _pct(f), 18, UITheme.WARN), "Working at %s: utilities missing" % _pct(f)))
	_spacer(head)
	for m in ["mayor", "coop", "npc"]:
		var form := {"icon": MODE_ICON[m], "title": b["name"], "lines": [[MODE_ICON[m], MODE_NAME[m]]]}
		head.add_child(Tip.on(_act(UITheme.ibtn(MODE_ICON[m], MODE_NAME[m], true, mode != m, 15), {"type": "mode", "biz": id, "mode": m}, form),
			{"mayor": "Town runs it: all profit and losses to you", "coop": "Co-op: NPCs set prices, profit split 50/50", "npc": "Private owner: pays business tax"}[m]))

	var row2 := _row(c, 10)
	if b["type"] in Council.HAS_STRATEGY:
		var strat: String = b.get("strategy", "balanced")
		if npc:
			row2.add_child(Tip.on(UITheme.chip(STRAT_ICON[strat], Council.STRATEGY_NAME[strat], 16, UITheme.MUTED), "Owner's strategy"))
		else:
			for s in Council.STRATEGIES:
				row2.add_child(Tip.on(_act(UITheme.ibtn(STRAT_ICON[s], Council.STRATEGY_NAME[s], true, strat != s, 16), {"type": "strategy", "biz": id, "s": s}),
					{"cheap": "Low prices, more sales, thin margin", "balanced": "Middle prices and margin", "premium": "High prices, fewer sales, big margin"}[s]))
		_gap(row2, 20)
	if not npc:
		_manager_box(row2, b)
		_gap(row2, 20)
		row2.add_child(Tip.on(UITheme.sym("person", 22), "Jobs: %d" % b["jobs"]))
		row2.add_child(Tip.on(_act(UITheme.ibtn("minus", "", true, true, 13), {"type": "jobs", "biz": id, "delta": -1}), "One job less"))
		row2.add_child(Tip.on(_act(UITheme.ibtn("plus", "", true, true, 13), {"type": "jobs", "biz": id, "delta": 1}), "One job more"))
		row2.add_child(Tip.on(UITheme.label(UITheme.money(b["wage"]) + "/d", 16), "Wage per worker per day"))
		row2.add_child(Tip.on(_act(UITheme.ibtn("minus", "", true, true, 13), {"type": "wage", "biz": id, "delta": -5}), "Wage -$5"))
		row2.add_child(Tip.on(_act(UITheme.ibtn("plus", "", true, true, 13), {"type": "wage", "biz": id, "delta": 5}), "Wage +$5"))
	_spacer(row2)
	row2.add_child(Tip.on(_act(UITheme.ibtn("coin", "+$500", false, state["treasury"] >= 1.0, 15), {"type": "fund", "biz": id, "amount": 500}), "Invest $500 from the town"))
	if not npc:
		row2.add_child(Tip.on(_act(UITheme.ibtn("coin", "-$500", true, b["cash"] >= 1.0, 15), {"type": "withdraw", "biz": id, "amount": 500}), "Take $500 back to the town"))
	if hire_open == id and not npc and not b.has("manager"):
		_candidates(c, b)

	if b.has("plant"):
		_plant_controls(c, b)
		return
	match b["type"]:
		"store":
			_store_controls(c, b)
		"warehouse":
			_depot_controls(c, b)
		"hub":
			_hub_controls(c, b)
		"construction":
			_builder_controls(c, b)
		_:
			var r := _row(c, 16)
			for k in b["produced_today"]:
				r.add_child(Tip.on(UITheme.chip(k, "+%d" % int(b["produced_today"][k]), 18, UITheme.GOOD), "%s made today" % Region.good_name(k)))
			_gap(r, 20)
			for k in b["stock"]:
				r.add_child(Tip.on(UITheme.chip(k, "%d" % int(b["stock"][k]), 16, UITheme.MUTED), "%s in stock" % Region.good_name(k)))


func _manager_box(row: HBoxContainer, b: Dictionary) -> void:
	if b.has("manager"):
		var m: Dictionary = b["manager"]
		row.add_child(Tip.on(UITheme.dot(Council.TRAIT_COLOR[m["trait"]], 22), "Manager: " + Council.TRAIT_NAME[m["trait"]]))
		row.add_child(Tip.on(UITheme.label("%s · %s" % [m["name"], Council.TRAIT_NAME[m["trait"]]], 16), "Manager runs it day to day"))
		row.add_child(Tip.on(UITheme.label(UITheme.money(m["wage"]) + "/d", 15, UITheme.MUTED), "Manager wage per day"))
		row.add_child(Tip.on(_act(UITheme.ibtn("cross", "", true, true, 12), {"type": "fire", "biz": b["id"]}), "Fire manager"))
	else:
		var hb := UITheme.ibtn("person", "Manager", true, true, 15)
		Tip.on(hb, "Hire a manager")
		hb.pressed.connect(func(): hire_open = "" if hire_open == b["id"] else b["id"]; _rebuild())
		row.add_child(hb)


func _candidates(c: VBoxContainer, b: Dictionary) -> void:
	var r := _row(c, 12)
	for cand in state.get("council", {}).get("candidates", []):
		var p := PanelContainer.new()
		p.theme_type_variation = "Tile"
		r.add_child(p)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		p.add_child(h)
		h.add_child(UITheme.dot(Council.TRAIT_COLOR[cand["trait"]], 26))
		var v := VBoxContainer.new()
		h.add_child(v)
		v.add_child(UITheme.label(cand["name"], 17))
		v.add_child(Tip.on(UITheme.label("%s · %s/d" % [Council.TRAIT_NAME[cand["trait"]], UITheme.money(cand["ask"])], 14, UITheme.MUTED), "Trait · wage they ask"))
		var tb := UITheme.ibtn("hand", "Talk", false, true, 15)
		Tip.on(tb, "Negotiate the wage")
		tb.pressed.connect(func(): ui.emit("talk:%s:%d" % [b["id"], cand["id"]]))
		h.add_child(tb)


func _store_controls(c: VBoxContainer, b: Dictionary) -> void:
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 6)
	c.add_child(g)
	for good in Simulation.RETAIL:
		var price: float = b["prices"][good]
		var fair: float = state["base"][good]
		g.add_child(UITheme.chip(good, Region.good_name(good), 16))
		g.add_child(Tip.on(UITheme.label("$%.2f" % price, 18, UITheme.BAD if price > fair * 1.15 else (UITheme.GOOD if price < fair * 0.95 else UITheme.INK)), "Shop price", [["tag", "Fair price", "$%.2f" % fair]]))
		var have: float = b["stock"][good]
		var tgt: float = maxf(1.0, b["targets"][good])
		g.add_child(Tip.on(UITheme.bar(have / tgt, _stock_col(have / tgt), 160, 12), "Stock vs target: %d / %d" % [int(have), int(tgt)]))
		g.add_child(Tip.on(UITheme.label("%d" % int(have), 15, UITheme.MUTED), "In stock"))
		var so := int(b["stockouts_today"].get(good, 0.0))
		g.add_child(Tip.on(UITheme.chip("cart", str(int(b["sold_today"].get(good, 0.0))), 15), "Sold today") if so == 0 else Tip.on(UITheme.chip("warn", str(so), 15, UITheme.BAD), "Customers found it sold out today"))


func _stock_col(r: float) -> Color:
	return UITheme.BAD if r < 0.25 else (UITheme.WARN if r < 0.55 else (UITheme.GOOD if r < 1.3 else UITheme.ACCENT))


func _depot_controls(c: VBoxContainer, b: Dictionary) -> void:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 6)
	c.add_child(g)
	for good in b["stock"]:
		var dp: Array = state["depot_prices"].get(good, [0.0, 0.0])
		var have: float = b["stock"][good]
		var tgt: float = maxf(1.0, b["targets"].get(good, 1.0))
		g.add_child(UITheme.chip(good, Region.good_name(good), 16))
		g.add_child(Tip.on(UITheme.bar(have / tgt, _stock_col(have / tgt), 160, 12), "Stock vs target: %d / %d" % [int(have), int(tgt)]))
		g.add_child(Tip.on(UITheme.label("%d" % int(have), 15, UITheme.MUTED), "In stock"))
		g.add_child(Tip.on(UITheme.label("$%.2f  /  $%.2f" % [dp[0], dp[1]], 15, UITheme.MUTED), "Depot pays / sells for", [["down", "Pays farms", "$%.2f" % dp[0]], ["up", "Sells to shops", "$%.2f" % dp[1]]]))


func _hub_controls(c: VBoxContainer, b: Dictionary) -> void:
	if b.has("fleet"):
		_cargo_controls(c, b)
		return
	var hub: Dictionary = state.get("region", {}).get("hub", {})
	var r := _row(c, 8)
	for i in b.get("trucks", 0):
		var busy: bool = i < hub.get("out", 0)
		r.add_child(Tip.on(IconView.make("truck", "", 34, Color("c9d1e0") if i >= b["workers"] else (Color("b8a8e0") if busy else Color("7d5fc4"))), "No driver" if i >= b["workers"] else ("Out on a trip" if busy else "Ready")))
	r.add_child(Tip.on(_act(UITheme.ibtn("plus", UITheme.money(Region.HUB_TRUCK_PRICE), true, b["mode"] != "npc" and b["cash"] >= Region.HUB_TRUCK_PRICE, 15), {"type": "hub_truck"}), "Buy a truck"))
	_gap(r, 20)
	r.add_child(Tip.on(UITheme.chip("clock", "$%.2f/h" % float(hub.get("rate", b.get("rate", 2.0))), 17), "Hire rate per truck hour"))
	r.add_child(Tip.on(UITheme.chip("truck", "%d" % b.get("trips_today", 0), 17), "Trips today"))


## The cargo company: level pips and upgrade, the fleet by type (buy), and the dispatch desk.
func _cargo_controls(c: VBoxContainer, b: Dictionary) -> void:
	var npc: bool = b["mode"] == "npc"
	var lv: int = b.get("level", 1)
	var r := _row(c, 6)
	for i in Cargo.MAX_LEVEL:
		r.add_child(Tip.on(UITheme.sym("house", 26 if i < lv else 20, UITheme.ACCENT if i < lv else Color(0.78, 0.8, 0.85)), CargoData.LEVELS[i + 1]["name"]))
	_gap(r, 14)
	if lv < Cargo.MAX_LEVEL:
		var cost: float = Cargo.UPGRADE_COST[lv + 1]
		var why: String = b.get("room", "")
		var ok: bool = not npc and why == "" and b["cash"] >= cost
		r.add_child(Tip.on(_act(UITheme.ibtn("up", UITheme.money(cost), true, ok, 15), {"type": "hub_upgrade"}), CargoData.LEVELS[lv + 1]["name"]))
		if why != "":
			r.add_child(Tip.on(UITheme.sym("warn", 22), "No room: " + why))
	var used: int = b.get("trucks", 0)
	var capn: int = Cargo.CAPACITY[lv]
	r.add_child(Tip.on(UITheme.chip("truck", "%d/%d" % [used, capn], 16), "Fleet / capacity"))
	var f := _row(c, 14)
	for k in Cargo.ORDER:
		var ty: Dictionary = Cargo.TYPES[k]
		var locked: bool = lv < int(ty["level"])
		var n: int = int(b["fleet"].get(k, 0))
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		f.add_child(box)
		var hb := HBoxContainer.new()
		box.add_child(hb)
		hb.add_child(Tip.on(UITheme.sym("v_" + k, 44, Color(0.8, 0.82, 0.86) if locked else Color(0, 0, 0, 0)), k.capitalize()))
		hb.add_child(UITheme.label("%d" % n if not locked else "", 18, UITheme.INK))
		if locked:
			box.add_child(Tip.on(UITheme.chip("lock", "%d" % int(ty["level"]), 14, UITheme.MUTED), "Hub level"))
		else:
			box.add_child(Tip.on(_act(UITheme.ibtn("plus", UITheme.money(ty["price"]), true, not npc and used < capn and b["cash"] >= ty["price"], 13), {"type": "hub_truck", "vehicle": k}), "Buy"))
	# dispatch desk: send a load from the depot now
	var d := _row(c, 10)
	d.add_child(UITheme.sym("crate", 26))
	d.add_child(UITheme.label(">", 18, UITheme.MUTED))
	var dests := ["store"]
	for id in state.get("biz", {}):
		if state["biz"][id]["type"] == "bakery":
			dests.append(id)
	for id in dests:
		var icon: String = "cart" if id == "store" else "bread"
		for k in (["box", "curtain", "van"] if id == "store" else ["van"]):
			if int(b["fleet"].get(k, 0)) > 0:
				d.add_child(Tip.on(_act(UITheme.ibtn(icon, "", true, not npc, 15), {"type": "hub_dispatch", "to": id, "vehicle": k}), state["biz"][id]["name"] + "  (" + k + ")"))
				d.add_child(UITheme.sym("v_" + k, 30))
				_gap(d, 8)
				break
	r = _row(c, 16)
	r.add_child(Tip.on(UITheme.chip("truck", "%d" % b.get("trips_today", 0), 16), "Trips today"))


## The construction company: equipment tier, specialist teams, queue order and the projects.
func _builder_controls(c: VBoxContainer, b: Dictionary) -> void:
	var bd: Dictionary = state.get("builder", {})
	var npc: bool = b["mode"] == "npc"
	var tier: int = bd.get("tier", 0)
	var r := _row(c, 8)
	for i in Builder.TIERS.size():
		var t: Dictionary = Builder.TIERS[i]
		var iv := UITheme.sym(t["icon"], 30, UITheme.ACCENT if i <= tier else Color(0.78, 0.8, 0.85))
		Tip.on(iv, "%s: speed x%.1f, %d at once" % [t["name"], t["speed"], int(t["slots"])] + ("" if i <= tier else " (%s)" % UITheme.money(t["cost"])))
		r.add_child(iv)
	if tier < Builder.TIERS.size() - 1:
		var nt: Dictionary = Builder.TIERS[tier + 1]
		var cost: float = nt["cost"]
		var form := {"icon": nt["icon"], "title": nt["name"], "lines": [["crane", "x%d" % int(nt["slots"])], ["coin", UITheme.money(cost)]], "cost": cost}
		r.add_child(Tip.on(_act(UITheme.ibtn("up", UITheme.money(cost), false, not npc and b["cash"] + state["treasury"] >= cost, 15), {"type": "builder_tier"}, form), "Upgrade to " + nt["name"]))
	_gap(r, 18)
	for tm in Builder.TEAMS:
		var have: bool = tm in bd.get("teams", [])
		var tc: float = Builder.TEAMS[tm]["cost"]
		if have:
			r.add_child(Tip.on(UITheme.chip(Builder.TEAMS[tm]["icon"], "", 22, UITheme.GOOD, 30), "%s team: x%.1f faster" % [tm.capitalize(), Builder.TEAMS[tm]["mult"]]))
		else:
			r.add_child(Tip.on(_act(UITheme.ibtn(Builder.TEAMS[tm]["icon"], "+" + UITheme.money(tc), true, not npc and b["cash"] + state["treasury"] >= tc, 14), {"type": "builder_team", "team": tm}), "Hire %s team: x%.1f faster" % [tm, Builder.TEAMS[tm]["mult"]]))
	_spacer(r)
	for pr in Builder.PRIO:
		r.add_child(Tip.on(_act(UITheme.ibtn(Builder.PRIO_ICON[pr], "", true, not npc and bd.get("prio", "fifo") != pr, 14), {"type": "builder_prio", "prio": pr}),
			{"fifo": "Order: first come, first built", "town": "Order: town projects first", "dev": "Order: private builds first"}[pr]))
	r.add_child(Tip.on(UITheme.chip("materials", "%d" % int(b["stock"].get("materials", 0.0)), 17, UITheme.MUTED), "Pallets of materials in the yard"))
	for p in bd.get("projects", []):
		var pr2 := _row(c, 10)
		pr2.add_child(UITheme.sym(p["icon"], 24))
		pr2.add_child(Tip.on(UITheme.sym("house" if p["client"] == "town" else "person", 18, UITheme.MUTED), "For the town" if p["client"] == "town" else "For a private client"))
		pr2.add_child(UITheme.label(p["label"], 15))
		_spacer(pr2)
		var st := Builder.stage_of(p["progress"])
		for i in Builder.STAGES.size():
			pr2.add_child(Tip.on(UITheme.dot(UITheme.GOOD if float(i + 1) / Builder.STAGES.size() <= p["progress"] + 0.0001 else (UITheme.ACCENT if i == st and p["state"] == "active" else Color(0.82, 0.84, 0.88)), 14), "Stage: " + Builder.STAGES[i]))
		pr2.add_child(Tip.on(UITheme.bar(p["progress"], UITheme.ACCENT, 120, 10), "Progress %s" % _pct(p["progress"])))
		if p["waiting"]:
			pr2.add_child(Tip.on(UITheme.sym("materials", 20), "Waiting for materials"))
			pr2.add_child(Tip.on(UITheme.sym("warn", 18), "Waiting for materials"))
		elif p["state"] == "queued":
			pr2.add_child(Tip.on(UITheme.sym("clock", 20, UITheme.MUTED), "In the queue"))
		elif p["state"] == "travel":
			pr2.add_child(Tip.on(UITheme.sym("truck", 20), "Crew on the way"))


## Cheapest delivered price for a plant's fuel or chemicals, from the regional markets.
func _feed_estimate(feed: String) -> float:
	var g: String = Region.FEED_GOOD.get(feed, "")
	var best := 1e9
	for n in state.get("region", {}).get("nodes", {}).values():
		if n["sells"].has(g):
			best = minf(best, n["sells"][g]["landed"])
	return (best if best < 1e8 else 1.0) * Infra.FEED_ORDER


func _plant_controls(c: VBoxContainer, b: Dictionary) -> void:
	var id: String = b["id"]
	var pl: Dictionary = b["plant"]
	var info: Dictionary = Infra.PLANTS[b["type"]]
	var u: String = pl["util"]
	var npc: bool = b["mode"] == "npc"
	var maxo: float = info["capacity"] * (1.0 + 0.25 * pl["upgrades"])
	var r := _row(c, 16)
	r.add_child(Tip.on(UITheme.chip("warn" if pl["broken"] else "check", "", 22, UITheme.INK, 30), "Broken: needs repair" if pl["broken"] else "Running"))
	r.add_child(UITheme.sym("util:" + u, 26))
	r.add_child(Tip.on(UITheme.bar(pl["given"] / maxf(1.0, maxo), Infra.UTIL_COLOR[u], 200, 14), "Output vs capacity"))
	r.add_child(Tip.on(UITheme.label("%.1f / %.0f" % [pl["given"], maxo], 17), "Output per hour / capacity"))
	if pl["exported"] > 0.0:
		r.add_child(Tip.on(UITheme.chip("truck", "%.1f" % pl["exported"], 17), "Exported per hour"))
	r.add_child(Tip.on(UITheme.chip("gear", _pct(pl["throttle"]), 17), "Throttle"))
	var pr := _row(c, 16)
	for p in pl["parts"]:
		var ph := HBoxContainer.new()
		ph.add_theme_constant_override("separation", 4)
		ph.add_child(UITheme.sym("wrench", 18))
		ph.add_child(UITheme.bar(p["cond"], UITheme.light(p["cond"] * 1.4), 70, 10))
		Tip.on(ph, "%s: condition %s" % [p["name"], _pct(p["cond"])])
		pr.add_child(ph)
	pr.add_child(Tip.on(UITheme.chip("crate", "%d" % pl["spares"], 17), "Spare parts"))
	var worst := 1.0
	for p in pl["parts"]:
		worst = minf(worst, p["cond"])
	if pl["broken"] or worst < 0.35:
		var rq: float = state.get("builder", {}).get("quotes", {}).get("repair", Builder.REPAIR_PRICE)
		pr.add_child(Tip.on(_act(UITheme.ibtn("crane", UITheme.money(rq), false, true, 15), {"type": "repair", "lot": id}), "Send the builders to repair"))
	pr.add_child(Tip.on(_act(UITheme.ibtn("plus", UITheme.money(Infra.SPARE_PRICE), true, b["cash"] >= Infra.SPARE_PRICE, 14), {"type": "plant_buy_spare", "lot": id}), "Buy a spare part"))
	if info["feed_rate"] > 0.0:
		var fr := _row(c, 12)
		fr.add_child(Tip.on(UITheme.sym("crate", 22), "Fuel"))
		fr.add_child(Tip.on(UITheme.bar(pl["hopper"] / Infra.HOPPER_SIZE, UITheme.light(pl["hopper"] / Infra.HOPPER_SIZE * 1.5), 140, 12), "Fuel in the hopper"))
		fr.add_child(Tip.on(UITheme.label("%d + %d" % [int(pl["hopper"]), int(pl["pile"])], 16), "In hopper + on the pile"))
		var est := _feed_estimate(info["feed"])
		fr.add_child(Tip.on(_act(UITheme.ibtn("truck", "+%d  ~%s" % [int(Infra.FEED_ORDER), UITheme.money(est)], true, b["cash"] >= est, 14), {"type": "plant_order_feed", "lot": id}), "Order fuel"))
	var m := _row(c, 8)
	m.add_child(Tip.on(UITheme.sym("gear", 22), "Maintenance: more keeps parts healthy, costs more"))
	for i in 3:
		m.add_child(_act(UITheme.ibtn("", Infra.MAINT_NAME[i], true, not npc and pl["maint"] != i, 14), {"type": "plant_maint", "lot": id, "level": i}))
	_gap(m, 16)
	m.add_child(Tip.on(_act(UITheme.ibtn("up", "%s  %d/3" % [UITheme.money(Infra.UPGRADE_PRICE), pl["upgrades"]], true, not npc and pl["upgrades"] < 3 and b["cash"] >= Infra.UPGRADE_PRICE, 14), {"type": "plant_upgrade", "lot": id}), "Upgrade: +25% capacity"))
	m.add_child(Tip.on(_act(UITheme.ibtn("truck", "Export" if pl["export"] else "No export", true, not npc, 14), {"type": "plant_export", "lot": id, "on": not pl["export"]}), "Sell spare output to other towns"))
	var dr := _row(c, 10)
	for pid in pl["districts"]:
		var on: bool = pl["districts"][pid]
		var hooked: bool = state["parcels"][pid]["hook"][u]
		dr.add_child(Tip.on(UITheme.chip("check" if on and hooked else ("warn" if on else "cross"), state["parcels"][pid]["name"], 14, UITheme.INK if on else UITheme.MUTED), "Supplied" if on and hooked else ("Supplied, but no hookup yet" if on else "Not supplied")))
	var ut: Dictionary = state["utils"][u]
	var prr := _row(c, 8)
	prr.add_child(Tip.on(UITheme.chip("tag", "$%.3f" % ut["price"], 17), "Price per unit", [["tag", "Fair", "$%.3f" % Infra.FAIR_PRICE[u]]]))
	prr.add_child(Tip.on(_act(UITheme.ibtn("minus", "", true, true, 13), {"type": "util_price", "util": u, "delta": -0.005}), "Lower price"))
	prr.add_child(Tip.on(_act(UITheme.ibtn("plus", "", true, true, 13), {"type": "util_price", "util": u, "delta": 0.005}), "Raise price"))
	if ut["mayor_price"]:
		prr.add_child(Tip.on(_act(UITheme.ibtn("gear", "Auto", true, true, 13), {"type": "util_price_auto", "util": u}), "Let the price set itself"))


# ---------------------------------------------------------------- utilities

func _build_utilities(box: VBoxContainer) -> void:
	var utils: Dictionary = state["utils"]
	var c := _card(box)
	var g := GridContainer.new()
	g.columns = 9
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 8)
	c.add_child(g)
	for u in Infra.UTILS:
		var ut: Dictionary = utils[u]
		var fair: float = Infra.FAIR_PRICE[u]
		g.add_child(UITheme.chip("util:" + u, Infra.UTIL_NAME[u], 17))
		var dem: float = maxf(0.01, ut["demand"])
		var bars := Control.new()
		bars.custom_minimum_size = Vector2(200, 16)
		bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var loc: float = ut["local"] / dem
		var imp: float = ut["imported"] / dem
		Tip.on(bars, "Supply vs demand", [["check", "Local", _pct(loc)], ["truck", "Imported", _pct(imp)], ["warn", "Missing", _pct(ut["unserved"] / dem)]])
		bars.draw.connect(func():
			bars.draw_rect(Rect2(Vector2.ZERO, bars.size), Color("f3c6c4") if ut["unserved"] > 0.05 else Color("e3ebf8"))
			bars.draw_rect(Rect2(Vector2.ZERO, Vector2(bars.size.x * clampf(loc, 0, 1), bars.size.y)), UITheme.GOOD)
			bars.draw_rect(Rect2(Vector2(bars.size.x * clampf(loc, 0, 1), 0), Vector2(bars.size.x * clampf(imp, 0, 1 - loc), bars.size.y)), UITheme.ACCENT))
		g.add_child(bars)
		g.add_child(Tip.on(UITheme.label("%.1f/h" % ut["demand"], 15, UITheme.MUTED), "Demand per hour"))
		g.add_child(Tip.on(UITheme.label("$%.3f" % ut["price"], 17, UITheme.BAD if ut["price"] > fair * 1.25 else (UITheme.GOOD if ut["price"] < fair else UITheme.INK)), "Price per unit", [["tag", "Fair", "$%.3f" % fair]]))
		var pb := HBoxContainer.new()
		pb.add_child(Tip.on(_act(UITheme.ibtn("minus", "", true, true, 13), {"type": "util_price", "util": u, "delta": -0.005}), "Lower price"))
		pb.add_child(Tip.on(_act(UITheme.ibtn("plus", "", true, true, 13), {"type": "util_price", "util": u, "delta": 0.005}), "Raise price"))
		g.add_child(pb)
		g.add_child(Tip.on(_act(UITheme.ibtn("gear", "Auto", true, ut["mayor_price"], 13), {"type": "util_price_auto", "util": u}), "Automatic price" if not ut["mayor_price"] else "Let the price set itself"))
		var out: int = ut["import_out"]
		g.add_child(Tip.on(_act(UITheme.ibtn("truck", ("On" if ut["import_on"] else "Off") + (" %dh" % out if out > 0 and ut["import_on"] else ""), not ut["import_on"], true, 14), {"type": "util_import", "util": u, "on": not ut["import_on"]}), "Imports from outside: " + ("on" if ut["import_on"] else "off")))
		g.add_child(Tip.on(UITheme.label("+" + UITheme.money(ut["bills_today"]), 16, UITheme.GOOD), "Bills paid by villagers today"))
		g.add_child(Tip.on(UITheme.label("-" + UITheme.money(ut["import_cost_today"]), 16, UITheme.BAD), "Import cost today"))
	var ac := _card(box)
	var ag := GridContainer.new()
	ag.columns = 6
	ag.add_theme_constant_override("h_separation", 26)
	ag.add_theme_constant_override("v_separation", 6)
	ac.add_child(ag)
	ag.add_child(Control.new())
	for u in Infra.UTILS:
		ag.add_child(UITheme.sym("util:" + u, 24))
	for p in Layout.PARCELS:
		if p["id"] == "works":
			continue
		var pc: Dictionary = state["parcels"][p["id"]]
		ag.add_child(UITheme.chip("", pc["name"], 15))
		for u in Infra.UTILS:
			if not pc["hook"][u]:
				ag.add_child(Tip.on(UITheme.dot(Color("d6dbe6"), 18), "%s: no hookup" % Infra.UTIL_NAME[u]))
			else:
				var sv: float = pc["served"][u]
				ag.add_child(Tip.on(UITheme.dot(UITheme.GOOD if sv > 0.95 else UITheme.BAD, 18), "%s: %s supplied" % [Infra.UTIL_NAME[u], _pct(sv)]))


# ---------------------------------------------------------------- build

func _build_problem(l: Dictionary, kind: String) -> String:
	var def := Layout.lot_by_id(l["id"])
	if kind == "transport_hub" and state.get("council", {}).get("stage", 0) < 1:
		return Council.stage_name(1)
	if def["road"] != "" and not state["roads"][def["road"]]["built"]:
		return Layout.PLANNED_ROADS[def["road"]]["name"]
	var pc: Dictionary = state["parcels"].get(Layout.parcel_at(def["pos"]), {})
	if pc.is_empty() or pc["zone"] == "":
		return "Zone"
	if not kind in Infra.allowed_kinds(pc["zone"], pc["mixed"]):
		return "Zone"
	if Infra.is_plant(kind) and def["size"] != "large":
		return "Large lot"
	return ""


func _build_lots(box: VBoxContainer) -> void:
	var costs: Dictionary = state["build_costs"]
	var treasury: float = state["treasury"]
	var f := _flow(box, 12)
	for l in state["lots"]:
		if focus_lot != "" and not full_access and l["id"] != focus_lot:
			continue
		var def := Layout.lot_by_id(l["id"])
		var pc: Dictionary = state["parcels"].get(Layout.parcel_at(def["pos"]), {})
		var c := _card(f, 470 if focus_lot == "" else 900)
		var kind: String = l["kind"]
		var h := _row(c, 8)
		h.add_child(UITheme.label(l["id"], 20))
		h.add_child(Tip.on(UITheme.dot(Infra.ZONE_COLOR.get(pc.get("zone", ""), Color("b8bcc8")), 16), "Zone: " + (pc.get("zone", "").capitalize() if pc.get("zone", "") != "" else "none")))
		h.add_child(UITheme.label(pc.get("name", ""), 15, UITheme.MUTED))
		_spacer(h)
		if kind == "construction":
			h.add_child(Tip.on(UITheme.sym(KIND_ICON.get(l["build_kind"], "hammer"), 22), "Building: " + Infra.kind_name(l["build_kind"])))
			h.add_child(Tip.on(UITheme.bar(l["progress"], UITheme.ACCENT, 120, 12), "Progress %s" % _pct(l["progress"])))
		elif kind != "":
			h.add_child(Tip.on(UITheme.sym(KIND_ICON.get(kind, "house"), 24), Infra.kind_name(kind)))
			if l.get("ribbon", false):
				h.add_child(Tip.on(UITheme.sym("scissors", 22), "Ready: cut the ribbon to open"))
			else:
				h.add_child(Tip.on(UITheme.sym("check", 20, UITheme.GOOD), "Open"))
		if kind != "":
			continue
		var kinds := ["house", "apartments", "school", "bakery", "greenhouse", "transport_hub"]
		if def["size"] == "large":
			kinds += Infra.PLANTS.keys()
		var bf := _flow(c, 6)
		for k in kinds:
			var why := _build_problem(l, k)
			var cost: float = state.get("builder", {}).get("quotes", {}).get(k, costs[k])
			var eta: int = state.get("builder", {}).get("etas", {}).get(k if not Infra.is_plant(k) else "power_plant", 0)
			var form := {"icon": KIND_ICON.get(k, "hammer"), "title": Infra.kind_name(k), "lines": [["hammer", l["id"]], ["coin", UITheme.money(cost)], ["clock", "~%dh" % eta]], "cost": cost}
			var b := _act(UITheme.ibtn(KIND_ICON.get(k, "hammer"), UITheme.money(cost), true, treasury >= cost and why == "", 14), {"type": "build", "lot": l["id"], "kind": k}, form)
			Tip.on(b, "Build " + Infra.kind_name(k) + ("" if why == "" else ": needs " + why), [["clock", "Takes", "~%dh" % eta]])
			bf.add_child(b)
