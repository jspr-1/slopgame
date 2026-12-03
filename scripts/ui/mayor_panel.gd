class_name MayorPanel
extends Control
## The mayor's dashboard (2D). Opened at the Town Hall desk for everything, or at a
## business / building lot for just that place. Buttons send actions to the host.

signal action(a: Dictionary)
signal closed

const TABS := ["Overview", "Market", "Utilities", "Businesses", "Build", "Town"]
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
	var plant: bool = biz != "" and state.get("biz", {}).get(biz, {}).has("plant")
	_title.text = "Mayor's Dashboard" if full_access else ("Plant Manager's Office" if plant else ("Business Terminal" if tab == "Businesses" else ("Building Lot " + lot if tab == "Build" else tab)))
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
		"Utilities":
			_build_utilities(box)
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
	var rows := [["Income tax", "income_tax", 1], ["Sales tax", "sales_tax", 1], ["Business tax", "business_tax", 1], ["Profit from town-run / co-op businesses", "dividends", 1], ["Utility bills for imported supply", "utility_bills", 1], ["Town Hall wages", "wages", -1], ["Upkeep (roads, lamps, parks)", "upkeep", -1], ["Construction, crews", "building", -1], ["Investments in businesses", "funding", -1], ["Utility imports", "utility_imports", -1]]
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

	if b.has("plant"):
		_plant_controls(c, b)
		return
	if Infra.NEEDS_TEXT.has(b["type"]):
		var f: float = b.get("factor", 1.0)
		c.add_child(UITheme.label("Utilities: %s  Working at %d%%." % [Infra.NEEDS_TEXT[b["type"]], int(f * 100)], 14, UITheme.GOOD if f >= 0.99 else UITheme.WARN))
	match b["type"]:
		"store":
			_store_controls(c, b)
		"warehouse":
			_depot_controls(c, b)
		"hub":
			_hub_controls(c, b)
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


func _hub_controls(c: VBoxContainer, b: Dictionary) -> void:
	var id: String = b["id"]
	var hub: Dictionary = state.get("region", {}).get("hub", {})
	var r := _row(c, 8)
	for i in b.get("trucks", 0):
		var busy: bool = i < hub.get("out", 0)
		r.add_child(IconView.make("truck", "", 34, Color("c9d1e0") if i >= b["workers"] else (Color("b8a8e0") if busy else Color("7d5fc4"))))
	r.add_child(UITheme.label("  %d trucks  ·  %d on the road  ·  %d drivers  ·  %d trips today" % [b.get("trucks", 0), hub.get("out", 0), b["workers"], b.get("trips_today", 0)], 16))
	var r2 := _row(c, 8)
	r2.add_child(_btn("Buy a truck (%s from the hub's cash)" % UITheme.money(Region.HUB_TRUCK_PRICE), {"type": "hub_truck"}, b["mode"] != "npc" and b["cash"] >= Region.HUB_TRUCK_PRICE, true))
	r2.add_child(UITheme.label("    Charge: $%.2f per hour on the road" % float(hub.get("rate", b.get("rate", 2.0))), 16))
	r2.add_child(_btn(" -0.5 ", {"type": "hub_rate", "delta": -0.5}, b["mode"] == "mayor", true))
	r2.add_child(_btn(" +0.5 ", {"type": "hub_rate", "delta": 0.5}, b["mode"] == "mayor", true))
	c.add_child(UITheme.label("Each truck needs a driver (a job). Trucks drive out and back, burn fuel, and now and then break down on the road. Town businesses pay the hub's charge instead of a firm's.", 14, UITheme.MUTED))


## Cheapest delivered price for a plant's fuel or chemicals, from the regional markets.
func _feed_estimate(feed: String) -> float:
	var g: String = Region.FEED_GOOD.get(feed, "")
	var best := 1e9
	for n in state.get("region", {}).get("nodes", {}).values():
		if n["sells"].has(g):
			best = minf(best, n["sells"][g]["landed"])
	return (best if best < 1e8 else 1.0) * Infra.FEED_ORDER


func _build_problem(l: Dictionary, kind: String) -> String:
	var def := Layout.lot_by_id(l["id"])
	if def["road"] != "" and not state["roads"][def["road"]]["built"]:
		return "needs %s" % Layout.PLANNED_ROADS[def["road"]]["name"]
	var pc: Dictionary = state["parcels"].get(Layout.parcel_at(def["pos"]), {})
	if pc.is_empty() or pc["zone"] == "":
		return "area not zoned"
	if not kind in Infra.allowed_kinds(pc["zone"], pc["mixed"]):
		return "not allowed in this zone"
	if Infra.is_plant(kind) and def["size"] != "large":
		return "needs a large lot"
	return ""


