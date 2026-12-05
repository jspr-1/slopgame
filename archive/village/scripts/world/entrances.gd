class_name Entrances
extends RefCounted
## Where people and trucks meet each building: the door people walk through, the bays trucks
## park in and the garage doors they drive into. Shared by the simulation (paths, on the host)
## and the world (doors that open, painted bays, on every player).
## Local coordinates are in the building's frame: +Z is out of the front, toward the road.

const TRUCK_LEN := 6.0
const RUN_IN := 4.5            # straight run before a bay, so trucks line up before they stop
const BASES := {"warehouse": "garage", "builder": "park"}   # where trucks live (hubs too)


## Position and rotation of a building, house or lot by id ({} if unknown).
static func def_of(id: String) -> Dictionary:
	for b in [Layout.OFFICE, Layout.STORE, Layout.WAREHOUSE, Layout.FARM, Builder.YARD]:
		if b["id"] == id:
			return b
	for h in Layout.HOUSES:
		if h["id"] == id:
			return h
	return Layout.lot_by_id(id)


static func xf(def: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, def["rot"]), Layout.to3(def["pos"]))


static func house_style(id: String) -> int:
	for i in Layout.HOUSES.size():
		if Layout.HOUSES[i]["id"] == id:
			return i % 6
	return absi(id.hash()) % 6


## The door people use, in local coordinates. p is the bottom middle of the door on the wall,
## yaw turns the door's outside (+Z) away from the front, gap means an open doorway (no leaf).
## path lists the walk from outside to just inside, in the door's own frame (+Z out).
static func door(id: String, kind: String) -> Dictionary:
	var d := {"p": Vector3.ZERO, "yaw": 0.0, "w": 1.0, "h": 2.2, "col": Models.NAVY, "gap": false, "hinge": -1.0, "draw": false, "path": []}
	match kind:
		"office":
			d.merge({"p": Vector3(0, 0, 10), "w": 3.0, "h": 3.4, "gap": true}, true)
		"store":
			d.merge({"p": Vector3(0, 0, 6), "w": 3.0, "h": 3.0, "gap": true}, true)
		"warehouse":
			# the staff door up on the loading dock, reached by the steps on its left
			d.merge({"p": Vector3(6.5, 1.1, 7.0), "w": 2.2, "h": 2.3, "col": Models.OFFWHITE,
				"path": [Vector3(-2.4, -1.1, 3.4), Vector3(-2.4, -1.1, 2.6), Vector3(-2.4, 0, 1.4), Vector3(-1.1, 0, 0.8), Vector3(0, 0, 0.3), Vector3(0, 0, -0.9)]}, true)
		"farm":
			d.merge({"p": Vector3(1.0, 0, 5.06), "w": 2.0, "h": 3.6, "col": Color("c8513f").darkened(0.2), "hinge": 1.0}, true)
		"builder":
			d.merge({"p": Vector3(-3.4, 0.1, 5.51), "w": 0.9, "h": 2.1, "col": Color("4f6d9a")}, true)
		"house":
			var st := house_style(id) % 3
			var col: Color = Models.DOORS[house_style(id) % Models.DOORS.size()]
			if st == 2:
				d.merge({"p": Vector3(0.2, 0.45, 4.08), "w": 1.0, "h": 2.2, "col": col}, true)
			else:
				d.merge({"p": Vector3(0, 0.45, 4.0), "w": 1.05, "h": 2.25, "col": col}, true)
		"apartments":
			d.merge({"p": Vector3(-2.0, 0.4, 4.2), "w": 1.1, "h": 2.3, "col": Models.NAVY}, true)
		"school":
			d.merge({"p": Vector3(0, 0.45, 4.0), "w": 1.6, "h": 2.4, "col": Color("3e5f8a")}, true)
		"bakery":
			d.merge({"p": Vector3(3.0, 0, 4.0), "w": 1.1, "h": 2.4, "col": Color("8a5a3c")}, true)
		"greenhouse":
			d.merge({"p": Vector3(0, 0.4, 4.02), "w": 1.2, "h": 2.3, "col": Color("f3f3f0"), "draw": true}, true)
		"transport_hub":
			var large: bool = Layout.lot_by_id(id).get("size", "small") == "large"
			if large:
				d.merge(Cargo.door_local(id), true)
				return d
			d.merge({"p": Vector3(7.0, 0, 2.5) if large else Vector3(4.25, 0, 1.6), "yaw": PI / 2, "w": 0.95, "h": 2.15, "col": Color("6c7282"), "draw": true}, true)
		_:
			if Infra.is_plant(kind):
				d.merge({"p": Vector3(0, 0, Layout.PLANT_SIZE.z / 2), "w": 3.2, "h": 3.4, "gap": true}, true)
			else:
				return {}
	if (d["path"] as Array).is_empty():
		var y: float = d["p"].y
		if d["gap"]:
			d["path"] = [Vector3(0, -y, 1.4), Vector3(0, 0, -0.4), Vector3(0, 0, -3.8)]
		else:
			d["path"] = [Vector3(0, -y, 1.7), Vector3(0, 0, 0.25), Vector3(0, 0, -0.9)]
	return d


