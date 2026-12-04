class_name LifeView
extends Node3D
## The world is the UI: number signs by every business door, worn or lively buildings,
## strategy signs you can flip, NPC managers at the door, ribbons on new buildings,
## mood faces and chatter over villagers' heads, and the goals board in the Town Hall.

const STRAT_COLOR := {"cheap": Color("3f9e6e"), "balanced": Color("4f7fc4"), "premium": Color("c99a2e")}

var world: World
var _biz := {}          # id -> {root, sign_a, sign_b, worn, lively, strat, strat_label, mgr, mgr_id}
var _houses := {}       # house id -> {worn, lively}
var _ribbons := {}      # lot id -> Node3D
var _faces := {}
var _bubbles := {}      # villager id -> Label3D
var _goal_labels: Array = []
var _stage_label: Label3D
var _state := {}
var _tick := 0.0


func _init(w: World) -> void:
	world = w
	name = "Life"


func _ready() -> void:
	for m in [1, 2, 3]:
		_faces[m] = _face_texture(m)
	for h in Layout.HOUSES:
		var b: Node = world.house_nodes.get(h["id"])
		var face: Vector3 = b.get_meta("face") if b and b.has_meta("face") else Layout.to3(h["pos"]) + Basis(Vector3.UP, h["rot"]) * Vector3(0, 0, Layout.HOUSE_SIZE.z * 0.5)
		place_house(h["id"], face, h["rot"])
	_make_goals_board()


# ---------------------------------------------------------------- geometry helpers

func _frame(id: String) -> Dictionary:
	var def := {}
	var depth := 0.0
	match id:
		"store":
			def = Layout.STORE
			depth = Layout.STORE["size"].z
		"warehouse":
			def = Layout.WAREHOUSE
			depth = Layout.WAREHOUSE["size"].z
		"farm":
			def = Layout.FARM
			depth = Layout.FARM["size"].z
		_:
			def = Layout.lot_by_id(id)
			if def.is_empty():
				for h in Layout.HOUSES:
					if h["id"] == id:
						def = h
						depth = Layout.HOUSE_SIZE.z
			else:
				depth = Layout.lot_depth(def)
	if def.is_empty():
		return {}
	var basis := Basis(Vector3.UP, def["rot"])
	var n := basis * Vector3(0, 0, 1)
	var t := basis * Vector3(1, 0, 0)
	var face := Layout.to3(def["pos"]) + n * (depth * 0.5)
	return {"face": face, "n": n, "t": t, "yaw": def["rot"], "door": face + n * 1.2}


