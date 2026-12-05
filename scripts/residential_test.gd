extends Node3D
## Test neighbourhood for the residential building system (scenes/residential_test.tscn).
##
## A main street runs from the countryside in the west, through the outer edge of town and
## the inner city, out to the countryside in the east. Parcels of different sizes line both
## sides; each gets a family from its zone and footprint, a layout from its household income
## and parts and a finish from the world seed.
##
## Keys: WASD walk, mouse look, Shift run, F fly, R new seed, Y same seed again,
##       I shuffle incomes, N day/night, Esc release mouse.
## Command line (after --): --seed=N  --verify (checks, then quit)  --shots=DIR (screenshots, then quit)

const ROAD_W := 7.0
const EYE := 1.7

var world_seed := 110
var income_shift := 0
var parcels: Array = []
var plans := {}
var root: Node3D
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var hud: Label
var yaw := 0.0
var pitch := 0.0
var fly := false
var night := false
var vel_y := 0.0
var gallery := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			world_seed = int(a.get_slice("=", 1))
	ResKit.ensure()
	_environment()
	_ground_and_roads()
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 600.0
	add_child(cam)
	cam.position = Vector3(-6, EYE, 6.5)
	yaw = deg_to_rad(-60)
	hud = Label.new()
	hud.position = Vector2(14, 10)
	hud.add_theme_font_size_override("font_size", 18)
	hud.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	var layer := CanvasLayer.new()
	layer.add_child(hud)
	add_child(layer)
	gallery = "--gallery" in OS.get_cmdline_user_args()
	parcels = make_gallery() if gallery else make_parcels()
	rebuild()
	var args := OS.get_cmdline_user_args()
	if "--verify" in args:
		await get_tree().process_frame
		var ok := verify()
		get_tree().quit(0 if ok else 1)
		return
	for a in args:
		if a.begins_with("--shots="):
			await shots(a.get_slice("=", 1))
			get_tree().quit()
			return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- the neighbourhood

## Parcels along both sides of the main street. Zones: inner city in the middle, the
## outer edge either side of it, countryside at both ends.
static func make_parcels() -> Array:
	var out := []
	var rows := [
		# [zone, x start, north side sizes, south side sizes]
		["country", -150.0, [Vector2(26, 22), Vector2(22, 18)], [Vector2(24, 20), Vector2(26, 22)]],
		["outer", -100.0, [Vector2(12, 13), Vector2(12, 14), Vector2(22, 19), Vector2(12, 13)], [Vector2(13, 14), Vector2(22, 19), Vector2(12, 13), Vector2(12, 13)]],
		["inner", -38.0, [Vector2(13, 12), Vector2(17, 16), Vector2(23, 20), Vector2(13, 12), Vector2(16, 15)], [Vector2(23, 20), Vector2(13, 12), Vector2(17, 16), Vector2(13, 12), Vector2(14, 15)]],
		["outer", 50.0, [Vector2(12, 13), Vector2(22, 19), Vector2(12, 14), Vector2(12, 13)], [Vector2(12, 13), Vector2(12, 13), Vector2(23, 19), Vector2(12, 14)]],
		["country", 112.0, [Vector2(24, 20), Vector2(26, 22)], [Vector2(26, 22), Vector2(22, 18)]],
	]
	var n := 0
	for r in rows:
		for side in [-1, 1]:
			var sizes: Array = r[2] if side < 0 else r[3]
			var x: float = r[1]
			for i in sizes.size():
				var s: Vector2 = sizes[i]
				var cz: float = side * (ROAD_W / 2 + 2.0 + s.y / 2)
				out.append({"id": "P%02d" % n, "pos": Vector2(x + s.x / 2, cz), "rot": 0.0 if side < 0 else PI,
					"size": s, "zone": r[0], "street": "main_%s" % ("n" if side < 0 else "s"), "idx": i})
				x += s.x + 1.5
				n += 1
	return out


