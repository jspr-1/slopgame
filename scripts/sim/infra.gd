class_name Infra
extends RefCounted
## Shared definitions for zoning, utility networks and utility plants.
## Used by the simulation (host) and by the world and UI (everyone).

const UTILS := ["water", "power", "gas", "internet", "phone"]
const UTIL_NAME := {"water": "Water", "power": "Electricity", "gas": "Gas", "internet": "Internet", "phone": "Phone"}
const UTIL_SHORT := {"water": "W", "power": "P", "gas": "G", "internet": "I", "phone": "T"}
const UTIL_COLOR := {"water": Color("4fa3e0"), "power": Color("f2b632"), "gas": Color("e0743f"), "internet": Color("4fbf8a"), "phone": Color("9a7fe0")}
## Without these for long, people move out. The others hurt happiness and business.
const ESSENTIAL := ["water", "power"]
## What residents think is a fair price per unit, what the outside region charges
## to import a unit, and what it pays for a unit of surplus.
const FAIR_PRICE := {"water": 0.12, "power": 0.15, "gas": 0.15, "internet": 0.20, "phone": 0.15}
const IMPORT_BASE := {"water": 0.17, "power": 0.21, "gas": 0.21, "internet": 0.28, "phone": 0.21}
const EXPORT_FACTOR := 0.8

## Units used per in-game hour. Houses scale with how many people live in them.
const DEMAND := {
	"house": {"water": 1.2, "power": 1.0, "gas": 0.6, "internet": 0.4, "phone": 0.2},
	"school": {"water": 0.8, "power": 1.0, "gas": 0.5, "internet": 0.6, "phone": 0.2},
	"office": {"water": 0.5, "power": 1.5, "gas": 0.2, "internet": 0.6, "phone": 0.6},
	"store": {"water": 0.5, "power": 2.0, "gas": 0.0, "internet": 0.5, "phone": 0.3},
	"warehouse": {"water": 0.2, "power": 1.5, "gas": 0.0, "internet": 0.2, "phone": 0.2},
	"farm": {"water": 3.0, "power": 1.0, "gas": 0.3, "internet": 0.1, "phone": 0.1},
	"bakery": {"water": 0.8, "power": 1.5, "gas": 1.5, "internet": 0.2, "phone": 0.1},
	"greenhouse": {"water": 2.5, "power": 1.0, "gas": 0.4, "internet": 0.1, "phone": 0.0},
	"hub": {"water": 0.3, "power": 1.0, "gas": 0.0, "internet": 0.3, "phone": 0.4},
}
## How a business depends on a utility: "need" (it works badly without it) or "boost".
const NEEDS := {
	"farm": {"water": "need", "power": "boost"},
	"store": {"power": "need", "internet": "boost"},
	"bakery": {"power": "need", "gas": "boost"},
	"greenhouse": {"water": "need", "power": "boost"},
	"warehouse": {"power": "boost", "phone": "boost"},
	"office": {"power": "boost", "internet": "boost", "phone": "boost"},
	"hub": {"power": "boost", "phone": "boost"},
}
const NEEDS_TEXT := {
	"farm": "Needs water for the crops and cows. Electricity helps.",
	"store": "Needs electricity for fridges and tills. Without internet, card payments fail.",
	"bakery": "Needs electricity. Gas ovens bake faster.",
	"greenhouse": "Needs water. Electric grow lights help.",
	"warehouse": "Electricity and a phone line speed up the depot.",
	"hub": "Electricity and a phone line help the dispatchers.",
}

const ZONES := ["residential", "commercial", "industrial", "agricultural", "utility"]
const ZONE_COLOR := {"": Color("b8bcc8"), "residential": Color("6cc24a"), "commercial": Color("4f86d6"), "industrial": Color("e0a040"), "agricultural": Color("c9a050"), "utility": Color("9a7fe0")}
## What may be built in a zone. Strict zones allow only the main use; mixed zones also allow the extras.
const ZONE_MAIN := {
	"residential": ["house", "apartments"],
	"commercial": ["bakery", "school"],
	"industrial": ["bakery", "greenhouse", "power_plant", "gasworks", "transport_hub"],
	"agricultural": ["greenhouse"],
	"utility": ["waterworks", "power_plant", "gasworks", "datacenter", "exchange", "transport_hub"],
}
const ZONE_EXTRA := {
	"residential": ["bakery", "greenhouse", "school"],
	"commercial": ["house", "apartments", "transport_hub"],
	"industrial": ["waterworks", "datacenter", "exchange"],
	"agricultural": ["house", "waterworks", "transport_hub"],
	"utility": ["greenhouse"],
}

