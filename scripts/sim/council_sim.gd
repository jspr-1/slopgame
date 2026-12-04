class_name CouncilSim
extends RefCounted
## Host-only: business strategies, NPC managers, the advisor council, village goals,
## the daily newspaper with its events, villagers' chatter, and the hands-on jobs
## (carrying crates, helping out, cutting ribbons). Clients only see public().

var sim: Simulation
var stage := 0
var goals_done := {}
var candidates: Array = []
var advisors := {}
var chatter := {}
var stories_today: Array = []                # today's stories for the paper: {w, icon, text}
var paper := {}
var paper_seq := 0
var decision := {}
var event_hour := 12
var event_today := false
var farm_boost := 1.0
var farm_boost_until := 0.0
var help_today := {}
var moved_in := 0
var moved_out := 0
var _last_paper_idx := -1.0
var _last_paper_treasury := 0.0
var _last_paper_pop := 0
var _noted := {}
var _next_cand := 1
var _next_dec := 1


func _init(s: Simulation) -> void:
	sim = s


func setup() -> void:
	_new_candidates()
	_last_paper_idx = _price_index()
	_last_paper_treasury = sim.treasury
	_last_paper_pop = sim.villagers.size()
	event_hour = sim.rng.randi_range(9, 17)
	for b in sim.biz.values():
		if b["type"] in Council.HAS_STRATEGY:
			b["strategy"] = "balanced"
			b["strategy_by"] = ""
	_refresh_advisors()


# ---------------------------------------------------------------- clock

func hour_tick(h: int) -> void:
	if h == 8:
		for b in sim.biz.values():
			if b.has("manager"):
				_run_manager(b)
	if h == event_hour and not event_today:
		event_today = true
		_daily_event()
	if h == Council.PAPER_HOUR:
		_publish_paper()
	if sim.minutes > farm_boost_until:
		farm_boost = 1.0
	_ribbons_auto_open()
	_check_goals()
	_refresh_chatter()
	_refresh_advisors()


func day_tick() -> void:
	for b in sim.biz.values():
		if b.has("manager"):
			var w: float = b["manager"]["wage"]
			b["cash"] -= w
			b["costs_today"] += w
	if sim.day() % 2 == 0 or candidates.size() < 2:
		_new_candidates()
	help_today = {}
	event_today = false
	event_hour = sim.rng.randi_range(9, 17)
	if not decision.is_empty() and sim.minutes > decision["until"]:
		decision = {}


# ---------------------------------------------------------------- stories for the paper

func note(text: String, icon := "", weight := 1, key := "") -> void:
	if key != "":
		if _noted.has(key):
			for e in stories_today:
				if e.get("key", "") == key:
					e["text"] = text
					e["w"] = maxi(e["w"], weight)
			return
		_noted[key] = true
	stories_today.append({"w": weight, "icon": icon, "text": text, "key": key})


func _price_index() -> float:
	var st: Dictionary = sim.biz["store"]
	var idx := 0.0
	for g in Simulation.FOOD:
		idx += st["prices"][g] / Simulation.BASE[g]
	return idx / Simulation.FOOD.size()


