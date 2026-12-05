class_name Simulation
extends Node
## The village simulation. Runs only on the host; everyone else gets snapshots.
##
## Goods flow:  farm / greenhouse / bakery  ->  depot (warehouse)  ->  grocery store  ->  villagers
## Outside traders fill gaps (imports, pricier) and buy surplus (exports, cheaper).
## Prices react to supply and demand at the depot (scarcity) and the store (stock level and stockouts).

const FOOD := ["vegetables", "milk", "bread"]
const RETAIL := ["vegetables", "milk", "bread", "household"]
const BASE := {"vegetables": 4.4, "milk": 3.2, "bread": 5.2, "household": 12.0, "wheat": 1.6}      # what villagers think is a fair shop price
var IMPORT := {"vegetables": 3.8, "milk": 2.8, "bread": 4.2, "household": 8.4, "wheat": 1.9, "materials": 12.0}   # landed price from the best regional source (updated hourly)
var EXPORT := {"vegetables": 1.8, "milk": 1.4, "bread": 2.0, "household": 4.0, "wheat": 0.8}    # what the best regional buyer pays, after transport
const UPKEEP := {"farm": 25.0, "warehouse": 10.0, "store": 15.0, "bakery": 15.0, "greenhouse": 10.0,
	"hub": 15.0, "construction": 15.0, "waterworks": 15.0, "power_plant": 15.0, "gasworks": 15.0, "datacenter": 15.0, "exchange": 10.0}
const MEALS_PER_DAY := 3.0
const GAME_MIN_PER_SEC := 1.2   # 1440 game minutes / 1200 real seconds = a 20-minute day
var BUILD_COSTS := {"house": 1500.0, "bakery": 3000.0, "greenhouse": 2200.0, "apartments": 6000.0, "school": 4000.0}
const BUILD_HOURS := 4.0
const PLANT_BUILD_HOURS := 6.0
const HOUSE_CAPACITY := 6        # people in a house (one household)
const APT_CAPACITY := 30         # people in an apartment block
const APT_HOUSEHOLDS := 8
const START_APARTMENTS := "L5"   # the village starts with one apartment block
const TOWN_PAID := ["office", "school"]   # staff paid straight from the treasury

var minutes := 7.0 * 60.0
var speed := 1.0
var treasury := 8000.0
var taxes := {"income": 0.10, "sales": 0.06, "business": 0.15}
var biz := {}
var villagers: Array = []
var trucks: Array = []
var lots: Array = []
var events: Array = []
var hist := {}
var budget_today := {}
var budget_yday := {}
var doors := {}
var graph: AStar3D
var rng := RandomNumberGenerator.new()
var next_id := 1
var dirty := true
var _last_hour := -1
var _decide_timer := 0.0
var _event_seq := 0
var _store_queue := 0
var infra: InfraSim
var region: RegionSim
var council: CouncilSim
var people: PeopleSim
var builder: BuilderSim
var politics: PoliticsSim
var cargo: CargoSim


func _ready() -> void:
	rng.randomize()
	doors = Layout.doors()
	graph = Layout.build_graph()
	_reset_budget()
	_init_businesses()
	builder = BuilderSim.new(self)
	biz[Builder.ID] = builder.make_company()
	for c in Infra.PLANTS:
		BUILD_COSTS[c] = Infra.PLANTS[c]["cost"]
	for l in Layout.LOTS:
		lots.append({"id": l["id"], "kind": "", "build_kind": "", "start": 0.0, "progress": 0.0, "dev": false, "size": l["size"], "road": l["road"]})
	for l in lots:
		if l["id"] == START_APARTMENTS:
			l["kind"] = "apartments"
	infra = InfraSim.new(self)
	infra.setup()
	BUILD_COSTS["transport_hub"] = Region.HUB_COST
	cargo = CargoSim.new(self)
	region = RegionSim.new(self)
	region.setup()
	council = CouncilSim.new(self)
	people = PeopleSim.new(self)
	people.populate()
	politics = PoliticsSim.new(self)
	people.hour_tick(int(hour()))
	_assign_jobs()
	_last_hour = int(hour())
	council.setup()
	_record_history()
	add_event("Day 1", "sun")


# ---------------------------------------------------------------- time

func hour() -> float:
	return fmod(minutes / 60.0, 24.0)


func day() -> int:
	return int(minutes / 1440.0) + 1


func clock() -> String:
	var h := hour()
	return "Day %d %02d:%02d" % [day(), int(h), int(fmod(h * 60.0, 60.0))]


# ---------------------------------------------------------------- setup

func _new_biz(id: String, name: String, type: String, mode: String, cash: float, jobs: int, wage: float) -> Dictionary:
	return {
		"id": id, "name": name, "type": type, "mode": mode, "cash": cash, "jobs": jobs, "wage": wage,
		"stock": {}, "targets": {}, "prices": {}, "avg_cost": {}, "pending": {},
		"auto_price": true, "markup": 0.15,
		"revenue_today": 0.0, "costs_today": 0.0, "profit_yday": 0.0, "to_town_yday": 0.0,
		"sold_today": {}, "demand_today": {}, "stockouts_today": {}, "stockouts_hour": {},
		"produced_today": {}, "present": 0, "workers": 0, "short_wages": false,
	}


func _init_businesses() -> void:
	var office := _new_biz("office", "Town Hall", "office", "town", 0.0, 2, 40.0)
	biz["office"] = office

	var farm := _new_biz("farm", "Greenfield Farm", "farm", "npc", 800.0, 5, 28.0)
	farm["stock"] = {"vegetables": 0.0, "milk": 0.0, "wheat": 0.0}
	biz["farm"] = farm

	var wh := _new_biz("warehouse", "Village Depot", "warehouse", "coop", 1500.0, 1, 30.0)
	wh["markup"] = 0.35
	wh["stock"] = {"vegetables": 30.0, "milk": 20.0, "wheat": 20.0, "bread": 0.0, "household": 0.0}
	wh["targets"] = {"vegetables": 60.0, "milk": 40.0, "wheat": 40.0, "bread": 40.0, "household": 20.0}
	biz["warehouse"] = wh

	var st := _new_biz("store", "Corner Grocery", "store", "npc", 1200.0, 2, 30.0)
	st["stock"] = {"vegetables": 25.0, "milk": 20.0, "bread": 15.0, "household": 10.0}
	st["targets"] = {"vegetables": 40.0, "milk": 30.0, "bread": 30.0, "household": 15.0}
	st["prices"] = {"vegetables": 4.8, "milk": 3.6, "bread": 5.8, "household": 14.0}
	st["avg_cost"] = {"vegetables": 3.0, "milk": 2.2, "bread": 4.2, "household": 8.4}
	biz["store"] = st


func _new_villager(home: String, pos: Vector3, loc: String) -> Dictionary:
	var v := {
		"id": next_id, "name": People.FIRST[rng.randi() % People.FIRST.size()], "home": home, "job": "",
		"money": rng.randf_range(60, 120), "food": rng.randf_range(2.0, 6.0), "supplies": rng.randf_range(0.5, 2.0),
		"happy": 0.6, "loc": loc, "pos": pos, "yaw": 0.0, "path": PackedVector3Array(), "pi": 0,
		"purpose": "", "lane": rng.randf_range(4.2, 4.9), "wait_until": 0.0,
		"work_start": 7.0, "work_end": 17.0, "worked_today": false, "leaving": false, "sad_days": 0,
		"pref": {"vegetables": rng.randf_range(0.7, 1.3), "milk": rng.randf_range(0.7, 1.3), "bread": rng.randf_range(0.7, 1.3)},
	}
	next_id += 1
	_new_schedule(v)
	return v


func _new_schedule(v: Dictionary) -> void:
	if v.get("age", 30.0) < People.ADULT:
		v["work_start"] = rng.randf_range(7.6, 8.1)
		v["work_end"] = rng.randf_range(14.8, 15.4)
	else:
		v["work_start"] = rng.randf_range(6.8, 8.2)
		v["work_end"] = rng.randf_range(16.0, 17.6)
	v["worked_today"] = false


func house_ids() -> Array:
	var out := []
	for h in Layout.HOUSES:
		out.append(h["id"])
	for l in lots:
		if l["kind"] in ["house", "apartments"] and not l.get("ribbon", false):
			out.append(l["id"])
	return out


