class_name WorldHooks
extends Node3D
## What the town shows of the simulation, at the WorldHook_* anchors: delivery trucks on the road (industry
## output), litter and a street sweeper (service reliability), a construction plot that grows into a house
## (construction output), two market kiosks that shut when retail struggles, and a crowd outside the hall
## (approval). Every hook is optional: a missing anchor or model just shows nothing.

const TRUCK := "res://assets/vehicles/box_truck.glb"
const VAN := "res://assets/vehicles/van.glb"
const LANES := [33.3, 35.7]

var anchors := {}             # name -> Node3D
var _trucks: Array = []       # [{node, lane, speed}]
var _sweeper: Node3D
var _sweep_x := -60.0
var _litter: Node3D
var _plot: Node3D
var _kiosks: Array = []
var _crowd: Node3D
var _state := {}
var _space: PhysicsDirectSpaceState3D
var _truck_scene: PackedScene
var _van_scene: PackedScene


func setup(anchors_: Dictionary) -> void:
	anchors = anchors_
	_space = get_world_3d().direct_space_state
	_truck_scene = load(TRUCK) if ResourceLoader.exists(TRUCK) else null
	_van_scene = load(VAN) if ResourceLoader.exists(VAN) else null
	_build_cafe()
	_build_kiosks()
	_plot = Node3D.new()
	add_child(_plot)
	_litter = Node3D.new()
	add_child(_litter)
	_crowd = Node3D.new()
	add_child(_crowd)


func _anchor(n: String) -> Node3D:
	return anchors.get(n) as Node3D


# ------------------------------------------------------------------ café table (CafeTable anchor)

func _build_cafe() -> void:
	var a := _anchor("CafeTable")
	if a == null:
		return
	var root := Node3D.new()
	a.add_child(root)
	Toon.cyl(root, Vector3.ZERO, 0.32, 0.04, "#7d5a3c")
	Toon.cyl(root, Vector3(0, 0.04, 0), 0.05, 0.68, "#7d5a3c")
	Toon.cyl(root, Vector3(0, 0.72, 0), 0.45, 0.05, "#f3ead8")
	for s in [-1, 1]:
		var ch := Node3D.new()
		ch.position = Vector3(s * 0.85, 0, 0)
		root.add_child(ch)
		Toon.box(ch, Vector3(0, 0.47, 0), Vector3(0.48, 0.07, 0.48), "#8fb08a", 0.03)
		Toon.box(ch, Vector3(s * 0.22, 0.78, 0), Vector3(0.07, 0.6, 0.46), "#8fb08a", 0.03)
		for dx in [-0.19, 0.19]:
			for dz in [-0.19, 0.19]:
				Toon.cyl(ch, Vector3(dx, 0, dz), 0.025, 0.45, "#5a4a3a")
	# parasol
	Toon.cyl(root, Vector3(0, 0.77, 0), 0.025, 1.55, "#f3ead8")
	var shade := Toon.cyl(root, Vector3(0, 2.15, 0), 1.35, 0.35, "#e9a6a0", 0.08)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	Toon.ball(root, Vector3(0, 2.55, 0), 0.08, "#f3ead8")
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 0.5
	c.height = 0.8
	cs.shape = c
	cs.position.y = 0.4
	sb.add_child(cs)
	root.add_child(sb)


# ------------------------------------------------------------------ market kiosks (WorldHook_Shops)

