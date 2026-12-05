class_name SimData
extends RefCounted
## Level content loaded from JSON (data/level1/*.json). The simulation reads only this and its own state;
## adding a level adds rows here, not code.

var dir := ""
var config := {}
var sectors: Array = []          # [{id, a, b, c1, c2, F, jobs_per_unit, tax, cap}]
var sector := {}                 # id -> row
var blocs: Array = []
var actors: Array = []
var actor := {}                  # id -> row
var offers := {}                 # {gives: {id: row}, asks: {id: row}}
var events: Array = []
var headlines := {}
var dialogue := {}
var hints := {}
var anchors := {}
var levels: Array = []
var baseline := {}               # indicators at default levers, no shocks (test targets)


static func load_level(path := "res://data/level1/") -> SimData:
	var d := SimData.new()
	d.dir = path
	d.config = _json(path + "config.json")
	d.sectors = _json(path + "sectors.json")
	for s in d.sectors:
		d.sector[s["id"]] = s
	d.blocs = _json(path + "blocs.json")
	d.actors = _json(path + "actors.json")
	for a in d.actors:
		d.actor[a["id"]] = a
	d.offers = _json(path + "offers.json")
	d.events = _json(path + "events.json")
	d.headlines = _json(path + "headlines.json")
	d.dialogue = _json(path + "dialogue.json")
	d.hints = _json(path + "hints.json")
	if FileAccess.file_exists(path + "anchors.json"):
		d.anchors = _json(path + "anchors.json")
	if FileAccess.file_exists("res://data/levels.json"):
		d.levels = _json("res://data/levels.json")
	d.baseline = Economy.baseline(d)
	return d


static func _json(p: String) -> Variant:
	var txt := FileAccess.get_file_as_string(p)
	var v: Variant = JSON.parse_string(txt)
	if v == null:
		push_error("SimData: cannot parse %s" % p)
	return v


func default_levers() -> Dictionary:
	var tax := {}
	var sub := {}
	for s in sectors:
		tax[s["id"]] = float(s["tax"])
		sub[s["id"]] = 0.0
	return {"tax": tax, "subsidy": sub, "permit": 1.0, "service": 1.0}


func trading_actors() -> Array:
	var out := []
	for a in actors:
		if a.get("trades", false):
			out.append(a["id"])
	return out