func _publish_paper() -> void:
	var idx := _price_index()
	var dp := (idx / maxf(0.01, _last_paper_idx) - 1.0) * 100.0
	var dt := sim.treasury - _last_paper_treasury
	var stories := stories_today.duplicate()
	if absf(dp) >= 4.0:
		stories.append({"w": 3 + int(absf(dp) / 8.0), "icon": "cart", "text": "Grocery prices %s %d%%" % ["up" if dp > 0 else "down", roundi(absf(dp))]})
	if moved_in > 0:
		stories.append({"w": 2 + moved_in, "icon": "house", "text": "%d moved in" % moved_in if moved_in > 1 else "A newcomer moved in"})
	if moved_out > 0:
		stories.append({"w": 3 + moved_out, "icon": "warn", "text": "%d left the village" % moved_out if moved_out > 1 else "A family left the village"})
	stories.sort_custom(func(a, b): return a["w"] > b["w"])
	var lead: Dictionary = stories[0] if not stories.is_empty() else {"icon": "sun", "text": "A quiet day in the village"}
	var rest := []
	for i in range(1, mini(stories.size(), 4)):
		rest.append({"icon": stories[i]["icon"], "text": stories[i]["text"]})
	paper_seq += 1
	paper = {
		"n": paper_seq, "day": sim.day(), "lead": {"icon": lead["icon"], "text": lead["text"]}, "stories": rest,
		"numbers": [
			{"icon": "cart", "v": "%+d%%" % roundi(dp), "good": dp <= 0.5},
			{"icon": "people", "v": "%+d" % (sim.villagers.size() - _last_paper_pop), "good": sim.villagers.size() >= _last_paper_pop},
			{"icon": "coin", "v": ("+" if dt >= 0 else "-") + UITheme.money(absf(dt)), "good": dt >= 0},
			{"icon": "smile", "v": "%d%%" % roundi(sim.avg_happiness() * 100), "good": sim.avg_happiness() >= 0.55},
		],
		"decision": decision.duplicate(true),
		"stage": stage,
	}
	_last_paper_idx = idx
	_last_paper_treasury = sim.treasury
	_last_paper_pop = sim.villagers.size()
	moved_in = 0
	moved_out = 0
	stories_today = []
	_noted = {}
	sim.add_event("The Village Times is out  [N]", "paper")


# ---------------------------------------------------------------- daily events

func _daily_event() -> void:
	var drama: bool = sim.day() >= 2 and sim.rng.randf() < 0.15 and decision.is_empty()
	var pool: Array = Council.DRAMA_EVENTS if drama else Council.CALM_EVENTS
	var ev: Dictionary = pool[sim.rng.randi() % pool.size()]
	match ev["id"]:
		"fair", "football", "cat", "birthday", "sunny", "rain", "bakesale", "market":
			for v in sim.villagers:
				v["happy"] = minf(1.0, v["happy"] + (0.05 if ev["id"] == "fair" else 0.02))
			if ev["id"] == "fair":
				sim.treasury -= 60.0
				sim.budget_today["subsidies"] += 60.0
		"family":
			var free := sim.capacity() - sim.villagers.size()
			if free >= 2:
				sim.add_newcomer()
			else:
				note("A family wanted to move in: no homes", "house", 5)
				return
		"harvest_good":
			farm_boost = 1.35
			farm_boost_until = sim.minutes + 24.0 * 60.0
		"harvest_bad":
			farm_boost = 0.4
			farm_boost_until = sim.minutes + 48.0 * 60.0
			_ask("harvest_bad", ev["text"], [
				{"label": "Import", "icon": "truck", "cost": 0},
				{"label": "Subsidize", "icon": "coin", "cost": 400},
				{"label": "Wait", "icon": "clock", "cost": 0}])
		"fire":
			var pls: Array = sim.infra.plants()
			if pls.is_empty():
				_daily_event_calm()
				return
			var b: Dictionary = pls[sim.rng.randi() % pls.size()]
			var part: Dictionary = b["plant"]["parts"][sim.rng.randi() % b["plant"]["parts"].size()]
			part["cond"] = maxf(0.0, part["cond"] - 0.5)
			_ask("fire", "Small fire at the %s" % b["name"], [
				{"label": "Repair", "icon": "wrench", "cost": 300},
				{"label": "By hand", "icon": "hand", "cost": 0}], {"lot": b["id"]})
			note("Small fire at the %s" % b["name"], "warn", 7)
			sim.add_event("Fire at the %s!" % b["name"], "warn")
			return
		"storm":
			for v in sim.villagers:
				v["happy"] = maxf(0.0, v["happy"] - 0.04)
			_ask("storm", ev["text"], [
				{"label": "Repair", "icon": "wrench", "cost": 250},
				{"label": "Leave it", "icon": "clock", "cost": 0}])
	note(ev["text"], ev["icon"], 6 if drama else 3)
	sim.add_event(ev["text"], ev["icon"])


func _daily_event_calm() -> void:
	var ev: Dictionary = Council.CALM_EVENTS[0]
	for v in sim.villagers:
		v["happy"] = minf(1.0, v["happy"] + 0.03)
	note(ev["text"], ev["icon"], 3)
	sim.add_event(ev["text"], ev["icon"])


func _ask(kind: String, text: String, opts: Array, extra := {}) -> void:
	decision = {"id": _next_dec, "kind": kind, "text": text, "opts": opts, "until": sim.minutes + 36.0 * 60.0}
	decision.merge(extra)
	_next_dec += 1