func _build_kiosks() -> void:
	var a := _anchor("WorldHook_Shops")
	if a == null:
		return
	var cols := [["#e9a6a0", "#c2557a"], ["#a9c8e6", "#5f7fa8"]]
	for i in 2:
		var k := Node3D.new()
		k.position = Vector3(i * 6.0 - 3.0, 0, 0)
		a.add_child(k)
		Toon.box(k, Vector3(0, 1.3, 0), Vector3(3.6, 2.6, 2.4), "#f3ead8", 0.18, true)
		Toon.box(k, Vector3(0, 2.75, 0), Vector3(4.0, 0.35, 2.8), cols[i][1], 0.15)
		# awning stripes leaning toward the road
		for s in 6:
			var st := Toon.box(k, Vector3(-1.55 + s * 0.62, 2.35, -1.55), Vector3(0.6, 0.08, 1.0), cols[i][s % 2], 0.04)
			st.rotation.x = deg_to_rad(-22)
		# goods on the counter
		var goods := Node3D.new()
		goods.name = "goods"
		k.add_child(goods)
		Toon.box(goods, Vector3(0, 0.95, -1.32), Vector3(3.2, 0.12, 0.5), "#c49a6c", 0.04)
		for g in 6:
			Toon.ball(goods, Vector3(-1.25 + g * 0.5, 1.13, -1.32), 0.14, ["#e2574c", "#f2b33d", "#8fb04a"][g % 3])
		# roller shutter (lowered when shut)
		var sh := Toon.box(k, Vector3(0, 1.9, -1.22), Vector3(3.3, 0.3, 0.08), "#9aa3ab", 0.03)
		sh.name = "shutter"
		# closing-down board
		var board := Node3D.new()
		board.name = "closing"
		board.position = Vector3(1.9, 0, -1.5)
		k.add_child(board)
		Toon.cyl(board, Vector3.ZERO, 0.04, 1.2, "#5a4a3a")
		Toon.box(board, Vector3(0, 1.35, 0), Vector3(0.8, 0.55, 0.06), "#f3ead8", 0.04)
		var x1 := Toon.box(board, Vector3(0, 1.35, -0.04), Vector3(0.6, 0.09, 0.02), "#d4544a", 0.02)
		x1.rotation.z = 0.6
		var x2 := Toon.box(board, Vector3(0, 1.35, -0.04), Vector3(0.6, 0.09, 0.02), "#d4544a", 0.02)
		x2.rotation.z = -0.6
		_kiosks.append(k)


func _set_shops(level: int) -> void:
	for i in _kiosks.size():
		var k: Node3D = _kiosks[i]
		var open := level >= 2 or (level == 1 and i == 0)
		var sh := k.get_node("shutter") as Node3D
		var tw := create_tween()
		tw.tween_property(sh, "scale:y", 1.0 if open else 7.0, 1.2)
		tw.parallel().tween_property(sh, "position:y", 1.9 if open else 1.55, 1.2)
		(k.get_node("goods") as Node3D).visible = open
		(k.get_node("closing") as Node3D).visible = level == 0


# ------------------------------------------------------------------ construction plot (WorldHook_Build)

func _set_plot(stage: int) -> void:
	for c in _plot.get_children():
		c.queue_free()
	var a := _anchor("WorldHook_Build")
	if a == null:
		return
	_plot.global_transform = a.global_transform
	# site fence and the dirt pad
	Toon.box(_plot, Vector3(0, 0.03, 0), Vector3(10, 0.08, 9), "#b08a64", 0.04)
	if stage < 4:
		for k in 9:
			for side in [-1, 1]:
				Toon.box(_plot, Vector3(-5.2 + k * 1.3, 0.55, side * 4.7), Vector3(1.2, 1.0, 0.06), "#f2b33d" if k % 2 else "#f3ead8", 0.03)
	if stage >= 1 and stage < 4:
		Toon.box(_plot, Vector3(0, 0.25, 0), Vector3(7.5, 0.4, 6.5), "#d9d4c8", 0.1)
		_crane(Vector3(4.2, 0, 3.2), stage)
	if stage >= 2 and stage < 4:
		for x in [-3.4, 0.0, 3.4]:
			for z in [-2.9, 2.9]:
				Toon.box(_plot, Vector3(x, 2.0, z), Vector3(0.35, 3.4, 0.35), "#e4dccb", 0.06)
		Toon.box(_plot, Vector3(0, 3.6, 0), Vector3(7.4, 0.3, 6.2), "#e4dccb", 0.08)
	if stage >= 3 and stage < 4:
		Toon.box(_plot, Vector3(0, 1.9, -3.0), Vector3(7.2, 3.2, 0.35), "#e9c9a0", 0.1)
		Toon.box(_plot, Vector3(-3.55, 1.9, 0), Vector3(0.35, 3.2, 6.0), "#e9c9a0", 0.1)
	if stage >= 4:
		_house()


