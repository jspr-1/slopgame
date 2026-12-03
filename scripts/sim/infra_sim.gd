class_name InfraSim
extends RefCounted
## Zoning, roads, utility networks and utility plants. Runs on the host as part of the Simulation.
##
## Utilities are coverage per parcel, not simulated pipes: a parcel is either hooked up to a
## network or not, and each hour every network shares out what local plants and imports supply.

const PART_WEAR := [0.0075, 0.005]      # condition lost per hour at normal load
const MAINT_FACTOR := [1.0, 0.7, 0.45]
const LOCAL_COST := 0.75                # a local unit costs about this share of the fair price to make
const ESSENTIAL_LEAVE_HOURS := {"water": 18, "power": 30}
const POLLUTION_RANGE := 45.0
const DEV_ORDER := ["power", "water", "gas", "internet", "phone"]

var sim: Simulation
var parcels := {}
var roads := {}
var works: Array = []
var utils := {}
var carry := {}          # peer id (as text) -> {"item": "spare" or "feed", "lot": lot id, "what": label}
var _parcel_of := {}     # building id -> parcel id
var _work_seq := 0


func _init(s: Simulation) -> void:
	sim = s


func setup() -> void:
	for p in Layout.PARCELS:
		var hook := {}
		var served := {}
		var demand := {}
		var starts_hooked: bool = p["id"] in ["centre", "west", "east", "farmland"]
		for u in Infra.UTILS:
			hook[u] = starts_hooked and u in ["water", "power", "phone"]
			served[u] = 0.0
			demand[u] = 0.0
		parcels[p["id"]] = {"id": p["id"], "name": p["name"], "zone": p["zone"], "mixed": p["mixed"], "released": false,
			"hook": hook, "served": served, "demand": demand}
	for k in Layout.PLANNED_ROADS:
		roads[k] = {"built": false}
	for u in Infra.UTILS:
		utils[u] = {
			"price": snappedf(Infra.FAIR_PRICE[u] * 1.1, 0.005), "mayor_price": false,
			"import_on": u in ["water", "power", "phone"], "import_price": Infra.IMPORT_BASE[u], "import_out": 0,
			"demand": 0.0, "local": 0.0, "imported": 0.0, "unserved": 0.0, "exported": 0.0,
			"bills_today": 0.0, "import_cost_today": 0.0, "bills_yday": 0.0, "import_cost_yday": 0.0, "short_hours": 0,
		}


func parcel_of(id: String) -> String:
	if not _parcel_of.has(id):
		_parcel_of[id] = Layout.parcel_at(Layout.place_pos(id))
	return _parcel_of[id]


func built_roads() -> Array:
	var out := []
	for k in roads:
		if roads[k]["built"]:
			out.append(k)
	return out


func served(parcel: String, u: String) -> float:
	if not parcels.has(parcel):
		return 0.0
	return parcels[parcel]["served"][u] if parcels[parcel]["hook"][u] else 0.0


func plants() -> Array:
	return sim.biz.values().filter(func(b): return b.has("plant"))


# ---------------------------------------------------------------- per hour

func hour_tick(h: int) -> void:
	_works_tick(h)
	_market_tick()
	_npc_operators(h)
	var cons := _consumers()
	for u in Infra.UTILS:
		_distribute(u, cons)
	_bill(cons)
	_operator_prices()
	_plants_after_hour()
	_outage_moves()
	if h == 10:
		_developers()


func day_tick() -> void:
	for u in utils:
		var ut: Dictionary = utils[u]
		ut["bills_yday"] = ut["bills_today"]
		ut["import_cost_yday"] = ut["import_cost_today"]
		ut["bills_today"] = 0.0
		ut["import_cost_today"] = 0.0
	for b in plants():
		var pl: Dictionary = b["plant"]
		var m: float = Infra.MAINT_COST[pl["maint"]]
		b["cash"] -= m
		b["costs_today"] += m


## Every building that uses utilities: id, demand table, how many people/what share, parcel.
func _consumers() -> Array:
	var occ := {}
	for v in sim.villagers:
		if not v["leaving"]:
			occ[v["home"]] = occ.get(v["home"], 0) + 1
	var out := []
	for h in sim.house_ids():
		var n: int = occ.get(h, 0)
		if n > 0:
			out.append({"id": h, "type": "house", "scale": float(n) / Simulation.HOUSE_CAPACITY, "parcel": parcel_of(h)})
	for b in sim.biz.values():
		if Infra.DEMAND.has(b["type"]):
			out.append({"id": b["id"], "type": b["type"], "scale": 1.0, "parcel": parcel_of(b["id"])})
	return out


