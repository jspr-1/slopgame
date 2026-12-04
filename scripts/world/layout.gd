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
const EDGE_EAST := Vector3(110, 0, 0)      # Where outside traders and newcomers arrive (the highway)
const EDGE_WEST := Vector3(-120, 0, 0)     # The farm road out west, for trade with the western region
const WORLD_MIN := Vector2(-150, -80)
const WORLD_MAX := Vector2(118, 80)

## The Town Hall is round (HallModel): "size" is the drum's bounding box. HALL_ROOM is the old
## square room whose desks and offices still stand inside it until the interior is redesigned.
const OFFICE := {"id": "office", "pos": Vector2(0, -21.8), "rot": 0.0, "size": Vector3(24.9, 8.6, 24.9), "round": true}
const HALL_ROOM := Vector3(20, 7, 20)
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
## Empty plots the mayors can build on. "large" plots fit a utility plant.
## "road" names a planned road that must be built before the plot can be used.
const LOTS := [
	{"id": "L1", "pos": Vector2(-41, -30), "rot": PI / 2, "size": "small", "road": ""},
	{"id": "L2", "pos": Vector2(-41, 30), "rot": PI / 2, "size": "small", "road": ""},
	{"id": "L3", "pos": Vector2(41, -14), "rot": -PI / 2, "size": "small", "road": ""},
	{"id": "L4", "pos": Vector2(41, -30), "rot": -PI / 2, "size": "small", "road": ""},
	{"id": "L5", "pos": Vector2(-19, 32), "rot": -PI / 2, "size": "small", "road": ""},
	{"id": "N1", "pos": Vector2(-18, -48), "rot": 0.0, "size": "small", "road": "north"},
	{"id": "N2", "pos": Vector2(-6, -48), "rot": 0.0, "size": "small", "road": "north"},
	{"id": "N3", "pos": Vector2(6, -48), "rot": 0.0, "size": "small", "road": "north"},
	{"id": "N4", "pos": Vector2(18, -48), "rot": 0.0, "size": "small", "road": "north"},
	{"id": "S1", "pos": Vector2(-18, 48), "rot": PI, "size": "small", "road": "south"},
	{"id": "S2", "pos": Vector2(-6, 48), "rot": PI, "size": "small", "road": "south"},
	{"id": "S3", "pos": Vector2(6, 48), "rot": PI, "size": "small", "road": "south"},
	{"id": "S4", "pos": Vector2(18, 48), "rot": PI, "size": "small", "road": "south"},
	{"id": "U1", "pos": Vector2(76, -20), "rot": 0.0, "size": "large", "road": ""},
	{"id": "U2", "pos": Vector2(102, -20), "rot": 0.0, "size": "large", "road": ""},
	{"id": "U3", "pos": Vector2(76, 20), "rot": PI, "size": "large", "road": ""},
	{"id": "U4", "pos": Vector2(102, 20), "rot": PI, "size": "large", "road": ""},
	{"id": "U5", "pos": Vector2(89, -54), "rot": 0.0, "size": "large", "road": "works"},
]
const LARGE_LOT := Vector2(18, 16)
const PLANT_SIZE := Vector3(16, 7, 12)

## Roads the mayors can plan on the planning table and then build (by crew or by hand).
const PLANNED_ROADS := {
	"north": {"name": "North Lane", "a": Vector2(-30, -40), "b": Vector2(30, -40)},
	"south": {"name": "South Lane", "a": Vector2(-30, 40), "b": Vector2(30, 40)},
	"works": {"name": "Works Lane", "a": Vector2(89, 0), "b": Vector2(89, -44)},
}

