class_name EntranceView
extends Node3D
## Doors that swing open when someone walks up to them, roll-up doors that lift for trucks,
## and the painted bays and loading zones trucks park in. Positions come from Entrances, the
## same numbers the simulation walks and drives by.

const SWING := 1.66             # how far a door swings open (radians)
const NEAR_DOOR := 1.9          # a person this close (m) opens a door
const NEAR_GARAGE := 9.5        # a truck this close opens a roll-up door
const CELL := 4.0
const PAINT := Color("f2c94c")
const PAD := Color("8d93a0")

var world: World
var _places := {}               # id -> {nodes: [Node3D], doors: [door state]}
var _cells := {}                # Vector2i -> [door state]
var _garages: Array = []
var _timer := 0.0
var _moving: Array = []
var _uid := 0
static var _leaf_cache := {}
static var _dark: StandardMaterial3D


func _init(w: World) -> void:
	world = w
	name = "Entrances"


## (Re)builds the doors and bays of a place for the kind of building on it.
func set_place(id: String, kind: String, curb := false) -> void:
	clear(id)
	var def := Entrances.def_of(id)
	if def.is_empty() or kind == "":
		return
	var t := Entrances.xf(def)
	var entry := {"nodes": [], "doors": []}
	_places[id] = entry
	var d := Entrances.door(id, kind)
	if not d.is_empty() and not d["gap"]:
		entry["doors"].append(_make_door(entry, t, d))
	for g in Entrances.garages(id, kind):
		var gs := _make_garage(entry, t, g)
		entry["doors"].append(gs)
	var pads := Entrances.pads(id, kind)
	if not pads.is_empty():
		_make_pads(entry, t, pads, id == Builder.ID)
	if curb:
		for b in Entrances.bays(id, kind):
			if b["curb"]:
				_make_zone(entry, b)
	_reindex()


func clear(id: String) -> void:
	if not _places.has(id):
		return
	for n in _places[id]["nodes"]:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_places.erase(id)
	_reindex()


func _reindex() -> void:
	_cells.clear()
	_garages.clear()
	_moving.clear()
	for e in _places.values():
		for st in e["doors"]:
			if st["garage"]:
				_garages.append(st)
			else:
				var c := Vector2i(floori(st["at"].x / CELL), floori(st["at"].z / CELL))
				if not _cells.has(c):
					_cells[c] = []
				_cells[c].append(st)


func _dark_mat() -> StandardMaterial3D:
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = Color(0.11, 0.1, 0.1)
		_dark.roughness = 1.0
	return _dark


func _leaf_mesh(w: float, h: float, col: Color, hinge: float, glazed: bool) -> ArrayMesh:
	var key := "%.2f|%.2f|%s|%d|%s" % [w, h, col.to_html(), int(hinge), glazed]
	if _leaf_cache.has(key):
		return _leaf_cache[key]
	var k := Kit.new()
	var cx := -hinge * w / 2
	k.box(Vector3(w, h, 0.06), Vector3(cx, h / 2, 0), col, Kit.SATIN, 0.01)
	if glazed:
		k.box(Vector3(w * 0.6, h * 0.45, 0.07), Vector3(cx, h * 0.66, 0), Models.GLASS_BLUE, Kit.WINDOW, 0.0)
	else:
		k.box(Vector3(w * 0.62, h * 0.3, 0.08), Vector3(cx, h * 0.7, 0), col.lightened(0.06), Kit.SATIN, 0.012)
		k.box(Vector3(w * 0.62, h * 0.3, 0.08), Vector3(cx, h * 0.27, 0), col.lightened(0.06), Kit.SATIN, 0.012)
	k.box(Vector3(0.12, 0.03, 0.14), Vector3(cx - hinge * w * 0.33, h * 0.48, 0), Color("d8c27a"), Kit.METAL, 0.01)
	var m := k.to_mesh()
	_leaf_cache[key] = m
	return m