func home_cap(id: String) -> int:
	for l in lots:
		if l["id"] == id and l["kind"] == "apartments":
			return APT_CAPACITY
	return HOUSE_CAPACITY


func _home_slots(id: String) -> int:
	return APT_HOUSEHOLDS if home_cap(id) > HOUSE_CAPACITY else 1


func lot_ribbon(id: String) -> bool:
	for l in lots:
		if l["id"] == id:
			return l.get("ribbon", false)
	return false


func capacity() -> int:
	var n := 0
	for h in house_ids():
		n += home_cap(h)
	return n


## A home with room for a household of this size ("" if none).
func _free_house(size := 1) -> String:
	var counts := {}
	for v in villagers:
		if not v["leaving"]:
			counts[v["home"]] = counts.get(v["home"], 0) + 1
	var hhs := {}
	for hh in people.households.values():
		hhs[hh["home"]] = hhs.get(hh["home"], 0) + 1
	for h in house_ids():
		if counts.get(h, 0) + size <= home_cap(h) and hhs.get(h, 0) < _home_slots(h):
			return h
	return ""


func add_event(text: String, icon := "") -> void:
	_event_seq += 1
	events.append({"n": _event_seq, "t": clock(), "text": text, "icon": icon})
	if events.size() > 60:
		events.pop_front()
	dirty = true


func _reset_budget() -> void:
	budget_today = {"income_tax": 0.0, "sales_tax": 0.0, "business_tax": 0.0, "dividends": 0.0, "utility_bills": 0.0, "wages": 0.0, "upkeep": 0.0, "building": 0.0, "funding": 0.0, "utility_imports": 0.0, "subsidies": 0.0, "grants": 0.0, "pensions": 0.0}


# ---------------------------------------------------------------- main loop

func _process(delta: float) -> void:
	var dmin := delta * GAME_MIN_PER_SEC * speed
	minutes += dmin
	region.process(dmin)
	var h := int(hour())
	if h != _last_hour:
		var new_day := h == 0
		_last_hour = h
		if new_day:
			_day_tick()
		_hour_tick(h)
		dirty = true
	people.update_lod(delta)
	_move_villagers(delta)
	_move_trucks(delta)
	_decide_timer -= delta
	if _decide_timer <= 0.0:
		_decide_timer = 0.2
		var hf := hour()
		_store_queue = 0
		for v in villagers:
			if v["loc"] == "store":
				_store_queue += 1
		for v in villagers:
			_decide(v, hf)
		for v in villagers:
			if v.get("gone", false):
				people.forget(v)
		villagers = villagers.filter(func(v): return not v.get("gone", false))


func _hour_tick(h: int) -> void:
	people.hour_tick(h)
	_assign_jobs()
	_count_present()
	_produce(h)
	builder.hour_tick(h)
	_fleet_tick()
	if h >= 6 and h <= 20:
		_store_restock()
		_bakery_supply()
	_store_pricing()
	if h == 15:
		_warehouse_export()
	if h == 9:
		_migration()
	infra.hour_tick(h)
	region.hour_tick(h)
	council.hour_tick(h)
	_needs_and_happiness()
	politics.hour_tick(h)
	_record_history()
	for b in biz.values():
		b["stockouts_hour"] = {}


func _day_tick() -> void:
	budget_yday = budget_today.duplicate()
	_reset_budget()
	infra.day_tick()
	region.day_tick()
	council.day_tick()
	people.day_tick()
	builder.day_tick()
	politics.day_tick()
	for b in biz.values():
		if b["type"] in TOWN_PAID:
			continue
		var up: float = UPKEEP.get(b["type"], 10.0)
		b["cash"] -= up
		b["costs_today"] += up
		var profit: float = b["revenue_today"] - b["costs_today"]
		var to_town := 0.0
		match b["mode"]:
			"mayor":
				to_town = clampf(profit, 0.0, maxf(0.0, b["cash"] - 300.0))
				budget_today["dividends"] += to_town
			"coop":
				to_town = clampf(profit * 0.5, 0.0, maxf(0.0, b["cash"]))
				budget_today["dividends"] += to_town
			_:
				to_town = clampf(profit * taxes["business"], 0.0, maxf(0.0, b["cash"]))
				budget_today["business_tax"] += to_town
		b["cash"] -= to_town
		treasury += to_town
		b["profit_yday"] = profit
		b["to_town_yday"] = to_town
		b["revenue_today"] = 0.0
		b["costs_today"] = 0.0
		b["sold_today"] = {}
		b["demand_today"] = {}
		b["stockouts_today"] = {}
		b["produced_today"] = {}
		b["short_wages"] = false
		# NPC owners manage their own staff
		if b["mode"] == "npc":
			if b["cash"] < 150.0 and b["jobs"] > 1:
				b["jobs"] -= 1
				add_event("%s  -1 job" % b["name"], "person")
			elif b["cash"] > 2500.0 and b["jobs"] < 8:
				b["jobs"] += 1
				add_event("%s  +1 job" % b["name"], "person")
	var upkeep := 20.0 + 3.0 * (house_ids().size() + 4) + 30.0 * biz.values().filter(func(b): return b["type"] == "school").size()
	treasury -= upkeep
	budget_today["upkeep"] += upkeep
	for v in villagers:
		_new_schedule(v)
	add_event("Day %d" % day(), "sun")


# ---------------------------------------------------------------- villagers

func _visible(v: Dictionary) -> bool:
	return v["loc"] in ["", "park", "store", "protest", "picket"]


## People with a body walk along the roads and in and out through doors; the rest (far from
## every mayor) get there at once.
func _go(v: Dictionary, place: String, purpose: String, target = null) -> void:
	var prev: String = v["loc"]
	var to: Vector3 = target if target != null else doors.get(place, Layout.EDGE_EAST)
	v["dest"] = place
	v["purpose"] = purpose
	v["loc"] = ""
	if purpose == "shop" and place == "store":
		v["slot"] = _store_slot(v)
	if not v.get("body", false):
		v["path"] = PackedVector3Array([to])
		v["pi"] = 1
		v["pos"] = to
		_arrive(v)
		return
	var pts := PackedVector3Array()
	# out through the door they went in by
	var out_w := walk_of(prev) if prev != "" else PackedVector3Array()
	if out_w.size() >= 2:
		var inside: Vector3 = v["pos"] if prev == "store" else out_w[out_w.size() - 1]
		pts.append(inside)
		for k in range(out_w.size() - 2, -1, -1):
			pts.append(out_w[k])
		v["pos"] = inside
	else:
		pts.append(v["pos"])
	var in_w := walk_of(place) if target == null else PackedVector3Array()
	var goal: Vector3 = in_w[0] if in_w.size() > 0 else to
	var r := Layout.route(graph, pts[pts.size() - 1], goal, v["lane"])
	for k in range(1, r.size()):
		pts.append(r[k])
	for k in range(1, in_w.size()):
		pts.append(in_w[k])
	if purpose == "shop" and place == "store":
		pts.append(_store_spot(int(v["slot"])))
	elif v.get("job", "") == "store" and place == "store":
		pts.append(_staff_spot(v))
	v["path"] = pts
	v["pi"] = 1


var _walk_cache := {}


## The walk in through a place's door, outside to inside (empty if it has none).
func walk_of(place: String) -> PackedVector3Array:
	var kind := place_kind(place)
	var key := place + "|" + kind
	if not _walk_cache.has(key):
		_walk_cache[key] = Entrances.walk(place, kind) if kind != "" else PackedVector3Array()
	return _walk_cache[key]


## Shoppers queue inside the shop: three rows to the right of the till, then along the aisle.
func _store_slot(v: Dictionary) -> int:
	var used := {}
	for o in villagers:
		if o != v and o.has("slot") and (o["loc"] == "store" or (o["loc"] == "" and o["dest"] == "store" and o["purpose"] == "shop")):
			used[int(o["slot"])] = true
	var i := 0
	while used.has(i):
		i += 1
	return i


