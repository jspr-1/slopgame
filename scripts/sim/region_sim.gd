class_name RegionSim
extends RefCounted
## Regional markets, trade and cargo. Runs on the host as part of the Simulation.
##
## Every import and export is a shipment that travels the regional roads at truck speed.
## Prices drift slowly around their base (mostly stable), with a rare boom or bust.
## Shipments go by a hired transport firm, or by the town's own trucks from a transport hub.

const DRIFT := 0.006             # random price wobble per hour
const PULL := 0.04               # how fast prices go back to normal per hour
const EVENT_CHANCE := 1.0 / (24.0 * 6.0)   # about one boom or bust a week, somewhere in the country
const FIRM_DELAY_CHANCE := 0.006 # per hour on the road
const HUB_BREAKDOWN_CHANCE := 0.01
const IMPACT := 0.08             # a shipment of a full day's capacity moves the price by this much

var sim: Simulation
var nodes := {}                  # id -> {sell, buy, sell_target, buy_target, avail, want, yday_sell, yday_buy, event}
var ships: Array = []
var standing: Array = []
var transport := {}              # good -> "auto" (own trucks when free) or "firm"
var _seq := 0


func _init(s: Simulation) -> void:
	sim = s


func setup() -> void:
	for id in Region.NODES:
		var def: Dictionary = Region.NODES[id]
		if id == "village":
			continue
		var n := {"sell": {}, "buy": {}, "sell_target": {}, "buy_target": {}, "avail": {}, "want": {}, "yday_sell": {}, "yday_buy": {}, "trend": 1.0, "event": {}}
		for g in def["sells"]:
			n["sell"][g] = sim.rng.randf_range(0.96, 1.04)
			n["sell_target"][g] = 1.0
			n["avail"][g] = def["cap"]
			n["yday_sell"][g] = n["sell"][g]
		for g in def["buys"]:
			n["buy"][g] = sim.rng.randf_range(0.96, 1.04)
			n["buy_target"][g] = 1.0
			n["want"][g] = def["cap"]
			n["yday_buy"][g] = n["buy"][g]
		nodes[id] = n
	for g in Region.GOODS:
		transport[g] = "auto"
	update_reference_prices()


# ---------------------------------------------------------------- prices

func sell_price(node: String, g: String) -> float:
	return Region.NODES[node]["sells"][g] * nodes[node]["sell"][g] * nodes[node]["trend"]


func buy_price(node: String, g: String) -> float:
	return Region.NODES[node]["buys"][g] * nodes[node]["buy"][g] * nodes[node]["trend"]


## Per-unit price of buying q of g at node and having a firm bring it to the village.
func landed(node: String, g: String, q: float) -> float:
	return sell_price(node, g) + Region.firm_fee(Region.hours(node, "village"), q) / maxf(1.0, q)


## Per-unit money left after selling q of g at node and paying a firm to take it there.
func netback(node: String, g: String, q: float) -> float:
	return buy_price(node, g) - Region.firm_fee(Region.hours("village", node), q) / maxf(1.0, q)


## Where an NPC manager would buy g: cheap, but with a penalty for slow delivery.
func best_source(g: String, q: float) -> String:
	var best := ""
	var best_score := 1e9
	for id in nodes:
		if not Region.NODES[id]["sells"].has(g) or nodes[id]["avail"][g] < q:
			continue
		var score := landed(id, g, q) * (1.0 + 0.05 * Region.hours(id, "village"))
		if score < best_score:
			best_score = score
			best = id
	return best


func best_buyer(g: String, q: float) -> String:
	var best := ""
	var best_net := -1e9
	for id in nodes:
		if not Region.NODES[id]["buys"].has(g) or nodes[id]["want"][g] < q:
			continue
		var net := netback(id, g, q) / (1.0 + 0.02 * Region.hours("village", id))
		if net > best_net:
			best_net = net
			best = id
	return best