func _decide(a: Dictionary, who: String) -> void:
	if decision.is_empty() or int(a.get("id", -1)) != decision["id"]:
		return
	var i := int(a.get("opt", -1))
	if i < 0 or i >= decision["opts"].size():
		return
	var opt: Dictionary = decision["opts"][i]
	var cost: float = opt.get("cost", 0)
	if cost > sim.treasury:
		sim.add_event("Not enough money", "coin")
		return
	sim.treasury -= cost
	sim.budget_today["subsidies"] += cost
	match decision["kind"]:
		"harvest_bad":
			if i == 0:
				var src := sim.region.best_source("vegetables", 30.0)
				var err := sim.region.order_import("warehouse", {"vegetables": 30.0}, src, who) if src != "" else "no seller"
				note("%s imports vegetables after the bad harvest" % who, "truck", 5)
				if err != "":
					sim.add_event(err, "warn")
			elif i == 1:
				sim.biz["farm"]["cash"] += cost
				sim.biz["farm"]["revenue_today"] += cost
				farm_boost = 0.85
				note("Town subsidizes Greenfield Farm", "coin", 5)
			else:
				note("Mayors wait out the bad harvest", "clock", 3)
		"fire":
			if i == 0 and sim.biz.has(decision.get("lot", "")):
				for p in sim.biz[decision["lot"]]["plant"]["parts"]:
					p["cond"] = maxf(p["cond"], 0.8)
				sim.biz[decision["lot"]]["plant"]["broken"] = false
				note("Fire damage repaired quickly", "wrench", 4)
		"storm":
			if i == 0:
				for v in sim.villagers:
					v["happy"] = minf(1.0, v["happy"] + 0.05)
				note("Fountain fixed after the storm", "wrench", 4)
	sim.add_event("%s: %s" % [who, opt["label"]], opt.get("icon", ""))
	decision = {}


# ---------------------------------------------------------------- goals and growth

func _goal_met(id: String) -> bool:
	match id:
		"bakery":
			return _has_open("bakery")
		"greens":
			return _has_open("greenhouse")
		"house":
			for l in sim.lots:
				if l["kind"] == "house" and not l.get("ribbon", false):
					return true
			return false
		"pop40":
			return sim.villagers.size() >= 40
		"pop80":
			return sim.villagers.size() >= 80
		"pop150":
			return sim.villagers.size() >= 150
		"happy60":
			return sim.avg_happiness() >= 0.6
		"happy70":
			return sim.avg_happiness() >= 0.7
		"internet":
			for pc in sim.infra.parcels.values():
				if pc["zone"] == "residential" and pc["hook"]["internet"] and pc["served"]["internet"] > 0.9:
					return true
			return false
		"plant":
			for b in sim.infra.plants():
				if b["plant"]["given"] > 0.0:
					return true
			return false
		"trade":
			return not sim.region.standing.is_empty() or not sim.region.hub_biz().is_empty()
		"treasury20k":
			return sim.treasury >= 20000.0
	return false


func _has_open(type: String) -> bool:
	for b in sim.biz.values():
		if b["type"] == type and not _ribbon(b["id"]):
			return true
	return false


func _ribbon(id: String) -> bool:
	for l in sim.lots:
		if l["id"] == id:
			return l.get("ribbon", false)
	return false


func current_goals() -> Array:
	if stage >= Council.STAGE_GOALS.size():
		return []
	return Council.STAGE_GOALS[stage]


func _check_goals() -> void:
	var gs := current_goals()
	if gs.is_empty():
		return
	var all := true
	for id in gs:
		var met := _goal_met(id)
		if met and not goals_done.get(id, false):
			goals_done[id] = true
			note("Wish come true: " + Council.GOALS[id]["text"].trim_suffix("!"), Council.GOALS[id]["icon"], 5)
			sim.add_event("Goal: " + Council.GOALS[id]["text"], "check")
		if not goals_done.get(id, false):
			all = false
	if all:
		stage += 1
		var grant := Council.STAGE_GRANT * stage
		sim.treasury += grant
		sim.budget_today["grants"] += grant
		note("We are a %s now!" % Council.stage_name(stage), "star", 9)
		sim.add_event("%s!  +%s" % [Council.stage_name(stage), UITheme.money(grant)], "star")