## Parcels are the areas the mayors zone. "rect" is x0, z0, x1, z1. "sign" is where the
## zone sign stands, "decor" is the line along which utility poles and boxes appear.
const PARCELS := [
	{"id": "centre", "name": "Town Centre", "rect": [-10, -26, 10, 26], "zone": "commercial", "mixed": false,
		"sign": Vector2(-3.5, 7.4), "decor": [Vector2(-9, -7.5), Vector2(9, -7.5), Vector2(9, 7.5), Vector2(-9, 7.5)]},
	{"id": "west", "name": "West End", "rect": [-50, -38, -10, 38], "zone": "residential", "mixed": true,
		"sign": Vector2(-12, -6.8), "decor": [Vector2(-47, -7), Vector2(-35, -7), Vector2(-24, -7), Vector2(-24, -19), Vector2(-24, -33), Vector2(-35, 7), Vector2(-47, 7), Vector2(-24, 7), Vector2(-24, 18), Vector2(-24, 28)]},
	{"id": "east", "name": "East End", "rect": [10, -38, 58, 38], "zone": "residential", "mixed": true,
		"sign": Vector2(12, 6.8), "decor": [Vector2(24, -7), Vector2(36, -7), Vector2(50, -7), Vector2(24, -18), Vector2(24, -33), Vector2(36, 7), Vector2(50, 7), Vector2(24, 7), Vector2(24, 18), Vector2(24, 33)]},
	{"id": "north", "name": "North Fields", "rect": [-28, -58, 28, -38], "zone": "", "mixed": true,
		"sign": Vector2(-26, -44.6), "decor": [Vector2(-12, -44.2), Vector2(0, -44.2), Vector2(12, -44.2), Vector2(26, -44.2)]},
	{"id": "south", "name": "South Meadow", "rect": [-28, 38, 28, 58], "zone": "", "mixed": true,
		"sign": Vector2(-26, 44.6), "decor": [Vector2(-12, 44.2), Vector2(0, 44.2), Vector2(12, 44.2), Vector2(26, 44.2)]},
	{"id": "works", "name": "Works Yard", "rect": [64, -64, 114, 32], "zone": "utility", "mixed": false,
		"sign": Vector2(66, -6.8), "decor": []},
	{"id": "farmland", "name": "Farmland", "rect": [-150, -80, -66, 80], "zone": "agricultural", "mixed": false,
		"sign": Vector2(-72, -6.8), "decor": [Vector2(-78, -6), Vector2(-90, -6), Vector2(-102, -6), Vector2(-114, -6)]},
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


static func parcel_by_id(id: String) -> Dictionary:
	for p in PARCELS:
		if p["id"] == id:
			return p
	return {}


## Which parcel a point on the map is in ("" if none).
static func parcel_at(p: Vector2) -> String:
	for pc in PARCELS:
		var r: Array = pc["rect"]
		if p.x >= r[0] and p.x <= r[2] and p.y >= r[1] and p.y <= r[3]:
			return pc["id"]
	return ""


## Map position of a building or lot by its id.
static func place_pos(id: String) -> Vector2:
	for b in [OFFICE, STORE, WAREHOUSE, FARM, Builder.YARD]:
		if b["id"] == id:
			return b["pos"]
	for h in HOUSES + LOTS:
		if h["id"] == id:
			return h["pos"]
	return Vector2(1e6, 1e6)


static func lot_depth(l: Dictionary) -> float:
	return PLANT_SIZE.z if l.get("size", "small") == "large" else HOUSE_SIZE.z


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
	d["builder"] = door_point(Builder.YARD, Builder.YARD["size"].z)
	for h in HOUSES:
		d[h["id"]] = door_point(h, HOUSE_SIZE.z)
	for l in LOTS:
		d[l["id"]] = door_point(l, lot_depth(l))
	return d


## Footprints (center, half size) used to keep trees out of buildings.
static func footprints() -> Array:
	var out := []
	for b in [OFFICE, STORE, WAREHOUSE, FARM, Builder.YARD]:
		var s: Vector3 = b["size"]
		var half := Vector2(s.x, s.z) * 0.5
		if absf(sin(b["rot"])) > 0.5:
			half = Vector2(half.y, half.x)
		out.append([b["pos"], half + Vector2(4, 4)])
	for h in HOUSES + LOTS:
		out.append([h["pos"], Vector2(11, 10) if h.get("size", "small") == "large" else Vector2(7, 7)])
	for f in FIELDS:
		out.append([f["pos"], f["size"] * 0.5 + Vector2(3, 3)])
	out.append([PARK, Vector2(9, 9)])
	out.append([Vector2(-80, -18), Vector2(8, 7)])  # cow pen
	return out


static func dist_to_roads(p: Vector2) -> float:
	var best := 1e9
	var all := ROADS.duplicate()
	for k in PLANNED_ROADS:
		all.append([PLANNED_ROADS[k]["a"], PLANNED_ROADS[k]["b"]])
	for r in all:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		best = minf(best, p.distance_to(q))
	return best


## Road network as a graph with a node every 2 m. built_extra lists planned roads that are finished.
static func build_graph(built_extra: Array = []) -> AStar3D:
	var a := AStar3D.new()
	var ids := {}
	var next := 0
	var all := ROADS.duplicate()
	for k in built_extra:
		if PLANNED_ROADS.has(k):
			all.append([PLANNED_ROADS[k]["a"], PLANNED_ROADS[k]["b"]])
	for r in all:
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