## Keeps the economy's outside prices (used by the depot and shop pricing) in step with the region.
func update_reference_prices() -> void:
	for g in sim.IMPORT:
		var src := best_source(g, Region.REF_QTY)
		if src != "":
			sim.IMPORT[g] = snappedf(landed(src, g, Region.REF_QTY), 0.01)
		var dst := best_buyer(g, 40.0)
		if dst != "":
			sim.EXPORT[g] = snappedf(maxf(0.1, netback(dst, g, 40.0)), 0.01)


func _drift() -> void:
	for id in nodes:
		var n: Dictionary = nodes[id]
		var cap: float = Region.NODES[id]["cap"]
		for side in ["sell", "buy"]:
			for g in n[side]:
				var m: float = n[side][g]
				var t: float = n[side + "_target"][g]
				m += (t - m) * PULL + sim.rng.randfn(0.0, DRIFT)
				n[side][g] = clampf(m, 0.6, 1.8)
		for g in n["avail"]:
			n["avail"][g] = minf(cap, n["avail"][g] + cap / 24.0)
		for g in n["want"]:
			n["want"][g] = minf(cap, n["want"][g] + cap / 24.0)
		var ev: Dictionary = n["event"]
		if not ev.is_empty() and sim.minutes >= ev["until"]:
			n[ev["side"] + "_target"][ev["good"]] = 1.0
			sim.add_event("%s: %s normal" % [Region.NODES[id]["name"], Region.good_name(ev["good"]).to_lower()], "map")
			n["event"] = {}


func _maybe_event() -> void:
	if sim.rng.randf() > EVENT_CHANCE:
		return
	var ids := nodes.keys().filter(func(i): return nodes[i]["event"].is_empty())
	if ids.is_empty():
		return
	var id: String = ids[sim.rng.randi() % ids.size()]
	var n: Dictionary = nodes[id]
	var nm: String = Region.NODES[id]["name"]
	var side: String = "sell" if sim.rng.randf() < 0.55 or n["buy"].is_empty() else "buy"
	var goods: Array = n[side].keys()
	if goods.is_empty():
		return
	var g: String = goods[sim.rng.randi() % goods.size()]
	var up := sim.rng.randf() < 0.5
	var factor := sim.rng.randf_range(1.35, 1.6) if up else sim.rng.randf_range(0.6, 0.75)
	n[side + "_target"][g] = factor
	var days := sim.rng.randi_range(2, 4)
	n["event"] = {"side": side, "good": g, "up": up, "until": sim.minutes + days * 1440.0}
	var gn := Region.good_name(g).to_lower()
	var text := ""
	if side == "sell":
		text = ("%s: %s scarce, pricey" if up else "%s: %s glut, cheap") % [nm, gn]
	else:
		text = ("%s pays more for %s" if up else "%s pays less for %s") % [nm, gn]
	n["event"]["text"] = text
	sim.add_event(text, "map")
	sim.council.note(text, "map", 3, "region:" + id)


# ---------------------------------------------------------------- per frame and per hour

func process(dmin: float) -> void:
	var done := []
	for s in ships:
		if sim.minutes < s["stall_until"]:
			s["moving"] = false
			continue
		s["moving"] = true
		if s["status"] == "broken":
			s["status"] = "late"
		s["dist"] = minf(s["total"], s["dist"] + Region.SPEED_KMH * dmin / 60.0)
		if not s["delivered"] and s["dist"] >= s["deliver_km"]:
			_deliver(s)
		if s["dist"] >= s["total"]:
			_finish(s)
			done.append(s)
	for s in done:
		ships.erase(s)
	if not done.is_empty():
		sim.dirty = true