func _distribute(u: String, cons: Array) -> void:
	var need := {}
	for pid in parcels:
		need[pid] = 0.0
	for c in cons:
		if parcels.has(c["parcel"]):
			need[c["parcel"]] += Infra.DEMAND[c["type"]][u] * c["scale"]
	var left := {}
	var total := 0.0
	for pid in parcels:
		parcels[pid]["demand"][u] = need[pid]
		total += need[pid]
		left[pid] = need[pid] if parcels[pid]["hook"][u] else 0.0
	var local := 0.0
	var exported := 0.0
	for b in plants():
		var pl: Dictionary = b["plant"]
		if pl["util"] != u:
			continue
		var cap := plant_capacity(b)
		var fed := []
		var want := 0.0
		for pid in pl["districts"]:
			if pl["districts"][pid] and left.get(pid, 0.0) > 0.0:
				fed.append(pid)
				want += left[pid]
		var give := minf(cap, want)
		for pid in fed:
			left[pid] -= left[pid] / want * give
		var ex := maxf(0.0, cap - give) if pl["export"] else 0.0
		pl["given"] = give
		pl["exported"] = ex
		pl["cap_now"] = cap
		pl["load"] = (give + ex) / maxf(0.01, max_output(b))
		local += give
		exported += ex
		var info: Dictionary = Infra.PLANTS[b["type"]]
		if info["feed_rate"] > 0.0:
			pl["hopper"] = maxf(0.0, pl["hopper"] - (give + ex) * info["feed_rate"])
	var ut: Dictionary = utils[u]
	var imported := 0.0
	if ut["import_on"] and ut["import_out"] <= 0:
		for pid in left:
			imported += left[pid]
			left[pid] = 0.0
	var unserved := 0.0
	for pid in parcels:
		var pc: Dictionary = parcels[pid]
		if not pc["hook"][u]:
			pc["served"][u] = 0.0
			unserved += need[pid]
			continue
		unserved += left[pid]
		pc["served"][u] = 1.0 if need[pid] <= 0.0 else clampf(1.0 - left[pid] / need[pid], 0.0, 1.0)
	ut["demand"] = total
	ut["local"] = local
	ut["imported"] = maxf(0.0, imported)
	ut["unserved"] = maxf(0.0, unserved)
	# warn when areas that are hooked up don't get enough
	var hooked_short := 0.0
	var hooked_need := 0.0
	for pid in parcels:
		if parcels[pid]["hook"][u]:
			hooked_need += need[pid]
			hooked_short += maxf(0.0, left[pid])
	if hooked_need > 0.0 and hooked_short / hooked_need > 0.05:
		ut["short_hours"] += 1
		var hrs: int = ut["short_hours"]
		var pct := int(hooked_short / hooked_need * 100.0)
		if hrs == 1:
			sim.add_event("%s shortage: %d%% of what hooked-up homes and businesses need isn't supplied." % [Infra.UTIL_NAME[u], pct])
		elif hrs == 8 and u in Infra.ESSENTIAL:
			sim.add_event("%s has been short for 8 hours. People are getting angry and will start moving out." % Infra.UTIL_NAME[u])
	else:
		if ut["short_hours"] >= 2:
			sim.add_event("%s supply is back to normal." % Infra.UTIL_NAME[u])
		ut["short_hours"] = 0
	ut["exported"] = exported


