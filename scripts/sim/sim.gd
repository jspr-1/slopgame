class_name Sim
extends RefCounted
## The mayor simulation: one state dictionary is the single source of truth, every player action is a
## decision appended to state.log, and all randomness comes from one seeded generator, so a save
## (state + log + generator state) continues exactly. No engine objects: runs headless (tests/).

signal changed

var data: SimData
var state := {}
var rng := RandomNumberGenerator.new()


static func create(seed_: int, d: SimData = null) -> Sim:
	var s := Sim.new()
	s.data = d if d else SimData.load_level()
	s.new_game(seed_)
	return s


func new_game(seed_: int) -> void:
	var d := data
	rng.seed = seed_
	state = {
		"version": 1, "level": int(d.config["level"]), "seed": str(seed_), "day": 1,
		"minute": int(d.config["day_start"]), "levers": d.default_levers(), "econ": Economy.init_state(d),
		"blocs": Politics.init_state(d), "approval": 0.0, "ledger": [], "log": [], "pledges": [], "promises": [],
		"restraint": {}, "tone_events": [], "appointments": [], "bookings_used": 0, "events": [],
		"paper": [], "briefing": [], "history": [], "ind": {}, "build_progress": 0.0, "build_stage": 0,
		"auto_cut": false, "phase": "day", "result": {}, "campaigning": [], "hints_seen": {},
	}
	state["approval"] = Politics.approval(state["blocs"], d)
	var ind0: Dictionary = Economy.preview(state["econ"], d, state["levers"], {}, 1)
	ind0["approval"] = state["approval"]
	ind0["budget"] = float(state["econ"]["budget"])
	state["ind"] = ind0
	state["history"].append(_hist(ind0))
	state["paper"] = Feedback.paper([{"tag": "new_mayor"}], d, 1)
	state["briefing"] = Feedback.briefing(ind0, {}, state, d)
	_start_day()


# ------------------------------------------------------------------ queries

func day() -> int:
	return int(state["day"])


func minute() -> int:
	return int(state["minute"])


func levers() -> Dictionary:
	return state["levers"]


func trust(actor: String) -> float:
	return Ledger.trust(state["ledger"], actor, day(), data.config)


func floors() -> Dictionary:
	var f := {}
	for p in state["pledges"]:
		if int(p["until"]) >= day():
			f[p["sector"]] = maxf(float(f.get(p["sector"], 0.0)), float(p["floor"]))
	return f


func profit_change(sector: String, days: int) -> float:
	var h: Array = state["history"]
	if h.size() < 2:
		return 0.0
	var now := float(h[-1]["profit"][sector])
	var then := float(h[maxi(0, h.size() - 1 - days)]["profit"][sector])
	return (now - then) / maxf(absf(then), 200.0)


func appointment(id: String) -> Dictionary:
	for a in state["appointments"]:
		if a["id"] == id:
			return a
	return {}


func open_promises(actor := "") -> Array:
	var out := []
	for p in state["promises"]:
		if p["status"] == "open" and (actor == "" or p["actor"] == actor):
			out.append(p)
	for p in state["pledges"]:
		if int(p["until"]) >= day() and (actor == "" or p["actor"] == actor):
			out.append(p)
	return out


func world() -> Dictionary:
	return Feedback.world(state["ind"], state, data)


func days_left() -> int:
	return int(data.config["term_days"]) - day()


# ------------------------------------------------------------------ clock

## Moves the clock. Returns signals: ["missed:<id>", "ready:<id>", "day_over", "election"].
func advance(minutes: float) -> Array:
	var out := []
	if state["phase"] != "day":
		return out
	var before := float(state.get("minute_f", float(state["minute"])))
	var now := before + minutes
	state["minute_f"] = now
	state["minute"] = int(now)
	var late := int(data.config["late_minutes"])
	for a in state["appointments"]:
		if a["status"] != "pending":
			continue
		var slot := int(a["slot"])
		if before < slot - 10 and now >= slot - 10:
			out.append("ready:" + a["id"])
		if now > slot + late:
			_miss(a)
			out.append("missed:" + a["id"])
	if day() >= int(data.config["term_days"]) and now >= int(data.config["election_minute"]):
		_election()
		out.append("election")
	elif now >= int(data.config["day_end"]):
		out.append("day_over")
	changed.emit()
	return out


func next_appointment() -> Dictionary:
	for a in state["appointments"]:
		if a["status"] == "pending":
			return a
	return {}