func _store_spot(slot: int) -> Vector3:
	var local: Vector3
	if slot < 18:
		local = Vector3(-3.4 + (slot % 6) * 0.8, 0, 3.4 - int(slot / 6) * 0.95)
	else:
		var k := slot - 18
		local = Vector3(-1.6 + (k % 5) * 0.8, 0, 0.6 - (int(k / 5) % 5) * 1.0)
	return Entrances.xf(Layout.STORE) * local


func _staff_spot(v: Dictionary) -> Vector3:
	var spots := [Vector3(-5.5, 0, 2.3), Vector3(4.8, 0, -1.5), Vector3(-4.8, 0, -3.0)]
	return Entrances.xf(Layout.STORE) * (spots[int(v["id"]) % spots.size()] as Vector3)


func _move_villagers(delta: float) -> void:
	var step := 1.45 * delta * clampf(speed, 1.0, 6.0)
	for v in villagers:
		if v["loc"] != "" or not v["body"]:
			continue
		var path: PackedVector3Array = v["path"]
		var i: int = v["pi"]
		var remaining := step
		var pos: Vector3 = v["pos"]
		while remaining > 0.0 and i < path.size():
			var to := path[i] - pos
			var d := to.length()
			if d <= remaining:
				pos = path[i]
				remaining -= d
				i += 1
			else:
				pos += to / d * remaining
				v["yaw"] = atan2(to.x, to.z)
				remaining = 0.0
		v["pos"] = pos
		v["pi"] = i
		if i >= path.size():
			_arrive(v)


func _arrive(v: Dictionary) -> void:
	if v["leaving"]:
		v["gone"] = true
		return
	match v["purpose"]:
		"work":
			var wp := people.workplace(v)
			v["loc"] = wp if wp != "" else v["home"]
		"shop":
			var queue: int = v.get("slot", _store_queue)
			_store_queue += 1
			v["loc"] = "store"
			_shop(v)
			v["wait_until"] = minutes + 12.0 + queue * 2.0
			if v.get("body", false):
				v["yaw"] = Layout.STORE["rot"] - PI / 2   # facing the till
			else:
				v["pos"] = _store_spot(queue)
		"stroll":
			v["loc"] = "park"
			v["wait_until"] = minutes + rng.randf_range(25.0, 80.0)
			v["yaw"] = rng.randf() * TAU
		_:
			v["loc"] = v["home"]
			v["bag"] = false


func _decide(v: Dictionary, h: float) -> void:
	if v["loc"] == "" or minutes < v["wait_until"]:
		return
	var store_open := h >= 7.0 and h < 21.0
	var adult: bool = v["age"] >= People.ADULT
	var needs_shop: bool = adult and v["money"] > 3.0 and (v["food"] < 3.0 or v["supplies"] < 0.5)
	var loc: String = v["loc"]
	var wp := people.workplace(v)
	var due: bool = wp != "" and not v["worked_today"] and h >= v["work_start"] and h < v["work_end"] - 0.5
	if loc == "park":
		_go(v, v["home"], "home")
	elif loc == "store":
		if due:
			_go(v, wp, "work")
		else:
			_go(v, v["home"], "home")
	elif wp != "" and loc == wp:
		if h >= v["work_end"] or h < 5.0:
			v["worked_today"] = true
			if v["job"] != "":
				_pay_wage(v)
			if adult and not needs_shop and v["money"] > 3.0:
				needs_shop = _kids_hungry(v)
			if store_open and needs_shop:
				_go(v, "store", "shop")
			elif h < 19.5 and rng.randf() < (0.5 if "social" in v["traits"] else 0.3):
				_go(v, "park", "stroll", Layout.PARK_POINTS[rng.randi() % Layout.PARK_POINTS.size()])
			else:
				_go(v, v["home"], "home")
	elif loc == v["home"]:
		if due:
			_go(v, wp, "work")
		elif store_open and h < 20.5 and (needs_shop or (adult and v["money"] > 3.0 and rng.randf() < 0.05 and _kids_hungry(v))):
			_go(v, "store", "shop")
		elif h >= 9.0 and h < 19.5 and rng.randf() < _stroll_chance(v):
			_go(v, "park", "stroll", Layout.PARK_POINTS[rng.randi() % Layout.PARK_POINTS.size()])
	else:
		_go(v, v["home"], "home")   # lost their job while at work, etc.


func _stroll_chance(v: Dictionary) -> float:
	var p := 0.003
	if v["age"] >= People.RETIRE or v["age"] < People.ADULT:
		p = 0.006
	if "social" in v["traits"]:
		p *= 1.8
	if "homebody" in v["traits"]:
		p *= 0.3
	return p


func _kids_hungry(v: Dictionary) -> bool:
	for k in people.dependents(v):
		if k["food"] < 3.0:
			return true
	return false


func _pay_wage(v: Dictionary) -> void:
	if not biz.has(v["job"]):
		return
	var b: Dictionary = biz[v["job"]]
	var wage: float = b["wage"] * (1.0 + People.RANK_PAY * int(v.get("rank", 0)))
	var paid := wage
	if b["type"] in TOWN_PAID:
		treasury -= wage
		budget_today["wages"] += wage
	else:
		paid = clampf(wage, 0.0, maxf(0.0, b["cash"]))
		b["cash"] -= paid
		b["costs_today"] += paid
		if paid < wage * 0.99:
			v["happy"] = maxf(0.0, v["happy"] - 0.08)
			if not b["short_wages"]:
				b["short_wages"] = true
				add_event("%s could not pay full wages! Consider funding it." % b["name"])
	var tax: float = paid * taxes["income"]
	v["money"] += paid - tax
	treasury += tax
	budget_today["income_tax"] += tax


func _shop(v: Dictionary) -> void:
	var st: Dictionary = biz["store"]
	if rng.randf() > infra.biz_factor(st):
		_inc(st["demand_today"], "vegetables", 1.0)
		v["happy"] = maxf(0.0, v["happy"] - 0.02)   # tills or card machine down
		return
	var sales_tax: float = taxes["sales"]
	var want := int(ceil(clampf(7.0 - v["food"], 0.0, 7.0)))
	if "thrifty" in v["traits"]:
		want = mini(want, 4)
	var bought := _buy_food(st, v, v, want, sales_tax)
	# parents shop for their children too
	for kid in people.dependents(v):
		var kw := int(ceil(clampf(5.0 - kid["food"], 0.0, 5.0)))
		if kw > 0:
			bought += _buy_food(st, v, kid, kw, sales_tax)
	if v["supplies"] < 0.7:
		_inc(st["demand_today"], "household", 1.0)
		var hp: float = st["prices"]["household"]
		var richness := clampf(v["money"] / 150.0, 0.0, 1.0)
		if st["stock"]["household"] < 1.0:
			_inc(st["stockouts_today"], "household", 1.0)
			_inc(st["stockouts_hour"], "household", 1.0)
		elif hp * (1.0 + sales_tax) <= BASE["household"] * (1.2 + 0.6 * richness) and hp * (1.0 + sales_tax) <= v["money"]:
			_sell(st, v, "household", hp, sales_tax)
			v["supplies"] += 1.0
	if want > 0 and bought == 0:
		v["happy"] = maxf(0.0, v["happy"] - 0.04)
	if bought > 0 or v["supplies"] >= 1.0:
		v["bag"] = true


## Buys up to want units of food; payer pays, eater eats.
func _buy_food(st: Dictionary, v: Dictionary, eater: Dictionary, want: int, sales_tax: float) -> int:
	var bought := 0
	var richness := clampf(v["money"] / 150.0, 0.0, 1.0)
	var picky := 1.25 if "foodie" in v["traits"] else 1.0
	for _u in want:
		var ranked := FOOD.duplicate()
		ranked.sort_custom(func(a, b): return eater["pref"][a] * BASE[a] / st["prices"][a] > eater["pref"][b] * BASE[b] / st["prices"][b])
		var first: String = ranked[0]
		_inc(st["demand_today"], first, 1.0)
		var got := false
		for g in ranked:
			if st["stock"][g] < 1.0:
				_inc(st["stockouts_today"], g, 1.0)
				_inc(st["stockouts_hour"], g, 1.0)
				continue
			var price: float = st["prices"][g]
			var willing: float = BASE[g] * (1.0 + 0.7 * richness) * (1.4 if eater["food"] < 1.0 else 1.0) / (0.85 if "thrifty" in v["traits"] else 1.0) * picky
			var cost := price * (1.0 + sales_tax)
			if cost > willing or cost > v["money"]:
				continue
			_sell(st, v, g, price, sales_tax)
			eater["food"] += 1.0
			bought += 1
			got = true
			break
		if not got:
			break
	return bought


