class_name InfraView
extends Node3D
## What zoning and utilities look like in the world: zone signs, utility poles and boxes
## in hooked-up areas, planned roads and their survey stakes, work sites, and the small
## 3D map on the planning table in the Town Hall. Decorative only; the host decides everything.

const TABLE_POS := Vector3(5.6, 0, -19.8)     # inside the Town Hall (Layout.OFFICE pos + 5.6, 0, 2.0)
const TABLE_SIZE := Vector2(2.8, 1.7)
const MAP_MIN := Vector2(-150, -80)
const MAP_MAX := Vector2(118, 80)

var world: World
var _signs := {}        # parcel -> {node, label, dots: {u: MeshInstance3D}, key}
var _decor := {}        # "parcel|util" -> Node3D
var _roads := {}        # road id -> {node, built}
var _sites := {}        # work id -> {node, label, strip, len, workers}
var _table_tiles := {}  # parcel -> MeshInstance3D
var _table_roads := {}  # road id -> MeshInstance3D
var _t := 0.0


func _init(w: World) -> void:
	world = w


func _ready() -> void:
	name = "Infrastructure"
	for p in Layout.PARCELS:
		_make_sign(p)
	for k in Layout.PLANNED_ROADS:
		_set_road(k, false)
	_make_table()


func _process(delta: float) -> void:
	_t += delta
	for s in _sites.values():
		for i in s["workers"].size():
			var w: Node3D = s["workers"][i]
			w.position.y = absf(sin(_t * 5.0 + i * 1.7)) * 0.15
			w.rotation.x = sin(_t * 5.0 + i * 1.7) * 0.25


# ---------------------------------------------------------------- zone signs

func _make_sign(p: Dictionary) -> void:
	var pos: Vector2 = p["sign"]
	var n := Node3D.new()
	n.position = Layout.to3(pos)
	n.rotation.y = 0.0 if pos.y < 0.0 else PI
	add_child(n)
	# posts stand behind the board so they never cut through the writing
	Build.box(n, Vector3(0.12, 2.6, 0.12), Vector3(-0.9, 1.3, -0.1), Color("6b6f7a"), false)
	Build.box(n, Vector3(0.12, 2.6, 0.12), Vector3(0.9, 1.3, -0.1), Color("6b6f7a"), false)
	var board := Build.box(n, Vector3(2.4, 1.3, 0.08), Vector3(0, 2.0, 0), Color.WHITE)
	Props.add("zone sign", n.position + Basis(Vector3.UP, n.rotation.y) * Vector3(0, 0, -0.04), Vector3(2.4, 2.7, 0.35), n.rotation.y)
	board.material_override = Build.mat(Color.WHITE).duplicate()
	var lbl := Build.label(n, "", Vector3(0, 2.13, 0.045), 26, Color("26324d"), Color(0, 0, 0, 0), Vector3.ZERO, Vector2(2.0, 0.85))
	Build.label(n, p["name"].to_upper(), Vector3(0, 2.0, -0.045), 30, Color("26324d"), Color(0, 0, 0, 0), Vector3(0, PI, 0), Vector2(1.5, 1.1))
	var dots := {}
	for i in Infra.UTILS.size():
		var u: String = Infra.UTILS[i]
		var d := Build.put(n, Build.box_mesh(Vector3(0.34, 0.22, 0.04)), Vector3(-0.84 + i * 0.42, 1.48, 0.06), Build.mat(Color("d0d4de")), Vector3.ZERO, false)
		Build.label(n, Infra.UTIL_SHORT[u], Vector3(-0.84 + i * 0.42, 1.48, 0.085), 16, Color.WHITE, Color(0, 0, 0, 0), Vector3.ZERO, Vector2(0.28, 0.16))
		dots[u] = d
	_signs[p["id"]] = {"node": n, "label": lbl, "board": board, "dots": dots, "key": ""}
	var it := world._add_interact(Layout.to3(pos, 1.0), "zone_sign", "zs:" + p["id"], "Zone sign", 2.4)
	it["parcel"] = p["id"]