func hour_tick(h: int) -> void:
	_drift()
	_maybe_event()
	for s in ships:
		if not s["moving"] or s["delivered"] and s["mode"] == "firm":
			continue
		if s["mode"] == "hub" and sim.rng.randf() < HUB_BREAKDOWN_CHANCE:
			s["status"] = "broken"
			s["stall_until"] = sim.minutes + sim.rng.randf_range(90.0, 180.0)
			s["delay_text"] = "Broken down"
			sim.add_event("Truck broke down", "truck")
		elif s["mode"] == "firm" and sim.rng.randf() < FIRM_DELAY_CHANCE:
			s["status"] = "late"
			s["stall_until"] = sim.minutes + sim.rng.randf_range(45.0, 120.0)
			s["delay_text"] = ["Roadworks", "Traffic", "Storm"][sim.rng.randi() % 3]
	if h == 8:
		_run_standing_orders()
	update_reference_prices()


func day_tick() -> void:
	for id in nodes:
		var n: Dictionary = nodes[id]
		for g in n["sell"]:
			n["yday_sell"][g] = n["sell"][g]
		for g in n["buy"]:
			n["yday_buy"][g] = n["buy"][g]
		# very slow ups and downs of a whole place (a city grows, a mine gets less rich)
		n["trend"] = clampf(n["trend"] + sim.rng.randfn(0.0, 0.006), 0.92, 1.08)
	var hub := hub_biz()
	if not hub.is_empty():
		var up: float = sim.cargo.upkeep(hub) if hub.has("fleet") else Region.HUB_TRUCK_UPKEEP * hub["trucks"]
		hub["cash"] -= up
		hub["costs_today"] += up


# ---------------------------------------------------------------- transport hub

func hub_biz() -> Dictionary:
	for b in sim.biz.values():
		if b["type"] == "hub":
			return b
	return {}


func hub_out() -> int:
	return ships.filter(func(s): return s["mode"] == "hub").size()


func hub_free() -> int:
	var hub := hub_biz()
	if hub.is_empty():
		return 0
	return maxi(0, mini(hub["trucks"], hub["workers"]) - hub_out())


func make_hub(id: String, by_developer: bool) -> Dictionary:
	var b := sim._new_biz(id, "Transport Hub", "hub", "npc" if by_developer else "mayor", 600.0, 2, 32.0)
	b["trucks"] = 2
	b["rate"] = 2.0
	b["trips_today"] = 0
	if Layout.lot_by_id(id).get("size", "small") == "large":
		sim.cargo.setup_hub(b)
	return b


func _hub_rate(hub: Dictionary) -> float:
	match hub["mode"]:
		"npc":
			return 3.0
		"coop":
			return maxf(hub["rate"], 2.4)
	return hub["rate"]


## Picks own trucks or a firm, and what it costs. Own trucks drive out and back, so they take longer.
func _plan(node: String, q: float, pref: String) -> Dictionary:
	var h := Region.hours("village", node)
	var hub := hub_biz()
	if pref != "firm" and not hub.is_empty() and hub_free() > 0:
		return {"mode": "hub", "fee": _hub_rate(hub) * h * 2.0, "fuel": Region.HUB_FUEL_PER_HOUR * h * 2.0, "hours": h}
	return {"mode": "firm", "fee": Region.firm_fee(h, q), "fuel": 0.0, "hours": h}


func quote(node: String, g: String, q: float, dir: String, pref: String) -> Dictionary:
	var p := _plan(node, q, pref)
	var price := sell_price(node, g) if dir == "in" else buy_price(node, g)
	p["price"] = price
	p["goods"] = price * q
	p["eta"] = p["hours"] * (2.0 if p["mode"] == "hub" and dir == "in" else 1.0)
	return p


# ---------------------------------------------------------------- orders