## Residents and businesses pay for what they used. Local plants get paid for their share,
## the town gets the share it imported and pays the outside region for it.
func _bill(cons: Array) -> void:
	var collected := {}
	for u in Infra.UTILS:
		collected[u] = 0.0
	var residents := {}
	for v in sim.villagers:
		if not v["leaving"]:
			if not residents.has(v["home"]):
				residents[v["home"]] = []
			residents[v["home"]].append(v)
	for c in cons:
		for u in Infra.UTILS:
			var units: float = Infra.DEMAND[c["type"]][u] * c["scale"] * served(c["parcel"], u)
			if units <= 0.0:
				continue
			var cost: float = units * utils[u]["price"]
			if c["type"] == "house":
				var rs: Array = residents.get(c["id"], [])
				for v in rs:
					var share := minf(cost / rs.size(), maxf(0.0, v["money"]))
					v["money"] -= share
					collected[u] += share
			else:
				var b: Dictionary = sim.biz[c["id"]]
				if b["type"] == "office":
					sim.treasury -= cost
					collected[u] += cost
				else:
					var pay := minf(cost, maxf(0.0, b["cash"]))
					b["cash"] -= pay
					b["costs_today"] += pay
					collected[u] += pay
	for u in Infra.UTILS:
		var ut: Dictionary = utils[u]
		var delivered: float = ut["local"] + ut["imported"]
		var r: float = collected[u]
		if delivered > 0.0:
			for b in plants():
				var pl: Dictionary = b["plant"]
				if pl["util"] != u:
					continue
				var earn: float = r * pl["given"] / delivered + pl["exported"] * ut["import_price"] * Infra.EXPORT_FACTOR
				b["cash"] += earn
				b["revenue_today"] += earn
				sim._inc(b["sold_today"], u, pl["given"] + pl["exported"])
			var town_share: float = r * ut["imported"] / delivered
			var import_cost: float = ut["imported"] * ut["import_price"]
			sim.treasury += town_share - import_cost
			sim.budget_today["utility_bills"] += town_share
			sim.budget_today["utility_imports"] += import_cost
			ut["bills_today"] += r
			ut["import_cost_today"] += import_cost


func _market_tick() -> void:
	for u in utils:
		var ut: Dictionary = utils[u]
		var base: float = Infra.IMPORT_BASE[u]
		var p: float = ut["import_price"]
		p *= 1.0 + sim.rng.randf_range(-0.04, 0.04)
		p += (base - p) * 0.05
		ut["import_price"] = snappedf(clampf(p, base * 0.75, base * 1.7), 0.001)
		if ut["import_out"] > 0:
			ut["import_out"] -= 1
			if ut["import_out"] == 0 and ut["import_on"]:
				sim.add_event("Imported %s is flowing again." % Infra.UTIL_NAME[u].to_lower())
		elif ut["import_on"] and sim.rng.randf() < 0.006:
			ut["import_out"] = sim.rng.randi_range(3, 7)
			sim.add_event("Outage in the region: imported %s is cut for about %d hours! Local plants keep running." % [Infra.UTIL_NAME[u].to_lower(), ut["import_out"]])


func _operator_prices() -> void:
	for u in utils:
		var ut: Dictionary = utils[u]
		if ut["mayor_price"]:
			continue
		var fair: float = Infra.FAIR_PRICE[u]
		var delivered: float = ut["local"] + ut["imported"]
		var cost := fair * LOCAL_COST
		if delivered > 0.0:
			cost = (ut["local"] * fair * LOCAL_COST + ut["imported"] * ut["import_price"]) / delivered
		var target := cost * 1.25
		if ut["demand"] > 0.0 and ut["unserved"] / ut["demand"] > 0.05:
			target *= 1.15
		var p: float = ut["price"]
		p += (target - p) * 0.3
		ut["price"] = snappedf(clampf(p, fair * 0.6, fair * 3.0), 0.001)


# ---------------------------------------------------------------- plants

func max_output(b: Dictionary) -> float:
	var info: Dictionary = Infra.PLANTS[b["type"]]
	return info["capacity"] * (1.0 + 0.25 * b["plant"]["upgrades"])


func efficiency(pl: Dictionary) -> float:
	var worst := 1.0
	for p in pl["parts"]:
		worst = minf(worst, p["cond"])
	return 0.5 + 0.5 * worst


## What the plant could deliver this hour.
func plant_capacity(b: Dictionary) -> float:
	var pl: Dictionary = b["plant"]
	if pl["broken"]:
		return 0.0
	var info: Dictionary = Infra.PLANTS[b["type"]]
	var staff := 1.0 if b["workers"] > 0 else 0.5
	var cap: float = max_output(b) * pl["throttle"] * efficiency(pl) * staff
	if info["feed_rate"] > 0.0:
		cap = minf(cap, pl["hopper"] / info["feed_rate"])
	return cap


