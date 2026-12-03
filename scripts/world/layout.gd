class_name Layout
extends RefCounted
## The village map: where roads, buildings and lots are. Shared by the world
## (visuals, on every player) and the simulation (paths, on the host).
## +X is east, +Z is south. A building's "rot" turns its front door (+Z) to face a road.

const ROADS := [
	[Vector2(-120, 0), Vector2(110, 0)],   # Main Street, west end is the farm road, east end the highway
	[Vector2(-30, -40), Vector2(-30, 40)], # West Street
	[Vector2(30, -40), Vector2(30, 40)],   # East Street
]
const TOWN_ROAD_X := Vector2(-70, 64)      # Main Street is paved between these; outside it's country road
const EDGE_EAST := Vector3(110, 0, 0)      # Where outside traders and newcomers arrive
const WORLD_MIN := Vector2(-150, -80)
const WORLD_MAX := Vector2(118, 80)

const OFFICE := {"id": "office", "pos": Vector2(0, -17), "rot": 0.0, "size": Vector3(16, 7, 12)}
const STORE := {"id": "store", "pos": Vector2(0, 17), "rot": PI, "size": Vector3(18, 5, 12)}
const WAREHOUSE := {"id": "warehouse", "pos": Vector2(47, 18), "rot": -PI / 2, "size": Vector3(20, 8, 14)}
const FARM := {"id": "farm", "pos": Vector2(-96, -18), "rot": 0.0, "size": Vector3(12, 7, 10)}

const HOUSE_SIZE := Vector3(8, 4.5, 8)
const HOUSES := [
	{"id": "h1", "pos": Vector2(-17, -14), "rot": 0.0},
	{"id": "h2", "pos": Vector2(-17, 14), "rot": PI},
	{"id": "h3", "pos": Vector2(17, -14), "rot": 0.0},
	{"id": "h4", "pos": Vector2(17, 14), "rot": PI},
	{"id": "h5", "pos": Vector2(-41, -14), "rot": PI / 2},
	{"id": "h6", "pos": Vector2(-41, 14), "rot": PI / 2},
]
## Empty plots the mayors can build on.
const LOTS := [
	{"id": "L1", "pos": Vector2(-41, -30), "rot": PI / 2},
	{"id": "L2", "pos": Vector2(-41, 30), "rot": PI / 2},
	{"id": "L3", "pos": Vector2(41, -14), "rot": -PI / 2},
	{"id": "L4", "pos": Vector2(41, -30), "rot": -PI / 2},
	{"id": "L5", "pos": Vector2(-19, 32), "rot": -PI / 2},
]

const PARK := Vector2(-62, 16)
const PARK_POINTS := [Vector3(-57, 0, 11), Vector3(-67, 0, 11), Vector3(-57, 0, 21), Vector3(-67, 0, 21), Vector3(-62, 0, 9)]

const FIELDS := [
	{"pos": Vector2(-96, -42), "size": Vector2(30, 22)},
	{"pos": Vector2(-96, 22), "size": Vector2(30, 24)},
]


static func to3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


static func door_point(b: Dictionary, depth: float) -> Vector3:
	var basis := Basis(Vector3.UP, b["rot"])
	return to3(b["pos"]) + basis * Vector3(0, 0, depth * 0.5 + 1.2)


static func lot_by_id(id: String) -> Dictionary:
	for l in LOTS:
		if l["id"] == id:
			return l
	return {}


## Door (outside, in front of the entrance) of every place villagers can go.
static func doors() -> Dictionary:
	var d := {}
	d["office"] = door_point(OFFICE, OFFICE["size"].z)
	d["store"] = door_point(STORE, STORE["size"].z)
	d["warehouse"] = door_point(WAREHOUSE, WAREHOUSE["size"].z)
	d["farm"] = door_point(FARM, FARM["size"].z)
	for h in HOUSES:
		d[h["id"]] = door_point(h, HOUSE_SIZE.z)
	for l in LOTS:
		d[l["id"]] = door_point(l, HOUSE_SIZE.z)
	return d


## Footprints (center, half size) used to keep trees out of buildings.
static func footprints() -> Array:
	var out := []
	for b in [OFFICE, STORE, WAREHOUSE, FARM]:
		var s: Vector3 = b["size"]
		var half := Vector2(s.x, s.z) * 0.5
		if absf(sin(b["rot"])) > 0.5:
			half = Vector2(half.y, half.x)
		out.append([b["pos"], half + Vector2(4, 4)])
	for h in HOUSES + LOTS:
		out.append([h["pos"], Vector2(7, 7)])
	for f in FIELDS:
		out.append([f["pos"], f["size"] * 0.5 + Vector2(3, 3)])
	out.append([PARK, Vector2(9, 9)])
	out.append([Vector2(-80, -18), Vector2(8, 7)])  # cow pen
	return out


static func dist_to_roads(p: Vector2) -> float:
	var best := 1e9
	for r in ROADS:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		best = minf(best, p.distance_to(q))
	return best


## Road network as a graph with a node every 2 m.
static func build_graph() -> AStar3D:
	var a := AStar3D.new()
	var ids := {}
	var next := 0
	for r in ROADS:
		var p0: Vector2 = r[0]
		var p1: Vector2 = r[1]
		var steps := int(round(p0.distance_to(p1) / 2.0))
		var prev := -1
		for i in range(steps + 1):
			var p := p0.lerp(p1, float(i) / steps)
			var key := Vector2i(roundi(p.x), roundi(p.y))
			var id: int
			if ids.has(key):
				id = ids[key]
			else:
				id = next
				next += 1
				a.add_point(id, Vector3(key.x, 0, key.y))
				ids[key] = id
			if prev >= 0 and prev != id:
				a.connect_points(prev, id)
			prev = id
	return a


## A walking/driving route from one point to another along the roads.
## lane > 0 keeps to the right of the road by that many meters.
static func route(graph: AStar3D, from: Vector3, to: Vector3, lane: float) -> PackedVector3Array:
	var s := graph.get_closest_point(from)
	var e := graph.get_closest_point(to)
	var mid := graph.get_point_path(s, e)
	var pts := PackedVector3Array()
	pts.append(from)
	var n := mid.size()
	for i in n:
		var p := mid[i]
		if n > 1:
			var d_prev: Vector3 = (mid[i] - mid[i - 1]) if i > 0 else (mid[1] - mid[0])
			var d_next: Vector3 = (mid[i + 1] - mid[i]) if i < n - 1 else (mid[n - 1] - mid[n - 2])
			var perp_a := Vector3(-d_prev.z, 0, d_prev.x).normalized()
			var perp_b := Vector3(-d_next.z, 0, d_next.x).normalized()
			var off := perp_a + perp_b
			off = perp_a if off.length() < 0.1 else off.normalized()
			p += off * lane
		# keep only corners and ends, skip straight-line points
		if i > 0 and i < n - 1:
			var a := (mid[i] - mid[i - 1]).normalized()
			var b := (mid[i + 1] - mid[i]).normalized()
			if a.dot(b) > 0.999:
				continue
		pts.append(p)
	pts.append(to)
	return pts
