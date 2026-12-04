class_name Council
extends RefCounted
## Shared definitions for idea 003: strategies, NPC managers, advisors, village goals and the newspaper.

const STRATEGIES := ["cheap", "balanced", "premium"]
const STRATEGY_NAME := {"cheap": "Cheap", "balanced": "Balanced", "premium": "Premium"}
## Shop margin over cost, depot markup, hub rate per hour, producer output and sale price.
const STORE_MARGIN := {"cheap": 1.12, "balanced": 1.35, "premium": 1.7}
const STORE_TARGETS := {"cheap": 1.3, "balanced": 1.0, "premium": 0.8}
const DEPOT_MARKUP := {"cheap": 0.15, "balanced": 0.35, "premium": 0.6}
const HUB_RATE := {"cheap": 1.5, "balanced": 2.0, "premium": 3.0}
const PRODUCE_MULT := {"cheap": 1.15, "balanced": 1.0, "premium": 0.85}
const PRODUCE_PRICE := {"cheap": 0.92, "balanced": 1.0, "premium": 1.15}
const HAS_STRATEGY := ["store", "warehouse", "farm", "greenhouse", "bakery", "hub", "construction"]
const BASE_TARGETS := {
	"store": {"vegetables": 40.0, "milk": 30.0, "bread": 30.0, "household": 15.0},
	"warehouse": {"vegetables": 60.0, "milk": 40.0, "wheat": 40.0, "bread": 40.0, "household": 20.0},
}

## NPC managers. accept: the share of their asking wage they'll take.
const TRAITS := ["careful", "greedy", "ambitious", "friendly"]
const TRAIT_NAME := {"careful": "Careful", "greedy": "Greedy", "ambitious": "Ambitious", "friendly": "Friendly"}
const TRAIT_COLOR := {"careful": Color("4f86d6"), "greedy": Color("d9a52b"), "ambitious": Color("e2645a"), "friendly": Color("3f9e6e")}
const TRAIT_ACCEPT := {"careful": 0.9, "greedy": 1.0, "ambitious": 0.85, "friendly": 0.8}
const MANAGER_NAMES := ["Arno", "Bettina", "Cas", "Dora", "Edgar", "Frida", "Gert", "Hilde", "Igor", "Juna", "Kees", "Lotte", "Moritz", "Nora", "Otis", "Petra"]

## The advisor council: one office each in the Town Hall.
const ADVISORS := {
	"econ": {"name": "Marta", "role": "Economy", "icon": "coin", "color": Color("d9a52b")},
	"infra": {"name": "Otto", "role": "Infrastructure", "icon": "bolt", "color": Color("4f86d6")},
	"people": {"name": "Lena", "role": "Citizens", "icon": "people", "color": Color("3f9e6e")},
}
const ADVISOR_ORDER := ["econ", "infra", "people"]

## Growth stages and the village's wishes. Meeting every wish of a stage unlocks the next one.
const STAGES := ["Hamlet", "Village", "Market Town", "Town"]
const STAGE_GOALS := [
	["bakery", "pop40", "happy60"],
	["internet", "house", "greens"],
	["plant", "trade", "pop80"],
	["treasury20k", "happy70", "pop150"],
]
const GOALS := {
	"bakery": {"icon": "bread", "text": "We want a bakery!"},
	"pop40": {"icon": "people", "text": "40 villagers"},
	"happy60": {"icon": "smile", "text": "Mood 60%"},
	"internet": {"icon": "wifi", "text": "Internet at home, please"},
	"house": {"icon": "house", "text": "A new house"},
	"greens": {"icon": "vegetables", "text": "Fresh local greens"},
	"plant": {"icon": "bolt", "text": "Our own power or water"},
	"trade": {"icon": "truck", "text": "A daily supply deal"},
	"pop80": {"icon": "people", "text": "80 villagers"},
	"treasury20k": {"icon": "coin", "text": "$20,000 saved"},
	"happy70": {"icon": "smile", "text": "Mood 70%"},
	"pop150": {"icon": "people", "text": "150 villagers"},
}
const STAGE_GRANT := 2000.0

## Calm things that happen in the village. A few are dramatic and ask for a decision.
const CALM_EVENTS := [
	{"id": "fair", "icon": "smile", "text": "Village fair on Main Street"},
	{"id": "family", "icon": "house", "text": "A new family arrives"},
	{"id": "harvest_good", "icon": "vegetables", "text": "Bumper harvest at Greenfield"},
	{"id": "football", "icon": "smile", "text": "Football: village wins 3-1"},
	{"id": "bakesale", "icon": "bread", "text": "School bake sale sells out"},
	{"id": "sunny", "icon": "sun", "text": "Sunny day, park packed"},
	{"id": "cat", "icon": "smile", "text": "Lost cat found on East Street"},
	{"id": "birthday", "icon": "smile", "text": "Oldest villager turns 95"},
	{"id": "market", "icon": "cart", "text": "Busy market day at the grocery"},
	{"id": "rain", "icon": "drop", "text": "Gentle rain, gardens happy"},
]
const DRAMA_EVENTS := [
	{"id": "harvest_bad", "icon": "warn", "text": "Bad harvest: vegetable prices to rise"},
	{"id": "fire", "icon": "warn", "text": "Small fire at a plant"},
	{"id": "storm", "icon": "warn", "text": "Storm damages the fountain"},
]

const PAPER_HOUR := 19


static func stage_name(i: int) -> String:
	return STAGES[clampi(i, 0, STAGES.size() - 1)]


static func strategy_of(b: Dictionary) -> String:
	return b.get("strategy", "balanced")


## How willing a candidate is at a given offer: below 0 they walk away, 1 is delighted.
static func offer_mood(cand: Dictionary, offer: float) -> float:
	var need: float = cand["ask"] * TRAIT_ACCEPT[cand["trait"]]
	return clampf((offer - need) / maxf(1.0, cand["ask"] - need + 6.0), -1.0, 1.0)
