class_name PeopleSim
extends RefCounted
## Host-only: every villager as a persistent person. Households and families, ages, school,
## careers (promotions, raises, better offers, job loss), arrivals and departures, the NPC
## business owners (CEOs) as key actors with a memory of how the mayors treat them, and
## the two levels of detail: people near a mayor walk around with a body, everyone else
## is simulated as data only (they move between places instantly and are not sent).

const LOD_IN := 75.0          # people closer than this to a mayor get a body
const LOD_OUT := 95.0         # and lose it again beyond this
const KEY_RANGE := 140.0      # key actors (CEOs, lobby leaders) keep a body further out

var sim: Simulation
var households := {}          # id -> {id, home, last, members: [person ids]}
var by_id := {}               # person id -> person (same dicts as sim.villagers)
var max_bodies := 70
var viewers: Array = []       # positions of the mayors, set by the game every half second
var _next_hh := 1
var home_cls := {}            # house id -> income class its house is built for (changes overnight)
var _lod_timer := 0.0


func _init(s: Simulation) -> void:
	sim = s
	max_bodies = {"low": 36, "medium": 60, "high": 90}.get(Gfx.get_level(), 60)


# ---------------------------------------------------------------- creating people

func _pick(a: Array) -> Variant:
	return a[sim.rng.randi() % a.size()]


func _edu_roll() -> int:
	var r := sim.rng.randf()
	return 0 if r < 0.45 else (1 if r < 0.85 else 2)


func _traits() -> Array:
	var t := People.TRAITS.duplicate()
	t.shuffle()
	return t.slice(0, 2)


## A new person in a household. age in years.
func new_person(hh: Dictionary, age: float, edu: int, pos: Vector3, loc: String) -> Dictionary:
	var v: Dictionary = sim._new_villager(hh["home"], pos, loc)
	v["first"] = _pick(People.FIRST)
	v["name"] = v["first"]
	v["last"] = hh["last"]
	v["age"] = age
	v["edu"] = edu
	v["hh"] = hh["id"]
	v["rank"] = 0
	v["tenure"] = 0
	v["jobless_days"] = 0
	v["traits"] = _traits()
	v["owns"] = ""
	v["study"] = ""
	v["school_days"] = 0
	v["rel"] = 0.5
	v["body"] = false
	v["since"] = sim.day()
	v["fired_from"] = ""
	if age < People.ADULT:
		v["money"] = 0.0
	elif age >= People.RETIRE:
		v["money"] = sim.rng.randf_range(120, 260)
	hh["members"].append(v["id"])
	by_id[v["id"]] = v
	return v


## A household of 1 to 5 people, moving into home. Newcomers walk in from the highway.
func new_household(home: String, arriving := false, max_size := 6) -> Dictionary:
	var hh := {"id": _next_hh, "home": home, "last": _pick(People.LAST), "members": []}
	_next_hh += 1
	households[hh["id"]] = hh
	var r := sim.rng.randf()
	var pos: Vector3 = Layout.EDGE_EAST if arriving else sim.doors[home]
	var loc := "" if arriving else home
	var out := []
	if r < 0.12:
		# a retired couple or a single pensioner
		for i in (2 if sim.rng.randf() < 0.6 else 1):
			out.append(new_person(hh, sim.rng.randf_range(67, 82), _edu_roll(), pos, loc))
	else:
		var adults := 2 if sim.rng.randf() < 0.7 else 1
		var base_age := sim.rng.randf_range(22, 52)
		for i in adults:
			out.append(new_person(hh, base_age + sim.rng.randf_range(-3, 3), _edu_roll(), pos, loc))
		var kids: int = [0, 0, 1, 1, 2, 2, 3][sim.rng.randi() % 7]
		kids = mini(kids, max_size - adults)
		if base_age < 26:
			kids = mini(kids, 1)
		for i in kids:
			out.append(new_person(hh, clampf(base_age - 22 - sim.rng.randf_range(0, 14), 0.5, 17.5), 0, pos, loc))
	for v in out:
		sim.villagers.append(v)
		if arriving:
			sim._go(v, home, "home")
	return hh