func _node_at(pos: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = pos
	n.rotation.y = yaw
	return n


# ---------------------------------------------------------------- businesses

func _make_biz(id: String, type: String) -> Dictionary:
	var f := _frame(id)
	if f.is_empty():
		return {}
	var d := {"type": type}
	var side := 3.4 if type != "store" else 6.4
	var sign_at := Props.find_free(f["door"] + f["t"] * side + f["n"] * 0.4, Vector3(1.5, 2.9, 0.2), f["t"], f["yaw"])
	var root := _node_at(sign_at, f["yaw"])
	Props.add("business sign", sign_at, Vector3(1.5, 2.9, 0.2), f["yaw"], root)
	d["root"] = root
	Build.box(root, Vector3(0.12, 1.96, 0.12), Vector3(0, 0.98, 0), Color("6b5a4e"), false)   # ends under the board
	Build.box(root, Vector3(1.5, 0.9, 0.08), Vector3(0, 2.4, 0), Color("fbfbf7"), false)
	d["sign_a"] = _sign_label(root, Vector3(0, 2.58, 0.045), Vector2(1.36, 0.34))
	d["sign_b"] = _sign_label(root, Vector3(0, 2.2, 0.045), Vector2(1.36, 0.3))
	var back_a := _sign_label(root, Vector3(0, 2.58, -0.045), Vector2(1.36, 0.34), PI)
	var back_b := _sign_label(root, Vector3(0, 2.2, -0.045), Vector2(1.36, 0.3), PI)
	d["back_a"] = back_a
	d["back_b"] = back_b
	# worn look: planks, grime, weeds
	var worn := Node3D.new()
	add_child(worn)
	var fc: Vector3 = f["face"] + f["n"] * 0.08
	for i in 3:
		var p: Vector3 = fc + f["t"] * (-3.0 + i * 3.0) + Vector3(0, 0.9 + (i % 2) * 1.2, 0)
		var g := Build.box(worn, Vector3(1.3, 0.9, 0.04), p, Color(0.25, 0.22, 0.18), false, Vector3(0, f["yaw"], 0), false)
		g.transparency = 0.45
	for sgn in [-1.0, 1.0]:
		Build.box(worn, Vector3(2.0, 0.22, 0.06), fc + f["t"] * (sgn * 2.2) + Vector3(0, 1.6, 0) + f["n"] * 0.05, Color("8a6a48"), false, Vector3(0, f["yaw"], sgn * 0.35), false)
	for i in 5:
		Build.put(worn, Build.sphere_mesh(0.22, 0.3), fc + f["t"] * (-4.0 + i * 2.0) + f["n"] * 0.2, Build.mat(Color("6f8f3a")), Vector3.ZERO, false)
	d["worn"] = worn
	# lively look: planters with flowers and bunting
	var lively := Node3D.new()
	add_child(lively)
	for sgn in [-1.0, 1.0]:
		var pp: Vector3 = f["face"] + f["n"] * 0.6 + f["t"] * sgn * 2.0
		Build.box(lively, Vector3(0.9, 0.5, 0.5), pp + Vector3(0, 0.25, 0), Color("b06a3c"), false, Vector3(0, f["yaw"], 0))
		for k in 4:
			Build.put(lively, Build.sphere_mesh(0.14), pp + Vector3(-0.3 + k * 0.2, 0.6, 0), Build.mat([Color("e2645a"), Color("f2c94c"), Color("e083c9"), Color("ffffff")][k]), Vector3.ZERO, false)
	for k in 12:
		var bp: Vector3 = f["face"] + f["n"] * 0.15 + f["t"] * (-5.5 + k * 1.0) + Vector3(0, 3.6 - absf(k - 5.5) * 0.04, 0)
		Build.put(lively, Build.prism_mesh(Vector3(0.45, 0.5, 0.04)), bp, Build.mat(Color.from_hsv(k * 0.13, 0.65, 0.95)), Vector3(PI, f["yaw"], 0), false)
	d["lively"] = lively
	# strategy A-frame by the door
	if type in Council.HAS_STRATEGY:
		var sp: Vector3 = Props.find_free(f["door"] - f["t"] * (2.4 if type != "store" else 4.0) + f["n"] * 0.2, Vector3(0.95, 1.2, 0.55), f["t"], f["yaw"])
		var st := _node_at(sp, f["yaw"])
		Props.add("a-frame", sp, Vector3(0.95, 1.2, 0.55), f["yaw"], st)
		Build.box(st, Vector3(0.9, 1.1, 0.06), Vector3(0, 0.55, 0.18), Color("2c3e50"), false, Vector3(-0.3, 0, 0))
		Build.box(st, Vector3(0.9, 1.1, 0.06), Vector3(0, 0.55, -0.18), Color("2c3e50"), false, Vector3(0.3, 0, 0))
		# printed on the front board of the A-frame, flush with its tilted face
		var sl := Build.label(st, "", Vector3(0, 0.627, 0.192), 24, Color.WHITE, Color(0, 0, 0, 0), Vector3(-0.3, 0, 0), Vector2(0.78, 0.5))
		d["strat"] = st
		d["strat_label"] = sl
		var it := world._add_interact(sp + Vector3(0, 1.0, 0), "strategy", "st:" + id, "", 1.8)
		it["biz"] = id
		d["strat_it"] = it
	# producers: a spot to lend a hand
	if type in ["farm", "greenhouse", "bakery"]:
		var hp: Vector3 = Props.find_free(f["door"] + f["t"] * -4.2, Vector3(2.1, 1.0, 0.7), f["t"], f["yaw"])
		var it2 := world._add_interact(hp + Vector3(0, 1.0, 0), "help", "help:" + id, "", 2.2)
		it2["biz"] = id
		var crate := _node_at(hp, f["yaw"])
		Props.add("produce crates", hp, Vector3(2.1, 1.0, 0.7), f["yaw"], crate)
		match type:
			"farm":
				for k in 3:
					Build.box(crate, Vector3(0.6, 0.4, 0.5), Vector3(-0.7 + k * 0.7, 0.2, 0), Color("c08f5a"))
					Build.box(crate, Vector3(0.5, 0.1, 0.4), Vector3(-0.7 + k * 0.7, 0.42, 0), [Color("e04f3f"), Color("f2a33a"), Color("e0c060")][k], false)
			"bakery":
				Build.box(crate, Vector3(1.0, 0.9, 0.7), Vector3(0, 0.45, 0), Color("c9a479"))
				Build.box(crate, Vector3(0.9, 0.05, 0.6), Vector3(0, 0.92, 0), Color("e0a85a"), false)
			_:
				Build.box(crate, Vector3(1.1, 0.4, 0.6), Vector3(0, 0.2, 0), Color("8a5a3c"))
				for k in 4:
					Build.put(crate, Build.sphere_mesh(0.16), Vector3(-0.4 + k * 0.27, 0.5, 0), Build.mat(Color("5cb85c")), Vector3.ZERO, false)
	return d


func _sign_label(parent: Node3D, pos: Vector3, fit: Vector2, yaw := 0.0) -> Label3D:
	return Build.label(parent, "", pos, 40, UITheme.INK, Color(0, 0, 0, 0), Vector3(0, yaw, 0), fit)


func _make_manager(d: Dictionary, id: String, m: Dictionary) -> void:
	var f := _frame(id)
	var pos: Vector3 = f["door"] + f["t"] * 1.7
	var n := _node_at(pos, f["yaw"])
	var col: Color = Council.TRAIT_COLOR.get(m["trait"], UITheme.ACCENT)
	Build.put(n, Build.capsule_mesh(0.3, 1.2), Vector3(0, 0.95, 0), Build.mat(col))
	Build.put(n, Build.sphere_mesh(0.24), Vector3(0, 1.75, 0), Build.mat(Color("f2c9a8")))
	Build.put(n, Build.sphere_mesh(0.25, 0.3), Vector3(0, 1.88, -0.03), Build.mat(Color("3b2a20")))
	Build.box(n, Vector3(0.28, 0.36, 0.05), Vector3(0.18, 1.1, 0.29), Color("fbfbf7"), false)
	var l := Build.label(n, m["name"], Vector3(0, 2.3, 0), 40, Color.WHITE, col.darkened(0.4))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	d["mgr"] = n
	d["mgr_name"] = m["name"]
	var it := world._add_interact(pos + Vector3(0, 1.0, 0), "manager", "mg:" + id, "%s · %s" % [m["name"], Council.TRAIT_NAME[m["trait"]]], 2.0)
	it["biz"] = id


func _vitality(b: Dictionary) -> float:
	var v := 0.55
	v += clampf(b["profit_yday"] / 80.0, -0.4, 0.3)
	v += 0.1 if b["cash"] > 400.0 else (-0.3 if b["cash"] < 80.0 else 0.0)
	v -= 0.25 if b.get("factor", 1.0) < 0.9 else 0.0
	if b.has("plant") and b["plant"]["broken"]:
		v -= 0.4
	return v


func _sub_number(b: Dictionary) -> String:
	if b.has("plant"):
		var pl: Dictionary = b["plant"]
		return "broken" if pl["broken"] else "%d%%" % int(pl["throttle"] * 100)
	match b["type"]:
		"store", "warehouse":
			var r := 0.0
			for g in b["targets"]:
				r += minf(1.0, b["stock"].get(g, 0.0) / maxf(1.0, b["targets"][g]))
			return "%d%%" % roundi(r / maxf(1, b["targets"].size()) * 100)
		"hub":
			return "%d trucks" % b.get("trucks", 0)
	var sum := 0.0
	for k in b["produced_today"]:
		sum += b["produced_today"][k]
	return "+%d" % int(sum)


# ---------------------------------------------------------------- houses

## Worn / lively touches on a house front. `face` is the front wall at the door; houses are
## rebuilt when their residents' income changes, so the decor moves with the wall.
func place_house(id: String, face: Vector3, yaw: float) -> void:
	if not _houses.has(id):
		_houses[id] = _house_decor()
	for k in ["worn", "lively"]:
		var n: Node3D = _houses[id][k]
		n.position = face
		n.rotation = Vector3(0, yaw, 0)


func _house_decor() -> Dictionary:
	var worn := Node3D.new()
	add_child(worn)
	for i in 2:
		var g := Build.box(worn, Vector3(1.0, 0.8, 0.04), Vector3(-1.9 + i * 3.8, 1.2, 0.06), Color(0.25, 0.22, 0.18), false, Vector3.ZERO, false)
		g.transparency = 0.5
	for i in 4:
		Build.put(worn, Build.sphere_mesh(0.2, 0.28), Vector3(-3.0 + i * 2.0, 0, 0.25), Build.mat(Color("6f8f3a")), Vector3.ZERO, false)
	var lively := Node3D.new()
	add_child(lively)
	for sgn in [-1.0, 1.0]:
		var p := Vector3(sgn * 1.6, 0.9, 0.2)
		Build.box(lively, Vector3(0.9, 0.22, 0.26), p, Color("b06a3c"), false, Vector3.ZERO, false)
		for k in 3:
			Build.put(lively, Build.sphere_mesh(0.11), p + Vector3(-0.3 + k * 0.3, 0.18, 0), Build.mat([Color("e2645a"), Color("f2c94c"), Color("e083c9")][k]), Vector3.ZERO, false)
	worn.visible = false
	lively.visible = false
	return {"worn": worn, "lively": lively}


# ---------------------------------------------------------------- goals board (Town Hall)

func _make_goals_board() -> void:
	var o: Dictionary = Layout.OFFICE
	var basis := Basis(Vector3.UP, o["rot"])
	var p := Layout.to3(o["pos"]) + basis * Vector3(o["size"].x * 0.5 - 0.45, 0, 5.5)
	var n := _node_at(p, o["rot"] - PI / 2)
	Build.box(n, Vector3(3.6, 2.2, 0.08), Vector3(0, 2.3, 0), Color("2f4a3a"), false)
	Build.box(n, Vector3(3.8, 0.12, 0.14), Vector3(0, 1.17, 0.03), Color("a8774f"), false)
	_stage_label = Build.label(n, "", Vector3(0, 3.1, 0.045), 64, Color("f2c94c"), Color(0, 0, 0, 0), Vector3.ZERO, Vector2(3.3, 0.36))
	for i in 3:
		var l := Build.label(n, "", Vector3(-1.55, 2.6 - i * 0.48, 0.045), 44, Color.WHITE, Color(0, 0, 0, 0), Vector3.ZERO, Vector2(3.1, 0.38))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_goal_labels.append(l)


# ---------------------------------------------------------------- state

func apply(s: Dictionary) -> void:
	_state = s
	var biz: Dictionary = s.get("biz", {})
	for id in biz:
		var b: Dictionary = biz[id]
		if b["type"] == "office":
			continue
		if not _biz.has(id):
			var d := _make_biz(id, b["type"])
			if d.is_empty():
				continue
			_biz[id] = d
		var d2: Dictionary = _biz[id]
		var pr: float = b["profit_yday"]
		var txt := ("+" if pr >= 0 else "-") + UITheme.money(absf(pr)) + "/d"
		for k in ["sign_a", "back_a"]:
			(d2[k] as Label3D).text = txt
			(d2[k] as Label3D).modulate = UITheme.GOOD if pr >= 0 else UITheme.BAD
		for k in ["sign_b", "back_b"]:
			(d2[k] as Label3D).text = _sub_number(b)
		var vit := _vitality(b)
		(d2["worn"] as Node3D).visible = vit < 0.35
		(d2["lively"] as Node3D).visible = vit > 0.72
		if d2.has("strat_label"):
			var stg: String = b.get("strategy", "balanced")
			var sl: Label3D = d2["strat_label"]
			sl.text = Council.STRATEGY_NAME[stg].to_upper()
			sl.modulate = STRAT_COLOR[stg].lightened(0.35)
			var nxt: String = Council.STRATEGIES[(Council.STRATEGIES.find(stg) + 1) % 3]
			d2["strat_it"]["text"] = ("%s  >  %s" % [Council.STRATEGY_NAME[stg], Council.STRATEGY_NAME[nxt]]) if b["mode"] != "npc" else Council.STRATEGY_NAME[stg]
		var mname: String = b.get("manager", {}).get("name", "")
		if d2.get("mgr_name", "") != mname:
			if d2.has("mgr"):
				(d2["mgr"] as Node).queue_free()
				d2.erase("mgr")
				world._remove_interact("mg:" + id)
			d2["mgr_name"] = ""
			if mname != "":
				_make_manager(d2, id, b["manager"])
	for it in world.interactables:
		if it["kind"] == "help":
			it["text"] = "Hold E: help"
	# houses
	var homes: Dictionary = s.get("council", {}).get("homes", {})
	for l in s.get("lots", []):
		if l["kind"] == "house" and not _houses.has(l["id"]):
			var b: Node = world.house_nodes.get(l["id"])
			if b and is_instance_valid(b) and b.has_meta("face"):
				place_house(l["id"], b.get_meta("face"), Layout.lot_by_id(l["id"])["rot"])
	for hid in _houses:
		var hv: float = homes.get(hid, -1.0)
		(_houses[hid]["worn"] as Node3D).visible = hv >= 0.0 and hv < 0.35
		(_houses[hid]["lively"] as Node3D).visible = hv > 0.68
	# ribbons on finished buildings
	var seen := {}
	for l in s.get("lots", []):
		if l.get("ribbon", false):
			seen[l["id"]] = true
			if not _ribbons.has(l["id"]):
				_ribbons[l["id"]] = _make_ribbon(l)
	for id in _ribbons.keys():
		if not seen.has(id):
			(_ribbons[id] as Node).queue_free()
			_ribbons.erase(id)
			world._remove_interact("rb:" + id)
	# goals board
	var co: Dictionary = s.get("council", {})
	if _stage_label:
		_stage_label.text = "* %s *" % Council.stage_name(co.get("stage", 0)).to_upper()
		var gs: Array = co.get("goals", [])
		for i in _goal_labels.size():
			var gl: Label3D = _goal_labels[i]
			if i < gs.size():
				gl.text = ("[x]  " if gs[i]["done"] else "[  ]  ") + gs[i]["text"]
				gl.modulate = Color("9be29b") if gs[i]["done"] else Color.WHITE
			else:
				gl.text = ""


func _make_ribbon(l: Dictionary) -> Node3D:
	var f := _frame(l["id"])
	var n := _node_at(f["door"] + f["n"] * 0.6, f["yaw"])
	for sgn in [-1.0, 1.0]:
		Build.box(n, Vector3(0.12, 1.3, 0.12), Vector3(sgn * 1.8, 0.65, 0), Color("d8c3a5"), false)
		Build.put(n, Build.sphere_mesh(0.12), Vector3(sgn * 1.8, 1.35, 0), Build.mat(Color("f2c94c")), Vector3.ZERO, false)
	Build.box(n, Vector3(3.6, 0.18, 0.03), Vector3(0, 1.05, 0), Color("d9342b"), false, Vector3.ZERO, false)
	Build.put(n, Build.sphere_mesh(0.2), Vector3(0, 1.05, 0.03), Build.mat(Color("b02a22")), Vector3.ZERO, false)
	var it := world._add_interact(f["door"] + f["n"] * 0.6 + Vector3(0, 1.0, 0), "ribbon", "rb:" + l["id"], "Cut the ribbon", 2.6)
	it["lot"] = l["id"]
	it["what"] = l["kind"]
	return n


# ---------------------------------------------------------------- villagers: faces and chatter

func _face_texture(mood: int) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col: Color = {1: Color("3fbf6e"), 2: Color("f2b632"), 3: Color("e2453c")}[mood]
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length()
			if d < 30.0:
				img.set_pixel(x, y, col if d < 27.0 else Color.WHITE)
	for e in [Vector2(22, 24), Vector2(42, 24)]:
		for y in range(-4, 5):
			for x in range(-4, 5):
				if Vector2(x, y).length() < 4.2:
					img.set_pixel(int(e.x) + x, int(e.y) + y, Color.WHITE)
	for x in range(18, 47):
		var u := (x - 32.0) / 14.0
		var y := 0.0
		match mood:
			1:
				y = 38.0 + 8.0 * (1.0 - u * u)
			2:
				y = 42.0
			3:
				y = 46.0 - 7.0 * (1.0 - u * u)
		for k in range(-2, 2):
			img.set_pixel(x, clampi(int(y) + k, 0, 63), Color.WHITE)
	return ImageTexture.create_from_image(img)


func face(mood: int) -> Texture2D:
	return _faces.get(mood, null)


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.2
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	var chatter: Dictionary = _state.get("council", {}).get("chatter", {})
	for id in world.npc_views:
		var v: Dictionary = world.npc_views[id]
		var node: Node3D = v["node"]
		var d := node.global_position.distance_to(cp)
		var mood_s: Sprite3D = v["mood"]
		mood_s.visible = node.visible and v.get("mood_id", 0) != 0 and d < 16.0
		var has_line := chatter.has(id) and node.visible and d < 22.0
		var base_y := 1.6 if (int(v.get("flags", 0)) & 16) != 0 else (2.75 if v.has("label") else 2.25)
		if has_line:
			if _bubbles.has(id) and not is_instance_valid(_bubbles[id]):
				_bubbles.erase(id)
			if not _bubbles.has(id):
				var l := Label3D.new()
				l.font_size = 40
				l.pixel_size = 0.0055
				l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				l.modulate = Color.WHITE
				l.outline_size = 14
				l.outline_modulate = Color(0.12, 0.16, 0.28, 0.92)
				l.position = Vector3(0, base_y + 0.4, 0)
				l.no_depth_test = false
				node.add_child(l)
				_bubbles[id] = l
			(_bubbles[id] as Label3D).text = chatter[id]
			mood_s.position.y = base_y + 0.8
		else:
			mood_s.position.y = base_y
			if _bubbles.has(id):
				if is_instance_valid(_bubbles[id]):
					(_bubbles[id] as Node).queue_free()
				_bubbles.erase(id)


## Things a person carries for a while: 1 a protest sign, 2 a campaign flag.
func npc_extra(view: Dictionary, extra: int) -> void:
	if view.has("extra_node"):
		(view["extra_node"] as Node).queue_free()
		view.erase("extra_node")
	if extra == 0:
		return
	var n := Node3D.new()
	(view["body"] as Node3D).add_child(n)
	var k := Kit.new()
	k.tube(Vector3(0.32, 0.6, 0.12), Vector3(0.32, 2.3, 0.12), 0.025, Color("a8774f"), Kit.MATTE, 6)
	if extra == 1:
		k.box(Vector3(0.75, 0.5, 0.04), Vector3(0.32, 2.15, 0.12), Color("fbfbf7"), Kit.MATTE, 0.01)
		k.box(Vector3(0.55, 0.08, 0.05), Vector3(0.32, 2.2, 0.12), UITheme.BAD, Kit.MATTE, 0.0)
		k.box(Vector3(0.4, 0.08, 0.05), Vector3(0.32, 2.05, 0.12), UITheme.BAD, Kit.MATTE, 0.0)
	else:
		k.box(Vector3(0.5, 0.34, 0.03), Vector3(0.58, 2.1, 0.12), Color("4f7fc4"), Kit.MATTE, 0.0)
		k.box(Vector3(0.18, 0.18, 0.04), Vector3(0.58, 2.1, 0.12), Color("f2c84b"), Kit.MATTE, 0.0)
	k.commit(n, "Extra")
	view["extra_node"] = n

