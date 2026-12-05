class_name CargoSim
extends RefCounted
## The cargo company on the host: hub levels and upgrades (with room checks on the plot system),
## the fleet, local deliveries by the hub's own vehicles, and how those vehicles drive: backing
## into docks from the street, pulling out, and the semi's trailer following the tractor.

var sim: Simulation


func _init(s: Simulation) -> void:
	sim = s


func hub() -> Dictionary:
	return sim.region.hub_biz()


func setup_hub(b: Dictionary) -> void:
	b["level"] = 1
	b["fleet"] = {"van": 1, "box": 0, "curtain": 0, "semi": 0}
	b["trucks"] = 1
	_sync_level(b["id"], 1)


func _sync_level(id: String, level: int) -> void:
	Cargo.levels[id] = level
	for l in sim.lots:
		if l["id"] == id:
			l["level"] = level
	sim._bay_cache.clear()
	sim._walk_cache.clear()
	# other trucks standing in the old bays (a crew van after the build) move on
	for t in sim.trucks:
		if not Cargo.is_cargo_kind(t["kind"]) and t["at"].get("place", "") == id:
			sim._release_bay(t)
			if t["stage"] == "hold":
				t["stage"] = "go"
				t["legs"] = [t["home"]]
				sim._truck_next(t)


# ---------------------------------------------------------------- upgrades and fleet

func room(b: Dictionary) -> Dictionary:
	var lv: int = b.get("level", 1)
	if lv >= Cargo.MAX_LEVEL:
		return {"ok": false, "why": "max", "reserve": []}
	return Cargo.check_room(b["id"], lv + 1, sim.lots)


func upgrade(b: Dictionary, who: String) -> bool:
	var lv: int = b.get("level", 1)
	if lv >= Cargo.MAX_LEVEL or b["mode"] == "npc":
		return false
	var cost: float = Cargo.UPGRADE_COST[lv + 1]
	if b["cash"] < cost:
		return false
	var r := room(b)
	if not r["ok"]:
		sim.add_event("%s: no room (%s)" % [b["name"], r["why"]], "warn")
		return false
	for l in sim.lots:
		if l["id"] in r["reserve"]:
			l["kind"] = "reserved"
			l["by"] = b["id"]
	b["cash"] -= cost
	b["costs_today"] += cost
	b["level"] = lv + 1
	b["jobs"] = clampi(b["jobs"] + 1, 0, 12)
	_sync_level(b["id"], lv + 1)
	# parked vehicles move to the new docks; the fleet tick puts them back
	for t in sim.trucks:
		if Cargo.is_cargo_kind(t["kind"]) and t.get("stage", "") == "park":
			t["stage"] = "gone"
			sim._release_bay(t)
		elif Cargo.is_cargo_kind(t["kind"]) and t.get("target", {}).get("place", "") == b["id"]:
			t["target"] = {}
			t["legs"] = [b["id"]]
			sim._truck_next(t)
	sim._assign_jobs()
	fleet_tick()
	sim.add_event("%s  %d/%d" % [Cargo.data(lv + 1)["name"], lv + 1, Cargo.MAX_LEVEL], "up")
	sim.council.note("%s grows: %s" % [b["name"], Cargo.data(lv + 1)["name"]], "truck", 3)
	return true


func buy(b: Dictionary, type: String) -> bool:
	if not Cargo.TYPES.has(type) or b["mode"] == "npc":
		return false
	var ty: Dictionary = Cargo.TYPES[type]
	if b.get("level", 1) < ty["level"] or b["trucks"] >= Cargo.CAPACITY[b.get("level", 1)] or b["cash"] < ty["price"]:
		return false
	b["cash"] -= ty["price"]
	b["costs_today"] += ty["price"]
	b["fleet"][type] = int(b["fleet"].get(type, 0)) + 1
	b["trucks"] += 1
	fleet_tick()
	sim.add_event("%s  +1 %s" % [b["name"], type], "truck")
	return true


func upkeep(b: Dictionary) -> float:
	var u := 0.0
	for k in b.get("fleet", {}):
		u += Cargo.TYPES[k]["upkeep"] * int(b["fleet"][k])
	return u


