class_name CargoCheck
extends RefCounted
## --script=cargo: drives the cargo company through the normal game (build actions, panel actions,
## the player walking with the move keys) and prints CARGO lines with PASS/FAIL. Screenshots go to
## the folder in the CARGO_SHOTS environment variable (default user://cargo).

var m: Node
var step := 0
var wait := 0.0
var shots := ""
var hub_id := "U4"
var bakery_id := ""
var fails := 0
var walk: Array = []
var walk_t := 0.0
var track := {}          # truck id -> {name, before, ...}
var clip_hits := {}
var clip_frames := 0
var log_t := 0.0


func _init(main: Node) -> void:
	m = main
	shots = OS.get_environment("CARGO_SHOTS")
	if shots == "":
		shots = "user://cargo"
	DirAccess.make_dir_recursive_absolute(shots)


func check(ok: bool, what: String) -> void:
	print("CARGO ", "PASS " if ok else "FAIL ", what)
	if not ok:
		fails += 1


func shot(name: String) -> void:
	var img: Image = m.get_viewport().get_texture().get_image()
	img.save_png(shots.path_join(name + ".png"))
	print("CARGO shot ", name)


func hub() -> Dictionary:
	return m.sim.biz.get(hub_id, {})


func pose(pos: Vector3, yaw_deg: float, pitch_deg: float) -> void:
	var p: Player = m.player
	p.hover = true
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.yaw = deg_to_rad(yaw_deg)
	p.pitch = deg_to_rad(pitch_deg)
	p.reset_physics_interpolation()
	p.cam.global_transform = Transform3D(Basis.from_euler(Vector3(p.pitch, p.yaw, 0)), pos + Vector3(0, Player.EYE, 0))


## Looks from `eye` at `at`.
func look(eye: Vector3, at: Vector3) -> void:
	var d := at - eye
	pose(eye, rad_to_deg(atan2(-d.x, -d.z)), rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())))


func _release_keys() -> void:
	Input.action_release("move_forward")


## Walks the player with the forward key along world points; true when done (or stuck).
func walking(delta: float) -> bool:
	var p: Player = m.player
	walk_t += delta
	if walk.is_empty():
		_release_keys()
		return true
	var to: Vector3 = walk[0] - p.global_position
	to.y = 0.0
	if to.length() < 0.35:
		walk.pop_front()
		return false
	if walk_t > 25.0:
		_release_keys()
		var space: PhysicsDirectSpaceState3D = m.get_viewport().world_3d.direct_space_state
		var hit := []
		for y in [0.1, 0.3, 1.0]:
			var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, y, 0), p.global_position + Vector3(0, y, 0) + (to.normalized() * 1.2), 0xFFFFFFFF, [p.get_rid()])
			var r := space.intersect_ray(q)
			if not r.is_empty():
				hit.append("%s@%.1f %s" % [String(r["collider"].get_path()).get_slice("/", 3) + "/" + String(r["collider"].name), y, (r["position"] as Vector3).snapped(Vector3.ONE * 0.01)])
		check(false, "walk stuck at %s, next %s, blocked by %s" % [p.global_position.snapped(Vector3.ONE * 0.1), (walk[0] as Vector3).snapped(Vector3.ONE * 0.1), hit])
		walk.clear()
		return true
	p.yaw = atan2(-to.x, -to.z)
	p.pitch = -0.1
	Input.action_press("move_forward")
	return false


func office_walk_start() -> void:
	var xf := Cargo.xf(hub_id)
	var o: Dictionary = Cargo.data(Cargo.level_of(hub_id))["office"]
	var p: Player = m.player
	p.hover = false
	p.controls_enabled = true
	p.global_position = xf * Vector3(0, 0.3, 3.2)   # on the far side of the pavement
	p.velocity = Vector3.ZERO
	walk = [xf * (o["path"] as Vector3), xf * (o["entrance"] as Vector3), xf * (o["interact"] as Vector3) + (xf.basis * Vector3(0, 0, 0.25))]
	walk_t = 0.0