## Skip idle time to 5 minutes before the next appointment (or to the end of the day).
func wait_target() -> int:
	var nx := next_appointment()
	if day() >= int(data.config["term_days"]):
		return int(data.config["election_minute"])
	if nx.is_empty():
		return int(data.config["day_end"])
	return maxi(minute(), int(nx["slot"]) - 5)


# ------------------------------------------------------------------ decisions

func _log(type: String, payload: Dictionary) -> void:
	var e := {"day": day(), "minute": minute(), "type": type}
	e.merge(payload)
	state["log"].append(e)


func _event(tag: String, vars := {}) -> void:
	state["events"].append({"tag": tag, "vars": vars})


## Apply new lever values. Every trading actor's ledger records what the change does to it.
func set_levers(new_lv: Dictionary, why: String, partner := "") -> void:
	var old: Dictionary = state["levers"]
	if new_lv.hash() == old.hash():
		return
	var days := int(data.config["meeting"]["preview_days"])
	var fl := floors()
	var a := Economy.preview(state["econ"], data, old, fl, days)
	var b := Economy.preview(state["econ"], data, new_lv, fl, days)
	var scale := float(data.config["trust"]["profit_scale"])
	for id in data.trading_actors():
		var sc := Meetings.interest_score(data.actor[id], a, b, old, new_lv, data)
		Ledger.add(state["ledger"], id, day(), sc * scale, why)
	# promises: raising a promised tax breaks the promise
	for p in state["promises"]:
		if p["status"] == "open" and float(new_lv["tax"][p["sector"]]) > float(old["tax"][p["sector"]]) + 0.001:
			p["status"] = "broken"
			Ledger.add(state["ledger"], p["actor"], day(), float(data.config["trust"]["promise_broken"]), "promise_broken")
			_event("promise_broken", {"actor": data.actor[p["actor"]]["name"]})
	var changed_keys := lever_changes(old, new_lv)
	state["levers"] = new_lv.duplicate(true)
	_log(why, {"levers": new_lv.duplicate(true), "partner": partner, "changes": changed_keys})
	if why == "decree" and not changed_keys.is_empty():
		_event("decree", {"lever": changed_keys[0]})
	changed.emit()


static func lever_changes(a: Dictionary, b: Dictionary) -> Array:
	var out := []
	for k in ["tax", "subsidy"]:
		for sid in a[k]:
			if absf(float(a[k][sid]) - float(b[k][sid])) > 0.001:
				out.append("%s %s" % [sid, k])
	for k in ["permit", "service"]:
		if absf(float(a[k]) - float(b[k])) > 0.001:
			out.append(k)
	return out


func sign_decree(new_lv: Dictionary) -> void:
	set_levers(new_lv, "decree")


## Arriving at an appointment. Late arrivals cost a little trust.
func arrive(id: String) -> void:
	var a := appointment(id)
	if a.is_empty() or a["status"] != "pending":
		return
	a["status"] = "meeting"
	if minute() > int(a["slot"]) + int(data.config["window_minutes"]):
		Ledger.add(state["ledger"], a["actor"], day(), float(data.config["trust"]["late"]), "late")
		a["late"] = true
	_log("arrive", {"appointment": id})


func decline(id: String) -> void:
	var a := appointment(id)
	if a.is_empty() or a["status"] != "pending":
		return
	_log("decline", {"appointment": id})
	_miss(a)
	a["status"] = "declined"


func _miss(a: Dictionary) -> void:
	a["status"] = "missed"
	if data.actor[a["actor"]].get("trades", false):
		Ledger.add(state["ledger"], a["actor"], day(), float(data.config["trust"]["missed"]), "missed")
		_event("missed", {"actor": data.actor[a["actor"]]["name"]})


## The other side's answer to a board. Commits the deal on accept.
func propose(id: String, gives: Dictionary, asks: Array) -> Dictionary:
	var a := appointment(id)
	var actor: Dictionary = data.actor[a["actor"]]
	var r := Meetings.respond(actor, gives, asks, state["econ"], state["levers"], floors(), trust(actor["id"]), data)
	a["rounds"] = int(a.get("rounds", 0)) + 1
	_log("propose", {"appointment": id, "gives": gives.duplicate(), "asks": asks.duplicate(), "answer": r["answer"]})
	if r["answer"] == "accept":
		_commit(a, actor, gives, asks, r)
	changed.emit()
	return r


