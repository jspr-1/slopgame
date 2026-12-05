class_name DeskPanel
extends Modal
## The mayor's desk: decree cards, the Town Courier, the briefing folder, the diary and the phone.
## Tabs are icons; numbers only where the briefing and decree preview need them.

var sim: Sim
var tab := "decree"
var pending := {}
var _content: VBoxContainer
var _tabs := {}


static func open(parent: Node, sim_: Sim, tab_ := "decree") -> DeskPanel:
	var p := DeskPanel.new()
	p.sim = sim_
	p.tab = tab_
	parent.add_child(p)
	return p


func _ready() -> void:
	super()
	pending = sim.levers().duplicate(true)
	var bar := UiKit.hbox(12)
	body.add_child(bar)
	for t in ["decree", "paper", "briefing", "diary", "phone"]:
		var b := IconButton.make(t, 68, _show.bind(t))
		_tabs[t] = b
		bar.add_child(b)
	body.add_child(HSeparator.new())
	_content = UiKit.vbox(14)
	_content.custom_minimum_size = Vector2(980, 440)
	body.add_child(_content)
	_show(tab)


func _show(t: String) -> void:
	tab = t
	for k in _tabs:
		_tabs[k].selected = k == t
		_tabs[k].queue_redraw()
	for c in _content.get_children():
		c.queue_free()
	match t:
		"decree":
			_decrees()
		"paper":
			_content.add_child(PaperView.build(sim))
		"briefing":
			_content.add_child(BriefingView.build(sim))
		"diary":
			_diary()
		"phone":
			_phone()


# ------------------------------------------------------------------ decrees

const CARDS := [["tax", "industry"], ["tax", "retail"], ["tax", "construction"], ["subsidy", "industry"],
	["subsidy", "retail"], ["subsidy", "construction"], ["permit", ""], ["service", ""]]


func _lever_value(lv: Dictionary, k: String, sid: String) -> float:
	return float(lv[k][sid]) if sid != "" else float(lv[k])


func _decrees() -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_content.add_child(grid)
	for c in CARDS:
		grid.add_child(_card(c[0], c[1]))
	# preview of the pending decree, 14 days out (same preview the actors use)
	var row := UiKit.hbox(26)
	_content.add_child(row)
	var days := int(sim.data.config["meeting"]["preview_days"])
	var a := Economy.preview(sim.state["econ"], sim.data, sim.levers(), sim.floors(), days)
	var b := Economy.preview(sim.state["econ"], sim.data, pending, sim.floors(), days)
	row.add_child(_delta("coin", float(b["budget_delta"]) - float(a["budget_delta"]), "%+d", true))
	row.add_child(_delta("jobs", float(b["jobs"]) - float(a["jobs"]), "%+d", true))
	row.add_child(_delta("prices", 100.0 * (float(b["price_index"]) - float(a["price_index"])), "%+.1f%%", false))
	row.add_child(_delta("service", 100.0 * (float(b["service"]) - float(a["service"])), "%+d%%", true))
	var changed := Sim.lever_changes(sim.levers(), pending).size() > 0
	var stamp := IconButton.make("stamp", 84, _sign)
	stamp.disabled = not changed
	stamp.pulse = changed
	row.add_child(stamp)


func _delta(icon_: String, v: float, fmt: String, good_up: bool) -> Control:
	var h := UiKit.hbox(4)
	h.add_child(UiKit.glyph(icon_, 40))
	var g := UiKit.glyph("arrow", 26)
	g.dir = 0 if absf(v) < 0.05 else (1 if v > 0 else -1)
	g.good_up = good_up
	h.add_child(g)
	h.add_child(UiKit.number(fmt % (roundi(v) if fmt.contains("d") else v), 22))
	return h