func _make_door(entry: Dictionary, t: Transform3D, d: Dictionary) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	entry["nodes"].append(root)
	root.transform = t * Transform3D(Basis(Vector3.UP, d["yaw"]), d["p"])
	var w: float = d["w"]
	var h: float = d["h"]
	var hinge: float = d["hinge"]
	var drawn: bool = d["draw"]
	var z := 0.04 if drawn else 0.17
	if drawn:
		# a door the model doesn't have: frame and threshold too
		var k := Kit.new()
		for s in [-1.0, 1.0]:
			k.box(Vector3(0.12, h + 0.1, 0.16), Vector3(s * (w / 2 + 0.06), (h + 0.1) / 2, 0.06), Models.OFFWHITE, Kit.SATIN, 0.01)
		k.box(Vector3(w + 0.36, 0.14, 0.2), Vector3(0, h + 0.1, 0.08), Models.OFFWHITE, Kit.SATIN, 0.01)
		k.commit(root, "DoorFrame")
	var dark := MeshInstance3D.new()
	dark.mesh = Build.box_mesh(Vector3(w, h, 0.02))
	dark.material_override = _dark_mat()
	dark.position = Vector3(0, h / 2, z)
	dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dark.visible = false
	root.add_child(dark)
	var pivot := Node3D.new()
	pivot.position = Vector3(hinge * w / 2, 0, z + 0.04)
	root.add_child(pivot)
	var leaf := MeshInstance3D.new()
	leaf.mesh = _leaf_mesh(w, h, d["col"], hinge, drawn and w < 1.3 and d["col"].v > 0.9)
	pivot.add_child(leaf)
	pivot.visible = drawn
	var at: Vector3 = root.transform * Vector3(0, 0, 0.5)
	_uid += 1
	return {"uid": _uid, "garage": false, "at": at, "dark": dark, "pivot": pivot, "hinge": hinge, "drawn": drawn, "open": 0.0, "want": 0.0}


func _make_garage(entry: Dictionary, t: Transform3D, g: Dictionary) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	entry["nodes"].append(root)
	root.transform = t * Transform3D(Basis.IDENTITY, g["p"] + Vector3(0, 0, g["z"]))
	var w: float = g["w"]
	var h: float = g["h"]
	var lift := Node3D.new()
	lift.scale = Vector3(1, 0.001, 1)
	lift.visible = false
	root.add_child(lift)
	var dark := MeshInstance3D.new()
	dark.mesh = Build.box_mesh(Vector3(w, h, 0.02))
	dark.material_override = _dark_mat()
	dark.position = Vector3(0, h / 2, 0)
	dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lift.add_child(dark)
	var at: Vector3 = root.transform * Vector3(0, 0, 1.0)
	_uid += 1
	return {"uid": _uid, "garage": true, "at": at, "inv": root.transform.affine_inverse(), "half": w / 2 + 1.0, "lift": lift, "open": 0.0, "want": 0.0}


## Asphalt pads with painted bay lines, local to the building.
func _make_pads(entry: Dictionary, t: Transform3D, pads: Array, parking: bool) -> void:
	var root := Node3D.new()
	add_child(root)
	entry["nodes"].append(root)
	root.transform = t
	var k := Kit.new()
	var line := Color("f1f0ea") if parking else PAINT
	for p in pads:
		var c: Vector3 = p["p"]
		var sz: Vector2 = p["size"]
		k.box(Vector3(sz.x, 0.04, sz.y), c + Vector3(0, 0.02, 0), PAD, Kit.MATTE, 0.0)
		Props.add_at("truck bay", t.origin, def_rot(t), c, Vector3(sz.x, 3.5, sz.y), root)
		var hx := sz.x / 2 - 0.08
		var hz := sz.y / 2 - 0.08
		var n: int = p["slots"]
		if parking:
			# open at the front: side lines and a back line per bay
			for i in n + 1:
				var x := -sz.x / 2 + 0.08 + (sz.x - 0.16) * i / n
				k.box(Vector3(0.12, 0.02, sz.y - 0.3), c + Vector3(x, 0.045, -0.15), line, Kit.MATTE, 0.0)
			k.box(Vector3(sz.x - 0.16, 0.02, 0.12), c + Vector3(0, 0.045, -hz), line, Kit.MATTE, 0.0)
		else:
			for s in [-1.0, 1.0]:
				k.box(Vector3(0.14, 0.02, sz.y - 0.16), c + Vector3(s * hx, 0.045, 0), line, Kit.MATTE, 0.0)
				k.box(Vector3(sz.x - 0.16, 0.02, 0.14), c + Vector3(0, 0.045, s * hz), line, Kit.MATTE, 0.0)
			# hatching: a loading bay, keep clear
			var long_x := sz.x >= sz.y
			var len := sz.x if long_x else sz.y
			var j := -len / 2 + 0.9
			while j < len / 2 - 0.5:
				var off := Vector3(j, 0.045, 0) if long_x else Vector3(0, 0.045, j)
				k.box(Vector3(0.12, 0.02, (sz.y if long_x else sz.x) * 0.55), c + off, line, Kit.MATTE, 0.0, Vector3(0, 0.6, 0))
				j += 1.4
	for mi in k.commit(root, "Bays"):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func def_rot(t: Transform3D) -> float:
	return t.basis.get_euler().y


