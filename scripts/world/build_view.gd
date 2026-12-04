class_name BuildView
extends Node3D
## The construction company in the world: its yard with the machines it owns, crews at
## work on every active site, and the red X (or the hole to dig) where a mayor can help.

var world: World
var _yard: Node3D
var _yard_key := ""
var _sites := {}        # project id -> {node, key}
var _marks := {}        # project id -> {node, key}


func _init(w: World) -> void:
	world = w
	name = "BuildView"


func _ready() -> void:
	var d: Dictionary = Builder.YARD
	var s: Vector3 = d["size"]
	world._add_interact(world._g(d, Vector3(-s.x / 2 + 3.6, 1.0, s.z / 2 + 0.8)), "business", Builder.ID, "Builders", 2.6)
	_make_yard(0, [])


func _make_yard(tier: int, teams: Array) -> void:
	if is_instance_valid(_yard):
		_yard.queue_free()
	var d: Dictionary = Builder.YARD
	_yard = Build.body_at(self, d["pos"], d["rot"], "BuilderYard")
	var k := Kit.new()
	Models.builder_yard(k, _yard, d["size"], tier, teams)
	k.commit(_yard, "Yard")
	Props.add_at("builders yard", Layout.to3(d["pos"]), d["rot"], Vector3.ZERO, d["size"], _yard)
	Models.text(_yard, "BUILDERS", Vector3(-d["size"].x / 2 + 2.6, 3.25, d["size"].z / 2 - 0.45), 0.42, Color("2e3450"), false, 0.05)
	_yard_key = "%d|%s" % [tier, ",".join(teams)]


func apply(s: Dictionary) -> void:
	var bd: Dictionary = s.get("builder", {})
	if bd.is_empty():
		return
	var key := "%d|%s" % [int(bd["tier"]), ",".join(bd["teams"])]
	if key != _yard_key:
		_make_yard(int(bd["tier"]), bd["teams"])
	var seen := {}
	for p in bd["projects"]:
		var id: int = p["id"]
		seen[id] = true
		var on_site: bool = p["state"] == "active"
		# crews at work (and cones for road and utility jobs, which have no lot)
		var skey := "%s|%s" % [p["state"], Builder.stage_of(p["progress"])]
		if not _sites.has(id) or _sites[id]["key"] != skey:
			if _sites.has(id):
				(_sites[id]["node"] as Node).queue_free()
			_sites[id] = {"node": _make_site(p, on_site), "key": skey}
		# the help spot
		var mkey := "%s|%d|%d|%s" % [p["state"], int(p["spot"]), Builder.stage_of(p["progress"]), p["waiting"]]
		if not _marks.has(id) or _marks[id]["key"] != mkey:
			if _marks.has(id):
				(_marks[id]["node"] as Node).queue_free()
				world._remove_interact("as:%d" % id)
			_marks[id] = {"node": _make_mark(p) if on_site and not p["waiting"] else Node3D.new(), "key": mkey}
			if (_marks[id]["node"] as Node3D).get_parent() == null:
				add_child(_marks[id]["node"])
	for id in _sites.keys():
		if not seen.has(id):
			(_sites[id]["node"] as Node).queue_free()
			_sites.erase(id)
	for id in _marks.keys():
		if not seen.has(id):
			(_marks[id]["node"] as Node).queue_free()
			_marks.erase(id)
			world._remove_interact("as:%d" % id)


func _make_site(p: Dictionary, on_site: bool) -> Node3D:
	var f := Builder.site_frame(p)
	var n := Node3D.new()
	add_child(n)
	n.position = f["pos"]
	n.basis = f["basis"]
	var k := Kit.new()
	var front: float = f["front"]
	if p["kind"] != "lot":
		# a small roadworks site: barriers, cones and a sign
		for i in 3:
			k.lathe([Vector2(0, 0), Vector2(0.22, 0), Vector2(0.22, 0.04), Vector2(0.14, 0.05), Vector2(0.03, 0.7), Vector2(0, 0.72)], Vector3(-1.6 + i * 1.6, 0, 3.2), Models.HIVIS, Kit.SATIN, 12)
		k.box(Vector3(2.6, 0.3, 0.06), Vector3(0, 0.85, 3.6), Color("f2f2f2"), Kit.SATIN, 0.02)
		k.box(Vector3(0.9, 0.3, 0.07), Vector3(-0.6, 0.85, 3.6), Models.CORAL, Kit.SATIN, 0.0)
		k.box(Vector3(0.9, 0.3, 0.07), Vector3(0.7, 0.85, 3.6), Models.CORAL, Kit.SATIN, 0.0)
		if p["kind"] == "road":
			k.blob(Vector3(1.2, 0.5, 1.0), Vector3(-2.5, 0.1, 1.0), Color("b08a62"), Kit.MATTE, 1, 3, 0.2)
	if on_site:
		var stage := Builder.stage_of(p["progress"])
		for i in 2:
			var local := Vector3(-1.6 + i * 3.0, 0, front + 1.8) if p["kind"] == "lot" else Vector3(-1.0 + i * 2.0, 0, 2.2)
			k.push(local, PI + (0.5 if i == 0 else -0.5))
			Models.crew_member(k, p["id"] * 13 + i, 1 if stage == 0 else 0)
			k.pop()
	k.commit(n, "Site")
	return n


## The X to hammer (or the patch to dig) for the current stage.
func _make_mark(p: Dictionary) -> Node3D:
	var pos := Builder.spot_pos(p)
	var stage := Builder.stage_of(p["progress"])
	var dig: bool = stage == 0 and p["kind"] in ["lot", "road"]
	var n := Node3D.new()
	n.position = pos
	var f := Builder.site_frame(p)
	n.basis = f["basis"]
	var k := Kit.new()
	if dig:
		k.cyl(0.6, 0.03, Vector3(0, 0.02, 0), Color("8a6a4a"), Kit.MATTE, 16, Vector3.ZERO, 0.0)
		k.box(Vector3(0.9, 0.04, 0.12), Vector3(0, 0.05, 0), Color("e2463a"), Kit.GLOW, 0.0, Vector3(0, 0.785, 0))
		k.box(Vector3(0.9, 0.04, 0.12), Vector3(0, 0.05, 0), Color("e2463a"), Kit.GLOW, 0.0, Vector3(0, -0.785, 0))
	else:
		k.box(Vector3(0.55, 0.1, 0.03), Vector3.ZERO, Color("e2463a"), Kit.GLOW, 0.0, Vector3(0, 0, 0.785))
		k.box(Vector3(0.55, 0.1, 0.03), Vector3.ZERO, Color("e2463a"), Kit.GLOW, 0.0, Vector3(0, 0, -0.785))
	k.commit(n, "Mark")
	var it := world._add_interact(pos, "assist", "as:%d" % p["id"], "Dig" if dig else "Hammer", 2.4)
	it["aim"] = true
	it["project"] = p["id"]
	it["spot"] = p["spot"]
	it["dig"] = dig
	return n
