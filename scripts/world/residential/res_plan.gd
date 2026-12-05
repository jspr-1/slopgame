class_name ResPlan
extends RefCounted
## Plans a residential building for a parcel from the swap kit. Pure data, no nodes, so
## the same parcel and seed always give the same plan (and its signature).
##
##   family  <- parcel zone (inner / outer / country) and footprint      (seed picks among eligible)
##   layout  <- household income tier (0 poor, 1 middle, 2 upper)       (incl. private outdoor space)
##   parts   <- compatible parts for each socket                       (stable parcel seed)
##   finish  <- one main finish per building, independent of income,   (seed + street palette
##              weighted towards the street's palette and the neighbours' finishes)
##
## A parcel: {id, pos: Vector2 (map x/z), rot (yaw that turns local +z to the street),
##            size: Vector2 (width along the street, depth), zone, street, income}
## Local space: parcel centre at the origin, street edge at z = +depth/2.

const PALETTES := ["warm", "earth", "classic"]
const DOOR_COLORS := [Color("3f5a4a"), Color("2f4057"), Color("6b2d2a"), Color("4c5d33"), Color("2b2b2b"), Color("7a5a3a")]
const FAMILY_ORDER := ["ng", "gc", "bm", "vf", "dt"]
# smallest footprint (width, depth) each family can stand on, at any income tier
const MIN_SIZE := {"ng": Vector2(9.0, 10.0), "gc": Vector2(21.8, 18.5), "bm": Vector2(8.8, 10.6),
	"vf": Vector2(16.0, 15.0), "dt": Vector2(12.4, 13.8)}
# which families a zone prefers when several fit (weights)
const ZONE_WEIGHT := {"ng": 3.0, "gc": 2.0, "bm": 3.0, "vf": 1.0, "dt": 2.0}
const DOOR_PARTS := ["ng_entry_canopy", "ng_entry_gable", "ng_entry_recess", "gc_gallery_g", "gc_patio_g",
	"bm_door", "bm_door_shared", "bm_door_grand", "bm_shop", "vf_door", "dt_entry"]

var items: Array = []     # [module name, Transform3D]
var ground: Array = []    # [slot, Rect2 (x, z), y]
var doors: Array = []     # Vector3, just outside each entrance
var solids: Array = []    # AABB colliders
var rng := RandomNumberGenerator.new()
var tier := 0


static func seed_of(world_seed: int, pid: String, salt: String) -> int:
	return hash([world_seed, pid, salt])


## Family for a parcel: depends on zone, footprint and seed only (never on income).
static func pick_family(parcel: Dictionary, world_seed: int) -> String:
	var size: Vector2 = parcel["size"]
	var opts := []
	var weights := []
	for f in FAMILY_ORDER:
		if not (parcel["zone"] in ResKit.family(f)["zones"]):
			continue
		var m: Vector2 = MIN_SIZE[f]
		if size.x + 0.01 < m.x or size.y + 0.01 < m.y:
			continue
		opts.append(f)
		weights.append(ZONE_WEIGHT[f])
	if parcel.has("family") and parcel["family"] in opts:
		return parcel["family"]
	if opts.is_empty():
		# nothing fits: the smallest family allowed in the zone (or Nordic Gables)
		for f in FAMILY_ORDER:
			if parcel["zone"] in ResKit.family(f)["zones"] and f != "gc" and f != "dt":
				return f
		return "ng"
	var r := RandomNumberGenerator.new()
	r.seed = seed_of(world_seed, parcel["id"], "family")
	return opts[r.rand_weighted(PackedFloat32Array(weights))]


## Each parcel's own palette leaning: seed + the street's palette.
static func own_palette(parcel: Dictionary, world_seed: int) -> int:
	var street_pal := posmod(hash([world_seed, parcel.get("street", "")]), 3)
	var r := RandomNumberGenerator.new()
	r.seed = seed_of(world_seed, parcel["id"], "palette")
	var w := PackedFloat32Array([1.0, 1.0, 1.0])
	w[street_pal] += 3.0
	return r.rand_weighted(w)


