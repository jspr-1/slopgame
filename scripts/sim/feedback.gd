class_name Feedback
extends RefCounted
## The three layers that show what decisions did: the Town Courier (up to 3 headlines from yesterday's
## most important events), the morning briefing (at most 7 lines, each with an arrow) and world buckets
## that drive props at the WorldHook anchors.


static func paper(events: Array, d: SimData, day: int) -> Array:
	var evs := events.duplicate()
	var term := int(d.config["term_days"])
	if day >= 8 and term - day <= 21:
		evs.append({"tag": "countdown", "vars": {"days": str(term - day)}})
	for e in evs:
		e["importance"] = int(d.headlines.get(e["tag"], {}).get("importance", 0))
	evs.sort_custom(func(a, b): return int(a["importance"]) > int(b["importance"]))
	var out := []
	var seen := {}
	for e in evs:
		var h: Dictionary = d.headlines.get(e["tag"], {})
		if h.is_empty():
			continue
		var txt: String = h["text"]
		for k in e.get("vars", {}):
			txt = txt.replace("{%s}" % k, str(e["vars"][k]))
		if seen.has(txt):
			continue
		seen[txt] = true
		out.append({"text": txt, "icon": h["icon"], "tag": e["tag"]})
		if out.size() >= 3:
			break
	return out


static func _arrow(a: float, b: float, eps: float) -> int:
	if b - a > eps:
		return 1
	if a - b > eps:
		return -1
	return 0


## [{key, value, arrow}] against yesterday.
static func briefing(today: Dictionary, prev: Dictionary, st: Dictionary, d: SimData) -> Array:
	var term := int(d.config["term_days"])
	var open := 0
	for p in st["promises"]:
		if p["status"] == "open":
			open += 1
	for p in st["pledges"]:
		if int(p["until"]) >= int(st["day"]):
			open += 1
	if prev.is_empty():
		prev = today
	return [
		{"key": "budget", "value": roundi(float(today["budget"])), "delta": roundi(float(today["budget_delta"])),
			"arrow": _arrow(float(prev["budget"]), float(today["budget"]), 1.0)},
		{"key": "jobs", "value": roundi(100.0 * float(today["employment"])), "arrow": _arrow(float(prev["employment"]), float(today["employment"]), 0.002)},
		{"key": "prices", "value": roundi(100.0 * float(today["price_index"])), "arrow": _arrow(float(prev["price_index"]), float(today["price_index"]), 0.002)},
		{"key": "service", "value": roundi(100.0 * float(today["service"])), "arrow": _arrow(float(prev["service"]), float(today["service"]), 0.004)},
		{"key": "approval", "value": roundi(float(today["approval"])), "arrow": _arrow(float(prev["approval"]), float(today["approval"]), 0.15)},
		{"key": "election", "value": term - int(st["day"]), "arrow": 0},
		{"key": "promises", "value": open, "arrow": 0},
	]


## low / mid / high (0, 1, 2) buckets, plus a few derived counts for the props.
static func world(ind: Dictionary, st: Dictionary, d: SimData) -> Dictionary:
	var base: Dictionary = d.baseline
	var q_ind := float(ind["sectors"]["industry"]["q"]) / float(base["sectors"]["industry"]["q"])
	var trucks := clampi(roundi((q_ind - 0.75) / 0.45 * 6.0), 0, 6)
	var s := float(ind["service"])
	var litter := 2 if s < 0.88 else (1 if s < 1.04 else 0)
	var r := float(ind["sectors"]["retail"]["profit"]) / float(base["sectors"]["retail"]["profit"])
	var shops := 0 if r < 0.6 else (1 if r < 0.95 else 2)
	var a := float(st.get("approval", 50.0))
	var crowd := 2 if a > float(d.config.get("crowd_high", 65.0)) else (0 if a < float(d.config.get("crowd_low", 40.0)) else 1)
	return {"trucks": trucks, "litter": litter, "sweeper": s > 1.08, "shops": shops,
		"build_stage": int(st.get("build_stage", 0)), "crowd": crowd, "smoke": q_ind > 0.9}
