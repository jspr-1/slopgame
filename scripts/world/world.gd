class_name World
extends Node3D
## Builds the village out of primitive shapes and shows everything that moves:
## villagers, trucks, other mayors, the sun and the moon.

const WALLS := [Color("f6d9c8"), Color("cfe3f7"), Color("f7e6b0"), Color("d6efcf"), Color("f3c8d6"), Color("e2d8f5")]
const ROOFS := [Color("e2645a"), Color("4f7fc4"), Color("ec9a4a"), Color("4f9e8c"), Color("8a6fc9")]
const GRASS := Color("86c95f")
const ASPHALT := Color("5d6476")
const SIDEWALK := Color("dfe1e8")
const DIRT := Color("c9a479")
const CAMPAIGN_RED := Color("d9534f")
const CAMPAIGN_BLUE := Color("3d6bb3")
const FOLIAGE := [Color("5cb85c"), Color("78c35f"), Color("47a37f"), Color("8fcf5a")]
const GOOD_COLORS := {"vegetables": Color("5fbf4f"), "milk": Color("eef3ff"), "bread": Color("e0a85a"), "household": Color("9a7fe0")}
const RETAIL := ["vegetables", "milk", "bread", "household"]

var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var lamps: Array[OmniLight3D] = []
var lamp_mat: StandardMaterial3D
var window_mat: StandardMaterial3D
var interactables: Array = []      # {pos, radius, kind, id, text}
var npc_root: Node3D
var truck_root: Node3D
var remote_root: Node3D
var npc_views := {}
var truck_views := {}
var remote_views := {}
var shelf_items := {}              # good -> Array[MeshInstance3D]
var crate_nodes: Array = []
var lot_nodes := {}                # lot id -> {node, kind, progress}
var clouds: Array = []
var cloud_mat: StandardMaterial3D
var hour := 7.0
var _sky_timer := 0.0
var infra_view: InfraView
var plant_views := {}              # lot id -> PlantView
var life: LifeView
var politics_view: PoliticsView
var build_view: BuildView
var _builder_tier := 0
var entrances: EntranceView


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Props.clear()
	window_mat = StandardMaterial3D.new()
	window_mat.albedo_color = Color("9fc2d0")
	window_mat.roughness = 0.08
	window_mat.metallic = 0.3
	window_mat.metallic_specular = 0.9
	window_mat.emission_enabled = true
	window_mat.emission = Color(1.0, 0.82, 0.5)
	window_mat.emission_energy_multiplier = 0.0
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color("fbfbff")
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.86, 0.6)
	lamp_mat.emission_energy_multiplier = 0.0
	entrances = EntranceView.new(self)
	add_child(entrances)
	_make_environment()
	_make_ground()
	_make_roads()
	_make_office()
	_make_store()
	_make_warehouse()
	_make_farm()
	for i in Layout.HOUSES.size():
		_make_house(Layout.HOUSES[i], i)
	for id in ["store", "warehouse", "farm", Builder.ID]:
		entrances.set_place(id, id)
	for h in Layout.HOUSES:
		entrances.set_place(h["id"], "house")
	_make_park()
	_make_lamps()
	_make_trees()
	_make_street_details()
	_make_hills()
	_make_clouds()
	_make_bounds()
	npc_root = Node3D.new()
	npc_root.name = "Villagers"
	add_child(npc_root)
	truck_root = Node3D.new()
	truck_root.name = "Trucks"
	add_child(truck_root)
	remote_root = Node3D.new()
	remote_root.name = "Mayors"
	add_child(remote_root)
	for l in Layout.LOTS:
		_set_lot_visual(l, "", 0.0)
	infra_view = InfraView.new(self)
	add_child(infra_view)
	life = LifeView.new(self)
	add_child(life)
	build_view = BuildView.new(self)
	add_child(build_view)
	politics_view = PoliticsView.new(self)
	add_child(politics_view)
	set_time(7.0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--audit-props"):   # --audit-props[=SECONDS]
			var wait := arg.get_slice("=", 1).to_float() if "=" in arg else 4.0
			get_tree().create_timer(wait, true, false, true).timeout.connect(_audit_props)


## Debug: turn every street decoration on, then list any two props that stand in each other.
func _audit_props() -> void:
	for p in Layout.PARCELS:
		for u in Infra.UTILS:
			infra_view._set_decor(p["id"], u, true)
	var hits := Props.overlaps()
	print("PROPS %d footprints, %d overlaps" % [Props.count(), hits.size()])
	for h in hits:
		print("PROPS overlap: ", h)


# ---------------------------------------------------------------- helpers

func _g(def: Dictionary, local: Vector3) -> Vector3:
	return Layout.to3(def["pos"]) + Basis(Vector3.UP, def["rot"]) * local


func _add_interact(pos: Vector3, kind: String, id: String, text: String, radius := 2.6) -> Dictionary:
	var it := {"pos": pos, "radius": radius, "kind": kind, "id": id, "text": text}
	interactables.append(it)
	return it


func _remove_interact(id: String) -> void:
	interactables = interactables.filter(func(i): return i["id"] != id)


# ---------------------------------------------------------------- environment / day-night

func _make_environment() -> void:
	var q := Gfx.get_level()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_curve = 0.1
	sky_mat.ground_curve = 0.04
	sky_mat.sun_angle_max = 24.0
	sky_mat.sun_curve = 0.08
	sky_mat.energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if q >= 2 else Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(1.0, 0.97, 0.93)
	env.ambient_light_sky_contribution = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# soft, film-like response: bright pastels without clipping
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.tonemap_exposure = 1.0
	# ambient occlusion grounds every bevel, corner and prop (the "clay render" look)
	env.ssao_enabled = q >= 1
	env.ssao_radius = 1.1
	env.ssao_intensity = 3.0
	env.ssao_power = 1.6
	env.ssao_detail = 0.7
	env.ssao_horizon = 0.06
	env.ssao_light_affect = 0.2
	env.ssao_ao_channel_affect = 0.0
	# bounced light softens shadowed sides with the colour of what's next to them
	env.ssil_enabled = q >= 2
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.7
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_density = 0.0011
	env.fog_aerial_perspective = 0.4
	env.fog_sky_affect = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6 if q >= 1 else 1.0
	# a wide sun gives soft contact-hardening shadows on high quality
	sun.light_angular_distance = 0.9 if q >= 2 else 0.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 140.0 if q >= 2 else 90.0
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.45
	sun.directional_shadow_blend_splits = q >= 2
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	add_child(sun)
	var vp := get_viewport()
	if vp:
		vp.msaa_3d = Viewport.MSAA_4X if q >= 2 else (Viewport.MSAA_2X if q >= 1 else Viewport.MSAA_DISABLED)
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa = false
		vp.mesh_lod_threshold = 1.0 if q >= 2 else 2.0
	RenderingServer.directional_shadow_atlas_set_size(4096 if q >= 1 else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if q >= 2 else (RenderingServer.SHADOW_QUALITY_SOFT_LOW if q >= 1 else RenderingServer.SHADOW_QUALITY_HARD))
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if q >= 2 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50, 300)


func set_time(h: float) -> void:
	hour = h
	var elev := sin((h - 6.0) / 12.0 * PI)              # 1 at noon, -1 at midnight
	var light_f := smoothstep(-0.12, 0.3, elev)          # 0 night .. 1 day
	var dusk := clampf(1.0 - absf(elev) / 0.35, 0.0, 1.0) # strongest at sunrise/sunset
	if h >= 6.0 and h <= 18.0:
		var deg := (h - 6.0) / 12.0 * 180.0
		sun.rotation = Vector3(-deg_to_rad(clampf(deg, 4.0, 176.0)), deg_to_rad(-35.0), 0.0)
		var warm := Color(1.0, 0.7, 0.5).lerp(Color(1.0, 0.96, 0.9), smoothstep(0.0, 0.45, elev))
		sun.light_color = warm
		sun.light_energy = 2.5 * smoothstep(0.0, 0.12, elev) + 0.05
	else:
		var nt := fposmod(h - 18.0, 24.0) / 12.0
		var deg2 := nt * 180.0
		sun.rotation = Vector3(-deg_to_rad(clampf(deg2, 20.0, 160.0)), deg_to_rad(-35.0), 0.0)
		sun.light_color = Color(0.62, 0.72, 1.0)
		sun.light_energy = 0.24 * smoothstep(0.0, 0.25, -elev)
	var lamp_on := 1.0 - light_f
	for l in lamps:
		l.light_energy = lamp_on * 2.2
		l.visible = lamp_on > 0.05
	lamp_mat.emission_energy_multiplier = lamp_on * 4.0
	window_mat.emission_energy_multiplier = lamp_on * 1.6
	Kit.material(Kit.WINDOW).emission_energy_multiplier = lamp_on * 2.2
	Kit.material(Kit.GLOW).emission_energy_multiplier = lamp_on * 5.0
	Models.set_text_glow(lamp_on * 3.0)
	env.ambient_light_energy = lerpf(0.4, 0.7, light_f)
	if cloud_mat:
		cloud_mat.emission_energy_multiplier = 0.35 * light_f
		cloud_mat.albedo_color = Color(0.35, 0.4, 0.55).lerp(Color.WHITE, light_f)
	if _sky_timer <= 0.0:
		_sky_timer = 0.2
		var day_top := Color("7fa9d8")
		var day_hor := Color("dce7ee")
		var night_top := Color("10183a")
		var night_hor := Color("34416e")
		var sunset := Color("f2b08a")
		var top := night_top.lerp(day_top, light_f)
		var hor := night_hor.lerp(day_hor, light_f).lerp(sunset, dusk * 0.65)
		sky_mat.sky_top_color = top
		sky_mat.sky_horizon_color = hor
		sky_mat.ground_horizon_color = hor
		sky_mat.ground_bottom_color = Color("8fa68a").lerp(night_top, 1.0 - light_f)
		env.fog_light_color = hor
		env.background_energy_multiplier = lerpf(0.7, 1.0, light_f)
		sky_mat.sun_angle_max = 24.0
		sky_mat.sky_energy_multiplier = lerpf(0.8, 1.0, light_f)


