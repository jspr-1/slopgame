class_name PoliticsSim
extends RefCounted
## Host-only: the mayors answer to political actors. Sector lobbies and voter groups (income x
## education, built from the real villagers) each have a mood that moves with decisions, the
## economy and events. Every 7 days there is an election against an NPC opponent. The
## campaign office in the Town Hall reads the voters and spends the campaign budget.

var sim: Simulation
var lobbies := {}             # id -> {mood, mods: [{amt, until}], leader, last_act}
var issues := {}              # issue -> score -1..1
var trust: Array = []         # per voter group, 0..1 (promises kept and broken)
var budget := 500.0           # campaign budget
var scandal := 0.0
var shady: Array = []         # secret deals that might come out: {day, lobby}
var promises: Array = []
var deal := {}
var opponent := {}
var next_election := Politics.TERM_DAYS
var election_n := 0
var result := {}
var ticket := "together"
var mayors := {}              # pid (String) -> {name, office, credit}
var game_over := false
var doors: Array = []         # homes marked for door-knocking
var protest := {}             # {group, until}
var strikes := {}             # biz id -> until (minutes)
var poll := 0.5
var groups: Array = []        # per group: {size, appr, top}
var suggestions: Array = []
var _seq := 1
var _knocks_today := 0


func _init(s: Simulation) -> void:
	sim = s
	for i in 9:
		trust.append(0.5)
	for id in Politics.LOBBY_ORDER:
		lobbies[id] = {"mood": 0.55, "mods": [], "leader": -1, "last_act": -9}
	_new_opponent()
	_compute_issues()
	_update_people()
	_update_lobbies()
	poll = _count(-1)["share"]
	_suggest()


func join(pid: int, name: String) -> void:
	var k := str(pid)
	if not mayors.has(k):
		mayors[k] = {"name": name, "office": true, "credit": 0.0}
	mayors[k]["name"] = name


func leave(pid: int) -> void:
	mayors.erase(str(pid))


func in_office(pid: int) -> bool:
	return mayors.get(str(pid), {}).get("office", true)


## Out-of-office mayors can still lend a hand, but they can't govern.
const HANDS_ON := ["work", "help", "crate_take", "crate_put", "plant_take", "plant_use", "plant_throttle", "drop", "assist", "knock", "profile"]


func blocked(a: Dictionary, pid: int) -> bool:
	if game_over:
		return true
	return not in_office(pid) and not a.get("type", "") in HANDS_ON


func credit(who: String, amt: float) -> void:
	for m in mayors.values():
		if m["name"] == who:
			m["credit"] = clampf(m["credit"] + amt, -0.3, 0.3)


func season() -> bool:
	return days_left() <= Politics.SEASON_DAYS


func days_left() -> float:
	return float(next_election - sim.day()) + (Politics.ELECTION_HOUR - sim.hour()) / 24.0


# ---------------------------------------------------------------- who is in which group

func group_of(v: Dictionary) -> int:
	return Politics.group_id(sim.people.income_class(v), int(v.get("edu", 0)))


func voters() -> Array:
	return sim.villagers.filter(func(v): return not v["leaving"] and v["age"] >= People.ADULT)


# ---------------------------------------------------------------- what people think