func _sell(st: Dictionary, v: Dictionary, g: String, price: float, sales_tax: float) -> void:
	v["money"] -= price * (1.0 + sales_tax)
	st["cash"] += price
	st["revenue_today"] += price
	st["stock"][g] -= 1.0
	_inc(st["sold_today"], g, 1.0)
	treasury += price * sales_tax
	budget_today["sales_tax"] += price * sales_tax


func _inc(d: Dictionary, k: String, n: float) -> void:
	d[k] = d.get(k, 0.0) + n


func _needs_and_happiness() -> void:
	var st: Dictionary = biz["store"]
	var idx := 0.0
	for g in FOOD:
		idx += st["prices"][g] / BASE[g]
	idx /= FOOD.size()
	var school := people.has_school()
	for v in villagers:
		var child: bool = v["age"] < People.ADULT
		v["food"] = maxf(0.0, v["food"] - MEALS_PER_DAY / 24.0 * (0.7 if child else 1.0))
		v["supplies"] = maxf(0.0, v["supplies"] - 1.0 / 72.0)
		var t := 0.5
		if child:
			t += 0.1 if (school or v["age"] < People.SCHOOL_FROM) else -0.05
			t += 0.06
		elif v["age"] >= People.RETIRE or v.get("owns", "") != "":
			t += 0.1
		else:
			t += (0.12 + 0.02 * int(v.get("rank", 0))) if v["job"] != "" else -0.08 - minf(0.12, 0.02 * int(v.get("jobless_days", 0)))
		t += 0.1 if v["food"] > 0.5 else -0.3
		t -= 0.1 if v["supplies"] <= 0.0 else 0.0
		t -= (taxes["income"] - 0.10) * 2.0 + (taxes["sales"] - 0.06) * 1.5
		t += (1.0 - idx) * 0.35
		if not child:
			t += 0.06 if v["money"] > 80.0 else (-0.1 if v["money"] < 15.0 else 0.0)
		t += 0.04 if treasury > 0.0 else -0.15
		t += infra.villager_mod(v) * (1.5 if "green" in v["traits"] else 1.0)
		if v["job"] != "" and biz.has(v["job"]) and biz[v["job"]].get("manager", {}).get("trait", "") == "friendly":
			t += 0.04
		v["happy"] = lerpf(v["happy"], clampf(t, 0.0, 1.0), 0.12)


func _migration() -> void:
	var avg := avg_happiness()
	var free := capacity() - villagers.size()
	var open_jobs := 0
	for b in biz.values():
		open_jobs += maxi(0, b["jobs"] - b["workers"])
	if avg > 0.55 and free > 0:
		var n := mini(3, 1 + (1 if avg > 0.68 else 0) + (1 if open_jobs >= 3 else 0) + council.stage / 2)
		for i in n:
			var v := add_newcomer()
			if v.is_empty():
				break
			add_event("%s family moved in" % v["last"], "house")
	elif free <= 0 and avg > 0.6:
		add_event("Homes full", "house")
		council.note("Newcomers turned away: no homes", "house", 4, "full")
	var left := 0
	for v in villagers:
		if v["leaving"]:
			continue
		if v["happy"] < 0.28:
			v["sad_days"] += 1
		else:
			v["sad_days"] = 0
		if v["sad_days"] >= 2 and left < 2 and v["age"] >= People.ADULT:
			left += 1
			var hh := people.household_of(v)
			if hh.is_empty() or hh["members"].size() <= 1:
				send_away(v, "%s left, unhappy" % v["name"])
			else:
				people.leave(hh, "%s family left, unhappy" % v["last"])


## A new household arrives from the highway. Returns its first member ({} if no room).
func add_newcomer() -> Dictionary:
	var home := _free_house(2)
	if home == "":
		home = _free_house(1)
	if home == "":
		return {}
	var room := home_cap(home) - villagers.filter(func(x): return x["home"] == home and not x["leaving"]).size()
	var hh := people.new_household(home, true, mini(room, 6))
	for mid in hh["members"]:
		var m: Dictionary = people.by_id[mid]
		if m["age"] >= People.ADULT:
			m["money"] = 120.0
	council.moved_in += hh["members"].size()
	return people.by_id[hh["members"][0]]


func send_away(v: Dictionary, why: String, event := true) -> void:
	council.moved_out += 1
	v["leaving"] = true
	v["job"] = ""
	v["owns"] = ""
	if v["loc"] != "":
		v["pos"] = doors.get(v["loc"], doors.get(v["home"], v["pos"]))
	_go(v, "edge", "leave", Layout.EDGE_EAST)
	if event and why != "":
		add_event(why, "frown")


## Businesses hire from the real population. Too many staff: the newest go first.
func _assign_jobs() -> void:
	for b in biz.values():
		var workers := villagers.filter(func(v): return v["job"] == b["id"] and not v["leaving"])
		if workers.size() > b["jobs"]:
			workers.sort_custom(func(x, y): return x.get("tenure", 0) > y.get("tenure", 0))
			while workers.size() > b["jobs"]:
				var w: Dictionary = workers.pop_back()
				w["job"] = ""
				w["rank"] = 0
				w["happy"] = maxf(0.0, w["happy"] - 0.1)
		b["workers"] = workers.size()
	var order := biz.values().filter(func(b): return not lot_ribbon(b["id"]))
	order.sort_custom(func(a, b): return a["wage"] > b["wage"])
	for v in villagers:
		if v["job"] != "" or v["leaving"] or v["age"] < People.ADULT or v["age"] >= People.RETIRE or v.get("owns", "") != "":
			continue
		for b in order:
			if b["workers"] < b["jobs"] and people.can_work(v, b):
				v["job"] = b["id"]
				v["tenure"] = 0
				b["workers"] += 1
				break


func _count_present() -> void:
	for b in biz.values():
		b["present"] = 0
	for v in villagers:
		if v["job"] != "" and v["loc"] == v["job"] and biz.has(v["job"]):
			biz[v["job"]]["present"] += 1


func avg_happiness() -> float:
	if villagers.is_empty():
		return 0.0
	var s := 0.0
	for v in villagers:
		s += v["happy"]
	return s / villagers.size()


# ---------------------------------------------------------------- businesses

func _produce(h: int) -> void:
	for b in biz.values():
		if not b["type"] in ["farm", "greenhouse", "bakery"]:
			continue
		if lot_ribbon(b["id"]):
			continue
		var n: float = b["present"] * infra.biz_factor(b) * council.produce_mult(b)
		match b["type"]:
			"farm":
				if h >= 6 and h < 18 and n > 0:
					_add_output(b, "vegetables", n * 0.8)
					_add_output(b, "milk", n * 0.5)
					_add_output(b, "wheat", n * 0.8)
				if _stock_sum(b, ["vegetables", "milk", "wheat"]) >= 25.0 or (h == 18 and _stock_sum(b, ["vegetables", "milk", "wheat"]) > 0.0):
					_ship_to_depot(b, ["vegetables", "milk", "wheat"])
			"greenhouse":
				if h >= 6 and h < 20 and n > 0:
					_add_output(b, "vegetables", n * 1.2)
				if b["stock"].get("vegetables", 0.0) >= 15.0 or (h == 20 and b["stock"].get("vegetables", 0.0) > 0.0):
					_ship_to_depot(b, ["vegetables"])
			"bakery":
				if h >= 5 and h < 16 and n > 0:
					var batches := minf(snappedf(n * 0.3, 0.1), floorf(b["stock"].get("wheat", 0.0) / 2.0))
					if batches > 0.0:
						b["stock"]["wheat"] -= batches * 2.0
						_add_output(b, "bread", batches * 3.0)
				if b["stock"].get("bread", 0.0) >= 15.0 or (h == 16 and b["stock"].get("bread", 0.0) > 0.0):
					_ship_to_depot(b, ["bread"])


func _add_output(b: Dictionary, g: String, q: float) -> void:
	_inc(b["stock"], g, q)
	_inc(b["produced_today"], g, q)