func _update_sign(pid: String, pc: Dictionary) -> void:
	var s: Dictionary = _signs[pid]
	var key := "%s|%s|%s|%s" % [pc["zone"], pc["mixed"], pc["released"], pc["hook"]]
	if s["key"] == key:
		return
	s["key"] = key
	var zone: String = pc["zone"]
	var line2 := "Not zoned yet" if zone == "" else "%s · %s" % [zone.capitalize(), "mixed use" if pc["mixed"] else "strict"]
	(s["label"] as Label3D).text = "%s\n%s%s" % [pc["name"].to_upper(), line2, "\nPlots open to developers" if pc["released"] else ""]
	var m: StandardMaterial3D = (s["board"] as MeshInstance3D).material_override
	m.albedo_color = Color.WHITE.lerp(Infra.ZONE_COLOR.get(zone, Color.WHITE), 0.45)
	for u in Infra.UTILS:
		(s["dots"][u] as MeshInstance3D).material_override = Build.mat(Infra.UTIL_COLOR[u] if pc["hook"][u] else Color("c4c8d2"))


# ---------------------------------------------------------------- utility decor

func _set_decor(pid: String, u: String, on: bool) -> void:
	var key := pid + "|" + u
	if _decor.has(key) == on:
		return
	if not on:
		(_decor[key] as Node).queue_free()
		_decor.erase(key)
		return
	var n := Node3D.new()
	add_child(n)
	_decor[key] = n
	var pts: Array = Layout.parcel_by_id(pid)["decor"]
	for i in pts.size():
		var p: Vector2 = pts[i]
		var side := _side_dir(p)
		var along := Vector3(side.z, 0, -side.x)   # slide this way to step around other props
		var at := Layout.to3(p)
		match u:
			"power":
				var nb: Vector2 = pts[i + 1] if i + 1 < pts.size() and pts[i + 1].distance_to(p) < 20.0 else (pts[i - 1] if i > 0 else p + Vector2(0, 1))
				var yaw := atan2(nb.x - p.x, nb.y - p.y)
				_pole(n, at, yaw)
				Props.add("utility pole", at, Vector3(0.4, 5.7, 0.4), 0.0, n)
				if i > 0:
					var prev: Vector2 = pts[i - 1]
					if prev.distance_to(p) < 20.0:
						_wire(n, Layout.to3(prev, 5.3), Layout.to3(p, 5.3))
			"water":
				if i % 2 == 0:
					var hp := Props.find_free(at + side * 1.3, Vector3(0.6, 1.0, 0.6), along)
					_hydrant(n, hp)
					Props.add("hydrant", hp, Vector3(0.6, 1.0, 0.6), 0.0, n)
				else:
					var k4 := Kit.new()
					var mp := at + side * 1.2
					k4.cyl(0.46, 0.04, mp + Vector3(0, 0.02, 0), Color("6a6e78"), Kit.METAL, 24, Vector3.ZERO, 0.01)
					for gx in range(-3, 4):
						k4.box(Vector3(0.04, 0.012, 0.7 - absf(gx) * 0.12), mp + Vector3(gx * 0.11, 0.045, 0), Color("585c66"), Kit.METAL, 0.0)
					k4.commit(n, "Manhole")
			"gas":
				if i % 2 == 1:
					var g := Node3D.new()
					g.position = Props.find_free(at - side * 1.2, Vector3(0.55, 1.0, 0.35), along)
					Props.add("gas meter", g.position, Vector3(0.55, 1.0, 0.35), 0.0, n)
					n.add_child(g)
					var k := Kit.new()
					k.box(Vector3(0.12, 0.3, 0.12), Vector3(0, 0.15, 0), Color("8a8f9c"), Kit.METAL, 0.02)
					k.box(Vector3(0.5, 0.62, 0.3), Vector3(0, 0.62, 0), Color("f2c94c"), Kit.SATIN, 0.05)
					k.box(Vector3(0.4, 0.2, 0.02), Vector3(0, 0.75, 0.155), Color("f7f3e6"), Kit.SATIN, 0.01)
					k.cyl(0.07, 0.03, Vector3(0, 0.52, 0.16), Color("e8e8e8"), Kit.SATIN, 16, Vector3(PI / 2, 0, 0), 0.01)
					k.tube(Vector3(-0.15, 0.31, 0), Vector3(-0.15, 0.0, 0), 0.03, Color("c9a640"), Kit.METAL)
					k.tube(Vector3(0.15, 0.31, 0), Vector3(0.15, 0.0, 0), 0.03, Color("c9a640"), Kit.METAL)
					k.commit(g, "GasMeter")
			"internet":
				if i % 3 == 1:
					var c := Node3D.new()
					c.position = Props.find_free(at + side * 1.4, Vector3(0.8, 1.25, 0.55), along)
					Props.add("street cabinet", c.position, Vector3(0.8, 1.25, 0.55), 0.0, n)
					n.add_child(c)
					var k2 := Kit.new()
					k2.box(Vector3(0.78, 0.12, 0.52), Vector3(0, 0.06, 0), Color("bdbcb8"), Kit.MATTE, 0.03)
					k2.box(Vector3(0.7, 1.05, 0.45), Vector3(0, 0.64, 0), Color("4f9e7a"), Kit.SATIN, 0.04)
					k2.box(Vector3(0.76, 0.06, 0.5), Vector3(0, 1.19, 0), Color("448c6b"), Kit.SATIN, 0.02)
					k2.box(Vector3(0.015, 0.95, 0.02), Vector3(0, 0.64, 0.23), Color("3a7a5c"), Kit.SATIN, 0.0)
					for vy in 5:
						k2.box(Vector3(0.22, 0.015, 0.02), Vector3(-0.2, 0.3 + vy * 0.05, 0.23), Color("3a7a5c"), Kit.SATIN, 0.0)
					k2.box(Vector3(0.03, 0.12, 0.04), Vector3(0.05, 0.7, 0.24), Color("cfd3d8"), Kit.METAL, 0.01)
					k2.commit(c, "Cabinet")
					Build.put(c, Build.sphere_mesh(0.035), Vector3(0.2, 1.0, 0.235), Build.mat(Color("8cf0a0"), 0.3, 3.0), Vector3.ZERO, false)
			"phone":
				if i == 0:
					var bp := Props.find_free(at - side * 1.6, Vector3(1.15, 2.7, 1.15), along)
					_phone_booth(n, bp)
					Props.add("phone booth", bp, Vector3(1.15, 2.7, 1.15), 0.0, n)
				elif i % 3 == 2:
					var k3 := Kit.new()
					var xp := Props.find_free(at - side * 1.4, Vector3(0.56, 0.95, 0.4), along)
					Props.add("phone box", xp, Vector3(0.56, 0.95, 0.4), 0.0, n)
					k3.box(Vector3(0.5, 0.9, 0.35), xp + Vector3(0, 0.45, 0), Color("8a8f9c"), Kit.SATIN, 0.04)
					k3.box(Vector3(0.56, 0.05, 0.4), xp + Vector3(0, 0.92, 0), Color("7a7f8a"), Kit.SATIN, 0.02)
					k3.commit(n, "PhoneBox")