func populate() -> void:
	for h in Layout.HOUSES:
		new_household(h["id"])
	for i in 4:
		new_household(Simulation.START_APARTMENTS)
	# a couple of teenagers close to leaving school, so growing up shows early on
	var teen_done := false
	for v in sim.villagers:
		if not teen_done and v["age"] < People.ADULT and v["age"] > 10.0:
			v["age"] = 17.6
			teen_done = true


# ---------------------------------------------------------------- who does what

func is_adult(v: Dictionary) -> bool:
	return v["age"] >= People.ADULT


func is_child(v: Dictionary) -> bool:
	return v["age"] < People.ADULT


func is_retired(v: Dictionary) -> bool:
	return v["age"] >= People.RETIRE


## Where a person goes in the day: their job, the business they own, or school.
func workplace(v: Dictionary) -> String:
	if v["job"] != "":
		return v["job"]
	if v.get("owns", "") != "":
		return v["owns"]
	return v.get("study", "")


## Can this person take a job at this business?
func can_work(v: Dictionary, b: Dictionary) -> bool:
	if v["leaving"] or not is_adult(v) or is_retired(v) or v.get("owns", "") != "":
		return false
	if v.get("fired_from", "") == b["id"]:
		return false
	return int(v.get("edu", 0)) >= People.job_edu(b["type"])


func pay_of(v: Dictionary) -> float:
	if v["job"] != "" and sim.biz.has(v["job"]):
		return float(sim.biz[v["job"]]["wage"]) * (1.0 + People.RANK_PAY * int(v.get("rank", 0)))
	if is_retired(v):
		return People.PENSION
	if v.get("owns", "") != "":
		return maxf(20.0, float(sim.biz.get(v["owns"], {}).get("profit_yday", 0.0)) * 0.3)
	return 0.0


func income_class(v: Dictionary) -> int:
	if is_child(v):
		var best := 0
		for mid in households.get(v["hh"], {}).get("members", []):
			var m: Dictionary = by_id.get(mid, {})
			if not m.is_empty() and is_adult(m):
				best = maxi(best, People.income_class(pay_of(m), m["money"]))
		return best
	return People.income_class(pay_of(v), v["money"])


func has_school() -> bool:
	for b in sim.biz.values():
		if b["type"] == "school" and not sim.lot_ribbon(b["id"]):
			return true
	return false


func school_id() -> String:
	for b in sim.biz.values():
		if b["type"] == "school" and not sim.lot_ribbon(b["id"]):
			return b["id"]
	return ""


func household_of(v: Dictionary) -> Dictionary:
	return households.get(v.get("hh", -1), {})


## Children of the same household (the parents shop for them).
func dependents(v: Dictionary) -> Array:
	var out := []
	for mid in household_of(v).get("members", []):
		var m: Dictionary = by_id.get(mid, {})
		if not m.is_empty() and m != v and is_child(m) and not m["leaving"]:
			out.append(m)
	return out


# ---------------------------------------------------------------- every hour and day

func hour_tick(h: int) -> void:
	var sid := school_id()
	for v in sim.villagers:
		if is_child(v):
			v["study"] = sid if v["age"] >= People.SCHOOL_FROM else ""
	_ensure_owners()


## The income class each house shows: the average of its adults, with some slack so a house
## only gets rebuilt (renovated or run down) when its people have really moved up or down.
func update_home_cls(force := false) -> void:
	var sums := {}
	for v in sim.villagers:
		if v["leaving"] or not is_adult(v):
			continue
		var s: Array = sums.get(v["home"], [0.0, 0])
		s[0] += income_class(v)
		s[1] += 1
		sums[v["home"]] = s
	for id in sim.house_ids():
		if sim.home_cap(id) > Simulation.HOUSE_CAPACITY or not sums.has(id):
			continue
		var avg: float = sums[id][0] / float(sums[id][1])
		var cur := int(home_cls.get(id, -1))
		if force or cur < 0 or absf(avg - cur) >= 0.75:
			home_cls[id] = clampi(roundi(avg), 0, 2)