func _stock_sum(b: Dictionary, goods: Array) -> float:
	var s := 0.0
	for g in goods:
		s += b["stock"].get(g, 0.0)
	return s


func _ship_to_depot(b: Dictionary, goods: Array) -> void:
	var cargo := {}
	for g in goods:
		var q := floorf(b["stock"].get(g, 0.0))
		if q > 0.0:
			cargo[g] = q
			b["stock"][g] -= q
	if not cargo.is_empty():
		_spawn_truck(b["id"], "warehouse", 1, cargo, "sell_to_depot", {"seller": b["id"]})


func depot_buy_price(g: String) -> float:
	var wh: Dictionary = biz["warehouse"]
	var scarcity := clampf(1.0 - wh["stock"].get(g, 0.0) / maxf(1.0, wh["targets"].get(g, 40.0)), 0.0, 1.0)
	return EXPORT[g] + (IMPORT[g] - EXPORT[g]) * (0.2 + 0.6 * scarcity)


func depot_sell_price(g: String) -> float:
	var wh: Dictionary = biz["warehouse"]
	return minf(depot_buy_price(g) * (1.0 + wh["markup"]), IMPORT[g] * 0.97)


func _store_restock() -> void:
	var st: Dictionary = biz["store"]
	var wh: Dictionary = biz["warehouse"]
	var local_cargo := {}
	var import_cargo := {}
	for g in RETAIL:
		var have: float = st["stock"][g] + st["pending"].get(g, 0.0)
		var target: float = st["targets"][g]
		if have >= target * 0.6:
			continue
		var need := ceilf(target - have)
		var q_local := minf(need, floorf(wh["stock"].get(g, 0.0)))
		if q_local > 0.0:
			var p := depot_sell_price(g)
			q_local = minf(q_local, floorf(st["cash"] / p))
			if q_local > 0.0:
				st["cash"] -= q_local * p
				st["costs_today"] += q_local * p
				wh["cash"] += q_local * p
				wh["revenue_today"] += q_local * p
				wh["stock"][g] -= q_local
				_inc(wh["sold_today"], g, q_local)
				_update_cost(st, g, q_local, p)
				local_cargo[g] = q_local
				need -= q_local
		if need > 0.0:
			var ip: float = IMPORT[g]
			var q_imp := minf(need, floorf((st["cash"] - 40.0) / ip))
			if q_imp > 0.0:
				import_cargo[g] = q_imp
	if not local_cargo.is_empty():
		for g in local_cargo:
			_inc(st["pending"], g, local_cargo[g])
		var sk := _delivery_kind("store")
		_spawn_truck(_delivery_from(sk), "store", sk, local_cargo, "deliver", {"to": "store"})
	if not import_cargo.is_empty():
		var what := region.auto_import("store", import_cargo)
		if what != "":
			add_event("Grocery imports " + what, "truck")


func _bakery_supply() -> void:
	var wh: Dictionary = biz["warehouse"]
	for b in biz.values():
		if b["type"] != "bakery":
			continue
		var have: float = b["stock"].get("wheat", 0.0) + b["pending"].get("wheat", 0.0)
		if have >= 12.0:
			continue
		var need := 24.0 - have
		var q := minf(need, floorf(wh["stock"].get("wheat", 0.0)))
		var p := depot_sell_price("wheat")
		q = minf(q, floorf(b["cash"] / p))
		if q > 0.0:
			b["cash"] -= q * p
			b["costs_today"] += q * p
			wh["cash"] += q * p
			wh["revenue_today"] += q * p
			wh["stock"]["wheat"] -= q
			_inc(wh["sold_today"], "wheat", q)
			_inc(b["pending"], "wheat", q)
			var bk := _delivery_kind(b["id"])
			_spawn_truck(_delivery_from(bk), b["id"], bk, {"wheat": q}, "deliver", {"to": b["id"]})
			need -= q
		if need > 0.0:
			var ip: float = IMPORT["wheat"]
			var qi := minf(need, floorf((b["cash"] - 40.0) / ip))
			if qi > 0.0:
				region.auto_import(b["id"], {"wheat": qi})


## Who carries a delivery from the depot: a free cargo company vehicle (it charges a fee), else the depot's truck.
func _delivery_kind(dest: String, want := "") -> int:
	var k := cargo.local_kind(dest, want)
	if k == 0:
		return 1
	cargo.charge(dest, k)
	return k


## Cargo company vehicles carry the depot's goods out from the hub's own docks.
func _delivery_from(kind: int) -> String:
	if Cargo.is_cargo_kind(kind):
		var hub := region.hub_biz()
		if not hub.is_empty():
			return hub["id"]
	return "warehouse"


func _update_cost(b: Dictionary, g: String, q: float, p: float) -> void:
	var have: float = maxf(0.0, b["stock"].get(g, 0.0)) + b["pending"].get(g, 0.0)
	var old: float = b["avg_cost"].get(g, p)
	b["avg_cost"][g] = (old * have + p * q) / maxf(1.0, have + q)


func _store_pricing() -> void:
	var st: Dictionary = biz["store"]
	if st["mode"] == "mayor" and not st["auto_price"]:
		return
	for g in RETAIL:
		var r: float = st["stock"][g] / maxf(1.0, st["targets"][g])
		var so: float = st["stockouts_hour"].get(g, 0.0)
		var c: float = st["avg_cost"].get(g, IMPORT[g])
		var tp: float = c * Council.STORE_MARGIN[Council.strategy_of(st)] * council.price_bias(st) * clampf(1.0 + 0.5 * (0.7 - r) + 0.06 * so, 0.85, 1.7)
		var p: float = st["prices"][g]
		p += (tp - p) * 0.3
		p = clampf(p, c * 1.02, BASE[g] * 2.0)
		st["prices"][g] = snappedf(p, 0.05)


func _warehouse_export() -> void:
	var wh: Dictionary = biz["warehouse"]
	var cargo := {}
	for g in wh["stock"]:
		var s: float = wh["stock"][g]
		var t: float = wh["targets"].get(g, 40.0)
		if s > t * 1.5:
			cargo[g] = floorf(s - t * 1.2)
	if not cargo.is_empty():
		var what := region.auto_export("warehouse", cargo)
		if what != "":
			add_event("Depot exports " + what, "truck")
			council.note("Depot exports " + what, "truck", 2, "export")


func _cargo_text(cargo: Dictionary) -> String:
	var parts := []
	for g in cargo:
		parts.append("%d %s" % [int(cargo[g]), g])
	return ", ".join(parts)


## Finishes lots whose construction project is done (the construction company sets progress).
func _construction() -> void:
	for l in lots:
		if l["kind"] != "construction":
			continue
		if l["progress"] >= 1.0:
			l["kind"] = l["build_kind"]
			var id: String = l["id"]
			var dev: bool = l.get("dev", false)
			if not Infra.is_plant(l["kind"]):
				l["ribbon"] = true
				l["ribbon_at"] = minutes
			if Infra.is_plant(l["kind"]):
				var pb := infra.make_plant(id, l["kind"], dev)
				biz[id] = pb
				_assign_jobs()
				add_event("%s ready  (%s)" % [pb["name"], id], "bolt")
				council.note("New %s in the Works Yard" % pb["name"], "bolt", 5)
				continue
			if l["kind"] == "transport_hub":
				biz[id] = region.make_hub(id, dev)
				council.set_strategy(biz[id], "balanced", "")
				_assign_jobs()
				_fleet_tick()
				add_event("Transport Hub ready  (%s)" % id, "scissors")
				continue
			match l["kind"]:
				"house":
					add_event("House ready  (%s)" % id, "scissors")
				"apartments":
					add_event("Apartments ready  (%s)" % id, "scissors")
				"school":
					var sc := _new_biz(id, "Village School", "school", "mayor", 0.0, 3, 34.0)
					biz[id] = sc
					add_event("School ready  (%s)" % id, "scissors")
				"bakery":
					var b := _new_biz(id, "Village Bakery", "bakery", "npc" if dev else "mayor", 600.0, 3, 30.0)
					b["stock"] = {"wheat": 10.0, "bread": 0.0}
					biz[id] = b
					council.set_strategy(b, "balanced", "")
					add_event("Bakery ready  (%s)" % id, "scissors")
				"greenhouse":
					var g := _new_biz(id, "Sunny Greenhouse", "greenhouse", "npc" if dev else "mayor", 400.0, 2, 28.0)
					g["stock"] = {"vegetables": 0.0}
					biz[id] = g
					council.set_strategy(g, "balanced", "")
					add_event("Greenhouse ready  (%s)" % id, "scissors")


