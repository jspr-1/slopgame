class_name BuilderSim
extends RefCounted
## Host-only: the construction company. One company builds everything in town: buildings
## for the mayors and for NPC developers, roads, utility hookups and repairs. Projects wait
## in a queue until a crew is free, a truck drives the crew to the site, and the work goes
## through five stages. The only delay is materials: each stage needs its pallets on hand.

var sim: Simulation
var projects: Array = []
var _seq := 0


func _init(s: Simulation) -> void:
	sim = s


func make_company() -> Dictionary:
	var b := sim._new_biz(Builder.ID, "Village Builders", "construction", "mayor", 1500.0, 3, 30.0)
	b["stock"] = {"materials": 40.0}
	b["targets"] = {"materials": 60.0}
	b["tier"] = 0
	b["teams"] = []
	b["prio"] = "fifo"
	return b


func company() -> Dictionary:
	return sim.biz[Builder.ID]


func tier() -> Dictionary:
	return Builder.TIERS[int(company()["tier"])]


func price(build: String) -> float:
	var base: float = sim.BUILD_COSTS.get(build, 1500.0)
	if build == "road":
		base = Builder.ROAD_PRICE
	elif build == "hookup":
		base = Builder.HOOKUP_PRICE
	elif build == "repair":
		base = Builder.REPAIR_PRICE
	var b := company()
	var m: float = Builder.MARKUP.get(Council.strategy_of(b), 1.0)
	if b["mode"] == "npc":
		m *= 1.1
	return roundf(base * m / 10.0) * 10.0


## Game hours until a new project of this kind would be done, roughly (queue included).
func eta_hours(build: String) -> float:
	var w: float = Builder.work_of(build)[0]
	var waiting := 0.0
	for p in projects:
		waiting += p["hours"] * (1.0 - p["progress"])
	var sp: float = tier()["speed"] * _crew_factor(1)
	var per_day := float(Builder.WORK_TO - Builder.WORK_FROM)
	var work := (waiting / float(tier()["slots"]) + w) / maxf(0.2, sp)
	return work + floorf(work / per_day) * (24.0 - per_day)


func _crew_factor(active: int) -> float:
	var b := company()
	var crew: float = b["present"] if b["present"] > 0 else b["workers"] * 0.8
	return clampf(crew / (Builder.CREW_FULL * maxf(1, active)), 0.2, 1.6)


# ---------------------------------------------------------------- ordering

func _new_project(kind: String, key: String, build: String, label: String, client: String, pos: Vector3, paid: float) -> Dictionary:
	_seq += 1
	var wk := Builder.work_of(build)
	var p := {"id": _seq, "kind": kind, "key": key, "build": build, "label": label, "client": client,
		"pos": pos, "price": paid, "hours": wk[0], "mats": float(wk[1]), "mats_used": 0.0, "progress": 0.0,
		"state": "queued", "waiting": false, "spot": 0, "at": sim.minutes}
	projects.append(p)
	return p


## A building on a lot, for the town (paid from the treasury) or a developer (pays itself).
func order_lot(l: Dictionary, build: String, client: String, who := "") -> bool:
	var cost := price(build)
	if client == "town":
		if sim.treasury < cost:
			sim.add_event("Need %s" % UITheme.money(cost), "coin")
			return false
		sim.treasury -= cost
		sim.budget_today["building"] += cost
	_earn(cost)
	l["kind"] = "construction"
	l["build_kind"] = build
	l["start"] = sim.minutes
	l["progress"] = 0.0
	l["dev"] = client == "dev"
	l["queued"] = true
	l["stage"] = 0
	var p := _new_project("lot", l["id"], build, "%s %s" % [Infra.kind_name(build), l["id"]], client, sim.doors[l["id"]], cost)
	sim.add_event("%s  %s  ~%dh" % [Infra.kind_name(build), l["id"], roundi(eta_hours(build))], "hammer")
	if who != "":
		sim.council.note("%s orders a new %s" % [who, Infra.kind_name(build).to_lower()], "hammer", 4)
	_try_start()
	return p != null