func day_tick() -> void:
	update_home_cls()
	var d := sim.day()
	var age_up := d % People.AGE_DAYS == 0
	var school := has_school()
	var openings := _openings()
	for v in sim.villagers.duplicate():
		if v["leaving"]:
			continue
		if age_up:
			v["age"] += 1.0
		if is_child(v) and v.get("study", "") != "":
			v["school_days"] += 1
		# growing up: school decides the education they leave with
		if age_up and int(v["age"]) == People.ADULT:
			var sd: int = v["school_days"]
			v["edu"] = 0 if sd < 4 else (2 if sd >= 10 and sim.rng.randf() < 0.45 else 1)
			v["study"] = ""
			v["money"] = 40.0
			sim.add_event("%s grew up" % v["name"], "cap")
			sim.council.note("%s %s leaves school" % [v["name"], v["last"]], "cap", 2)
			_maybe_move_out(v)
		if age_up and int(v["age"]) == People.RETIRE and v["job"] != "":
			sim.add_event("%s retired" % v["name"], "person")
			v["job"] = ""
			v["rank"] = 0
		if is_retired(v):
			sim.treasury -= People.PENSION
			sim.budget_today["pensions"] = sim.budget_today.get("pensions", 0.0) + People.PENSION
			v["money"] += People.PENSION
		if not is_adult(v) or is_retired(v):
			continue
		# careers
		if v["job"] != "":
			v["tenure"] += 1
			v["jobless_days"] = 0
			var b: Dictionary = sim.biz.get(v["job"], {})
			var ambitious: bool = "ambitious" in v["traits"]
			var need := 3 + int(v["rank"]) * 3 - (1 if ambitious else 0)
			if int(v["rank"]) < 3 and v["tenure"] >= need and float(b.get("profit_yday", 0.0)) >= 0.0 and sim.rng.randf() < (0.35 if ambitious else 0.22):
				v["rank"] += 1
				v["tenure"] = 0
				sim.add_event("%s promoted" % v["name"], "up")
			# a better offer elsewhere
			var mine := pay_of(v)
			for ob in openings:
				if ob["id"] == v["job"] or not can_work(v, ob):
					continue
				if float(ob["wage"]) > mine * (1.12 if ambitious else 1.2) and sim.rng.randf() < 0.5:
					sim.add_event("%s: %s > %s" % [v["name"], biz_name(v["job"]), ob["name"]], "up")
					v["job"] = ob["id"]
					v["rank"] = maxi(0, int(v["rank"]) - 1)
					v["tenure"] = 0
					openings.erase(ob)
					break
		elif v.get("owns", "") == "":
			v["jobless_days"] += 1
		# evening classes when there's a school
		if school and int(v["edu"]) < 2 and v["age"] < 45.0 and sim.rng.randf() < 0.03:
			v["edu"] += 1
			sim.add_event("%s: diploma" % v["name"], "cap")
		# owners take a share of their business's profit
		if v.get("owns", "") != "" and sim.biz.has(v["owns"]):
			var ob2: Dictionary = sim.biz[v["owns"]]
			var take := clampf(float(ob2["profit_yday"]) * 0.2, 0.0, maxf(0.0, ob2["cash"] - 200.0))
			ob2["cash"] -= take
			v["money"] += take + 10.0
	_departures(openings, school)


func biz_name(id: String) -> String:
	return sim.biz.get(id, {}).get("name", id)


func _openings() -> Array:
	var out := []
	for b in sim.biz.values():
		if b["workers"] < b["jobs"] and not sim.lot_ribbon(b["id"]):
			out.append(b)
	return out


## A young adult moves into a home of their own if there's room.
func _maybe_move_out(v: Dictionary) -> void:
	var home := sim._free_house(1)
	if home == "" or sim.rng.randf() < 0.5:
		return
	var old := household_of(v)
	old["members"].erase(v["id"])
	var hh := {"id": _next_hh, "home": home, "last": v["last"], "members": [v["id"]]}
	_next_hh += 1
	households[hh["id"]] = hh
	v["hh"] = hh["id"]
	v["home"] = home
	sim.add_event("%s moved out" % v["name"], "house")


