class_name ResVillage
extends RefCounted
## Puts the residential kit on the village's house plots (Layout.HOUSES and small lots).
## Each plot becomes a parcel: zone from where it stands (inner city between West and East
## Street, outer edge beyond, countryside on the farmland), footprint from the room around
## it, and the income tier of the people who live there. The parcel's front edge sits just
## behind the plot's door point, so villagers still walk to the same spot.

const WORLD_SEED := 2026
const FRONT := 4.5      # plot centre -> street edge of the parcel


static func zone_at(p: Vector2) -> String:
	if Layout.parcel_at(p) == "farmland" or p.x < Layout.TOWN_ROAD_X.x or p.x > Layout.TOWN_ROAD_X.y:
		return "country"
	if absf(p.x) < 30.0 and absf(p.y) < 40.0:
		return "inner"
	return "outer"


static func _facing(def: Dictionary) -> Vector3:
	return Basis(Vector3.UP, def["rot"]) * Vector3(0, 0, 1)


## The parcel for a house plot (def has id, pos, rot).
static func parcel(def: Dictionary, tier: int) -> Dictionary:
	var pos: Vector2 = def["pos"]
	var zone := zone_at(pos)
	# the four Main Street houses between the centre and the side streets have the deepest plots
	var size := Vector2(12.6, 14.0) if zone == "inner" and absf(pos.y) < 20.0 else Vector2(12.0, 12.0)
	var f := _facing(def)
	var c := Vector3(pos.x, 0, pos.y) + f * (FRONT - size.y / 2)
	var fp := Vector3(pos.x, 0, pos.y) + f * FRONT
	var street := ("x%d|%d" % [roundi(fp.x / 4.0), signi(roundi(f.x))]) if absf(f.x) > 0.5 else ("z%d|%d" % [roundi(fp.z / 4.0), signi(roundi(f.z))])
	return {"id": String(def["id"]), "pos": Vector2(c.x, c.z), "rot": float(def["rot"]), "size": size,
		"zone": zone, "street": street, "income": tier}


## Every plot that can hold a house, built or not: neighbours for the street palette.
## Fixed, so a lot being built never changes the finish of the houses around it.
static func all_parcels() -> Array:
	var out := []
	for h in Layout.HOUSES:
		out.append(parcel(h, 1))
	for l in Layout.LOTS:
		if l.get("size", "small") == "small":
			out.append(parcel(l, 1))
	return out


## Build the house for a plot. Also records its walls with Props so street decoration keeps
## clear, and leaves "face" (world position on the front wall, at the door) as metadata.
static func spawn(parent: Node3D, def: Dictionary, tier: int) -> StaticBody3D:
	var p := parcel(def, tier)
	var plan := ResPlan.make(p, WORLD_SEED, all_parcels())
	var body := ResBuild.spawn(parent, p, plan)
	var o3 := Vector3(p["pos"].x, 0, p["pos"].y)
	var hull := AABB()
	for i in plan["solids"].size():
		var a: AABB = plan["solids"][i]
		hull = a if i == 0 else hull.merge(a)
	Props.add_at("house", o3, p["rot"], Vector3(hull.get_center().x, 0, hull.get_center().z), hull.size, body)
	Props.add("reserved", o3, Vector3(p["size"].x, 2.5, p["size"].y), p["rot"], body)   # garden, fences, trees
	var door: Vector3 = plan["door"]
	body.set_meta("face", body.transform * Vector3(door.x, 0, door.z - 1.9))
	body.set_meta("plan", plan)
	return body