## Buys goods at a regional node for a business and ships them to the village.
## handler: "deliver" adds them to the business's stock, "feed" to a plant's sack pile.
func order_import(owner_id: String, cargo: Dictionary, node: String, who: String, handler := "deliver") -> String:
	if not nodes.has(node) or not sim.biz.has(owner_id):
		return "?"
	var b: Dictionary = sim.biz[owner_id]
	var q := 0.0
	var goods_cost := 0.0
	for g in cargo:
		if not Region.NODES[node]["sells"].has(g):
			return "No %s" % Region.good_name(g).to_lower()
		if nodes[node]["avail"][g] < cargo[g]:
			return "Only %d left" % int(nodes[node]["avail"][g])
		q += cargo[g]
		goods_cost += sell_price(node, g) * cargo[g]
	var plan := _plan(node, q, transport.get(cargo.keys()[0], "auto"))
	var total: float = goods_cost + plan["fee"]
	if b["cash"] < total:
		return "%s: need %s" % [b["name"], UITheme.money(total)]
	b["cash"] -= total
	b["costs_today"] += total
	for g in cargo:
		nodes[node]["avail"][g] -= cargo[g]
		nodes[node]["sell"][g] = minf(1.8, nodes[node]["sell"][g] + IMPACT * cargo[g] / Region.NODES[node]["cap"])
		if handler == "deliver":
			sim._update_cost(b, g, cargo[g], sell_price(node, g) + plan["fee"] / q)
			sim._inc(b["pending"], g, cargo[g])
	_pay_hub(plan)
	var legs := [node, "village"] if plan["mode"] == "firm" else ["village", node, "village"]
	var s := _new_ship(cargo, node, "in", plan, legs, b, who)
	s["value"] = goods_cost
	s["handler"] = handler
	s["deliver_km"] = s["total"]
	if plan["mode"] == "hub":
		_village_truck_out(hub_biz()["id"], node, sim.cargo.region_kind())
	return ""


## Sells goods from a business's stock at a regional node. Paid on delivery.
func order_export(owner_id: String, cargo: Dictionary, node: String, who: String) -> String:
	if not nodes.has(node) or not sim.biz.has(owner_id):
		return "?"
	var b: Dictionary = sim.biz[owner_id]
	var q := 0.0
	for g in cargo:
		if not Region.NODES[node]["buys"].has(g):
			return "No buyer"
		if b["stock"].get(g, 0.0) < cargo[g]:
			return "Only %d in stock" % int(b["stock"].get(g, 0.0))
		q += cargo[g]
	var plan := _plan(node, q, transport.get(cargo.keys()[0], "auto"))
	if b["cash"] < plan["fee"]:
		return "%s: need %s" % [b["name"], UITheme.money(plan["fee"])]
	b["cash"] -= plan["fee"]
	b["costs_today"] += plan["fee"]
	var value := 0.0
	for g in cargo:
		b["stock"][g] -= cargo[g]
		value += buy_price(node, g) * cargo[g]
	_pay_hub(plan)
	var legs := ["village", node] if plan["mode"] == "firm" else ["village", node, "village"]
	var s := _new_ship(cargo, node, "out", plan, legs, b, who)
	s["value"] = value
	s["deliver_km"] = Region.poly_length(Region.route("village", node))
	_village_truck_out(owner_id, node, sim.cargo.region_kind() if plan["mode"] == "hub" else 2, cargo)
	return ""


func _pay_hub(plan: Dictionary) -> void:
	if plan["mode"] != "hub":
		return
	var hub := hub_biz()
	hub["cash"] += plan["fee"] - plan["fuel"]
	hub["revenue_today"] += plan["fee"]
	hub["costs_today"] += plan["fuel"]
	hub["trips_today"] = hub.get("trips_today", 0) + 1