## The vehicle the region trips use: the biggest the hub has.
func region_kind() -> int:
	var b := hub()
	if b.is_empty() or not b.has("fleet"):
		return 3
	for k in ["semi", "curtain", "box", "van"]:
		if int(b["fleet"].get(k, 0)) > 0:
			return Cargo.TYPES[k]["kind"]
	return 3


## Imports brought from the edge of town to a business: the biggest rigid vehicle.
func town_kind() -> int:
	var b := hub()
	if b.is_empty() or not b.has("fleet"):
		return 3
	for k in ["curtain", "box", "van"]:
		if int(b["fleet"].get(k, 0)) > 0:
			return Cargo.TYPES[k]["kind"]
	return 3


## Sends a delivery now from the depot (the manager's dispatch desk). Uses the normal job
## logic: the receiving business buys from the depot, the vehicle picks up and unloads once.
func dispatch(to: String, want: String) -> bool:
	var b := hub()
	if not sim.biz.has(to) or b.is_empty():
		return false
	var dest: Dictionary = sim.biz[to]
	var kind := local_kind(to, want)
	if kind == 0:
		return false
	var wh: Dictionary = sim.biz["warehouse"]
	var goods: Array = ["wheat"] if dest["type"] == "bakery" else Simulation.RETAIL
	var cap: float = [0.0, 0.0, 0.0, 0.0, 0.0, 30.0, 60.0, 90.0, 160.0][kind]
	var load := {}
	var total := 0.0
	for g in goods:
		var q := minf(floorf(wh["stock"].get(g, 0.0)), cap - total)
		if g != "wheat":
			q = minf(q, maxf(0.0, ceilf(dest["targets"].get(g, 0.0) * 1.2 - dest["stock"].get(g, 0.0) - dest["pending"].get(g, 0.0))))
		if q <= 0.0:
			continue
		var p := sim.depot_sell_price(g)
		q = minf(q, floorf(dest["cash"] / p))
		if q <= 0.0:
			continue
		dest["cash"] -= q * p
		dest["costs_today"] += q * p
		wh["cash"] += q * p
		wh["revenue_today"] += q * p
		wh["stock"][g] -= q
		sim._inc(wh["sold_today"], g, q)
		sim._inc(dest["pending"], g, q)
		load[g] = q
		total += q
	if load.is_empty():
		return false
	charge(to, kind)
	# the depot's goods go out from the hub's own docks (the hub runs the depot's deliveries)
	sim._spawn_truck(b["id"], to, kind, load, "deliver", {"to": to})
	return true


## A delivery in town: a free hub vehicle that suits the place (vans for small entrances,
## rigid trucks for the grocery). 0 if none is free, then the depot's own truck goes.
func local_kind(dest: String, want := "") -> int:
	var b := hub()
	if b.is_empty() or not b.has("fleet"):
		return 0
	var prefs := ["van"] if dest != "store" else ["box", "curtain", "van"]
	if want != "":
		prefs = [want]
	for k in prefs:
		var kind: int = Cargo.TYPES[k]["kind"]
		if not sim._parked_at(b["id"], kind).is_empty():
			return kind
	return 0


## Charges the receiving business for a delivery by the hub's vehicle.
func charge(dest: String, kind: int) -> void:
	var b := hub()
	if b.is_empty() or not sim.biz.has(dest):
		return
	var fee: float = Cargo.TYPES[Cargo.type_of_kind(kind)]["fee"]
	var d: Dictionary = sim.biz[dest]
	d["cash"] -= fee
	d["costs_today"] += fee
	b["cash"] += fee
	b["revenue_today"] += fee
	b["trips_today"] = b.get("trips_today", 0) + 1