## A road or a utility hookup, done by the company instead of by hand.
func order_infra(kind: String, key: String, label: String, pos: Vector3, who: String, share := 1.0) -> bool:
	for p in projects:
		if p["kind"] == kind and p["key"] == key:
			return false
	var cost := price(kind) * share
	if sim.treasury < cost:
		sim.add_event("Need %s" % UITheme.money(cost), "coin")
		return false
	sim.treasury -= cost
	sim.budget_today["building"] += cost
	_earn(cost)
	var p := _new_project(kind, key, kind, label, "town", pos, cost)
	p["hours"] *= share
	p["mats"] = ceilf(p["mats"] * share)
	sim.add_event("Crew: %s  ~%dh" % [label, roundi(eta_hours(kind) * share)], "hammer")
	_try_start()
	return true


## Fixing a broken or worn-out utility plant.
func order_repair(lot: String, who: String) -> bool:
	if not sim.biz.has(lot) or not sim.biz[lot].has("plant"):
		return false
	for p in projects:
		if p["kind"] == "repair" and p["key"] == lot:
			return false
	var cost := price("repair")
	var payer: Dictionary = sim.biz[lot]
	if payer["mode"] != "npc" and sim.treasury >= cost:
		sim.treasury -= cost
		sim.budget_today["building"] += cost
	elif payer["cash"] >= cost:
		payer["cash"] -= cost
		payer["costs_today"] += cost
	else:
		sim.add_event("Need %s" % UITheme.money(cost), "coin")
		return false
	_earn(cost)
	_new_project("repair", lot, "repair", "Repair %s" % payer["name"], "town" if payer["mode"] != "npc" else "dev", sim.doors[lot], cost)
	sim.add_event("Repair ordered: %s" % payer["name"], "wrench")
	if who != "":
		sim.council.note("%s sends builders to the %s" % [who, payer["name"]], "wrench", 3)
	_try_start()
	return true


func _earn(amount: float) -> void:
	var b := company()
	b["cash"] += amount
	b["revenue_today"] += amount


# ---------------------------------------------------------------- the queue

func active() -> Array:
	return projects.filter(func(p): return p["state"] != "queued")


func _queue_order() -> Array:
	var q := projects.filter(func(p): return p["state"] == "queued")
	var prio: String = company()["prio"]
	q.sort_custom(func(a, b):
		if prio != "fifo" and a["client"] != b["client"]:
			return a["client"] == prio
		return a["id"] < b["id"])
	return q


func _try_start() -> void:
	var slots: int = tier()["slots"]
	if company()["workers"] <= 0:
		return
	for p in _queue_order():
		if active().size() >= slots:
			break
		p["state"] = "travel"
		p["van"] = sim._spawn_truck(Builder.ID, _site(p), 4, {"materials": 1.0}, "crew", {"project": p["id"]})


## Where the crew parks: the lot's loading zone, or the spot on the road for road and utility jobs.
func _site(p: Dictionary):
	if p["kind"] in ["lot", "repair"] and sim.doors.has(String(p["key"])):
		return String(p["key"])
	return p["pos"]


func crew_arrived(id: int) -> void:
	for p in projects:
		if p["id"] == id and p["state"] == "travel":
			p["state"] = "active"
			if p["kind"] == "lot":
				for l in sim.lots:
					if l["id"] == p["key"]:
						l["queued"] = false
			sim.dirty = true


func hour_tick(h: int) -> void:
	var b := company()
	_order_materials()
	_try_start()
	if h < Builder.WORK_FROM or h >= Builder.WORK_TO:
		return
	var act := projects.filter(func(p): return p["state"] == "active")
	if act.is_empty():
		return
	var crew := _crew_factor(act.size())
	for p in act:
		var mult: float = tier()["speed"] * crew
		for t in b["teams"]:
			if p["kind"] in Builder.TEAMS[t]["kinds"]:
				mult *= Builder.TEAMS[t]["mult"]
		_advance(p, mult / maxf(0.5, p["hours"]))
	_finish_done()