func _process(delta: float) -> void:
	_sky_timer -= delta
	var k := 1.0 - exp(-10.0 * delta)
	for v in npc_views.values():
		_animate_walker(v, delta, k)
	for v in remote_views.values():
		_animate_walker(v, delta, 1.0 - exp(-14.0 * delta))
	for v in truck_views.values():
		var n: Node3D = v["node"]
		var t: Vector3 = v["target"]
		if n is CargoVehicle:
			var cv := n as CargoVehicle
			var p := t if n.position.distance_to(t) > 20.0 else n.position.lerp(t, k)
			var ty: float = v.get("tyaw", v["yaw"])
			v["ty"] = lerp_angle(v.get("ty", ty), ty, k)
			cv.follow(p, lerp_angle(n.rotation.y, v["yaw"], k), v["ty"])
			continue
		n.position = t if n.position.distance_to(t) > 20.0 else n.position.lerp(t, k)
		n.rotation.y = lerp_angle(n.rotation.y, v["yaw"], k)
	for c in clouds:
		var cn: Node3D = c
		cn.position.x += delta * 1.2
		if cn.position.x > 260.0:
			cn.position.x = -300.0


func _animate_walker(v: Dictionary, delta: float, k: float) -> void:
	var n: Node3D = v["node"]
	var t: Vector3 = v["target"]
	var before := n.position
	if before.distance_to(t) > 10.0:
		n.position = t
	else:
		n.position = before.lerp(t, k)
	n.rotation.y = lerp_angle(n.rotation.y, v["yaw"], k)
	var spd := (n.position - before).length() / maxf(delta, 0.0001)
	var body: Node3D = v["body"]
	if spd > 0.25:
		v["phase"] = v["phase"] + delta * clampf(spd * 5.0, 5.0, 14.0)
		body.position.y = absf(sin(v["phase"])) * 0.09
		body.rotation.z = sin(v["phase"]) * 0.06
	else:
		body.position.y = lerpf(body.position.y, 0.0, k)
		body.rotation.z = lerpf(body.rotation.z, 0.0, k)


# ---------------------------------------------------------------- ground and roads

func _make_ground() -> void:
	var g := StaticBody3D.new()
	g.name = "Ground"
	add_child(g)
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/grass.gdshader")
	var mi := Build.put(g, pm, Vector3.ZERO, sm)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Build.add_box_shape(g, Vector3(900, 2, 900), Vector3(0, -1, 0))


func _make_roads() -> void:
	var root := Node3D.new()
	root.name = "Roads"
	add_child(root)
	var k := Kit.new()
	var tx: Vector2 = Layout.TOWN_ROAD_X
	var line := Color("efe9d2")
	# Main Street: country road (west), paved town street, highway (east)
	_road_x(k, -120.0, tx.x, 0.0, 5.0, Color("c7ab84"), false)
	_road_x(k, tx.x, tx.y, 0.0, 7.0, Models.ASPHALT, true)
	_road_x(k, tx.y, 140.0, 0.0, 7.0, Models.ASPHALT.darkened(0.04), true)
	# cross streets with crosswalks
	for x in [-30.0, 30.0]:
		k.box(Vector3(7, 0.04, 80), Vector3(x, 0.02, 0), Models.ASPHALT, Kit.MATTE, 0.0)
		for side in [-1.0, 1.0]:
			for seg in [[-40.0, -5.7], [5.7, 40.0]]:
				_sidewalk(k, Vector3(x + side * 4.6, 0, (seg[0] + seg[1]) / 2.0), seg[1] - seg[0], true, side)
		for z in range(-38, 39, 5):
			if absf(z) > 8:
				k.box(Vector3(0.15, 0.02, 2.2), Vector3(x, 0.045, z), line, Kit.MATTE, 0.005)
		for zc in [-7.0, 7.0]:
			for i in 6:
				k.box(Vector3(0.5, 0.02, 2.4), Vector3(x - 2.75 + i * 1.1, 0.045, zc), Color("f1f0ea"), Kit.MATTE, 0.008)
		for xc in [-7.0, 7.0]:
			for i in 6:
				k.box(Vector3(2.4, 0.02, 0.5), Vector3(x + xc, 0.045, -2.75 + i * 1.1), Color("f1f0ea"), Kit.MATTE, 0.008)
		# junction stop lines
		for zs in [-8.6, 8.6]:
			k.box(Vector3(3.2, 0.02, 0.3), Vector3(x + (1.7 if zs < 0 else -1.7), 0.045, zs), line, Kit.MATTE, 0.005)
	# sidewalks for paved Main Street, broken at junctions
	for side in [-1.0, 1.0]:
		var cuts := [tx.x, -35.7, -24.3, 35.7, 24.3, tx.y]
		cuts.sort()
		for i in range(0, cuts.size(), 2):
			var a2: float = cuts[i]
			var b2: float = cuts[i + 1]
			_sidewalk(k, Vector3((a2 + b2) / 2, 0, side * 4.6), b2 - a2, false, side)
	for mi in k.commit(root, "Streets"):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A strip of road along X with soft edges and dashed centre line.
func _road_x(k: Kit, x0: float, x1: float, z: float, width: float, color: Color, lines: bool) -> void:
	k.box(Vector3(x1 - x0, 0.04, width), Vector3((x0 + x1) / 2, 0.02, z), color, Kit.MATTE, 0.0)
	if lines:
		var x := x0 + 2.0
		while x < x1 - 1.0:
			if absf(x - 30.0) > 9.0 and absf(x + 30.0) > 9.0:
				k.box(Vector3(2.2, 0.02, 0.15), Vector3(x, 0.045, z), Color("efe9d2"), Kit.MATTE, 0.005)
			x += 5.0
		# solid edge lines
		for s in [-1.0, 1.0]:
			k.box(Vector3(x1 - x0, 0.015, 0.1), Vector3((x0 + x1) / 2, 0.042, z + s * (width / 2 - 0.35)), Color("e4e0d0"), Kit.MATTE, 0.0)


## A sidewalk strip: kerb on the road side and paving slabs with fine joints.
## along_z: the strip runs along Z (cross streets), otherwise along X. side: which side of the road.
func _sidewalk(k: Kit, c: Vector3, length: float, along_z: bool, side: float) -> void:
	var kerb := Color("c4c3bf")
	var slab_a := Color("dcdbd6")
	var slab_b := Color("d3d2cc")
	var width := 2.2
	if along_z:
		k.push(c, PI / 2)
	else:
		k.push(c)
	var road_side := -side
	# in the pushed frame the strip runs along X; the road is toward road_side * Z
	k.box(Vector3(length, 0.16, 0.22), Vector3(0, 0.08, road_side * (width / 2 - 0.11)), kerb, Kit.MATTE, 0.03)
	var n := maxi(1, int(round(length / 1.6)))
	var sl := length / n
	for i in n:
		for j in 2:
			var zz: float = road_side * (0.39 - j * 0.97)
			var col := slab_a if (i + j) % 3 != 0 else slab_b
			k.box(Vector3(sl - 0.03, 0.12, 0.95), Vector3(-length / 2 + sl * (i + 0.5), 0.06, zz), col, Kit.MATTE, 0.012)
	k.pop()


# ---------------------------------------------------------------- buildings

func _make_office() -> void:
	var d: Dictionary = Layout.OFFICE
	var s: Vector3 = d["size"]
	var b := Build.body_at(self, d["pos"], d["rot"], "TownHall")
	var front := s.z / 2
	var k := Kit.new()
	Models.town_hall(k, b, s)
	k.commit(b, "TownHall")
	Models.text(b, "TOWN HALL", Vector3(0, 5.65, front + 1.0), 0.44, Color("f4f1ea"), false, 0.04, 0.0, 4.4)
	# the hall: rug from the door, plants
	Build.box(b, Vector3(3.4, 0.03, 12.5), Vector3(0, 0.06, 3.4), Color("c64f4f"), false, Vector3.ZERO, false)
	for x in [-s.x / 2 + 1.0, s.x / 2 - 1.0]:
		Build.put(b, Build.cyl_mesh(0.35, 0.28, 0.6), Vector3(x, 0.3, front - 1.2), Build.mat(Color("d9774f")))
		Build.put(b, Build.sphere_mesh(0.6, 1.0), Vector3(x, 1.05, front - 1.2), Build.mat(FOLIAGE[0]))
	# offices along the back: Economy, the mayor, Infrastructure. Citizens on the left.
	var bz := -s.z / 2 + 0.4
	var fz := -3.6
	_partition(b, Vector2(-9.6, fz), Vector2(-7.4, fz))
	_partition(b, Vector2(-5.8, fz), Vector2(-0.8, fz))
	_partition(b, Vector2(0.8, fz), Vector2(5.8, fz))
	_partition(b, Vector2(7.4, fz), Vector2(9.6, fz))
	_partition(b, Vector2(-3.6, bz), Vector2(-3.6, fz))
	_partition(b, Vector2(3.6, bz), Vector2(3.6, fz))
	_partition(b, Vector2(-9.6, -1.6), Vector2(-5.0, -1.6))
	_partition(b, Vector2(-5.0, -1.6), Vector2(-5.0, 0.4))
	_partition(b, Vector2(-5.0, 2.1), Vector2(-5.0, 4.0))
	_partition(b, Vector2(-9.6, 4.0), Vector2(-5.0, 4.0))
	_advisor_office(b, d, "econ", Vector3(-6.6, 0, -7.4), 0.0, Vector3(-6.6, 0, fz))
	_advisor_office(b, d, "infra", Vector3(6.6, 0, -7.4), 0.0, Vector3(6.6, 0, fz))
	_advisor_office(b, d, "people", Vector3(-8.2, 0, 1.2), PI / 2, Vector3(-5.0, 0, 1.25))
	_campaign_office(b, d)
	# the mayor's office: desk, laptop, chair, flag
	var mz := -7.4
	Build.box(b, Vector3(2.6, 0.85, 1.1), Vector3(0, 0.425, mz), Color("8a5a3c"), true)
	Build.box(b, Vector3(0.75, 0.04, 0.5), Vector3(0, 0.87, mz + 0.15), Color("2a3450"), false, Vector3.ZERO, false)
	Build.box(b, Vector3(0.75, 0.48, 0.03), Vector3(0, 1.1, mz - 0.1), Color("2a3450"), false, Vector3(-0.25, 0, 0), false)
	Build.put(b, Build.box_mesh(Vector3(0.68, 0.42, 0.01)), Vector3(0, 1.1, mz - 0.08), Build.mat(Color("6fc2ff"), 0.3, 2.2), Vector3(-0.25, 0, 0), false)
	Build.box(b, Vector3(0.7, 1.1, 0.7), Vector3(0, 0.55, mz - 1.3), Color("3b4a7a"))
	Build.put(b, Build.cyl_mesh(0.03, 0.03, 2.2), Vector3(2.6, 1.1, bz + 0.4), Build.mat(Color("c9ccd6"), 0.4))
	Build.box(b, Vector3(0.9, 0.6, 0.03), Vector3(3.05, 1.9, bz + 0.4), Color("3fa3e0"), false)
	_door_sign(b, "MAYOR", Vector3(0, 0, fz), 0.0, 1.6, Color("2c4a8a"))
	_add_interact(_g(d, Vector3(0, 1.0, mz + 1.2)), "laptop", "office", "Laptop", 1.9)
	for z in [-5.0, 4.0]:
		var light := OmniLight3D.new()
		light.position = Vector3(0, s.y - 1.2, z)
		light.omni_range = 11.0
		light.light_energy = 1.1
		light.light_color = Color(1.0, 0.95, 0.85)
		b.add_child(light)
	# the paper box outside
	var px := Vector3(-3.6, 0, front + 2.6)   # by the entrance, clear of the street-corner utilities
	Build.box(b, Vector3(0.7, 1.1, 0.5), px + Vector3(0, 0.55, 0), Color("2f6fb0"), true)
	Build.box(b, Vector3(0.6, 0.3, 0.06), px + Vector3(0, 0.85, 0.26), Color("f6f1e4"), false, Vector3.ZERO, false)
	Build.label(b, "NEWS", Vector3(px.x, 0.45, px.z + 0.256), 64, Color.WHITE, Color(0, 0, 0, 0), Vector3.ZERO, Vector2(0.55, 0.2))
	_add_interact(_g(d, px + Vector3(0, 1.0, 0.6)), "paper", "paperbox", "The Village Times", 1.8)
	var o3 := Layout.to3(d["pos"])
	Props.add_at("town hall", o3, d["rot"], Vector3.ZERO, Vector3(s.x, s.y, s.z))
	Props.add_at("town hall portal", o3, d["rot"], Vector3(0, 0, front + 0.5), Vector3(5.0, 6.0, 1.0))
	for x in [-6.2, 6.2]:
		Props.add_at("planter", o3, d["rot"], Vector3(x, 0, front + 2.2), Vector3(1.4, 2.6, 1.4))
	for i in 3:
		Props.add_at("flagpole", o3, d["rot"], Vector3(5.2 + i * 1.6, 0, front + 3.6), Vector3(0.2, 9.0, 0.2))
	Props.add_at("news box", o3, d["rot"], px, Vector3(0.7, 1.1, 0.5))