## Final finish: the parcel's own leaning plus its street neighbours' leanings. Order
## independent, and income never enters, so the finish survives a renovation.
static func pick_finish(parcel: Dictionary, family: String, world_seed: int, neighbours: Array) -> String:
	var w := PackedFloat32Array([0.6, 0.6, 0.6])
	w[own_palette(parcel, world_seed)] += 3.0
	for n in neighbours:
		if n.get("street", "") == parcel.get("street", "") and n["id"] != parcel["id"]:
			var dist: float = (n["pos"] as Vector2).distance_to(parcel["pos"])
			if dist < 40.0:
				w[own_palette(n, world_seed)] += 1.5 * (1.0 - dist / 40.0)
	var r := RandomNumberGenerator.new()
	r.seed = seed_of(world_seed, parcel["id"], "finish")
	var pal: String = PALETTES[r.rand_weighted(w)]
	var fins: Dictionary = ResKit.family(family)["finishes"]
	for f in fins:
		if fins[f] == pal:
			return f
	return fins.keys()[0]


## The full plan for a parcel.
static func make(parcel: Dictionary, world_seed: int, neighbours: Array = []) -> Dictionary:
	ResKit.ensure()
	var fam := pick_family(parcel, world_seed)
	var p := ResPlan.new()
	p.tier = clampi(int(parcel.get("income", 1)), 0, 2)
	p.rng.seed = seed_of(world_seed, parcel["id"], "parts")
	var size: Vector2 = parcel["size"]
	p._street_house(fam, size)
	var r := RandomNumberGenerator.new()
	r.seed = seed_of(world_seed, parcel["id"], "door")
	var plan := {
		"id": parcel["id"], "family": fam, "tier": p.tier,
		"finish": pick_finish(parcel, fam, world_seed, neighbours),
		"roof": ResKit.family(fam)["roof"],
		"door_col": DOOR_COLORS[r.randi_range(0, DOOR_COLORS.size() - 1)],
		"items": p.items, "ground": p.ground, "doors": p.doors, "solids": p.solids,
		"door": p.doors[0] if not p.doors.is_empty() else Vector3(0, 0, size.y / 2),
	}
	plan["sig"] = signature(plan)
	return plan


## Place the authored modules with one shared transform for meshes, walls and doors.
func _street_house(family_id: String, size: Vector2) -> void:
	var layout: Dictionary = ResKit.street_plans[family_id][tier]
	var bounds := AABB()
	var first := true
	var shutters := rng.randi_range(0, 2) == 0 and family_id in ["ng", "vf", "gc"]
	for item in layout["items"]:
		var at := Vector3(item[1], item[2], item[3])
		var basis := Basis(Vector3.UP, deg_to_rad(float(item[7]))) * Basis.from_scale(Vector3(item[4], item[5], item[6]))
		var transform := Transform3D(basis, at)
		var name := "street_" + String(item[0])
		if shutters and name == "street_window":
			name = "street_shutter"
		var a: Array = ResKit.module(name)["aabb"]
		var low := Vector3(a[0], a[1], a[2])
		var box := transform * AABB(low, Vector3(a[3], a[4], a[5]) - low)
		bounds = box if first else bounds.merge(box)
		first = false
		items.append([name, transform])
	var factor := minf(1.0, minf((size.x - 0.8) / bounds.size.x, (size.y - 1.8) / bounds.size.z))
	var origin := Vector3(-bounds.get_center().x * factor, 0, size.y / 2 - 1.1 - bounds.end.z * factor)
	var site := Transform3D(Basis.from_scale(Vector3.ONE * factor), origin)
	for item in items:
		item[1] = site * (item[1] as Transform3D)
	for a in layout["solids"]:
		solids.append(site * AABB(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5])))
	lay("grass", -size.x / 2, -size.y / 2, size.x / 2, size.y / 2, 0.009)
	for point in layout["doors"]:
		var outside := site * Vector3(point[0], 0, point[1])
		doors.append(outside)
		lay("paving", outside.x - 0.76 * factor, outside.z - 0.4 * factor, outside.x + 0.76 * factor, size.y / 2, 0.045)


## A hash of everything that decides how the building looks (for the reproducibility check).
static func signature(plan: Dictionary) -> int:
	var parts := [plan["family"], plan["tier"], plan["finish"], plan["roof"], plan["door_col"].to_html()]
	for it in plan["items"]:
		var t: Transform3D = it[1]
		parts.append("%s@%.3f,%.3f,%.3f,%.3f,%.3f" % [it[0], t.origin.x, t.origin.y, t.origin.z, t.basis.x.x, t.basis.x.z])
	for gr in plan["ground"]:
		parts.append("%s%s" % [gr[0], gr[1]])
	return hash(parts)