## Moves a project forward, but never into a stage whose materials aren't on hand.
func _advance(p: Dictionary, amount: float) -> void:
	var b := company()
	var n := Builder.STAGES.size()
	var per_stage: float = p["mats"] / n
	while amount > 0.000001 and p["progress"] < 1.0:
		var stage := Builder.stage_of(p["progress"])
		var paid_stages := int(round(p["mats_used"] / maxf(0.001, per_stage)))
		if paid_stages <= stage:
			if b["stock"].get("materials", 0.0) < per_stage:
				if not p["waiting"]:
					p["waiting"] = true
					sim.add_event("%s: waiting for materials" % p["label"], "crate")
				break
			b["stock"]["materials"] -= per_stage
			p["mats_used"] += per_stage
			p["waiting"] = false
		var stage_end := float(stage + 1) / n
		var step := minf(amount, stage_end - p["progress"])
		p["progress"] += step
		amount -= step
		if p["progress"] >= stage_end - 0.000001:
			p["progress"] = stage_end
			p["spot"] = sim.rng.randi() % Builder.SPOTS.size()
		if step <= 0.0:
			break
	_sync_lot(p)


func _sync_lot(p: Dictionary) -> void:
	if p["kind"] != "lot":
		return
	for l in sim.lots:
		if l["id"] == p["key"]:
			l["progress"] = p["progress"]
			l["stage"] = Builder.stage_of(p["progress"])


func _finish_done() -> void:
	for p in projects.duplicate():
		if p["progress"] < 1.0:
			continue
		projects.erase(p)
		if not sim.truck_release(int(p.get("van", -1)), Builder.ID):
			sim._spawn_truck(_site(p), Builder.ID, 4, {"materials": 1.0}, "crew_home", {})
		match p["kind"]:
			"lot":
				sim._construction()
			"road", "hookup":
				sim.infra.complete_work(p["kind"], p["key"])
			"repair":
				if sim.biz.has(p["key"]):
					var pl: Dictionary = sim.biz[p["key"]]["plant"]
					for i in pl["parts"].size():
						pl["parts"][i]["cond"] = maxf(pl["parts"][i]["cond"], 0.9)
						pl["warned"][i] = false
					pl["broken"] = false
					pl["broken_hours"] = 0
					sim.add_event("%s repaired" % sim.biz[p["key"]]["name"], "wrench")
		sim.council.note("Builders finish: %s" % p["label"], "hammer", 2)
	_try_start()
	sim.dirty = true


## Keeps enough pallets in the yard for the work in the queue. They come by truck from the region.
func _order_materials() -> void:
	var b := company()
	var need := 0.0
	for p in projects:
		need += p["mats"] - p["mats_used"]
	var have: float = b["stock"].get("materials", 0.0) + b["pending"].get("materials", 0.0)
	var want := maxf(need, b["targets"].get("materials", 40.0)) - have
	if want < 10.0:
		return
	var q := ceilf(want / 10.0) * 10.0
	var unit: float = sim.IMPORT.get("materials", 12.0)
	q = minf(q, floorf((b["cash"] - 50.0) / maxf(1.0, unit * 1.15) / 10.0) * 10.0)
	if q < 10.0:
		return
	var what := sim.region.auto_import(Builder.ID, {"materials": q})
	if what != "":
		sim.add_event("Builders import " + what, "crate")


# ---------------------------------------------------------------- hands-on help

## A mayor hammers an X (or digs) at a site: the current stage moves on faster.
func assist(id: int, spot: int, who: String) -> void:
	for p in projects:
		if p["id"] != id or p["state"] != "active" or p["waiting"]:
			continue
		var stage := Builder.stage_of(p["progress"])
		var dig: bool = stage == 0 and p["kind"] in ["lot", "road"]
		if not dig and spot != p["spot"]:
			return
		var step: float = (Builder.DIG_STEP if dig else Builder.HAMMER_STEP) / Builder.STAGES.size()
		_advance(p, step * 6.0 / maxf(2.0, p["hours"]))
		if not dig:
			var old: int = p["spot"]
			while p["spot"] == old:
				p["spot"] = sim.rng.randi() % Builder.SPOTS.size()
		if not p.has("helped"):
			p["helped"] = true
			sim.council.note("%s lends the builders a hand" % who, "hammer", 3, "assist:%d" % id)
		_finish_done()
		sim.dirty = true
		return


# ---------------------------------------------------------------- day

