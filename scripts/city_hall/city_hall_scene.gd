extends Node3D
## City Hall showcase: the Blender-built City Hall (assets/city_hall/city_hall.glb), walkable inside
## and out, with its five growth tiers.
##   P / 1-5   cycle or pick the tier      N   day / night      Esc   free the mouse
## The model's node names carry what the game needs (see blender/city_hall/build_city_hall.py):
## __col__ gets trimesh collision, __colonly__ is an invisible collider, door__<id>__<L|R> leaves
## slide open when someone comes near (__sw<N|S|E|W> leaves swing instead), light__... empties become
## lamps, and group nodes T1 / T345 / T12345... name the tiers they show in.

const MODEL := "res://assets/city_hall/city_hall.glb"
const DOOR_RANGE := 3.2

var stage := 3
var night := false
var player: Player
var groups := {}            # "T345" -> Node3D
var doors := {}             # id -> {"leaves": [[node, closed_pos, open_offset]], "center": Vector3, "t": float, "grp": Node3D}
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var _night_shaders: Array[ShaderMaterial] = []
var lamps: Array[Light3D] = []
var _hud: CityHallHud
var _shot := ""
var _shot_cam := []
var _shot_wait := 0
var _shots := []            # review renders: [[out, x, y, z, yaw, pitch, stage, night], ...]
var _night_t := 0.0
var people: CityHallPeople
var _lineup := false
var showcase := true        # P / 1-5 / N keys (off in the game level)


func _ready() -> void:
	_setup_input()
	_parse_args()
	_setup_world()
	var model: Node3D = load(MODEL).instantiate()
	add_child(model)
	_process_model(model)
	player = Player.new()
	add_child(player)
	var spawn := model.find_child("marker__spawn", true, false) as Node3D
	player.global_position = spawn.global_position if spawn else Vector3(0, 0.2, 30)
	player.yaw = 0.0
	_hud = CityHallHud.new()
	add_child(_hud)
	set_stage(stage)
	_apply_time(true)
	# people last: the hall works even if a character fails to load
	people = CityHallPeople.new()
	add_child(people)
	people.setup(model, player, player.cam, _lineup)
	set_stage(stage)
	if "--check-routes" in OS.get_cmdline_user_args():
		people.check_routes()
	if _shot == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		player.controls_enabled = false
		if _shot_cam.size() >= 5:
			player.global_position = Vector3(_shot_cam[0], _shot_cam[1], _shot_cam[2])
			player.yaw = deg_to_rad(_shot_cam[3])
			player.pitch = deg_to_rad(_shot_cam[4])
			player.set_physics_process(false)


func _setup_input() -> void:
	for b in [["move_forward", [KEY_W, KEY_UP]], ["move_back", [KEY_S, KEY_DOWN]], ["move_left", [KEY_A, KEY_LEFT]],
			["move_right", [KEY_D, KEY_RIGHT]], ["jump", [KEY_SPACE]], ["sprint", [KEY_SHIFT]]]:
		if InputMap.has_action(b[0]):
			continue
		InputMap.add_action(b[0])
		for k in b[1]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(b[0], ev)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stage="):
			stage = clampi(a.substr(8).to_int(), 1, 5)
		elif a == "--lineup":
			_lineup = true
		elif a == "--night":
			night = true
		elif a.begins_with("--ch-shot="):
			_shot = a.substr(10)
		elif a.begins_with("--ch-shots="):
			# one render per line: out.png x y z yaw pitch stage night(0|1)
			for line in FileAccess.get_file_as_string(a.substr(11)).split("\n", false):
				_shots.append(line.split(" ", false))
			_shot = "list"
		elif a.begins_with("--cam="):
			for v in a.substr(6).split(","):
				_shot_cam.append(v.to_float())


# ------------------------------------------------------------------ world