# ---------------------------------------------------------------- placing

func put(name: String, x: float, y: float, z: float, rot := 0.0, s := 1.0) -> Transform3D:
	var t := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * s), Vector3(x, y, z))
	items.append([name, t])
	var m := ResKit.module(name)
	if m.is_empty():
		push_error("ResPlan: unknown module " + name)
		return t
	if m["kind"] in ["shell", "corner", "end"] or (m["kind"] == "prop" and (name.begins_with("wall") or name.begins_with("pillar"))):
		var a: Array = m["aabb"]
		var box := AABB(Vector3(a[0], a[1], a[2]), Vector3(a[3] - a[0], a[4] - a[1], a[5] - a[2]))
		if box.size.x < 0.4:
			box = box.grow(0.0)
		solids.append(t * box)
	elif m["kind"] == "prop" and name.begins_with("tree"):
		solids.append(t * AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 2.0, 0.5)))
	return t


## Place a shell and fill each of its sockets. prefs: socket placement -> {part: weight}
## (parts that do not fit the socket are ignored; if none is left any fitting part is used).
func shell(name: String, x: float, y: float, z: float, rot: float, prefs: Dictionary, force := "") -> void:
	var t := put(name, x, y, z, rot)
	for s in ResKit.module(name).get("sockets", []):
		var sp: Array = s["pos"]
		var at: Vector3 = t * Vector3(sp[0], sp[1], sp[2])
		var part := force if force != "" else choose(s["type"], s["placement"], prefs.get(s["placement"], {}))
		put(part, at.x, at.y, at.z, rot)
		if part in DOOR_PARTS:
			doors.append(at + Basis(Vector3.UP, rot) * Vector3(0, -at.y, 1.9))


func choose(socket: String, placement: String, pref: Dictionary) -> String:
	var fits := ResKit.parts_for(socket, placement)
	var names := []
	var w := PackedFloat32Array()
	for n in pref:
		if n in fits and float(pref[n]) > 0.0:
			names.append(n)
			w.append(float(pref[n]))
	if names.is_empty():
		names = fits
		w = PackedFloat32Array()
		for n in fits:
			w.append(1.0)
	return names[rng.rand_weighted(w)]


func pick(weights: Dictionary) -> String:
	var names := weights.keys()
	var w := PackedFloat32Array()
	for n in names:
		w.append(float(weights[n]))
	return names[rng.rand_weighted(w)]


func lay(slot: String, x0: float, z0: float, x1: float, z1: float, y := 0.02) -> void:
	ground.append([slot, Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0)), y])


## A run of 1 m fence or 2 m hedge/wall pieces along x at depth z, leaving gaps (centres).
func run_x(piece: String, step: float, x0: float, x1: float, z: float, gaps: Array = [], gap_piece := "", rot := 0.0) -> void:
	var x := x0
	while x + step <= x1 + 0.01:
		var c := x + step / 2
		var blocked := false
		for g in gaps:
			if absf(c - float(g)) < step * 0.75 + 0.01:
				blocked = true
		if blocked:
			if gap_piece != "" and absf(c - float(_nearest(gaps, c))) < step / 2 + 0.01:
				put(gap_piece, x, 0, z, rot)
		else:
			put(piece, x, 0, z, rot)
		x += step


func _nearest(a: Array, v: float) -> float:
	var best := 1e9
	for g in a:
		if absf(float(g) - v) < absf(best - v):
			best = float(g)
	return best


## Same along z (pieces turned to run towards -z from z0 to z1 < z0).
func run_z(piece: String, step: float, z0: float, z1: float, x: float) -> void:
	var z := z0
	while z - step >= z1 - 0.01:
		put(piece, x, 0, z, PI / 2)
		z -= step


# ================================================================ Nordic Gables (outer edge)