func _compute_issues() -> void:
	var st: Dictionary = sim.biz["store"]
	var idx := 0.0
	for g in Simulation.FOOD:
		idx += st["prices"][g] / Simulation.BASE[g]
	idx /= Simulation.FOOD.size()
	issues["food"] = clampf((1.05 - idx) * 2.5, -1.0, 1.0)
	var work := 0
	var emp := 0
	for v in sim.villagers:
		if v["leaving"] or v["age"] < People.ADULT or v["age"] >= People.RETIRE:
			continue
		work += 1
		if v["job"] != "" or v.get("owns", "") != "":
			emp += 1
	var e := float(emp) / maxf(1.0, work)
	issues["jobs"] = clampf((e - 0.75) * 4.0, -1.0, 1.0)
	issues["tax"] = clampf((0.12 - sim.taxes["income"]) * 8.0 + (0.07 - sim.taxes["sales"]) * 6.0, -1.0, 1.0)
	var serv := 0.4 if sim.people.has_school() else -0.35
	var net := false
	for pc in sim.infra.parcels.values():
		if pc["zone"] == "residential" and pc["hook"]["internet"]:
			net = true
	serv += 0.3 if net else -0.15
	var out := 0
	for v in sim.villagers:
		if v.has("out") and (v["out"].get("water", 0) > 0 or v["out"].get("power", 0) > 0):
			out += 1
	serv -= minf(0.8, out / maxf(1.0, sim.villagers.size()) * 2.0)
	issues["services"] = clampf(serv, -1.0, 1.0)
	var air := 0.4
	for b in sim.infra.plants():
		if Infra.PLANTS[b["type"]]["pollution"] > 0.0 and b["plant"]["given"] + b["plant"]["exported"] > 0.0:
			air -= 0.35
	issues["air"] = clampf(air, -1.0, 1.0)
	issues["growth"] = clampf(sim.treasury / 10000.0 - 0.4 + 0.15 * sim.builder.projects.size(), -1.0, 1.0)
	var free := sim.capacity() - sim.villagers.size()
	issues["housing"] = clampf(free / 10.0 - 0.2, -1.0, 1.0)


func group_issue_score(g: int) -> float:
	var c := Politics.cares(g)
	var s := 0.0
	var w := 0.0
	for k in c:
		s += c[k] * issues.get(k, 0.0)
		w += c[k]
	return s / maxf(0.01, w)


func _update_people() -> void:
	var gscore := []
	for g in 9:
		gscore.append(group_issue_score(g))
	var sizes := [0, 0, 0, 0, 0, 0, 0, 0, 0]
	var sums := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for v in voters():
		var g := group_of(v)
		var t: float = 0.27 + 0.55 * v["happy"] + gscore[g] * 0.25 + (trust[g] - 0.5) * 0.35 - scandal
		t += float(v.get("grudge", 0.0))
		if not v.has("appr"):
			v["appr"] = clampf(t, 0.05, 0.95)
		v["appr"] = lerpf(v["appr"], clampf(t, 0.0, 1.0), 0.06)
		v["grudge"] = float(v.get("grudge", 0.0)) * 0.97
		sizes[g] += 1
		sums[g] += v["appr"]
	groups = []
	for g in 9:
		groups.append({"size": sizes[g], "appr": snappedf(sums[g] / maxf(1, sizes[g]), 0.01), "top": Politics.top_issue(g), "trust": snappedf(trust[g], 0.01)})


func _sector_biz(id: String) -> Array:
	var types: Array = Politics.LOBBIES[id]["types"]
	return sim.biz.values().filter(func(b): return b["type"] in types and not sim.lot_ribbon(b["id"]))


func _update_lobbies() -> void:
	for id in lobbies:
		var lb: Dictionary = lobbies[id]
		var t := 0.5
		var bs := _sector_biz(id)
		for b in bs:
			if b["mode"] == "mayor":
				# the mayors competing as CEOs: tolerated when the business does well
				t += (0.03 if b["profit_yday"] > 60.0 else -0.05) / maxf(1.0, bs.size())
			else:
				t += clampf(b["profit_yday"] / 150.0, -0.2, 0.2) / maxf(1.0, bs.size())
		t -= (sim.taxes["business"] - 0.15) * 2.5
		match id:
			"industry":
				t += {"fifo": 0.0, "town": -0.15, "dev": 0.1}.get(sim.biz[Builder.ID].get("prio", "fifo"), 0.0)
				t += 0.05 * minf(3, sim.builder.projects.size())
			"utilities":
				for u in sim.infra.utils.values():
					if u.get("mayor_price", false):
						t -= 0.08
			"farming":
				t += 0.1 if sim.council.farm_boost > 1.0 else (-0.1 if sim.council.farm_boost < 1.0 else 0.0)
		var keep := []
		for m in lb["mods"]:
			if sim.minutes < m["until"]:
				t += m["amt"]
				keep.append(m)
		lb["mods"] = keep
		lb["mood"] = lerpf(lb["mood"], clampf(t, 0.0, 1.0), 0.08)
		_ensure_leader(id)