func make_plant(lot_id: String, kind: String, by_developer: bool) -> Dictionary:
	var info: Dictionary = Infra.PLANTS[kind]
	var b: Dictionary = sim._new_biz(lot_id, info["name"], kind, "npc" if by_developer else "mayor", 800.0, info["jobs"], info["wage"])
	var parts := []
	for n in info["parts"]:
		parts.append({"name": n, "cond": 1.0})
	var districts := {}
	for pid in parcels:
		if pid != "works":
			districts[pid] = by_developer and parcels[pid]["hook"][info["util"]]
	b["plant"] = {
		"util": info["util"], "parts": parts, "throttle": 0.6, "districts": districts,
		"hopper": 20.0 if info["feed_rate"] > 0.0 else 0.0, "pile": 30.0 if info["feed_rate"] > 0.0 else 0.0,
		"spares": 1, "maint": 1, "upgrades": 0, "export": true, "broken": false, "broken_hours": 0,
		"given": 0.0, "exported": 0.0, "cap_now": 0.0, "load": 0.0, "warned": [false, false],
	}
	return b


func _plants_after_hour() -> void:
	for b in plants():
		var pl: Dictionary = b["plant"]
		var info: Dictionary = Infra.PLANTS[b["type"]]
		if pl["broken"]:
			pl["broken_hours"] += 1
			if b["present"] > 0 and pl["spares"] > 0 and pl["broken_hours"] >= 4:
				_replace_worst(b)
				sim.add_event("Staff at the %s fitted a spare part. It is running again." % b["name"])
		elif pl["given"] + pl["exported"] > 0.0:
			var thr: float = pl["throttle"]
			var f: float = (0.4 + 1.2 * thr * thr) * MAINT_FACTOR[pl["maint"]]
			for i in pl["parts"].size():
				var part: Dictionary = pl["parts"][i]
				part["cond"] = maxf(0.0, part["cond"] - PART_WEAR[i % PART_WEAR.size()] * f * sim.rng.randf_range(0.8, 1.2))
				if part["cond"] < 0.25 and not pl["warned"][i]:
					pl["warned"][i] = true
					sim.add_event("The %s's %s is badly worn (%d%%). Replace it before it breaks." % [b["name"], part["name"].to_lower(), int(part["cond"] * 100)])
				if part["cond"] <= 0.0 and not pl["broken"]:
					pl["broken"] = true
					pl["broken_hours"] = 0
					sim.add_event("The %s broke down: its %s failed! Bring a spare part from the shelf inside." % [b["name"], part["name"].to_lower()])
		if info["feed_rate"] > 0.0:
			var low: bool = pl["hopper"] + pl["pile"] < 10.0
			if low and not pl.get("feed_warned", false):
				sim.add_event("The %s is almost out of %s. Order more in its manager's office." % [b["name"], info["feed"]])
			pl["feed_warned"] = low
		# staff top up the hopper when it runs low
		if info["feed_rate"] > 0.0 and b["present"] > 0 and pl["hopper"] < Infra.HOPPER_SIZE * 0.25 and pl["pile"] > 0.0:
			var amt := minf(pl["pile"], 2.0 * b["present"])
			pl["pile"] -= amt
			pl["hopper"] += amt
		pl["pile"] = snappedf(pl["pile"], 0.1)
		pl["hopper"] = snappedf(pl["hopper"], 0.01)


func _replace_worst(b: Dictionary) -> void:
	var pl: Dictionary = b["plant"]
	var wi := 0
	for i in pl["parts"].size():
		if pl["parts"][i]["cond"] < pl["parts"][wi]["cond"]:
			wi = i
	_fit_part(b, wi)
	pl["spares"] -= 1


func _fit_part(b: Dictionary, i: int) -> void:
	var pl: Dictionary = b["plant"]
	pl["parts"][i]["cond"] = 1.0
	pl["warned"][i] = false
	var still_broken := false
	for p in pl["parts"]:
		if p["cond"] <= 0.0:
			still_broken = true
	if pl["broken"] and not still_broken:
		pl["broken"] = false
		pl["broken_hours"] = 0


## NPC owners and co-op managers keep their plants supplied; NPC owners also run the controls.
func _npc_operators(h: int) -> void:
	for b in plants():
		if b["mode"] == "mayor":
			continue
		var pl: Dictionary = b["plant"]
		var info: Dictionary = Infra.PLANTS[b["type"]]
		if h == 8:
			if info["feed_rate"] > 0.0 and pl["pile"] < 20.0:
				_order_feed(b, "")
			if pl["spares"] < 1 and b["cash"] > Infra.SPARE_PRICE + 100.0:
				b["cash"] -= Infra.SPARE_PRICE
				b["costs_today"] += Infra.SPARE_PRICE
				pl["spares"] += 1
		if b["mode"] == "npc":
			var want := 0.0
			for pid in pl["districts"]:
				pl["districts"][pid] = parcels[pid]["hook"][pl["util"]]
				if pl["districts"][pid]:
					want += parcels[pid]["demand"][pl["util"]]
			pl["throttle"] = clampf(snappedf(want / maxf(1.0, max_output(b)) + 0.15, 0.05), 0.3, 0.8)
			pl["export"] = false