# ---------------------------------------------------------------- trucks
# A truck drives road to road, lines up beside a bay, pulls (or backs) in, unloads, then goes
# on: to its next stop, back to its base, into a garage, or off down the highway. Depot trucks
# come out of the depot's roll-up door; hub trucks and builder vans park in their yards.

const TRUCK_DWELL := 6.0              # game minutes at a bay to load or unload
var _bay_users := {}                  # "place#idx" -> truck id
var _bay_cache := {}                  # "place|kind" -> bays (world)


## The kind of building at a place, as Entrances knows it.
func place_kind(id: String) -> String:
	if id in ["office", "store", "warehouse", "farm", Builder.ID]:
		return id
	if id.begins_with("h") and doors.has(id):
		return "house"
	for l in lots:
		if l["id"] == id:
			return l["kind"]
	return ""


func place_bays(id: String) -> Array:
	var kind := place_kind(id)
	var key := id + "|" + kind
	if not _bay_cache.has(key):
		_bay_cache[key] = Cargo.bays(id) if kind == "transport_hub" else Entrances.bays(id, kind)
	return _bay_cache[key]


## Sends a truck from one place to another. A place is a building or lot id, or a point
## (the edge of town, a road job). Returns the truck's id.
func _spawn_truck(from, to, kind: int, cargo: Dictionary, on_arrive: String, info: Dictionary) -> int:
	var home = _truck_home(kind, from, to)
	var legs := [to]
	var start = from
	if from is String and not (home is String and from == home):
		# goods to pick up: a truck comes for them from its base (or from the highway)
		legs = [from, to]
		start = home
	var t := {}
	if start is String:
		t = _parked_at(start, kind)
	if t.is_empty():
		t = {"id": next_id, "kind": kind, "pos": Vector3.ZERO, "yaw": 0.0, "path": PackedVector3Array(), "i": 0, "rev": {}, "at": {}}
		next_id += 1
		if start is String:
			_truck_at_base(t, start)
		else:
			t["pos"] = start
		trucks.append(t)
	t.merge({"cargo": cargo, "arrive": on_arrive, "info": info, "legs": legs, "job": to, "home": home, "done_job": false, "stage": "go"}, true)
	_truck_next(t)
	return t["id"]


func _truck_home(kind: int, from, to):
	match kind:
		1:
			return "warehouse"
		4:
			return Builder.ID
		3, 5, 6, 7, 8:
			var hub := region.hub_biz()
			if not hub.is_empty():
				return hub["id"]
	if to is Vector3:
		return to
	if from is Vector3:
		return from
	return Layout.EDGE_EAST


## Puts a new truck at its base: inside the garage if there is one, else in a free bay.
func _truck_at_base(t: Dictionary, place: String) -> void:
	if Cargo.is_cargo_kind(t["kind"]) and Cargo.levels.has(place):
		if not cargo.at_base(t, place):
			t["pos"] = Cargo.xf(place) * Vector3(0, 0, 4.0)
		return
	var bays := place_bays(place)
	if bays.is_empty():
		t["pos"] = doors.get(place, Layout.EDGE_EAST)
		return
	var idx := _pick_bay(place, t["id"])
	var b: Dictionary = bays[idx]
	t["yaw"] = b["yaw"]
	if b["garage"] != null:
		t["pos"] = b["garage"]
		t["at"] = {"place": place, "idx": idx, "bay": b, "inside": true}
	else:
		t["pos"] = b["pos"]
		t["at"] = {"place": place, "idx": idx, "bay": b}


func _parked_at(place: String, kind: int) -> Dictionary:
	for t in trucks:
		if t.get("stage", "") == "park" and t["kind"] == kind and t["at"].get("place", "") == place:
			return t
	return {}


func _bay_key(place: String, idx: int) -> String:
	return "%s#%d" % [place, idx]


## A free bay at a place (the least busy one if all are taken).
func _pick_bay(place: String, tid: int) -> int:
	var n := place_bays(place).size()
	var load := []
	load.resize(n)
	load.fill(0)
	for i in n:
		var u: int = _bay_users.get(_bay_key(place, i), -1)
		if u >= 0 and u != tid:
			load[i] += 1
	for o in trucks:
		if o["id"] != tid and o.get("target", {}).get("place", "") == place:
			load[int(o["target"]["idx"])] += 1
	var best := 0
	for i in n:
		if load[i] < load[best]:
			best = i
	return best


func _release_bay(t: Dictionary) -> void:
	var at: Dictionary = t["at"]
	if at.is_empty():
		return
	var key := _bay_key(at["place"], at["idx"])
	if _bay_users.get(key, -1) == t["id"]:
		_bay_users.erase(key)
	t["at"] = {}


## Starts the truck toward its next stop, or wraps up when there is none.
func _truck_next(t: Dictionary) -> void:
	if Cargo.is_cargo_kind(t["kind"]):
		cargo.truck_next(t)
		return
	if (t["legs"] as Array).is_empty():
		_truck_finish(t)
		return
	var dest = t["legs"].pop_front()
	var pts := PackedVector3Array([t["pos"]])
	var rev := {}
	var at: Dictionary = t["at"]
	if not at.is_empty():
		var b: Dictionary = at["bay"]
		if at.get("inside", false):
			pts.append(b["pos"])
		if b["curb"]:
			pts.append(b["exit"])
		else:
			pts.append(b["pre"])
			if not b["back"]:
				rev[pts.size() - 1] = true   # nosed in, so it backs out
	_release_bay(t)
	t["dest"] = dest
	t["target"] = {}
	var goal: Vector3
	if dest is String and not place_bays(dest).is_empty():
		var idx := _pick_bay(dest, t["id"])
		t["target"] = {"place": dest, "idx": idx}
		goal = place_bays(dest)[idx]["pre"]
	elif dest is String:
		goal = doors.get(dest, Layout.EDGE_EAST)
	else:
		goal = dest
	var r := Layout.route(graph, pts[pts.size() - 1], goal, 1.8)
	for k in range(1, r.size()):
		pts.append(r[k])
	t["path"] = pts
	t["i"] = 1
	t["rev"] = rev
	t["stage"] = "go"


func _truck_finish(t: Dictionary) -> void:
	var at: Dictionary = t["at"]
	if not at.is_empty() and at["place"] != "" and t["home"] is String and at["place"] == t["home"]:
		if Entrances.BASES.get(at["place"], "") == "garage" and at["bay"]["garage"] != null:
			_truck_enter(t, at["bay"])
		else:
			t["stage"] = "park"
		return
	if at.is_empty() and (t["pos"].distance_to(Layout.EDGE_EAST) < 4.0 or t["pos"].distance_to(Layout.EDGE_WEST) < 4.0):
		t["stage"] = "gone"
		return
	t["legs"] = [t["home"]]
	_truck_next(t)


## Backs (or drives) in through the roll-up door and is gone once inside.
func _truck_enter(t: Dictionary, b: Dictionary) -> void:
	t["path"] = PackedVector3Array([t["pos"], b["garage"]])
	t["i"] = 1
	t["rev"] = {1: b["back"]}
	t["stage"] = "enter"


## Lets a truck that waits on a job (a crew van at a site) go on to a place.
func truck_release(id: int, to) -> bool:
	for t in trucks:
		if t["id"] == id and t["stage"] == "hold":
			t["legs"] = [to]
			_truck_next(t)
			return true
	return false