## Which way is "away from the road" at a decor point, so boxes sit off the pavement.
func _side_dir(p: Vector2) -> Vector3:
	var q := p
	var best := 1e9
	var all := Layout.ROADS.duplicate()
	for k in Layout.PLANNED_ROADS:
		all.append([Layout.PLANNED_ROADS[k]["a"], Layout.PLANNED_ROADS[k]["b"]])
	for r in all:
		var c := Geometry2D.get_closest_point_to_segment(p, r[0], r[1])
		if c.distance_to(p) < best:
			best = c.distance_to(p)
			q = c
	var d := p - q
	if d.length() < 0.01:
		return Vector3(0, 0, 1)
	d = d.normalized()
	return Vector3(d.y, 0, -d.x) if absf(d.x) < absf(d.y) else Vector3(0, 0, 1)


func _pole(n: Node3D, at: Vector3, yaw: float) -> void:
	var k := Kit.new()
	var wood := Color("9a7458")
	k.lathe([Vector2(0.17, 0), Vector2(0.15, 0.4), Vector2(0.11, 5.6), Vector2(0.09, 5.7), Vector2(0.0, 5.72)], at, wood, Kit.MATTE, 12)
	k.push(at, yaw)
	k.box(Vector3(1.7, 0.13, 0.13), Vector3(0, 5.2, 0.05), wood.darkened(0.08), Kit.MATTE, 0.02)
	for sx in [-1.0, 1.0]:
		k.tube(Vector3(sx * 0.55, 5.2, 0.05), Vector3(0, 4.75, 0.05), 0.025, Color("6a6e78"), Kit.METAL)
	for x in [-0.65, 0.0, 0.65]:
		k.lathe([Vector2(0.05, 0), Vector2(0.07, 0.04), Vector2(0.045, 0.08), Vector2(0.065, 0.12), Vector2(0.04, 0.16), Vector2(0.0, 0.2)], Vector3(x, 5.27, 0.05), Color("cfe3f7"), Kit.SATIN, 10)
	# a transformer can on some poles
	if int(absf(at.x * 7.0 + at.z * 3.0)) % 3 == 0:
		k.cyl(0.28, 0.75, Vector3(0, 4.0, 0.36), Color("a7adb6"), Kit.SATIN, 16)
		k.cyl(0.3, 0.06, Vector3(0, 4.4, 0.36), Color("8f959e"), Kit.SATIN, 16, Vector3.ZERO, 0.0)
		k.box(Vector3(0.08, 0.5, 0.2), Vector3(0, 4.0, 0.12), Color("8f959e"), Kit.METAL, 0.01)
	k.pop()
	k.commit(n, "Pole")


