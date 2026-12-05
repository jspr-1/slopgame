class_name Scheduler
extends RefCounted
## Builds each day's appointments: scripted events for the day (data/level1/events.json), and from
## day 8 the generator, which scores each trading actor's need from the state. Scripts force that a
## meeting happens and who attends, never its outcome.

const KIND_ANCHOR := {"visit": "VisitorChair", "commissioner": "CommissionerDesk", "offsite": "CafeTable", "review": "AssistantSpot"}


static func make(ev: Dictionary, actor_id: String, day: int, n: int) -> Dictionary:
	var kind: String = ev["kind"]
	if actor_id == "commissioner":
		kind = "commissioner"
	return {"id": "%s_%d_%d" % [ev.get("id", "gen"), day, n], "event": ev.get("id", "gen"), "actor": actor_id, "kind": kind,
		"slot": int(ev["slot"]), "anchor": KIND_ANCHOR.get(kind, "VisitorChair"), "topic": ev.get("topic", "auto"),
		"open": ev.get("open", {"gives": {}, "asks": []}), "hints": ev.get("hints", []), "status": "pending",
		"booked": ev.get("booked", false)}


static func build_day(sim: Sim) -> Array:
	var d := sim.data
	var day := int(sim.state["day"])
	var out := []
	var term := int(d.config["term_days"])
	if day >= term:
		return out
	for ev in d.events:
		if int(ev["day"]) != day:
			continue
		var who: String = ev["actor"]
		if who == "@generator":
			var ranked := needs(sim)
			who = ranked[0]["actor"]
			var e2: Dictionary = ev.duplicate(true)
			e2["open"] = opening(sim, who)
			if who == "lobby":
				e2["kind"] = "offsite"
				e2["slot"] = 750
			out.append(make(e2, who, day, out.size()))
		else:
			out.append(make(ev, who, day, out.size()))
	if day >= 8 and out.is_empty():
		var ranked := needs(sim)
		var slots: Array = d.config["slots"].duplicate()
		var maxn := int(d.config["max_appointments"])
		for r in ranked:
			if out.size() >= mini(maxn, 2):
				break
			if float(r["score"]) < 0.5 and out.size() >= 1:
				break
			var who: String = r["actor"]
			var kind := "visit"
			if who == "lobby":
				kind = "offsite"
			var slot: int = slots.pop_front()
			if kind == "offsite":
				slot = 750
			var ev := {"id": "gen", "slot": slot, "kind": kind, "topic": "auto", "open": opening(sim, who), "hints": []}
			out.append(make(ev, who, day, out.size()))
	out.sort_custom(func(x, y): return int(x["slot"]) < int(y["slot"]))
	return out


## Need score per trading actor from the state; ties broken by the seeded generator.
static func needs(sim: Sim) -> Array:
	var st := sim.state
	var d := sim.data
	var out := []
	for id in d.trading_actors():
		var s := 0.15
		match id:
			"ceo":
				var ch := sim.profit_change("industry", 7)
				if ch < -0.10:
					s += 1.0 + absf(ch)
				if float(st["levers"]["tax"]["industry"]) > 0.15:
					s += 0.4
			"lobby":
				var ch := sim.profit_change("retail", 7)
				if ch < -0.05:
					s += 1.0 + absf(ch)
				for p in st["promises"]:
					if p["actor"] == "lobby" and p["status"] == "open" and int(p["until"]) - int(st["day"]) <= 2:
						s += 0.6
				if Meetings._gap(st["levers"], "retail", d) > 0.03:
					s += 0.4
			"commissioner":
				if float(st["econ"]["budget"]) < 1000.0:
					s += 1.0
				if float(st["econ"]["service_s"]) < 0.9:
					s += 0.7
		s += sim.rng.randf() * 0.3
		out.append({"actor": id, "score": s})
	out.sort_custom(func(x, y): return float(x["score"]) > float(y["score"]))
	return out


## What the actor puts on the table first.
static func opening(sim: Sim, who: String) -> Dictionary:
	var lv: Dictionary = sim.state["levers"]
	match who:
		"ceo":
			if float(lv["tax"]["industry"]) > 0.0:
				return {"gives": {"tax_industry": 1}, "asks": ["jobs"]}
			return {"gives": {"permit": 1}, "asks": ["jobs"]}
		"lobby":
			return {"gives": {"promise_tax_retail": 1}, "asks": ["statement"]}
		"commissioner":
			if float(sim.state["econ"]["budget"]) < 1000.0:
				return {"gives": {"service": -1}, "asks": []}
			return {"gives": {}, "asks": ["statement"]}
	return {"gives": {}, "asks": []}