## The name board over an office door: a wooden header across the gap at rail height, with the
## board standing on it, facing the hall. `at` is the middle of the door gap on the floor.
func _door_sign(b: StaticBody3D, txt: String, at: Vector3, yaw: float, gap: float, col: Color) -> void:
	var basis := Basis(Vector3.UP, yaw)
	Build.box(b, Vector3(gap + 0.1, 0.08, 0.2), at + Vector3(0, 2.74, 0), Color("a8774f"), false, Vector3(0, yaw, 0), false)
	Build.sign(b, txt, at + Vector3(0, 2.96, 0) + basis * Vector3(0, 0, -0.03), Vector2(1.7, 0.34), col, Color.WHITE, Vector3(0, yaw, 0))


## A low office wall with glass on top, from a to b (local x, z; axis aligned).
func _partition(b: StaticBody3D, a: Vector2, c: Vector2) -> void:
	var mid := (a + c) * 0.5
	var horiz := absf(c.x - a.x) > absf(c.y - a.y)
	var len := a.distance_to(c)
	var sz := Vector3(len, 1.1, 0.16) if horiz else Vector3(0.16, 1.1, len)
	Build.box(b, sz, Vector3(mid.x, 0.55, mid.y), Color("dfe6f2"), true)
	var gsz := Vector3(len, 1.6, 0.06) if horiz else Vector3(0.06, 1.6, len)
	Build.put(b, Build.box_mesh(gsz), Vector3(mid.x, 1.9, mid.y), Build.glass(Color(0.8, 0.9, 0.97, 0.22)), Vector3.ZERO, false)
	Build.add_box_shape(b, gsz + Vector3(0.1, 0, 0.1), Vector3(mid.x, 1.9, mid.y))
	var tsz := Vector3(len, 0.08, 0.2) if horiz else Vector3(0.2, 0.08, len)
	Build.box(b, tsz, Vector3(mid.x, 2.74, mid.y), Color("a8774f"), false, Vector3.ZERO, false)


func _advisor_office(b: StaticBody3D, d: Dictionary, id: String, at: Vector3, yaw: float, sign_at: Vector3) -> void:
	var adv: Dictionary = Council.ADVISORS[id]
	var basis := Basis(Vector3.UP, yaw)
	var desk := at + basis * Vector3(0, 0, 0.4)
	Build.box(b, Vector3(2.0, 0.85, 0.9), desk + Vector3(0, 0.425, 0), Color("a8774f"), true, Vector3(0, yaw, 0))
	Build.box(b, Vector3(0.5, 0.06, 0.35), desk + Vector3(0.4, 0.88, 0), Color("f6f1e4"), false, Vector3(0, yaw + 0.2, 0), false)
	var fig := at + basis * Vector3(0, 0, -0.7)
	var col: Color = adv["color"]
	Build.put(b, Build.capsule_mesh(0.3, 1.2), fig + Vector3(0, 0.95, 0), Build.mat(col))
	Build.put(b, Build.sphere_mesh(0.24), fig + Vector3(0, 1.75, 0), Build.mat(Color("f2c9a8")))
	Build.put(b, Build.sphere_mesh(0.25, 0.3), fig + Vector3(0, 1.88, 0) - basis * Vector3(0, 0, 0.03), Build.mat(Color("6b4226") if id != "infra" else Color("b7b7b7")))
	for x in [-0.08, 0.08]:
		Build.put(b, Build.sphere_mesh(0.035), fig + basis * Vector3(x, 1.78, 0.21), Build.mat(Color("1d1d26")), Vector3.ZERO, false)
	_door_sign(b, adv["role"].to_upper(), sign_at, yaw, 1.6 if yaw == 0.0 else 1.7, col.darkened(0.35))
	_add_interact(_g(d, at + basis * Vector3(0, 1.0, 1.6)), "advisor", "adv:" + id, "%s · %s" % [adv["name"], adv["role"]], 1.9)


## Front left of the Town Hall: the campaign office with its staffer, the poll board and posters.
func _campaign_office(b: StaticBody3D, d: Dictionary) -> void:
	_partition(b, Vector2(-5.0, 4.0), Vector2(-5.0, 5.8))
	_partition(b, Vector2(-5.0, 7.5), Vector2(-5.0, 9.6))
	var at := Vector3(-8.2, 0, 6.65)
	var basis := Basis(Vector3.UP, PI / 2)
	var desk := at + basis * Vector3(0, 0, 0.4)
	Build.box(b, Vector3(2.0, 0.85, 0.9), desk + Vector3(0, 0.425, 0), Color("e9e3d6"), true, Vector3(0, PI / 2, 0))
	Build.box(b, Vector3(2.04, 0.12, 0.94), desk + Vector3(0, 0.79, 0), CAMPAIGN_RED, false, Vector3(0, PI / 2, 0), false)
	# leaflet stacks and a megaphone on the desk
	for i in 3:
		Build.box(b, Vector3(0.3, 0.05 + i * 0.03, 0.22), desk + basis * Vector3(-0.6 + i * 0.35, 0.88, 0.1), [CAMPAIGN_RED, CAMPAIGN_BLUE, Color("f6f1e4")][i], false, Vector3(0, PI / 2 + i * 0.2, 0), false)
	Build.put(b, Build.cyl_mesh(0.14, 0.05, 0.34), desk + basis * Vector3(0.6, 0.98, 0), Build.mat(Color("f0c419")), Vector3(0, 0, PI / 2), false)
	var fig := at + basis * Vector3(0, 0, -0.7)
	Build.put(b, Build.capsule_mesh(0.3, 1.2), fig + Vector3(0, 0.95, 0), Build.mat(CAMPAIGN_BLUE))
	Build.put(b, Build.sphere_mesh(0.24), fig + Vector3(0, 1.75, 0), Build.mat(Color("c98e6a")))
	Build.put(b, Build.sphere_mesh(0.25, 0.3), fig + Vector3(0, 1.88, 0) - basis * Vector3(0, 0, 0.03), Build.mat(Color("2b2b33")))
	for x in [-0.08, 0.08]:
		Build.put(b, Build.sphere_mesh(0.035), fig + basis * Vector3(x, 1.78, 0.21), Build.mat(Color("1d1d26")), Vector3.ZERO, false)
	# a rosette on the staffer
	Build.put(b, Build.cyl_mesh(0.08, 0.08, 0.02), fig + basis * Vector3(0.12, 1.32, 0.29), Build.mat(CAMPAIGN_RED), Vector3(PI / 2, PI / 2, 0), false)
	# bunting along the back wall
	for i in 9:
		var z := 4.4 + i * 0.6
		var cone := Build.cyl_mesh(0.0, 0.16, 0.3, 3)
		Build.put(b, cone, Vector3(-9.3, 2.45, z), Build.mat([CAMPAIGN_RED, Color.WHITE, CAMPAIGN_BLUE][i % 3]), Vector3(PI, 0, 0), false)
	_door_sign(b, "CAMPAIGN", Vector3(-5.0, 0, 6.65), PI / 2, 1.7, CAMPAIGN_RED.darkened(0.2))
	_add_interact(_g(d, at + basis * Vector3(0, 1.0, 1.6)), "campaign", "campaign", "Campaign", 1.9)


