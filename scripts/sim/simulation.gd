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
var IMPORT := {"vegetables": 3.8, "milk": 2.8, "bread": 4.2, "household": 8.4, "wheat": 1.9}   # landed price from the best regional source (updated hourly)
var EXPORT := {"vegetables": 1.8, "milk": 1.4, "bread": 2.0, "household": 4.0, "wheat": 0.8}    # what the best regional buyer pays, after transport
const UPKEEP := {"farm": 25.0, "warehouse": 10.0, "store": 15.0, "bakery": 15.0, "greenhouse": 10.0,
	"hub": 15.0, "waterworks": 15.0, "power_plant": 15.0, "gasworks": 15.0, "datacenter": 15.0, "exchange": 10.0}
const MEALS_PER_DAY := 3.0
const GAME_MIN_PER_SEC := 1.2   # 1440 game minutes / 1200 real seconds = a 20-minute day
var BUILD_COSTS := {"house": 1500.0, "bakery": 3000.0, "greenhouse": 2200.0}
const BUILD_HOURS := 4.0
const PLANT_BUILD_HOURS := 6.0
const HOUSE_CAPACITY := 4
const START_POP := 16
const NAMES := ["Ava", "Ben", "Cleo", "Dan", "Ella", "Finn", "Gina", "Hugo", "Ida", "Jon", "Kira", "Leo", "Mia", "Nils", "Olga", "Paul", "Quinn", "Rosa", "Sam", "Tara", "Ugo", "Vera", "Wim", "Xena", "Yuri", "Zoe", "Amir", "Bea", "Carl", "Dina", "Emil", "Fay", "Gus", "Hana", "Ivo", "Jade"]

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
var infra: InfraSim
var region: RegionSim
var council: CouncilSim


func _ready() -> void:
	rng.randomize()
	doors = Layout.doors()
	graph = Layout.build_graph()
	_reset_budget()
	_init_businesses()
	for c in Infra.PLANTS:
		BUILD_COSTS[c] = Infra.PLANTS[c]["cost"]
	for l in Layout.LOTS:
		lots.append({"id": l["id"], "kind": "", "build_kind": "", "start": 0.0, "progress": 0.0, "dev": false, "size": l["size"], "road": l["road"]})
	infra = InfraSim.new(self)
	infra.setup()
	BUILD_COSTS["transport_hub"] = Region.HUB_COST
	region = RegionSim.new(self)
	region.setup()
	council = CouncilSim.new(self)
	for i in START_POP:
		var home := _free_house()
		if home == "":
			break
		villagers.append(_new_villager(home, doors[home], home))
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
		"id": next_id, "name": NAMES[rng.randi() % NAMES.size()], "home": home, "job": "",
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
	v["work_start"] = rng.randf_range(6.8, 8.2)
	v["work_end"] = rng.randf_range(16.0, 17.6)
	v["worked_today"] = false


func house_ids() -> Array:
	var out := []
	for h in Layout.HOUSES:
		out.append(h["id"])
	for l in lots:
		if l["kind"] == "house" and not l.get("ribbon", false):
			out.append(l["id"])
	return out


func lot_ribbon(id: String) -> bool:
	for l in lots:
		if l["id"] == id:
			return l.get("ribbon", false)
	return false


func capacity() -> int:
	return house_ids().size() * HOUSE_CAPACITY


func _free_house() -> String:
	var counts := {}
	for v in villagers:
		counts[v["home"]] = counts.get(v["home"], 0) + 1
	for h in house_ids():
		if counts.get(h, 0) < HOUSE_CAPACITY:
			return h
	return ""


func add_event(text: String, icon := "") -> void:
	_event_seq += 1
	events.append({"n": _event_seq, "t": clock(), "text": text, "icon": icon})
	if events.size() > 60:
		events.pop_front()
	dirty = true


func _reset_budget() -> void:
	budget_today = {"income_tax": 0.0, "sales_tax": 0.0, "business_tax": 0.0, "dividends": 0.0, "utility_bills": 0.0, "wages": 0.0, "upkeep": 0.0, "building": 0.0, "funding": 0.0, "utility_imports": 0.0, "subsidies": 0.0, "grants": 0.0}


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
	_move_villagers(delta)
	_move_trucks(delta)
	_decide_timer -= delta
	if _decide_timer <= 0.0:
		_decide_timer = 0.2
		var hf := hour()
		for v in villagers:
			_decide(v, hf)
		villagers = villagers.filter(func(v): return not v.get("gone", false))