## The walk from in front of the door to just inside, in world coordinates. Empty if the place has no door.
static func walk(id: String, kind: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var def := def_of(id)
	var d := door(id, kind)
	if def.is_empty() or d.is_empty():
		return out
	var t := xf(def)
	var db := Basis(Vector3.UP, d["yaw"])
	for p in d["path"]:
		out.append(t * (d["p"] + db * (p as Vector3)))
	return out


## Roll-up doors trucks drive through, local: bottom middle on the wall, width, height.
static func garages(id: String, kind: String) -> Array:
	match kind:
		"warehouse":
			return [{"p": Vector3(0, 0, 7.0), "w": 6.0, "h": 5.0, "z": 0.27}]
		"transport_hub":
			if false:
				var w := 13.0 / 3.0
				var out := []
				for i in 3:
					out.append({"p": Vector3(-6.5 + w * (i + 0.5), 0, 4.5), "w": w - 0.6, "h": 5.5 * 0.68, "z": 0.24})
				return out
	return []


## Truck bays in local coordinates: p is the middle of the parked truck, yaw where its nose
## points, back = it reverses in. garage = index of the roll-up door behind it (-1 if none).
static func local_bays(id: String, kind: String) -> Array:
	match kind:
		"warehouse":
			return [{"p": Vector3(0, 0, 10.3), "yaw": 0.0, "back": true, "garage": 0}]
		"store":
			return [{"p": Vector3(5.2, 0, 9.9), "yaw": -PI / 2, "back": false, "garage": -1}]
		"farm":
			return [{"p": Vector3(5.6, 0, 10.4), "yaw": PI, "back": false, "garage": -1}]
		"builder":
			var out := []
			for x in [1.4, 4.2, 7.0]:
				out.append({"p": Vector3(x, 0, 9.8), "yaw": PI, "back": false, "garage": -1})
			return out
		"transport_hub":
			var large: bool = Layout.lot_by_id(id).get("size", "small") == "large"
			var out2 := []
			var n := 3 if large else 2
			var sx := 14.0 if large else 8.5
			var front := 4.5 if large else 3.25
			var w := (sx - 1.0) / n
			for i in n:
				out2.append({"p": Vector3(-sx / 2 + 0.5 + w * (i + 0.5), 0, front + 3.2), "yaw": 0.0, "back": true, "garage": i if large else -1})
			return out2
	if Infra.is_plant(kind):
		return [{"p": Vector3(5.2, 0, Layout.PLANT_SIZE.z / 2 + 4.2), "yaw": PI, "back": false, "garage": -1}]
	return []


## The road a point is beside: closest point on the road's centre line, its direction and half width.
static func nearest_road(p: Vector3, planned: Array = []) -> Dictionary:
	var q := Vector2(p.x, p.z)
	var best := {}
	var best_d := 1e9
	var all := Layout.ROADS.duplicate()
	for k in planned:
		if Layout.PLANNED_ROADS.has(k):
			all.append([Layout.PLANNED_ROADS[k]["a"], Layout.PLANNED_ROADS[k]["b"]])
	for r in all:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var c := Geometry2D.get_closest_point_to_segment(q, a, b)
		var dd := q.distance_to(c)
		if dd < best_d:
			best_d = dd
			var half := 3.5
			if absf(a.y - b.y) < 0.1 and c.x < Layout.TOWN_ROAD_X.x:
				half = 2.5
			var u := (b - a).normalized()
			best = {"c": Vector3(c.x, 0, c.y), "u": Vector3(u.x, 0, u.y), "half": half}
	return best


## Every bay of a place in world coordinates: {pos, yaw, back, pre, garage (world point inside, or null), curb}.
## pre is where the truck lines up before it pulls (or backs) in, and where it goes back to on leaving.
static func bays(id: String, kind: String) -> Array:
	if kind == "transport_hub" and Layout.lot_by_id(id).get("size", "small") == "large":
		return Cargo.bays(id)
	var def := def_of(id)
	if def.is_empty():
		return []
	var t := xf(def)
	var out := []
	var gs := garages(id, kind)
	var lb := local_bays(id, kind)
	for b in lb:
		var yaw: float = def["rot"] + b["yaw"]
		var f := Vector3(sin(yaw), 0, cos(yaw))
		var pos: Vector3 = t * (b["p"] as Vector3)
		var pre := pos + (f if b["back"] else -f) * RUN_IN
		var g = null
		if b["garage"] >= 0 and b["garage"] < gs.size():
			var gp: Vector3 = gs[b["garage"]]["p"]
			g = t * (gp - Vector3(0, 0, TRUCK_LEN * 0.5 + 0.7))
		out.append({"pos": pos, "yaw": yaw, "back": b["back"], "pre": pre, "garage": g, "curb": false})
	if lb.is_empty():
		# no yard of its own: a loading zone at the kerb beside the door
		var w := walk(id, kind)
		var depth := Layout.lot_depth(def) if def.has("size") else Layout.HOUSE_SIZE.z
		var at: Vector3 = w[0] if w.size() > 0 else t * Vector3(0, 0, depth / 2 + 1.7)
		var probe := t * Vector3(0, 0, depth / 2 + 3.5)
		var road: String = def.get("road", "")
		var rd := nearest_road(probe, [road] if road != "" else [])
		if rd.is_empty():
			return out
		var c: Vector3 = rd["c"]
		var side := Vector3(probe.x - c.x, 0, probe.z - c.z).normalized()
		# beside the door, along the kerb
		var along: float = (at - c).dot(rd["u"])
		c += (rd["u"] as Vector3) * along
		var u: Vector3 = rd["u"]
		# drive with the kerb on the right (traffic keeps right)
		var f2 := u if Vector3(-u.z, 0, u.x).dot(side) > 0.0 else -u
		var pos2 := c + side * (float(rd["half"]) - 1.3) + f2 * 4.2
		out.append({"pos": pos2, "yaw": atan2(f2.x, f2.z), "back": false, "pre": pos2 - f2 * 7.0, "garage": null, "curb": true, "exit": pos2 + f2 * 7.0})
	return out


## Does a place keep trucks (they park or drive in when the job is done)?
static func is_base(id: String, kind: String) -> bool:
	return BASES.has(id) or kind == "transport_hub"


## Painted pads to draw, local to the building: {p, size (x, z), yaw, slots}.
static func pads(id: String, kind: String) -> Array:
	match kind:
		"warehouse":
			return [{"p": Vector3(0, 0, 9.3), "size": Vector2(5.6, 4.6), "slots": 1, "yaw": 0.0}]
		"store":
			return [{"p": Vector3(5.2, 0, 9.9), "size": Vector2(6.6, 3.0), "slots": 1, "yaw": 0.0}]
		"farm":
			return [{"p": Vector3(5.6, 0, 10.6), "size": Vector2(3.2, 7.0), "slots": 1, "yaw": 0.0}]
		"builder":
			return [{"p": Vector3(4.2, 0, 10.0), "size": Vector2(8.6, 7.0), "slots": 3, "yaw": 0.0}]
	if Infra.is_plant(kind):
		return [{"p": Vector3(5.2, 0, Layout.PLANT_SIZE.z / 2 + 4.2), "size": Vector2(3.2, 7.4), "slots": 1, "yaw": 0.0}]
	return []