func _build_lots(box: VBoxContainer) -> void:
	var costs: Dictionary = state["build_costs"]
	var treasury: float = state["treasury"]
	var info := {
		"house": "House: room for 4 more villagers (people only move in if they are happy)",
		"bakery": "Bakery: 3 jobs, turns local wheat into bread, so less bread is imported",
		"greenhouse": "Greenhouse: 2 jobs, grows vegetables all day",
		"transport_hub": "Transport Hub: 2 trucks and 2 driver jobs. Your own trucks carry imports and exports cheaper than a hired firm (see the map, M)",
	}
	for k in Infra.PLANTS:
		info[k] = "%s: %s" % [Infra.PLANTS[k]["name"], Infra.PLANTS[k]["blurb"]]
	box.add_child(UITheme.label("What may be built depends on the zone (planning table in the Town Hall). Utility plants need a large lot.", 15, UITheme.MUTED))
	for l in state["lots"]:
		if focus_lot != "" and not full_access and l["id"] != focus_lot:
			continue
		var def := Layout.lot_by_id(l["id"])
		var pc: Dictionary = state["parcels"].get(Layout.parcel_at(def["pos"]), {})
		var c := _card(box)
		var kind: String = l["kind"]
		var status := "Empty, ready to build"
		if kind == "construction":
			status = "Building a %s: %d%%" % [Infra.kind_name(l["build_kind"]).to_lower(), int(l["progress"] * 100)]
		elif kind != "":
			status = "Built: " + Infra.kind_name(kind).to_lower()
		var zone_txt: String = "not zoned" if pc.get("zone", "") == "" else "%s%s" % [pc["zone"], ", mixed" if pc["mixed"] else ""]
		c.add_child(UITheme.label("Lot %s%s   ·   %s   ·   %s (%s)" % [l["id"], " (large)" if def["size"] == "large" else "", status, pc.get("name", ""), zone_txt], 20))
		if kind == "":
			var kinds := ["house", "bakery", "greenhouse", "transport_hub"]
			if def["size"] == "large":
				kinds += Infra.PLANTS.keys()
			for k in kinds:
				var why := _build_problem(l, k)
				var r := _row(c, 10)
				var cost: float = costs[k]
				var b := _btn("Build %s  (%s)" % [Infra.kind_name(k).to_lower(), UITheme.money(cost)], {"type": "build", "lot": l["id"], "kind": k}, treasury >= cost and why == "")
				b.custom_minimum_size.x = 300
				r.add_child(b)
				r.add_child(UITheme.label(info[k] + ("" if why == "" else "  (" + why + ")"), 15, UITheme.MUTED if why == "" else UITheme.WARN))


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


# ---------------------------------------------------------------- utilities