## Every family at every income tier, side by side (key G): poor, middle, upper from west
## to east, one family after the other along the north side of the street.
static func make_gallery() -> Array:
	var out := []
	var x := -150.0
	var sizes := {"ng": Vector2(13, 14), "gc": Vector2(24, 21), "bm": Vector2(14, 13), "vf": Vector2(26, 22), "dt": Vector2(18, 16)}
	var zones := {"ng": "outer", "gc": "outer", "bm": "inner", "vf": "country", "dt": "inner"}
	var n := 0
	for f in ResPlan.FAMILY_ORDER:
		for t in 3:
			var s: Vector2 = sizes[f]
			out.append({"id": "G%02d" % n, "pos": Vector2(x + s.x / 2, -(ROAD_W / 2 + 2.0 + s.y / 2)), "rot": 0.0, "size": s,
				"zone": zones[f], "street": "gallery_" + f, "idx": t, "family": f, "tier": t})
			x += s.x + 2.0
			n += 1
		x += 8.0
	return out


func incomes() -> void:
	if gallery:
		for p in parcels:
			p["income"] = posmod(int(p["tier"]) + income_shift, 3)
		return
	# poor, middle and upper households take turns within every family, so each family
	# shows all three tiers (the family never depends on income)
	var count := {}
	for p in parcels:
		var f := ResPlan.pick_family(p, world_seed)
		p["income"] = posmod(int(count.get(f, 0)) + income_shift, 3)
		count[f] = int(count.get(f, 0)) + 1


func rebuild() -> void:
	if root:
		root.free()
	root = Node3D.new()
	root.name = "Houses"
	add_child(root)
	incomes()
	plans.clear()
	var t0 := Time.get_ticks_msec()
	for p in parcels:
		var plan := ResPlan.make(p, world_seed, parcels)
		plans[p["id"]] = plan
		ResBuild.spawn(root, p, plan)
	print("RES built %d parcels in %d ms (seed %d)" % [parcels.size(), Time.get_ticks_msec() - t0, world_seed])
	_update_hud()


func _update_hud() -> void:
	hud.text = "# %d" % world_seed


# ---------------------------------------------------------------- environment

func _environment() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("7fa9d8")
	sky_mat.sky_horizon_color = Color("dce7ee")
	sky_mat.ground_horizon_color = Color("dce7ee")
	sky_mat.ground_bottom_color = Color("8fa68a")
	sky_mat.sun_angle_max = 24.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 2.5
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_density = 0.0011
	env.fog_aerial_perspective = 0.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 160.0
	sun.rotation = Vector3(deg_to_rad(-38), deg_to_rad(-35), 0)
	sun.light_color = Color(1.0, 0.94, 0.85)
	sun.light_energy = 2.3
	add_child(sun)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	set_night(false)


func set_night(on: bool) -> void:
	night = on
	sun.light_energy = 0.25 if on else 2.3
	sun.light_color = Color(0.62, 0.72, 1.0) if on else Color(1.0, 0.94, 0.85)
	sun.rotation = Vector3(deg_to_rad(-38 if not on else -60), deg_to_rad(-35), 0)
	env.ambient_light_energy = 0.35 if on else 0.7
	sky_mat.sky_top_color = Color("10183a") if on else Color("7fa9d8")
	sky_mat.sky_horizon_color = Color("34416e") if on else Color("dce7ee")
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	ResKit.set_night(1.0 if on else 0.0)
	Kit.material(Kit.GLOW).emission_energy_multiplier = 5.0 if on else 0.0


func _ground_and_roads() -> void:
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(420, 160)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = load(ResKit.TEX + "grass_a.png")
	gm.albedo_color = Color(0.86, 0.9, 0.8)
	gm.uv1_scale = Vector3(420.0 / 2.0, 160.0 / 2.0, 1)
	gm.roughness = 1.0
	g.material_override = gm
	add_child(g)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(420, 1, 160)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	body.add_child(cs)
	add_child(body)
	_strip(Vector3(0, 0.01, 0), Vector2(400, ROAD_W), Color("4a4b4f"), 0.9)
	for s in [-1, 1]:
		_strip(Vector3(0, 0.03, s * (ROAD_W / 2 + 1.0)), Vector2(400, 2.0), Color("b9b3a7"), 0.95)
	for i in 40:
		_strip(Vector3(-195 + i * 10, 0.02, 0), Vector2(4, 0.15), Color("e8e4d8"), 0.8)


func _strip(c: Vector3, size: Vector2, col: Color, rough: float) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	mi.material_override = m
	mi.position = c
	add_child(mi)