func _wire(n: Node3D, a: Vector3, b: Vector3) -> void:
	var k := Kit.new()
	var d := (b - a).normalized()
	var perp := Vector3(d.z, 0, -d.x)
	for x in [-0.65, 0.65]:
		var off: Vector3 = perp * x + Vector3(0, 0.12, 0)
		# a sagging cable in a few straight pieces
		var prev := a + off
		for i in range(1, 9):
			var t := float(i) / 8.0
			var p := a.lerp(b, t) + off - Vector3(0, sin(t * PI) * 0.45, 0)
			k.tube(prev, p, 0.014, Color("2a2a32"), Kit.SATIN, 4)
			prev = p
	k.commit(n, "Wire")


func _hydrant(n: Node3D, at: Vector3) -> void:
	var red := Color("df5a43")
	var k := Kit.new()
	k.cyl(0.22, 0.08, at + Vector3(0, 0.04, 0), red.darkened(0.15), Kit.SATIN, 16, Vector3.ZERO, 0.02)
	k.lathe([Vector2(0.15, 0.0), Vector2(0.15, 0.55), Vector2(0.19, 0.58), Vector2(0.19, 0.64), Vector2(0.16, 0.66), Vector2(0.14, 0.78), Vector2(0.06, 0.86), Vector2(0.05, 0.92), Vector2(0.0, 0.93)], at + Vector3(0, 0.08, 0), red, Kit.SATIN, 18)
	for sx in [-1.0, 1.0]:
		k.cyl(0.07, 0.16, at + Vector3(sx * 0.2, 0.52, 0), red, Kit.SATIN, 12, Vector3(0, 0, PI / 2), 0.015)
		k.cyl(0.085, 0.04, at + Vector3(sx * 0.29, 0.52, 0), Color("d9dbe0"), Kit.METAL, 6, Vector3(0, 0, PI / 2), 0.0)
	k.cyl(0.09, 0.12, at + Vector3(0, 0.46, 0.18), red, Kit.SATIN, 12, Vector3(PI / 2, 0, 0), 0.015)
	k.commit(n, "Hydrant")


func _phone_booth(n: Node3D, at: Vector3) -> void:
	var b := Node3D.new()
	b.position = at
	n.add_child(b)
	var purple := Color("7d64c9")
	var k := Kit.new()
	k.box(Vector3(1.05, 0.08, 1.05), Vector3(0, 0.04, 0), Color("bdbcb8"), Kit.MATTE, 0.02)
	k.box(Vector3(1.1, 0.3, 1.1), Vector3(0, 2.4, 0), purple, Kit.SATIN, 0.06)
	k.box(Vector3(1.0, 0.1, 1.0), Vector3(0, 2.6, 0), purple.darkened(0.15), Kit.SATIN, 0.04)
	k.box(Vector3(0.9, 0.2, 0.02), Vector3(0, 2.4, 0.56), Color("f4f2ff"), Kit.GLOW, 0.01)
	for x in [-0.47, 0.47]:
		for z in [-0.47, 0.47]:
			k.box(Vector3(0.09, 2.25, 0.09), Vector3(x, 1.2, z), purple, Kit.SATIN, 0.02)
	for sd in [-1.0, 1.0]:
		k.box(Vector3(0.86, 1.9, 0.02), Vector3(0, 1.25, sd * 0.47), Color(0.85, 0.9, 1.0, 0.25), Kit.CLEAR, 0.0)
		k.box(Vector3(0.02, 1.9, 0.86), Vector3(sd * 0.47, 1.25, 0), Color(0.85, 0.9, 1.0, 0.25), Kit.CLEAR, 0.0)
		k.box(Vector3(0.86, 0.06, 0.05), Vector3(0, 0.9, sd * 0.47), purple, Kit.SATIN, 0.01)
	k.box(Vector3(0.32, 0.45, 0.14), Vector3(0, 1.4, -0.38), Color("2a3040"), Kit.SATIN, 0.03)
	k.box(Vector3(0.08, 0.22, 0.06), Vector3(0.1, 1.42, -0.29), Color("1d2130"), Kit.SATIN, 0.02)
	k.commit(b, "Booth")