## Households leave for real reasons: no work for too long, no school for their children,
## deep unhappiness (handled in the simulation), very old age.
func _departures(openings: Array, school: bool) -> void:
	var gone := 0
	for hh in households.values():
		if gone >= 2:
			break
		var ms := members(hh)
		if ms.is_empty():
			continue
		var adults := ms.filter(func(m): return is_adult(m) and not is_retired(m))
		var jobless := adults.filter(func(m): return m["job"] == "" and m.get("owns", "") == "" and m["jobless_days"] >= 5)
		if not adults.is_empty() and jobless.size() == adults.size() and openings.filter(func(b): return can_work(jobless[0], b)).is_empty() and sim.rng.randf() < 0.3:
			gone += 1
			leave(hh, "%s family left: no work" % hh["last"], "briefcase")
			continue
		var kids := ms.filter(func(m): return is_child(m) and m["age"] >= 8.0)
		if not kids.is_empty() and not school and sim.day() >= 6 and sim.rng.randf() < 0.05:
			gone += 1
			leave(hh, "%s family left: no school" % hh["last"], "cap")
			continue
		if ms.size() == 1 and ms[0]["age"] >= 86.0 and sim.rng.randf() < 0.2:
			gone += 1
			leave(hh, "%s moved to a care home" % ms[0]["name"], "heart")


func members(hh: Dictionary) -> Array:
	var out := []
	for mid in hh.get("members", []):
		if by_id.has(mid) and not by_id[mid]["leaving"]:
			out.append(by_id[mid])
	return out


## The whole household leaves town.
func leave(hh: Dictionary, why: String, icon := "frown") -> void:
	var ms := members(hh)
	for m in ms:
		sim.send_away(m, "", false)
	sim.add_event(why, icon)
	sim.council.moved_out += ms.size() - 1


func forget(v: Dictionary) -> void:
	by_id.erase(v["id"])
	var hh := household_of(v)
	if not hh.is_empty():
		hh["members"].erase(v["id"])
		if hh["members"].is_empty():
			households.erase(hh["id"])


# ---------------------------------------------------------------- key actors: business owners

func owner_of(biz_id: String) -> Dictionary:
	for v in sim.villagers:
		if v.get("owns", "") == biz_id and not v["leaving"]:
			return v
	return {}


## Every private (NPC-run) business has an owner who lives in town, works in their
## business and walks around. When the town takes a business over, the owner remembers.
func _ensure_owners() -> void:
	for b in sim.biz.values():
		if b["type"] in ["office", "school"]:
			continue
		var o := owner_of(b["id"])
		if b["mode"] == "npc" and o.is_empty():
			var best := {}
			for v in sim.villagers:
				if is_adult(v) and not is_retired(v) and not v["leaving"] and v.get("owns", "") == "" and v.get("lobby", "") == "":
					if best.is_empty() or (int(v["edu"]) * 100 + v["money"]) > (int(best["edu"]) * 100 + best["money"]):
						best = v
			if best.is_empty():
				continue
			best["owns"] = b["id"]
			best["job"] = ""
			best["rank"] = 0
			best["rel"] = 0.55
		elif b["mode"] != "npc" and not o.is_empty():
			o["owns"] = ""
			o["ex_owner"] = b["id"]
			relate(o, -0.25)
			sim.add_event("%s %s is upset" % [o["name"], o["last"]], "frown")


func relate(v: Dictionary, d: float) -> void:
	v["rel"] = clampf(float(v.get("rel", 0.5)) + d, 0.0, 1.0)


func key_actors() -> Array:
	return sim.villagers.filter(func(v): return not v["leaving"] and (v.get("owns", "") != "" or v.get("lobby", "") != ""))


## All business owners react to a change in business tax.
func business_tax_changed(delta: float) -> void:
	for v in key_actors():
		relate(v, -delta * 3.0)


# ---------------------------------------------------------------- level of detail