func unlocked(kind: String) -> bool:
	if kind == "transport_hub":
		return stage >= 1
	return true


# ---------------------------------------------------------------- strategies and managers

func set_strategy(b: Dictionary, s: String, by := "mayor") -> void:
	b["strategy"] = s
	b["strategy_by"] = by
	match b["type"]:
		"store", "warehouse":
			var base: Dictionary = Council.BASE_TARGETS[b["type"]]
			var k: float = Council.STORE_TARGETS[s] * (_trait_targets(b))
			for g in b["targets"]:
				b["targets"][g] = roundf(base.get(g, 30.0) * k)
			if b["type"] == "warehouse":
				b["markup"] = Council.DEPOT_MARKUP[s]
			b["auto_price"] = true
		"hub":
			b["rate"] = Council.HUB_RATE[s]


func _trait_targets(b: Dictionary) -> float:
	if not b.has("manager"):
		return 1.0
	return {"careful": 0.9, "greedy": 0.9, "ambitious": 1.2, "friendly": 1.0}[b["manager"]["trait"]]


## Price bias a manager adds on top of the strategy.
func price_bias(b: Dictionary) -> float:
	if not b.has("manager"):
		return 1.0
	return {"careful": 1.0, "greedy": 1.08, "ambitious": 0.97, "friendly": 0.96}[b["manager"]["trait"]]


func produce_mult(b: Dictionary) -> float:
	var m: float = Council.PRODUCE_MULT.get(Council.strategy_of(b), 1.0)
	if b["type"] == "farm":
		m *= farm_boost
	if b.has("manager"):
		m *= b["manager"]["skill"]
	return m


func sale_mult(b: Dictionary) -> float:
	return Council.PRODUCE_PRICE.get(Council.strategy_of(b), 1.0)


func _new_candidates() -> void:
	candidates = []
	for i in 3:
		var t: String = Council.TRAITS[sim.rng.randi() % Council.TRAITS.size()]
		var ask := roundf(sim.rng.randf_range(22.0, 34.0) + {"careful": 4.0, "greedy": 10.0, "ambitious": 6.0, "friendly": 0.0}[t])
		candidates.append({"id": _next_cand, "name": Council.MANAGER_NAMES[sim.rng.randi() % Council.MANAGER_NAMES.size()], "trait": t,
			"ask": ask, "skill": snappedf(sim.rng.randf_range(0.95, 1.15), 0.01)})
		_next_cand += 1


func _run_manager(b: Dictionary) -> void:
	if b.get("touched_day", -1) == sim.day():
		return
	var m: Dictionary = b["manager"]
	var t: String = m["trait"]
	if b.get("strategy_by", "") != "mayor" and b["type"] in Council.HAS_STRATEGY:
		set_strategy(b, {"careful": "balanced", "greedy": "premium", "ambitious": "cheap", "friendly": "cheap"}[t], "manager")
	var profit: float = b["profit_yday"]
	var cash: float = b["cash"]
	var cap: int = {"careful": 6, "greedy": 5, "ambitious": 8, "friendly": 6}[t]
	if b["type"] != "hub" and not b.has("plant"):
		if (profit < 0.0 and cash < {"careful": 800.0, "greedy": 600.0, "ambitious": 150.0, "friendly": 300.0}[t]) and b["jobs"] > 1:
			b["jobs"] -= 1
		elif cash > {"careful": 900.0, "greedy": 1400.0, "ambitious": 300.0, "friendly": 700.0}[t] and profit >= 0.0 and b["jobs"] < cap:
			b["jobs"] += 1
	var wage_goal: float = {"careful": 30.0, "greedy": 25.0, "ambitious": 32.0, "friendly": 36.0}[t]
	b["wage"] = roundf(lerpf(b["wage"], wage_goal, 0.5))
	if b.has("plant"):
		var pl: Dictionary = b["plant"]
		var info: Dictionary = Infra.PLANTS[b["type"]]
		pl["maint"] = {"careful": 2, "greedy": 0, "ambitious": 1, "friendly": 1}[t]
		if info["feed_rate"] > 0.0 and pl["pile"] < 20.0:
			sim.infra._order_feed(b, "")
		if pl["spares"] < 1 and b["cash"] > Infra.SPARE_PRICE + 100.0:
			b["cash"] -= Infra.SPARE_PRICE
			b["costs_today"] += Infra.SPARE_PRICE
			pl["spares"] += 1
		if t == "ambitious" and pl["upgrades"] < 3 and b["cash"] > Infra.UPGRADE_PRICE * 2.0:
			b["cash"] -= Infra.UPGRADE_PRICE
			b["costs_today"] += Infra.UPGRADE_PRICE
			pl["upgrades"] += 1
			note("%s upgrades the %s" % [m["name"], b["name"]], "bolt", 3)
	sim._assign_jobs()