## Vehicle outlines (x, z) in world space: [body] or [tractor, trailer].
func outlines(t: Dictionary) -> Array:
	var out := []
	var s := Cargo.spec(t["kind"])
	out.append(_box(t["pos"], t["yaw"], float(s["rear"]), float(s["front"]), float(s["width"])))
	if t["kind"] == 8 and t.has("tp"):
		var tr := Cargo.trailer()
		out.append(_box(t["tp"], t["tyaw"], float(tr["rear"]), float(tr["front"]), float(tr["width"])))
	return out


func _box(p: Vector3, yaw: float, rear: float, front: float, w: float) -> Dictionary:
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var c := p + f * (front - rear) / 2.0
	return {"c": c, "yaw": yaw, "half": Vector3(w / 2.0, 0, (front + rear) / 2.0)}


## Physics query: the vehicle box (between 0.45 m and 2.6 m up) against every collider in the town.
func clip_test(t: Dictionary, include_vehicles := false) -> Array:
	var hits := []
	var space: PhysicsDirectSpaceState3D = m.get_viewport().world_3d.direct_space_state
	var own: Node = m.world.truck_views.get(t["id"], {}).get("node", null)
	for b in outlines(t):
		var sh := BoxShape3D.new()
		sh.size = Vector3(b["half"].x * 2.0 - 0.1, 2.1, b["half"].z * 2.0 - 0.1)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sh
		q.transform = Transform3D(Basis(Vector3.UP, b["yaw"]), b["c"] + Vector3(0, 1.55, 0))
		for r in space.intersect_shape(q, 8):
			var col: Node = r["collider"]
			if col is CharacterBody3D or (own != null and (col == own or own.is_ancestor_of(col))):
				continue
			if not include_vehicles and _is_vehicle(col):
				continue
			var info := space.get_rest_info(q)
			if col is CollisionObject3D and r.has("shape"):
				var ow: int = col.shape_find_owner(r["shape"])
				var cs = col.shape_owner_get_owner(ow)
				if cs is CollisionShape3D:
					print("CARGO hitshape ", col.name, " ", cs.name, " ", (cs as Node3D).global_position.snapped(Vector3.ONE * 0.1), " ", cs.shape)
					if cs.shape is BoxShape3D:
						print("CARGO hitshape size ", cs.shape.size)
			hits.append(String(col.get_path()).get_slice("/", 3) + "/" + String(col.name) + ("" if info.is_empty() else " @" + str((info["point"] as Vector3).snapped(Vector3.ONE * 0.1))))
	return hits


func _is_vehicle(n: Node) -> bool:
	while n != null:
		if n is CargoVehicle:
			return true
		n = n.get_parent()
	return false


func cargo_trucks() -> Array:
	return m.sim.trucks.filter(func(t): return Cargo.is_cargo_kind(t["kind"]))