func _new_ship(cargo: Dictionary, node: String, dir: String, plan: Dictionary, legs: Array, owner: Dictionary, who: String) -> Dictionary:
	_seq += 1
	var total := 0.0
	for i in range(1, legs.size()):
		total += Region.poly_length(Region.route(legs[i - 1], legs[i]))
	var s := {
		"id": _seq, "cargo": cargo.duplicate(), "node": node, "dir": dir, "mode": plan["mode"], "fee": plan["fee"],
		"owner": owner["id"], "owner_name": owner["name"], "by": who, "legs": legs, "total": total, "dist": 0.0,
		"deliver_km": total, "delivered": false, "moving": true, "status": "ok", "stall_until": 0.0, "delay_text": "",
		"start": sim.minutes, "planned_h": plan["eta"] if plan.has("eta") else total / Region.SPEED_KMH, "value": 0.0, "handler": "deliver",
	}
	ships.append(s)
	sim.dirty = true
	return s


func _deliver(s: Dictionary) -> void:
	s["delivered"] = true
	var owner: Dictionary = sim.biz.get(s["owner"], {})
	if s["dir"] == "out":
		var nd: Dictionary = nodes[s["node"]]
		var paid := 0.0
		for g in s["cargo"]:
			paid += buy_price(s["node"], g) * s["cargo"][g]
			nd["want"][g] = maxf(0.0, nd["want"][g] - s["cargo"][g])
			nd["buy"][g] = maxf(0.6, nd["buy"][g] - IMPACT * s["cargo"][g] / Region.NODES[s["node"]]["cap"])
		s["value"] = paid
		if not owner.is_empty():
			owner["cash"] += paid
			owner["revenue_today"] += paid
			for g in s["cargo"]:
				sim._inc(owner["sold_today"], g, s["cargo"][g])
		return
	# imports: a village truck brings the goods from the edge of town to the door
	var side := Region.village_side(s["node"])
	var edge := Layout.EDGE_EAST if side == "east" else Layout.EDGE_WEST
	if owner.is_empty() or not sim.doors.has(s["owner"]):
		return
	var kind := sim.cargo.town_kind() if s["mode"] == "hub" else 0
	if s["handler"] == "feed":
		var amt := 0.0
		for g in s["cargo"]:
			amt += s["cargo"][g]
		sim._spawn_truck(edge, s["owner"], kind, {"feed": amt}, "feed", {"to": s["owner"]})
	else:
		sim._spawn_truck(edge, s["owner"], kind, s["cargo"], "deliver", {"to": s["owner"]})


func _finish(s: Dictionary) -> void:
	if not s["delivered"]:
		_deliver(s)
	if s["mode"] == "hub" and s["dir"] == "out":
		var hub := hub_biz()
		if not hub.is_empty() and sim.doors.has(hub["id"]):
			var edge := Layout.EDGE_EAST if Region.village_side(s["node"]) == "east" else Layout.EDGE_WEST
			sim._spawn_truck(edge, hub["id"], sim.cargo.region_kind(), {}, "noop", {})


func _village_truck_out(from_id: String, node: String, kind: int, cargo := {}) -> void:
	if not sim.doors.has(from_id):
		return
	var edge := Layout.EDGE_EAST if Region.village_side(node) == "east" else Layout.EDGE_WEST
	sim._spawn_truck(from_id, edge, kind, cargo, "noop", {})


func _run_standing_orders() -> void:
	for o in standing:
		var err := ""
		if o["dir"] == "in":
			err = order_import("warehouse", {o["good"]: o["qty"]}, o["node"], o["by"])
		else:
			var have: float = floorf(sim.biz["warehouse"]["stock"].get(o["good"], 0.0))
			if have < 1.0:
				continue
			err = order_export("warehouse", {o["good"]: minf(o["qty"], have)}, o["node"], o["by"])
		if err != "":
			sim.add_event("Daily order skipped", "warn")


# ---------------------------------------------------------------- automatic trade by NPC managers