func _ensure_leader(id: String) -> void:
	var lb: Dictionary = lobbies[id]
	var v: Dictionary = sim.people.by_id.get(lb["leader"], {})
	if not v.is_empty() and not v["leaving"]:
		v["rel"] = lb["mood"]
		return
	# the owner of the sector's biggest private business leads; otherwise a well-off villager
	var pick := {}
	for b in _sector_biz(id):
		var o: Dictionary = sim.people.owner_of(b["id"])
		if not o.is_empty() and o.get("lobby", "") == "":
			pick = o
			break
	if pick.is_empty():
		for c in sim.villagers:
			if c["age"] >= 30.0 and c["age"] < People.RETIRE and not c["leaving"] and c.get("lobby", "") == "" and c.get("owns", "") == "" and int(c.get("edu", 0)) >= 1:
				pick = c
				break
	if pick.is_empty():
		return
	pick["lobby"] = id
	pick["rel"] = lb["mood"]
	lb["leader"] = pick["id"]


func mod_lobby(id: String, amt: float, hours := 48.0) -> void:
	if lobbies.has(id):
		lobbies[id]["mods"].append({"amt": amt, "until": sim.minutes + hours * 60.0})
		lobbies[id]["mood"] = clampf(lobbies[id]["mood"] + amt * 0.5, 0.0, 1.0)


func boost_group(g: int, amt: float) -> void:
	for v in voters():
		if group_of(v) == g:
			v["appr"] = clampf(float(v.get("appr", 0.5)) + amt, 0.0, 1.0)


func boost_all(amt: float) -> void:
	for v in voters():
		v["appr"] = clampf(float(v.get("appr", 0.5)) + amt, 0.0, 1.0)


func on_fired(v: Dictionary) -> void:
	v["grudge"] = -0.25
	for m in sim.people.members(sim.people.household_of(v)):
		m["grudge"] = minf(float(m.get("grudge", 0.0)), -0.1)


func on_hired(v: Dictionary) -> void:
	v["grudge"] = 0.15


# ---------------------------------------------------------------- clock

func hour_tick(h: int) -> void:
	_compute_issues()
	_update_people()
	_update_lobbies()
	scandal = maxf(0.0, scandal - 0.004)
	_restless(h)
	poll = _count(-1)["share"]
	if season():
		_opponent_campaign(h)
	_suggest()
	if sim.day() >= next_election and h == Politics.ELECTION_HOUR and not game_over:
		_election()


func day_tick() -> void:
	_knocks_today = 0
	for id in lobbies:
		var md: float = lobbies[id]["mood"]
		if md > 0.62:
			var amt := roundf((md - 0.6) * 600.0)
			budget += amt
			sim.add_event("%s donate %s" % [Politics.LOBBIES[id]["name"], UITheme.money(amt)], "handshake")
	# secret deals can come out
	for sd in shady.duplicate():
		if sim.rng.randf() < 0.22:
			shady.erase(sd)
			scandal += 0.12
			for g in 9:
				trust[g] = maxf(0.0, trust[g] - 0.08)
			sim.council.note("SCANDAL: secret deal with the %s lobby" % Politics.LOBBIES[sd["lobby"]]["name"].to_lower(), "shady", 9)
			sim.add_event("Scandal! Secret deal exposed", "shady")
		elif sim.day() - sd["day"] > 6:
			shady.erase(sd)
	if deal.is_empty() and sim.rng.randf() < 0.45 and sim.day() >= 2:
		_offer_deal()
	elif not deal.is_empty() and sim.minutes > deal["until"]:
		mod_lobby(deal["lobby"], -0.04)
		deal = {}
	if season() and doors.is_empty():
		_mark_doors()


# ---------------------------------------------------------------- unrest: protests, strikes, lobbies pulling out