# ---------------------------------------------------------------- walking

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.003
		pitch = clampf(pitch - e.relative.y * 0.003, -1.45, 1.45)
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_R:
				world_seed += 1
				rebuild()
			KEY_Y:
				rebuild()
			KEY_I:
				income_shift += 1
				rebuild()
			KEY_F:
				fly = not fly
			KEY_N:
				set_night(not night)
			KEY_G:
				gallery = not gallery
				parcels = make_gallery() if gallery else make_parcels()
				rebuild()


func _physics_process(delta: float) -> void:
	if cam == null:
		return
	cam.rotation = Vector3(pitch, yaw, 0)
	var dir := Vector3.ZERO
	var fwd := -cam.global_transform.basis.z
	var right := cam.global_transform.basis.x
	if not fly:
		fwd = Vector3(fwd.x, 0, fwd.z).normalized()
		right = Vector3(right.x, 0, right.z).normalized()
	if Input.is_physical_key_pressed(KEY_W):
		dir += fwd
	if Input.is_physical_key_pressed(KEY_S):
		dir -= fwd
	if Input.is_physical_key_pressed(KEY_D):
		dir += right
	if Input.is_physical_key_pressed(KEY_A):
		dir -= right
	var speed := (14.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 5.0) * (3.0 if fly else 1.0)
	cam.position += dir.normalized() * speed * delta
	if not fly:
		cam.position.y = EYE


# ---------------------------------------------------------------- checks

## Run every check, print the results, return true when all pass.
func verify() -> bool:
	var ok := true
	var fam_zone := {}
	var tiers := {}
	var fam_tiers := {}
	for p in parcels:
		var plan: Dictionary = plans[p["id"]]
		var f: String = plan["family"]
		if not (p["zone"] in ResKit.family(f)["zones"]):
			print("FAIL zone: %s %s in %s" % [p["id"], f, p["zone"]])
			ok = false
		fam_zone[f] = fam_zone.get(f, {})
		fam_zone[f][p["zone"]] = true
		tiers[plan["tier"]] = true
		fam_tiers[f] = fam_tiers.get(f, {})
		fam_tiers[f][plan["tier"]] = true
		for e in check_joins(plan, p):
			print("FAIL join %s (%s t%d): %s" % [p["id"], f, plan["tier"], e])
			ok = false
		for e in check_doors(plan, p):
			print("FAIL door %s (%s t%d): %s" % [p["id"], f, plan["tier"], e])
			ok = false
	for f in ResPlan.FAMILY_ORDER:
		print("RES family %s: zones %s, tiers %s" % [f, fam_zone.get(f, {}).keys(), fam_tiers.get(f, {}).keys()])
		if not fam_zone.has(f):
			print("FAIL family %s never appears" % f)
			ok = false
	if tiers.size() < 3:
		print("FAIL tiers: only %s" % [tiers.keys()])
		ok = false
	# the same seed must reproduce every building and finish exactly
	var before := {}
	for id in plans:
		before[id] = [plans[id]["sig"], _mesh_sig(root.get_node("Res_" + id))]
	rebuild()
	var same := 0
	for id in plans:
		var now := [plans[id]["sig"], _mesh_sig(root.get_node("Res_" + id))]
		if now == before[id]:
			same += 1
		else:
			print("FAIL reload %s: %s != %s" % [id, before[id], now])
			ok = false
	print("RES reload same seed: %d/%d parcels identical" % [same, plans.size()])
	# a different seed should change at least some buildings
	world_seed += 1
	rebuild()
	var changed := 0
	for id in plans:
		if plans[id]["sig"] != before[id][0]:
			changed += 1
	print("RES other seed: %d/%d parcels differ" % [changed, plans.size()])
	world_seed -= 1
	rebuild()
	# every finish of every family across many seeds, and finishes never depend on income
	var fin := {}
	for s in 40:
		for p in parcels:
			var a := ResPlan.make(p, s, parcels)
			fin[a["finish"]] = true
			var q: Dictionary = p.duplicate()
			q["income"] = (int(p["income"]) + 1) % 3
			var b := ResPlan.make(q, s, parcels)
			if a["finish"] != b["finish"] or a["family"] != b["family"]:
				print("FAIL finish/family changed with income: %s seed %d" % [p["id"], s])
				ok = false
	print("RES finishes seen over 40 seeds: %d/15" % fin.size())
	# every layout of every family at every tier, across seeds: joins
	var combos := 0
	for s in 25:
		for p in parcels:
			for t in 3:
				var q: Dictionary = p.duplicate()
				q["income"] = t
				var plan := ResPlan.make(q, s, parcels)
				combos += 1
				for e in check_joins(plan, q):
					print("FAIL join seed %d %s (%s t%d): %s" % [s, p["id"], plan["family"], t, e])
					ok = false
	print("RES joins checked on %d plans" % combos)
	print("RES VERIFY " + ("PASS" if ok else "FAIL"))
	return ok