func _build_utilities(box: VBoxContainer) -> void:
	var utils: Dictionary = state["utils"]
	var intro := UITheme.label("Each network is fed by local plants first and imports second. An area only gets a utility once it is hooked up (planning table). Long water or power outages make people move out. Prices are set by the operators unless you fix them.", 15, UITheme.MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(intro)
	var c := _card(box)
	var g := _grid(c, 11)
	for h in ["Utility", "Demand /h", "Local", "Imported", "Short", "Price /unit", "", "", "Set by", "Import", "Import price"]:
		_cell(g, h, 14, UITheme.MUTED)
	for u in Infra.UTILS:
		var ut: Dictionary = utils[u]
		var fair: float = Infra.FAIR_PRICE[u]
		_cell(g, Infra.UTIL_NAME[u], 17, Infra.UTIL_COLOR[u].darkened(0.25))
		_cell(g, "%.1f" % ut["demand"])
		_cell(g, "%.1f" % ut["local"], 16, UITheme.GOOD if ut["local"] > 0.0 else UITheme.MUTED)
		_cell(g, "%.1f" % ut["imported"])
		_cell(g, "%.1f" % ut["unserved"], 16, UITheme.BAD if ut["unserved"] > 0.05 else UITheme.MUTED)
		_cell(g, "$%.3f" % ut["price"], 16, UITheme.BAD if ut["price"] > fair * 1.25 else (UITheme.GOOD if ut["price"] < fair else UITheme.INK))
		g.add_child(_btn(" - ", {"type": "util_price", "util": u, "delta": -0.005}, true, true))
		g.add_child(_btn(" + ", {"type": "util_price", "util": u, "delta": 0.005}, true, true))
		if ut["mayor_price"]:
			var hb := HBoxContainer.new()
			hb.add_child(UITheme.label("Mayor ", 15))
			hb.add_child(_btn("let operators", {"type": "util_price_auto", "util": u}, true, true))
			g.add_child(hb)
		else:
			_cell(g, "Operators", 15, UITheme.MUTED)
		var out: int = ut["import_out"]
		g.add_child(_btn(("On" if ut["import_on"] else "Off") + (" (cut %dh)" % out if out > 0 and ut["import_on"] else ""), {"type": "util_import", "util": u, "on": not ut["import_on"]}, true, true))
		_cell(g, "$%.3f" % ut["import_price"], 15, UITheme.MUTED)
	var fair_txt := []
	for u in Infra.UTILS:
		fair_txt.append("%s $%.2f" % [Infra.UTIL_NAME[u].to_lower(), Infra.FAIR_PRICE[u]])
	c.add_child(UITheme.label("Fair prices residents expect: " + ", ".join(fair_txt) + ". Imports cost the town the difference.", 14, UITheme.MUTED))
	var bc := _card(box)
	bc.add_child(UITheme.label("Bills and import costs", 20))
	var bg := _grid(bc, 5)
	for h in ["Utility", "Bills today", "Imports today", "Bills yesterday", "Imports yesterday"]:
		_cell(bg, h, 14, UITheme.MUTED)
	for u in Infra.UTILS:
		var ut2: Dictionary = utils[u]
		_cell(bg, Infra.UTIL_NAME[u])
		_cell(bg, UITheme.money(ut2["bills_today"]), 16, UITheme.GOOD)
		_cell(bg, UITheme.money(ut2["import_cost_today"]), 16, UITheme.BAD)
		_cell(bg, UITheme.money(ut2["bills_yday"]), 16, UITheme.MUTED)
		_cell(bg, UITheme.money(ut2["import_cost_yday"]), 16, UITheme.MUTED)
	var ac := _card(box)
	ac.add_child(UITheme.label("Coverage by area", 20))
	var ag := _grid(ac, 6)
	_cell(ag, "Area", 14, UITheme.MUTED)
	for u in Infra.UTILS:
		_cell(ag, Infra.UTIL_NAME[u], 14, UITheme.MUTED)
	for p in Layout.PARCELS:
		var pc: Dictionary = state["parcels"][p["id"]]
		if p["id"] == "works":
			continue
		_cell(ag, pc["name"])
		for u in Infra.UTILS:
			if not pc["hook"][u]:
				_cell(ag, "no hookup", 15, UITheme.MUTED)
			else:
				var sv: float = pc["served"][u]
				_cell(ag, "%d%%" % int(sv * 100), 15, UITheme.GOOD if sv > 0.95 else UITheme.BAD)
	var pc2 := _card(box)
	pc2.add_child(UITheme.label("Plants", 20))
	var any := false
	for b in state["biz"].values():
		if b.has("plant"):
			any = true
			var pl: Dictionary = b["plant"]
			pc2.add_child(UITheme.label("%s (lot %s, %s): %s, delivering %.1f/h, exporting %.1f/h" % [b["name"], b["id"], MODE_NAMES.get(b["mode"], b["mode"]), "BROKEN" if pl["broken"] else "running", pl["given"], pl["exported"]], 16, UITheme.BAD if pl["broken"] else UITheme.INK))
	if not any:
		pc2.add_child(UITheme.label("No local plants yet. Zone an area for utilities and build one on a large lot (Build tab).", 15, UITheme.MUTED))


func _plant_controls(c: VBoxContainer, b: Dictionary) -> void:
	var id: String = b["id"]
	var pl: Dictionary = b["plant"]
	var info: Dictionary = Infra.PLANTS[b["type"]]
	var u: String = pl["util"]
	var npc: bool = b["mode"] == "npc"
	var blurb := UITheme.label(info["blurb"] + " The hands-on work happens on the plant floor: open the %s, fit spare parts, keep the hopper full, set the %s." % [info["board"].to_lower(), info["control"].to_lower()], 14, UITheme.MUTED)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(blurb)
	var g := _grid(c, 4)
	g.add_theme_constant_override("h_separation", 12)
	var maxo: float = info["capacity"] * (1.0 + 0.25 * pl["upgrades"])
	var worst := 1.0
	for p in pl["parts"]:
		worst = minf(worst, p["cond"])
	_tile(g, "Status", "BROKEN" if pl["broken"] else ("running" if pl["given"] + pl["exported"] > 0.0 else "idle"), UITheme.BAD if pl["broken"] else UITheme.GOOD)
	_tile(g, "Delivering", "%.1f / %.0f per h" % [pl["given"], maxo])
	_tile(g, "Exporting", "%.1f per h" % pl["exported"])
	_tile(g, "Efficiency", _pct(0.5 + 0.5 * worst), UITheme.GOOD if worst > 0.5 else UITheme.WARN)
	for ch in g.get_children():
		(ch as Control).custom_minimum_size.x = 200
	var parts := []
	for p in pl["parts"]:
		parts.append("%s %d%%" % [p["name"], int(p["cond"] * 100)])
	c.add_child(UITheme.label("Parts: " + ",  ".join(parts) + "    Spares on the shelf: %d" % pl["spares"], 16))
	var r := _row(c, 8)
	r.add_child(_btn("Buy a spare part (%s)" % UITheme.money(Infra.SPARE_PRICE), {"type": "plant_buy_spare", "lot": id}, b["cash"] >= Infra.SPARE_PRICE))
	if info["feed_rate"] > 0.0:
		r.add_child(UITheme.label("   Hopper %d / %d %s,  pile %d" % [int(pl["hopper"]), int(Infra.HOPPER_SIZE), info["feed"], int(pl["pile"])], 16))
		var est := _feed_estimate(info["feed"])
		r.add_child(_btn("Order %d %s (about %s)" % [int(Infra.FEED_ORDER), info["feed"], UITheme.money(est)], {"type": "plant_order_feed", "lot": id}, b["cash"] >= est))
	var m := _row(c, 8)
	m.add_child(UITheme.label("Maintenance:", 16))
	for i in 3:
		m.add_child(_btn("%s (%s/day)" % [Infra.MAINT_NAME[i], UITheme.money(Infra.MAINT_COST[i])], {"type": "plant_maint", "lot": id, "level": i}, not npc and pl["maint"] != i, true))
	m.add_child(UITheme.label("  slows wear", 14, UITheme.MUTED))
	var up := _row(c, 8)
	up.add_child(_btn("Upgrade +25%% capacity (%s)  [%d/3]" % [UITheme.money(Infra.UPGRADE_PRICE), pl["upgrades"]], {"type": "plant_upgrade", "lot": id}, not npc and pl["upgrades"] < 3 and b["cash"] >= Infra.UPGRADE_PRICE))
	up.add_child(_btn("Sell surplus to the region: " + ("on" if pl["export"] else "off"), {"type": "plant_export", "lot": id, "on": not pl["export"]}, not npc, true))
	var fed := []
	for pid in pl["districts"]:
		if pl["districts"][pid]:
			fed.append(state["parcels"][pid]["name"] + ("" if state["parcels"][pid]["hook"][u] else " (no hookup)"))
	c.add_child(UITheme.label("Connected districts: " + (", ".join(fed) if not fed.is_empty() else "none yet: switch them on at the %s on the plant floor" % info["board"].to_lower()), 15, UITheme.INK if not fed.is_empty() else UITheme.WARN))
	c.add_child(UITheme.label("Output setting: %d%% (%s on the plant floor)" % [int(pl["throttle"] * 100), info["control"].to_lower()], 15))
	var ut: Dictionary = state["utils"][u]
	var pr := _row(c, 8)
	pr.add_child(UITheme.label("%s price residents pay: $%.3f per unit (%s)" % [Infra.UTIL_NAME[u], ut["price"], "fixed by the mayor" if ut["mayor_price"] else "set by the operators"], 16))
	pr.add_child(_btn(" - ", {"type": "util_price", "util": u, "delta": -0.005}, true, true))
	pr.add_child(_btn(" + ", {"type": "util_price", "util": u, "delta": 0.005}, true, true))
	if ut["mayor_price"]:
		pr.add_child(_btn("Let operators set it", {"type": "util_price_auto", "util": u}, true, true))