func _hour_tick(h: int) -> void:
	_assign_jobs()
	_count_present()
	_produce(h)
	if h >= 6 and h <= 20:
		_store_restock()
		_bakery_supply()
	_store_pricing()
	if h == 15:
		_warehouse_export()
	if h == 9:
		_migration()
	_construction()
	infra.hour_tick(h)
	region.hour_tick(h)
	council.hour_tick(h)
	_needs_and_happiness()
	_record_history()
	for b in biz.values():
		b["stockouts_hour"] = {}


func _day_tick() -> void:
	budget_yday = budget_today.duplicate()
	_reset_budget()
	infra.day_tick()
	region.day_tick()
	council.day_tick()
	for b in biz.values():
		if b["type"] == "office":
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
	var upkeep := 20.0 + 3.0 * (house_ids().size() + 4)
	treasury -= upkeep
	budget_today["upkeep"] += upkeep
	for v in villagers:
		_new_schedule(v)
	add_event("Day %d" % day(), "sun")


# ---------------------------------------------------------------- villagers

func _visible(v: Dictionary) -> bool:
	return v["loc"] == "" or v["loc"] == "park" or v["loc"] == "store"


func _go(v: Dictionary, place: String, purpose: String, target = null) -> void:
	var to: Vector3 = target if target != null else doors.get(place, Layout.EDGE_EAST)
	v["path"] = Layout.route(graph, v["pos"], to, v["lane"])
	v["pi"] = 1
	v["loc"] = ""
	v["dest"] = place
	v["purpose"] = purpose


func _move_villagers(delta: float) -> void:
	var step := 1.45 * delta * clampf(speed, 1.0, 6.0)
	for v in villagers:
		if v["loc"] != "":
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
			v["loc"] = v["job"] if v["job"] != "" else v["home"]
		"shop":
			var queue := villagers.filter(func(x): return x["loc"] == "store").size()
			v["loc"] = "store"
			_shop(v)
			v["wait_until"] = minutes + 12.0 + queue * 2.0
			var door: Vector3 = doors["store"]
			v["pos"] = door + Vector3(1.6 + (queue % 8) * 0.85, 0, -0.9 + int(queue / 8) * 0.8)
			v["yaw"] = -PI / 2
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
	var needs_shop: bool = (v["food"] < 3.0 or v["supplies"] < 0.5) and v["money"] > 3.0
	var loc: String = v["loc"]
	if loc == "park":
		_go(v, v["home"], "home")
	elif loc == "store":
		if v["job"] != "" and not v["worked_today"] and h >= v["work_start"] and h < v["work_end"] - 0.5:
			_go(v, v["job"], "work")
		else:
			_go(v, v["home"], "home")
	elif v["job"] != "" and loc == v["job"]:
		if h >= v["work_end"] or h < 5.0:
			v["worked_today"] = true
			_pay_wage(v)
			if store_open and needs_shop:
				_go(v, "store", "shop")
			elif h < 19.5 and rng.randf() < 0.3:
				_go(v, "park", "stroll", Layout.PARK_POINTS[rng.randi() % Layout.PARK_POINTS.size()])
			else:
				_go(v, v["home"], "home")
	elif loc == v["home"]:
		if v["job"] != "" and not v["worked_today"] and h >= v["work_start"] and h < v["work_end"] - 0.5:
			_go(v, v["job"], "work")
		elif store_open and needs_shop and h < 20.5:
			_go(v, "store", "shop")
		elif h >= 9.0 and h < 19.5 and rng.randf() < 0.003:
			_go(v, "park", "stroll", Layout.PARK_POINTS[rng.randi() % Layout.PARK_POINTS.size()])
	else:
		_go(v, v["home"], "home")   # lost their job while at work, etc.