func _setup_world() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/toon_sky.gdshader")
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.5
	env.ambient_light_color = Color(1.0, 0.9, 0.78)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 7.0
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.0
	env.ssao_power = 1.5
	env.ssao_light_affect = 0.15
	env.ssil_enabled = true
	env.ssil_intensity = 0.8
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.15
	env.sdfgi_energy = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.04
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 70.0
	env.fog_depth_end = 240.0
	env.fog_density = 0.3
	env.fog_sky_affect = 0.12
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.8
	sun.light_angular_distance = 1.2
	add_child(sun)


func _apply_time(instant := false) -> void:
	var target := 1.0 if night else 0.0
	if instant:
		_night_t = target
		_set_night_amount(target)
	else:
		var tw := create_tween()
		tw.tween_method(_set_night_amount, _night_t, target, 1.6).set_trans(Tween.TRANS_SINE)
	if _hud:
		_hud.set_night(night)


func _set_night_amount(t: float) -> void:
	_night_t = t
	# warm late-afternoon sun from the south-west under a clean cartoon sky with puffy clouds
	var day_rot := Vector3(deg_to_rad(-34), deg_to_rad(-62), 0)
	var night_rot := Vector3(deg_to_rad(-48), deg_to_rad(150), 0)
	sun.rotation = day_rot.lerp(night_rot, t)
	sun.light_color = Color(1.0, 0.89, 0.74).lerp(Color(0.62, 0.72, 1.0), t)
	sun.light_energy = lerpf(1.75, 0.14, t)
	sky_mat.set_shader_parameter("night", t)
	sky_mat.set_shader_parameter("energy", lerpf(1.0, 0.6, t))
	env.ambient_light_energy = lerpf(0.75, 0.35, t)
	env.tonemap_exposure = lerpf(0.95, 1.25, t)
	env.fog_light_color = Color(0.84, 0.89, 0.96).lerp(Color(0.05, 0.06, 0.1), t)
	for sm in _night_shaders:
		sm.set_shader_parameter("night", t)
	for l in lamps:
		l.light_energy = l.get_meta("e") * lerpf(l.get_meta("day"), 1.0, t)
	for m in _glow_mats:
		m.emission_energy_multiplier = m.get_meta("e") * lerpf(0.6, 1.0, t)


# ------------------------------------------------------------------ model processing

var _glow_mats: Array[StandardMaterial3D] = []
var _mat_cache := {}


func _process_model(model: Node3D) -> void:
	var rx := RegEx.create_from_string("^T[1-5]+$")
	for g in model.find_children("T*", "Node3D", true, false):
		if rx.search(str(g.name)):
			groups[str(g.name)] = g
	var nodes := model.find_children("*", "", true, false)
	for n in nodes:
		var nm := str(n.name)
		if n is MeshInstance3D:
			_fix_materials(n)
			if nm.begins_with("door__"):
				_add_collider(n)
				_register_door(n)
			elif nm.contains("__colonly"):
				_add_collider(n)
				n.visible = false
			elif nm.contains("__col__"):
				_add_collider(n)
			else:
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		elif nm.begins_with("light__"):
			_make_light(n)
	for id in doors:
		var d: Dictionary = doors[id]
		var c := Vector3.ZERO
		for leaf in d["leaves"]:
			c += leaf[1]
		d["center"] = c / d["leaves"].size()
		for leaf in d["leaves"]:
			var mi: MeshInstance3D = leaf[0]
			var ab := mi.get_aabb()
			var lc: Vector3 = leaf[1]
			var along_x := ab.size.x > ab.size.z
			var dir := Vector3(signf(lc.x - d["center"].x), 0, 0) if along_x else Vector3(0, 0, signf(lc.z - d["center"].z))
			leaf[2] = dir * (ab.size.x if along_x else ab.size.z) * 0.92
			var nm := str(mi.name)
			var sw := nm.find("__sw")
			if sw >= 0:
				# swing leaf: hinge on the outer edge, open 85 degrees toward the named side
				var side := nm.substr(sw + 4, 1)
				var hinge := Vector3(ab.end.x if dir.x > 0 else ab.position.x, 0, lc.z) if along_x \
					else Vector3(lc.x, 0, ab.end.z if dir.z > 0 else ab.position.z)
				var tz := {"N": -1.0, "S": 1.0}.get(side, 0.0) as float
				var tx := {"E": 1.0, "W": -1.0}.get(side, 0.0) as float
				var inward := -dir.x if along_x else -dir.z      # from hinge toward the leaf
				var ang := (-tz * inward if along_x else tx * inward) * deg_to_rad(85.0)
				leaf.append(hinge)
				leaf.append(ang)