func _restless(h: int) -> void:
	# end protests and strikes
	if not protest.is_empty() and sim.minutes > protest["until"]:
		for v in sim.villagers:
			if v["loc"] == "protest":
				v["flag"] = 0
				v["wait_until"] = 0.0
		protest = {}
	for bid in strikes.keys():
		if sim.minutes > strikes[bid]:
			strikes.erase(bid)
			for v in sim.villagers:
				if v["loc"] == "picket" and v["job"] == bid:
					v["flag"] = 0
					v["wait_until"] = 0.0
			if sim.biz.has(bid):
				sim.add_event("%s: strike over" % sim.biz[bid]["name"], "check")
	if h < 9 or h > 16:
		return
	# a voter group that is fed up protests at the Town Hall
	if protest.is_empty():
		for g in 9:
			if groups.size() == 9 and groups[g]["size"] >= 4 and groups[g]["appr"] < 0.3 and sim.rng.randf() < 0.15:
				_start_protest(g)
				break
	# angry lobbies strike or pull out
	for id in lobbies:
		var lb: Dictionary = lobbies[id]
		if sim.day() - lb["last_act"] < 2:
			continue
		if lb["mood"] < 0.2:
			var bs := _sector_biz(id).filter(func(b): return b["workers"] > 0 and not strikes.has(b["id"]) and b["type"] != "office")
			if not bs.is_empty():
				lb["last_act"] = sim.day()
				_start_strike(bs[sim.rng.randi() % bs.size()])
		elif lb["mood"] < 0.3:
			var npc := _sector_biz(id).filter(func(b): return b["mode"] == "npc" and b["jobs"] > 1)
			if not npc.is_empty():
				lb["last_act"] = sim.day()
				var b: Dictionary = npc[sim.rng.randi() % npc.size()]
				b["jobs"] -= 1
				sim._assign_jobs()
				sim.add_event("%s pull back: %s -1 job" % [Politics.LOBBIES[id]["name"], b["name"]], "down")
				sim.council.note("%s lobby cuts investment" % Politics.LOBBIES[id]["name"], "down", 5)


func _start_protest(g: int) -> void:
	var door: Vector3 = sim.doors["office"]
	var n := 0
	for v in voters():
		if n >= 10 or group_of(v) != g or v.get("owns", "") != "" or v["loc"] == "":
			continue
		n += 1
		v["loc"] = "protest"
		v["flag"] = 1
		v["pos"] = door + Vector3(-4.5 + (n % 5) * 2.2, 0, 3.0 + int(n / 5) * 1.6)
		v["yaw"] = PI
		v["wait_until"] = sim.minutes + 3.0 * 60.0
	if n == 0:
		return
	protest = {"group": g, "until": sim.minutes + 3.0 * 60.0}
	sim.add_event("Protest at the Town Hall: %s" % Politics.ISSUES[Politics.top_issue(g)]["name"], "fist")
	sim.council.note("Villagers protest over %s" % Politics.ISSUES[Politics.top_issue(g)]["name"].to_lower(), "fist", 7)


func _start_strike(b: Dictionary) -> void:
	strikes[b["id"]] = sim.minutes + 6.0 * 60.0
	var door: Vector3 = sim.doors.get(b["id"], Vector3.ZERO)
	var n := 0
	for v in sim.villagers:
		if v["job"] == b["id"] and not v["leaving"]:
			n += 1
			v["loc"] = "picket"
			v["flag"] = 1
			v["pos"] = door + Vector3(-2.0 + n * 1.3, 0, 1.6 + (n % 2) * 0.8)
			v["wait_until"] = sim.minutes + 6.0 * 60.0
	sim.add_event("STRIKE at the %s" % b["name"], "fist")
	sim.council.note("Workers strike at the %s" % b["name"], "fist", 7)


func on_strike(biz_id: String) -> bool:
	return strikes.has(biz_id)


# ---------------------------------------------------------------- deals