func _move_trucks(delta: float) -> void:
	var step := 10.0 * delta * clampf(speed, 1.0, 6.0)
	var done := []
	for t in trucks:
		match t["stage"]:
			"go", "dock", "enter":
				if (cargo.drive(t, step) if Cargo.is_cargo_kind(t["kind"]) else _drive(t, step)):
					_truck_reached(t)
			"dwell":
				if not Cargo.is_cargo_kind(t["kind"]):
					t["yaw"] = lerp_angle(t["yaw"], t["at"]["bay"]["yaw"], 0.2)
				if minutes >= t["until"]:
					_truck_next(t)
			"wait":
				var tg: Dictionary = t["target"]
				if not _bay_users.has(_bay_key(tg["place"], tg["idx"])):
					_truck_dock(t)
			"park", "hold":
				if not t["at"].is_empty():
					t["yaw"] = lerp_angle(t["yaw"], t["at"]["bay"]["yaw"], 0.2)
		if t["stage"] == "gone":
			done.append(t)
	for t in done:
		_release_bay(t)
		trucks.erase(t)


## Moves a truck along its path. Reversed stretches keep the nose pointing away. True at the end.
func _drive(t: Dictionary, step: float) -> bool:
	var path: PackedVector3Array = t["path"]
	var i: int = t["i"]
	var pos: Vector3 = t["pos"]
	var remaining := step
	while remaining > 0.0 and i < path.size():
		var to := path[i] - pos
		var d := to.length()
		if d > 0.01:
			var yaw := atan2(to.x, to.z) + (PI if t["rev"].get(i, false) else 0.0)
			t["yaw"] = lerp_angle(t["yaw"], yaw, 0.25)
		if d <= remaining:
			pos = path[i]
			remaining -= d
			i += 1
		else:
			pos += to / d * remaining
			remaining = 0.0
	t["pos"] = pos
	t["i"] = i
	return i >= path.size()


func _truck_dock(t: Dictionary) -> void:
	if Cargo.is_cargo_kind(t["kind"]):
		cargo.truck_dock(t)
		return
	var tg: Dictionary = t["target"]
	var b: Dictionary = place_bays(tg["place"])[tg["idx"]]
	_bay_users[_bay_key(tg["place"], tg["idx"])] = t["id"]
	t["path"] = PackedVector3Array([t["pos"], b["pos"]])
	t["i"] = 1
	t["rev"] = {1: b["back"]}
	t["stage"] = "dock"


func _truck_reached(t: Dictionary) -> void:
	match t["stage"]:
		"enter":
			t["stage"] = "gone"
			return
		"go":
			var tg: Dictionary = t["target"]
			if not tg.is_empty():
				var busy: int = _bay_users.get(_bay_key(tg["place"], tg["idx"]), -1)
				if busy >= 0 and busy != t["id"]:
					# bay taken: wait in line behind it
					var b: Dictionary = place_bays(tg["place"])[tg["idx"]]
					var q := 0
					for o in trucks:
						if o != t and o["stage"] == "wait" and o["target"].get("place", "") == tg["place"]:
							q += 1
					var back: Vector3 = (b["pre"] - b["pos"]).normalized()
					if q > 0:
						t["pos"] = b["pre"] + back * 7.5 * q
					t["stage"] = "wait"
					return
				_truck_dock(t)
				return
			# a point, not a bay
			t["at"] = {}
			_truck_job(t)
		"dock":
			var tg2: Dictionary = t["target"]
			t["at"] = {"place": tg2["place"], "idx": tg2["idx"], "bay": place_bays(tg2["place"])[tg2["idx"]]}
			t["target"] = {}
			_truck_job(t)


## At a stop: unload if this is the job, then wait a while (or hold, for a crew on site).
func _truck_job(t: Dictionary) -> void:
	var dest = t["dest"]
	var job = t["job"]
	var is_job := false
	if dest is String and job is String:
		is_job = dest == job
	elif dest is Vector3 and job is Vector3:
		is_job = dest.distance_to(job) < 0.5
	if is_job and not t["done_job"]:
		t["done_job"] = true
		_truck_arrived(t)
		if t["arrive"] == "crew":
			t["stage"] = "hold"
			return
	elif dest is String and t["home"] is String and dest == t["home"] and (t["legs"] as Array).is_empty():
		_truck_finish(t)   # back at base, nothing to unload
		return
	if t["at"].is_empty():
		_truck_next(t)
		return
	t["stage"] = "dwell"
	t["until"] = minutes + TRUCK_DWELL


## Keeps the hub's parked trucks in step with the trucks it has free.
func _fleet_tick() -> void:
	var hub := region.hub_biz()
	if hub.is_empty():
		return
	if hub.has("fleet"):
		cargo.fleet_tick()
		return
	var id: String = hub["id"]
	var want := mini(region.hub_free(), place_bays(id).size())
	var mine := trucks.filter(func(t): return t["kind"] == 3 and t["stage"] in ["park", "dock", "go", "wait"] and (t["at"].get("place", "") == id or t.get("dest", "") is String and t.get("dest", "") == id))
	if mine.size() < want:
		var t := {"id": next_id, "kind": 3, "pos": Vector3.ZERO, "yaw": 0.0, "path": PackedVector3Array(), "i": 0, "rev": {}, "at": {},
			"cargo": {}, "arrive": "noop", "info": {}, "legs": [id], "job": id, "home": id, "done_job": true, "stage": "go"}
		next_id += 1
		_truck_at_base(t, id)
		trucks.append(t)
		if t["at"].get("inside", false):
			_truck_next(t)   # rolls out of the garage into a bay
		else:
			_bay_users[_bay_key(id, t["at"]["idx"])] = t["id"]
			t["legs"] = []
			t["stage"] = "park"
	elif mine.size() > want:
		for t2 in mine:
			if t2["stage"] == "park":
				if t2["at"]["bay"]["garage"] != null:
					_truck_enter(t2, t2["at"]["bay"])
				else:
					t2["stage"] = "gone"
				break


func _truck_arrived(t: Dictionary) -> void:
	var cargo: Dictionary = t["cargo"]
	match t["arrive"]:
		"feed":
			for g in cargo:
				infra.feed_arrived(t["info"]["to"], cargo[g])
		"crew":
			builder.crew_arrived(int(t["info"]["project"]))
		"deliver":
			var to: String = t["info"]["to"]
			if biz.has(to):
				var b: Dictionary = biz[to]
				for g in cargo:
					_inc(b["stock"], g, cargo[g])
					_inc(b["pending"], g, -cargo[g])
		"sell_to_depot":
			var seller_id: String = t["info"]["seller"]
			if not biz.has(seller_id):
				return
			var seller: Dictionary = biz[seller_id]
			var wh: Dictionary = biz["warehouse"]
			for g in cargo:
				var q: float = cargo[g]
				var p := depot_buy_price(g)
				var take := minf(q, floorf(wh["cash"] / p))
				if wh["stock"].get(g, 0.0) > wh["targets"].get(g, 40.0) * 1.3:
					take = 0.0   # depot is full, sell to outside buyers instead
				wh["cash"] -= take * p
				wh["costs_today"] += take * p
				_inc(wh["stock"], g, take)
				var rest := q - take
				var earned: float = (take * p + rest * EXPORT[g]) * council.sale_mult(seller)
				seller["cash"] += earned
				seller["revenue_today"] += earned
				_inc(seller["sold_today"], g, q)


# ---------------------------------------------------------------- mayor actions

