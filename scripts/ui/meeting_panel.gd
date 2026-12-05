class_name MeetingPanel
extends Modal
## A meeting: the other side (badge, warmth, one short line), the offer board (what you give, what you
## ask), and the assistant's notes window with the shared Economy preview. Three rounds.

signal finished(deal: bool)

var sim: Sim
var appt: Dictionary
var actor: Dictionary
var gives := {}
var asks: Array = []
var _line: Label
var _answer: Glyph
var _board: VBoxContainer
var _notes: VBoxContainer
var _rounds: HBoxContainer
var _propose: IconButton
var _counter := {}
var _done := false
var _deal := false
var _chips := {}


static func open(parent: Node, sim_: Sim, appt_: Dictionary) -> MeetingPanel:
	var p := MeetingPanel.new()
	p.sim = sim_
	p.appt = appt_
	p.actor = sim_.data.actor[appt_["actor"]]
	parent.add_child(p)
	return p


func _ready() -> void:
	super()
	var op: Dictionary = appt.get("open", {})
	gives = op.get("gives", {}).duplicate()
	asks = op.get("asks", []).duplicate()
	var row := UiKit.hbox(22)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	body.add_child(row)
	# --- the other side
	var who := UiKit.vbox(10)
	who.custom_minimum_size = Vector2(200, 0)
	var badge := UiKit.glyph("", 130)
	badge.actor = actor
	who.add_child(badge)
	var nm := UiKit.number(str(actor["name"]), 18, Color(0.35, 0.35, 0.33))
	who.add_child(nm)
	var bubble := UiKit.card(Color(1, 1, 1))
	_line = UiKit.number(_say("greeting"), 22)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(170, 0)
	bubble.add_child(_line)
	who.add_child(bubble)
	_answer = UiKit.glyph("", 64)
	who.add_child(_answer)
	_rounds = UiKit.hbox(8)
	who.add_child(_rounds)
	row.add_child(who)
	# --- the board
	_board = UiKit.vbox(10)
	_board.custom_minimum_size = Vector2(470, 0)
	row.add_child(_board)
	# --- notes window
	var notes := UiKit.card(Color(0.93, 0.96, 0.9))
	notes.custom_minimum_size = Vector2(300, 0)
	_notes = UiKit.vbox(8)
	notes.add_child(_notes)
	row.add_child(notes)
	_refresh()


func _say(stage: String) -> String:
	var lines: Array = sim.data.dialogue.get(actor.get("voice", ""), {}).get(stage, [""])
	if lines.is_empty():
		return ""
	return str(lines[(sim.day() + int(appt.get("rounds", 0))) % lines.size()])


func _refresh() -> void:
	for c in _board.get_children():
		c.queue_free()
	for c in _notes.get_children():
		c.queue_free()
	for c in _rounds.get_children():
		c.queue_free()
	_chips.clear()
	var lv := Meetings.levers_with(sim.levers(), gives, sim.data)
	# header: you -> them
	var hd := UiKit.hbox(8)
	hd.add_child(UiKit.glyph("hall", 40))
	hd.add_child(UiKit.glyph("arrow_r", 30))
	var ab := UiKit.glyph("", 40)
	ab.actor = actor
	hd.add_child(ab)
	_board.add_child(hd)
	for gid in actor.get("gives", []):
		_board.add_child(_give_row(gid, lv))
	var sep := HSeparator.new()
	_board.add_child(sep)
	var hd2 := UiKit.hbox(8)
	var ab2 := UiKit.glyph("", 40)
	ab2.actor = actor
	hd2.add_child(ab2)
	hd2.add_child(UiKit.glyph("arrow_r", 30))
	hd2.add_child(UiKit.glyph("hall", 40))
	_board.add_child(hd2)
	var ar := UiKit.hbox(12)
	for aid in actor.get("asks", []):
		var b := IconButton.make(sim.data.offers["asks"][aid]["icon"], 72, _toggle_ask.bind(aid))
		b.selected = aid in asks
		b.pulse = _counter.get("type") == "drop" and _counter.get("id") == aid
		b.disabled = _done
		ar.add_child(b)
	_board.add_child(ar)
	var act := UiKit.hbox(20)
	_propose = IconButton.make("handshake", 92, _on_propose)
	_propose.disabled = _done
	_propose.pulse = not _done
	act.add_child(_propose)
	act.add_child(IconButton.make("door", 72, close))
	_board.add_child(act)
	# rounds left
	var used := int(appt.get("rounds", 0))
	for k in int(sim.data.config["meeting"]["rounds"]):
		var g := UiKit.glyph("handshake", 30, Icons.INK)
		g.modulate = Color(1, 1, 1, 0.25 if k < used else 1.0)
		_rounds.add_child(g)
	_fill_notes(lv)