func _commit(a: Dictionary, actor: Dictionary, gives: Dictionary, asks: Array, r: Dictionary) -> void:
	var id: String = actor["id"]
	var o: Dictionary = data.offers
	set_levers(r["levers"], "deal", id)
	Ledger.add(state["ledger"], id, day(), float(data.config["trust"]["deal"]), "deal")
	for gid in gives:
		var g: Dictionary = o["gives"].get(gid, {})
		if g.get("lever") == "promise" and int(gives[gid]) > 0:
			state["promises"].append({"actor": id, "sector": g["sector"], "until": day() + int(g["days"]), "status": "open", "kind": "promise"})
	for aid in asks:
		var ak: Dictionary = o["asks"][aid]
		match ak["kind"]:
			"jobs":
				var fl: Dictionary = r["floors"]
				state["pledges"].append({"actor": id, "sector": actor["sector"], "floor": fl[actor["sector"]],
					"until": day() + int(ak["days"]), "kind": "jobs"})
			"statement":
				state["tone_events"].append({"actor": id, "tone": float(ak["tone"]), "until": day() + int(ak["days"])})
				_event("statement", {"actor": actor["name"]})
			"restraint":
				state["restraint"][id] = day() + int(ak["days"])
	a["status"] = "done"
	a["outcome"] = "deal"
	_event("deal", {"actor": actor["name"]})


## Close a meeting without a deal (walked out, or out of rounds).
func end_meeting(id: String) -> void:
	var a := appointment(id)
	if a.is_empty() or a["status"] == "done":
		return
	a["status"] = "done"
	if a["kind"] != "review" and data.actor[a["actor"]].get("trades", false) and int(a.get("rounds", 0)) > 0:
		a["outcome"] = "no_deal"
		_event("refused", {"actor": data.actor[a["actor"]]["name"]})
	_log("end_meeting", {"appointment": id})


## Book a visit from the desk phone: the next free slot today, one booking a day.
func book(actor_id: String) -> Dictionary:
	if int(state["bookings_used"]) >= int(data.config["player_bookings"]) or day() >= int(data.config["term_days"]):
		return {}
	var taken := {}
	for a in state["appointments"]:
		taken[int(a["slot"])] = true
	for slot in data.config["slots"]:
		if int(slot) > minute() + 20 and not taken.has(int(slot)):
			var kind := "commissioner" if actor_id == "commissioner" else "visit"
			var ev := {"id": "booked", "slot": int(slot), "kind": kind, "topic": "auto",
				"open": {"gives": {}, "asks": []}, "hints": [], "booked": true}
			var ap := Scheduler.make(ev, actor_id, day(), state["appointments"].size())
			state["appointments"].append(ap)
			state["appointments"].sort_custom(func(x, y): return int(x["slot"]) < int(y["slot"]))
			state["bookings_used"] = int(state["bookings_used"]) + 1
			_log("book", {"actor": actor_id, "slot": int(slot)})
			changed.emit()
			return ap
	return {}


# ------------------------------------------------------------------ the day

func _start_day() -> void:
	state["minute"] = int(data.config["day_start"])
	state["minute_f"] = float(state["minute"])
	state["bookings_used"] = 0
	state["appointments"] = Scheduler.build_day(self)


func _hist(ind: Dictionary) -> Dictionary:
	var pr := {}
	for sid in ind["sectors"]:
		pr[sid] = float(ind["sectors"][sid]["profit"])
	return {"profit": pr, "employment": ind["employment"], "price_index": ind["price_index"], "service": ind["service"],
		"budget": ind["budget"], "approval": state["approval"]}