func _make_store() -> void:
	var d: Dictionary = Layout.STORE
	var s: Vector3 = d["size"]
	var b := Build.body_at(self, d["pos"], d["rot"], "Grocery")
	var front := s.z / 2
	var k := Kit.new()
	Models.grocery(k, b, s)
	# shelves, one per good, with product items that show the real stock
	var xs := [-6.3, -3.3, 3.3, 6.3]
	for gi in RETAIL.size():
		var x: float = xs[gi]
		Models.shop_shelf(k, x)
		Build.add_box_shape(b, Vector3(1.0, 1.9, 5.0), Vector3(x, 0.95, -2.0))
	Models.shop_counter(k, Vector3(-5.5, 0, 3.4))
	Build.add_box_shape(b, Vector3(3.0, 1.0, 1.0), Vector3(-5.5, 0.5, 3.4))
	# produce crates outside, under the windows
	for i in 3:
		var cp := Vector3(-7.8 + i * 1.0, 0, front + 0.8)
		k.box(Vector3(0.9, 0.5, 0.7), cp + Vector3(0, 0.25, 0), Color("c99a68"), Kit.MATTE, 0.03)
		for j in 3:
			k.box(Vector3(0.92, 0.04, 0.72), cp + Vector3(0, 0.1 + j * 0.15, 0), Color("b5865a"), Kit.MATTE, 0.0)
		for j in 6:
			k.sphere(0.11, cp + Vector3(-0.3 + (j % 3) * 0.3, 0.55, -0.12 + int(j / 3) * 0.24), [Color("e04f3f"), Color("f2a33a"), Color("6cc24a")][i], Kit.SATIN, 1)
	k.commit(b, "Grocery")
	var o3 := Layout.to3(d["pos"])
	Props.add_at("grocery", o3, d["rot"], Vector3.ZERO, Vector3(s.x, s.y, s.z))
	Props.add_at("produce crates", o3, d["rot"], Vector3(-6.8, 0, front + 0.8), Vector3(2.9, 0.7, 0.7))
	Props.add_at("wheelie bins", o3, d["rot"], Vector3(-s.x / 2 - 0.62, 0, -0.15), Vector3(0.75, 1.1, 2.4))
	Models.text(b, "GROCERY", Vector3(0, s.y + 0.53, front + 0.3), 0.62, Models.NAVY, false, 0.06, 0.0, 8.0)
	for gi in RETAIL.size():
		var good: String = RETAIL[gi]
		var x2: float = xs[gi]
		var items := []
		var pm := _product_mesh(good)
		for lvl in 2:
			for kk in 5:
				var side := 0.27 if x2 < 0 else -0.27
				var mi := MeshInstance3D.new()
				mi.mesh = pm
				mi.position = Vector3(x2 + side, 0.48 + lvl * 0.6, -4.0 + kk * 1.0)
				b.add_child(mi)
				items.append(mi)
		shelf_items[good] = items
		Build.sign(b, good.to_upper(), Vector3(x2, 1.81, 0.525), Vector2(0.9, 0.24), Color("2c4a3a"))
		var sh := _add_interact(_g(d, Vector3(x2 + (1.0 if x2 < 0 else -1.0), 1.0, -2.0)), "shelf", "shelf:" + good, good.capitalize(), 1.6)
		sh["good"] = good
	for x3 in [-4.5, 4.5]:
		var light := OmniLight3D.new()
		light.position = Vector3(x3, s.y - 1.0, 0)
		light.omni_range = 9.0
		light.light_energy = 1.0
		b.add_child(light)
	_add_interact(_g(d, Vector3(-5.5, 1.0, 4.6)), "business", "store", "Grocery", 2.2)


var _product_cache := {}


## What one stock slot on a shelf looks like for each good.
func _product_mesh(good: String) -> Mesh:
	if _product_cache.has(good):
		return _product_cache[good]
	var k := Kit.new()
	match good:
		"vegetables":
			k.box(Vector3(0.42, 0.18, 0.7), Vector3(0, 0.09, 0), Color("6fa35a"), Kit.SATIN, 0.02)
			for i in 6:
				k.blob(Vector3(0.09, 0.08, 0.09), Vector3(-0.1 + (i % 2) * 0.2, 0.2, -0.25 + int(i / 2) * 0.25), [Color("e04f3f"), Color("f2a33a"), Color("6cc24a")][i % 3], Kit.SATIN, 1, i, 0.1)
		"milk":
			for i in 3:
				var z := -0.22 + i * 0.22
				k.box(Vector3(0.16, 0.3, 0.16), Vector3(-0.08, 0.15, z), Color("f4f6fb"), Kit.SATIN, 0.015)
				k.extrude([Vector2(-0.08, 0), Vector2(0, 0.07), Vector2(0.08, 0)], 0.16, Vector3(-0.08, 0.3, z), Color("7fb2e5"), Kit.SATIN, PI / 2)
				k.box(Vector3(0.16, 0.08, 0.162), Vector3(-0.08, 0.18, z), Color("7fb2e5"), Kit.SATIN, 0.0)
				k.cyl(0.06, 0.28, Vector3(0.1, 0.14, z), Color("fdfdfd"), Kit.SATIN, 10)
		"bread":
			for i in 2:
				k.box(Vector3(0.3, 0.16, 0.3), Vector3(0, 0.08, -0.17 + i * 0.34), Color("d89a52"), Kit.MATTE, 0.08)
				for j in 3:
					k.box(Vector3(0.22, 0.02, 0.03), Vector3(0, 0.16, -0.27 + i * 0.34 + j * 0.08), Color("b9763a"), Kit.MATTE, 0.0)
		_:
			for i in 3:
				k.box(Vector3(0.3, 0.32, 0.2), Vector3(0, 0.16, -0.24 + i * 0.24), [Color("9a7fe0"), Color("7fb0e0"), Color("f2c84b")][i], Kit.SATIN, 0.02)
				k.box(Vector3(0.31, 0.06, 0.21), Vector3(0, 0.24, -0.24 + i * 0.24), Color.WHITE, Kit.SATIN, 0.0)
	var m := k.to_mesh()
	_product_cache[good] = m
	return m


func _make_warehouse() -> void:
	var d: Dictionary = Layout.WAREHOUSE
	var s: Vector3 = d["size"]
	var b := Build.body_at(self, d["pos"], d["rot"], "Warehouse")
	var front := s.z / 2
	var k := Kit.new()
	Models.depot(k, b, s)
	k.commit(b, "Depot")
	Models.text(b, "DEPOT", Vector3(0, 6.65, front + 0.18), 0.75, Models.NAVY, false, 0.06, 0.0, 6.6)
	var o3 := Layout.to3(d["pos"])
	Props.add_at("depot", o3, d["rot"], Vector3.ZERO, Vector3(s.x, s.y, s.z))
	Props.add_at("loading dock", o3, d["rot"], Vector3(6.5, 0, front + 1.5), Vector3(5.2, 1.2, 3.0))
	Props.add_at("crate stack", o3, d["rot"], Vector3(-6.8, 0, front + 1.2), Vector3(4.6, 3.0, 1.0))
	for x in [-3.6, 3.6]:
		Props.add_at("bollard", o3, d["rot"], Vector3(x, 0, front + 0.6), Vector3(0.3, 1.2, 0.3))
	var crate := _crate_mesh()
	for i in 12:
		var cx := -8.5 + (i % 4) * 1.15
		var cy := 0.02 + int(i / 4) * 1.0
		var mi := MeshInstance3D.new()
		mi.mesh = crate
		mi.position = Vector3(cx, cy, front + 1.2)
		mi.rotation.y = (i * 37 % 7 - 3) * 0.03
		b.add_child(mi)
		crate_nodes.append(mi)
	_add_interact(_g(d, Vector3(0, 1.0, front + 1.6)), "business", "warehouse", "Depot", 2.6)
	_add_interact(_g(d, Vector3(-7.0, 1.0, front + 2.4)), "crate", "crates", "Take a crate", 2.4)


func _crate_mesh() -> Mesh:
	if _product_cache.has("crate"):
		return _product_cache["crate"]
	var k := Kit.new()
	var c := Color("c99a68")
	k.box(Vector3(0.94, 0.94, 0.94), Vector3(0, 0.47, 0), c.darkened(0.1), Kit.MATTE, 0.02)
	for sd in [-1.0, 1.0]:
		for j in 4:
			k.box(Vector3(0.96, 0.2, 0.03), Vector3(0, 0.12 + j * 0.235, sd * 0.475), c, Kit.MATTE, 0.01)
			k.box(Vector3(0.03, 0.2, 0.96), Vector3(sd * 0.475, 0.12 + j * 0.235, 0), c, Kit.MATTE, 0.01)
		for x in [-0.44, 0.44]:
			k.box(Vector3(0.08, 0.96, 0.05), Vector3(x, 0.48, sd * 0.49), c.lightened(0.08), Kit.MATTE, 0.01)
	k.box(Vector3(0.96, 0.03, 0.96), Vector3(0, 0.95, 0), c.lightened(0.05), Kit.MATTE, 0.01)
	var m := k.to_mesh()
	_product_cache["crate"] = m
	return m


func _make_farm() -> void:
	var d: Dictionary = Layout.FARM
	var s: Vector3 = d["size"]
	var b := Build.body_at(self, d["pos"], d["rot"], "Farm")
	var front := s.z / 2
	var kb := Kit.new()
	Models.barn(kb, b, s)
	kb.commit(b, "Barn")
	var o3 := Layout.to3(d["pos"])
	Props.add_at("barn", o3, d["rot"], Vector3.ZERO, Vector3(s.x, 7.0, s.z))
	Props.add_at("silo", o3, d["rot"], Vector3(-9.5, 0, -1.0), Vector3(4.6, 11.0, 4.6))
	Models.text(b, "GREENFIELD FARM", Vector3(0, 4.45, front + 0.12), 0.4, Color("b8473a"), false, 0.04, 0.0, 4.0)
	_add_interact(_g(d, Vector3(0, 1.0, front + 1.8)), "business", "farm", "Farm", 2.8)
	# fields with crop rows
	for fi in Layout.FIELDS.size():
		var f: Dictionary = Layout.FIELDS[fi]
		var c: Vector2 = f["pos"]
		var sz: Vector2 = f["size"]
		var root := Node3D.new()
		root.position = Vector3(c.x, 0, c.y)
		add_child(root)
		var kf := Kit.new()
		kf.box(Vector3(sz.x, 0.1, sz.y), Vector3(0, 0.05, 0), Color("a77b55"), Kit.MATTE, 0.03)
		var crop := Color("e6c55a") if fi == 0 else Color("6cbf55")
		var z := -sz.y / 2 + 1.2
		var ri := 0
		while z < sz.y / 2 - 0.8:
			kf.box(Vector3(sz.x - 2.0, 0.12, 1.0), Vector3(0, 0.12, z), Color("8f6646"), Kit.MATTE, 0.05)
			if fi == 0:
				kf.box(Vector3(sz.x - 2.2, 0.6, 0.75), Vector3(0, 0.45, z), crop.darkened((ri % 2) * 0.05), Kit.LEAF, 0.18)
			else:
				var x := -sz.x / 2 + 1.6
				while x < sz.x / 2 - 1.4:
					kf.blob(Vector3(0.42, 0.32, 0.4), Vector3(x, 0.38, z), crop.darkened(fmod(x * 0.37, 0.12)), Kit.LEAF, 0, int(x * 3) + ri, 0.18)
					x += 0.9
			z += 1.7
			ri += 1
		kf.commit(root, "Field")
		_fence(root, sz)
	# cow pen
	var pen := Node3D.new()
	pen.position = Vector3(-80, 0, -18)
	add_child(pen)
	_fence(pen, Vector2(12, 10))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 4:
		_cow(pen, Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-3, 3)), rng.randf() * TAU)