## Keeps parked vehicles at the docks in step with the fleet that is not out on a job.
func fleet_tick() -> void:
	var b := hub()
	if b.is_empty() or not b.has("fleet"):
		return
	var id: String = b["id"]
	var rk := region_kind()
	for type in Cargo.ORDER:
		var kind: int = Cargo.TYPES[type]["kind"]
		var parked := []
		var busy := 0
		for t in sim.trucks:
			if t["kind"] != kind or not (t.get("home", "") is String) or t.get("home", "") != id:
				continue
			if t["stage"] == "park":
				parked.append(t)
			elif t["stage"] != "gone":
				busy += 1
		if kind == rk:
			busy += sim.region.hub_out()
		var want: int = maxi(0, int(b["fleet"].get(type, 0)) - busy)
		while parked.size() < want:
			var t := {"id": sim.next_id, "kind": kind, "pos": Vector3.ZERO, "yaw": 0.0, "path": PackedVector3Array(), "i": 0, "rev": {}, "at": {},
				"cargo": {}, "arrive": "noop", "info": {}, "legs": [], "job": id, "home": id, "done_job": true, "stage": "park"}
			if not at_base(t, id):
				break
			sim.next_id += 1
			sim.trucks.append(t)
			parked.append(t)
		while parked.size() > want:
			var t2: Dictionary = parked.pop_back()
			t2["stage"] = "gone"


## Parks a vehicle at a free dock that suits it. False if every suitable dock is taken.
func at_base(t: Dictionary, place: String) -> bool:
	var bays := sim.place_bays(place)
	var order := range(bays.size())
	# smaller vehicles keep the semi docks free while they have others
	order.sort_custom(func(a, b): return _spare(bays[a], t["kind"]) < _spare(bays[b], t["kind"]))
	for i in order:
		var bay: Dictionary = bays[i]
		if not bay.has("dock") or not Cargo.fits(bay["dock"], t["kind"]):
			continue
		var key := sim._bay_key(place, i)
		if sim._bay_users.has(key):
			continue
		var busy := false
		for o in sim.trucks:
			if o.get("target", {}).get("place", "") == place and int(o["target"].get("idx", -1)) == i:
				busy = true
		if busy:
			continue
		sim._bay_users[key] = t["id"]
		t["pos"] = Cargo.xf(place) * Cargo.dock_ref_local(bay["dock"], t["kind"])
		t["yaw"] = bay["yaw"]
		t["at"] = {"place": place, "idx": i, "bay": bay}
		_init_trailer(t, true)
		return true
	return false


## How many bigger vehicle types a dock could take beyond this one (lower = better fit).
func _spare(bay: Dictionary, kind: int) -> int:
	if not bay.has("dock"):
		return 99
	var n := 0
	for k in bay["dock"]["kinds"]:
		if Cargo.TYPES[k]["kind"] > kind:
			n += 1
	return n


func _init_trailer(t: Dictionary, force := false) -> void:
	if t["kind"] != 8 or (t.has("tp") and not force):
		return
	var f := Vector3(sin(t["yaw"]), 0, cos(t["yaw"]))
	t["tp"] = t["pos"] - f * float(Cargo.trailer()["lt"])
	t["tyaw"] = t["yaw"]


## Reference point (rear axle) for a bay that was laid out for a truck's middle.
func _ref(kind: int, mid: Vector3, yaw: float) -> Vector3:
	var s := Cargo.spec(kind)
	var vl: float = float(s.get("front", 4.0)) + float(s.get("rear", 1.0))
	var f := Vector3(sin(yaw), 0, cos(yaw))
	return mid - f * (vl / 2.0 - float(s.get("rear", 1.0)))


# ---------------------------------------------------------------- driving