func _ng(size: Vector2) -> void:
	var w := size.x
	var d := size.y
	lay("grass", -w / 2, -d / 2, w / 2, d / 2, 0.015)
	match tier:
		0:
			var n := clampi(int((w - 1.0) / 4.0), 2, 4)
			var x0 := -2.0 * n
			var zf := d / 2 - 2.0
			var pref := {"ground": {"ng_entry_canopy": 3, "ng_entry_recess": 2}}
			for i in n:
				var x := x0 + 2.0 + 4.0 * i
				shell("ng_shell", x, 0, zf, 0, pref)
				put("ng_roof", x, 0, zf)
			_ng_ends(x0, x0 + 4.0 * n, zf, "ng")
			lay("cobble", -w / 2, zf, w / 2, d / 2, 0.025)
			if w - 4.0 * n > 3.4:
				put("bench", x0 + 4.0 * n + 1.3, 0, zf + 0.6)
		1:
			var garden := clampf(d - 7.7, 2.5, 4.5)
			var zf := d / 2 - garden
			var part := pick({"ng_entry_gable": 3, "ng_entry_canopy": 1})
			for i in 2:
				var x := -2.0 + 4.0 * i
				shell("ng_shell", x, 0, zf, 0, {}, part)
				put("ng_roof", x, 0, zf)
			_ng_ends(-4.0, 4.0, zf, "ng")
			var gates := [-2.8, 1.2]
			run_x("fence_picket_1", 1.0, -floorf(w / 2 - 0.4), floorf(w / 2 - 0.4), d / 2 - 0.35, gates, "gate_picket")
			for g in gates:
				lay("paving", float(g) - 0.55, zf + 1.4, float(g) + 0.55, d / 2 - 0.35, 0.03)
			put("shrub", -0.9, 0, zf + 1.0)
			put("shrub_lilac", 3.4, 0, zf + 0.9)
			if w > 10.5:
				put("hedge_flower", -w / 2 + 0.7, 0, zf + 1.6, -PI / 2)
			if w >= 11.5:
				put("tree_birch_%d" % (1 + rng.randi_range(0, 1)), -w / 2 + 1.5, 0, zf - 1.5)
		_:
			var wing := w >= 11.6
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var span := 10.0 if wing else 6.0
			var xm := (-span / 2 + 3.0) * side
			var xw := xm + side * 5.0
			var garden := clampf(d - 7.7, 3.0, 5.5)
			var zf := d / 2 - garden
			shell("ng_shell_wide", xm, 0, zf, 0, {"ground": {"ng_entry_gable": 2, "ng_entry_recess": 2}})
			put("ng_roof_wide", xm, 0, zf)
			var far := xm - side * 3.0
			put("ng_end_" + ("L" if side > 0 else "R"), far, 0, zf)
			put("ng_eave_" + ("L" if side > 0 else "R"), far, 0, zf)
			if wing:
				put("ng_end_" + ("R" if side > 0 else "L"), xm + side * 3.0, 0, zf)
				put("ng_wing", xw, 0, zf)
				put("ng_wing_roof", xw, 0, zf)
				put("ng_wing_end_" + ("R" if side > 0 else "L"), xw + side * 2.0, 0, zf)
				put("ng_wing_eave_" + ("R" if side > 0 else "L"), xw + side * 2.0, 0, zf)
				# walled terrace in front of the garden wing
				lay("paving", xw - 2.0, zf, xw + 2.0, zf + garden - 0.6, 0.03)
				put("table_set", xw, 0, zf + garden * 0.5)
			else:
				put("ng_end_" + ("R" if side > 0 else "L"), xm + side * 3.0, 0, zf)
				put("ng_eave_" + ("R" if side > 0 else "L"), xm + side * 3.0, 0, zf)
			var door_x := xm - 1.3
			var x0 := -floorf(w / 2 - 0.3)
			var x1 := floorf(w / 2 - 0.3)
			run_x("wall_garden", 2.0, x0, x1, d / 2 - 0.4, [door_x], "")
			put("gate_wood", door_x - 0.75, 0, d / 2 - 0.4)
			put("pillar", door_x - 1.0, 0, d / 2 - 0.4)
			put("pillar", door_x + 1.0, 0, d / 2 - 0.4)
			lay("paving", door_x - 0.6, zf + 1.4, door_x + 0.6, d / 2 - 0.4, 0.03)
			put("pot", door_x + 1.0, 0, zf + 1.8)
			put("shrub", xm + 1.6, 0, zf + 1.2)
			if w > 7.6:
				put("shrub_lilac", xm - side * 3.6, 0, zf + 1.6)
			var tz := zf - 8.4
			if tz > -d / 2 + 0.8:
				put("tree_round_%d" % (4 + rng.randi_range(0, 1)), -xm * 0.6 - side * 0.5, 0, tz, 0, 0.9)