# ---------------------------------------------------------------- hands-on jobs

func _crate_take(me: String, who: String) -> void:
	var carry: Dictionary = sim.infra.carry
	if carry.has(me):
		return
	var st: Dictionary = sim.biz["store"]
	var wh: Dictionary = sim.biz["warehouse"]
	var best := ""
	var best_need := -1.0
	for g in Simulation.RETAIL:
		if wh["stock"].get(g, 0.0) < 3.0:
			continue
		var need: float = 1.0 - (st["stock"][g] + st["pending"].get(g, 0.0)) / maxf(1.0, st["targets"][g])
		if need > best_need:
			best_need = need
			best = g
	if best == "":
		sim.add_event("Depot is empty", "warn")
		return
	var q := minf(10.0, floorf(wh["stock"][best]))
	wh["stock"][best] -= q
	carry[me] = {"item": "crate", "good": best, "q": q, "lot": "warehouse", "what": Region.good_name(best).to_lower()}


func _crate_put(me: String, who: String) -> void:
	var carry: Dictionary = sim.infra.carry
	if not carry.has(me) or carry[me]["item"] != "crate":
		return
	var c: Dictionary = carry[me]
	carry.erase(me)
	var st: Dictionary = sim.biz["store"]
	var wh: Dictionary = sim.biz["warehouse"]
	var g: String = c["good"]
	var q: float = c["q"]
	var p := sim.depot_sell_price(g)
	var pay := minf(q * p, maxf(0.0, st["cash"]))
	st["cash"] -= pay
	st["costs_today"] += pay
	wh["cash"] += pay
	wh["revenue_today"] += pay
	sim._inc(wh["sold_today"], g, q)
	sim._update_cost(st, g, q, p)
	st["stock"][g] += q
	note("%s restocks the grocery by hand" % who, "crate", 3, "crate:" + who)


func _help(b: Dictionary, who: String) -> void:
	if not b["type"] in ["farm", "greenhouse", "bakery"]:
		return
	var n: int = help_today.get(b["id"], 0)
	if n >= 400:
		return
	help_today[b["id"]] = n + 1
	match b["type"]:
		"farm":
			sim._add_output(b, "vegetables", 0.05)
			sim._add_output(b, "wheat", 0.05)
		"greenhouse":
			sim._add_output(b, "vegetables", 0.08)
		"bakery":
			if b["stock"].get("wheat", 0.0) >= 0.07:
				b["stock"]["wheat"] -= 0.07
				sim._add_output(b, "bread", 0.1)
	if n == 20:
		note("%s lends a hand at the %s" % [who, b["name"]], "hand", 3, "help:" + b["id"])


func cut_ribbon(lot_id: String, who: String) -> void:
	for l in sim.lots:
		if l["id"] == lot_id and l.get("ribbon", false):
			l["ribbon"] = false
			for v in sim.villagers:
				v["happy"] = minf(1.0, v["happy"] + 0.04)
			var nm := Infra.kind_name(l["kind"])
			note("%s cuts the ribbon: new %s open" % [who, nm.to_lower()], "scissors", 6)
			sim.add_event("%s open!" % nm, "scissors")
			sim._assign_jobs()


func _ribbons_auto_open() -> void:
	for l in sim.lots:
		if l.get("ribbon", false) and sim.minutes - l.get("ribbon_at", sim.minutes) > 8.0 * 60.0:
			l["ribbon"] = false
			note("New %s opens quietly" % Infra.kind_name(l["kind"]).to_lower(), "house", 2)
			sim._assign_jobs()


# ---------------------------------------------------------------- what villagers say