func apply_action(a: Dictionary, who: String, pid := 1) -> void:
	if politics.blocked(a, pid):
		return
	if politics.apply_action(a, who, pid):
		return
	if infra.apply_action(a, who, pid):
		return
	if region.apply_action(a, who):
		return
	if council.apply_action(a, who, pid):
		return
	if people.apply_action(a, who):
		return
	if builder.apply_action(a, who):
		return
	var t: String = a.get("type", "")
	var b: Dictionary = biz.get(a.get("biz", ""), {})
	match t:
		"tax":
			var k: String = a.get("key", "")
			if taxes.has(k):
				_set_tax(k, taxes[k] + float(a.get("delta", 0.0)), who)
		"tax_set":
			if taxes.has(a.get("key", "")):
				_set_tax(a["key"], float(a.get("value", 0.1)), who)
		"mode":
			var m: String = a.get("mode", "")
			if not b.is_empty() and b["type"] != "office" and m in ["mayor", "coop", "npc"] and b["mode"] != m:
				b["mode"] = m
				if m == "npc":
					b.erase("manager")
				var txt := {"mayor": "%s: town-run", "coop": "%s: co-op", "npc": "%s: private"}
				add_event(txt[m] % b["name"], "person")
				council.note(txt[m] % b["name"], "person", 4, "mode:" + b["id"])
		"price":
			if not b.is_empty() and b["mode"] == "mayor" and b["prices"].has(a.get("good", "")):
				var g: String = a["good"]
				b["prices"][g] = maxf(0.05, snappedf(b["prices"][g] + float(a.get("delta", 0.0)), 0.05))
				b["auto_price"] = false
		"auto_price":
			if not b.is_empty() and b["mode"] == "mayor":
				b["auto_price"] = bool(a.get("on", true))
				add_event("%s turned automatic pricing %s at %s." % [who, "on" if b["auto_price"] else "off", b["name"]])
		"target":
			if not b.is_empty() and b["mode"] != "npc" and b["targets"].has(a.get("good", "")):
				var g2: String = a["good"]
				b["targets"][g2] = clampf(b["targets"][g2] + float(a.get("delta", 0.0)), 0.0, 400.0)
		"jobs":
			if not b.is_empty() and (b["mode"] != "npc"):
				b["jobs"] = clampi(b["jobs"] + int(a.get("delta", 0)), 0, 12)
				b["touched_day"] = day()
				_assign_jobs()
		"wage":
			if not b.is_empty() and (b["mode"] != "npc"):
				b["wage"] = clampf(b["wage"] + float(a.get("delta", 0.0)), 10.0, 150.0)
				b["touched_day"] = day()
		"markup":
			if not b.is_empty() and b["mode"] == "mayor":
				b["markup"] = clampf(snappedf(b["markup"] + float(a.get("delta", 0.0)), 0.01), 0.0, 1.0)
		"fund":
			if not b.is_empty() and b["type"] != "office":
				var amt := minf(float(a.get("amount", 0.0)), maxf(0.0, treasury))
				if amt > 0.0:
					treasury -= amt
					b["cash"] += amt
					budget_today["funding"] += amt
					var own := people.owner_of(b["id"])
					if not own.is_empty():
						people.relate(own, minf(0.15, amt / 4000.0))
					add_event("%s  +%s" % [b["name"], UITheme.money(amt)], "coin")
		"withdraw":
			if not b.is_empty() and b["mode"] in ["mayor", "coop"]:
				var amt2 := minf(float(a.get("amount", 0.0)), maxf(0.0, b["cash"]))
				if amt2 > 0.0:
					b["cash"] -= amt2
					treasury += amt2
					budget_today["dividends"] += amt2
					add_event("%s  -%s" % [b["name"], UITheme.money(amt2)], "coin")
		"build":
			var kind: String = a.get("kind", "")
			for l in lots:
				if l["id"] == a.get("lot", "") and l["kind"] == "" and BUILD_COSTS.has(kind):
					var problem := infra.build_problem(l["id"], kind)
					if not council.unlocked(kind):
						problem = Council.stage_name(1)
					if problem != "":
						add_event("%s: %s" % [l["id"], problem], "warn")
						break
					builder.order_lot(l, kind, "town", who)
		"speed":
			speed = clampf(float(a.get("value", 1.0)), 1.0, 10.0)
	dirty = true


func _set_tax(k: String, value: float, who: String) -> void:
	var old: float = taxes[k]
	taxes[k] = clampf(snappedf(value, 0.005), 0.0, 0.5)
	if absf(taxes[k] - old) < 0.001:
		return
	if k == "business":
		people.business_tax_changed(taxes[k] - old)
	var txt := "%s tax %s%%" % [k.capitalize(), String.num(taxes[k] * 100.0, 1).trim_suffix(".0")]
	add_event(txt, "tax")
	council.note(txt + (" (up)" if taxes[k] > old else " (down)"), "tax", 4, "tax:" + k)


# ---------------------------------------------------------------- snapshots for the network

func dynamic_packet() -> Array:
	var ids := PackedInt32Array()
	var pos := PackedVector3Array()
	var yaw := PackedFloat32Array()
	var vis := PackedByteArray()
	for v in villagers:
		if not v["body"]:
			continue
		ids.append(v["id"])
		pos.append(v["pos"])
		yaw.append(v["yaw"])
		var h: float = v["happy"]
		var mood := 1 if h > 0.7 else (3 if h < 0.25 else (2 if h < 0.42 else 0))
		var key: bool = v.get("owns", "") != "" or v.get("lobby", "") != ""
		vis.append((1 if _visible(v) else 0) | (2 if v.get("bag", false) else 0) | (mood << 2) | (16 if v["age"] < People.ADULT else 0) | (32 if key else 0) | (v.get("flag", 0) << 6))
	var tids := PackedInt32Array()
	var tpos := PackedVector3Array()
	var tyaw := PackedFloat32Array()
	var tkind := PackedByteArray()
	var taux := PackedFloat32Array()
	for t in trucks:
		tids.append(t["id"])
		tpos.append(t["pos"])
		tyaw.append(t["yaw"])
		tkind.append(t["kind"])
		taux.append(t.get("tyaw", t["yaw"]))
	return [hour(), ids, pos, yaw, vis, tids, tpos, tyaw, tkind, taux]


func _record_history() -> void:
	_push("treasury", treasury)
	_push("pop", float(villagers.size()))
	_push("happiness", avg_happiness() * 100.0)
	var st: Dictionary = biz["store"]
	for g in RETAIL:
		_push("price_" + g, st["prices"][g])
		_push("stock_" + g, st["stock"][g])
	var wh_total := 0.0
	for g in biz["warehouse"]["stock"]:
		wh_total += biz["warehouse"]["stock"][g]
	_push("depot_stock", wh_total)


func _push(key: String, value: float) -> void:
	if not hist.has(key):
		hist[key] = []
	hist[key].append(snappedf(value, 0.01))
	if hist[key].size() > 72:
		hist[key].pop_front()


func public_state() -> Dictionary:
	var employed := 0
	var money := 0.0
	var fed := 0
	for v in villagers:
		if v["job"] != "" or v.get("owns", "") != "":
			employed += 1
		money += v["money"]
		if v["food"] > 0.5:
			fed += 1
	var jobs_total := 0
	var bz := {}
	for b in biz.values():
		jobs_total += b["jobs"]
		var out := {}
		for k in ["id", "name", "type", "mode", "cash", "jobs", "wage", "stock", "targets", "prices", "avg_cost", "pending", "auto_price", "markup", "revenue_today", "costs_today", "profit_yday", "to_town_yday", "sold_today", "demand_today", "stockouts_today", "produced_today", "present", "workers"]:
			out[k] = b[k]
		if b.has("plant"):
			out["plant"] = b["plant"]
		for k in ["trucks", "rate", "trips_today", "strategy", "strategy_by", "manager", "tier", "teams", "prio", "level", "fleet"]:
			if b.has(k):
				out[k] = b[k]
		if b.has("fleet"):
			out["room"] = cargo.room(b)["why"] if b.get("level", 1) < Cargo.MAX_LEVEL else ""
		out["factor"] = snappedf(infra.biz_factor(b), 0.01)
		out["parcel"] = infra.parcel_of(b["id"])
		bz[b["id"]] = out
	var depot_prices := {}
	for g in biz["warehouse"]["targets"]:
		depot_prices[g] = [snappedf(depot_buy_price(g), 0.01), snappedf(depot_sell_price(g), 0.01)]
	var pop := villagers.size()
	var out := {
		"clock": clock(), "day": day(), "minutes": minutes, "hour": hour(), "speed": speed,
		"treasury": treasury, "taxes": taxes, "pop": pop, "cap": capacity(),
		"employed": employed, "jobs_total": jobs_total,
		"happiness": avg_happiness(), "avg_money": money / maxf(1, pop), "fed": float(fed) / maxf(1, pop),
		"biz": bz, "depot_prices": depot_prices,
		"lots": lots, "build_costs": BUILD_COSTS, "hist": hist, "events": events,
		"budget_today": budget_today, "budget_yday": budget_yday,
		"base": BASE, "import": IMPORT, "export": EXPORT, "trucks": trucks.size(),
		"price_idx": council._price_index(),
	}
	out.merge(infra.public())
	out.merge(region.public())
	out.merge(council.public())
	out.merge(people.public())
	out.merge(builder.public())
	out.merge(politics.public())
	return out