func update_lod(delta: float) -> void:
	_lod_timer -= delta
	if _lod_timer > 0.0:
		return
	_lod_timer = 0.8
	if viewers.is_empty():
		viewers = [Vector3(0, 0, 4)]
	var cand := []
	for v in sim.villagers:
		var d := 1e9
		for p in viewers:
			d = minf(d, (v["pos"] as Vector3).distance_to(p))
		var key: bool = v.get("owns", "") != "" or v.get("lobby", "") != ""
		var lim := KEY_RANGE if key else (LOD_OUT if v["body"] else LOD_IN)
		if d < lim and not v.get("gone", false):
			cand.append([d - (60.0 if key else 0.0), v])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var keep := {}
	for i in mini(cand.size(), max_bodies):
		keep[cand[i][1]["id"]] = true
	for v in sim.villagers:
		var want := keep.has(v["id"])
		if want == v["body"]:
			continue
		v["body"] = want
		if not want and v["loc"] == "":
			# finish their trip at once: nobody is watching
			var path: PackedVector3Array = v["path"]
			if path.size() > 0:
				v["pos"] = path[path.size() - 1]
			v["pi"] = path.size()
			sim._arrive(v)


func body_count() -> int:
	var n := 0
	for v in sim.villagers:
		if v["body"]:
			n += 1
	return n


# ---------------------------------------------------------------- profiles (sent to one player on request)

func profile(id: int) -> Dictionary:
	var v: Dictionary = by_id.get(id, {})
	if v.is_empty():
		return {}
	var fam := []
	for m in members(household_of(v)):
		if m != v:
			fam.append({"id": m["id"], "name": m["name"], "age": int(m["age"])})
	var job := ""
	var job_name := ""
	if v["job"] != "":
		job = sim.biz.get(v["job"], {}).get("type", "")
		job_name = sim.biz.get(v["job"], {}).get("name", "")
	var out := {
		"id": id, "name": "%s %s" % [v["name"], v["last"]], "age": int(v["age"]), "fam": fam,
		"job": v["job"], "job_type": job, "job_name": job_name, "rank": v.get("rank", 0),
		"owns": v.get("owns", ""), "owns_name": sim.biz.get(v.get("owns", ""), {}).get("name", ""),
		"owns_type": sim.biz.get(v.get("owns", ""), {}).get("type", ""),
		"study": v.get("study", ""), "home": v["home"], "home_kind": "apartments" if sim.home_cap(v["home"]) > Simulation.HOUSE_CAPACITY else "house",
		"cls": income_class(v), "edu": v.get("edu", 0), "happy": snappedf(v["happy"], 0.01), "traits": v.get("traits", []),
		"money": roundi(v["money"]), "pay": roundi(pay_of(v)), "jobless_days": v.get("jobless_days", 0),
		"child": is_child(v), "retired": is_retired(v), "rel": snappedf(float(v.get("rel", 0.5)), 0.01),
		"key": v.get("owns", "") != "" or v.get("lobby", "") != "", "lobby": v.get("lobby", ""),
	}
	# what a mayor may do: hire or fire at town-run businesses
	var hire := []
	if v["job"] == "" and is_adult(v) and not is_retired(v) and v.get("owns", "") == "":
		for b in sim.biz.values():
			if b["mode"] == "mayor" and b["type"] != "office" and int(v.get("edu", 0)) >= People.job_edu(b["type"]) and not sim.lot_ribbon(b["id"]):
				hire.append({"id": b["id"], "type": b["type"]})
	out["hire"] = hire.slice(0, 4)
	out["can_fire"] = v["job"] != "" and sim.biz.get(v["job"], {}).get("mode", "") in ["mayor", "town"]
	if sim.politics != null:
		out.merge(sim.politics.profile_extra(v))
	return out


# ---------------------------------------------------------------- mayor actions