func _order_feed(b: Dictionary, who: String) -> void:
	var info: Dictionary = Infra.PLANTS[b["type"]]
	var cost: float = Infra.FEED_ORDER * info["feed_price"] + 20.0
	if b["cash"] < cost:
		if who != "":
			sim.add_event("The %s can't afford %d %s ($%d). Invest in it first." % [b["name"], int(Infra.FEED_ORDER), info["feed"], int(cost)])
		return
	b["cash"] -= cost
	b["costs_today"] += cost
	sim._spawn_truck(Layout.EDGE_EAST, sim.doors[b["id"]], 0, {info["feed"]: Infra.FEED_ORDER}, "feed", {"to": b["id"]})
	if who != "":
		sim.add_event("%s ordered %d %s for the %s ($%d). A truck is on its way." % [who, int(Infra.FEED_ORDER), info["feed"], b["name"], int(cost)])


func feed_arrived(lot: String, q: float) -> void:
	if sim.biz.has(lot) and sim.biz[lot].has("plant"):
		sim.biz[lot]["plant"]["pile"] += q


# ---------------------------------------------------------------- people and businesses

## Happiness change for a villager from their home's utilities, prices and nearby plants.
## Also counts outage hours, which can make people move out.
func villager_mod(v: Dictionary) -> float:
	var pid := parcel_of(v["home"])
	if not v.has("out"):
		v["out"] = {"water": 0, "power": 0}
	var t := 0.0
	var idx := 0.0
	var n := 0
	for u in Infra.UTILS:
		var hooked: bool = parcels.has(pid) and parcels[pid]["hook"][u]
		var s := served(pid, u)
		if u in Infra.ESSENTIAL:
			if s < 0.95:
				v["out"][u] += 1
			else:
				v["out"][u] = 0
			var hrs: int = v["out"][u]
			if hrs > 0:
				t -= minf(0.6, 0.08 + 0.025 * hrs) * (1.0 if u == "water" else 0.8)
		elif hooked:
			t += 0.03 if s >= 0.95 else -0.05
		if hooked:
			idx += utils[u]["price"] / Infra.FAIR_PRICE[u]
			n += 1
	if n > 0:
		t += clampf((1.0 - idx / n) * 0.15, -0.15, 0.05)
	var home := Layout.place_pos(v["home"])
	for b in plants():
		var pol: float = Infra.PLANTS[b["type"]]["pollution"]
		if pol <= 0.0 or b["plant"]["given"] + b["plant"]["exported"] <= 0.0:
			continue
		var d := home.distance_to(Layout.place_pos(b["id"]))
		if d < POLLUTION_RANGE:
			t -= pol * (1.0 - d / POLLUTION_RANGE)
	return t


func _outage_moves() -> void:
	var left := 0
	for v in sim.villagers:
		if v["leaving"] or left >= 1 or not v.has("out") or v["happy"] > 0.4:
			continue
		for u in ESSENTIAL_LEAVE_HOURS:
			if v["out"][u] >= ESSENTIAL_LEAVE_HOURS[u]:
				left += 1
				sim.send_away(v, "%s moved out: no %s at home for %d hours." % [v["name"], Infra.UTIL_NAME[u].to_lower(), v["out"][u]])
				break


## How well a business works with the utilities it has (1.0 = normal, above 1 = boosted).
func biz_factor(b: Dictionary) -> float:
	var needs: Dictionary = {
		"farm": {"water": ["need", 0.3], "power": ["boost", 0.15]},
		"store": {"power": ["need", 0.3], "internet": ["need", 0.85]},
		"bakery": {"power": ["need", 0.3], "gas": ["boost", 0.4]},
		"greenhouse": {"water": ["need", 0.3], "power": ["boost", 0.2]},
	}.get(b["type"], {})
	var pid := parcel_of(b["id"])
	var f := 1.0
	for u in needs:
		var s := served(pid, u)
		var n: Array = needs[u]
		if n[0] == "need":
			f *= lerpf(n[1], 1.0, s)
		else:
			f *= 1.0 + n[1] * s
	return f