func _fence(root: Node3D, sz: Vector2) -> void:
	var col := Color("f1e6d2")
	for side in [-1.0, 1.0]:
		Build.box(root, Vector3(sz.x, 0.12, 0.1), Vector3(0, 0.8, side * sz.y / 2), col, false, Vector3.ZERO, false)
		Build.box(root, Vector3(0.1, 0.12, sz.y), Vector3(side * sz.x / 2, 0.8, 0), col, false, Vector3.ZERO, false)
		var x := -sz.x / 2
		while x <= sz.x / 2 + 0.01:
			Build.box(root, Vector3(0.14, 1.1, 0.14), Vector3(x, 0.55, side * sz.y / 2), col, false, Vector3.ZERO, false)
			x += 3.0
		var z := -sz.y / 2
		while z <= sz.y / 2 + 0.01:
			Build.box(root, Vector3(0.14, 1.1, 0.14), Vector3(side * sz.x / 2, 0.55, z), col, false, Vector3.ZERO, false)
			z += 3.0


func _cow(root: Node3D, pos: Vector3, yaw: float) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation.y = yaw
	root.add_child(c)
	Build.box(c, Vector3(0.9, 0.8, 1.6), Vector3(0, 0.95, 0), Color("fbfbfb"))
	Build.box(c, Vector3(0.92, 0.5, 0.6), Vector3(0, 1.05, 0.2), Color("3a3a42"), false, Vector3.ZERO, false)
	Build.box(c, Vector3(0.55, 0.55, 0.6), Vector3(0, 1.3, 1.0), Color("fbfbfb"))
	Build.box(c, Vector3(0.45, 0.25, 0.15), Vector3(0, 1.15, 1.32), Color("f2b3b8"), false, Vector3.ZERO, false)
	for lx in [-0.3, 0.3]:
		for lz in [-0.6, 0.6]:
			Build.box(c, Vector3(0.18, 0.6, 0.18), Vector3(lx, 0.3, lz), Color("e8e8e8"), false)


func _make_house(def: Dictionary, idx: int) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], String(def["id"]))
	var s := Layout.HOUSE_SIZE
	var style := absi(idx) % 6
	var k := Kit.new()
	Models.house(k, style, s)
	k.commit(b, "House")
	Build.add_box_shape(b, Vector3(s.x, 6.0, s.z), Vector3(0, 3.0, 0))
	var o3 := Layout.to3(def["pos"])
	var fz := s.z / 2
	Props.add_at("house", o3, def["rot"], Vector3.ZERO, Vector3(s.x, 6.0, s.z), b)
	Props.add_at("house steps", o3, def["rot"], Vector3(0, 0, fz + 0.5), Vector3(1.9, 0.6, 1.0), b)
	Props.add_at("mailbox", o3, def["rot"], Vector3(1.5, 0, fz + 2.9), Vector3(0.35, 1.3, 0.5), b)
	for x in [-3.2, 3.2]:
		Props.add_at("hedge", o3, def["rot"], Vector3(x, 0, fz + 2.6), Vector3(1.6, 0.7, 0.6), b)
	return b


func _make_simple(def: Dictionary, nm: String, fn: Callable) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], nm)
	var k := Kit.new()
	fn.call(k, b)
	k.commit(b, nm)
	return b


func _make_bakery(def: Dictionary) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], "Bakery")
	var k := Kit.new()
	Models.bakery(k, b)
	k.commit(b, "Bakery")
	Models.text(b, "BAKERY", Vector3(0, 4.05, 4.0), 0.5, Color("8a5a3c"), false, 0.05, 0.0, 7.0)
	return b


func _make_greenhouse(def: Dictionary) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], "Greenhouse")
	var k := Kit.new()
	Models.greenhouse(k, b)
	k.commit(b, "Greenhouse")
	return b


func _make_hub(def: Dictionary) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], "TransportHub")
	var large: bool = def.get("size", "small") == "large"
	var k := Kit.new()
	var s := Models.hub(k, b, large)
	k.commit(b, "Hub")
	var front := s.z / 2 - 0.5
	Models.text(b, "TRANSPORT HUB", Vector3(0, s.y - 0.6, front + 0.13), 0.5 if large else 0.4, Color("7d5fc4"), false, 0.05, 0.0, s.x * 0.6 - 0.5)
	return b


const CARGO_HUBS := ["res://scenes/cargo/hub_l1.tscn", "res://scenes/cargo/hub_l2.tscn", "res://scenes/cargo/hub_l3.tscn",
	"res://scenes/cargo/hub_l4.tscn", "res://scenes/cargo/hub_l5.tscn"]


## The cargo company at its current level, anchored at the office entrance (see Cargo.xf).
func _make_cargo_hub(def: Dictionary) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = "CargoHub_" + String(def["id"])
	add_child(b)
	var lv := Cargo.level_of(def["id"])
	var hub: Node3D = (load(CARGO_HUBS[lv - 1]) as PackedScene).instantiate()
	hub.transform = Cargo.xf(def["id"])
	b.add_child(hub)
	return b


func _make_construction(def: Dictionary, progress: float, extra := {}) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], "Construction")
	var large: bool = def.get("size", "small") == "large"
	var k := Kit.new()
	Models.site(k, b, large, progress, extra.get("active", false), _builder_tier, extra.get("build", "") in ["apartments", "school"])
	k.commit(b, "Construction")
	var hz := 6.2 if large else 4.2
	var st := Builder.stage_of(progress)
	var txt := ("%d%%" % int(progress * 100)) if extra.get("active", false) else "..."
	if extra.get("waiting", false):
		txt = "! %d%%" % int(progress * 100)
	Build.sign(b, txt, Vector3(0, 1.5, hz + 0.59), Vector2(1.4, 0.6), Color("3a3a42"), Color("f0a040") if not extra.get("waiting", false) else Color("e2463a"))
	if extra.get("active", false):
		Build.sign(b, Builder.STAGES[st].to_upper(), Vector3(0, 1.0, hz + 0.59), Vector2(1.4, 0.34), Color("3a3a42"), Color.WHITE)
	return b


func _make_empty_lot(def: Dictionary) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], "Lot")
	var large: bool = def.get("size", "small") == "large"
	var sz: Vector2 = Layout.LARGE_LOT if large else Vector2(8.5, 8.5)
	var front := sz.y / 2 + 0.4
	var k := Kit.new()
	Models.empty_lot(k, large, sz)
	Models.lot_sign(k, front)
	k.commit(b, "Lot")
	Build.add_box_shape(b, Vector3(0.12, 1.6, 0.12), Vector3(-0.8, 0.8, front - 0.1))
	var road: String = def.get("road", "")
	var txt := ("LARGE LOT " if large else "BUILD LOT\n") + String(def["id"])
	if large:
		txt += "\nfor utility plants"
	if road != "":
		txt += "\n(needs %s)" % Layout.PLANNED_ROADS[road]["name"]
	Build.label(b, txt, Vector3(0, 1.6, front + 0.045), 26, Color("2c4a8a"), Color(0, 0, 0, 0), Vector3.ZERO, Vector2(2.05, 0.9))
	return b


func _set_lot_visual(def: Dictionary, kind: String, progress: float, extra := {}) -> void:
	var id: String = def["id"]
	var ekey := "%s|%s|%d|%s|%d" % [extra.get("active", false), extra.get("waiting", false), _builder_tier, Builder.stage_of(progress), int(extra.get("level", 0))]
	if lot_nodes.has(id):
		var cur: Dictionary = lot_nodes[id]
		var same_hub: bool = kind != "transport_hub" or cur.get("ekey", "") == ekey
		if cur["kind"] == kind and same_hub and (kind != "construction" or (absf(cur["progress"] - progress) < 0.1 and cur.get("ekey", "") == ekey)):
			return
		(cur["node"] as Node).queue_free()
	var node: StaticBody3D
	_remove_interact(id)
	if plant_views.has(id):
		(plant_views[id] as PlantView).remove_interacts()
		plant_views.erase(id)
	var door_local := Vector3(0, 1.0, Layout.HOUSE_SIZE.z / 2 + 1.4)
	if Infra.is_plant(kind):
		var pv := PlantView.new().setup(self, def, kind)
		add_child(pv)
		plant_views[id] = pv
		Props.add_at("utility plant", Layout.to3(def["pos"]), def["rot"], Vector3.ZERO, Layout.PLANT_SIZE + Vector3(0.6, 3.0, 0.6), pv)
		lot_nodes[id] = {"node": pv, "kind": kind, "progress": progress}
		entrances.set_place(id, kind, true)
		return
	match kind:
		"":
			node = _make_empty_lot(def)
			var front: float = (Layout.LARGE_LOT.y if def.get("size", "small") == "large" else 8.5) / 2 + 1.4
			_add_interact(_g(def, Vector3(0, 1.0, front)), "lot", id, "Lot " + id, 2.4)
		"construction":
			node = _make_construction(def, progress, extra)
		"house":
			node = _make_house(def, id.hash())
		"apartments":
			node = _make_simple(def, "Apartments", func(k, b): Models.apartments(k, b, id.hash()))
		"school":
			node = _make_simple(def, "School", func(k, b): Models.school(k, b))
			Models.text(node, "SCHOOL", Vector3(0, 6.2, 4.12), 0.5, Color("2e3450"), false, 0.05)
			_add_interact(_g(def, door_local), "business", id, "School", 2.6)
		"bakery":
			node = _make_bakery(def)
			_add_interact(_g(def, door_local), "business", id, "Bakery", 2.6)
		"greenhouse":
			node = _make_greenhouse(def)
			_add_interact(_g(def, door_local), "business", id, "Greenhouse", 2.6)
		"reserved":
			node = StaticBody3D.new()
			add_child(node)
		"transport_hub":
			if def.get("size", "small") == "large":
				node = _make_cargo_hub(def)
				_add_interact(Cargo.interact_point(id), "business", id, "Cargo", 1.6)
			else:
				node = _make_hub(def)
				_add_interact(_g(def, Vector3(0, 1.0, 5.0)), "business", id, "Transport Hub", 2.8)
		_:
			node = _make_empty_lot(def)
	if kind != "transport_hub" and kind != "reserved":
		_lot_props(def, kind, node)
	lot_nodes[id] = {"node": node, "kind": kind, "progress": progress, "ekey": ekey}
	entrances.set_place(id, kind, kind in ["construction", "bakery", "greenhouse"])