func day_tick() -> void:
	var b := company()
	var t: int = b["tier"]
	b["cash"] -= 4.0 * t
	b["costs_today"] += 4.0 * t
	if b["mode"] == "npc":
		# an NPC owner reinvests and hires when the queue is long
		if t < Builder.TIERS.size() - 1 and b["cash"] > Builder.TIERS[t + 1]["cost"] * 1.6:
			b["cash"] -= Builder.TIERS[t + 1]["cost"]
			b["costs_today"] += Builder.TIERS[t + 1]["cost"]
			b["tier"] = t + 1
			sim.add_event("Builders buy: %s" % Builder.TIERS[t + 1]["name"], "crane")
		if projects.size() > tier()["slots"] * 2 and b["jobs"] < 10:
			b["jobs"] += 1
		b["prio"] = "dev"


# ---------------------------------------------------------------- mayor actions

func apply_action(a: Dictionary, who: String) -> bool:
	var b := company()
	match a.get("type", ""):
		"builder_tier":
			var t: int = b["tier"]
			if t >= Builder.TIERS.size() - 1 or b["mode"] == "npc":
				return true
			var cost: float = Builder.TIERS[t + 1]["cost"]
			var from_cash := minf(cost, maxf(0.0, b["cash"] - 200.0))
			var rest := cost - from_cash
			if rest > sim.treasury:
				sim.add_event("Need %s" % UITheme.money(cost), "coin")
				return true
			b["cash"] -= from_cash
			b["costs_today"] += from_cash
			sim.treasury -= rest
			sim.budget_today["funding"] += rest
			b["tier"] = t + 1
			sim.add_event("Builders: %s" % Builder.TIERS[t + 1]["name"], "crane")
			sim.council.note("%s buys the builders a %s" % [who, Builder.TIERS[t + 1]["name"].to_lower()], "crane", 4)
			_try_start()
		"builder_team":
			var tm: String = a.get("team", "")
			if not Builder.TEAMS.has(tm) or tm in b["teams"] or b["mode"] == "npc":
				return true
			var cost2: float = Builder.TEAMS[tm]["cost"]
			var fc := minf(cost2, maxf(0.0, b["cash"] - 200.0))
			if cost2 - fc > sim.treasury:
				sim.add_event("Need %s" % UITheme.money(cost2), "coin")
				return true
			b["cash"] -= fc
			b["costs_today"] += fc
			sim.treasury -= cost2 - fc
			sim.budget_today["funding"] += cost2 - fc
			b["teams"].append(tm)
			b["jobs"] = mini(b["jobs"] + 2, 12)
			sim._assign_jobs()
			sim.add_event("Builders: new %s team" % tm, "crane")
		"builder_prio":
			if a.get("prio", "") in Builder.PRIO and b["mode"] != "npc":
				b["prio"] = a["prio"]
				sim.add_event("Builders: %s first" % {"fifo": "queue", "town": "town", "dev": "developers"}[b["prio"]], Builder.PRIO_ICON[b["prio"]])
		"repair":
			order_repair(a.get("lot", ""), who)
		"assist":
			assist(int(a.get("project", -1)), int(a.get("spot", -1)), who)
		_:
			return false
	sim.dirty = true
	return true


func public() -> Dictionary:
	var q := []
	var order := active() + _queue_order()
	for p in order:
		q.append({"id": p["id"], "kind": p["kind"], "key": p["key"], "build": p["build"], "label": p["label"],
			"client": p["client"], "progress": snappedf(p["progress"], 0.001), "state": p["state"], "waiting": p["waiting"],
			"spot": p["spot"], "pos": p["pos"], "icon": Builder.project_icon(p), "hours": p["hours"]})
	var quotes := {}
	for k in sim.BUILD_COSTS:
		quotes[k] = price(k)
	for k in ["road", "hookup", "repair"]:
		quotes[k] = price(k)
	var etas := {}
	for k in ["house", "apartments", "school", "bakery", "greenhouse", "transport_hub", "power_plant", "road", "hookup"]:
		etas[k] = roundi(eta_hours(k))
	return {"builder": {"projects": q, "quotes": quotes, "etas": etas, "tier": company()["tier"], "teams": company()["teams"],
		"prio": company()["prio"], "mode": company()["mode"]}}