func _set_road(id: String, built: bool) -> void:
	if _roads.has(id):
		if _roads[id]["built"] == built:
			return
		(_roads[id]["node"] as Node).queue_free()
	var rd: Dictionary = Layout.PLANNED_ROADS[id]
	var a := Layout.to3(rd["a"])
	var b := Layout.to3(rd["b"])
	var len := a.distance_to(b)
	var dir := (b - a).normalized()
	var perp := Vector3(-dir.z, 0, dir.x)
	var n := Node3D.new()
	add_child(n)
	var yaw := atan2(dir.x, dir.z)
	if built:
		Build.box(n, Vector3(7, 0.04, len), (a + b) * 0.5 + Vector3(0, 0.02, 0), World.ASPHALT, false, Vector3(0, yaw, 0), false)
		var d := 3.0
		while d < len - 2.0:
			Build.box(n, Vector3(0.18, 0.05, 2.0), a + dir * d + Vector3(0, 0.03, 0), Color("f6f0d2"), false, Vector3(0, yaw, 0), false)
			d += 5.0
		for s in [-1.0, 1.0]:
			Build.box(n, Vector3(2.2, 0.1, len - 8.0), (a + b) * 0.5 + perp * 4.6 * s + Vector3(0, 0.05, 0), World.SIDEWALK, false, Vector3(0, yaw, 0), false)
	else:
		var d2 := 4.0
		while d2 < len - 1.0:
			for s in [-1.0, 1.0]:
				var p: Vector3 = a + dir * d2 + perp * 3.5 * s
				Build.box(n, Vector3(0.08, 0.7, 0.08), p + Vector3(0, 0.35, 0), Color("d8c3a5"), false, Vector3.ZERO, false)
				Build.box(n, Vector3(0.1, 0.12, 0.1), p + Vector3(0, 0.72, 0), Color("f0a040"), false, Vector3.ZERO, false)
			d2 += 6.0
		var sp := a + dir * 6.0 + perp * 5.0
		Build.box(n, Vector3(0.1, 1.9, 0.1), sp + Vector3(0, 0.95, 0), Color("8a5a3c"), false)
		var face := atan2(perp.x, perp.z)
		for f in [face, face + PI]:
			Build.sign(n, "PLANNED ROAD\n" + rd["name"].to_upper(), sp + Vector3(0, 1.5, 0) + Basis(Vector3.UP, f) * Vector3(0, 0, 0.05), Vector2(1.6, 0.66), Color("3a3a42"), Color("f0a040"), Vector3(0, f, 0))
	_roads[id] = {"node": n, "built": built}


# ---------------------------------------------------------------- work sites