func run(delta: float) -> bool:
	wait -= delta
	if step in [3, 13]:
		if not walking(delta):
			return false
	elif wait > 0.0:
		if step == 30:
			_watch(delta)
		return false
	var sim = m.sim
	match step:
		0:
			sim.treasury = 200000.0
			sim.council.stage = maxi(sim.council.stage, 1)   # the cargo company unlocks at the first town stage
			for l in sim.lots:
				if l["id"] in ["L3"] and l["kind"] == "":
					bakery_id = "L3"
			m.send_action({"type": "build", "lot": hub_id, "kind": "transport_hub"})
			if bakery_id != "":
				m.send_action({"type": "build", "lot": bakery_id, "kind": "bakery"})
			wait = 0.5
		1:
			for e in sim.events.slice(-4):
				print("CARGO event ", e)
			for l in sim.lots:
				if l["kind"] == "construction":
					l["progress"] = 1.0
			sim._construction()
			sim.dirty = true
			wait = 2.0
		2:
			var b := hub()
			check(not b.is_empty() and b.get("level", 0) == 1, "hub built through the build action on %s, level %d" % [hub_id, b.get("level", 0)])
			check(int(b.get("fleet", {}).get("van", 0)) == 1, "starts with one van")
			if bakery_id == "":
				for id in sim.biz:
					if sim.biz[id]["type"] == "bakery":
						bakery_id = id
			check(bakery_id != "", "bakery to deliver to: " + bakery_id)
			if b.is_empty() or bakery_id == "":
				step = 40
				return false
			office_walk_start()
		3:
			_office_arrived()
			wait = 0.6
		4:
			shot("office_l%d_desk" % hub()["level"])
			if m._interact_target == null:
				step = 40
				return false
			m._interact(m._interact_target)
			wait = 1.0
		5:
			check(m.panel.visible, "office desk opens the cargo management panel at level %d" % hub()["level"])
			shot("office_l%d_panel" % hub()["level"])
			m.panel.visible = false
			m.panel.closed.emit()
			_overview("hub_l%d" % hub()["level"])
			wait = 1.2
		6:
			shot("hub_l%d" % hub()["level"])
			var b := hub()
			if b["level"] >= Cargo.MAX_LEVEL:
				step = 20
				wait = 0.1
				return false
			var r: Dictionary = sim.cargo.room(b)
			check(r["ok"], "room to grow to level %d (%s)" % [b["level"] + 1, r["why"]])
			b["cash"] = maxf(b["cash"], Cargo.UPGRADE_COST[b["level"] + 1] + 500.0)
			track["lvl"] = b["level"]
			m.send_action({"type": "hub_upgrade"})
			wait = 2.5
		7:
			var b := hub()
			check(b["level"] == track["lvl"] + 1, "upgraded the same hub %s to level %d %s" % [hub_id, b["level"], CargoData.LEVELS[b["level"]]["name"]])
			var reserved := []
			for l in sim.lots:
				if l["kind"] == "reserved":
					reserved.append(l["id"])
			print("CARGO reserved lots ", reserved)
			office_walk_start()
			step = 3
			return false
		20:
			# full fleet at the campus
			var b := hub()
			b["cash"] += 40000.0
			for k in ["box", "curtain", "semi", "van"]:
				m.send_action({"type": "hub_truck", "vehicle": k})
			wait = 3.0
		21:
			var b := hub()
			check(b["fleet"]["box"] == 1 and b["fleet"]["curtain"] == 1 and b["fleet"]["semi"] == 1 and b["fleet"]["van"] == 2, "bought box, curtain, semi and a second van: %s" % [b["fleet"]])
			var parked := cargo_trucks().filter(func(t): return t["stage"] == "park")
			var out := cargo_trucks().filter(func(t): return t["stage"] not in ["park", "gone"])
			check(parked.size() + out.size() == 5, "five vehicles at the campus docks or out on jobs (%d parked, %d out)" % [parked.size(), out.size()])
			if parked.size() + out.size() != 5:
				for i in sim.place_bays(hub_id).size():
					print("CARGO bay ", i, " ", sim.place_bays(hub_id)[i]["dock"]["n"], " user=", sim._bay_users.get(sim._bay_key(hub_id, i), -1))
				for t in sim.trucks:
					print("CARGO truck ", t["id"], " kind=", t["kind"], " stage=", t["stage"], " home=", t.get("home", ""), " at=", t["at"].get("idx", -1))
			for t in parked:
				var hits := clip_test(t, true)
				check(hits.is_empty(), "%s parked at dock %s clear %s" % [Cargo.type_of_kind(t["kind"]), t["at"]["bay"]["dock"]["n"], hits])
			_overview("campus_fleet", true)
			wait = 1.5
		22:
			shot("campus_fleet")
			_town_view()
			wait = 1.5
		23:
			shot("town_distance")
			# deliveries: van to the bakery, box truck to the grocery
			var wh: Dictionary = sim.biz["warehouse"]
			wh["stock"]["wheat"] = maxf(wh["stock"].get("wheat", 0.0), 40.0)
			for g in Simulation.RETAIL:
				wh["stock"][g] = maxf(wh["stock"].get(g, 0.0), 40.0)
			var st: Dictionary = sim.biz["store"]
			for g in Simulation.RETAIL:
				st["stock"][g] = 0.0
			st["cash"] = maxf(st["cash"], 3000.0)
			sim.biz[bakery_id]["cash"] = maxf(sim.biz[bakery_id]["cash"], 3000.0)
			sim.biz[bakery_id]["stock"]["wheat"] = 0.0
			track = {}
			_dispatch(bakery_id, "van")
			_dispatch("store", "box")
			# the semi: out to the east edge of town and back into a campus dock
			var semi = cargo_trucks().filter(func(t): return t["kind"] == 8 and t["stage"] == "park")
			if not semi.is_empty():
				var t: Dictionary = semi[0]
				track[t["id"]] = {"name": "semi", "dock0": t["at"]["bay"]["dock"]["n"], "left": false, "dest": "", "goods": {}, "before": {}}
				t.merge({"cargo": {}, "arrive": "noop", "info": {}, "legs": [Vector3(Layout.EDGE_EAST.x - 25.0, 0, 3.9), hub_id], "job": hub_id, "done_job": false}, true)
				sim._truck_next(t)
			Engine.time_scale = 3.0
			step = 30
			wait = 120.0
			return false
		30:
			_report()
			Engine.time_scale = 1.0
			_overview("campus_after", true)
			step = 39
			wait = 1.5
			return false
		39:
			shot("campus_after_deliveries")
			step = 40
			return false
		40:
			print("CARGO done fails=", fails)
			return true
	step += 1
	return false