func _pay_wage(v: Dictionary) -> void:
	if not biz.has(v["job"]):
		return
	var b: Dictionary = biz[v["job"]]
	var wage: float = b["wage"]
	var paid := wage
	if b["type"] == "office":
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
	var bought := 0
	var richness := clampf(v["money"] / 150.0, 0.0, 1.0)
	for _u in want:
		var ranked := FOOD.duplicate()
		ranked.sort_custom(func(a, b): return v["pref"][a] * BASE[a] / st["prices"][a] > v["pref"][b] * BASE[b] / st["prices"][b])
		var first: String = ranked[0]
		_inc(st["demand_today"], first, 1.0)
		var got := false
		for g in ranked:
			if st["stock"][g] < 1.0:
				_inc(st["stockouts_today"], g, 1.0)
				_inc(st["stockouts_hour"], g, 1.0)
				continue
			var price: float = st["prices"][g]
			var willing: float = BASE[g] * (1.0 + 0.7 * richness) * (1.4 if v["food"] < 1.0 else 1.0)
			var cost := price * (1.0 + sales_tax)
			if cost > willing or cost > v["money"]:
				continue
			_sell(st, v, g, price, sales_tax)
			v["food"] += 1.0
			bought += 1
			got = true
			break
		if not got:
			break
	if v["supplies"] < 0.7:
		_inc(st["demand_today"], "household", 1.0)
		var hp: float = st["prices"]["household"]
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
	for v in villagers:
		v["food"] = maxf(0.0, v["food"] - MEALS_PER_DAY / 24.0)
		v["supplies"] = maxf(0.0, v["supplies"] - 1.0 / 72.0)
		var t := 0.5
		t += 0.12 if v["job"] != "" else -0.08
		t += 0.1 if v["food"] > 0.5 else -0.3
		t -= 0.1 if v["supplies"] <= 0.0 else 0.0
		t -= (taxes["income"] - 0.10) * 2.0 + (taxes["sales"] - 0.06) * 1.5
		t += (1.0 - idx) * 0.35
		t += 0.06 if v["money"] > 80.0 else (-0.1 if v["money"] < 15.0 else 0.0)
		t += 0.04 if treasury > 0.0 else -0.15
		t += infra.villager_mod(v)
		if v["job"] != "" and biz.has(v["job"]) and biz[v["job"]].get("manager", {}).get("trait", "") == "friendly":
			t += 0.04
		v["happy"] = lerpf(v["happy"], clampf(t, 0.0, 1.0), 0.12)


func _migration() -> void:
	var avg := avg_happiness()
	var free := capacity() - villagers.size()
	if avg > 0.55 and free > 0:
		var n := mini(free, 1 + (1 if avg > 0.68 else 0) + council.stage)
		for i in n:
			var v := add_newcomer()
			if v.is_empty():
				break
			add_event("%s moved in" % v["name"], "house")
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
		if v["sad_days"] >= 2 and left < 2:
			left += 1
			send_away(v, "%s left, unhappy" % v["name"])


func add_newcomer() -> Dictionary:
	var home := _free_house()
	if home == "":
		return {}
	var v := _new_villager(home, Layout.EDGE_EAST, "")
	v["money"] = 120.0
	villagers.append(v)
	_go(v, home, "home")
	council.moved_in += 1
	return v


func send_away(v: Dictionary, why: String) -> void:
	council.moved_out += 1
	v["leaving"] = true
	v["job"] = ""
	if v["loc"] != "":
		v["pos"] = doors.get(v["loc"], doors.get(v["home"], v["pos"]))
	_go(v, "edge", "leave", Layout.EDGE_EAST)
	add_event(why, "frown")


func _assign_jobs() -> void:
	for b in biz.values():
		var workers := villagers.filter(func(v): return v["job"] == b["id"] and not v["leaving"])
		while workers.size() > b["jobs"]:
			var w: Dictionary = workers.pop_back()
			w["job"] = ""
		b["workers"] = workers.size()
	var order := biz.values()
	order.sort_custom(func(a, b): return a["wage"] > b["wage"])
	for v in villagers:
		if v["job"] != "" or v["leaving"]:
			continue
		for b in order:
			if b["workers"] < b["jobs"]:
				v["job"] = b["id"]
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
		_spawn_truck(doors[b["id"]], doors["warehouse"], 1, cargo, "sell_to_depot", {"seller": b["id"]})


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
		_spawn_truck(doors["warehouse"], doors["store"], 1, local_cargo, "deliver", {"to": "store"})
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
			_spawn_truck(doors["warehouse"], doors[b["id"]], 1, {"wheat": q}, "deliver", {"to": b["id"]})
			need -= q
		if need > 0.0:
			var ip: float = IMPORT["wheat"]
			var qi := minf(need, floorf((b["cash"] - 40.0) / ip))
			if qi > 0.0:
				region.auto_import(b["id"], {"wheat": qi})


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


func _construction() -> void:
	for l in lots:
		if l["kind"] != "construction":
			continue
		var hours := PLANT_BUILD_HOURS if Infra.is_plant(l["build_kind"]) else BUILD_HOURS
		l["progress"] = clampf((minutes - l["start"]) / (hours * 60.0), 0.0, 1.0)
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
				add_event("Transport Hub ready  (%s)" % id, "scissors")
				continue
			match l["kind"]:
				"house":
					add_event("House ready  (%s)" % id, "scissors")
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