func _refresh_chatter() -> void:
	chatter = {}
	var pool := sim.villagers.filter(func(v): return not v["leaving"] and v.get("body", false) and (v["loc"] == "" or v["loc"] == "park" or v["loc"] == "store"))
	pool.shuffle()
	for v in pool.slice(0, 6):
		chatter[v["id"]] = _line_for(v)


func _line_for(v: Dictionary) -> String:
	var st: Dictionary = sim.biz["store"]
	var lines := []
	if v.has("out"):
		if v["out"].get("water", 0) > 0:
			lines.append("No water again!")
		if v["out"].get("power", 0) > 0:
			lines.append("Power's out. Again.")
	var working_age: bool = v["age"] >= People.ADULT and v["age"] < People.RETIRE and v.get("owns", "") == ""
	if v["job"] == "" and working_age:
		lines.append("Still no job...")
	if v["age"] < People.ADULT and v["age"] >= People.SCHOOL_FROM and not sim.people.has_school():
		lines.append("No school here...")
	if working_age and not sim.people.dependents(v).is_empty() and not sim.people.has_school():
		lines.append("My kids need a school")
	if v["job"] != "" and v.get("rank", 0) >= 2:
		lines.append("Got promoted again!")
	if v["food"] < 1.0:
		lines.append("I'm so hungry")
	var worst := ""
	var worst_r := 1.2
	for g in Simulation.RETAIL:
		var r: float = st["prices"][g] / Simulation.BASE[g]
		if r > worst_r:
			worst_r = r
			worst = g
	if worst != "":
		lines.append("%s is so expensive lately" % Region.good_name(worst))
	for g in Simulation.RETAIL:
		if st["stockouts_today"].get(g, 0.0) >= 3.0:
			lines.append("%s sold out again?!" % Region.good_name(g))
	if sim.taxes["income"] > 0.14:
		lines.append("Taxes eat my wage")
	if not lines.is_empty() and v["happy"] < 0.55:
		return lines[sim.rng.randi() % lines.size()]
	var gs := current_goals()
	if not gs.is_empty() and sim.rng.randf() < 0.35:
		for id in gs:
			if not goals_done.get(id, false) and not id.begins_with("pop") and not id.begins_with("happy") and not id.begins_with("treasury"):
				return Council.GOALS[id]["text"]
	if v["happy"] > 0.68:
		var good := ["Lovely village!", "Nice day, isn't it?", "Love it here"]
		if Council.strategy_of(st) == "cheap":
			good.append("Great prices at the grocery")
		if _has_open("bakery"):
			good.append("Fresh bread, finally")
		return good[sim.rng.randi() % good.size()]
	if not lines.is_empty():
		return lines[sim.rng.randi() % lines.size()]
	return ["Busy day", "Seen the paper?", "Morning!", "Off to the shops"][sim.rng.randi() % 4]


# ---------------------------------------------------------------- the advisor council

func _issue(icon: String, text: String, sev: int, acts := []) -> Dictionary:
	return {"icon": icon, "text": text, "sev": sev, "acts": acts}


func _act(label: String, icon: String, a: Dictionary, stamp := false) -> Dictionary:
	return {"label": label, "icon": icon, "a": a, "stamp": stamp}


func _refresh_advisors() -> void:
	advisors = {"econ": {"issues": _econ_issues()}, "infra": {"issues": _infra_issues()}, "people": {"issues": _people_issues()}}


func _top(list: Array) -> Array:
	list.sort_custom(func(a, b): return a["sev"] > b["sev"])
	return list.slice(0, 3)