# ---------------------------------------------------------------- zoning, roads, works

func lot_parcel(l: Dictionary) -> String:
	return parcel_of(l["id"])


## Why a kind can't be built on a lot ("" if it can).
func build_problem(lot_id: String, kind: String) -> String:
	var def := Layout.lot_by_id(lot_id)
	if def.is_empty():
		return "No such lot."
	if def["road"] != "" and not roads[def["road"]]["built"]:
		return "Build %s first." % Layout.PLANNED_ROADS[def["road"]]["name"]
	var pc: Dictionary = parcels.get(lot_parcel(def), {})
	if pc.is_empty() or pc["zone"] == "":
		return "Zone this area first (planning table in the Town Hall)."
	if not kind in Infra.allowed_kinds(pc["zone"], pc["mixed"]):
		return "Not allowed in a %s %s zone." % ["mixed" if pc["mixed"] else "strict", pc["zone"]]
	if Infra.is_plant(kind) and def["size"] != "large":
		return "Plants need a large lot."
	return ""


func _work_at(kind: String, key: String) -> Dictionary:
	for w in works:
		if w["kind"] == kind and w["key"] == key:
			return w
	return {}


func _start_work(kind: String, key: String, mode: String, who: String, label: String, pos: Vector3) -> void:
	if not _work_at(kind, key).is_empty():
		return
	var cost: float = Infra.HOOKUP_CREW_COST if kind == "hookup" else Infra.ROAD_CREW_COST
	if mode == "crew":
		if sim.treasury < cost:
			sim.add_event("Not enough money to hire a crew ($%d needed)." % int(cost))
			return
		sim.treasury -= cost
		sim.budget_today["building"] += cost
	_work_seq += 1
	works.append({"id": "w%d" % _work_seq, "kind": kind, "key": key, "mode": mode, "progress": 0.0, "label": label, "pos": pos})
	if mode == "crew":
		sim.add_event("%s hired a crew for %s ($%d)." % [who, label, int(cost)])
	else:
		sim.add_event("%s marked out %s to build by hand. Walk to the work site and hold E." % [who, label])


func _works_tick(h: int) -> void:
	if h < 7 or h >= 19:
		return
	for w in works:
		if w["mode"] == "crew":
			var hours: float = Infra.HOOKUP_HOURS if w["kind"] == "hookup" else Infra.ROAD_HOURS
			w["progress"] += 1.0 / hours
	_finish_works()


func _finish_works() -> void:
	var done := works.filter(func(w): return w["progress"] >= 1.0)
	for w in done:
		works.erase(w)
		if w["kind"] == "road":
			roads[w["key"]]["built"] = true
			sim.graph = Layout.build_graph(built_roads())
			sim.add_event("%s is finished! New plots along it can be built on." % Layout.PLANNED_ROADS[w["key"]]["name"])
		else:
			var bits: PackedStringArray = w["key"].split("|")
			parcels[bits[0]]["hook"][bits[1]] = true
			sim.add_event("%s is now hooked up to the %s network." % [parcels[bits[0]]["name"], Infra.UTIL_NAME[bits[1]].to_lower()])


func _developers() -> void:
	var houses_short: bool = sim.capacity() - sim.villagers.size() <= 2
	var count := {}
	for b in sim.biz.values():
		count[b["type"]] = count.get(b["type"], 0) + 1
	for l in sim.lots:
		if l["kind"] != "":
			continue
		var def := Layout.lot_by_id(l["id"])
		var pc: Dictionary = parcels.get(lot_parcel(def), {})
		if pc.is_empty() or not pc["released"] or pc["zone"] == "":
			continue
		if not (pc["hook"]["water"] and pc["hook"]["power"]):
			continue
		var kinds := Infra.allowed_kinds(pc["zone"], pc["mixed"]).filter(func(k): return build_problem(l["id"], k) == "")
		var pick := ""
		if "house" in kinds and houses_short:
			pick = "house"
		elif "bakery" in kinds and count.get("bakery", 0) == 0:
			pick = "bakery"
		elif "greenhouse" in kinds and count.get("greenhouse", 0) == 0:
			pick = "greenhouse"
		else:
			for u in DEV_ORDER:
				var has := false
				for b in plants():
					if b["plant"]["util"] == u:
						has = true
				if has or utils[u]["demand"] <= 0.0:
					continue
				for k in kinds:
					if Infra.is_plant(k) and Infra.PLANTS[k]["util"] == u:
						pick = k
						break
				if pick != "":
					break
		if pick == "":
			continue
		l["kind"] = "construction"
		l["build_kind"] = pick
		l["start"] = sim.minutes
		l["progress"] = 0.0
		l["dev"] = true
		sim.add_event("An NPC developer started building a %s on lot %s (%s)." % [Infra.kind_name(pick).to_lower(), l["id"], pc["name"]])
		return   # one new project a day


