class_name Region
extends RefCounted
## The fictional country around the village: other towns and production sites, the roads
## between them, and the goods they make and need. Shared by the simulation (host) and the map (everyone).
## Positions are in km. +x is east, +y is south (the same way round as the village map).

const SPEED_KMH := 50.0          # trucks on regional roads
const FIRM_BASE := 6.0           # a hired transport firm charges this per shipment ...
const FIRM_PER_HOUR := 3.0       # ... plus this per hour on the road ...
const FIRM_PER_UNIT_HOUR := 0.015  # ... plus this per unit per hour
const HUB_FUEL_PER_HOUR := 1.2   # what an own truck burns per hour on the road
const HUB_COST := 4000.0
const HUB_TRUCK_PRICE := 1800.0
const HUB_TRUCK_UPKEEP := 6.0    # per truck per day
const REF_QTY := 30.0            # shipment size used for the "landed price" shown on the map

const GOODS := {
	"vegetables": {"name": "Vegetables", "color": Color("4fae45")},
	"milk": {"name": "Milk", "color": Color("6a8fd8")},
	"bread": {"name": "Bread", "color": Color("d9953f")},
	"household": {"name": "Household goods", "color": Color("9a7fe0")},
	"wheat": {"name": "Wheat", "color": Color("d8b44a")},
	"pellets": {"name": "Fuel pellets", "color": Color("5a5f6e")},
	"chlorine": {"name": "Chlorine", "color": Color("4fb8c9")},
	"biomass": {"name": "Biomass", "color": Color("8a7a3c")},
	"materials": {"name": "Building materials", "color": Color("c06a52")},
}
## Goods the village depot can trade with the region by hand from the map.
const DEPOT_GOODS := ["vegetables", "milk", "bread", "wheat", "household"]
## What utility plants burn, as regional goods.
const FEED_GOOD := {"fuel pellets": "pellets", "chlorine": "chlorine", "biomass": "biomass"}

const NODES := {
	"village": {"name": "Your village", "type": "home", "pos": Vector2(0, 0),
		"blurb": "Home. Imports arrive by Main Street: from the east by the highway, from the west by the farm road.",
		"sells": {}, "buys": {}, "cap": 0.0},
	"hollin": {"name": "Hollin", "type": "town", "pos": Vector2(70, -10),
		"blurb": "Market town with wholesalers for almost everything. Close by, but a bit pricey.",
		"sells": {"vegetables": 3.5, "milk": 2.6, "bread": 3.9, "household": 8.0, "wheat": 1.75, "pellets": 0.6, "chlorine": 0.8, "materials": 13.5},
		"buys": {"vegetables": 2.0, "milk": 1.5, "bread": 2.2, "wheat": 0.95, "household": 4.5}, "cap": 140.0},
	"brackwater": {"name": "Brackwater", "type": "port", "pos": Vector2(175, 95),
		"blurb": "Port city on the coast. Cheap household goods come in by ship, and the city is hungry for food.",
		"sells": {"household": 6.2, "chlorine": 0.62, "materials": 11.0},
		"buys": {"vegetables": 2.6, "milk": 1.9, "bread": 3.0, "wheat": 1.2}, "cap": 200.0},
	"ironford": {"name": "Ironford", "type": "industry", "pos": Vector2(205, -95),
		"blurb": "Industrial city. Factories make household goods, chemicals and fuel pellets.",
		"sells": {"household": 6.6, "chlorine": 0.55, "pellets": 0.42, "materials": 9.5},
		"buys": {"wheat": 1.3, "milk": 1.8, "bread": 2.8, "vegetables": 2.4}, "cap": 180.0},
	"karsten": {"name": "Karsten Mine", "type": "mine", "pos": Vector2(40, -135),
		"blurb": "Coal mining town up in the hills. Presses fuel pellets and pays well for food.",
		"sells": {"pellets": 0.34},
		"buys": {"vegetables": 2.8, "bread": 3.2, "milk": 2.1, "household": 7.6}, "cap": 90.0},
	"weald": {"name": "Weald Farms", "type": "farm", "pos": Vector2(-115, -30),
		"blurb": "A big farming region. Cheap grain and vegetables, and biomass for gas works.",
		"sells": {"wheat": 1.15, "vegetables": 3.1, "biomass": 0.28},
		"buys": {"household": 7.4, "milk": 2.0}, "cap": 160.0},
	"lowmeadow": {"name": "Lowmeadow", "type": "dairy", "pos": Vector2(-75, 60),
		"blurb": "A dairy valley. Cheap milk, and it buys grain for the cows.",
		"sells": {"milk": 1.9, "biomass": 0.34},
		"buys": {"wheat": 1.25, "household": 7.3, "bread": 3.0}, "cap": 110.0},
}

## Regional roads: the two node ids and the bends in between.
const ROADS := [
	["village", "hollin", [Vector2(30, -2)]],
	["hollin", "brackwater", [Vector2(115, 30), Vector2(150, 75)]],
	["hollin", "ironford", [Vector2(130, -50)]],
	["hollin", "karsten", [Vector2(65, -60)]],
	["village", "weald", [Vector2(-50, -8)]],
	["village", "lowmeadow", [Vector2(-30, 30)]],
	["weald", "lowmeadow", [Vector2(-100, 20)]],
	["brackwater", "lowmeadow", [Vector2(110, 125), Vector2(20, 120)]],
	["karsten", "ironford", [Vector2(120, -130)]],
]