## Buys what a business is short of from the best regional source, one shipment per source.
## Returns a short text of what was ordered (for news) or "".
func auto_import(owner_id: String, cargo: Dictionary, handler := "deliver") -> String:
	var by_node := {}
	for g in cargo:
		var src := best_source(g, cargo[g])
		if src == "":
			continue
		if not by_node.has(src):
			by_node[src] = {}
		by_node[src][g] = cargo[g]
	var parts := []
	for node in by_node:
		if order_import(owner_id, by_node[node], node, "", handler) == "":
			parts.append("%s from %s" % [sim._cargo_text(by_node[node]), Region.NODES[node]["name"]])
	return ", ".join(parts)


func auto_export(owner_id: String, cargo: Dictionary) -> String:
	var parts := []
	for g in cargo:
		var dst := best_buyer(g, cargo[g])
		if dst == "":
			continue
		if order_export(owner_id, {g: cargo[g]}, dst, "") == "":
			parts.append("%d %s to %s" % [int(cargo[g]), g, Region.NODES[dst]["name"]])
	return ", ".join(parts)


# ---------------------------------------------------------------- actions from mayors

func apply_action(a: Dictionary, who: String) -> bool:
	var t: String = a.get("type", "")
	match t:
		"trade":
			var node: String = a.get("node", "")
			var g: String = a.get("good", "")
			var q: float = clampf(float(a.get("qty", 0)), 1.0, 200.0)
			var dir: String = a.get("dir", "in")
			var wh: Dictionary = sim.biz["warehouse"]
			if not g in Region.DEPOT_GOODS or not nodes.has(node):
				return true
			if wh["mode"] == "npc":
				sim.add_event("Depot is private", "warn")
				return true
			var err := ""
			if dir == "in":
				err = order_import("warehouse", {g: q}, node, who)
				if err == "":
					sim.add_event("+%d %s  %s" % [int(q), Region.good_name(g).to_lower(), Region.NODES[node]["name"]], "truck")
					sim.council.note("%s buys %d %s from %s" % [who, int(q), Region.good_name(g).to_lower(), Region.NODES[node]["name"]], "truck", 3, "buy:" + g)
			else:
				err = order_export("warehouse", {g: q}, node, who)
				if err == "":
					sim.add_event("-%d %s  %s" % [int(q), Region.good_name(g).to_lower(), Region.NODES[node]["name"]], "truck")
					sim.council.note("%s sells %d %s to %s" % [who, int(q), Region.good_name(g).to_lower(), Region.NODES[node]["name"]], "truck", 3, "sell:" + g)
			if err != "":
				sim.add_event(err, "warn")
		"standing":
			var node2: String = a.get("node", "")
			var g2: String = a.get("good", "")
			if not nodes.has(node2) or not g2 in Region.DEPOT_GOODS:
				return true
			var existing := standing.filter(func(o): return o["node"] == node2 and o["good"] == g2 and o["dir"] == a.get("dir", "in"))
			if not existing.is_empty():
				for o in existing:
					standing.erase(o)
				sim.add_event("Daily %s stopped" % Region.good_name(g2).to_lower(), "truck")
			else:
				_seq += 1
				standing.append({"id": _seq, "node": node2, "good": g2, "qty": clampf(float(a.get("qty", 20)), 1.0, 200.0), "dir": a.get("dir", "in"), "by": who})
				sim.add_event("Daily %s%d %s  %s" % ["+" if a.get("dir", "in") == "in" else "-", int(a.get("qty", 20)), Region.good_name(g2).to_lower(), Region.NODES[node2]["name"]], "truck")
				sim.council.note("Supply deal: daily %s with %s" % [Region.good_name(g2).to_lower(), Region.NODES[node2]["name"]], "stamp", 4)
		"standing_cancel":
			for o in standing.duplicate():
				if o["id"] == int(a.get("id", -1)):
					standing.erase(o)
					sim.add_event("Daily order stopped", "truck")
		"transport":
			var g3: String = a.get("good", "")
			if transport.has(g3) and a.get("mode", "") in ["auto", "firm"]:
				transport[g3] = a["mode"]
		"hub_truck":
			var hub := hub_biz()
			if hub.is_empty() or hub["mode"] == "npc":
				return true
			if hub.has("fleet"):
				sim.cargo.buy(hub, a.get("vehicle", "van"))
				return true
			if hub["cash"] < Region.HUB_TRUCK_PRICE:
				sim.add_event("Hub: need %s" % UITheme.money(Region.HUB_TRUCK_PRICE), "coin")
				return true
			hub["cash"] -= Region.HUB_TRUCK_PRICE
			hub["costs_today"] += Region.HUB_TRUCK_PRICE
			hub["trucks"] += 1
			sim.add_event("Hub: %d trucks" % hub["trucks"], "truck")
		"hub_upgrade":
			var hub3 := hub_biz()
			if not hub3.is_empty() and hub3.has("level"):
				sim.cargo.upgrade(hub3, who)
		"hub_dispatch":
			# send a delivery now: depot goods to a business, by the hub's vehicle of a kind
			var hub4 := hub_biz()
			if not hub4.is_empty() and hub4.has("fleet"):
				sim.cargo.dispatch(a.get("to", "store"), a.get("vehicle", ""))
		"hub_rate":
			var hub2 := hub_biz()
			if not hub2.is_empty() and hub2["mode"] == "mayor":
				hub2["rate"] = clampf(snappedf(hub2["rate"] + float(a.get("delta", 0.0)), 0.1), 0.5, 8.0)
		_:
			return false
	sim.dirty = true
	return true