## Utility plants. parts wear out; feed is what the plant burns or doses.
const PLANTS := {
	"waterworks": {
		"name": "Water Works", "util": "water", "cost": 4000.0, "capacity": 30.0, "jobs": 1, "wage": 30.0,
		"feed": "chlorine", "feed_rate": 0.05, "feed_price": 0.8, "pollution": 0.0,
		"parts": ["Pump seal", "Sand filter"], "control": "Main pump valve", "board": "District valves",
		"blurb": "Pumps and cleans water from the river. Dose chlorine, open the district valves.",
	},
	"power_plant": {
		"name": "Power Station", "util": "power", "cost": 6000.0, "capacity": 40.0, "jobs": 2, "wage": 30.0,
		"feed": "fuel pellets", "feed_rate": 0.08, "feed_price": 0.5, "pollution": 0.22,
		"parts": ["Turbine bearing", "Boiler valve"], "control": "Boiler throttle", "board": "District breakers",
		"blurb": "Burns fuel pellets to spin a turbine. Cheap power, but smoky for the neighbours.",
	},
	"gasworks": {
		"name": "Gas Works", "util": "gas", "cost": 4500.0, "capacity": 25.0, "jobs": 1, "wage": 30.0,
		"feed": "biomass", "feed_rate": 0.1, "feed_price": 0.4, "pollution": 0.14,
		"parts": ["Compressor seal", "Pressure regulator"], "control": "Compressor valve", "board": "District gas valves",
		"blurb": "Digests biomass into gas and compresses it into the mains.",
	},
	"datacenter": {
		"name": "Internet Hub", "util": "internet", "cost": 5000.0, "capacity": 20.0, "jobs": 1, "wage": 34.0,
		"feed": "", "feed_rate": 0.0, "feed_price": 0.0, "pollution": 0.0,
		"parts": ["Server blade", "Cooling fan"], "control": "Router power lever", "board": "Fibre patch panel",
		"blurb": "Server racks that route the village's internet. Patch a fibre cable per district.",
	},
	"exchange": {
		"name": "Phone Exchange", "util": "phone", "cost": 3500.0, "capacity": 15.0, "jobs": 1, "wage": 30.0,
		"feed": "", "feed_rate": 0.0, "feed_price": 0.0, "pollution": 0.0,
		"parts": ["Line card", "Relay bank"], "control": "Exchange power lever", "board": "Phone patch panel",
		"blurb": "Clicking relays connect every call. Patch a line per district.",
	},
}
const SPARE_PRICE := 90.0
const UPGRADE_PRICE := 1500.0
const MAINT_COST := [0.0, 10.0, 25.0]
const MAINT_NAME := ["None", "Basic", "Thorough"]
const HOPPER_SIZE := 40.0
const SACK := 10.0
const FEED_ORDER := 40.0

const HOOKUP_CREW_COST := 350.0
const HOOKUP_HOURS := 4.0
const ROAD_CREW_COST := 2000.0
const ROAD_HOURS := 10.0
## Progress added per "work" tick (about 4 a second while you hold E).
const HAND_RATE := {"hookup": 0.02, "road": 0.006}


static func allowed_kinds(zone: String, mixed: bool) -> Array:
	if zone == "":
		return []
	var out: Array = ZONE_MAIN.get(zone, []).duplicate()
	if mixed:
		for k in ZONE_EXTRA.get(zone, []):
			if not out.has(k):
				out.append(k)
	return out


static func is_plant(kind: String) -> bool:
	return PLANTS.has(kind)


static func kind_name(kind: String) -> String:
	if PLANTS.has(kind):
		return PLANTS[kind]["name"]
	return kind.capitalize()