func _offer_deal() -> void:
	var id: String = Politics.LOBBY_ORDER[sim.rng.randi() % Politics.LOBBY_ORDER.size()]
	var shady_one := sim.rng.randf() < 0.15
	var kinds := {"farming": "subsidy", "retail": "tax_break", "industry": "prio_dev", "utilities": "free_price"}
	var kind: String = "envelope" if shady_one else kinds[id]
	var amount: float = {"subsidy": 0.0, "tax_break": 600.0, "prio_dev": 500.0, "free_price": 400.0, "envelope": 1500.0}[kind]
	var cost: float = 400.0 if kind == "subsidy" else 0.0
	deal = {"id": _seq, "lobby": id, "kind": kind, "amount": amount, "cost": cost, "shady": shady_one, "until": sim.minutes + 30.0 * 60.0}
	_seq += 1
	sim.add_event("%s lobby wants a deal" % Politics.LOBBIES[id]["name"], "handshake")


func _take_deal(who: String) -> void:
	if deal.is_empty():
		return
	if deal["cost"] > sim.treasury:
		sim.add_event("Need %s" % UITheme.money(deal["cost"]), "coin")
		return
	var id: String = deal["lobby"]
	sim.treasury -= deal["cost"]
	sim.budget_today["subsidies"] += deal["cost"]
	budget += deal["amount"]
	match deal["kind"]:
		"subsidy":
			sim.biz["farm"]["cash"] += deal["cost"]
			sim.biz["farm"]["revenue_today"] += deal["cost"]
		"tax_break":
			sim._set_tax("business", sim.taxes["business"] - 0.02, who)
		"prio_dev":
			sim.biz[Builder.ID]["prio"] = "dev"
		"free_price":
			for u in sim.infra.utils.values():
				u["mayor_price"] = false
		"envelope":
			shady.append({"day": sim.day(), "lobby": id})
	mod_lobby(id, 0.3 if deal["shady"] else 0.22, 72.0)
	for other in lobbies:
		if other != id:
			mod_lobby(other, -0.04, 48.0)
	if not deal["shady"]:
		sim.council.note("%s strikes a deal with the %s" % [who, Politics.LOBBIES[id]["name"].to_lower()], "handshake", 4)
	sim.add_event("Deal: %s" % Politics.LOBBIES[id]["name"], "handshake")
	deal = {}


# ---------------------------------------------------------------- the campaign

func _mark_doors() -> void:
	var homes := sim.house_ids()
	homes.shuffle()
	doors = homes.slice(0, 3)


func knock(home: String, who: String) -> void:
	if not home in doors or _knocks_today >= 9:
		return
	doors.erase(home)
	_knocks_today += 1
	for v in voters():
		if v["home"] == home:
			v["appr"] = clampf(float(v.get("appr", 0.5)) + Politics.CAMPAIGN["doors"]["boost"], 0.0, 1.0)
	credit(who, 0.02)
	sim.add_event("%s knocks on doors" % who, "house")
	if doors.is_empty() and _knocks_today < 9:
		_mark_doors()


func campaign(kind: String, g: int, who: String) -> void:
	var c: Dictionary = Politics.CAMPAIGN.get(kind, {})
	if c.is_empty() or kind == "doors":
		return
	if budget < c["cost"]:
		sim.add_event("Campaign: need %s" % UITheme.money(c["cost"]), "coin")
		return
	budget -= c["cost"]
	var boost: float = c["boost"] * (1.6 if season() else 1.0)
	if c["all"]:
		boost_all(boost)
	elif g >= 0 and g < 9:
		boost_group(g, boost * 2.0)
	credit(who, 0.03)
	match kind:
		"rally":
			_rally()
			sim.council.note("%s holds a rally in the park" % who, "megaphone", 5)
		"ads":
			sim.council.note("Big ad: vote %s" % who, "star", 3)
	sim.add_event("Campaign: %s" % kind, Politics.CAMPAIGN[kind]["icon"])


func _rally() -> void:
	var n := 0
	for v in voters():
		if n >= 14 or v["loc"] == "" or v.get("owns", "") != "" or float(v.get("appr", 0.5)) < 0.45:
			continue
		if v["loc"] != v["home"]:
			continue
		n += 1
		v["loc"] = "park"
		v["flag"] = 2
		v["pos"] = Layout.to3(Layout.PARK) + Vector3(-4.0 + (n % 5) * 2.0, 0, -6.0 + int(n / 5) * 1.6)
		v["yaw"] = 0.0
		v["wait_until"] = sim.minutes + 2.0 * 60.0