func _give_row(gid: String, lv: Dictionary) -> Control:
	var g: Dictionary = sim.data.offers["gives"][gid]
	var h := UiKit.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	var pulse: bool = _counter.get("type") == "give" and _counter.get("id") == gid
	if g["lever"] == "promise":
		var b := IconButton.make("promise", 56, _toggle_promise.bind(gid))
		b.selected = int(gives.get(gid, 0)) > 0
		b.pulse = pulse
		b.disabled = _done
		h.add_child(b)
		h.add_child(UiKit.glyph("tax", 34))
		h.add_child(UiKit.glyph(g["sector"], 34))
		h.add_child(UiKit.number("%d" % int(g["days"]), 22, Color(0.45, 0.45, 0.42)))
		h.add_child(UiKit.glyph("calendar", 26))
		return h
	h.add_child(UiKit.glyph(g["icon"], 40))
	if g.get("sector") != null and g["lever"] != "permit":
		h.add_child(UiKit.glyph(g["sector"], 36))
	# "+" raises the number shown (a tax cut is "−" on the tax)
	var up := 1 if float(g["step"]) > 0.0 else -1
	var minus := IconButton.make("", 44, _step.bind(gid, -up))
	minus.label = "−"
	minus.disabled = _done
	var plus := IconButton.make("", 44, _step.bind(gid, up))
	plus.label = "+"
	plus.disabled = _done
	if pulse:
		(plus if up > 0 else minus).pulse = true
	var cur: float
	var now: float
	if g["lever"] in ["tax", "subsidy"]:
		cur = float(sim.levers()[g["lever"]][g["sector"]])
		now = float(lv[g["lever"]][g["sector"]])
	else:
		cur = float(sim.levers()[g["lever"]])
		now = float(lv[g["lever"]])
	h.add_child(minus)
	var txt := ("%d%%" % roundi(now * 100.0)) if g["lever"] != "permit" else ("×%.2f" % now).replace(".00", "")
	var lab := UiKit.number(txt, 26, Icons.INK if absf(now - cur) < 0.001 else Color(0.75, 0.5, 0.1))
	lab.custom_minimum_size = Vector2(86, 0)
	h.add_child(lab)
	h.add_child(plus)
	return h