## Starts a hub vehicle toward its next stop (the cargo version of Simulation._truck_next).
func truck_next(t: Dictionary) -> void:
	if (t["legs"] as Array).is_empty():
		sim._truck_finish(t)
		return
	_init_trailer(t)
	var dest = t["legs"].pop_front()
	var kind: int = t["kind"]
	var aim: Vector3 = dest if dest is Vector3 else sim.doors.get(dest, Layout.EDGE_EAST)
	if dest is String and Cargo.levels.has(dest):
		aim = Cargo.xf(dest).origin
	var pts := PackedVector3Array([t["pos"]])
	var rev := {}
	var at: Dictionary = t["at"]
	if not at.is_empty():
		var b: Dictionary = at["bay"]
		if b.has("dock"):
			var out := Cargo.dock_out(b["hub"], b["dock"], kind, Cargo.side_of(b["hub"], b["dock"], aim))
			for k in range(1, out.size()):
				pts.append(out[k])
		elif b["curb"]:
			pts.append(_ref(kind, b["exit"], b["yaw"]))
		elif b.get("garage") != null and at.get("inside", false):
			pts.append(_ref(kind, b["pos"], b["yaw"]))
			pts.append(_ref(kind, b["pre"], b["yaw"]))
		elif not b["back"]:
			# pulled in nose first: drive on out ahead instead of backing a long truck out blind
			var by := _bay_yaw(b, t)
			var f := Vector3(sin(by), 0, cos(by))
			pts.append(_ref(kind, b["pos"] + f * Entrances.RUN_IN, by))
		else:
			pts.append(_ref(kind, b["pre"], b["yaw"]))
	sim._release_bay(t)
	t["dest"] = dest
	t["target"] = {}
	var tail := []
	var goal: Vector3
	if dest is String and Cargo.levels.has(dest):
		var di := _pick_dock(dest, t)
		var d: Dictionary = sim.place_bays(dest)[di]["dock"]
		var h := -Cargo.side_of(dest, d, pts[pts.size() - 1])
		var din := Cargo.dock_in(dest, d, kind, h)
		t["target"] = {"place": dest, "idx": di, "din": din}
		goal = din["approach"][0]
		tail = [din["start"]]
	elif dest is String and not sim.place_bays(dest).is_empty():
		var idx := sim._pick_bay(dest, t["id"])
		var bb: Dictionary = sim.place_bays(dest)[idx]
		t["target"] = {"place": dest, "idx": idx}
		goal = _ref(kind, bb["pre"], bb["yaw"])
		t["flip"] = false
		if not bb["back"] and not bb["curb"]:
			# a pull-in bay: come in from the side the truck arrives on (no turning on the spot),
			# with a short run-in so a long rigid truck keeps its tail off the neighbours
			var fb := Vector3(sin(bb["yaw"]), 0, cos(bb["yaw"]))
			t["flip"] = (bb["pos"] - pts[pts.size() - 1]).dot(fb) < 0.0
			var by := _bay_yaw(bb, t)
			var fy := Vector3(sin(by), 0, cos(by))
			var g0 := _ref(kind, bb["pos"] - fy * 2.5, by)
			# line up along the bay before pulling in, rather than turning in on the spot
			goal = g0 - fy * 16.0
			t["swing"] = {"end": g0 - fy * 4.0, "f": fy, "stop": g0}
	elif dest is String:
		goal = sim.doors.get(dest, Layout.EDGE_EAST)
	else:
		goal = dest
	var r := Layout.route(sim.graph, pts[pts.size() - 1], goal, Cargo.LANE)
	var sw: Dictionary = t.get("swing", {})
	t.erase("swing")
	if not sw.is_empty() and r.size() >= 3:
		r.remove_at(r.size() - 1)     # stay on the road; the swing below leaves it
	var fw := PackedVector3Array([pts[pts.size() - 1]])
	for k in range(1, r.size()):
		fw.append(r[k])
	for p in tail:
		fw.append(p)
	fw = Cargo.fillet(fw, 6.0)
	for k in range(1, fw.size()):
		pts.append(fw[k])
	if not sw.is_empty():
		# an S-bend from the lane into line with a pull-in bay, then straight on to the stop
		var a: Vector3 = pts[pts.size() - 1]
		var ha: Vector3 = (a - pts[pts.size() - 2]).normalized() if pts.size() >= 2 else sw["f"]
		var e: Vector3 = sw["end"]
		var d := a.distance_to(e) * 0.4
		var c1 := a + ha * d
		var c2: Vector3 = e - (sw["f"] as Vector3) * d
		for k in range(1, 13):
			var u := k / 12.0
			pts.append(a.bezier_interpolate(c1, c2, e, u))
		pts.append(sw["stop"])
	t["path"] = pts
	t["i"] = 1
	t["rev"] = rev
	t["trail"] = {}
	t["stage"] = "go"


## A pull-in bay's heading for this truck (turned round when it came in from the other side).
func _bay_yaw(b: Dictionary, t: Dictionary) -> float:
	return b["yaw"] + (PI if t.get("flip", false) and not b["back"] and not b.get("dock") else 0.0)