func _make_site(w: Dictionary) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var pos: Vector3 = w["pos"]
	n.position = pos
	for c in [Vector3(-1.2, 0, -1.0), Vector3(1.2, 0, -1.0), Vector3(-1.2, 0, 1.0), Vector3(1.2, 0, 1.0)]:
		Build.put(n, Build.cyl_mesh(0.04, 0.22, 0.6), c + Vector3(0, 0.3, 0), Build.mat(Color("f0803c")))
		Build.box(n, Vector3(0.3, 0.06, 0.3), c + Vector3(0, 0.03, 0), Color("f0803c"), false, Vector3.ZERO, false)
	Build.put(n, Build.sphere_mesh(0.8, 0.7), Vector3(0, 0.1, 0), Build.mat(Color("c9a479")), Vector3.ZERO, false)
	Build.put(n, Build.cyl_mesh(0.03, 0.03, 1.3), Vector3(0.5, 0.6, 0.2), Build.mat(Color("8a5a3c")), Vector3(0.4, 0, 0.3), false)
	# a two-sided board on a post beside the mound; the progress is written on both faces
	Build.box(n, Vector3(0.1, 2.3, 0.1), Vector3(1.9, 1.15, 0), Color("8a5a3c"), false)
	var lbl := Build.sign(n, "", Vector3(1.9, 1.75, 0.05), Vector2(1.9, 0.8), Color("3a3a42"), Color("f0a040"))
	var lbl_back := Build.sign(n, "", Vector3(1.9, 1.75, -0.05), Vector2(1.9, 0.8), Color("3a3a42"), Color("f0a040"), Vector3(0, PI, 0))
	lbl.set_meta("twin", lbl_back)
	var site := {"node": n, "label": lbl, "workers": [], "strip": null, "len": 0.0, "mode": ""}
	if w["kind"] == "road":
		var rd: Dictionary = Layout.PLANNED_ROADS[w["key"]]
		var a := Layout.to3(rd["a"])
		var b := Layout.to3(rd["b"])
		var strip := Build.box(self, Vector3(6.6, 0.05, 1.0), a, World.ASPHALT.lightened(0.1), false, Vector3.ZERO, false)
		strip.reparent(n)
		site["strip"] = strip
		site["a"] = a
		site["b"] = b
	return site


func _update_site(site: Dictionary, w: Dictionary) -> void:
	var pct := int(w["progress"] * 100.0)
	var by_hand: bool = w["mode"] == "hand"
	(site["label"] as Label3D).text = "WORK SITE: %s\n%d%%  %s" % [String(w["label"]).to_upper(), pct, "(by hand: hold E here)" if by_hand else "(crew at work)"]
	var twin: Label3D = (site["label"] as Label3D).get_meta("twin")
	twin.text = (site["label"] as Label3D).text
	if site["mode"] != w["mode"]:
		site["mode"] = w["mode"]
		for wk in site["workers"]:
			(wk as Node).queue_free()
		site["workers"] = []
		if not by_hand:
			for i in 2:
				var wk := Node3D.new()
				wk.position = Vector3(-0.7 + i * 1.6, 0, 1.8)
				(site["node"] as Node3D).add_child(wk)
				var holder := Node3D.new()
				wk.add_child(holder)
				Build.put(holder, Build.capsule_mesh(0.25, 0.9), Vector3(0, 0.75, 0), Build.mat(Color("f0803c")))
				Build.put(holder, Build.sphere_mesh(0.2), Vector3(0, 1.4, 0), Build.mat(Color("f2c9a8")))
				Build.put(holder, Build.sphere_mesh(0.23, 0.2), Vector3(0, 1.55, 0), Build.mat(Color("f2c94c")))
				site["workers"].append(holder)
	if site["strip"] != null:
		var a: Vector3 = site["a"]
		var b: Vector3 = site["b"]
		var len := maxf(0.5, a.distance_to(b) * w["progress"])
		var dir := (b - a).normalized()
		var strip: MeshInstance3D = site["strip"]
		strip.mesh = Build.box_mesh(Vector3(6.6, 0.05, len))
		strip.global_position = a + dir * len * 0.5 + Vector3(0, 0.03, 0)
		strip.global_rotation = Vector3(0, atan2(dir.x, dir.z), 0)


# ---------------------------------------------------------------- planning table (Town Hall)

func _to_table(p: Vector2) -> Vector3:
	var t := (p - MAP_MIN) / (MAP_MAX - MAP_MIN)
	return TABLE_POS + Vector3((t.x - 0.5) * TABLE_SIZE.x, 1.02, (t.y - 0.5) * TABLE_SIZE.y)