func apply_action(a: Dictionary, who: String) -> bool:
	var v: Dictionary = by_id.get(int(a.get("id", -1)), {})
	match a.get("type", ""):
		"hire_person":
			var b: Dictionary = sim.biz.get(a.get("biz", ""), {})
			if v.is_empty() or b.is_empty() or b["mode"] != "mayor" or v["job"] != "" or not is_adult(v):
				return true
			if int(v.get("edu", 0)) < People.job_edu(b["type"]):
				return true
			if b["workers"] >= b["jobs"]:
				b["jobs"] = mini(b["jobs"] + 1, 12)
			v["job"] = b["id"]
			v["tenure"] = 0
			v["fired_from"] = ""
			b["workers"] += 1
			v["happy"] = minf(1.0, v["happy"] + 0.1)
			sim.politics.on_hired(v)
			sim.add_event("%s hired %s at the %s" % [who, v["name"], b["name"]], "briefcase")
			sim.council.note("%s gets a job at the %s" % [v["name"], b["name"]], "briefcase", 2)
		"fire_person":
			if v.is_empty() or v["job"] == "":
				return true
			var b2: Dictionary = sim.biz.get(v["job"], {})
			if b2.get("mode", "") != "mayor":
				return true
			v["fired_from"] = v["job"]
			v["job"] = ""
			v["rank"] = 0
			v["happy"] = maxf(0.0, v["happy"] - 0.2)
			for m in members(household_of(v)):
				m["happy"] = maxf(0.0, m["happy"] - 0.05)
			b2["workers"] = maxi(0, b2["workers"] - 1)
			sim.politics.on_fired(v)
			sim.add_event("%s fired %s" % [who, v["name"]], "frown")
			sim.council.note("%s fires %s from the %s" % [who, v["name"], b2["name"]], "frown", 3)
		"ask":
			_ask(v, a.get("what", ""), who)
		_:
			return false
	sim.dirty = true
	return true


## Talking to a business owner: they say yes more often when they like you.
func _ask(v: Dictionary, what: String, who: String) -> void:
	if v.is_empty() or v.get("owns", "") == "" or not sim.biz.has(v["owns"]):
		return
	var b: Dictionary = sim.biz[v["owns"]]
	var rel: float = v.get("rel", 0.5)
	var ok := sim.rng.randf() < 0.2 + rel * 0.8
	match what:
		"jobs":
			if ok and b["jobs"] < 10:
				b["jobs"] += 1
				relate(v, -0.06)
				sim._assign_jobs()
				sim.add_event("%s: +1 job" % v["name"], "smile")
				sim.council.note("%s adds a job at the %s after talking to %s" % [v["name"], b["name"], who], "briefcase", 3)
			else:
				relate(v, -0.03)
				sim.add_event("%s: no" % v["name"], "frown")
		"cheap":
			if ok and b["type"] in Council.HAS_STRATEGY:
				sim.council.set_strategy(b, "cheap", "mayor")
				relate(v, -0.08)
				sim.add_event("%s: cheaper" % v["name"], "smile")
			else:
				relate(v, -0.03)
				sim.add_event("%s: no" % v["name"], "frown")
		"chat":
			if v.get("chat_day", -1) != sim.day():
				v["chat_day"] = sim.day()
				relate(v, 0.04)
			sim.add_event("%s: %s" % [v["name"], "nice chat" if rel > 0.4 else "hmph"], "smile" if rel > 0.4 else "meh")


func public() -> Dictionary:
	var grid := []
	for i in 9:
		grid.append(0)
	var adults := 0
	var kids := 0
	var retired := 0
	var names := {}
	var keys := []
	for v in sim.villagers:
		if v["leaving"]:
			continue
		if is_child(v):
			kids += 1
		else:
			adults += 1
			if is_retired(v):
				retired += 1
			grid[income_class(v) * 3 + int(v.get("edu", 0))] += 1
		if v["body"]:
			names[v["id"]] = v["name"]
		if v.get("owns", "") != "" or v.get("lobby", "") != "":
			keys.append({"id": v["id"], "name": "%s %s" % [v["name"], v["last"]], "owns": v.get("owns", ""), "lobby": v.get("lobby", ""), "rel": snappedf(float(v.get("rel", 0.5)), 0.01)})
	if home_cls.is_empty():
		update_home_cls(true)
	return {"people": {"home_cls": home_cls, "adults": adults, "kids": kids, "retired": retired, "households": households.size(),
		"grid": grid, "names": names, "keys": keys, "bodies": body_count(), "school": has_school()}}