func _office_arrived() -> void:
	var lv: int = hub()["level"]
	var p: Player = m.player
	var ip := Cargo.interact_point(hub_id)
	var d := Vector2(p.global_position.x - ip.x, p.global_position.z - ip.z).length()
	check(d < 0.8, "walked from the street into the level %d office to the desk (%.2f m off)" % [lv, d])
	var it = m._interact_target
	check(it != null and it.get("kind", "") == "business" and it.get("id", "") == hub_id, "desk prompt is the cargo business at level %d (%s)" % [lv, it])


func _overview(name: String, close := false) -> void:
	var xf := Cargo.xf(hub_id)
	var f: Rect2 = Cargo.data(hub()["level"])["foot"]
	var c := xf * Vector3(f.get_center().x, 0, f.get_center().y)
	var size := maxf(f.size.x, f.size.y)
	var eye := xf * Vector3(f.get_center().x - size * 0.15, 0, 4.0 + size * (0.45 if close else 0.6))
	eye.y = size * (0.45 if close else 0.55)
	look(eye, c)


## The town camera: high over Main Street looking at the campus and the town together.
func _town_view() -> void:
	var c := Cargo.xf(hub_id) * Vector3(30, 0, -10)
	look(c + Vector3(-70, 55, 75), c)


func _dispatch(to: String, k: String) -> void:
	var sim = m.sim
	var docks := {}
	for t in sim.trucks:
		if t["stage"] == "park" and t["at"].has("bay") and t["at"]["bay"].has("dock"):
			docks[t["id"]] = t["at"]["bay"]["dock"]["n"]
	var dest: Dictionary = sim.biz[to]
	var before := {}
	for g in dest["stock"]:
		before[g] = float(dest["stock"][g]) + float(dest["pending"].get(g, 0.0))
	var pend_before: Dictionary = dest["pending"].duplicate()
	m.send_action({"type": "hub_dispatch", "to": to, "vehicle": k})
	for t in sim.trucks:
		if Cargo.is_cargo_kind(t["kind"]) and t["stage"] == "go" and t.get("job", "") == to and not track.has(t["id"]):
			track[t["id"]] = {"name": k + "->" + to, "dest": to, "goods": (t["cargo"] as Dictionary).duplicate(), "before": before, "pend": pend_before, "dock0": docks.get(t["id"], "?"), "left": false}
			print("CARGO dispatched ", k, " to ", to, " load ", t["cargo"])
			return
	check(false, "dispatch %s to %s made a trip" % [k, to])