## Ends the day: the daily tick (Economy, Politics, Ledger, Feedback), then the next morning.
func end_day() -> void:
	if state["phase"] != "day":
		return
	var d := data
	var cfg := d.config
	var today := day()
	# pending appointments the player never came to
	for a in state["appointments"]:
		if a["status"] == "pending":
			_miss(a)
	# shocks scheduled for tomorrow start acting in tonight's tick
	for sh in cfg.get("shocks", []):
		if int(sh["day"]) == today + 1:
			state["econ"]["sectors"][sh["sector"]]["shock"] = float(state["econ"]["sectors"][sh["sector"]]["shock"]) * float(sh["demand"])
			_event(sh["tag"], {"sector": sh["sector"]})
	var noise := {}
	for s in d.sectors:
		noise[s["id"]] = 1.0 + rng.randfn(0.0, float(cfg["demand_noise"]))
	var prev: Dictionary = state["ind"]
	var ind := Economy.tick(state["econ"], d, state["levers"], floors(), noise)
	state["auto_cut"] = false
	if float(state["econ"]["budget"]) < 0.0 and float(state["levers"]["service"]) > 0.5:
		state["levers"]["service"] = maxf(0.5, float(state["levers"]["service"]) - 0.25)
		state["auto_cut"] = true
		_log("auto_cut", {"service": state["levers"]["service"]})
	# media tone: bias x reach (0 at Level 1), statements, campaigns
	var tone := 0.0
	var keep := []
	for t in state["tone_events"]:
		if int(t["until"]) >= today:
			tone += float(t["tone"])
			keep.append(t)
	state["tone_events"] = keep
	state["campaigning"] = []
	for id in d.trading_actors():
		if d.actor[id].get("sector") != null and trust(id) < -0.35 and int(state["restraint"].get(id, 0)) < today:
			tone -= 0.15
			state["campaigning"].append(id)
			_event("campaign", {"actor": d.actor[id]["name"]})
	# a city in the red makes bad news every day
	if float(state["econ"]["budget"]) < 0.0:
		tone -= float(cfg.get("debt_tone", 0.2))
	state["tone"] = tone
	state["approval"] = Politics.tick(state["blocs"], d, ind, tone, rng)
	ind["approval"] = state["approval"]
	# promises and pledges coming due
	for p in state["promises"]:
		if p["status"] == "open" and int(p["until"]) <= today:
			p["status"] = "kept"
			Ledger.add(state["ledger"], p["actor"], today, float(cfg["trust"]["promise_kept"]), "promise_kept")
			_event("promise_kept", {"actor": d.actor[p["actor"]]["name"]})
	# construction plot
	var qc := float(ind["sectors"]["construction"]["q"]) / float(d.baseline["sectors"]["construction"]["q"])
	state["build_progress"] = float(state["build_progress"]) + qc
	state["build_stage"] = mini(4, int(float(state["build_progress"]) / float(cfg.get("build_per_stage", 5.0))))
	# indicator headlines
	var h: Array = state["history"]
	var ref: Dictionary = h[maxi(0, h.size() - 3)]
	var de := float(ind["employment"]) - float(ref["employment"])
	if de > 0.012:
		_event("jobs_up")
	elif de < -0.012:
		var worst := "industry"
		var wv := INF
		for sid in ind["sectors"]:
			var c := float(ind["sectors"][sid]["jobs"]) - float(prev["sectors"][sid]["jobs"])
			if c < wv:
				wv = c
				worst = sid
		_event("jobs_down", {"sector": worst})
	var dp := float(ind["price_index"]) - float(ref["price_index"])
	if dp > 0.015:
		_event("prices_up")
	elif dp < -0.015:
		_event("prices_down")
	if float(ind["service"]) < 0.9 and float(prev["service"]) >= 0.9:
		_event("services_down")
	elif float(ind["service"]) > 1.08 and float(prev["service"]) <= 1.08:
		_event("services_up")
	if float(ind["budget"]) < 600.0 or state["auto_cut"]:
		_event("budget_warning")
	state["ind"] = ind
	state["history"].append(_hist(ind))
	# next morning
	state["day"] = today + 1
	state["paper"] = Feedback.paper(state["events"], d, today + 1)
	state["events"] = []
	state["briefing"] = Feedback.briefing(ind, prev, state, d)
	_start_day()
	changed.emit()


func _election() -> void:
	var r := Politics.election(float(state["approval"]), data, rng)
	state["result"] = r
	state["phase"] = "won" if r["won"] else "lost"
	_log("election", r)


# ------------------------------------------------------------------ save / load

func to_json() -> String:
	var s := state.duplicate(true)
	s["rng_state"] = str(rng.state)
	return JSON.stringify(s, "\t")


func from_json(txt: String) -> bool:
	var v: Variant = JSON.parse_string(txt)
	if not (v is Dictionary):
		return false
	state = v
	rng.seed = int(str(state["seed"]))
	rng.state = int(str(state.get("rng_state", "0")))
	state.erase("rng_state")
	changed.emit()
	return true


func save(path := "user://mayor_save.json") -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(to_json())


static func load_save(path := "user://mayor_save.json", d: SimData = null) -> Sim:
	if not FileAccess.file_exists(path):
		return null
	var s := Sim.new()
	s.data = d if d else SimData.load_level()
	if not s.from_json(FileAccess.get_file_as_string(path)):
		return null
	return s