func _promise(kind: String, g: int, who: String) -> void:
	if not Politics.PROMISES.has(kind) or g < 0 or g > 8:
		return
	for p in promises:
		if p["g"] == g and p["kind"] == kind:
			return
	var due := next_election if days_left() > 0.6 else next_election + Politics.TERM_DAYS
	promises.append({"id": _seq, "g": g, "kind": kind, "by": who, "due": due, "base": _metric(kind)})
	_seq += 1
	boost_group(g, 0.06)
	sim.add_event("%s promises: %s" % [who, Politics.ISSUES[Politics.PROMISES[kind]["issue"]]["name"]], Politics.PROMISES[kind]["icon"])
	sim.council.note("%s promises %s" % [who, Politics.ISSUES[Politics.PROMISES[kind]["issue"]]["name"].to_lower()], Politics.PROMISES[kind]["icon"], 4)


func _metric(kind: String) -> float:
	match kind:
		"tax":
			return sim.taxes["income"] + sim.taxes["sales"]
		"food":
			return sim.council._price_index()
		"jobs":
			var w := 0
			var e := 0
			for v in sim.villagers:
				if v["age"] >= People.ADULT and v["age"] < People.RETIRE and not v["leaving"]:
					w += 1
					if v["job"] != "" or v.get("owns", "") != "":
						e += 1
			return float(e) / maxf(1.0, w)
		"school":
			return 1.0 if sim.people.has_school() else 0.0
		"homes":
			return float(sim.capacity())
	return 0.0


func _kept(p: Dictionary) -> bool:
	var now := _metric(p["kind"])
	match p["kind"]:
		"tax":
			return now < p["base"] - 0.009
		"food":
			return now < p["base"] * 0.97 or now <= 1.0
		"jobs":
			return now > p["base"] + 0.03 or now >= 0.92
		"school":
			return now > 0.5
		"homes":
			return now >= p["base"] + 6.0
	return false


## The opponent targets the mayors' weakest groups and campaigns during the season.
func _new_opponent() -> void:
	opponent = {"name": Politics.OPP_NAMES[sim.rng.randi() % Politics.OPP_NAMES.size()], "face": 900000 + sim.rng.randi() % 9000,
		"platform": ["tax", "jobs"], "push": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]}


func _pick_platform() -> void:
	var weak := []
	for g in 9:
		if groups.size() == 9 and groups[g]["size"] > 0:
			weak.append([groups[g]["appr"] - groups[g]["size"] * 0.002, g])
	weak.sort_custom(func(a, b): return a[0] < b[0])
	var plat := []
	for w in weak:
		var top := Politics.top_issue(w[1])
		if not top in plat:
			plat.append(top)
		if plat.size() >= 2:
			break
	if plat.size() < 2:
		plat = ["tax", "jobs"]
	opponent["platform"] = plat