func _ng_ends(x0: float, x1: float, zf: float, fam: String) -> void:
	put(fam + "_end_L", x0, 0, zf)
	put(fam + "_eave_L", x0, 0, zf)
	put(fam + "_end_R", x1, 0, zf)
	put(fam + "_eave_R", x1, 0, zf)


# ================================================================ Garden Courts (outer edge + inner city)

func _gc(size: Vector2) -> void:
	var w := size.x
	var d := size.y
	const D := 6.5
	var nb := clampi(int((w - 0.8 - 2.0 * D) / 4.0), 2, 4)
	var X := (2.0 * D + 4.0 * nb) / 2.0
	var zb := -d / 2 + 0.6
	var zc := zb + D
	var nw := clampi(int((d / 2 - 1.8 - (zc + 2.0)) / 4.0), 1, 4)
	var zend := zc + 2.0 + 4.0 * nw
	var floors := 3 if tier == 2 else 2
	var g_pref: Dictionary = [{"gc_gallery_g": 1}, {"gc_patio_g": 1}, {"gc_patio_g": 2, "gc_loggia": 1}][tier]
	var u_pref: Dictionary = [{"gc_gallery_u": 1}, {"gc_juliet_u": 2, "gc_loggia": 1}, {"gc_balcony_u": 2, "gc_loggia": 1}][tier]
	lay("grass", -w / 2, -d / 2, w / 2, d / 2, 0.015)
	# back range
	for i in nb:
		var x := -X + D + 2.0 + 4.0 * i
		_gc_column(x, zc, 0.0, floors, g_pref, u_pref, "gc_shell", "gc_roof_chimney" if i % 2 == 1 else "gc_roof")
	# wings
	for side in [-1.0, 1.0]:
		var xin: float = side * (X - D)
		var rot: float = PI / 2 if side < 0 else -PI / 2
		var crot: float = 0.0 if side < 0 else -PI / 2
		put("gc_corner_g", xin, 0, zc, crot)
		for k in range(1, floors):
			put("gc_corner_u", xin, 0.3 + 3.0 * k, zc, crot)
		put("gc_corner_roof", xin, 0.3 + 3.0 * floors, zc, crot)
		_gc_column(xin, zc + 1.0, rot, floors, {}, {}, "gc_link_shell", "gc_link_roof")
		for j in nw:
			_gc_column(xin, zc + 4.0 + 4.0 * j, rot, floors, g_pref, u_pref, "gc_shell", "gc_roof")
		put("gc_gable_%s%d" % ["L" if side < 0 else "R", floors], xin + side * D / 2, 0, zend)
	# the courtyard: lawn, a path from the street to the back range, hedges, a tree
	var cx0 := -X + D
	var cx1 := X - D
	if tier == 0:
		lay("paving", cx0 + 1.9, zc, cx1 - 1.9, zc + 1.6, 0.03)
	var hz := minf(zend + 1.0, d / 2 - 0.5)
	# Frame the street opening with planting below the windows.
	for side in [-1.0, 1.0]:
		var bed_x: float = side * (X - D / 2.0)
		lay("soil", bed_x - 2.2, zend + 0.06, bed_x + 2.2, hz + 0.25, 0.025)
		for offset in [-1.45, 0.0, 1.45]:
			put("shrub_lilac", bed_x + offset, 0, hz, offset, 0.75)
	var zt := (zc + 2.0 + zend) / 2.0
	lay("paving", -0.8, zc + 1.6 if tier == 0 else zc, 0.8, d / 2, 0.03)
	var tree_name := "tree_gc_fruit" if tier == 1 else "tree_gc_birch"
	var canopy: Array = ResKit.module(tree_name)["aabb"]
	var canopy_radius := maxf(maxf(absf(canopy[0]), absf(canopy[3])), maxf(absf(canopy[2]), absf(canopy[5])))
	# Reserve the full socket projection and keep the path clear of canopy.
	var planting_left := cx0 + 2.2
	var planting_right := -1.0
	var tree_x := (planting_left + planting_right) / 2.0
	var side_radius := (planting_right - planting_left) / 2.0
	var rear_radius := zt - (zc + 2.2)
	var tree_scale := minf(1.0, minf(side_radius, rear_radius) / canopy_radius)
	if tree_scale > 0.0:
		put(tree_name, tree_x, 0, zt, 0.35, tree_scale)
	put("bench", -tree_x, 0, zt, -PI / 2)
	doors.push_front(Vector3(0, 0, d / 2 + 0.6))