## Footprints for whatever stands on a lot, so street props and signs keep clear of it.
func _lot_props(def: Dictionary, kind: String, node: Node) -> void:
	var o3 := Layout.to3(def["pos"])
	var rot: float = def["rot"]
	var large: bool = def.get("size", "small") == "large"
	match kind:
		"", "construction":
			if kind == "":
				var sz: Vector2 = Layout.LARGE_LOT if large else Vector2(8.5, 8.5)
				Props.add_at("lot sign", o3, rot, Vector3(0, 0, sz.y / 2 + 0.3), Vector3(2.4, 2.2, 0.3), node)
			else:
				var hx := 8.2 if large else 4.2
				var hz := 6.2 if large else 4.2
				Props.add_at("building site", o3, rot, Vector3(0, 0, 0.6), Vector3(hx * 2 + 0.2, 8.0, hz * 2 + 2.6), node)
		"house":
			pass   # _make_house records its own
		_:
			# body plus the yard, awning or forecourt each model puts in front of its door
			var body: Vector3 = {"bakery": Vector3(9, 4.5, 8), "greenhouse": Vector3(9, 3.2, 8), "school": Vector3(9, 7, 8),
				"apartments": Vector3(8, 9, 8), "transport_hub": Vector3(14, 5.5, 10) if large else Vector3(8.5, 4.5, 7.5)}.get(kind, Vector3(8, 5, 8))
			var yard: float = {"bakery": 1.9, "school": 4.3, "apartments": 2.4, "transport_hub": 0.3}.get(kind, 0.3)
			Props.add_at(kind, o3, rot, Vector3.ZERO, body, node)
			if kind == "apartments":
				# entrance steps, a planter, the bike rack and the balconies overhead
				var fz := body.z / 2
				Props.add_at("apartment steps", o3, rot, Vector3(-2.0, 0, fz + 0.6), Vector3(1.9, 0.8, 1.0), node)
				Props.add_at("planter", o3, rot, Vector3(-3.4, 0, fz + 0.7), Vector3(0.7, 2.0, 0.7), node)
				Props.add_at("bike rack", o3, rot, Vector3(1.3, 0, fz + 1.4), Vector3(2.0, 0.8, 0.4), node)
				for bx in [-2.4, 2.4]:
					Props.add_at("balconies", o3, rot, Vector3(bx, 3.0, fz + 0.5), Vector3(2.2, body.y - 3.0, 1.0), node)
			else:
				Props.add_at(kind + " forecourt", o3, rot, Vector3(0, 0, body.z / 2 + yard / 2), Vector3(body.x, 3.6, yard), node)


# ---------------------------------------------------------------- park, lamps, trees, scenery

