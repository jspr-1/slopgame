class_name Meetings
extends RefCounted
## The offer board. The player puts gives (lever steps, promises) and asks (pledges, statements,
## restraint) on the table; the actor scores the predicted change in its own indicators (Economy.preview)
## in percentage points, minus what was asked, plus 5 x trust. >= 0 accepts, within 3 counters with
## the single item that closes the gap, else refuses.


## Apply board gives to a copy of the levers. gives: give id -> steps (int, can be negative).
static func levers_with(levers: Dictionary, gives: Dictionary, d: SimData) -> Dictionary:
	var lv := levers.duplicate(true)
	for gid in gives:
		var g: Dictionary = d.offers["gives"].get(gid, {})
		var n := int(gives[gid])
		if g.is_empty() or n == 0:
			continue
		match g["lever"]:
			"tax", "subsidy":
				var cur: float = lv[g["lever"]][g["sector"]]
				lv[g["lever"]][g["sector"]] = clampf(snappedf(cur + n * float(g["step"]), 0.01), float(g["min"]), float(g["max"]))
			"permit", "service":
				lv[g["lever"]] = clampf(snappedf(float(lv[g["lever"]]) + n * float(g["step"]), 0.01), float(g["min"]), float(g["max"]))
	return lv


static func floors_with(floors: Dictionary, econ: Dictionary, actor: Dictionary, asks: Array, d: SimData) -> Dictionary:
	var f := floors.duplicate()
	if "jobs" in asks and actor.get("sector") != null:
		var sid: String = actor["sector"]
		var jpu := float(d.sector[sid]["jobs_per_unit"])
		var amount := float(d.offers["asks"]["jobs"]["amount"])
		f[sid] = maxf(float(f.get(sid, 0.0)), float(econ["sectors"][sid]["q"]) + amount / jpu)
	return f


static func effective_rate(lv: Dictionary, sid: String) -> float:
	return float(lv["tax"][sid]) - float(lv["subsidy"].get(sid, 0.0))


## Percentage-point score of a change for one actor (no trust bonus, no asks cost).
static func interest_score(actor: Dictionary, a: Dictionary, b: Dictionary, lv_a: Dictionary, lv_b: Dictionary, d: SimData) -> float:
	var u := 0.0
	var w: Dictionary = actor.get("interests", {})
	var sid = actor.get("sector")
	if w.has("profit") and sid != null:
		var p0 := float(a["sectors"][sid]["profit"])
		var p1 := float(b["sectors"][sid]["profit"])
		u += float(w["profit"]) * 100.0 * (p1 - p0) / maxf(absf(p0), 200.0)
	if w.has("budget"):
		var rev0 := float(d.baseline["tax"])
		u += float(w["budget"]) * 100.0 * (float(b["budget_delta"]) - float(a["budget_delta"])) / rev0
	if w.has("service"):
		u += float(w["service"]) * 100.0 * (float(b["service"]) - float(a["service"]))
	if w.has("permits"):
		u += float(w["permits"]) * (float(lv_b["permit"]) - float(lv_a["permit"]))
	if w.has("fairness") and sid != null:
		u -= float(w["fairness"]) * 10.0 * (_gap(lv_b, sid, d) - _gap(lv_a, sid, d))
	return u


static func _gap(lv: Dictionary, sid: String, d: SimData) -> float:
	var others := 0.0
	var n := 0
	for s in d.sectors:
		if s["id"] != sid:
			others += effective_rate(lv, s["id"])
			n += 1
	return effective_rate(lv, sid) - (others / n if n > 0 else 0.0)


## Full evaluation of a board. Returns {utility, bonus, total, before, after, levers}.
static func evaluate(actor: Dictionary, gives: Dictionary, asks: Array, econ: Dictionary, levers: Dictionary,
		floors: Dictionary, trust_: float, d: SimData) -> Dictionary:
	var days := int(d.config["meeting"]["preview_days"])
	var lv := levers_with(levers, gives, d)
	var fl := floors_with(floors, econ, actor, asks, d)
	var before := Economy.preview(econ, d, levers, floors, days)
	var after := Economy.preview(econ, d, lv, fl, days)
	var u := interest_score(actor, before, after, levers, lv, d)
	for gid in gives:
		var g: Dictionary = d.offers["gives"].get(gid, {})
		if g.get("lever") == "promise" and int(gives[gid]) > 0:
			u += float(g["value"])
	for aid in asks:
		var ak: Dictionary = d.offers["asks"].get(aid, {})
		u -= float(ak.get("cost", 0.0))
	var bonus := float(d.config["meeting"]["trust_bonus"]) * trust_
	return {"utility": u, "bonus": bonus, "total": u + bonus, "before": before, "after": after, "levers": lv, "floors": fl}


## accept / counter / refuse, and for a counter the one change that would close the gap.
static func respond(actor: Dictionary, gives: Dictionary, asks: Array, econ: Dictionary, levers: Dictionary,
		floors: Dictionary, trust_: float, d: SimData) -> Dictionary:
	var ev := evaluate(actor, gives, asks, econ, levers, floors, trust_, d)
	var total: float = ev["total"]
	if total >= 0.0:
		ev["answer"] = "accept"
		return ev
	if total < -float(d.config["meeting"]["counter_gap"]):
		ev["answer"] = "refuse"
		return ev
	# search the single cheapest change that closes the gap
	var best := {}
	var best_total := INF
	for gid in actor.get("gives", []):
		var g2 := gives.duplicate()
		g2[gid] = int(g2.get(gid, 0)) + 1
		if d.offers["gives"][gid]["lever"] == "promise" and int(g2[gid]) > 1:
			continue
		if levers_with(levers, g2, d).hash() == levers_with(levers, gives, d).hash() and d.offers["gives"][gid]["lever"] != "promise":
			continue
		var t := float(evaluate(actor, g2, asks, econ, levers, floors, trust_, d)["total"])
		if t >= 0.0 and t < best_total:
			best_total = t
			best = {"type": "give", "id": gid}
	for aid in asks:
		var a2 := asks.duplicate()
		a2.erase(aid)
		var t := float(evaluate(actor, gives, a2, econ, levers, floors, trust_, d)["total"])
		if t >= 0.0 and t < best_total:
			best_total = t
			best = {"type": "drop", "id": aid}
	if best.is_empty():
		ev["answer"] = "refuse"
	else:
		ev["answer"] = "counter"
		ev["counter"] = best
	return ev