func _fill_notes(lv: Dictionary) -> void:
	var ev := Meetings.evaluate(actor, gives, asks, sim.state["econ"], sim.levers(), sim.floors(), sim.trust(actor["id"]), sim.data)
	var a: Dictionary = ev["before"]
	var b: Dictionary = ev["after"]
	_notes.add_child(UiKit.glyph("notes", 44))
	# partner: warmth and top two interests
	var pr := UiKit.hbox(8)
	var w := UiKit.glyph("face", 44)
	w.dir = Ledger.warmth(sim.trust(actor["id"]))
	pr.add_child(w)
	var ints: Array = actor.get("interests", {}).keys()
	ints.sort_custom(func(x, y): return float(actor["interests"][x]) > float(actor["interests"][y]))
	for k in ints.slice(0, 2):
		var icon_ := {"profit": "coin", "budget": "coin", "service": "service", "permits": "permit", "fairness": "tax"}.get(k, "star") as String
		pr.add_child(UiKit.glyph(icon_, 36))
	if actor.get("sector") != null:
		pr.add_child(UiKit.glyph(actor["sector"], 36))
	_notes.add_child(pr)
	_notes.add_child(HSeparator.new())
	# the shared preview
	var sid = actor.get("sector")
	if sid != null:
		var p0 := float(a["sectors"][sid]["profit"])
		var dp := 100.0 * (float(b["sectors"][sid]["profit"]) - p0) / maxf(absf(p0), 200.0)
		_notes.add_child(_nrow(sid, "%+.0f%%" % dp, dp, true))
	_notes.add_child(_nrow("coin", "%+d" % roundi(float(b["budget_delta"]) - float(a["budget_delta"])), float(b["budget_delta"]) - float(a["budget_delta"]), true))
	_notes.add_child(_nrow("jobs", "%+d" % roundi(float(b["jobs"]) - float(a["jobs"])), float(b["jobs"]) - float(a["jobs"]), true))
	var dpi := 100.0 * (float(b["price_index"]) - float(a["price_index"]))
	_notes.add_child(_nrow("prices", "%+.1f%%" % dpi, dpi, false))
	_notes.add_child(HSeparator.new())
	# your position
	var pos := UiKit.hbox(10)
	pos.add_child(UiKit.glyph("coin", 30))
	pos.add_child(UiKit.number(str(roundi(float(sim.state["econ"]["budget"]))), 20))
	pos.add_child(UiKit.glyph("ballot", 30))
	pos.add_child(UiKit.number(str(sim.days_left()), 20))
	pos.add_child(UiKit.glyph("promise", 30))
	pos.add_child(UiKit.number(str(sim.open_promises(actor["id"]).size()), 20))
	_notes.add_child(pos)
	# surroundings: the top headline
	var papers: Array = sim.state["paper"]
	if not papers.is_empty():
		var hl := UiKit.hbox(8)
		hl.alignment = BoxContainer.ALIGNMENT_BEGIN
		hl.add_child(UiKit.glyph(papers[0]["icon"], 30))
		var t := UiKit.number(papers[0]["text"], 15, Color(0.35, 0.35, 0.33))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size = Vector2(220, 0)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		hl.add_child(t)
		_notes.add_child(hl)


func _nrow(icon_: String, txt: String, v: float, good_up: bool) -> Control:
	var h := UiKit.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	h.add_child(UiKit.glyph(icon_, 36))
	var g := UiKit.glyph("arrow", 26)
	g.dir = 0 if absf(v) < 0.05 else (1 if v > 0 else -1)
	g.good_up = good_up
	h.add_child(g)
	h.add_child(UiKit.number(txt, 22))
	return h


func _step(gid: String, d: int) -> void:
	gives[gid] = int(gives.get(gid, 0)) + d
	if int(gives[gid]) == 0:
		gives.erase(gid)
	_refresh()


func _toggle_promise(gid: String) -> void:
	if int(gives.get(gid, 0)) > 0:
		gives.erase(gid)
	else:
		gives[gid] = 1
	_refresh()


func _toggle_ask(aid: String) -> void:
	if aid in asks:
		asks.erase(aid)
	else:
		asks.append(aid)
	_refresh()


func _on_propose() -> void:
	if _done:
		return
	var r := sim.propose(appt["id"], gives, asks)
	_counter = {}
	match r["answer"]:
		"accept":
			_line.text = _say("accept")
			_answer.set_icon("handshake")
			_done = true
			_deal = true
			# the deal is now in the levers: show the board as it stands
			gives.clear()
		"counter":
			_line.text = _say("counter")
			_answer.set_icon("counter")
			_counter = r["counter"]
		_:
			_line.text = _say("refuse")
			_answer.set_icon("cross")
	if not _done and int(appt.get("rounds", 0)) >= int(sim.data.config["meeting"]["rounds"]):
		_done = true
		_line.text = _say("farewell")
	_refresh()


func close() -> void:
	sim.end_meeting(appt["id"])
	finished.emit(_deal)
	super()