func _make_park() -> void:
	var p := StaticBody3D.new()
	p.name = "Park"
	p.position = Layout.to3(Layout.PARK)
	add_child(p)
	var k := Kit.new()
	# lawn edged with a stone kerb, paths and a paved ring round the fountain
	k.cyl(9.0, 0.08, Vector3(0, 0.04, 0), Color("9fcf73"), Kit.MATTE, 48, Vector3.ZERO, 0.03)
	k.lathe([Vector2(8.95, 0), Vector2(9.25, 0), Vector2(9.25, 0.16), Vector2(9.15, 0.2), Vector2(8.95, 0.2)], Vector3.ZERO, Color("d8d5cd"), Kit.MATTE, 48)
	for r in 2:
		k.box(Vector3(18.2, 0.06, 2.0), Vector3(0, 0.1, 0), Color("e6dcc6"), Kit.MATTE, 0.02, Vector3(0, r * PI / 2, 0))
		for sd in [-1.0, 1.0]:
			k.box(Vector3(18.0, 0.1, 0.1), Vector3(0, 0.11, sd * 1.02), Color("cfc6b2"), Kit.MATTE, 0.02, Vector3(0, r * PI / 2, 0))
	k.cyl(3.9, 0.07, Vector3(0, 0.1, 0), Color("e6dcc6"), Kit.MATTE, 40, Vector3.ZERO, 0.02)
	k.push(Vector3.ZERO)
	Models.fountain(k)
	k.pop()
	Build.add_cyl_shape(p, 2.9, 1.4, Vector3(0, 0.7, 0))
	# quadrants: two with benches, one playground, one sandbox and slide
	for i in 4:
		var a := i * PI / 2 + PI / 4
		var c := Vector3(cos(a) * 5.6, 0, sin(a) * 5.6)
		match i:
			0:
				k.push(c, -a + PI / 2)
				Models.swing_set(k)
				k.pop()
				k.box(Vector3(4.6, 0.04, 2.6), c + Vector3(0, 0.1, 0), Color("e9c48a"), Kit.MATTE, 0.02, Vector3(0, -a + PI / 2, 0))
				Build.add_box_shape(p, Vector3(3.8, 2.4, 0.3), c + Vector3(0, 1.2, 0), Vector3(0, -a + PI / 2, 0))
			2:
				k.push(c + Vector3(cos(a + 0.5) * 1.0, 0, sin(a + 0.5) * 1.0), -a)
				Models.sandbox(k)
				k.pop()
				k.push(c + Vector3(cos(a - 0.6) * 1.8, 0, sin(a - 0.6) * 1.8), -a + PI)
				Models.slide(k)
				k.pop()
			_:
				var bp := Vector3(cos(a) * 6.0, 0, sin(a) * 6.0)
				k.push(bp, -a - PI / 2)
				Models.bench(k)
				k.pop()
				Build.add_box_shape(p, Vector3(1.9, 0.9, 0.6), bp + Vector3(0, 0.45, 0), Vector3(0, -a - PI / 2, 0))
				Models.bin(k, Vector3(cos(a + 0.28) * 6.0, 0, sin(a + 0.28) * 6.0))
		_tree(p, Vector3(cos(a + 0.4) * 7.8, 0, sin(a + 0.4) * 7.8), 1.0, i * 4)
	# flower beds and shrubs around the edge
	var flowers := [Color("f28fb0"), Color("f7d354"), Color("ffffff"), Color("b88ae6"), Color("f0826a")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 44:
		var a2 := rng.randf() * TAU
		var r2 := rng.randf_range(7.4, 8.6)
		var pos := Vector3(cos(a2) * r2, 0.12, sin(a2) * r2)
		if absf(pos.x) < 1.4 or absf(pos.z) < 1.4:
			continue
		if i % 3 == 0:
			k.blob(Vector3(0.5, 0.4, 0.5), pos + Vector3(0, 0.2, 0), [Models.LEAF, Models.LEAF_DEEP][i % 2], Kit.LEAF, 1, i, 0.15)
		else:
			k.blob(Vector3(0.22, 0.12, 0.22), pos + Vector3(0, 0.05, 0), Models.LEAF_DEEP, Kit.LEAF, 0, i, 0.2)
			for f in 3:
				k.sphere(0.07, pos + Vector3(rng.randf_range(-0.15, 0.15), 0.2, rng.randf_range(-0.15, 0.15)), flowers[(i + f) % flowers.size()], Kit.MATTE, 1)
	k.commit(p, "Park")


func _make_lamps() -> void:
	var spots := []
	var i := 0
	for x in [-52.5, -37.5, -22.5, -7.5, 7.5, 22.5, 37.5, 52.5]:
		# the lamp by the grocery stands clear of the delivery approach to its forecourt bay
		spots.append(Vector3(13.0 if x == 7.5 else x, 0, 5.9 if i % 2 == 0 else -5.9))
		i += 1
	for x in [-30.0, 30.0]:
		for z in [-24.0, 22.0]:
			spots.append(Vector3(x + (5.9 if z > 0 else -5.9), 0, z))
	spots.append(Vector3(-62, 0, 7.5))
	spots.append(Vector3(-62, 0, 24.5))
	var lamp_mesh: Array = []
	for arm in 2:
		var k := Kit.new()
		Models.street_lamp(k, 1.0)
		lamp_mesh.append(k.to_mesh())
	var b := StaticBody3D.new()
	b.name = "StreetLamps"
	add_child(b)
	for p in spots:
		var pp: Vector3 = p
		# the arm reaches over the nearest road
		var toward := Vector3(0, 0, -signf(pp.z)) if absf(pp.z) < 10.0 else Vector3(-signf(pp.x - (-30.0 if pp.x < 0 else 30.0)), 0, 0)
		if absf(pp.x + 62.0) < 0.1:
			toward = Vector3(0, 0, 1) if pp.z < 10 else Vector3(0, 0, -1)
		var yaw := atan2(toward.x, toward.z)
		var mi := MeshInstance3D.new()
		mi.mesh = lamp_mesh[0]
		mi.position = pp
		mi.rotation.y = yaw
		b.add_child(mi)
		Build.add_cyl_shape(b, 0.15, 4.4, pp + Vector3(0, 2.2, 0))
		Props.add("street lamp", pp, Vector3(0.4, 4.4, 0.4))
		var l := OmniLight3D.new()
		l.position = pp + Basis(Vector3.UP, yaw) * Vector3(0, 4.7, 1.35)
		l.omni_range = 13.0
		l.omni_attenuation = 1.4
		l.light_color = Color(1.0, 0.8, 0.55)
		l.shadow_enabled = false
		b.add_child(l)
		lamps.append(l)


var _tree_meshes: Array = []
var _tree_xf := [[], [], [], []]


## Queues a tree; _flush_trees() draws all of them with one MultiMesh per variant.
func _tree(root: Node3D, pos: Vector3, scale_f: float, variant: int) -> void:
	var gp := root.global_transform * pos if root.is_inside_tree() else root.position + pos
	var v := absi(variant) % 4
	# conifers only out in the countryside
	if v == 2 and absf(gp.x) < 60.0 and absf(gp.z) < 40.0:
		v = 0
	var xf := Transform3D(Basis(Vector3.UP, float(absi(variant) % 628) / 100.0).scaled(Vector3.ONE * scale_f), gp)
	_tree_xf[v].append(xf)


func _flush_trees() -> void:
	if _tree_meshes.is_empty():
		for v in 4:
			_tree_meshes.append(Models.tree_mesh(v))
	var trunks := StaticBody3D.new()
	trunks.name = "TreeTrunks"
	add_child(trunks)
	for v in 4:
		var list: Array = _tree_xf[v]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _tree_meshes[v]
		mm.instance_count = list.size()
		for i in list.size():
			var xf: Transform3D = list[i]
			mm.set_instance_transform(i, xf)
			Build.add_cyl_shape(trunks, 0.3, 2.4, xf.origin + Vector3(0, 1.2, 0))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Trees%d" % v
		mmi.multimesh = mm
		add_child(mmi)
		_tree_xf[v] = []


func _make_trees() -> void:
	var root := Node3D.new()
	root.name = "Trees"
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var placed: Array[Vector2] = []
	var feet := Layout.footprints()
	# keep trees off the ground a cargo company could grow onto (its largest level per large lot)
	var empty_lots := Layout.LOTS.map(func(l): return {"id": l["id"], "kind": ""})
	for l in Layout.LOTS:
		if l.get("size", "small") != "large":
			continue
		for lv in range(Cargo.MAX_LEVEL, 1, -1):
			if Cargo.check_room(l["id"], lv, empty_lots)["ok"]:
				var r := Cargo.footprint(l["id"], lv).grow(3.0)
				feet.append([r.get_center(), r.size / 2])
				break
	var tries := 0
	while placed.size() < 150 and tries < 4000:
		tries += 1
		var p := Vector2(rng.randf_range(Layout.WORLD_MIN.x + 3, Layout.WORLD_MAX.x - 3), rng.randf_range(Layout.WORLD_MIN.y + 3, Layout.WORLD_MAX.y - 3))
		if Layout.dist_to_roads(p) < 7.5:
			continue
		var bad := false
		for f in feet:
			var c: Vector2 = f[0]
			var h: Vector2 = f[1]
			if absf(p.x - c.x) < h.x and absf(p.y - c.y) < h.y:
				bad = true
				break
		if bad:
			continue
		for q in placed:
			if q.distance_to(p) < 4.5:
				bad = true
				break
		if bad:
			continue
		placed.append(p)
		_tree(root, Vector3(p.x, 0, p.y), rng.randf_range(0.8, 1.35), rng.randi())
	# a denser forest edge just outside the playable area
	for i in 110:
		var t := float(i) / 110.0
		var p2: Vector2
		var w := Layout.WORLD_MAX - Layout.WORLD_MIN
		var per := 2.0 * (w.x + w.y)
		var dpos := t * per
		if dpos < w.x:
			p2 = Vector2(Layout.WORLD_MIN.x + dpos, Layout.WORLD_MIN.y - 4)
		elif dpos < w.x + w.y:
			p2 = Vector2(Layout.WORLD_MAX.x + 4, Layout.WORLD_MIN.y + dpos - w.x)
		elif dpos < 2 * w.x + w.y:
			p2 = Vector2(Layout.WORLD_MAX.x - (dpos - w.x - w.y), Layout.WORLD_MAX.y + 4)
		else:
			p2 = Vector2(Layout.WORLD_MIN.x - 4, Layout.WORLD_MAX.y - (dpos - 2 * w.x - w.y))
		if absf(p2.y) < 8.0:
			continue
		p2 += Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
		_tree(root, Vector3(p2.x, 0, p2.y), rng.randf_range(1.2, 1.8), rng.randi())
	_flush_trees()


## Street trees, benches, bins, bollards and a few parked cars along the paved streets.
func _make_street_details() -> void:
	# zone signs and the spots where utility poles and boxes appear come later: keep them clear
	for pc in Layout.PARCELS:
		var sp: Vector2 = pc["sign"]
		Props.reserve(Vector3(sp.x, 0, sp.y), Vector3(2.6, 2.7, 0.6))
		for dp in pc["decor"]:
			Props.reserve(Vector3(dp.x, 0, dp.y), Vector3(0.6, 5.7, 0.6))
	var root := StaticBody3D.new()
	root.name = "StreetDetails"
	add_child(root)
	var k := Kit.new()
	# clipped street trees in the verge, between the lamps
	var tx: Vector2 = Layout.TOWN_ROAD_X
	var x := tx.x + 6.0
	var n := 0
	while x < tx.y - 4.0:
		for side in [-1.0, 1.0]:
			var p := Vector3(x, 0, side * 7.0)
			if absf(x + 30.0) < 9.0 or absf(x - 30.0) < 9.0 or absf(x) < 10.0 or absf(absf(x) - 17.0) < 5.0:
				continue
			if absf(x - 47.0) < 9.0 and side > 0:
				continue
			if not Props.is_free(p, Vector3(1.3, 4.4, 1.3)):
				continue
			k.push(p)
			k.box(Vector3(1.3, 0.12, 1.3), Vector3(0, 0.06, 0), Color("cfcdc7"), Kit.MATTE, 0.03)
			k.box(Vector3(1.1, 0.05, 1.1), Vector3(0, 0.1, 0), Color("6e5a48"), Kit.MATTE, 0.0)
			k.cyl(0.08, 2.4, Vector3(0, 1.2, 0), Color("8a6a52"), Kit.MATTE, 8)
			k.box(Vector3(1.4, 2.2, 1.4), Vector3(0, 3.3, 0), [Models.LEAF, Color("9ccb5c"), Color("7fb84d")][n % 3], Kit.LEAF, 0.55)
			for a in 3:
				var ang := a * TAU / 3.0
				k.tube(Vector3(cos(ang) * 0.5, 0.1, sin(ang) * 0.5), Vector3(0, 1.4, 0), 0.025, Models.WOOD.darkened(0.1), Kit.MATTE, 6)
			k.pop()
			Build.add_cyl_shape(root, 0.2, 2.4, p + Vector3(0, 1.2, 0))
			Props.add("street tree", p, Vector3(1.3, 4.4, 1.3))
			n += 1
		x += 15.0
	# benches and bins facing the street
	for spot in [Vector3(-46.0, 0, 6.9), Vector3(16.0, 0, -6.9), Vector3(-16.0, 0, 6.9), Vector3(56.0, 0, -6.9)]:
		# bench and bin move together, to the nearest spot with room for both
		var mid := Vector3(0.36, 0, 0)
		var sp: Vector3 = Props.find_free(spot + mid, Vector3(2.65, 1.0, 0.7), Vector3.RIGHT) - mid
		k.push(sp, PI if sp.z > 0 else 0.0)
		Models.bench(k)
		k.pop()
		Props.add("bench", sp, Vector3(1.9, 1.0, 0.7))
		var bp := sp + Vector3(1.4, 0, 0)
		Models.bin(k, bp)
		Props.add("bin", bp, Vector3(0.55, 1.0, 0.55))
		Build.add_box_shape(root, Vector3(1.9, 0.9, 0.6), sp + Vector3(0, 0.45, 0))
	# bollards at the Town Hall forecourt
	for bx in [-7.0, -5.0, 5.0, 7.0]:
		Models.bollard(k, Vector3(bx, 0, -6.1))
		Props.add("bollard", Vector3(bx, 0, -6.1), Vector3(0.3, 1.0, 0.3))
	# parked cars on driveways beside houses
	var cars := [[Vector3(-22.4, 0, -8.6), 0.0, 0], [Vector3(22.4, 0, 8.8), PI, 1], [Vector3(-46.0, 0, -9.5), 0.0, 2]]
	for c in cars:
		var cp: Vector3 = Props.find_free(c[0], Vector3(2.0, 1.5, 4.2), Basis(Vector3.UP, c[1]) * Vector3.BACK, c[1])
		k.box(Vector3(2.8, 0.05, 5.6), cp + Vector3(0, 0.025, 0), Color("cfcdc7"), Kit.MATTE, 0.02)
		k.push(cp, c[1])
		match int(c[2]):
			0:
				Models.roadster(k, Models.CORAL)
			1:
				Models.hatchback(k, Color("8fb3d9"))
			_:
				Models.hatchback(k, Color("e9d7a0"))
		k.pop()
		Build.add_box_shape(root, Vector3(1.9, 1.4, 4.0), cp + Vector3(0, 0.7, 0), Vector3(0, c[1], 0))
		Props.add("parked car", cp, Vector3(2.0, 1.5, 4.2), c[1])
	k.commit(root, "Street")


func _make_hills() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 22:
		var a := float(i) / 22.0 * TAU
		var r := rng.randf_range(190, 240)
		var pos := Vector3(cos(a) * r * 1.1, -6.0, sin(a) * r * 0.75)
		var rad := rng.randf_range(35, 60)
		var mi := Build.put(self, Build.sphere_mesh(rad, rad * rng.randf_range(0.6, 0.9)), pos, Build.mat(FOLIAGE[i % FOLIAGE.size()].darkened(0.08)), Vector3.ZERO, false)
		mi.scale = Vector3(1.4, 1.0, 1.0)


func _make_clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 555
	cloud_mat = Build.mat(Color("ffffff"), 1.0, 0.35).duplicate()
	var m := cloud_mat
	for i in 14:
		var c := Node3D.new()
		c.position = Vector3(rng.randf_range(-300, 260), rng.randf_range(55, 80), rng.randf_range(-200, 200))
		add_child(c)
		for k in rng.randi_range(3, 5):
			var r := rng.randf_range(5, 9)
			Build.put(c, Build.sphere_mesh(r), Vector3(k * 6.0 - 9.0, rng.randf_range(-1, 2), rng.randf_range(-3, 3)), m, Vector3.ZERO, false)
		clouds.append(c)


func _make_bounds() -> void:
	var b := StaticBody3D.new()
	b.name = "Bounds"
	add_child(b)
	var mn := Layout.WORLD_MIN
	var mx := Layout.WORLD_MAX
	var c := (mn + mx) / 2
	var sz := mx - mn
	Build.add_box_shape(b, Vector3(sz.x, 20, 1), Vector3(c.x, 10, mn.y))
	Build.add_box_shape(b, Vector3(sz.x, 20, 1), Vector3(c.x, 10, mx.y))
	Build.add_box_shape(b, Vector3(1, 20, sz.y), Vector3(mn.x, 10, c.y))
	Build.add_box_shape(b, Vector3(1, 20, sz.y), Vector3(mx.x, 10, c.y))


# ---------------------------------------------------------------- moving things

func _make_npc(id: int, flags := 0) -> Dictionary:
	var lk := People.look(id)
	var child := (flags & 16) != 0
	var key := (flags & 32) != 0
	var n := Node3D.new()
	npc_root.add_child(n)
	var body := Node3D.new()
	n.add_child(body)
	var shirt: Color = lk["shirt"]
	var pants: Color = lk["pants"]
	if key:
		# business owners wear a dark suit with a light shirt
		shirt = Color("3b4252")
		pants = Color("2e333f")
	var h: float = lk["h"]
	body.scale = Vector3(0.66, h * 0.62, 0.66) if child else Vector3(1, h, 1)
	var k := Kit.new()
	Models.person(k, shirt, pants, lk["skin"], lk["hair"], lk["style"], lk["hat"] and not child and not key)
	if key:
		k.box(Vector3(0.06, 0.36, 0.03), Vector3(0, 1.22, 0.165), Color("c94b45"), Kit.SATIN, 0.01)
		k.box(Vector3(0.32, 0.24, 0.09), Vector3(0.34, 0.68, 0.02), Color("6b4a33"), Kit.SATIN, 0.02)
	k.commit(body, "Villager")
	var bag := Node3D.new()
	body.add_child(bag)
	Build.box(bag, Vector3(0.3, 0.34, 0.16), Vector3(0.36, 0.62, 0.05), Color("d9b38c"), false, Vector3.ZERO, false)
	Build.put(bag, Build.sphere_mesh(0.07), Vector3(0.33, 0.82, 0.05), Build.mat(Color("6cc24a")), Vector3.ZERO, false)
	Build.put(bag, Build.cyl_mesh(0.04, 0.04, 0.1), Vector3(0.4, 0.84, 0.05), Build.mat(Color("e0a85a")), Vector3.ZERO, false)
	bag.visible = false
	var mood := Sprite3D.new()
	mood.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mood.pixel_size = 0.006
	mood.position = Vector3(0, 1.6 if child else 2.25, 0)
	mood.visible = false
	n.add_child(mood)
	var v := {"node": n, "body": body, "target": Vector3.ZERO, "yaw": 0.0, "phase": float(id % 7) * 0.4, "bag": bag, "mood": mood, "mood_id": 0, "flags": flags & 48, "extra": 0}
	if key:
		var l := Build.label(n, "", Vector3(0, 2.45, 0), 34, Color.WHITE, Color("3b4252"))
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = false
		v["label"] = l
	return v


## The person a mayor is looking at, close by (-1 if none).
func npc_in_view(eye: Vector3, look: Vector3, reach := 3.4) -> int:
	var best := -1
	var best_s := 1e9
	for id in npc_views:
		var v: Dictionary = npc_views[id]
		var n: Node3D = v["node"]
		if not n.visible:
			continue
		var p := n.position + Vector3(0, 1.2 if (v["flags"] & 16) == 0 else 0.8, 0)
		var d := eye.distance_to(p)
		if d > reach:
			continue
		var ang := rad_to_deg(look.angle_to(p - eye))
		if ang > 22.0:
			continue
		var sc := ang + d * 3.0
		if sc < best_s:
			best_s = sc
			best = id
	return best


func set_npc_names(names: Dictionary) -> void:
	for id in npc_views:
		var v: Dictionary = npc_views[id]
		if v.has("label"):
			(v["label"] as Label3D).text = String(names.get(id, names.get(str(id), "")))


func apply_npcs(ids: PackedInt32Array, pos: PackedVector3Array, yaw: PackedFloat32Array, vis: PackedByteArray) -> void:
	var seen := {}
	for i in ids.size():
		var id := ids[i]
		seen[id] = true
		var fl := int(vis[i]) & 48
		if npc_views.has(id) and npc_views[id]["flags"] != fl:
			(npc_views[id]["node"] as Node).queue_free()
			npc_views.erase(id)
		if not npc_views.has(id):
			var v := _make_npc(id, vis[i])
			(v["node"] as Node3D).position = pos[i]
			npc_views[id] = v
		var view: Dictionary = npc_views[id]
		view["target"] = pos[i]
		view["yaw"] = yaw[i]
		(view["node"] as Node3D).visible = (vis[i] & 1) == 1
		(view["bag"] as Node3D).visible = (vis[i] & 2) == 2
		var mood := (vis[i] >> 2) & 3
		if mood != view["mood_id"]:
			view["mood_id"] = mood
			(view["mood"] as Sprite3D).texture = life.face(mood) if mood > 0 else null
		var extra := (int(vis[i]) >> 6) & 3
		if extra != view["extra"]:
			view["extra"] = extra
			life.npc_extra(view, extra)
	for id in npc_views.keys():
		if not seen.has(id):
			(npc_views[id]["node"] as Node).queue_free()
			npc_views.erase(id)


var _truck_meshes := {}


const CARGO_VEHICLES := {5: "res://scenes/cargo/van.tscn", 6: "res://scenes/cargo/box_truck.tscn", 7: "res://scenes/cargo/curtain_truck.tscn", 8: "res://scenes/cargo/semi.tscn"}


func _make_truck(kind: int) -> Node3D:
	if CARGO_VEHICLES.has(kind):
		var v: Node3D = (load(CARGO_VEHICLES[kind]) as PackedScene).instantiate()
		truck_root.add_child(v)
		return v
	var n := Node3D.new()
	truck_root.add_child(n)
	var kk := clampi(kind, 0, 4)
	if not _truck_meshes.has(kk):
		var k := Kit.new()
		if kk == 4:
			Models.builder_van(k)
		else:
			Models.truck(k, [Color("f39c3d"), Color("5fb87a"), Color("5b8fd9"), Color("8a6fd0")][kk])
		_truck_meshes[kk] = k.to_mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _truck_meshes[kk]
	n.add_child(mi)
	return n


func apply_trucks(ids: PackedInt32Array, pos: PackedVector3Array, yaw: PackedFloat32Array, kind: PackedByteArray, aux := PackedFloat32Array()) -> void:
	var seen := {}
	for i in ids.size():
		var id := ids[i]
		seen[id] = true
		if not truck_views.has(id):
			var n := _make_truck(kind[i])
			n.position = pos[i]
			n.rotation.y = yaw[i]
			truck_views[id] = {"node": n, "target": pos[i], "yaw": yaw[i], "kind": kind[i]}
		truck_views[id]["target"] = pos[i]
		truck_views[id]["yaw"] = yaw[i]
		truck_views[id]["tyaw"] = aux[i] if i < aux.size() else yaw[i]
	for id in truck_views.keys():
		if not seen.has(id):
			(truck_views[id]["node"] as Node).queue_free()
			truck_views.erase(id)


func update_remote(id: int, pos: Vector3, yaw: float, pname: String) -> void:
	if not remote_views.has(id):
		var n := Node3D.new()
		remote_root.add_child(n)
		n.position = pos
		var body := Node3D.new()
		n.add_child(body)
		var rng := RandomNumberGenerator.new()
		rng.seed = id
		var coat := Color.from_hsv(rng.randf(), 0.55, 0.85)
		Build.put(body, Build.capsule_mesh(0.34, 1.3), Vector3(0, 0.85, 0), Build.mat(coat))
		Build.put(body, Build.sphere_mesh(0.27), Vector3(0, 1.72, 0), Build.mat(Color("f2c9a8")))
		Build.box(body, Vector3(0.7, 0.14, 0.5), Vector3(0, 1.1, 0), Color("f2c94c"), false, Vector3(0, 0, 0.5))
		Build.put(body, Build.cyl_mesh(0.42, 0.42, 0.04), Vector3(0, 1.92, 0), Build.mat(Color("22222a")))
		Build.put(body, Build.cyl_mesh(0.24, 0.26, 0.42), Vector3(0, 2.13, 0), Build.mat(Color("22222a")))
		Build.box(body, Vector3(0.53, 0.08, 0.53), Vector3(0, 1.99, 0), Color("e0483f"), false)
		for x in [-0.09, 0.09]:
			Build.put(body, Build.sphere_mesh(0.04), Vector3(x, 1.76, 0.24), Build.mat(Color("1d1d26")), Vector3.ZERO, false)
		var l := Build.label(n, pname, Vector3(0, 2.65, 0), 48, Color.WHITE, Color("2c4a8a"))
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = false
		remote_views[id] = {"node": n, "body": body, "target": pos, "yaw": yaw, "phase": 0.0, "label": l}
	var v: Dictionary = remote_views[id]
	v["target"] = pos
	v["yaw"] = yaw
	(v["label"] as Label3D).text = pname


func remove_remote(id: int) -> void:
	if remote_views.has(id):
		(remote_views[id]["node"] as Node).queue_free()
		remote_views.erase(id)


## Things in the world that reflect the economy: shelves, crates, building lots.
func apply_state(s: Dictionary) -> void:
	var biz: Dictionary = s.get("biz", {})
	if biz.has("store"):
		var st: Dictionary = biz["store"]
		var stock: Dictionary = st["stock"]
		var targets: Dictionary = st["targets"]
		for good in shelf_items:
			var items: Array = shelf_items[good]
			var ratio := float(stock.get(good, 0.0)) / maxf(1.0, float(targets.get(good, 1.0)))
			var n := int(ceil(clampf(ratio, 0.0, 1.0) * items.size()))
			if float(stock.get(good, 0.0)) <= 0.0:
				n = 0
			for i in items.size():
				(items[i] as Node3D).visible = i < n
	if biz.has("warehouse"):
		var wh: Dictionary = biz["warehouse"]
		var total := 0.0
		for g in wh["stock"]:
			total += float(wh["stock"][g])
		var n2 := int(clampf(total / 15.0, 0, crate_nodes.size()))
		for i in crate_nodes.size():
			(crate_nodes[i] as Node3D).visible = i < n2
	var bd: Dictionary = s.get("builder", {})
	_builder_tier = int(bd.get("tier", 0))
	var on_lot := {}
	for p in bd.get("projects", []):
		if p["kind"] == "lot":
			on_lot[p["key"]] = p
	for l in s.get("lots", []):
		var def := Layout.lot_by_id(l["id"])
		if not def.is_empty():
			var pr: Dictionary = on_lot.get(l["id"], {})
			if l.has("level"):
				Cargo.levels[l["id"]] = int(l["level"])
			_set_lot_visual(def, l["kind"], float(l.get("progress", 0.0)), {"active": pr.get("state", "") == "active", "waiting": pr.get("waiting", false), "build": l.get("build_kind", ""), "level": int(l.get("level", 0))})
	build_view.apply(s)
	politics_view.apply(s)
	infra_view.apply(s)
	life.apply(s)
	set_npc_names(s.get("people", {}).get("names", {}))
	var carrying: Dictionary = s.get("carry", {}).get(str(multiplayer.get_unique_id()), {})
	if biz.has("store"):
		for it in interactables:
			if it["kind"] == "shelf":
				var g: String = it["good"]
				var r := float(biz["store"]["stock"].get(g, 0.0)) / maxf(1.0, float(biz["store"]["targets"].get(g, 1.0)))
				it["text"] = ("Restock  " if carrying.get("item", "") == "crate" else "") + "%s %d%%" % [Region.good_name(g), roundi(r * 100)]
	var mine: Dictionary = s.get("carry", {}).get(str(multiplayer.get_unique_id()), {})
	for id in plant_views:
		if biz.has(id) and biz[id].has("plant"):
			(plant_views[id] as PlantView).apply(biz[id], s.get("parcels", {}), mine)