func _crane(p: Vector3, stage: int) -> void:
	var c := Node3D.new()
	c.position = p
	_plot.add_child(c)
	var h := 7.0 + stage * 1.5
	for k in int(h / 1.0):
		Toon.box(c, Vector3(0, 0.5 + k, 0), Vector3(0.55, 0.95, 0.55), "#f2b33d", 0.06)
	var jib := Node3D.new()
	jib.position = Vector3(0, h + 0.3, 0)
	jib.rotation.y = 0.8
	c.add_child(jib)
	Toon.box(jib, Vector3(-2.5, 0, 0), Vector3(8.0, 0.45, 0.45), "#f2b33d", 0.06)
	Toon.box(jib, Vector3(1.2, -0.1, 0), Vector3(1.0, 0.8, 0.9), "#8a8f96", 0.1)
	Toon.cyl(jib, Vector3(-5.5, -3.0, 0), 0.02, 3.0, "#333333")
	Toon.box(jib, Vector3(-5.5, -3.2, 0), Vector3(0.8, 0.3, 0.6), "#c97b3f", 0.05)


func _house() -> void:
	# a finished cottage in the neighbours' language: ochre walls, terracotta roof, cream trim
	Toon.box(_plot, Vector3(0, 0.25, 0), Vector3(8.0, 0.5, 7.0), "#e4dccb", 0.12, true)
	Toon.box(_plot, Vector3(0, 2.3, 0), Vector3(7.4, 3.6, 6.2), "#e6b765", 0.16, true)
	for s in [-1, 1]:
		var r := Toon.box(_plot, Vector3(0, 4.85, s * 1.75), Vector3(8.2, 0.35, 4.2), "#c8603f", 0.14)
		r.rotation.x = s * deg_to_rad(38)
	Toon.box(_plot, Vector3(2.2, 5.6, 0.8), Vector3(0.8, 1.6, 0.8), "#b55a3c", 0.12)
	Toon.box(_plot, Vector3(0, 1.6, -3.12), Vector3(1.3, 2.3, 0.12), "#7a9a6e", 0.08)
	for x in [-2.4, 2.4]:
		Toon.box(_plot, Vector3(x, 2.4, -3.12), Vector3(1.3, 1.2, 0.1), "#4f6f86", 0.08)
		Toon.box(_plot, Vector3(x, 1.72, -3.2), Vector3(1.5, 0.16, 0.18), "#f3ead8", 0.06)


# ------------------------------------------------------------------ litter and the sweeper

func _set_litter(level: int, sweeper: bool) -> void:
	for c in _litter.get_children():
		c.queue_free()
	var n: int = [0, 10, 28][clampi(level, 0, 2)]
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 77
	var a := _anchor("WorldHook_Litter")
	var base := a.global_position if a else Vector3(0, 0, 22)
	for i in 28:
		var p := base + Vector3(rnd.randf_range(-16, 16), 0, rnd.randf_range(-10, 9))
		var kind := rnd.randi() % 3
		if i >= n:
			continue
		var y := Toon.ground(_space, p.x, p.z, 3.0, base.y)
		match kind:
			0:
				Toon.ball(_litter, Vector3(p.x, y + 0.06, p.z), 0.09, "#f3f1ea", Vector3(1, 0.8, 1.1))
			1:
				var bag := Toon.ball(_litter, Vector3(p.x, y + 0.2, p.z), 0.25, "#3d4a3f", Vector3(1, 0.85, 0.9))
				Toon.ball(bag, Vector3(0, 0.27, 0), 0.07, "#3d4a3f")
			2:
				var can := Toon.cyl(_litter, Vector3(p.x, y + 0.04, p.z), 0.04, 0.12, "#d4544a")
				can.rotation.z = PI / 2
	if level == 2:
		# an overflowing bin by the steps
		var bp := base + Vector3(-5.5, 0, -6.5)
		var by := Toon.ground(_space, bp.x, bp.z, 3.0, base.y)
		Toon.cyl(_litter, Vector3(bp.x, by, bp.z), 0.32, 0.9, "#5e7a63")
		for k in 4:
			Toon.ball(_litter, Vector3(bp.x + (k - 1.5) * 0.15, by + 0.95 + (k % 2) * 0.1, bp.z), 0.17, "#3d4a3f")
	if sweeper and _sweeper == null and _van_scene:
		_sweeper = _van_scene.instantiate()
		add_child(_sweeper)
		_tint(_sweeper, Color("#7fb07a"))
	elif not sweeper and _sweeper:
		_sweeper.queue_free()
		_sweeper = null


func _tint(n: Node, col: Color) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m and m.albedo_color.v > 0.7 and m.albedo_color.s < 0.2:
				var m2 := m.duplicate() as StandardMaterial3D
				m2.albedo_color = col
				mi.set_surface_override_material(i, m2)