func _card(k: String, sid: String) -> Control:
	var cur := _lever_value(sim.levers(), k, sid)
	var val := _lever_value(pending, k, sid)
	var p := UiKit.card(Color(1, 1, 1, 0.9) if absf(cur - val) < 0.001 else Color(1.0, 0.95, 0.78))
	p.custom_minimum_size = Vector2(225, 0)
	var v := UiKit.vbox(6)
	p.add_child(v)
	var top := UiKit.hbox(6)
	top.add_child(UiKit.glyph(k, 40))
	if sid != "":
		top.add_child(UiKit.glyph(sid, 40))
	# a promise on this tax: raising it breaks the promise
	for pr in sim.state["promises"]:
		if k == "tax" and pr["status"] == "open" and pr["sector"] == sid:
			top.add_child(UiKit.glyph("broken" if val > cur + 0.001 else "promise", 30))
	v.add_child(top)
	var h := UiKit.hbox(8)
	var step := 0.05 if k in ["tax", "subsidy"] else 0.25
	var lo := {"tax": 0.0, "subsidy": 0.0, "permit": 0.5, "service": 0.5}[k] as float
	var hi := {"tax": 0.3, "subsidy": 0.2, "permit": 2.0, "service": 1.5}[k] as float
	var minus := IconButton.make("", 44, _nudge.bind(k, sid, -step, lo, hi))
	minus.label = "−"
	minus.disabled = val <= lo + 0.001
	var plus := IconButton.make("", 44, _nudge.bind(k, sid, step, lo, hi))
	plus.label = "+"
	plus.disabled = val >= hi - 0.001
	h.add_child(minus)
	var txt := ("%d%%" % roundi(val * 100.0)) if k != "permit" else ("×%.2f" % val).replace(".00", "")
	var lab := UiKit.number(txt, 30)
	lab.custom_minimum_size = Vector2(80, 0)
	h.add_child(lab)
	h.add_child(plus)
	v.add_child(h)
	return p


func _nudge(k: String, sid: String, d: float, lo: float, hi: float) -> void:
	if sid != "":
		pending[k][sid] = clampf(snappedf(float(pending[k][sid]) + d, 0.01), lo, hi)
	else:
		pending[k] = clampf(snappedf(float(pending[k]) + d, 0.01), lo, hi)
	_show("decree")


func _sign() -> void:
	sim.sign_decree(pending.duplicate(true))
	pending = sim.levers().duplicate(true)
	_show("decree")


# ------------------------------------------------------------------ diary and phone

func _diary() -> void:
	var m := sim.minute()
	if sim.state["appointments"].is_empty():
		_content.add_child(UiKit.glyph("diary", 120))
	for a in sim.state["appointments"]:
		var row := UiKit.hbox(18)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		var slot := int(a["slot"])
		row.add_child(UiKit.number("%02d:%02d" % [slot / 60, slot % 60], 30))
		var g := UiKit.glyph("", 56)
		g.actor = sim.data.actor[a["actor"]]
		row.add_child(g)
		row.add_child(UiKit.glyph(a["kind"], 48))
		var st: String = a["status"]
		var icon_ := {"pending": "clock", "done": "check", "missed": "cross", "declined": "cross", "meeting": "handshake"}.get(st, "clock") as String
		if st == "done" and a.get("outcome", "") == "deal":
			icon_ = "handshake"
		row.add_child(UiKit.glyph(icon_, 44))
		if st == "pending":
			var dec := IconButton.make("decline", 48, _decline.bind(a["id"]))
			row.add_child(dec)
		_content.add_child(row)


func _decline(id: String) -> void:
	sim.decline(id)
	_show("diary")


func _phone() -> void:
	var used := int(sim.state["bookings_used"]) >= int(sim.data.config["player_bookings"])
	var row := UiKit.hbox(30)
	_content.add_child(row)
	for id in sim.data.trading_actors():
		var b := IconButton.make("", 120, _book.bind(id))
		b.badge_actor = sim.data.actor[id]
		b.disabled = used
		var col := UiKit.vbox(6)
		col.add_child(b)
		var w := UiKit.glyph("face", 40)
		w.dir = Ledger.warmth(sim.trust(id))
		col.add_child(w)
		row.add_child(col)
	if used:
		_content.add_child(UiKit.glyph("lock", 48))


func _book(id: String) -> void:
	var ap := sim.book(id)
	_show("diary" if not ap.is_empty() else "phone")