# ---------------------------------------------------------------- snapshot for the network

func public() -> Dictionary:
	var out_nodes := {}
	for id in nodes:
		var n: Dictionary = nodes[id]
		var sells := {}
		var buys := {}
		for g in n["sell"]:
			sells[g] = {"p": snappedf(sell_price(id, g), 0.01), "trend": signf(snappedf(n["sell"][g] - n["yday_sell"][g], 0.02)),
				"landed": snappedf(landed(id, g, Region.REF_QTY), 0.01), "avail": int(n["avail"][g])}
		for g in n["buy"]:
			buys[g] = {"p": snappedf(buy_price(id, g), 0.01), "trend": signf(snappedf(n["buy"][g] - n["yday_buy"][g], 0.02)),
				"net": snappedf(netback(id, g, Region.REF_QTY), 0.01), "want": int(n["want"][g])}
		out_nodes[id] = {"sells": sells, "buys": buys, "event": n["event"].get("text", ""), "event_good": n["event"].get("good", "")}
	var out_ships := []
	for s in ships:
		var stall := maxf(0.0, s["stall_until"] - sim.minutes) / 60.0
		var eta_km: float = (s["deliver_km"] if not s["delivered"] else s["total"]) - s["dist"]
		out_ships.append({
			"id": s["id"], "cargo": s["cargo"], "node": s["node"], "dir": s["dir"], "mode": s["mode"],
			"owner_name": s["owner_name"], "by": s["by"], "legs": s["legs"], "total": s["total"], "dist": snappedf(s["dist"], 0.01),
			"deliver_km": s["deliver_km"], "delivered": s["delivered"], "moving": s["moving"], "status": s["status"],
			"delay_text": s["delay_text"], "value": snappedf(s["value"], 0.01), "fee": snappedf(s["fee"], 0.01),
			"eta": snappedf(maxf(0.0, eta_km) / Region.SPEED_KMH + stall, 0.01), "stall": snappedf(stall, 0.01),
		})
	var hub := hub_biz()
	var hub_out_info := {}
	if not hub.is_empty():
		hub_out_info = {"id": hub["id"], "trucks": hub["trucks"], "drivers": hub["workers"], "out": hub_out(), "free": hub_free(), "rate": _hub_rate(hub), "mode": hub["mode"], "cash": hub["cash"]}
	return {"region": {"nodes": out_nodes, "ships": out_ships, "standing": standing, "transport": transport, "hub": hub_out_info, "minutes": sim.minutes}}