func _gc_column(x: float, z: float, rot: float, floors: int, gp: Dictionary, up: Dictionary, base: String, roof: String) -> void:
	if base == "gc_shell" and gp.has("gc_gallery_g"):
		shell(base + "_g", x, 0, z, rot, {}, "gc_gallery_g")
		for k in range(1, floors):
			shell(base + "_u", x, 0.3 + 3.0 * k, z, rot, {}, "gc_gallery_u")
	else:
		shell(base + "_g", x, 0, z, rot, {"ground": gp})
		for k in range(1, floors):
			shell(base + "_u", x, 0.3 + 3.0 * k, z, rot, {"upper": up})
	put(roof, x, 0.3 + 3.0 * floors, z, rot)


# ================================================================ Brick Market Streets (inner city)

func _bm(size: Vector2) -> void:
	var w := size.x
	var d := size.y
	var zf := d / 2 - 2.0
	var nmax: int = [5, 4, 4][tier]
	var n := clampi(int((w - 0.8) / 4.0), 2, nmax)
	var x0 := -2.0 * n
	lay("grass", -w / 2, -d / 2, w / 2, zf, 0.015)
	lay("paving", -w / 2, zf, w / 2, d / 2, 0.025)
	var flat := tier == 2
	var door_bay := n / 2
	for i in n:
		var x := x0 + 2.0 + 4.0 * i
		match tier:
			0:
				if i == door_bay:
					shell("bm_shell_g", x, 0, zf, 0, {}, "bm_door_shared")
				else:
					shell("bm_shell_g", x, 0, zf, 0, {"ground": {"bm_sash": 3, "bm_sash_box": 2, "bm_shop": 1}})
				shell("bm_shell_u", x, 3.6, zf, 0, {"upper": {"bm_sash": 2, "bm_sash_box": 2}})
				put(pick({"bm_roof": 1, "bm_roof_dormer": 1}), x, 6.6, zf)
			1:
				shell("bm_shell_g", x, 0, zf, 0, {}, "bm_door")
				shell("bm_shell_u", x, 3.6, zf, 0, {"upper": {"bm_oriel": 3, "bm_sash_box": 1}})
				put("bm_roof_dormer", x, 6.6, zf)
				if i > 0:
					put("bm_party_stack", x - 2.0, 6.6, zf)
			_:
				if i == door_bay:
					shell("bm_shell_g", x, 0, zf, 0, {}, "bm_door_grand")
				else:
					shell("bm_shell_g", x, 0, zf, 0, {"ground": {"bm_sash": 1, "bm_oriel": 1}})
				shell("bm_shell_u", x, 3.6, zf, 0, {"upper": {"bm_sash_box": 1, "bm_oriel": 1}})
				put("bm_roof_flat", x, 6.6, zf)
	var e := "bm_end_flat_" if flat else "bm_end_"
	put(e + "L", x0, 0, zf)
	put(e + "R", -x0, 0, zf)
	if w + x0 * 2 > 1.8:
		put("lamp_post", x0 - 0.7, 0, d / 2 - 0.6)
	if flat:
		# roof garden
		var ry := 6.65
		put("planter", x0 + 0.5, ry, zf - 1.0)
		put("planter", -x0 - 2.1, ry, zf - 1.0)
		put("table_set", 0.0, ry, zf - 4.0)
		put("tree_birch_2", x0 + 1.4, ry, zf - 6.2, 0, 0.6)
		put("shrub", -x0 - 1.2, ry, zf - 6.5)
		if n >= 3:
			put("pergola", -x0 - 2.2, ry, zf - 4.0, 0, 0.8)
		lay("paving", x0 + 0.3, zf - 7.7, -x0 - 0.3, zf - 0.3, ry)


# ================================================================ Village Farmsteads (countryside)