func _econ_issues() -> Array:
	var out := []
	var st: Dictionary = sim.biz["store"]
	for g in Simulation.RETAIL:
		var r: float = st["prices"][g] / Simulation.BASE[g]
		if r > 1.25:
			var acts := []
			if st["mode"] != "npc" and Council.strategy_of(st) != "cheap":
				acts.append(_act("Cheap", "tag", {"type": "strategy", "biz": "store", "s": "cheap"}))
			if g == "bread" and not _has_open("bakery"):
				acts.append(_act("Bakery", "hammer", {"ui": "Build"}))
			acts.append(_act("Map", "map", {"ui": "map"}))
			out.append(_issue(g, "%s +%d%%" % [Region.good_name(g), roundi((r - 1.0) * 100)], 2 if r > 1.45 else 1, acts))
	if sim.treasury < 1500.0:
		out.append(_issue("coin", UITheme.money(sim.treasury), 2, [_act("Income tax +2%", "tax", {"type": "tax_set", "key": "income", "value": sim.taxes["income"] + 0.02})]))
	for b in sim.biz.values():
		if b["type"] == "office":
			continue
		if b["profit_yday"] < -20.0 and sim.day() > 1:
			var acts2 := [_act("$500", "coin", {"type": "fund", "biz": b["id"], "amount": 500})]
			if b["mode"] != "npc" and not b.has("manager"):
				acts2.append(_act("Manager", "person", {"ui": "Business:" + b["id"]}))
			out.append(_issue("down", "%s %s/d" % [b["name"], UITheme.money(b["profit_yday"])], 1, acts2))
		elif b["cash"] < 100.0 and b["mode"] != "npc":
			out.append(_issue("coin", "%s %s" % [b["name"], UITheme.money(b["cash"])], 1, [_act("$500", "coin", {"type": "fund", "biz": b["id"], "amount": 500})]))
	var jobless := sim.villagers.filter(func(v): return v["job"] == "" and v["age"] >= People.ADULT and v["age"] < People.RETIRE and v.get("owns", "") == "" and not v["leaving"]).size()
	if jobless >= 4:
		out.append(_issue("person", "%d jobless" % jobless, 1, [_act("+1 clerk", "person", {"type": "jobs", "biz": "office", "delta": 1})]))
	if out.is_empty():
		out.append(_issue("check", "Books look fine", 0))
	return _top(out)


func _infra_issues() -> Array:
	var out := []
	for u in Infra.UTILS:
		var ut: Dictionary = sim.infra.utils[u]
		var worst := 1.0
		for pc in sim.infra.parcels.values():
			if pc["hook"][u] and pc["demand"][u] > 0.0:
				worst = minf(worst, pc["served"][u])
		if worst < 0.95:
			var acts := []
			if not ut["import_on"]:
				acts.append(_act("Import", "truck", {"type": "util_import", "util": u, "on": true}))
			acts.append(_act("Plant", "hammer", {"ui": "Build"}))
			out.append(_issue("util:" + u, "%s -%d%%" % [Infra.UTIL_NAME[u], roundi((1.0 - worst) * 100)], 2, acts))
		elif ut["import_out"] > 0 and ut["import_on"]:
			out.append(_issue("util:" + u, "%s import cut %dh" % [Infra.UTIL_NAME[u], ut["import_out"]], 1))
	for b in sim.infra.plants():
		var pl: Dictionary = b["plant"]
		if pl["broken"]:
			out.append(_issue("wrench", "%s broken" % b["name"], 2, [_act("Spare", "wrench", {"type": "plant_buy_spare", "lot": b["id"]})]))
		else:
			for p in pl["parts"]:
				if p["cond"] < 0.3:
					out.append(_issue("wrench", "%s %d%%" % [p["name"], int(p["cond"] * 100)], 1, [_act("Spare", "wrench", {"type": "plant_buy_spare", "lot": b["id"]})]))
					break
	for pc in sim.infra.parcels.values():
		if pc["zone"] == "residential" and not pc["hook"]["internet"] and current_goals().has("internet"):
			out.append(_issue("util:internet", pc["name"], 1, [_act("Crew $%d" % int(Infra.HOOKUP_CREW_COST), "hammer", {"type": "hookup", "parcel": pc["id"], "util": "internet", "mode": "crew"}, true),
				_act("By hand", "hand", {"type": "hookup", "parcel": pc["id"], "util": "internet", "mode": "hand"})]))
			break
	if sim.villagers.size() >= sim.capacity() - 1:
		out.append(_issue("house", "%d / %d homes" % [sim.villagers.size(), sim.capacity()], 1, [_act("House", "hammer", {"ui": "Build"})]))
	var late := 0
	for s in sim.region.ships:
		if s["status"] != "ok":
			late += 1
	if late > 0:
		out.append(_issue("truck", "%d late" % late, 1, [_act("Map", "map", {"ui": "map"})]))
	if out.is_empty():
		out.append(_issue("check", "All running", 0))
	return _top(out)