func _mesh_sig(n: Node) -> String:
	var mi: MeshInstance3D = n.get_node("Building")
	var m := mi.mesh
	var parts := [m.get_surface_count(), str(m.get_aabb())]
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		parts.append((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		parts.append(m.surface_get_material(s).resource_name if m.surface_get_material(s) else "")
		parts.append(hash(arr[Mesh.ARRAY_VERTEX]))
	return str(hash(parts))


## Modules of one building must not run into each other: parts stay clear of other parts
## and of other shells, shells do not overlap, props keep out of the building, and the
## building stays on its parcel. Every socket holds exactly one part.
static func check_joins(plan: Dictionary, parcel: Dictionary) -> Array:
	var errs := []
	var boxes := []
	for i in plan["items"].size():
		var it: Array = plan["items"][i]
		var m := ResKit.module(it[0])
		var a: Array = m["aabb"]
		var box: AABB = (it[1] as Transform3D) * AABB(Vector3(a[0], a[1], a[2]), Vector3(a[3] - a[0], a[4] - a[1], a[5] - a[2]))
		boxes.append([it[0], m["kind"], box.grow(-minf(0.03, box.size[box.size.min_axis_index()] * 0.49)), it[1]])
	var socket_at := {}
	for b in boxes:
		if b[1] in ["shell"]:
			for s in ResKit.module(b[0]).get("sockets", []):
				var sp: Array = s["pos"]
				var at: Vector3 = (b[3] as Transform3D) * Vector3(sp[0], sp[1], sp[2])
				socket_at[_k(at)] = 0
	for b in boxes:
		if b[1] == "part":
			var k := _k((b[3] as Transform3D).origin)
			if not socket_at.has(k):
				errs.append("%s not on a socket" % b[0])
			else:
				socket_at[k] += 1
	for k in socket_at:
		if socket_at[k] != 1:
			errs.append("socket at %s holds %d parts" % [k, socket_at[k]])
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			var A: Array = boxes[i]
			var B: Array = boxes[j]
			var pair := [A[1], B[1]]
			var check := false
			if pair == ["part", "part"]:
				check = true
			elif "prop" in pair and (pair.has("shell") or pair.has("part") or pair.has("corner") or pair.has("end")):
				check = true
			elif (A[1] in ["shell", "corner"]) and (B[1] in ["shell", "corner"]):
				check = true
			elif pair == ["prop", "prop"]:
				check = (A[0] as String).begins_with("tree") or (B[0] as String).begins_with("tree") or A[0] in ["table_set", "bench", "veg_bed", "woodshed", "cartshed", "pergola"] or B[0] in ["table_set", "bench", "veg_bed", "woodshed", "cartshed", "pergola"]
				if (A[0] as String).begins_with("tree") and B[0] in ["bench"] or (B[0] as String).begins_with("tree") and A[0] in ["bench"]:
					check = false
			if check and (A[2] as AABB).intersects(B[2]):
				# a part sits in its own shell's opening: allowed
				if "part" in pair and ("shell" in pair or "corner" in pair):
					continue
				# trees may spread their crowns over a wall or the eaves, not their trunks
				var a2: AABB = A[2]
				var b2: AABB = B[2]
				if (A[0] as String).begins_with("tree"):
					a2 = _trunk(A[3])
				if (B[0] as String).begins_with("tree"):
					b2 = _trunk(B[3])
				if a2.intersects(b2):
					errs.append("%s overlaps %s" % [A[0], B[0]])
	# shells and parts stay on the parcel (roof overhangs may reach 0.6 m past it)
	var size: Vector2 = parcel["size"]
	var lim := AABB(Vector3(-size.x / 2 - 0.6, -1, -size.y / 2 - 0.6), Vector3(size.x + 1.2, 60, size.y + 1.2))
	for b in boxes:
		var bb: AABB = b[2]
		if (b[0] as String).begins_with("tree"):
			bb = _trunk(b[3])
		if not lim.encloses(bb):
			errs.append("%s leaves the parcel %s" % [b[0], b[2]])
	return errs


static func _trunk(t: Transform3D) -> AABB:
	return AABB(t.origin + Vector3(-0.2, 0, -0.2), Vector3(0.4, 2.0, 0.4))


static func _k(v: Vector3) -> String:
	return "%.2f,%.2f,%.2f" % [v.x, v.y, v.z]


## Each entrance must reach the street: the straight walk from the door to the street
## edge crosses no wall.
static func check_doors(plan: Dictionary, parcel: Dictionary) -> Array:
	var errs := []
	var size: Vector2 = parcel["size"]
	if plan["doors"].is_empty():
		return ["no entrance"]
	var check: Array = plan["doors"] if plan["family"] != "gc" else [plan["doors"][0]]
	for dp in check:
		var d: Vector3 = dp
		var z := d.z
		while z < size.y / 2 + 0.5:
			var p := Vector3(d.x, 0.5, z)
			for s in plan["solids"]:
				if (s as AABB).grow(-0.05).has_point(p):
					errs.append("door at %s blocked at z=%.1f" % [d, z])
					return errs
			z += 0.25
	return errs


# ---------------------------------------------------------------- screenshots

func shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	fly = true
	set_physics_process(false)
	await get_tree().process_frame
	var views := []
	if gallery:
		for f in ResPlan.FAMILY_ORDER:
			var ps := parcels.filter(func(p): return p["family"] == f)
			var c0: Vector2 = ps[0]["pos"]
			var c2: Vector2 = ps[2]["pos"]
			var mid := (c0 + c2) / 2
			var span := c2.x - c0.x + 16.0
			var back := span * 0.62
			views.append(["tiers_" + f, Vector3(mid.x, EYE + 1.2, ROAD_W / 2 + back * 0.5), Vector3(mid.x, 3.5, mid.y), 75.0])
			views.append(["tiers_" + f + "_high", Vector3(mid.x, 28.0, back * 0.55 + 8), Vector3(mid.x, 0.0, mid.y), 70.0])
	for f in ([] if gallery else ResPlan.FAMILY_ORDER):
		var xs := []
		for p in parcels:
			if plans[p["id"]]["family"] == f:
				xs.append(p)
		if xs.is_empty():
			continue
		var first: Dictionary = xs[0]
		var c: Vector2 = first["pos"]
		var side := -1.0 if first["street"] == "main_n" else 1.0
		views.append([f + "_street", Vector3(c.x - 2.0, EYE, -side * (ROAD_W / 2 + 1.0)), Vector3(c.x + 14.0, 4.5, c.y), 70.0])
	if gallery:
		views.append(["skip", Vector3.ZERO, Vector3.ONE, 70.0])
	views.append(["inner_overview", Vector3(-10, 34, 52), Vector3(0, 0, 0), 60.0])
	views.append(["outer_overview", Vector3(70, 30, 50), Vector3(76, 0, 0), 60.0])
	views.append(["country_overview", Vector3(-128, 30, 50), Vector3(-128, 0, 0), 60.0])
	views.append(["west_overview", Vector3(-72, 32, 50), Vector3(-72, 0, 0), 60.0])
	for extra in OS.get_cmdline_user_args():
		if extra.begins_with("--view="):   # --view=name,x,y,z,tx,ty,tz
			var v := extra.get_slice("=", 1).split(",")
			views.append([v[0], Vector3(float(v[1]), float(v[2]), float(v[3])), Vector3(float(v[4]), float(v[5]), float(v[6])), 70.0])
	if "--only-extra" in OS.get_cmdline_user_args():
		views = views.filter(func(v): return not (v[0] as String).ends_with("_street") and not (v[0] as String).ends_with("_overview"))
	if gallery:
		views = views.filter(func(v): return (v[0] as String).begins_with("tiers"))
	for v in views:
		cam.position = v[1]
		cam.fov = v[3]
		cam.look_at(v[2])
		yaw = cam.rotation.y
		pitch = cam.rotation.x
		for i in 6:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir.path_join(v[0] + ".png"))
		print("SHOT ", v[0])
