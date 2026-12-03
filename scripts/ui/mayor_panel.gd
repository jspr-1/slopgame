class_name MayorPanel
extends Control
## The mayor's dashboard (2D). Opened at the Town Hall desk for everything, or at a
## business / building lot for just that place. Buttons send actions to the host.

signal action(a: Dictionary)
signal closed

const TABS := ["Overview", "Market", "Businesses", "Build", "Town"]
const GOOD_COLORS := {"vegetables": Color("4fae45"), "milk": Color("6a8fd8"), "bread": Color("d9953f"), "household": Color("9a7fe0")}
const MODE_NAMES := {"mayor": "Town-run (you are CEO)", "coop": "Co-op with NPCs", "npc": "Private NPC owner", "town": "Town service"}
const MODE_HELP := {
	"mayor": "You run it: set prices, stock targets, staff and wages. All daily profit goes to the treasury, and losses are yours to cover.",
	"coop": "NPC managers run daily pricing; you set stock targets, staff and wages. Profit is split 50/50 with the town.",
	"npc": "A private owner decides everything and pays business tax on profit. Take it over or make it a co-op to steer it.",
}

var state := {}
var full_access := true
var focus_biz := ""
var focus_lot := ""
var _tabs: TabContainer
var _boxes := {}
var _clock: Label
var _title: Label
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
		margin.add_theme_constant_override("margin_" + side, 36)
	add_child(margin)
	var panel := PanelContainer.new()
	margin.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var header := HBoxContainer.new()
	v.add_child(header)
	_title = UITheme.label("Mayor's Dashboard", 28)
	header.add_child(_title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	_clock = UITheme.label("", 18, UITheme.MUTED)
	header.add_child(_clock)
	var close := Button.new()
	close.text = "  Close (Esc)  "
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
	full_access = tab == "Overview"
	focus_biz = biz
	focus_lot = lot
	for i in TABS.size():
		_tabs.set_tab_hidden(i, not full_access and TABS[i] != tab)
	_tabs.current_tab = TABS.find(tab)
	_title.text = "Mayor's Dashboard" if full_access else ("Business Terminal" if tab == "Businesses" else "Building Lot " + lot)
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
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_pending = true
		return
	_rebuild()


func _process(_d: float) -> void:
	if _pending and visible and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_pending = false
		_rebuild()


func _rebuild() -> void:
	if state.is_empty():
		return
	_clock.text = "%s     Treasury %s" % [state["clock"], UITheme.money(state["treasury"])]
	var tab: String = TABS[_tabs.current_tab]
	var box: VBoxContainer = _boxes[tab]
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	match tab:
		"Overview":
			_build_overview(box)
		"Market":
			_build_market(box)
		"Businesses":
			_build_businesses(box)
		"Build":
			_build_lots(box)
		"Town":
			_build_town(box)


# ---------------------------------------------------------------- small widget helpers

func _send(a: Dictionary) -> void:
	action.emit(a)


func _btn(text: String, a, enabled := true, soft := false) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	if soft:
		b.theme_type_variation = "SoftButton"
	if a is Dictionary:
		b.pressed.connect(func(): _send(a))
	elif a is Callable:
		b.pressed.connect(a)
	return b


func _card(parent: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Card"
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


func _tile(parent: Control, title: String, value: String, color := UITheme.INK) -> void:
	var p := PanelContainer.new()
	p.theme_type_variation = "Tile"
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(UITheme.label(title, 14, UITheme.MUTED))
	v.add_child(UITheme.label(value, 26, color))


func _grid(parent: Control, cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 6)
	parent.add_child(g)
	return g


func _cell(g: Control, text: String, size := 16, color := UITheme.INK) -> Label:
	var l := UITheme.label(text, size, color)
	g.add_child(l)
	return l


func _hist(key: String) -> Array:
	return state["hist"].get(key, [])


func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


# ---------------------------------------------------------------- tabs

func _build_overview(box: VBoxContainer) -> void:
	var s := state
	var g := _grid(box, 4)
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	var happy: float = s["happiness"]
	_tile(g, "Population", "%d / %d homes" % [s["pop"], s["cap"]])
	_tile(g, "Treasury", UITheme.money(s["treasury"]), UITheme.GOOD if s["treasury"] >= 0 else UITheme.BAD)
	_tile(g, "Happiness", _pct(happy), UITheme.GOOD if happy > 0.55 else (UITheme.WARN if happy > 0.35 else UITheme.BAD))
	_tile(g, "Employment", "%d / %d jobs filled" % [s["employed"], s["jobs_total"]])
	_tile(g, "Unemployed", str(s["pop"] - s["employed"]))
	_tile(g, "Average savings", UITheme.money(s["avg_money"]))
	_tile(g, "Well fed", _pct(s["fed"]))
	_tile(g, "Trucks on the road", str(s["trucks"]))
	for c in g.get_children():
		(c as Control).custom_minimum_size.x = 220

	var charts := _row(box, 12)
	charts.add_child(LineChart.new().setup("Treasury", [{"values": _hist("treasury"), "color": UITheme.ACCENT, "label": "treasury"}], "$"))
	charts.add_child(LineChart.new().setup("People", [
		{"values": _hist("pop"), "color": Color("e2645a"), "label": "population"},
		{"values": _hist("happiness"), "color": UITheme.GOOD, "label": "happiness %"}]))

	var budget := _card(box)
	budget.add_child(UITheme.label("Town budget", 20))
	var bg := _grid(budget, 5)
	for h in ["", "Today", "Yesterday", "", ""]:
		_cell(bg, h, 14, UITheme.MUTED)
	var t: Dictionary = s["budget_today"]
	var y: Dictionary = s["budget_yday"]
	var rows := [["Income tax", "income_tax", 1], ["Sales tax", "sales_tax", 1], ["Business tax", "business_tax", 1], ["Profit from town-run / co-op businesses", "dividends", 1], ["Town Hall wages", "wages", -1], ["Upkeep (roads, lamps, parks)", "upkeep", -1], ["Construction", "building", -1], ["Investments in businesses", "funding", -1]]
	for r in rows:
		var sgn: int = r[2]
		_cell(bg, r[0])
		_cell(bg, ("+" if sgn > 0 else "-") + UITheme.money(t.get(r[1], 0.0)), 16, UITheme.GOOD if sgn > 0 else UITheme.BAD)
		_cell(bg, ("+" if sgn > 0 else "-") + UITheme.money(y.get(r[1], 0.0)) if not y.is_empty() else "-", 16, UITheme.MUTED)
		_cell(bg, "")
		_cell(bg, "")

	var news := _card(box)
	news.add_child(UITheme.label("Village news", 20))
	var ev: Array = s["events"]
	for i in range(ev.size() - 1, maxi(-1, ev.size() - 16), -1):
		var l := UITheme.label("%s   %s" % [ev[i]["t"], ev[i]["text"]], 15)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		news.add_child(l)


func _build_market(box: VBoxContainer) -> void:
	var s := state
	var st: Dictionary = s["biz"]["store"]
	var wh: Dictionary = s["biz"]["warehouse"]
	var c := _card(box)
	c.add_child(UITheme.label("Food market", 20))
	var info := UITheme.label("The grocery store buys from the village depot when it has stock (cheaper, local), otherwise from outside traders (imports). Shop prices rise when shelves run low or customers find empty shelves, and fall when stock piles up. The depot pays farms more when it is short and less when it is full; surplus is exported cheaply.", 15, UITheme.MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(info)
	var g := _grid(c, 10)
	for h in ["Good", "Shop price", "Fair price", "Shop stock", "Sold today", "Wanted today", "Sold out", "Depot stock", "Depot buys / sells", "Import / export"]:
		_cell(g, h, 14, UITheme.MUTED)
	for good in ["vegetables", "milk", "bread", "household"]:
		var price: float = st["prices"][good]
		var fair: float = s["base"][good]
		_cell(g, good.capitalize(), 16, GOOD_COLORS[good])
		_cell(g, "$%.2f" % price, 16, UITheme.BAD if price > fair * 1.15 else (UITheme.GOOD if price < fair * 0.95 else UITheme.INK))
		_cell(g, "$%.2f" % fair, 16, UITheme.MUTED)
		_cell(g, "%d / %d" % [int(st["stock"][good]), int(st["targets"][good])])
		_cell(g, str(int(st["sold_today"].get(good, 0.0))))
		_cell(g, str(int(st["demand_today"].get(good, 0.0))))
		var so := int(st["stockouts_today"].get(good, 0.0))
		_cell(g, str(so), 16, UITheme.BAD if so > 0 else UITheme.INK)
		if wh["stock"].has(good):
			var dp: Array = s["depot_prices"][good]
			_cell(g, str(int(wh["stock"][good])))
			_cell(g, "$%.2f / $%.2f" % [dp[0], dp[1]])
		else:
			_cell(g, "import only", 16, UITheme.MUTED)
			_cell(g, "-", 16, UITheme.MUTED)
		_cell(g, "$%.2f / $%.2f" % [s["import"][good], s["export"][good]], 16, UITheme.MUTED)
	var charts := _row(box, 12)
	var ps := []
	var ss := []
	for good in ["vegetables", "milk", "bread", "household"]:
		ps.append({"values": _hist("price_" + good), "color": GOOD_COLORS[good], "label": good})
		ss.append({"values": _hist("stock_" + good), "color": GOOD_COLORS[good], "label": good})
	charts.add_child(LineChart.new().setup("Shop prices", ps, "$"))
	charts.add_child(LineChart.new().setup("Shop stock", ss))
	var wc := _card(box)
	wc.add_child(UITheme.label("Depot (wholesale) stock: " + ", ".join(wh["stock"].keys().map(func(k): return "%s %d" % [k, int(wh["stock"][k])])), 16))


func _build_businesses(box: VBoxContainer) -> void:
	var bz: Dictionary = state["biz"]
	if focus_biz != "" and not full_access:
		if bz.has(focus_biz):
			_biz_card(box, bz[focus_biz])
		return
	var intro := UITheme.label("Switch any business between running it yourself, a co-op, or a private NPC owner at any time.", 15, UITheme.MUTED)
	box.add_child(intro)
	for id in bz:
		if bz[id]["type"] != "office":
			_biz_card(box, bz[id])


func _biz_card(box: VBoxContainer, b: Dictionary) -> void:
	var id: String = b["id"]
	var mode: String = b["mode"]
	var npc := mode == "npc"
	var c := _card(box)
	var head := _row(c)
	head.add_child(UITheme.label(b["name"], 24))
	head.add_child(UITheme.label("  " + String(b["type"]).capitalize() + "  ·  " + MODE_NAMES.get(mode, mode), 16, UITheme.MUTED))
	var modes := _row(c, 8)
	modes.add_child(UITheme.label("Who runs it:", 16))
	modes.add_child(_btn("Run it yourself", {"type": "mode", "biz": id, "mode": "mayor"}, mode != "mayor", true))
	modes.add_child(_btn("Co-op with NPCs", {"type": "mode", "biz": id, "mode": "coop"}, mode != "coop", true))
	modes.add_child(_btn("Hand to NPC owner", {"type": "mode", "biz": id, "mode": "npc"}, mode != "npc", true))
	var help := UITheme.label(MODE_HELP.get(mode, ""), 14, UITheme.MUTED)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(help)

	var g := _grid(c, 5)
	for h in ["Cash", "Revenue today", "Costs today", "Profit yesterday", "To town yesterday"]:
		_cell(g, h, 14, UITheme.MUTED)
	_cell(g, UITheme.money(b["cash"]), 18, UITheme.GOOD if b["cash"] > 100 else UITheme.BAD)
	_cell(g, UITheme.money(b["revenue_today"]), 18)
	_cell(g, UITheme.money(b["costs_today"]), 18)
	_cell(g, UITheme.money(b["profit_yday"]), 18, UITheme.GOOD if b["profit_yday"] >= 0 else UITheme.BAD)
	_cell(g, UITheme.money(b["to_town_yday"]), 18)

	var staff := _row(c, 8)
	staff.add_child(UITheme.label("Staff: %d at work, %d employed, %d jobs" % [b["present"], b["workers"], b["jobs"]], 16))
	staff.add_child(_btn(" - job ", {"type": "jobs", "biz": id, "delta": -1}, not npc, true))
	staff.add_child(_btn(" + job ", {"type": "jobs", "biz": id, "delta": 1}, not npc, true))
	staff.add_child(UITheme.label("    Wage %s/day" % UITheme.money(b["wage"]), 16))
	staff.add_child(_btn(" -5 ", {"type": "wage", "biz": id, "delta": -5}, not npc, true))
	staff.add_child(_btn(" +5 ", {"type": "wage", "biz": id, "delta": 5}, not npc, true))

	var money := _row(c, 8)
	money.add_child(_btn("Invest $500 from treasury", {"type": "fund", "biz": id, "amount": 500}, state["treasury"] >= 1.0))
	money.add_child(_btn("Move $500 to treasury", {"type": "withdraw", "biz": id, "amount": 500}, mode != "npc" and b["cash"] >= 1.0))

	match b["type"]:
		"store":
			_store_controls(c, b)
		"warehouse":
			_depot_controls(c, b)
		_:
			var prod: Dictionary = b["produced_today"]
			var parts := []
			for k in prod:
				parts.append("%s %d" % [k, int(prod[k])])
			c.add_child(UITheme.label("Produced today: " + (", ".join(parts) if not parts.is_empty() else "nothing yet"), 16))
			var waiting := []
			for k in b["stock"]:
				waiting.append("%s %d" % [k, int(b["stock"][k])])
			c.add_child(UITheme.label("In stock: " + ", ".join(waiting), 16, UITheme.MUTED))
			if b["type"] == "bakery":
				c.add_child(UITheme.label("Buys wheat from the depot (or imports it) and bakes 3 bread from 2 wheat.", 14, UITheme.MUTED))
			else:
				c.add_child(UITheme.label("Ships produce to the village depot by truck; the depot pays more when it is short.", 14, UITheme.MUTED))


func _store_controls(c: VBoxContainer, b: Dictionary) -> void:
	var id: String = b["id"]
	var mayor: bool = b["mode"] == "mayor"
	var auto: bool = b["auto_price"] or not mayor
	var r := _row(c, 8)
	r.add_child(UITheme.label("Pricing: " + ("automatic (supply and demand)" if auto else "set by you"), 16))
	if mayor:
		r.add_child(_btn("Automatic" if not auto else "Set prices myself", {"type": "auto_price", "biz": id, "on": not auto}, true, true))
	var g := _grid(c, 9)
	for h in ["Good", "Price", "", "", "Avg cost", "Stock / target", "", "", "Sold today"]:
		_cell(g, h, 14, UITheme.MUTED)
	for good in ["vegetables", "milk", "bread", "household"]:
		_cell(g, good.capitalize(), 16, GOOD_COLORS[good])
		_cell(g, "$%.2f" % b["prices"][good], 17)
		g.add_child(_btn(" - ", {"type": "price", "biz": id, "good": good, "delta": -0.1}, mayor, true))
		g.add_child(_btn(" + ", {"type": "price", "biz": id, "good": good, "delta": 0.1}, mayor, true))
		_cell(g, "$%.2f" % b["avg_cost"].get(good, 0.0), 16, UITheme.MUTED)
		_cell(g, "%d / %d (+%d coming)" % [int(b["stock"][good]), int(b["targets"][good]), int(b["pending"].get(good, 0.0))])
		g.add_child(_btn(" -10 ", {"type": "target", "biz": id, "good": good, "delta": -10}, b["mode"] != "npc", true))
		g.add_child(_btn(" +10 ", {"type": "target", "biz": id, "good": good, "delta": 10}, b["mode"] != "npc", true))
		_cell(g, str(int(b["sold_today"].get(good, 0.0))))
	c.add_child(UITheme.label("The store reorders when stock drops below 60% of the target: from the depot first, outside traders second.", 14, UITheme.MUTED))


func _depot_controls(c: VBoxContainer, b: Dictionary) -> void:
	var id: String = b["id"]
	var r := _row(c, 8)
	r.add_child(UITheme.label("Wholesale markup: %d%%" % roundi(b["markup"] * 100), 16))
	r.add_child(_btn(" -5% ", {"type": "markup", "biz": id, "delta": -0.05}, b["mode"] == "mayor", true))
	r.add_child(_btn(" +5% ", {"type": "markup", "biz": id, "delta": 0.05}, b["mode"] == "mayor", true))
	var g := _grid(c, 6)
	for h in ["Good", "Stock / target", "", "", "Buys at / sells at", "Sold today"]:
		_cell(g, h, 14, UITheme.MUTED)
	for good in b["stock"]:
		var dp: Array = state["depot_prices"].get(good, [0.0, 0.0])
		_cell(g, String(good).capitalize(), 16)
		_cell(g, "%d / %d" % [int(b["stock"][good]), int(b["targets"].get(good, 0.0))])
		g.add_child(_btn(" -10 ", {"type": "target", "biz": id, "good": good, "delta": -10}, b["mode"] != "npc", true))
		g.add_child(_btn(" +10 ", {"type": "target", "biz": id, "good": good, "delta": 10}, b["mode"] != "npc", true))
		_cell(g, "$%.2f / $%.2f" % [dp[0], dp[1]])
		_cell(g, str(int(b["sold_today"].get(good, 0.0))))
	c.add_child(UITheme.label("Stock far above target is exported every afternoon at 15:00.", 14, UITheme.MUTED))


func _build_lots(box: VBoxContainer) -> void:
	var costs: Dictionary = state["build_costs"]
	var treasury: float = state["treasury"]
	var info := {
		"house": "House: room for 4 more villagers (people only move in if they are happy)",
		"bakery": "Bakery: 3 jobs, turns local wheat into bread, so less bread is imported",
		"greenhouse": "Greenhouse: 2 jobs, grows vegetables all day",
	}
	for l in state["lots"]:
		if focus_lot != "" and not full_access and l["id"] != focus_lot:
			continue
		var c := _card(box)
		var kind: String = l["kind"]
		var status := "Empty, ready to build"
		if kind == "construction":
			status = "Building a %s: %d%%" % [l["build_kind"], int(l["progress"] * 100)]
		elif kind != "":
			status = "Built: " + kind
		c.add_child(UITheme.label("Lot %s   ·   %s" % [l["id"], status], 20))
		if kind == "":
			for k in ["house", "bakery", "greenhouse"]:
				var r := _row(c, 10)
				var cost: float = costs[k]
				var b := _btn("Build %s  (%s)" % [k, UITheme.money(cost)], {"type": "build", "lot": l["id"], "kind": k}, treasury >= cost)
				b.custom_minimum_size.x = 280
				r.add_child(b)
				r.add_child(UITheme.label(info[k], 15, UITheme.MUTED))


func _build_town(box: VBoxContainer) -> void:
	var taxes: Dictionary = state["taxes"]
	var c := _card(box)
	c.add_child(UITheme.label("Taxes", 20))
	var help := {
		"income": "taken from every wage. Higher means less spending money and lower happiness.",
		"sales": "added on top of shop prices. Makes food feel pricier.",
		"business": "share of daily profit that private NPC businesses pay.",
	}
	for k in ["income", "sales", "business"]:
		var r := _row(c, 8)
		var l := UITheme.label("%s tax  %d%%" % [k.capitalize(), roundi(taxes[k] * 100)], 18)
		l.custom_minimum_size.x = 210
		r.add_child(l)
		r.add_child(_btn(" -1% ", {"type": "tax", "key": k, "delta": -0.01}, true, true))
		r.add_child(_btn(" +1% ", {"type": "tax", "key": k, "delta": 0.01}, true, true))
		r.add_child(UITheme.label("  " + help[k], 15, UITheme.MUTED))
	var office: Dictionary = state["biz"]["office"]
	var oc := _card(box)
	oc.add_child(UITheme.label("Town Hall staff", 20))
	var r2 := _row(oc, 8)
	r2.add_child(UITheme.label("%d clerks (paid %s/day each from the treasury)" % [office["jobs"], UITheme.money(office["wage"])], 16))
	r2.add_child(_btn(" - ", {"type": "jobs", "biz": "office", "delta": -1}, true, true))
	r2.add_child(_btn(" + ", {"type": "jobs", "biz": "office", "delta": 1}, true, true))
	r2.add_child(UITheme.label("  Public jobs help when unemployment is high.", 15, UITheme.MUTED))
	var sc := _card(box)
	sc.add_child(UITheme.label("Game speed (for testing; a day is 20 minutes at 1x)", 20))
	var r3 := _row(sc, 8)
	for spd in [1, 2, 5, 10]:
		r3.add_child(_btn(" %dx " % spd, {"type": "speed", "value": spd}, int(state["speed"]) != spd, true))