func _people_issues() -> Array:
	var out := []
	var h := sim.avg_happiness()
	if h < 0.5:
		out.append(_issue("frown", "Mood %d%%" % roundi(h * 100), 2 if h < 0.38 else 1))
	if sim.taxes["income"] > 0.13:
		out.append(_issue("tax", "Income tax %d%%" % roundi(sim.taxes["income"] * 100), 1, [_act("-2%", "down", {"type": "tax_set", "key": "income", "value": sim.taxes["income"] - 0.02})]))
	var hungry := sim.villagers.filter(func(v): return v["food"] <= 0.5).size()
	if hungry > 0:
		out.append(_issue("vegetables", "%d hungry" % hungry, 2, [_act("Restock", "crate", {"ui": "crate"})]))
	for id in current_goals():
		if not goals_done.get(id, false):
			var acts := []
			if id in ["bakery", "house", "greens", "plant"]:
				acts.append(_act("Build", "hammer", {"ui": "Build"}))
			elif id == "trade":
				acts.append(_act("Map", "map", {"ui": "map"}))
			out.append(_issue(Council.GOALS[id]["icon"], Council.GOALS[id]["text"], 0, acts))
	if not decision.is_empty():
		out.append(_issue("paper", decision["text"], 2, [_act("Paper", "paper", {"ui": "paper"})]))
	if out.is_empty():
		out.append(_issue("smile", "Everyone's content", 0))
	return _top(out)


# ---------------------------------------------------------------- actions

func apply_action(a: Dictionary, who: String, pid: int) -> bool:
	var b: Dictionary = sim.biz.get(a.get("biz", ""), {})
	var me := str(pid)
	match a.get("type", ""):
		"strategy":
			var s: String = a.get("s", "")
			if not b.is_empty() and b["mode"] != "npc" and s in Council.STRATEGIES and b["type"] in Council.HAS_STRATEGY:
				set_strategy(b, s)
				b["touched_day"] = sim.day()
				note("%s goes %s" % [b["name"], Council.STRATEGY_NAME[s].to_lower()], "tag", 3, "strat:" + b["id"])
				sim.add_event("%s: %s" % [b["name"], Council.STRATEGY_NAME[s]], "tag")
		"hire":
			if b.is_empty() or b["mode"] == "npc" or b.has("manager") or b["type"] == "office":
				return true
			for c in candidates:
				if c["id"] == int(a.get("cand", -1)):
					var offer: float = float(a.get("offer", c["ask"]))
					if Council.offer_mood(c, offer) < 0.0:
						sim.add_event("%s: no deal" % c["name"], "frown")
						return true
					b["manager"] = {"name": c["name"], "trait": c["trait"], "wage": roundf(offer), "skill": c["skill"]}
					candidates.erase(c)
					note("%s hires %s to run the %s" % [who, c["name"], b["name"]], "person", 4)
					sim.add_event("%s runs the %s" % [c["name"], b["name"]], "person")
					_run_manager(b)
					break
		"fire":
			if not b.is_empty() and b.has("manager"):
				note("%s leaves the %s" % [b["manager"]["name"], b["name"]], "person", 3)
				b.erase("manager")
		"decide":
			_decide(a, who)
		"crate_take":
			_crate_take(me, who)
		"crate_put":
			_crate_put(me, who)
		"help":
			if not b.is_empty():
				_help(b, who)
		"ribbon":
			cut_ribbon(a.get("lot", ""), who)
		_:
			return false
	sim.dirty = true
	return true


func public() -> Dictionary:
	var goals := []
	for id in current_goals():
		goals.append({"id": id, "icon": Council.GOALS[id]["icon"], "text": Council.GOALS[id]["text"], "done": goals_done.get(id, false)})
	var homes := {}
	var counts := {}
	for v in sim.villagers:
		homes[v["home"]] = homes.get(v["home"], 0.0) + v["happy"]
		counts[v["home"]] = counts.get(v["home"], 0) + 1
	for h in homes:
		homes[h] = snappedf(homes[h] / counts[h], 0.01)
	return {"council": {
		"stage": stage, "goals": goals, "advisors": advisors, "candidates": candidates, "paper": paper,
		"decision": decision, "chatter": chatter, "homes": homes, "farm_boost": farm_boost,
	}}