func _pick_dock(place: String, t: Dictionary) -> int:
	var bays := sim.place_bays(place)
	var best := -1
	var best_load := 99.0
	for i in bays.size():
		if not Cargo.fits(bays[i]["dock"], t["kind"]):
			continue
		var load := 0.0
		var u: int = sim._bay_users.get(sim._bay_key(place, i), -1)
		if u >= 0 and u != t["id"]:
			load += 1
		for o in sim.trucks:
			if o["id"] != t["id"] and o.get("target", {}).get("place", "") == place and int(o["target"].get("idx", -1)) == i:
				load += 1
		# the van keeps to its own stop when it can, and nobody takes a bigger dock than needed
		if t["kind"] == 5 and String(bays[i]["dock"]["n"]).begins_with("V"):
			load -= 0.5
		load += 0.1 * _spare(bays[i], t["kind"])
		if load < best_load:
			best_load = load
			best = i
	return maxi(best, 0)


## Backs into the dock (or pulls into a town bay).
func truck_dock(t: Dictionary) -> void:
	var tg: Dictionary = t["target"]
	sim._bay_users[sim._bay_key(tg["place"], tg["idx"])] = t["id"]
	if tg.has("din"):
		var rev: Array = tg["din"]["rev"]
		var p := PackedVector3Array([t["tp"] if t["kind"] == 8 else t["pos"]])
		var rv := {}
		var tr := {}
		for k in range(1, rev.size()):
			p.append(rev[k])
			rv[p.size() - 1] = true
			tr[p.size() - 1] = t["kind"] == 8
		t["path"] = p
		t["rev"] = rv
		t["trail"] = tr
	else:
		var b: Dictionary = sim.place_bays(tg["place"])[tg["idx"]]
		t["path"] = PackedVector3Array([t["pos"], _ref(t["kind"], b["pos"], _bay_yaw(b, t))])
		t["rev"] = {1: b["back"]}
		t["trail"] = {}
	t["i"] = 1
	t["stage"] = "dock"


## Moves a hub vehicle along its path. Reversed legs keep the nose pointing away; on trailer legs
## the path is the semi trailer's axle and the tractor follows from the kingpin. True at the end.
func drive(t: Dictionary, step: float) -> bool:
	var path: PackedVector3Array = t["path"]
	var i: int = t["i"]
	var semi: bool = t["kind"] == 8
	_init_trailer(t)
	var lt: float = Cargo.trailer()["lt"] if semi else 0.0
	var rev: Dictionary = t["rev"]
	var trail: Dictionary = t.get("trail", {})
	var remaining := step * (0.35 if rev.get(i, false) else 1.0)
	var guard := 0
	while remaining > 0.0 and i < path.size() and guard < 400:
		guard += 1
		var on_trail: bool = semi and trail.get(i, false)
		var cur: Vector3 = t["tp"] if on_trail else t["pos"]
		var to := path[i] - cur
		to.y = 0.0
		var d := to.length()
		var mv := minf(d, remaining)
		if d > 0.0001:
			var dir := to / d
			var np := cur + dir * mv
			if on_trail:
				t["tp"] = np
				t["tyaw"] = atan2(-dir.x, -dir.z)
				var k: Vector3 = np + Vector3(sin(t["tyaw"]), 0, cos(t["tyaw"])) * lt
				var km: Vector3 = k - t["pos"]
				if km.length() > 0.0005:
					t["yaw"] = lerp_angle(t["yaw"], atan2(-km.x, -km.z), 0.6)
				t["pos"] = k
			else:
				t["pos"] = np
				var target := atan2(dir.x, dir.z) + (PI if rev.get(i, false) else 0.0)
				t["yaw"] = lerp_angle(t["yaw"], target, 0.5 if mv > 0.05 else 0.2)
				if semi:
					var v: Vector3 = t["pos"] - t["tp"]
					v.y = 0.0
					if v.length() > 0.001:
						t["tp"] = t["pos"] - v.normalized() * lt
						t["tyaw"] = atan2(v.x, v.z)
		remaining -= mv
		if d <= mv + 0.0001:
			i += 1
	t["i"] = i
	return i >= path.size()