func _add_collider(mi: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	body.add_child(cs)
	mi.add_child(body)


func _register_door(mi: MeshInstance3D) -> void:
	var parts := str(mi.name).split("__")
	var id := parts[1]
	if not doors.has(id):
		doors[id] = {"leaves": [], "t": 0.0, "grp": mi.get_parent()}
	var center := mi.get_aabb().get_center()
	doors[id]["leaves"].append([mi, center, Vector3.ZERO])


func _make_light(n: Node3D) -> void:
	# light__kind__energy__range__color__sh|ns__i
	var p := str(n.name).split("__")
	var kind := p[1]
	var e := p[2].replace("p", ".").to_float()
	var r := p[3].replace("p", ".").to_float()
	var col := Color("#" + p[4])
	var l: Light3D
	if kind == "omni":
		var o := OmniLight3D.new()
		o.omni_range = r
		o.omni_attenuation = 1.2
		l = o
	else:
		var s := SpotLight3D.new()
		s.spot_range = r
		s.spot_angle = 42.0 if kind == "spot" else 28.0
		s.spot_angle_attenuation = 1.4
		s.rotation = Vector3(-PI / 2, 0, 0) if kind == "spot" else Vector3(PI / 2, 0, 0)
		l = s
	l.light_color = col
	l.shadow_enabled = p[5] == "sh"
	l.light_specular = 0.4
	l.set_meta("e", e)
	# indoor lamps stay on by day at a reduced level; outdoor ones only shine at night
	var gp := n.global_position
	var court := gp.z < -24.4 and gp.z > -38.0 and absf(gp.x) < 15.0
	var outdoor := kind == "spot_up" or gp.z > 3.4 or absf(gp.x) > 31.0 or court
	l.set_meta("day", 0.0 if outdoor else 0.9)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
	n.add_child(l)
	lamps.append(l)


func _fix_materials(mi: MeshInstance3D) -> void:
	var mesh := mi.mesh
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		if m == null:
			continue
		var key := m.resource_name
		if not _mat_cache.has(key):
			_mat_cache[key] = _restyle(m)
		mesh.surface_set_material(i, _mat_cache[key])


func _restyle(m: Material) -> Material:
	var sm := m as StandardMaterial3D
	if sm == null:
		return m
	var name := sm.resource_name
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match name:
		"glass":
			var g := ShaderMaterial.new()
			g.shader = load("res://shaders/toon_glass.gdshader")
			return g
		"win_house":
			var w := ShaderMaterial.new()
			w.shader = load("res://shaders/toon_window.gdshader")
			_night_shaders.append(w)
			return w
		"glass_frosted":
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color = Color(0.94, 0.96, 0.95, 0.7)
		"water":
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color = Color(0.2, 0.36, 0.4, 0.9)
			sm.roughness = 0.02
			sm.metallic = 0.4
			sm.metallic_specular = 1.0
		"jet":
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color = Color(0.92, 0.97, 1.0, 0.45)
			sm.emission_enabled = true
			sm.emission = Color(0.8, 0.9, 1.0)
			sm.emission_energy_multiplier = 0.3
		"light_warm", "light_soft", "screen", "screen_num", "clock_face":
			sm.emission_enabled = true
			var e := {"light_warm": 4.0, "light_soft": 1.5, "screen": 1.1, "screen_num": 3.0, "clock_face": 0.8}[name] as float
			if name.begins_with("light"):
				sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				sm.albedo_color = Color(1.0, 0.93, 0.8)
			sm.set_meta("e", e)
			sm.emission_energy_multiplier = e
			_glow_mats.append(sm)
		"displays":
			sm.cull_mode = BaseMaterial3D.CULL_DISABLED
			sm.emission_enabled = true
			sm.emission_texture = sm.albedo_texture
			sm.emission = Color(1, 1, 1)
			sm.set_meta("e", 0.35)
			sm.emission_energy_multiplier = 0.35
			_glow_mats.append(sm)
		_:
			if name.begins_with("leaf") or name in ["grass", "hedge", "lavender", "flower_white", "flower_cream"]:
				sm.roughness = 1.0
				sm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				sm.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	return sm


# ------------------------------------------------------------------ stages, doors, input

func set_stage(s: int) -> void:
	stage = s
	var key := str(s)
	for gname in groups:
		var g: Node3D = groups[gname]
		var on: bool = str(gname).substr(1).contains(key)
		g.visible = on
		g.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if people:
		# the hall is staffed once it is built (tiers 3-5)
		var on := s >= 3 or _lineup
		people.visible = on
		people.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if _hud:
		_hud.set_stage(s)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not showcase:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_P:
				set_stage(stage % 5 + 1)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				set_stage(event.keycode - KEY_0)
			KEY_N:
				night = not night
				_apply_time()
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and _shot == "" and _may_capture():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _hud:
		_hud.set_free(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED)


func _may_capture() -> bool:
	return true


func _physics_process(delta: float) -> void:
	var pp := player.global_position + Vector3(0, 1.0, 0)
	var others: Array = people.door_openers() if people and people.visible else []
	for id in doors:
		var d: Dictionary = doors[id]
		var grp: Node3D = d["grp"]
		if not grp.visible:
			continue
		var c: Vector3 = d["center"]
		var near := absf(pp.y - c.y) < 2.5 and Vector2(pp.x - c.x, pp.z - c.z).length() < DOOR_RANGE
		for o: Vector3 in others:
			if not near and absf(o.y + 1.0 - c.y) < 2.5 and Vector2(o.x - c.x, o.z - c.z).length() < 2.2:
				near = true
		var t: float = move_toward(d["t"], 1.0 if near else 0.0, delta * 1.6)
		if t != d["t"]:
			d["t"] = t
			var e := t * t * (3.0 - 2.0 * t)
			for leaf in d["leaves"]:
				var mi: MeshInstance3D = leaf[0]
				if leaf.size() > 3:
					var b := Basis(Vector3.UP, leaf[4] * e)
					var h: Vector3 = leaf[3]
					mi.transform = Transform3D(b, h - b * h)
				else:
					mi.position = leaf[2] * e


func _process(_delta: float) -> void:
	if _shot == "":
		return
	_shot_wait += 1
	if _shots.is_empty():
		if _shot_wait == 90:
			get_viewport().get_texture().get_image().save_png(_shot)
			get_tree().quit()
		return
	var first := 100
	var per := 70
	var k := _shot_wait - 1
	if k == 0 or (k >= first and (k - first) % per == 0):
		var i := 0 if k == 0 else (k - first) / per + 1
		if i > 0:
			get_viewport().get_texture().get_image().save_png(_shots[i - 1][0])
		if i >= _shots.size():
			get_tree().quit()
			return
		var sh: Array = _shots[i]
		set_stage(int(sh[6]))
		night = sh[7] == "1"
		_apply_time(true)
		player.global_position = Vector3(float(sh[1]), float(sh[2]), float(sh[3]))
		player.yaw = deg_to_rad(float(sh[4]))
		player.pitch = deg_to_rad(float(sh[5]))
		player.set_physics_process(false)