func _spawn_truck(from: Vector3, to: Vector3, kind: int, cargo: Dictionary, on_arrive: String, info: Dictionary) -> void:
	var path := Layout.route(graph, from, to, 1.8)
	trucks.append({"id": next_id, "path": path, "i": 1, "pos": from, "yaw": 0.0, "kind": kind, "cargo": cargo, "arrive": on_arrive, "info": info})
	next_id += 1


func _move_trucks(delta: float) -> void:
	var step := 10.0 * delta * clampf(speed, 1.0, 6.0)
	var done := []
	for t in trucks:
		var path: PackedVector3Array = t["path"]
		var i: int = t["i"]
		var pos: Vector3 = t["pos"]
		var remaining := step
		while remaining > 0.0 and i < path.size():
			var to := path[i] - pos
			var d := to.length()
			if d <= remaining:
				pos = path[i]
				remaining -= d
				i += 1
			else:
				pos += to / d * remaining
				t["yaw"] = lerp_angle(t["yaw"], atan2(to.x, to.z), 0.25)
				remaining = 0.0
		t["pos"] = pos
		t["i"] = i
		if i >= path.size():
			if not t.get("arrived", false):
				t["arrived"] = true
				_truck_arrived(t)
				if not t["arrive"] in ["sell_to_depot", "deliver"] or path.size() < 2:
					done.append(t)
					continue
				t["dwell_until"] = minutes + 8.0
				var q := 0
				for o in trucks:
					if o != t and o.get("arrived", false) and o["path"].size() > 0 and o["path"][o["path"].size() - 1].distance_to(path[path.size() - 1]) < 1.0:
						q += 1
				if q > 0:
					var d := (path[path.size() - 1] - path[path.size() - 2]).normalized()
					t["pos"] = path[path.size() - 1] - d * 7.5 * q
			elif minutes >= t["dwell_until"]:
				done.append(t)
	for t in done:
		trucks.erase(t)


func _truck_arrived(t: Dictionary) -> void:
	var cargo: Dictionary = t["cargo"]
	match t["arrive"]:
		"feed":
			for g in cargo:
				infra.feed_arrived(t["info"]["to"], cargo[g])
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
	if infra.apply_action(a, who, pid):
		return
	if region.apply_action(a, who):
		return
	if council.apply_action(a, who, pid):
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
					var cost: float = BUILD_COSTS[kind]
					if treasury < cost:
						add_event("Need %s" % UITheme.money(cost), "coin")
						break
					treasury -= cost
					budget_today["building"] += cost
					l["kind"] = "construction"
					l["build_kind"] = kind
					l["start"] = minutes
					l["progress"] = 0.0
					l["dev"] = false
					add_event("%s  %s  %dh" % [Infra.kind_name(kind), l["id"], int(PLANT_BUILD_HOURS if Infra.is_plant(kind) else BUILD_HOURS)], "hammer")
					council.note("%s orders a new %s" % [who, Infra.kind_name(kind).to_lower()], "hammer", 4)
		"speed":
			speed = clampf(float(a.get("value", 1.0)), 1.0, 10.0)
	dirty = true


func _set_tax(k: String, value: float, who: String) -> void:
	var old: float = taxes[k]
	taxes[k] = clampf(snappedf(value, 0.005), 0.0, 0.5)
	if absf(taxes[k] - old) < 0.001:
		return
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
		ids.append(v["id"])
		pos.append(v["pos"])
		yaw.append(v["yaw"])
		var h: float = v["happy"]
		var mood := 1 if h > 0.7 else (3 if h < 0.25 else (2 if h < 0.42 else 0))
		vis.append((1 if _visible(v) else 0) | (2 if v.get("bag", false) else 0) | (mood << 2))
	var tids := PackedInt32Array()
	var tpos := PackedVector3Array()
	var tyaw := PackedFloat32Array()
	var tkind := PackedByteArray()
	for t in trucks:
		tids.append(t["id"])
		tpos.append(t["pos"])
		tyaw.append(t["yaw"])
		tkind.append(t["kind"])
	return [hour(), ids, pos, yaw, vis, tids, tpos, tyaw, tkind]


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
		if v["job"] != "":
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
		for k in ["trucks", "rate", "trips_today", "strategy", "strategy_by", "manager"]:
			if b.has(k):
				out[k] = b[k]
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
	return out