func _opponent_campaign(h: int) -> void:
	if opponent.get("season_day", -1) != next_election:
		opponent["season_day"] = next_election
		opponent["push"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		_pick_platform()
		sim.council.note("%s runs for mayor: %s" % [opponent["name"], " & ".join(opponent["platform"].map(func(i): return Politics.ISSUES[i]["name"].to_lower()))], "vote", 8)
		sim.add_event("%s runs against you" % opponent["name"], "vote")
	if h >= 9 and h <= 19:
		var weakest := 0
		for g in 9:
			if groups[g]["size"] > 0 and groups[g]["appr"] - opponent["push"][g] < groups[weakest]["appr"] - opponent["push"][weakest]:
				weakest = g
		opponent["push"][weakest] = minf(0.08, opponent["push"][weakest] + 0.006)


func opp_score(g: int) -> float:
	var s := 0.44
	var c := Politics.cares(g)
	for i in opponent["platform"]:
		if c.has(i):
			s += 0.03 * c[i]
	return s + float(opponent["push"][g])


## Counts votes. mayor_pid -1 means the joint ticket.
func _count(mayor_pid: int) -> Dictionary:
	var adj := 0.0
	if mayor_pid >= 0 and mayors.has(str(mayor_pid)):
		var mean := 0.0
		var n := 0
		for m in mayors.values():
			if m["office"]:
				mean += m["credit"]
				n += 1
		adj = (mayors[str(mayor_pid)]["credit"] - mean / maxf(1, n)) * 0.6
	var per := []
	for g in 9:
		per.append([0, 0])
	var yes := 0
	var all := 0
	for v in voters():
		var g := group_of(v)
		# a personal leaning that stays, plus a little that changes every election
		var noise := float((int(v["id"]) * 7919) % 1000) / 1000.0 * 0.44 - 0.22
		noise += float(((int(v["id"]) * 31 + election_n * 104729) % 1000)) / 1000.0 * 0.1 - 0.05
		var mine: bool = float(v.get("appr", 0.5)) + noise + adj > opp_score(g)
		per[g][1] += 1
		all += 1
		if mine:
			per[g][0] += 1
			yes += 1
	return {"share": float(yes) / maxf(1, all), "per": per, "votes": yes, "all": all}


func _election() -> void:
	# promises fall due
	var kept := 0
	var broken := 0
	for p in promises.duplicate():
		if p["due"] > sim.day():
			continue
		promises.erase(p)
		if _kept(p):
			kept += 1
			trust[p["g"]] = minf(1.0, trust[p["g"]] + 0.12)
		else:
			broken += 1
			trust[p["g"]] = maxf(0.0, trust[p["g"]] - 0.22)
	_update_people()
	var res := {"n": election_n + 1, "day": sim.day(), "ticket": ticket, "opponent": opponent["name"], "kept": kept, "broken": broken, "mayors": []}
	var joint := _count(-1)
	res["share"] = snappedf(joint["share"], 0.001)
	res["groups"] = joint["per"]
	var any_win := false
	for k in mayors:
		var m: Dictionary = mayors[k]
		if not m["office"]:
			continue
		var sh: float = joint["share"] if ticket == "together" else _count(int(k))["share"]
		var won := sh > 0.5
		res["mayors"].append({"name": m["name"], "share": snappedf(sh, 0.001), "won": won})
		if won:
			any_win = true
		else:
			m["office"] = false
	if mayors.is_empty():
		any_win = joint["share"] > 0.5
	election_n += 1
	result = res
	next_election += Politics.TERM_DAYS
	doors = []
	for m in mayors.values():
		m["credit"] *= 0.5
	if any_win:
		sim.council.note("Mayors re-elected with %d%%" % roundi(joint["share"] * 100.0), "vote", 10)
		sim.add_event("Re-elected! %d%%" % roundi(joint["share"] * 100.0), "vote")
		for v in sim.villagers:
			v["happy"] = minf(1.0, v["happy"] + 0.02)
	else:
		game_over = true
		sim.council.note("%s wins the election" % opponent["name"], "vote", 10)
		sim.add_event("%s won the election" % opponent["name"], "vote")
	_new_opponent()
	sim.dirty = true


# ---------------------------------------------------------------- the campaign staff

func _suggest() -> void:
	var out := []
	var order := []
	for g in 9:
		if groups.size() == 9 and groups[g]["size"] >= 2:
			order.append(g)
	order.sort_custom(func(a, b): return absf(groups[a]["appr"] - opp_score(a)) * 10.0 - groups[a]["size"] * 0.05 < absf(groups[b]["appr"] - opp_score(b)) * 10.0 - groups[b]["size"] * 0.05)
	var seen := {}
	for g in order:
		var top := Politics.top_issue(g)
		if seen.has(top):
			continue
		seen[top] = true
		out.append(_suggestion_for(top, g))
		if out.size() >= 2:
			break
	out.append({"icon": "smile", "label": "Festival", "cost": 300.0, "quick": true, "a": {"type": "festival"}, "g": -1})
	suggestions = out


func _suggestion_for(issue: String, g: int) -> Dictionary:
	match issue:
		"food":
			return {"icon": "down", "label": "Cheap grocery", "quick": true, "a": {"type": "strategy", "biz": "store", "s": "cheap"}, "g": g, "issue": issue}
		"jobs":
			return {"icon": "briefcase", "label": "+1 clerk", "quick": true, "a": {"type": "jobs", "biz": "office", "delta": 1}, "g": g, "issue": issue}
		"tax":
			return {"icon": "tax", "label": "-1%", "quick": true, "a": {"type": "tax_set", "key": "income", "value": sim.taxes["income"] - 0.01}, "g": g, "issue": issue}
		"services":
			return {"icon": "cap", "label": "School", "quick": false, "a": {"ui": "Build"}, "g": g, "issue": issue}
		"housing":
			return {"icon": "house", "label": "Homes", "quick": false, "a": {"ui": "Build"}, "g": g, "issue": issue}
		"growth":
			return {"icon": "apartments", "label": "Build", "quick": false, "a": {"ui": "Build"}, "g": g, "issue": issue}
	return {"icon": "megaphone", "label": "Rally", "quick": true, "a": {"type": "campaign", "kind": "rally"}, "g": g, "issue": issue}


# ---------------------------------------------------------------- actions

func apply_action(a: Dictionary, who: String, pid: int) -> bool:
	match a.get("type", ""):
		"campaign":
			campaign(a.get("kind", ""), int(a.get("g", -1)), who)
		"promise":
			_promise(a.get("kind", ""), int(a.get("g", -1)), who)
		"deal":
			if bool(a.get("yes", false)):
				_take_deal(who)
			elif not deal.is_empty():
				mod_lobby(deal["lobby"], -0.06)
				sim.add_event("No deal: %s" % Politics.LOBBIES[deal["lobby"]]["name"], "cross")
				deal = {}
		"knock":
			knock(a.get("home", ""), who)
		"ticket":
			if a.get("ticket", "") in ["together", "separate"]:
				ticket = a["ticket"]
				sim.add_event("%s: %s" % [who, "one ticket" if ticket == "together" else "running separately"], "vote")
		"campaign_fund":
			var amt := minf(500.0, sim.treasury)
			if amt > 0.0:
				sim.treasury -= amt
				sim.budget_today["campaign"] = sim.budget_today.get("campaign", 0.0) + amt
				budget += amt
				for g in 9:
					trust[g] = maxf(0.0, trust[g] - 0.015)
				sim.council.note("%s moves town money to the campaign" % who, "coin", 4)
		"festival":
			if sim.treasury >= 300.0:
				sim.treasury -= 300.0
				sim.budget_today["subsidies"] += 300.0
				for v in sim.villagers:
					v["happy"] = minf(1.0, v["happy"] + 0.04)
				boost_all(0.02)
				credit(who, 0.02)
				sim.council.note("%s throws a street festival" % who, "smile", 5)
				sim.add_event("Festival!", "smile")
		_:
			return false
	sim.dirty = true
	return true


func profile_extra(v: Dictionary) -> Dictionary:
	var out := {}
	if v["age"] >= People.ADULT:
		out["vote"] = snappedf(float(v.get("appr", 0.5)), 0.01)
		out["group"] = group_of(v)
	if v.get("lobby", "") != "":
		out["lobby_mood"] = snappedf(lobbies[v["lobby"]]["mood"], 0.01)
	return out


func public() -> Dictionary:
	var lb := {}
	for id in lobbies:
		lb[id] = {"mood": snappedf(lobbies[id]["mood"], 0.01), "leader": lobbies[id]["leader"]}
	var opp_g := []
	for g in 9:
		opp_g.append(snappedf(opp_score(g), 0.01))
	return {"politics": {
		"next": next_election, "days_left": snappedf(days_left(), 0.01), "season": season(), "poll": snappedf(poll, 0.001),
		"groups": groups, "opp": opp_g, "lobbies": lb, "budget": budget, "promises": promises, "deal": deal,
		"suggest": suggestions, "opponent": {"name": opponent["name"], "face": opponent["face"], "platform": opponent["platform"]},
		"ticket": ticket, "mayors": mayors, "result": result, "game_over": game_over, "doors": doors,
		"protest": not protest.is_empty(), "strikes": strikes.keys(), "scandal": snappedf(scandal, 0.01),
	}}