func _make_table() -> void:
	var t := StaticBody3D.new()
	t.position = TABLE_POS
	add_child(t)
	Build.box(t, Vector3(TABLE_SIZE.x + 0.3, 0.12, TABLE_SIZE.y + 0.3), Vector3(0, 0.94, 0), Color("a8774f"), true)
	for x in [-1.4, 1.4]:
		for z in [-0.8, 0.8]:
			Build.box(t, Vector3(0.12, 0.9, 0.12), Vector3(x, 0.45, z), Color("8a5a3c"), false)
	Build.box(t, Vector3(TABLE_SIZE.x, 0.02, TABLE_SIZE.y), Vector3(0, 1.01, 0), Color("9ad66e"), false, Vector3.ZERO, false)
	var sx := TABLE_SIZE.x / (MAP_MAX.x - MAP_MIN.x)
	var sz := TABLE_SIZE.y / (MAP_MAX.y - MAP_MIN.y)
	for p in Layout.PARCELS:
		var r: Array = p["rect"]
		var c := _to_table(Vector2((r[0] + r[2]) * 0.5, (r[1] + r[3]) * 0.5))
		var size := Vector3((r[2] - r[0]) * sx * 0.96, 0.012, (r[3] - r[1]) * sz * 0.96)
		_table_tiles[p["id"]] = Build.put(self, Build.box_mesh(size), c + Vector3(0, 0.005, 0), Build.mat(Color.WHITE), Vector3.ZERO, false)
	for r in Layout.ROADS:
		_table_road(r[0], r[1], Color("5d6476"))
	for k in Layout.PLANNED_ROADS:
		var rd: Dictionary = Layout.PLANNED_ROADS[k]
		_table_roads[k] = _table_road(rd["a"], rd["b"], Color("f0a040"))
	for b in [Layout.OFFICE, Layout.STORE, Layout.WAREHOUSE, Layout.FARM]:
		Build.put(self, Build.box_mesh(Vector3(0.05, 0.04, 0.05)), _to_table(b["pos"]) + Vector3(0, 0.03, 0), Build.mat(Color.WHITE), Vector3.ZERO, false)
	for h in Layout.HOUSES:
		Build.put(self, Build.box_mesh(Vector3(0.03, 0.03, 0.03)), _to_table(h["pos"]) + Vector3(0, 0.025, 0), Build.mat(Color("e2645a")), Vector3.ZERO, false)
	Build.label(self, "PLANNING TABLE", TABLE_POS + Vector3(0, 0.94, TABLE_SIZE.y * 0.5 + 0.154), 22, Color("f4f1ea"), Color(0, 0, 0, 0), Vector3.ZERO, Vector2(2.0, 0.085))
	world._add_interact(TABLE_POS + Vector3(0, 1.0, 0), "planning", "planning", "Planning table", 2.3)


func _table_road(a: Vector2, b: Vector2, col: Color) -> MeshInstance3D:
	var pa := _to_table(a)
	var pb := _to_table(b)
	var len := pa.distance_to(pb)
	var mi := Build.put(self, Build.box_mesh(Vector3(0.035, 0.02, len)), (pa + pb) * 0.5 + Vector3(0, 0.015, 0), Build.mat(col), Vector3.ZERO, false)
	mi.look_at_from_position(mi.position, mi.position + (pb - pa), Vector3.UP)
	return mi


# ---------------------------------------------------------------- state from the host

func apply(s: Dictionary) -> void:
	var parcels: Dictionary = s.get("parcels", {})
	for pid in parcels:
		var pc: Dictionary = parcels[pid]
		_update_sign(pid, pc)
		for u in Infra.UTILS:
			_set_decor(pid, u, pc["hook"][u])
		if _table_tiles.has(pid):
			(_table_tiles[pid] as MeshInstance3D).material_override = Build.mat(Infra.ZONE_COLOR.get(pc["zone"], Color.WHITE).lightened(0.15))
	var roads: Dictionary = s.get("roads", {})
	for k in roads:
		_set_road(k, roads[k]["built"])
		if _table_roads.has(k):
			(_table_roads[k] as MeshInstance3D).material_override = Build.mat(Color("5d6476") if roads[k]["built"] else Color("f0a040"))
	var seen := {}
	for w in s.get("works", []):
		var id: String = w["id"]
		seen[id] = true
		if not _sites.has(id):
			_sites[id] = _make_site(w)
		_update_site(_sites[id], w)
		world._remove_interact("ws:" + id)
		if w["mode"] == "hand":
			var it := world._add_interact(w["pos"] + Vector3(0, 1.0, 0), "worksite", "ws:" + id, "Hold E: build  %d%%" % int(w["progress"] * 100), 3.0)
			it["work"] = id
	for id in _sites.keys():
		if not seen.has(id):
			(_sites[id]["node"] as Node).queue_free()
			_sites.erase(id)
			world._remove_interact("ws:" + id)