# ------------------------------------------------------------------ trucks

func _set_trucks(n: int) -> void:
	if _truck_scene == null:
		return
	while _trucks.size() < n:
		var t: Node3D = _truck_scene.instantiate()
		add_child(t)
		var lane := _trucks.size() % 2
		var x := randf_range(-90.0, 90.0)
		t.position = Vector3(x, 0.03, LANES[lane])
		t.rotation.y = PI / 2 if lane == 1 else -PI / 2
		_trucks.append({"node": t, "lane": lane, "speed": randf_range(7.0, 9.5)})
	while _trucks.size() > n:
		var t: Dictionary = _trucks.pop_back()
		(t["node"] as Node3D).queue_free()


# ------------------------------------------------------------------ crowd outside the hall

func _set_crowd(level: int) -> void:
	for c in _crowd.get_children():
		c.queue_free()
	if level == 1:
		return
	var a := _anchor("WorldHook_Crowd")
	if a == null:
		return
	var kits := ["Casual_Male", "Casual2_Female", "Casual3_Male", "Casual_Female", "Casual3_Female", "Casual2_Male"]
	var happy := level == 2
	for i in kits.size():
		# two groups either side of the path to the doors
		var side := -1.0 if i < 3 else 1.0
		var p := a.global_position + Vector3(side * (4.2 + (i % 3) * 1.25), 0, (i % 2) * 0.9)
		var body := KitBody.make({"kit": kits[i]})
		_crowd.add_child(body)
		body.global_position = Vector3(p.x, Toon.ground(_space, p.x, p.z, a.global_position.y + 2.0, a.global_position.y), p.z)
		body.rotation.y = PI if not happy else 0.0
		body.play("Wave" if happy and i % 2 == 0 else "Idle", 0.0, 1.0, i * 0.7)
		# placard on a pole
		var sign := Node3D.new()
		sign.position = Vector3(0.3, 0, 0.15)
		body.add_child(sign)
		Toon.cyl(sign, Vector3.ZERO, 0.025, 2.1, "#7d5a3c")
		var col := "#8fb08a" if happy else "#d4544a"
		Toon.box(sign, Vector3(0, 2.15, 0), Vector3(0.75, 0.5, 0.05), col, 0.04)
		if happy:
			Toon.ball(sign, Vector3(0, 2.15, -0.04), 0.13, "#f2c94c", Vector3(1, 1, 0.3))
			Toon.ball(sign, Vector3(0, 2.15, 0.04), 0.13, "#f2c94c", Vector3(1, 1, 0.3))
		else:
			for s in [-1, 1]:
				var bar := Toon.box(sign, Vector3(0, 2.15, s * 0.035), Vector3(0.45, 0.08, 0.02), "#f3ead8", 0.02)
				bar.rotation.z = 0.6
				var bar2 := Toon.box(sign, Vector3(0, 2.15, s * 0.035), Vector3(0.45, 0.08, 0.02), "#f3ead8", 0.02)
				bar2.rotation.z = -0.6


# ------------------------------------------------------------------ apply buckets

func apply(w: Dictionary, instant := false) -> void:
	if w.get("trucks") != _state.get("trucks"):
		_set_trucks(int(w["trucks"]))
	if w.get("litter") != _state.get("litter") or w.get("sweeper") != _state.get("sweeper"):
		_set_litter(int(w["litter"]), bool(w["sweeper"]))
	if w.get("build_stage") != _state.get("build_stage"):
		_set_plot(int(w["build_stage"]))
	if w.get("shops") != _state.get("shops"):
		_set_shops(int(w["shops"]))
	if w.get("crowd") != _state.get("crowd"):
		_set_crowd(int(w["crowd"]))
	_state = w.duplicate()


func _process(delta: float) -> void:
	for t in _trucks:
		var n: Node3D = t["node"]
		var dir := 1.0 if t["lane"] == 1 else -1.0
		n.position.x += dir * float(t["speed"]) * delta
		if n.position.x > 95.0:
			n.position.x = -95.0
		elif n.position.x < -95.0:
			n.position.x = 95.0
	if _sweeper:
		_sweep_x += delta * 2.2
		if _sweep_x > 60.0:
			_sweep_x = -60.0
		_sweeper.position = Vector3(_sweep_x, 0.13, 31.0)
		_sweeper.rotation.y = PI / 2