const BOUNDS := Rect2(-175, -180, 440, 345)
const LAND := [Vector2(-175, -180), Vector2(265, -180), Vector2(265, 30), Vector2(238, 62), Vector2(205, 100),
	Vector2(165, 122), Vector2(112, 142), Vector2(40, 152), Vector2(-40, 132), Vector2(-110, 108), Vector2(-175, 96)]
const MOUNTAINS := [Vector2(8, -150), Vector2(30, -160), Vector2(60, -158), Vector2(86, -145), Vector2(16, -118), Vector2(95, -120), Vector2(-5, -132)]
const FORESTS := [Vector2(-60, -70), Vector2(-48, -82), Vector2(-70, -88), Vector2(118, 8), Vector2(128, 22), Vector2(-135, 45), Vector2(-150, 60), Vector2(170, -30), Vector2(-20, 70)]
const RIVER := [Vector2(-35, -180), Vector2(-22, -100), Vector2(14, -40), Vector2(34, 20), Vector2(40, 100), Vector2(48, 150)]
const LAKE := Vector2(150, -15)


static func node_pos(id: String) -> Vector2:
	return NODES[id]["pos"]


static func good_name(g: String) -> String:
	return GOODS.get(g, {}).get("name", g.capitalize())


static func good_color(g: String) -> Color:
	return GOODS.get(g, {}).get("color", Color("8890a0"))


## The road polyline between two neighbouring nodes, in the a -> b direction.
static func _edge(a: String, b: String) -> PackedVector2Array:
	for r in ROADS:
		if r[0] == a and r[1] == b:
			var out := PackedVector2Array([node_pos(a)])
			for p in r[2]:
				out.append(p)
			out.append(node_pos(b))
			return out
		if r[0] == b and r[1] == a:
			var out2 := PackedVector2Array([node_pos(a)])
			var mids: Array = r[2].duplicate()
			mids.reverse()
			for p in mids:
				out2.append(p)
			out2.append(node_pos(b))
			return out2
	return PackedVector2Array()


static func poly_length(p: PackedVector2Array) -> float:
	var d := 0.0
	for i in range(1, p.size()):
		d += p[i - 1].distance_to(p[i])
	return d


static var _route_cache := {}

## Shortest road path from a to b, as a polyline in km.
static func route(a: String, b: String) -> PackedVector2Array:
	var key := a + ">" + b
	if _route_cache.has(key):
		return _route_cache[key]
	var dist := {a: 0.0}
	var prev := {}
	var todo := NODES.keys()
	while not todo.is_empty():
		var best := ""
		for n in todo:
			if dist.has(n) and (best == "" or dist[n] < dist[best]):
				best = n
		if best == "" or best == b:
			break
		todo.erase(best)
		for r in ROADS:
			var other := ""
			if r[0] == best:
				other = r[1]
			elif r[1] == best:
				other = r[0]
			if other == "" or not todo.has(other):
				continue
			var nd: float = dist[best] + poly_length(_edge(best, other))
			if not dist.has(other) or nd < dist[other]:
				dist[other] = nd
				prev[other] = best
	var chain := [b]
	while chain[0] != a and prev.has(chain[0]):
		chain.push_front(prev[chain[0]])
	var out := PackedVector2Array()
	for i in range(1, chain.size()):
		var e := _edge(chain[i - 1], chain[i])
		for j in e.size():
			if j == 0 and not out.is_empty():
				continue
			out.append(e[j])
	if out.is_empty():
		out.append(node_pos(a))
	_route_cache[key] = out
	return out


static func hours(a: String, b: String) -> float:
	return poly_length(route(a, b)) / SPEED_KMH


## Point at a distance along a polyline, and the direction there.
static func along(p: PackedVector2Array, d: float) -> Array:
	if p.size() < 2:
		return [p[0] if p.size() > 0 else Vector2.ZERO, Vector2.RIGHT]
	for i in range(1, p.size()):
		var seg := p[i - 1].distance_to(p[i])
		if d <= seg or i == p.size() - 1:
			var dir := (p[i] - p[i - 1]).normalized()
			return [p[i - 1] + dir * clampf(d, 0.0, seg), dir]
		d -= seg
	return [p[p.size() - 1], Vector2.RIGHT]


## Which end of Main Street a shipment to or from this node uses.
static func village_side(node: String) -> String:
	var r := route("village", node)
	if r.size() < 2:
		return "east"
	return "west" if r[1].x < 0.0 else "east"


static func firm_fee(h: float, qty: float) -> float:
	return FIRM_BASE + FIRM_PER_HOUR * h + FIRM_PER_UNIT_HOUR * qty * h


static func time_text(h: float) -> String:
	if h < 0.0:
		h = 0.0
	var hh := int(h)
	var mm := int(round((h - hh) * 60.0 / 5.0)) * 5
	if mm == 60:
		hh += 1
		mm = 0
	if hh == 0:
		return "%d min" % mm
	return "%dh %02d" % [hh, mm]