# ---------------------------------------------------------------- actions from mayors

## Returns true if the action was one of ours.
func apply_action(a: Dictionary, who: String, pid: int) -> bool:
	var t: String = a.get("type", "")
	var pc: Dictionary = parcels.get(a.get("parcel", ""), {})
	var b: Dictionary = sim.biz.get(a.get("lot", ""), {})
	var pl: Dictionary = b.get("plant", {})
	var me := str(pid)
	match t:
		"zone":
			var z: String = a.get("zone", "")
			if not pc.is_empty() and (z == "" or z in Infra.ZONES):
				pc["zone"] = z
				sim.add_event("%s zoned %s as %s." % [who, pc["name"], z if z != "" else "unzoned"])
		"zone_mixed":
			if not pc.is_empty():
				pc["mixed"] = bool(a.get("on", true))
				sim.add_event("%s made %s %s." % [who, pc["name"], "mixed-use (NPCs may open fitting businesses)" if pc["mixed"] else "strict (only the zoned use)"])
		"release":
			if not pc.is_empty():
				pc["released"] = bool(a.get("on", true))
				sim.add_event("%s %s %s." % [who, "released the empty plots in" if pc["released"] else "took back the plots in", pc["name"] + (" to NPC developers" if pc["released"] else "")])
		"hookup":
			var u: String = a.get("util", "")
			if not pc.is_empty() and u in Infra.UTILS and not pc["hook"][u]:
				var sp: Vector2 = Layout.parcel_by_id(pc["id"])["sign"]
				var off := Vector3(1.6 + Infra.UTILS.find(u) * 1.4, 0, 0)
				_start_work("hookup", pc["id"] + "|" + u, a.get("mode", "crew"), who, "the %s hookup for %s" % [Infra.UTIL_NAME[u].to_lower(), pc["name"]], Layout.to3(sp) + off)
		"road":
			var r: String = a.get("road", "")
			if roads.has(r) and not roads[r]["built"]:
				var rd: Dictionary = Layout.PLANNED_ROADS[r]
				var mid: Vector2 = (rd["a"] + rd["b"]) * 0.5
				_start_work("road", r, a.get("mode", "crew"), who, rd["name"], Layout.to3(mid))
		"crew":
			for w in works:
				if w["id"] == a.get("work", "") and w["mode"] == "hand":
					var cost: float = (Infra.HOOKUP_CREW_COST if w["kind"] == "hookup" else Infra.ROAD_CREW_COST) * (1.0 - w["progress"])
					if sim.treasury >= cost:
						sim.treasury -= cost
						sim.budget_today["building"] += cost
						w["mode"] = "crew"
						sim.add_event("%s hired a crew to finish %s ($%d)." % [who, w["label"], int(cost)])
		"work":
			for w in works:
				if w["id"] == a.get("work", ""):
					w["progress"] = minf(1.0, w["progress"] + Infra.HAND_RATE[w["kind"]])
			_finish_works()
		"util_price":
			var u2: String = a.get("util", "")
			if utils.has(u2):
				var ut: Dictionary = utils[u2]
				ut["mayor_price"] = true
				ut["price"] = clampf(snappedf(ut["price"] + float(a.get("delta", 0.0)), 0.005), 0.0, 2.0)
		"util_price_auto":
			if utils.has(a.get("util", "")):
				utils[a["util"]]["mayor_price"] = false
				sim.add_event("%s let the operators set the %s price again." % [who, Infra.UTIL_NAME[a["util"]].to_lower()])
		"util_import":
			if utils.has(a.get("util", "")):
				utils[a["util"]]["import_on"] = bool(a.get("on", true))
				sim.add_event("%s %s importing %s." % [who, "started" if utils[a["util"]]["import_on"] else "stopped", Infra.UTIL_NAME[a["util"]].to_lower()])
		"plant_throttle":
			if not pl.is_empty():
				pl["throttle"] = clampf(snappedf(pl["throttle"] + float(a.get("delta", 0.0)), 0.01), 0.0, 1.0)
		"plant_district":
			var d: String = a.get("district", "")
			if not pl.is_empty() and pl["districts"].has(d):
				pl["districts"][d] = not pl["districts"][d]
				if pl["districts"][d] and not parcels[d]["hook"][pl["util"]]:
					sim.add_event("%s connected %s at the %s, but that area has no %s hookup yet." % [who, parcels[d]["name"], b["name"], Infra.UTIL_NAME[pl["util"]].to_lower()])
		"plant_take":
			if not pl.is_empty() and not carry.has(me):
				var item: String = a.get("item", "")
				if item == "spare" and pl["spares"] > 0:
					pl["spares"] -= 1
					carry[me] = {"item": "spare", "lot": b["id"], "what": "a spare part"}
				elif item == "feed" and pl["pile"] >= 1.0:
					var q := minf(Infra.SACK, pl["pile"])
					pl["pile"] -= q
					carry[me] = {"item": "feed", "lot": b["id"], "what": "a sack of " + Infra.PLANTS[b["type"]]["feed"], "q": q}
			elif carry.has(me) and carry[me]["lot"] == b["id"]:
				_put_back(me)
		"plant_use":
			if not pl.is_empty() and carry.has(me):
				var c: Dictionary = carry[me]
				var tgt: String = a.get("target", "")
				if c["item"] == "feed" and tgt == "hopper" and c["lot"] == b["id"]:
					pl["hopper"] = minf(Infra.HOPPER_SIZE, pl["hopper"] + c.get("q", Infra.SACK))
					carry.erase(me)
				elif c["item"] == "spare" and tgt == "part":
					var i := int(a.get("idx", 0))
					if i >= 0 and i < pl["parts"].size():
						var was_broken: bool = pl["broken"]
						_fit_part(b, i)
						carry.erase(me)
						if was_broken and not pl["broken"]:
							sim.add_event("%s repaired the %s by hand. It is running again!" % [who, b["name"]])
		"drop":
			if carry.has(me):
				_put_back(me)
		"plant_order_feed":
			if not pl.is_empty() and Infra.PLANTS[b["type"]]["feed_rate"] > 0.0:
				_order_feed(b, who)
		"plant_buy_spare":
			if not pl.is_empty():
				if b["cash"] >= Infra.SPARE_PRICE:
					b["cash"] -= Infra.SPARE_PRICE
					b["costs_today"] += Infra.SPARE_PRICE
					pl["spares"] += 1
				else:
					sim.add_event("The %s can't afford a spare part ($%d)." % [b["name"], int(Infra.SPARE_PRICE)])
		"plant_maint":
			if not pl.is_empty() and b["mode"] != "npc":
				pl["maint"] = clampi(int(a.get("level", 1)), 0, 2)
		"plant_upgrade":
			if not pl.is_empty() and b["mode"] != "npc" and pl["upgrades"] < 3:
				if b["cash"] >= Infra.UPGRADE_PRICE:
					b["cash"] -= Infra.UPGRADE_PRICE
					b["costs_today"] += Infra.UPGRADE_PRICE
					pl["upgrades"] += 1
					sim.add_event("%s upgraded the %s: +25%% capacity." % [who, b["name"]])
				else:
					sim.add_event("The %s needs $%d in cash for an upgrade." % [b["name"], int(Infra.UPGRADE_PRICE)])
		"plant_export":
			if not pl.is_empty() and b["mode"] != "npc":
				pl["export"] = bool(a.get("on", true))
		_:
			return false
	sim.dirty = true
	return true


func _put_back(me: String) -> void:
	var c: Dictionary = carry[me]
	carry.erase(me)
	if sim.biz.has(c["lot"]) and sim.biz[c["lot"]].has("plant"):
		var pl: Dictionary = sim.biz[c["lot"]]["plant"]
		if c["item"] == "spare":
			pl["spares"] += 1
		else:
			pl["pile"] += c.get("q", Infra.SACK)


func forget_peer(pid: int) -> void:
	if carry.has(str(pid)):
		_put_back(str(pid))


func public() -> Dictionary:
	return {"parcels": parcels, "roads": roads, "works": works, "utils": utils, "carry": carry}
