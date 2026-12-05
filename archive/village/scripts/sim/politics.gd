class_name Politics
extends RefCounted
## Shared definitions for politics: lobbies, voter groups, what they care about, campaign
## actions, promises and elections.

const TERM_DAYS := 7              # an election every 7 game days
const ELECTION_HOUR := 18
const SEASON_DAYS := 2            # campaign season: the last two days before the vote

const LOBBIES := {
	"farming": {"name": "Farmers", "icon": "wheat", "color": Color("c9a050"), "types": ["farm", "greenhouse"]},
	"retail": {"name": "Shops", "icon": "cart", "color": Color("4f86d6"), "types": ["store", "bakery", "warehouse"]},
	"industry": {"name": "Industry", "icon": "crane", "color": Color("e0a040"), "types": ["construction", "hub"]},
	"utilities": {"name": "Utilities", "icon": "bolt", "color": Color("9a7fe0"), "types": ["waterworks", "power_plant", "gasworks", "datacenter", "exchange"]},
}
const LOBBY_ORDER := ["farming", "retail", "industry", "utilities"]

## Voter groups: income class (row) x education (column). id = cls * 3 + edu.
const ISSUES := {
	"food": {"icon": "bread", "name": "Food prices"},
	"jobs": {"icon": "briefcase", "name": "Jobs"},
	"tax": {"icon": "tax", "name": "Taxes"},
	"services": {"icon": "cap", "name": "School & internet"},
	"air": {"icon": "leaf", "name": "Clean air"},
	"growth": {"icon": "up", "name": "Growth"},
	"housing": {"icon": "house", "name": "Homes"},
}

## Campaign actions, paid from the campaign budget.
const CAMPAIGN := {
	"rally": {"icon": "megaphone", "cost": 300.0, "boost": 0.05, "all": true},
	"flyers": {"icon": "paper", "cost": 80.0, "boost": 0.04, "all": false},
	"ads": {"icon": "star", "cost": 200.0, "boost": 0.025, "all": true},
	"doors": {"icon": "house", "cost": 0.0, "boost": 0.06, "all": false},
}
## Promises a mayor can make to a voter group: checked on election day.
const PROMISES := {
	"tax": {"icon": "tax", "issue": "tax"},
	"food": {"icon": "bread", "issue": "food"},
	"jobs": {"icon": "briefcase", "issue": "jobs"},
	"school": {"icon": "cap", "issue": "services"},
	"homes": {"icon": "house", "issue": "housing"},
}
const OPP_NAMES := ["Greta Vos", "Henk Baker", "Ilona Marsh", "Ruben Stone", "Sanne Hale", "Victor Pike", "Margo Lind"]


static func group_id(cls: int, edu: int) -> int:
	return cls * 3 + edu


## What a group cares about: issue -> weight.
static func cares(g: int) -> Dictionary:
	var cls := int(g / 3)
	var edu := g % 3
	var c := {}
	match cls:
		0:
			c = {"food": 2.0, "jobs": 2.0, "tax": 1.0, "housing": 1.0}
		1:
			c = {"jobs": 1.0, "tax": 1.5, "services": 1.0, "food": 1.0}
		_:
			c = {"tax": 2.0, "growth": 1.5, "air": 1.0}
	if edu == 0:
		c["jobs"] = c.get("jobs", 0.0) + 1.0
	elif edu == 2:
		c["services"] = c.get("services", 0.0) + 1.0
		c["air"] = c.get("air", 0.0) + 1.0
	return c


static func top_issue(g: int) -> String:
	var c := cares(g)
	var best := ""
	for k in c:
		if best == "" or c[k] > c[best]:
			best = k
	return best


static func days_to_election(day: int, hour: float) -> float:
	var next := (int((day - 1) / TERM_DAYS) + 1) * TERM_DAYS
	return (next - day) + (ELECTION_HOUR - hour) / 24.0
