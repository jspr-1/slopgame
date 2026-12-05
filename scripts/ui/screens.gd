class_name Screens
extends RefCounted
## Full-screen moments: title, the day-7 review, the election result, and the debug overlay.


static func title(parent: Node, can_continue: bool, on_new: Callable, on_continue: Callable) -> Modal:
	var m := Modal.new()
	m.closable = false
	parent.add_child(m)
	m.body.add_child(UiKit.glyph("hall", 160))
	var row := UiKit.hbox(30)
	row.add_child(IconButton.make("play", 120, func(): m.queue_free(); on_new.call()))
	if can_continue:
		row.add_child(IconButton.make("continue", 120, func(): m.queue_free(); on_continue.call()))
	m.body.add_child(row)
	return m


## Day 7 with the assistant: how warm the three trading actors are, approval, votes in N days.
static func review(parent: Node, sim: Sim) -> Modal:
	var m := Modal.new()
	parent.add_child(m)
	var top := UiKit.hbox(14)
	var who := UiKit.glyph("", 80)
	who.actor = sim.data.actor["assistant"]
	top.add_child(who)
	top.add_child(UiKit.glyph("star", 60))
	m.body.add_child(top)
	var row := UiKit.hbox(40)
	for id in sim.data.trading_actors():
		var v := UiKit.vbox(6)
		var b := UiKit.glyph("", 96)
		b.actor = sim.data.actor[id]
		v.add_child(b)
		var f := UiKit.glyph("face", 60)
		f.dir = Ledger.warmth(sim.trust(id))
		v.add_child(f)
		row.add_child(v)
	m.body.add_child(row)
	var r2 := UiKit.hbox(20)
	r2.add_child(UiKit.glyph("star", 60))
	r2.add_child(UiKit.number(str(roundi(float(sim.state["approval"]))), 48))
	var h: Array = sim.state["history"]
	var a := UiKit.glyph("arrow", 40)
	a.dir = signi(roundi(float(h[-1]["approval"]) - float(h[0]["approval"])))
	r2.add_child(a)
	r2.add_child(UiKit.glyph("ballot", 60))
	r2.add_child(UiKit.number(str(sim.days_left()), 48))
	m.body.add_child(r2)
	return m


## The vote. Win: the hall grows and Level 2 waits (locked systems). Loss: start again.
static func result(parent: Node, sim: Sim, on_restart: Callable) -> Modal:
	var m := Modal.new()
	m.closable = sim.state["phase"] == "won"
	parent.add_child(m)
	var won: bool = sim.state["phase"] == "won"
	var row := UiKit.hbox(24)
	row.add_child(UiKit.glyph("ballot", 120))
	row.add_child(UiKit.number("%d%%" % roundi(float(sim.state["result"].get("vote", 0.0))), 72))
	row.add_child(UiKit.glyph("check" if won else "cross", 110))
	m.body.add_child(row)
	if won:
		var l2 := UiKit.hbox(18)
		l2.add_child(UiKit.glyph("hall", 90))
		l2.add_child(UiKit.number("2", 64))
		for lv in sim.data.levels:
			if int(lv["level"]) == 2:
				for s in lv["systems"]:
					l2.add_child(UiKit.glyph("lock", 44))
		m.body.add_child(l2)
	var again := UiKit.hbox(0)
	again.add_child(IconButton.make("continue", 96, func(): m.queue_free(); on_restart.call()))
	m.body.add_child(again)
	return m


## F3: the true state, and buttons that skip time. Developer tool, so it may use words.
static func debug(parent: Node, sim: Sim, on_skip: Callable) -> Modal:
	var m := Modal.new()
	parent.add_child(m)
	var t := RichTextLabel.new()
	t.custom_minimum_size = Vector2(1000, 560)
	t.add_theme_font_size_override("normal_font_size", 14)
	t.add_theme_color_override("default_color", Icons.INK)
	var st := sim.state
	var ind: Dictionary = st["ind"]
	var s := "day %d  %02d:%02d  phase %s  seed %s  approval %.2f  tone %.2f  budget %.0f (%+.0f/day)\n" % [
		sim.day(), sim.minute() / 60, sim.minute() % 60, st["phase"], st["seed"], float(st["approval"]), float(st.get("tone", 0)),
		float(st["econ"]["budget"]), float(ind.get("budget_delta", 0))]
	s += "employment %.3f  price index %.3f  service %.3f  wage bill %.0f  tax %.0f  subsidies %.0f\n" % [
		float(ind["employment"]), float(ind["price_index"]), float(ind["service"]), float(ind["wage_bill"]), float(ind["tax"]), float(ind.get("subsidy_cost", 0))]
	for sid in ind["sectors"]:
		var v: Dictionary = ind["sectors"][sid]
		s += "  %-13s q %.1f  p %.1f  profit %.0f  jobs %.0f  shock %.2f\n" % [sid, v["q"], v["p"], v["profit"], v["jobs"], float(st["econ"]["sectors"][sid]["shock"])]
	s += "levers %s\n" % JSON.stringify(st["levers"])
	s += "blocs:\n"
	for id in st["blocs"]:
		var b: Dictionary = st["blocs"][id]
		s += "  %-13s sentiment %+.3f  target %+.3f  lean %+.2f\n" % [id, b["sentiment"], float(b.get("target", 0)), b["lean"]]
	s += "trust: "
	for id in sim.data.trading_actors():
		s += "%s %+.2f  " % [id, sim.trust(id)]
	s += "\npromises %s\npledges %s\ncampaigning %s  build %.1f stage %d\n" % [JSON.stringify(st["promises"]), JSON.stringify(st["pledges"]), st["campaigning"], float(st["build_progress"]), int(st["build_stage"])]
	s += "appointments:\n"
	for a in st["appointments"]:
		s += "  %d %s %s %s %s\n" % [int(a["slot"]), a["actor"], a["kind"], a["topic"], a["status"]]
	s += "log (last 8): %s" % JSON.stringify(st["log"].slice(-8))
	t.text = s
	m.body.add_child(t)
	var row := UiKit.hbox(14)
	for n in [1, 7]:
		var b := IconButton.make("wait", 70, func(): m.queue_free(); on_skip.call(n))
		b.label = "+%d" % n
		row.add_child(b)
	var b27 := IconButton.make("ballot", 70, func(): m.queue_free(); on_skip.call(27 - sim.day()))
	b27.label = "27"
	row.add_child(b27)
	m.body.add_child(row)
	return m
