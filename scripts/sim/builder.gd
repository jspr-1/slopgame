class_name Builder
extends RefCounted
## The town's construction company: shared definitions (host and clients).
## Every building, road, utility hookup and repair goes through it.

const ID := "builder"
const YARD := {"id": "builder", "pos": Vector2(56, -25), "rot": 0.0, "size": Vector3(14, 6, 12)}

## Equipment tiers: build speed and how many projects run at the same time.
const TIERS := [
	{"name": "Hand tools", "icon": "hammer", "speed": 1.0, "slots": 1, "cost": 0.0},
	{"name": "Van", "icon": "truck", "speed": 1.3, "slots": 2, "cost": 2500.0},
	{"name": "Excavator", "icon": "gear", "speed": 1.7, "slots": 2, "cost": 6000.0},
	{"name": "Crane", "icon": "crane", "speed": 2.2, "slots": 3, "cost": 12000.0},
	{"name": "Specialists", "icon": "star", "speed": 2.8, "slots": 4, "cost": 20000.0},
]
## Specialist teams speed up one kind of project.
const TEAMS := {
	"road": {"icon": "road", "cost": 3000.0, "mult": 1.6, "kinds": ["road"]},
	"util": {"icon": "bolt", "cost": 3000.0, "mult": 1.6, "kinds": ["hookup", "repair"]},
}

## Crew hours of work (at hand-tool speed with a full crew) and pallets of materials per project.
const WORK := {
	"house": [6.0, 30], "apartments": [14.0, 90], "school": [11.0, 70], "bakery": [7.0, 40], "greenhouse": [6.0, 30],
	"transport_hub": [9.0, 50], "plant": [10.0, 60], "road": [10.0, 50], "hookup": [4.0, 8], "repair": [3.0, 6],
}
const STAGES := ["foundation", "frame", "walls", "roof", "finish"]
const STAGE_ICON := ["hand", "hammer", "house", "up", "star"]
const CREW_FULL := 3.0                  # crew per project for full speed
const WORK_FROM := 7
const WORK_TO := 19
const MARKUP := {"cheap": 0.85, "balanced": 1.0, "premium": 1.25}
const HOOKUP_PRICE := 350.0
const ROAD_PRICE := 2000.0
const REPAIR_PRICE := 300.0
const PRIO := ["fifo", "town", "dev"]
const PRIO_ICON := {"fifo": "clock", "town": "house", "dev": "person"}

## Where the assist spots are on a site (local to the site, +z is the front).
const SPOTS := [Vector3(-2.6, 1.3, 1.0), Vector3(2.4, 1.6, 1.0), Vector3(0.0, 1.1, 1.0), Vector3(-1.4, 1.9, 1.0), Vector3(1.4, 1.0, 1.0), Vector3(2.9, 1.4, 1.0)]
const DIG_SPOTS := [Vector3(-2.0, 0.1, 2.6), Vector3(1.8, 0.1, 2.4), Vector3(0.0, 0.1, 3.0)]
const HAMMER_STEP := 0.05     # progress within the stage per hammered X
const DIG_STEP := 0.012       # per quarter second of digging


static func work_of(build: String) -> Array:
	if Infra.is_plant(build):
		return WORK["plant"]
	return WORK.get(build, [6.0, 30])


static func stage_of(progress: float) -> int:
	return clampi(int(progress * STAGES.size() + 0.000001), 0, STAGES.size() - 1)


static func project_icon(p: Dictionary) -> String:
	match p["kind"]:
		"road":
			return "road"
		"hookup":
			return "util:" + String(p["key"]).split("|")[1]
		"repair":
			return "wrench"
	return {"house": "house", "apartments": "apartments", "school": "cap", "bakery": "bread", "greenhouse": "vegetables",
		"transport_hub": "truck"}.get(p["build"], "util:" + Infra.PLANTS.get(p["build"], {}).get("util", "power"))


## The site of a project: where its centre is and which way its front faces.
static func site_frame(p: Dictionary) -> Dictionary:
	if p["kind"] == "lot":
		var def := Layout.lot_by_id(p["key"])
		var depth := Layout.lot_depth(def)
		var basis := Basis(Vector3.UP, def["rot"])
		return {"pos": Layout.to3(def["pos"]), "basis": basis, "front": depth * 0.5}
	return {"pos": p["pos"], "basis": Basis.IDENTITY, "front": 0.0}


## Where the assist spot is in the world.
static func spot_pos(p: Dictionary) -> Vector3:
	var f := site_frame(p)
	var stage := stage_of(p["progress"])
	var dig: bool = stage == 0 and p["kind"] in ["lot", "road"]
	var local: Vector3
	if dig:
		local = DIG_SPOTS[int(p["spot"]) % DIG_SPOTS.size()]
	else:
		local = SPOTS[int(p["spot"]) % SPOTS.size()]
	if p["kind"] != "lot":
		local = Vector3(local.x * 0.8, local.y if dig else 0.8 + local.y * 0.3, 2.0)
	return f["pos"] + f["basis"] * (local + Vector3(0, 0, f["front"]))