## A loading zone painted on the road at the kerb.
func _make_zone(entry: Dictionary, b: Dictionary) -> void:
	var root := Node3D.new()
	add_child(root)
	entry["nodes"].append(root)
	root.position = b["pos"]
	root.rotation.y = b["yaw"]
	var k := Kit.new()
	var hw := 1.25
	var hl := 3.7
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.14, 0.02, hl * 2), Vector3(s * hw, 0.048, 0), PAINT, Kit.MATTE, 0.0)
		k.box(Vector3(hw * 2, 0.02, 0.14), Vector3(0, 0.048, s * hl), PAINT, Kit.MATTE, 0.0)
	for i in 4:
		k.box(Vector3(0.12, 0.02, 2.4), Vector3(0, 0.048, -2.4 + i * 1.6), PAINT, Kit.MATTE, 0.0, Vector3(0, 0.75, 0))
	for mi in k.commit(root, "LoadingZone"):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.1
		_sense()
	for st in _moving.duplicate():
		if not is_instance_valid(st.get("lift", st.get("pivot"))):
			_moving.erase(st)
			continue
		var o: float = st["open"]
		var want: float = st["want"]
		o = move_toward(o, want, delta * (3.2 if want > o else 1.6))
		st["open"] = o
		if st["garage"]:
			var lift: Node3D = st["lift"]
			lift.visible = o > 0.01
			lift.scale = Vector3(1, maxf(0.001, o), 1)
		else:
			var e := o * (2.0 - o)   # ease out
			var pivot: Node3D = st["pivot"]
			pivot.visible = st["drawn"] or o > 0.01
			pivot.rotation.y = st["hinge"] * e * SWING
			(st["dark"] as Node3D).visible = o > 0.01
		if is_equal_approx(o, want):
			_moving = _moving.filter(func(m): return m["uid"] != st["uid"])


## Which doors have someone (or a truck) at them.
func _sense() -> void:
	var hit := {}
	for v in world.npc_views.values():
		var n: Node3D = v["node"]
		if not n.visible:
			continue
		var p := n.position
		var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var cell := c + Vector2i(dx, dz)
				if not _cells.has(cell):
					continue
				for st in _cells[cell]:
					var a: Vector3 = st["at"]
					if Vector2(p.x - a.x, p.z - a.z).length_squared() < NEAR_DOOR * NEAR_DOOR and absf(p.y - a.y) < 1.6:
						hit[st["uid"]] = true
	# a roll-up door lifts for a truck lined up with it that is moving, or still inside
	var moving := {}
	for id in world.truck_views:
		var tv: Dictionary = world.truck_views[id]
		var tp: Vector3 = (tv["node"] as Node3D).position
		moving[id] = tv.has("_seen") and (tv["_seen"] as Vector3).distance_to(tp) > 0.03
		tv["_seen"] = tp
	for st in _garages:
		var inv: Transform3D = st["inv"]
		for id in world.truck_views:
			var lp: Vector3 = inv * (world.truck_views[id]["node"] as Node3D).position
			if absf(lp.x) < st["half"] and lp.z > -8.0 and lp.z < NEAR_GARAGE and (moving[id] or lp.z < 0.5):
				hit[st["uid"]] = true
				break
	for c2 in _cells.values():
		for st in c2:
			_want(st, 1.0 if hit.has(st["uid"]) else 0.0)
	for st in _garages:
		_want(st, 1.0 if hit.has(st["uid"]) else 0.0)


func _want(st: Dictionary, w: float) -> void:
	if st["want"] == w:
		return
	st["want"] = w
	for m in _moving:
		if m["uid"] == st["uid"]:
			return
	_moving.append(st)