func _vf(size: Vector2) -> void:
	var w := size.x
	var d := size.y
	var zb := -d / 2 + 1.0
	var zf := zb + 7.0
	lay("grass", -w / 2, -d / 2, w / 2, d / 2, 0.015)
	var nb := 4 if tier == 2 and w >= 19.0 else 3
	var x0 := -w / 2 + 1.0
	var door_i := rng.randi_range(1, nb - 2)
	var pref := {"ground": [{"vf_windows": 1}, {"vf_windows": 3, "vf_glazed": 1}, {"vf_windows": 2, "vf_glazed": 2}][tier]}
	for i in nb:
		var x := x0 + 2.0 + 4.0 * i
		if i == door_i:
			shell("vf_shell", x, 0, zf, 0, {}, "vf_door")
		else:
			shell("vf_shell", x, 0, zf, 0, pref)
		put("vf_roof_chimney" if i == door_i else "vf_roof", x, 3.0, zf)
	var x1 := x0 + 4.0 * nb
	put("vf_end_L", x0, 0, zf)
	put("vf_end_R", x1, 0, zf)
	var door_x := x0 + 2.0 + 4.0 * door_i - 0.45
	lay("gravel", door_x - 0.7, zf, door_x + 0.7, d / 2, 0.03)
	match tier:
		0:
			if w - (x1 + w / 2) > 3.6:
				put("woodshed", x1 + 0.8, 0, zf + 0.3)
			put("veg_bed", door_x + 1.5, 0, zf + 3.2)
			if d > 15.5:
				put("veg_bed", door_x + 1.5, 0, zf + 5.0)
			run_x("fence_rail", 2.0, -w / 2 + 0.3, w / 2 - 0.3, d / 2 - 0.4, [door_x])
			put("tree_round_4", x0 - 0.2, 0, zf + 3.8, 0, 0.85)
			put("pot", door_x - 1.4, 0, zf + 0.9)
		1:
			var xc := x1 + 0.45 + 1.8
			var xbn := xc + 1.8 + 0.4 + 3.45
			if xbn + 3.5 <= w / 2:
				put("cartshed", xc, 0, zf)
				shell("vf_barn", xbn, 0, zf + 1.0, 0, {"ground": {"vf_barn_doors": 2, "vf_barn_hayloft": 2, "vf_barn_glazed": 1}})
				lay("gravel", xbn - 2.0, zf + 1.0, xbn + 2.0, d / 2, 0.03)
			lay("gravel", x0, zf, x1, zf + 2.2, 0.028)
			put("veg_bed", x0 + 1.0, 0, zf + 4.4)
			put("veg_bed", x0 + 3.4, 0, zf + 4.4)
			put("tree_fruit_3", door_x + 3.0, 0, zf + 4.5)
			put("bench", door_x - 1.6, 0, zf + 1.0)
			run_x("fence_picket_1", 1.0, -floorf(w / 2 - 0.3), floorf(w / 2 - 0.3), d / 2 - 0.4, [door_x], "gate_picket")
		_:
			var xb := minf(w / 2 - 8.4, x1 + 1.0)
			var zbn := zf + 4.3
			if zbn + 3.5 > d / 2 - 1.0:
				zbn = d / 2 - 4.5
			shell("vf_barn", xb, 0, zbn, -PI / 2, {"ground": {"vf_barn_doors": 1, "vf_barn_glazed": 2, "vf_barn_hayloft": 1}})
			lay("cobble", x0 - 0.6, zf, xb, d / 2 - 0.4, 0.028)
			var gx := clampf(door_x, x0 + 1.5, xb - 2.0)
			var wx0 := -floorf(w / 2 - 0.4)
			run_x("wall_garden", 2.0, wx0, xb + 8.0 if xb + 8.0 <= w / 2 else floorf(w / 2 - 0.4), d / 2 - 0.4, [gx], "")
			put("gate_wood", gx - 0.75, 0, d / 2 - 0.4)
			put("pillar", gx - 1.0, 0, d / 2 - 0.4)
			put("pillar", gx + 1.0, 0, d / 2 - 0.4)
			run_z("wall_garden", 2.0, d / 2 - 0.4, zf + 0.6, wx0)
			put("tree_fruit_3", clampf(door_x + 3.8, x0 + 1.5, xb - 1.6), 0, (zf + d / 2) / 2 + 0.3)
			put("veg_bed", wx0 + 0.7, 0, d / 2 - 1.6)
			put("veg_bed", wx0 + 3.0, 0, d / 2 - 1.6)
			put("bench", door_x + 1.6, 0, zf + 1.0)
			put("pot", door_x - 1.3, 0, zf + 0.8)
			if w / 2 - 2.0 > x1 + 1.5:
				put("tree_round_5", w / 2 - 2.0, 0, zb + 1.0, 0, 1.1)


