extends SceneTree
## Headless checks of the simulation core:
##   godot --headless --path . -s res://tests/sim_tests.gd
## Baseline targets from the Level 1 spec, a stable 28-day run, trust decay, meeting answers,
## and a save on day 15 that continues to the same result.

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		fails += 1


func near(v: float, target: float, tol: float, what: String) -> void:
	check(absf(v - target) <= tol, "%s = %.2f (want %.2f +- %.2f)" % [what, v, target, tol])


func _initialize() -> void:
	var d := SimData.load_level()
	var b: Dictionary = d.baseline
	print("baseline")
	near(b["sectors"]["industry"]["q"], 56, 1, "industry q")
	near(b["sectors"]["industry"]["p"], 144, 1.5, "industry price")
	near(b["sectors"]["industry"]["profit"], 2240, 40, "industry profit")
	near(b["sectors"]["industry"]["jobs"], 112, 2, "industry jobs")
	near(b["sectors"]["retail"]["q"], 43, 1, "retail q")
	near(b["sectors"]["retail"]["profit"], 890, 40, "retail profit")
	near(b["sectors"]["construction"]["q"], 40, 0.01, "construction q (permit cap)")
	near(b["sectors"]["construction"]["profit"], 1160, 40, "construction profit")
	near(b["employment"], 0.86, 0.01, "employment")
	near(b["tax"], 580, 10, "tax revenue")

	print("28 days, no input")
	var s := Sim.create(7, d)
	var ok := true
	var mins := [100.0, 100.0]
	var maxs := [0.0, 0.0]
	while s.state["phase"] == "day" and s.day() < 28:
		for a in s.state["appointments"]:
			s.decline(a["id"])
		s.end_day()
		var ind: Dictionary = s.state["ind"]
		for k in ["employment", "price_index", "service", "budget"]:
			if is_nan(float(ind[k])) or is_inf(float(ind[k])):
				ok = false
		var ap := float(s.state["approval"])
		mins[0] = minf(mins[0], ap)
		maxs[0] = maxf(maxs[0], ap)
	check(ok, "no NaN or inf")
	check(mins[0] > 30.0 and maxs[0] < 70.0, "approval bounded (%.1f..%.1f)" % [mins[0], maxs[0]])
	s.advance(720 - s.minute())
	check(s.state["phase"] in ["won", "lost"], "election resolves: %s (vote %.1f)" % [s.state["phase"], float(s.state["result"].get("vote", 0))])
	print("    approval path: ", s.state["history"].map(func(h): return snappedf(float(h["approval"]), 0.1)))

	print("trust")
	var led := []
	Ledger.add(led, "ceo", 1, -0.5, "test")
	var t1 := Ledger.trust(led, "ceo", 1, d.config)
	var t2 := Ledger.trust(led, "ceo", 15, d.config)
	check(t1 < 0.0 and t2 > t1 and t2 < 0.0, "trust recovers with time (%.2f -> %.2f)" % [t1, t2])
	Ledger.add(led, "ceo", 15, 0.4, "deal")
	check(Ledger.trust(led, "ceo", 15, d.config) > 0.0, "a good decision turns trust round")

	print("meetings")
	var m := Sim.create(3, d)
	var ceo: Dictionary = d.actor["ceo"]
	var r1 := Meetings.respond(ceo, {"tax_industry": 1}, ["jobs"], m.state["econ"], m.state["levers"], {}, 0.0, d)
	check(r1["answer"] == "accept", "CEO accepts a tax cut for a jobs pledge (%.1f)" % r1["total"])
	var r2 := Meetings.respond(ceo, {}, ["jobs", "statement"], m.state["econ"], m.state["levers"], {}, 0.0, d)
	check(r2["answer"] != "accept", "CEO does not give for nothing (%s %.1f)" % [r2["answer"], r2["total"]])
	var r3 := Meetings.respond(ceo, {"tax_industry": -2}, [], m.state["econ"], m.state["levers"], {}, 0.0, d)
	check(r3["answer"] == "refuse", "CEO refuses a tax hike (%.1f)" % r3["total"])
	var r4 := Meetings.respond(ceo, {"permit": 1}, ["jobs", "restraint"], m.state["econ"], m.state["levers"], {}, 0.0, d)
	print("    permit+1 for jobs+restraint: %s %.1f %s" % [r4["answer"], r4["total"], r4.get("counter", "")])
	var lob: Dictionary = d.actor["lobby"]
	var r5 := Meetings.respond(lob, {"promise_tax_retail": 1}, ["restraint"], m.state["econ"], m.state["levers"], {}, 0.0, d)
	print("    lobby promise for restraint: %s %.1f" % [r5["answer"], r5["total"]])
	var com: Dictionary = d.actor["commissioner"]
	var r6 := Meetings.respond(com, {"service": 1}, [], m.state["econ"], m.state["levers"], {}, 0.0, d)
	var r7 := Meetings.respond(com, {"service": -1}, ["statement"], m.state["econ"], m.state["levers"], {}, 0.0, d)
	print("    commissioner service+1: %s %.1f / service-1 for statement: %s %.1f" % [r6["answer"], r6["total"], r7["answer"], r7["total"]])
	# a deal changes the economy and writes the ledger
	m.end_day()
	var ap: Dictionary = {}
	for a in m.state["appointments"]:
		if a["actor"] == "ceo":
			ap = a
	check(not ap.is_empty(), "day 2 has the CEO visit")
	m.arrive(ap["id"])
	var lv0 := float(m.levers()["tax"]["industry"])
	var res := m.propose(ap["id"], {"tax_industry": 1}, ["jobs"])
	check(res["answer"] == "accept" and float(m.levers()["tax"]["industry"]) < lv0, "deal lowers the industry tax")
	check(m.trust("ceo") > 0.0, "CEO trust up after the deal (%.2f)" % m.trust("ceo"))
	check(m.trust("lobby") < 0.0, "lobby trust down after a favour for industry (%.2f)" % m.trust("lobby"))
	m.end_day()
	var tags: Array = m.state["paper"].map(func(p): return p["tag"])
	check("deal" in tags, "day 3 paper reports the deal %s" % [tags])

	print("save on day 15 continues to the same result")
	var a1 := Sim.create(11, d)
	while a1.day() < 15:
		a1.end_day()
	var saved := a1.to_json()
	while a1.day() < 28:
		a1.end_day()
	a1.advance(720 - a1.minute())
	var a2 := Sim.new()
	a2.data = d
	a2.from_json(saved)
	while a2.day() < 28:
		a2.end_day()
	a2.advance(720 - a2.minute())
	check(is_equal_approx(float(a1.state["result"]["vote"]), float(a2.state["result"]["vote"])), "same vote (%.3f / %.3f)" % [a1.state["result"]["vote"], a2.state["result"]["vote"]])

	print("an active mayor")
	var g := Sim.create(5, d)
	while g.day() < 28:
		if g.day() == 1:
			var lv := g.levers().duplicate(true)
			lv["service"] = 1.25
			g.sign_decree(lv)
		for a in g.state["appointments"]:
			if a["kind"] == "review" or not d.actor[a["actor"]].get("trades", false):
				continue
			g.arrive(a["id"])
			var op: Dictionary = a["open"]
			var r := g.propose(a["id"], op.get("gives", {}), op.get("asks", []))
			if r["answer"] == "counter":
				var gv: Dictionary = op.get("gives", {}).duplicate()
				var ak: Array = op.get("asks", []).duplicate()
				if r["counter"]["type"] == "give":
					gv[r["counter"]["id"]] = int(gv.get(r["counter"]["id"], 0)) + 1
				else:
					ak.erase(r["counter"]["id"])
				r = g.propose(a["id"], gv, ak)
			g.end_meeting(a["id"])
		g.end_day()
	g.advance(720 - g.minute())
	print("    approval path: ", g.state["history"].map(func(h): return snappedf(float(h["approval"]), 0.1)))
	print("    budget path: ", g.state["history"].map(func(h): return roundi(float(h["budget"]))))
	print("    levers ", g.levers(), " trust ceo %.2f lobby %.2f comm %.2f" % [g.trust("ceo"), g.trust("lobby"), g.trust("commissioner")])
	check(g.state["phase"] in ["won", "lost"], "active mayor: %s (vote %.1f)" % [g.state["phase"], float(g.state["result"].get("vote", 0))])

	print("FAILURES: %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)