func _watch(delta: float) -> void:
	var sim = m.sim
	clip_frames += 1
	var all_back := true
	for id in track:
		var tt: Array = sim.trucks.filter(func(t): return t["id"] == id)
		if tt.is_empty():
			continue
		var t: Dictionary = tt[0]
		var tr: Dictionary = track[id]
		if t["stage"] != "park":
			tr["left"] = true
			all_back = false
		elif not tr["left"]:
			all_back = false
		var sig := str(t["stage"]) + str((t["path"] as PackedVector3Array).size())
		if tr.get("sig", "") != sig and OS.get_environment("CARGO_PATHS") != "":
			tr["sig"] = sig
			var pp := []
			for q in t["path"]:
				pp.append(Vector2(q.x, q.z).snapped(Vector2.ONE * 0.1))
			print("CARGO path ", tr["name"], " ", t["stage"], " ", pp)
		if t["stage"] in ["go", "dock"]:
			for h in clip_test(t):
				var key: String = tr["name"] + " " + h.get_slice(" @", 0)
				if not clip_hits.has(key):
					clip_hits[key] = 0
					print("CARGO clip ", h, " at ", (t["pos"] as Vector3).snapped(Vector3.ONE * 0.1), " yaw ", snappedf(rad_to_deg(t["yaw"]), 1), " stage ", t["stage"])
				clip_hits[key] += 1
	log_t -= delta
	if log_t <= 0.0:
		log_t = 2.0
		for id in track:
			for t in sim.trucks:
				if t["id"] == id:
					print("CARGO t ", track[id]["name"], " ", t["stage"], " ", (t["pos"] as Vector3).snapped(Vector3.ONE * 0.1), " legs ", t["legs"])
	if all_back and clip_frames > 30:
		wait = 0.0


func _report() -> void:
	var sim = m.sim
	var names := []
	for id in track:
		names.append(track[id]["name"])
	check(names.size() == 3, "tracked the van, box truck and semi trips %s" % [names])
	for id in track:
		var tr: Dictionary = track[id]
		var tt: Array = sim.trucks.filter(func(t): return t["id"] == id)
		check(tr["left"], "%s left its bay (dock %s)" % [tr["name"], tr["dock0"]])
		var back: bool = not tt.is_empty() and tt[0]["stage"] == "park"
		check(back, "%s came back and parked at dock %s" % [tr["name"], tt[0]["at"]["bay"]["dock"]["n"] if back else "-"])
		if back:
			var t: Dictionary = tt[0]
			var want := Cargo.xf(hub_id) * Cargo.dock_ref_local(t["at"]["bay"]["dock"], t["kind"])
			check((t["pos"] - want).length() < 0.3, "%s lined up on the dock (%.2f m)" % [tr["name"], (t["pos"] - want).length()])
		if tr["dest"] != "":
			var dest: Dictionary = sim.biz[tr["dest"]]
			var ok := true
			for g in tr["goods"]:
				var now := float(dest["stock"].get(g, 0.0)) + float(dest["pending"].get(g, 0.0))
				var sold := float(dest.get("sold_today", {}).get(g, 0.0)) + float(dest.get("used_today", {}).get(g, 0.0))
				var got := float(dest["stock"].get(g, 0.0)) - (float(tr["before"].get(g, 0.0)) - float(tr["pend"].get(g, 0.0)))
				print("CARGO goods ", tr["name"], " ", g, " load=", tr["goods"][g], " stock_now=", snappedf(dest["stock"].get(g, 0.0), 0.01), " pending_now=", dest["pending"].get(g, 0.0), " pending_before=", tr["pend"].get(g, 0.0))
				if absf(float(dest["pending"].get(g, 0.0)) - float(tr["pend"].get(g, 0.0))) > 0.01:
					ok = false
				if got > float(tr["goods"][g]) + 0.01 or float(dest["stock"].get(g, 0.0)) + sold < float(tr["goods"][g]) - 0.01:
					ok = false
			check(ok and not tr["goods"].is_empty(), "%s delivered its load once (stock up by the load, pending cleared)" % tr["name"])
	check(clip_hits.is_empty(), "no vehicle box touched a building, prop or neighbour while driving (%d frames, %s)" % [clip_frames, clip_hits])