# ================================================================ Downtown Terrace Blocks (inner city)

func _dt(size: Vector2) -> void:
	var w := size.x
	var d := size.y
	var zf := d / 2 - 1.6
	var n := clampi(int((w - 0.4) / 4.0), 3, 6)
	var x0 := -2.0 * n
	var x1 := -x0
	lay("paving", -w / 2, -d / 2, w / 2, d / 2, 0.02)
	var floors: int = [4, 5, 6][tier]
	var full: int = floors if tier < 2 else 4
	var entry: int = rng.randi_range(0, n - 1) if tier == 0 else (0 if tier == 1 else n / 2)
	var col_pref: Dictionary = [{"dt_punched": 1}, {"dt_balcony": 2, "dt_punched": 1}, {"dt_fins": 1, "dt_balcony": 2}][tier]
	var g_pref: Dictionary = [{"dt_punched": 1}, {"dt_cafe": 3, "dt_punched": 1}, {"dt_lobby": 1}][tier]
	for i in n:
		var x := x0 + 2.0 + 4.0 * i
		var col := choose("dt_bay", "upper", col_pref)
		if i == entry:
			shell("dt_shell_g", x, 0, zf, 0, {}, "dt_entry")
		else:
			shell("dt_shell_g", x, 0, zf, 0, {"ground": g_pref})
		for f in range(1, full):
			shell("dt_shell_u12", x, 3.0 * f, zf, 0, {}, col)
		if tier < 2:
			put("dt_roof12", x, 3.0 * full, zf)
		else:
			put("dt_terrace", x, 12.0, zf)
			shell("dt_shell_u10", x, 12.0, zf - 2.0, 0, {}, col)
			put("dt_terrace", x, 15.0, zf - 2.0)
			put("dt_penthouse", x, 15.0, zf - 4.0)
			put("dt_penthouse_roof", x, 18.0, zf - 4.0)
	for f in range(full):
		put("dt_end12_L", x0, 3.0 * f, zf)
		put("dt_end12_R", x1, 3.0 * f, zf)
	if tier < 2:
		put("dt_roofend12_L", x0, 3.0 * full, zf)
		put("dt_roofend12_R", x1, 3.0 * full, zf)
	else:
		for s in ["L", "R"]:
			var xe := x0 if s == "L" else x1
			put("dt_terrace_end_" + s, xe, 12.0, zf)
			put("dt_end10_" + s, xe, 12.0, zf - 2.0)
			put("dt_terrace_end_" + s, xe, 15.0, zf - 2.0)
			put("dt_penthouse_end_" + s, xe, 15.0, zf - 4.0)
			put("dt_penthouse_roofend_" + s, xe, 18.0, zf - 4.0)
	var ry: float = 3.0 * full + 0.03
	if tier == 0:
		# communal roof garden
		put("pergola", x0 + 2.4, ry, zf - 4.0)
		if false:
			put("table_set", x0 + 2.4, ry, zf - 4.0, 0, 0.9)
		put("planter", -0.8, ry, zf - 1.2)
		put("planter", 1.0, ry, zf - 1.2)
		put("tree_birch_1", x1 - 1.6, ry, zf - 3.0, 0, 0.6)
		put("tree_round_4", x1 - 2.0, ry, zf - 8.5, 0, 0.5)
		put("bench", 0.0, ry, zf - 7.5)
		lay("grass", x0 + 0.4, zf - 11.6, x1 - 0.4, zf - 0.4, ry - 0.01)
	elif tier == 1:
		put("planter", x0 + 1.0, ry, zf - 1.2)
		put("planter", x1 - 2.6, ry, zf - 1.2)
	# street trees in the pavement (not in front of the cafe terraces)
	for i in range(1, n if tier != 1 else 0, 2):
		var tx := x0 + 4.0 * i
		if absf(tx - (x0 + 2.0 + 4.0 * entry)) > 1.5:
			put("tree_round_%d" % (4 + (i / 2) % 2), tx, 0, d / 2 - 0.7, 0, 0.7)
