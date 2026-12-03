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


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	window_mat = StandardMaterial3D.new()
	window_mat.albedo_color = Color("bfe0f5")
	window_mat.roughness = 0.15
	window_mat.emission_enabled = true
	window_mat.emission = Color(1.0, 0.82, 0.5)
	window_mat.emission_energy_multiplier = 0.0
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color("fbfbff")
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.86, 0.6)
	lamp_mat.emission_energy_multiplier = 0.0
	_make_environment()
	_make_ground()
	_make_roads()
	_make_office()
	_make_store()
	_make_warehouse()
	_make_farm()
	for i in Layout.HOUSES.size():
		_make_house(Layout.HOUSES[i], i)
	_make_park()
	_make_lamps()
	_make_trees()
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
	set_time(7.0)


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
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_curve = 0.12
	sky_mat.ground_curve = 0.05
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(1.0, 0.96, 0.9)
	env.ambient_light_sky_contribution = 0.65
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_light_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.fog_enabled = true
	env.fog_density = 0.0018
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.3
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.03
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	add_child(sun)


func set_time(h: float) -> void:
	hour = h
	var elev := sin((h - 6.0) / 12.0 * PI)              # 1 at noon, -1 at midnight
	var light_f := smoothstep(-0.12, 0.3, elev)          # 0 night .. 1 day
	var dusk := clampf(1.0 - absf(elev) / 0.35, 0.0, 1.0) # strongest at sunrise/sunset
	if h >= 6.0 and h <= 18.0:
		var deg := (h - 6.0) / 12.0 * 180.0
		sun.rotation = Vector3(-deg_to_rad(clampf(deg, 4.0, 176.0)), deg_to_rad(-35.0), 0.0)
		var warm := Color(1.0, 0.68, 0.45).lerp(Color(1.0, 0.97, 0.92), smoothstep(0.0, 0.45, elev))
		sun.light_color = warm
		sun.light_energy = 1.7 * smoothstep(0.0, 0.12, elev) + 0.05
	else:
		var nt := fposmod(h - 18.0, 24.0) / 12.0
		var deg2 := nt * 180.0
		sun.rotation = Vector3(-deg_to_rad(clampf(deg2, 20.0, 160.0)), deg_to_rad(-35.0), 0.0)
		sun.light_color = Color(0.62, 0.72, 1.0)
		sun.light_energy = 0.32 * smoothstep(0.0, 0.25, -elev)
	var lamp_on := 1.0 - light_f
	for l in lamps:
		l.light_energy = lamp_on * 2.2
		l.visible = lamp_on > 0.05
	lamp_mat.emission_energy_multiplier = lamp_on * 4.0
	window_mat.emission_energy_multiplier = lamp_on * 1.6
	env.ambient_light_energy = lerpf(0.4, 0.85, light_f)
	if cloud_mat:
		cloud_mat.emission_energy_multiplier = 0.35 * light_f
		cloud_mat.albedo_color = Color(0.35, 0.4, 0.55).lerp(Color.WHITE, light_f)
	if _sky_timer <= 0.0:
		_sky_timer = 0.2
		var day_top := Color("4f9be6")
		var day_hor := Color("bfe0f7")
		var night_top := Color("0b1430")
		var night_hor := Color("26355e")
		var sunset := Color("f5a47a")
		var top := night_top.lerp(day_top, light_f)
		var hor := night_hor.lerp(day_hor, light_f).lerp(sunset, dusk * 0.65)
		sky_mat.sky_top_color = top
		sky_mat.sky_horizon_color = hor
		sky_mat.ground_horizon_color = hor
		sky_mat.ground_bottom_color = GRASS.darkened(0.5).lerp(night_top, 1.0 - light_f)
		env.fog_light_color = hor
		env.background_energy_multiplier = lerpf(0.6, 1.0, light_f)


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
	Build.put(g, pm, Vector3.ZERO, Build.mat(GRASS, 0.95))
	Build.add_box_shape(g, Vector3(900, 2, 900), Vector3(0, -1, 0))


func _make_roads() -> void:
	var root := Node3D.new()
	root.name = "Roads"
	add_child(root)
	# Main Street: country road (west), paved town street, highway (east)
	var tx: Vector2 = Layout.TOWN_ROAD_X
	_road_x(root, -120.0, tx.x, 0.0, 5.0, DIRT, false)
	_road_x(root, tx.x, tx.y, 0.0, 7.0, ASPHALT, true)
	_road_x(root, tx.y, 140.0, 0.0, 7.0, ASPHALT, false)
	# cross streets
	for x in [-30.0, 30.0]:
		Build.box(root, Vector3(7, 0.04, 80), Vector3(x, 0.02, 0), ASPHALT, false, Vector3.ZERO, false)
		for side in [-1.0, 1.0]:
			for seg in [[-40.0, -5.0], [5.0, 40.0]]:
				var a: float = seg[0]
				var b: float = seg[1]
				Build.box(root, Vector3(2.2, 0.1, b - a), Vector3(x + side * 4.6, 0.05, (a + b) / 2), SIDEWALK, false, Vector3.ZERO, false)
		for z in range(-38, 39, 5):
			if absf(z) > 5:
				Build.box(root, Vector3(0.18, 0.05, 2.0), Vector3(x, 0.03, z), Color("f6f0d2"), false, Vector3.ZERO, false)
		# crosswalks
		for zc in [-6.5, 6.5]:
			for i in 5:
				Build.box(root, Vector3(0.7, 0.05, 2.0), Vector3(x - 2.6 + i * 1.3, 0.035, zc), Color("f4f4f4"), false, Vector3.ZERO, false)
	# sidewalks for paved Main Street, broken at junctions
	for side in [-1.0, 1.0]:
		var cuts := [tx.x, -35.0, -25.0, 35.0, 25.0, tx.y]
		cuts.sort()
		for i in range(0, cuts.size(), 2):
			var a2: float = cuts[i]
			var b2: float = cuts[i + 1]
			Build.box(root, Vector3(b2 - a2, 0.1, 2.2), Vector3((a2 + b2) / 2, 0.05, side * 4.6), SIDEWALK, false, Vector3.ZERO, false)


func _road_x(root: Node3D, x0: float, x1: float, z: float, width: float, color: Color, lines: bool) -> void:
	Build.box(root, Vector3(x1 - x0, 0.04, width), Vector3((x0 + x1) / 2, 0.02, z), color, false, Vector3.ZERO, false)
	if lines:
		var x := x0 + 2.0
		while x < x1 - 1.0:
			if absf(x - 30.0) > 5.0 and absf(x + 30.0) > 5.0:
				Build.box(root, Vector3(2.0, 0.05, 0.18), Vector3(x, 0.03, z), Color("f6f0d2"), false, Vector3.ZERO, false)
			x += 5.0


# ---------------------------------------------------------------- buildings

func _make_office() -> void:
	var d: Dictionary = Layout.OFFICE
	var s: Vector3 = d["size"]
	var b := Build.body_at(self, d["pos"], d["rot"], "TownHall")
	var white := Color("f5f2ea")
	Build.hollow(b, s, white, Color("4b74c9"), 3.0, 3.4)
	var front := s.z / 2
	# portico: columns, slab, pediment, steps
	for x in [-5.6, -3.6, 3.6, 5.6]:
		Build.put(b, Build.cyl_mesh(0.32, 0.38, s.y - 0.4, 20), Vector3(x, (s.y - 0.4) / 2, front + 1.6), Build.mat(white))
		Build.add_cyl_shape(b, 0.38, s.y, Vector3(x, s.y / 2, front + 1.6))
	Build.box(b, Vector3(12, 0.5, 2.8), Vector3(0, s.y - 0.15, front + 1.4), white)
	Build.put(b, Build.prism_mesh(Vector3(12.4, 2.2, 3.0)), Vector3(0, s.y + 1.2, front + 1.4), Build.mat(Color("4b74c9")))
	Build.box(b, Vector3(13, 0.12, 3.6), Vector3(0, 0.06, front + 1.7), Color("d8d9e2"), false, Vector3.ZERO, false)
	Build.label(b, "TOWN HALL", Vector3(0, 4.35, front + 0.26), 90, Color("2c4a8a"), Color.WHITE)
	for x in [-8.0, -6.2, 6.2, 8.0]:
		for y in [1.8, 4.9]:
			Build.box(b, Vector3(1.3, 1.6, 0.18), Vector3(x, y, front + 0.02), Color.WHITE, false, Vector3.ZERO, false)
			Build.put(b, Build.box_mesh(Vector3(1.0, 1.3, 0.2)), Vector3(x, y, front + 0.06), window_mat, Vector3.ZERO, false)
	for z in [-6.6, 1.2, 6.0]:
		for side in [-1.0, 1.0]:
			Build.put(b, Build.box_mesh(Vector3(0.2, 1.3, 1.4)), Vector3(side * (s.x / 2 + 0.02), 2.0, z), window_mat, Vector3.ZERO, false)
	# flag
	Build.put(b, Build.cyl_mesh(0.06, 0.08, 9.0), Vector3(7.6, 4.5, front + 3.2), Build.mat(Color("c9ccd6"), 0.4))
	Build.box(b, Vector3(1.8, 1.1, 0.05), Vector3(8.5, 8.3, front + 3.2), Color("3fa3e0"))
	Build.put(b, Build.sphere_mesh(0.12), Vector3(7.6, 9.05, front + 3.2), Build.mat(Color("f2c94c"), 0.3))
	# the hall: rug from the door, plants
	Build.box(b, Vector3(3.4, 0.03, 12.5), Vector3(0, 0.02, 3.4), Color("c64f4f"), false, Vector3.ZERO, false)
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
	_advisor_office(b, d, "econ", Vector3(-6.6, 0, -7.4), 0.0, Vector3(-6.6, 2.9, fz + 0.1))
	_advisor_office(b, d, "infra", Vector3(6.6, 0, -7.4), 0.0, Vector3(6.6, 2.9, fz + 0.1))
	_advisor_office(b, d, "people", Vector3(-8.2, 0, 1.2), PI / 2, Vector3(-4.9, 2.9, 1.25))
	# the mayor's office: desk, laptop, chair, flag
	var mz := -7.4
	Build.box(b, Vector3(2.6, 0.85, 1.1), Vector3(0, 0.425, mz), Color("8a5a3c"), true)
	Build.box(b, Vector3(0.75, 0.04, 0.5), Vector3(0, 0.87, mz + 0.15), Color("2a3450"), false, Vector3.ZERO, false)
	Build.box(b, Vector3(0.75, 0.48, 0.03), Vector3(0, 1.1, mz - 0.1), Color("2a3450"), false, Vector3(-0.25, 0, 0), false)
	Build.put(b, Build.box_mesh(Vector3(0.68, 0.42, 0.01)), Vector3(0, 1.1, mz - 0.08), Build.mat(Color("6fc2ff"), 0.3, 2.2), Vector3(-0.25, 0, 0), false)
	Build.box(b, Vector3(0.7, 1.1, 0.7), Vector3(0, 0.55, mz - 1.3), Color("3b4a7a"))
	Build.put(b, Build.cyl_mesh(0.03, 0.03, 2.2), Vector3(2.6, 1.1, bz + 0.4), Build.mat(Color("c9ccd6"), 0.4))
	Build.box(b, Vector3(0.9, 0.6, 0.03), Vector3(3.05, 1.9, bz + 0.4), Color("3fa3e0"), false)
	Build.label(b, "MAYOR", Vector3(0, 2.9, fz + 0.1), 40, Color("2c4a8a"), Color.WHITE)
	_add_interact(_g(d, Vector3(0, 1.0, mz + 1.2)), "laptop", "office", "Laptop", 1.9)
	for z in [-5.0, 4.0]:
		var light := OmniLight3D.new()
		light.position = Vector3(0, s.y - 1.2, z)
		light.omni_range = 11.0
		light.light_energy = 1.1
		light.light_color = Color(1.0, 0.95, 0.85)
		b.add_child(light)
	# the paper box outside
	var px := Vector3(-8.0, 0, front + 3.0)
	Build.box(b, Vector3(0.7, 1.1, 0.5), px + Vector3(0, 0.55, 0), Color("2f6fb0"), true)
	Build.box(b, Vector3(0.6, 0.3, 0.06), px + Vector3(0, 0.85, 0.26), Color("f6f1e4"), false, Vector3.ZERO, false)
	Build.label(b, "NEWS", Vector3(px.x, 1.3, px.z + 0.27), 36, Color.WHITE, Color("2f6fb0"))
	_add_interact(_g(d, px + Vector3(0, 1.0, 0.6)), "paper", "paperbox", "The Village Times", 1.8)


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
	var l := Build.label(b, adv["role"].to_upper(), sign_at, 34, Color.WHITE, col.darkened(0.35))
	if yaw != 0.0:
		l.rotation.y = yaw
	_add_interact(_g(d, at + basis * Vector3(0, 1.0, 1.6)), "advisor", "adv:" + id, "%s · %s" % [adv["name"], adv["role"]], 1.9)


func _make_store() -> void:
	var d: Dictionary = Layout.STORE
	var s: Vector3 = d["size"]
	var b := Build.body_at(self, d["pos"], d["rot"], "Grocery")
	Build.hollow(b, s, Color("fbfbf7"), Color("2f9f78"), 3.0, 3.0)
	var front := s.z / 2
	# big shop windows on the front wall
	for x in [-5.6, 5.6]:
		Build.put(b, Build.box_mesh(Vector3(5.2, 2.4, 0.5)), Vector3(x, 1.7, front - 0.2), window_mat, Vector3.ZERO, false)
	# striped awning
	for i in 9:
		var c := Color("e2524a") if i % 2 == 0 else Color.WHITE
		Build.box(b, Vector3(2.0, 0.12, 2.0), Vector3(-8.0 + i * 2.0, 3.35, front + 0.95), c, false, Vector3(deg_to_rad(18), 0, 0))
	Build.box(b, Vector3(10, 1.3, 0.25), Vector3(0, s.y + 1.1, front - 0.1), Color("2f9f78"))
	Build.label(b, "GROCERY", Vector3(0, s.y + 1.1, front + 0.05), 110, Color.WHITE, Color("1d6b50"))
	# crates of produce outside
	for i in 3:
		Build.box(b, Vector3(0.9, 0.5, 0.7), Vector3(-7.8 + i * 1.0, 0.25, front + 0.8), Color("b98a5a"))
		Build.box(b, Vector3(0.8, 0.12, 0.6), Vector3(-7.8 + i * 1.0, 0.55, front + 0.8), [Color("e04f3f"), Color("f2a33a"), Color("6cc24a")][i])
	# shelves, one per good, with product boxes that show the real stock
	var xs := [-6.3, -3.3, 3.3, 6.3]
	for gi in RETAIL.size():
		var good: String = RETAIL[gi]
		var x: float = xs[gi]
		Build.box(b, Vector3(0.15, 1.9, 5.0), Vector3(x, 0.95, -2.0), Color("d8c3a5"), false)
		Build.add_box_shape(b, Vector3(1.0, 1.9, 5.0), Vector3(x, 0.95, -2.0))
		for y in [0.45, 1.05, 1.65]:
			Build.box(b, Vector3(1.0, 0.06, 5.0), Vector3(x, y, -2.0), Color("c7ad88"), false, Vector3.ZERO, false)
		var items := []
		for lvl in 2:
			for k in 5:
				var side := 0.27 if x < 0 else -0.27
				items.append(Build.box(b, Vector3(0.42, 0.42, 0.75), Vector3(x + side, 0.69 + lvl * 0.6, -4.0 + k * 1.0), GOOD_COLORS[good], false, Vector3.ZERO, false))
		shelf_items[good] = items
		Build.label(b, good.capitalize(), Vector3(x, 2.2, 0.55), 22, Color("2c4a3a"), Color.WHITE)
		var sh := _add_interact(_g(d, Vector3(x + (1.0 if x < 0 else -1.0), 1.0, -2.0)), "shelf", "shelf:" + good, good.capitalize(), 1.6)
		sh["good"] = good
	# counter + register
	Build.box(b, Vector3(3.0, 1.0, 1.0), Vector3(-5.5, 0.5, 3.4), Color("4f9e8c"), true)
	Build.box(b, Vector3(0.6, 0.4, 0.5), Vector3(-5.0, 1.2, 3.4), Color("2a3450"))
	Build.put(b, Build.box_mesh(Vector3(0.5, 0.3, 0.02)), Vector3(-5.0, 1.25, 3.66), Build.mat(Color("8cf0a0"), 0.3, 1.8), Vector3.ZERO, false)
	var light := OmniLight3D.new()
	light.position = Vector3(0, s.y - 1.0, 0)
	light.omni_range = 12.0
	light.light_energy = 1.3
	b.add_child(light)
	_add_interact(_g(d, Vector3(-5.5, 1.0, 4.6)), "business", "store", "Grocery", 2.2)


func _make_warehouse() -> void:
	var d: Dictionary = Layout.WAREHOUSE
	var s: Vector3 = d["size"]
	var b := Build.body_at(self, d["pos"], d["rot"], "Warehouse")
	Build.box(b, s, Vector3(0, s.y / 2, 0), Color("a9c0d8"), true)
	Build.box(b, Vector3(s.x + 0.6, 0.5, s.z + 0.6), Vector3(0, s.y + 0.25, 0), Color("5d7290"))
	var front := s.z / 2
	for i in range(int(s.x)):
		var x := -s.x / 2 + 0.5 + i
		if absf(x) > 3.4:
			Build.box(b, Vector3(0.12, s.y - 0.4, 0.1), Vector3(x, s.y / 2, front + 0.05), Color("93abc6"), false, Vector3.ZERO, false)
	Build.box(b, Vector3(6, 5, 0.12), Vector3(0, 2.5, front + 0.06), Color("f0a040"))
	for y in range(1, 5):
		Build.box(b, Vector3(6, 0.06, 0.16), Vector3(0, y, front + 0.08), Color("d8862b"), false, Vector3.ZERO, false)
	Build.box(b, Vector3(5, 1.0, 2.6), Vector3(6.5, 0.5, front + 1.3), Color("8a93a6"), true)
	Build.box(b, Vector3(9, 1.2, 0.2), Vector3(0, 6.6, front + 0.1), Color("2c4a8a"))
	Build.label(b, "VILLAGE DEPOT", Vector3(0, 6.6, front + 0.22), 80, Color.WHITE, Color("2c4a8a"))
	for i in 12:
		var cx := -8.5 + (i % 4) * 1.15
		var cy := 0.5 + int(i / 4) * 1.0
		crate_nodes.append(Build.box(b, Vector3(1.0, 0.95, 1.0), Vector3(cx, cy, front + 1.2), Color("c08f5a"), false))
	_add_interact(_g(d, Vector3(0, 1.0, front + 1.6)), "business", "warehouse", "Depot", 2.6)
	_add_interact(_g(d, Vector3(-7.0, 1.0, front + 2.4)), "crate", "crates", "Take a crate", 2.4)


func _make_farm() -> void:
	var d: Dictionary = Layout.FARM
	var s: Vector3 = d["size"]
	var b := Build.body_at(self, d["pos"], d["rot"], "Farm")
	Build.box(b, Vector3(s.x, 5, s.z), Vector3(0, 2.5, 0), Color("d2453c"), true)
	Build.put(b, Build.prism_mesh(Vector3(s.x + 1.0, 3.4, s.z + 1.0)), Vector3(0, 6.7, 0), Build.mat(Color("f2efe8")))
	var front := s.z / 2
	Build.box(b, Vector3(4, 3.6, 0.15), Vector3(0, 1.8, front + 0.05), Color("8f2b25"))
	for r in [0.73, -0.73]:
		Build.box(b, Vector3(0.22, 5.0, 0.1), Vector3(0, 1.8, front + 0.14), Color.WHITE, false, Vector3(0, 0, r), false)
	Build.box(b, Vector3(4.3, 0.25, 0.12), Vector3(0, 3.7, front + 0.14), Color.WHITE, false, Vector3.ZERO, false)
	Build.label(b, "GREENFIELD FARM", Vector3(0, 4.5, front + 0.2), 60, Color.WHITE, Color("8f2b25"))
	# silo
	Build.put(b, Build.cyl_mesh(2.2, 2.2, 10.0, 24), Vector3(-9.5, 5.0, -1.0), Build.mat(Color("dfe3ea")))
	Build.put(b, Build.sphere_mesh(2.2), Vector3(-9.5, 10.0, -1.0), Build.mat(Color("4f7fc4")))
	Build.add_cyl_shape(b, 2.2, 10.0, Vector3(-9.5, 5.0, -1.0))
	# hay bales
	for i in 3:
		Build.put(b, Build.cyl_mesh(0.7, 0.7, 1.2), Vector3(8.0, 0.7, -2.0 + i * 1.6), Build.mat(Color("e8c766")), Vector3(0, 0, PI / 2))
	_add_interact(_g(d, Vector3(0, 1.0, front + 1.8)), "business", "farm", "Farm", 2.8)
	# fields with crop rows
	for fi in Layout.FIELDS.size():
		var f: Dictionary = Layout.FIELDS[fi]
		var c: Vector2 = f["pos"]
		var sz: Vector2 = f["size"]
		var root := Node3D.new()
		root.position = Vector3(c.x, 0, c.y)
		add_child(root)
		Build.box(root, Vector3(sz.x, 0.1, sz.y), Vector3(0, 0.05, 0), Color("9a6b45"), false, Vector3.ZERO, false)
		var crop := Color("e6c55a") if fi == 0 else Color("5fbf4f")
		var z := -sz.y / 2 + 1.2
		while z < sz.y / 2 - 0.8:
			Build.box(root, Vector3(sz.x - 2.0, 0.55, 0.8), Vector3(0, 0.3, z), crop, false)
			z += 1.7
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
	var wall: Color = WALLS[idx % WALLS.size()]
	var roof: Color = ROOFS[idx % ROOFS.size()]
	Build.box(b, s, Vector3(0, s.y / 2, 0), wall, true)
	Build.put(b, Build.prism_mesh(Vector3(s.x + 1.0, 2.8, s.z + 1.0)), Vector3(0, s.y + 1.4, 0), Build.mat(roof))
	Build.box(b, Vector3(0.9, 1.6, 0.9), Vector3(2.2, s.y + 1.8, -1.5), roof.darkened(0.2))
	var front := s.z / 2
	Build.box(b, Vector3(1.5, 2.5, 0.12), Vector3(0, 1.25, front + 0.04), Color.WHITE, false, Vector3.ZERO, false)
	Build.box(b, Vector3(1.2, 2.3, 0.14), Vector3(0, 1.15, front + 0.06), roof.darkened(0.15), false, Vector3.ZERO, false)
	Build.put(b, Build.sphere_mesh(0.07), Vector3(0.4, 1.15, front + 0.16), Build.mat(Color("f2c94c"), 0.3), Vector3.ZERO, false)
	for x in [-2.5, 2.5]:
		Build.box(b, Vector3(1.5, 1.4, 0.1), Vector3(x, 2.2, front + 0.02), Color.WHITE, false, Vector3.ZERO, false)
		Build.put(b, Build.box_mesh(Vector3(1.2, 1.1, 0.12)), Vector3(x, 2.2, front + 0.05), window_mat, Vector3.ZERO, false)
	for side in [-1.0, 1.0]:
		Build.put(b, Build.box_mesh(Vector3(0.12, 1.1, 1.3)), Vector3(side * (s.x / 2 + 0.02), 2.2, 0), window_mat, Vector3.ZERO, false)
	Build.box(b, Vector3(1.6, 0.08, 3.2), Vector3(0, 0.04, front + 1.6), Color("e6e1d6"), false, Vector3.ZERO, false)
	for x in [-1.6, 1.6]:
		Build.put(b, Build.sphere_mesh(0.55, 0.8), Vector3(x, 0.35, front + 0.6), Build.mat(FOLIAGE[(idx + 1) % FOLIAGE.size()]))
	# mailbox
	Build.box(b, Vector3(0.1, 1.0, 0.1), Vector3(1.4, 0.5, front + 3.1), Color("6b6f7a"), false)
	Build.box(b, Vector3(0.35, 0.3, 0.5), Vector3(1.4, 1.1, front + 3.1), Color("3e5fa8"), false)
	return b


func _make_bakery(def: Dictionary) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], "Bakery")
	var s := Vector3(9, 4.5, 8)
	Build.box(b, s, Vector3(0, s.y / 2, 0), Color("f6dcb0"), true)
	Build.put(b, Build.prism_mesh(Vector3(s.x + 1.0, 2.4, s.z + 1.0)), Vector3(0, s.y + 1.2, 0), Build.mat(Color("8a5a3c")))
	var front := s.z / 2
	for i in 5:
		var c := Color("8a5a3c") if i % 2 == 0 else Color("fbf3e4")
		Build.box(b, Vector3(1.8, 0.12, 1.6), Vector3(-3.6 + i * 1.8, 3.0, front + 0.75), c, false, Vector3(deg_to_rad(18), 0, 0))
	Build.put(b, Build.box_mesh(Vector3(5.0, 1.8, 0.14)), Vector3(-1.2, 1.6, front + 0.04), window_mat, Vector3.ZERO, false)
	Build.box(b, Vector3(1.3, 2.4, 0.14), Vector3(3.0, 1.2, front + 0.05), Color("8a5a3c"), false, Vector3.ZERO, false)
	Build.label(b, "BAKERY", Vector3(0, 3.95, front + 0.1), 80, Color("8a5a3c"), Color.WHITE)
	for i in 4:
		Build.put(b, Build.capsule_mesh(0.18, 0.7), Vector3(-2.8 + i * 1.0, 1.0, front + 0.35), Build.mat(Color("d99a4e")), Vector3(0, 0, PI / 2))
	return b


func _make_greenhouse(def: Dictionary) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], "Greenhouse")
	var s := Vector3(9, 4, 8)
	Build.add_box_shape(b, s, Vector3(0, s.y / 2, 0))
	Build.put(b, Build.box_mesh(s), Vector3(0, s.y / 2, 0), Build.glass(Color(0.75, 0.95, 0.9, 0.35)), Vector3.ZERO, false)
	Build.put(b, Build.prism_mesh(Vector3(s.x, 1.6, s.z)), Vector3(0, s.y + 0.8, 0), Build.glass(Color(0.75, 0.95, 0.9, 0.35)), Vector3.ZERO, false)
	for x in [-s.x / 2, 0.0, s.x / 2]:
		for z in [-s.z / 2, s.z / 2]:
			Build.box(b, Vector3(0.15, s.y, 0.15), Vector3(x, s.y / 2, z), Color.WHITE, false)
	for x in [-2.8, 0.0, 2.8]:
		Build.box(b, Vector3(1.4, 0.5, s.z - 1.4), Vector3(x, 0.25, 0), Color("8a5a3c"), false, Vector3.ZERO, false)
		for z in range(-3, 4):
			Build.put(b, Build.sphere_mesh(0.35), Vector3(x, 0.7, z), Build.mat(FOLIAGE[(z + 3) % FOLIAGE.size()]))
	Build.label(b, "GREENHOUSE", Vector3(0, s.y + 0.4, s.z / 2 + 0.1), 60, Color.WHITE, Color("2f7a5a"))
	return b


func _make_hub(def: Dictionary) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], "TransportHub")
	var large: bool = def.get("size", "small") == "large"
	var s := Vector3(14, 5.5, 10) if large else Vector3(8.5, 4.5, 7.5)
	Build.box(b, s, Vector3(0, s.y / 2, -0.5), Color("d9dde6"), true)
	Build.box(b, Vector3(s.x + 0.4, 0.4, s.z + 0.4), Vector3(0, s.y + 0.2, -0.5), Color("7d5fc4"), false)
	var front := s.z / 2 - 0.5
	var doors := 3 if large else 2
	var w := (s.x - 1.0) / doors
	for i in doors:
		var x := -s.x / 2 + 0.5 + w * (i + 0.5)
		Build.box(b, Vector3(w - 0.5, s.y * 0.65, 0.12), Vector3(x, s.y * 0.33, front + 0.04), Color("8a90a0"), false, Vector3.ZERO, false)
		for j in 5:
			Build.box(b, Vector3(w - 0.5, 0.05, 0.14), Vector3(x, 0.4 + j * s.y * 0.12, front + 0.06), Color("6c7282"), false, Vector3.ZERO, false)
	Build.label(b, "TRANSPORT HUB", Vector3(0, s.y - 0.6, front + 0.1), 64 if large else 44, Color.WHITE, Color("7d5fc4"))
	# a parked truck by the door
	var t := _make_truck(3)
	t.reparent(b, false)
	t.position = Vector3(s.x / 2 - 1.8, 0, front + 3.2) if large else Vector3(2.2, 0, front + 3.4)
	t.rotation.y = PI / 2
	t.scale = Vector3.ONE * (1.0 if large else 0.7)
	return b


func _make_construction(def: Dictionary, progress: float) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], "Construction")
	var large: bool = def.get("size", "small") == "large"
	var hx := 8.2 if large else 4.2
	var hz := 6.2 if large else 4.2
	var h := 0.5 + (6.5 if large else 4.0) * progress
	Build.box(b, Vector3(hx * 2 - 0.9, h, hz * 2 - 0.9), Vector3(0, h / 2, 0), Color("c9c4ba"), true)
	for x in [-hx, hx]:
		for z in [-hz, hz]:
			Build.box(b, Vector3(0.14, 5.5, 0.14), Vector3(x, 2.75, z), Color("f0a040"), false)
	for y in [1.8, 3.6, 5.4]:
		for side in [-1.0, 1.0]:
			Build.box(b, Vector3(hx * 2 + 0.3, 0.1, 0.1), Vector3(0, y, side * hz), Color("f0a040"), false, Vector3.ZERO, false)
			Build.box(b, Vector3(0.1, 0.1, hz * 2 + 0.3), Vector3(side * hx, y, 0), Color("f0a040"), false, Vector3.ZERO, false)
	Build.label(b, "UNDER CONSTRUCTION %d%%" % int(progress * 100), Vector3(0, 6.3, hz + 0.1), 48, Color("f0a040"), Color("3a3a42"))
	return b


func _make_empty_lot(def: Dictionary) -> StaticBody3D:
	var b := Build.body_at(self, def["pos"], def["rot"], "Lot")
	var large: bool = def.get("size", "small") == "large"
	var sz: Vector2 = Layout.LARGE_LOT if large else Vector2(8.5, 8.5)
	var front := sz.y / 2 + 0.4
	Build.box(b, Vector3(sz.x, 0.06, sz.y), Vector3(0, 0.03, 0), Color("c9a479") if not large else Color("b9b4a8"), false, Vector3.ZERO, false)
	Build.box(b, Vector3(0.12, 1.6, 0.12), Vector3(-0.8, 0.8, front), Color("8a5a3c"), true)
	Build.box(b, Vector3(0.12, 1.6, 0.12), Vector3(0.8, 0.8, front), Color("8a5a3c"), false)
	Build.box(b, Vector3(2.2, 1.0, 0.1), Vector3(0, 1.6, front), Color("fbfbf7"))
	var road: String = def.get("road", "")
	var txt := ("LARGE LOT " if large else "BUILD LOT\n") + String(def["id"])
	if large:
		txt += "\nfor utility plants"
	if road != "":
		txt += "\n(needs %s)" % Layout.PLANNED_ROADS[road]["name"]
	Build.label(b, txt, Vector3(0, 1.6, front + 0.06), 26, Color("2c4a8a"), Color.WHITE)
	for c in [Vector3(-sz.x / 2 + 0.3, 0.25, -sz.y / 2 + 0.3), Vector3(sz.x / 2 - 0.3, 0.25, -sz.y / 2 + 0.3), Vector3(-sz.x / 2 + 0.3, 0.25, sz.y / 2 - 0.3), Vector3(sz.x / 2 - 0.3, 0.25, sz.y / 2 - 0.3)]:
		Build.put(b, Build.cyl_mesh(0.15, 0.2, 0.5), c, Build.mat(Color("f0a040")))
	return b


func _set_lot_visual(def: Dictionary, kind: String, progress: float) -> void:
	var id: String = def["id"]
	if lot_nodes.has(id):
		var cur: Dictionary = lot_nodes[id]
		if cur["kind"] == kind and (kind != "construction" or absf(cur["progress"] - progress) < 0.1):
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
		lot_nodes[id] = {"node": pv, "kind": kind, "progress": progress}
		return
	match kind:
		"":
			node = _make_empty_lot(def)
			var front: float = (Layout.LARGE_LOT.y if def.get("size", "small") == "large" else 8.5) / 2 + 1.4
			_add_interact(_g(def, Vector3(0, 1.0, front)), "lot", id, "Lot " + id, 2.4)
		"construction":
			node = _make_construction(def, progress)
		"house":
			node = _make_house(def, id.hash())
		"bakery":
			node = _make_bakery(def)
			_add_interact(_g(def, door_local), "business", id, "Bakery", 2.6)
		"greenhouse":
			node = _make_greenhouse(def)
			_add_interact(_g(def, door_local), "business", id, "Greenhouse", 2.6)
		"transport_hub":
			node = _make_hub(def)
			var depth: float = (Layout.LARGE_LOT.y if def.get("size", "small") == "large" else 8.0) / 2 + 1.0
			_add_interact(_g(def, Vector3(0, 1.0, depth)), "business", id, "Transport Hub", 2.8)
		_:
			node = _make_empty_lot(def)
	lot_nodes[id] = {"node": node, "kind": kind, "progress": progress}


# ---------------------------------------------------------------- park, lamps, trees, scenery

func _make_park() -> void:
	var p := Node3D.new()
	p.position = Layout.to3(Layout.PARK)
	add_child(p)
	Build.put(p, Build.cyl_mesh(9.0, 9.0, 0.06, 40), Vector3(0, 0.03, 0), Build.mat(Color("9ad66e")), Vector3.ZERO, false)
	Build.box(p, Vector3(18, 0.07, 2.0), Vector3(0, 0.04, 0), Color("e6dcc6"), false, Vector3.ZERO, false)
	Build.box(p, Vector3(2.0, 0.07, 18), Vector3(0, 0.04, 0), Color("e6dcc6"), false, Vector3.ZERO, false)
	var fb := StaticBody3D.new()
	p.add_child(fb)
	Build.put(fb, Build.cyl_mesh(2.6, 2.8, 0.7, 32), Vector3(0, 0.35, 0), Build.mat(Color("d9dce6")))
	Build.put(fb, Build.cyl_mesh(2.3, 2.3, 0.1, 32), Vector3(0, 0.66, 0), Build.mat(Color("7cc7f0"), 0.1, 0.25), Vector3.ZERO, false)
	Build.put(fb, Build.cyl_mesh(0.3, 0.45, 1.6), Vector3(0, 1.3, 0), Build.mat(Color("d9dce6")))
	Build.put(fb, Build.cyl_mesh(1.0, 0.6, 0.3), Vector3(0, 2.1, 0), Build.mat(Color("d9dce6")))
	Build.put(fb, Build.sphere_mesh(0.35), Vector3(0, 2.45, 0), Build.mat(Color("7cc7f0"), 0.1, 0.4))
	Build.add_cyl_shape(fb, 2.8, 1.4, Vector3(0, 0.7, 0))
	for i in 4:
		var a := i * PI / 2 + PI / 4
		_bench(p, Vector3(cos(a) * 6.0, 0, sin(a) * 6.0), -a + PI / 2)
		_tree(p, Vector3(cos(a) * 7.6, 0, sin(a) * 7.6) * 0.0 + Vector3(cos(a + 0.4) * 7.8, 0, sin(a + 0.4) * 7.8), 1.0, i)
	var flowers := [Color("f28fb0"), Color("f7d354"), Color("ffffff"), Color("b88ae6")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 26:
		var a2 := rng.randf() * TAU
		var r := rng.randf_range(3.6, 8.3)
		var pos := Vector3(cos(a2) * r, 0.15, sin(a2) * r)
		if absf(pos.x) < 1.3 or absf(pos.z) < 1.3:
			continue
		Build.put(p, Build.sphere_mesh(0.22), pos, Build.mat(flowers[i % 4]), Vector3.ZERO, false)


func _bench(root: Node3D, pos: Vector3, yaw: float) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation.y = yaw
	root.add_child(b)
	var red := Color("e0483f")
	var blue := Color("3e5fa8")
	for i in 3:
		Build.box(b, Vector3(2.2, 0.07, 0.16), Vector3(0, 0.48, -0.2 + i * 0.2), red, false)
	for i in 2:
		Build.box(b, Vector3(2.2, 0.16, 0.06), Vector3(0, 0.75 + i * 0.22, -0.32), red, false)
	for x in [-0.95, 0.95]:
		Build.box(b, Vector3(0.08, 0.5, 0.5), Vector3(x, 0.25, 0), blue, false)
	Build.add_box_shape(b, Vector3(2.2, 0.9, 0.6), Vector3(0, 0.45, 0))


func _make_lamps() -> void:
	var spots := []
	var i := 0
	for x in [-52.5, -37.5, -22.5, -7.5, 7.5, 22.5, 37.5, 52.5]:
		spots.append(Vector3(x, 0, 5.9 if i % 2 == 0 else -5.9))
		i += 1
	for x in [-30.0, 30.0]:
		for z in [-24.0, 22.0]:
			spots.append(Vector3(x + (5.9 if z > 0 else -5.9), 0, z))
	spots.append(Vector3(-62, 0, 7.5))
	spots.append(Vector3(-62, 0, 24.5))
	for p in spots:
		var b := StaticBody3D.new()
		b.position = p
		add_child(b)
		Build.put(b, Build.cyl_mesh(0.07, 0.1, 4.4), Vector3(0, 2.2, 0), Build.mat(Color("3e5fa8"), 0.5))
		Build.put(b, Build.cyl_mesh(0.18, 0.22, 0.3), Vector3(0, 0.15, 0), Build.mat(Color("3e5fa8"), 0.5))
		Build.put(b, Build.cyl_mesh(0.3, 0.3, 0.06), Vector3(0, 4.45, 0), Build.mat(Color("3e5fa8"), 0.5))
		Build.put(b, Build.sphere_mesh(0.38), Vector3(0, 4.82, 0), lamp_mat)
		Build.add_cyl_shape(b, 0.15, 4.4, Vector3(0, 2.2, 0))
		var l := OmniLight3D.new()
		l.position = Vector3(0, 4.3, 0)
		l.omni_range = 12.0
		l.omni_attenuation = 1.2
		l.light_color = Color(1.0, 0.82, 0.55)
		l.shadow_enabled = false
		b.add_child(l)
		lamps.append(l)


func _tree(root: Node3D, pos: Vector3, scale_f: float, variant: int) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	b.scale = Vector3.ONE * scale_f
	root.add_child(b)
	var leaf := Build.mat(FOLIAGE[variant % FOLIAGE.size()])
	Build.put(b, Build.cyl_mesh(0.16, 0.24, 2.4), Vector3(0, 1.2, 0), Build.mat(Color("8a5a3c")))
	match variant % 3:
		0:
			Build.put(b, Build.sphere_mesh(1.7, 3.0), Vector3(0, 3.2, 0), leaf)
			Build.put(b, Build.sphere_mesh(1.2, 2.0), Vector3(0, 4.6, 0), leaf)
		1:
			Build.put(b, Build.sphere_mesh(1.5, 4.2), Vector3(0, 3.9, 0), leaf)
		_:
			Build.put(b, Build.sphere_mesh(1.4, 2.6), Vector3(-0.5, 3.0, 0), leaf)
			Build.put(b, Build.sphere_mesh(1.3, 2.4), Vector3(0.7, 3.4, 0.3), leaf)
			Build.put(b, Build.sphere_mesh(1.0, 1.8), Vector3(0, 4.4, -0.2), leaf)
	Build.add_cyl_shape(b, 0.3, 2.4, Vector3(0, 1.2, 0))


func _make_trees() -> void:
	var root := Node3D.new()
	root.name = "Trees"
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var placed: Array[Vector2] = []
	var feet := Layout.footprints()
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

func _make_npc(id: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 7919 + 13
	var n := Node3D.new()
	npc_root.add_child(n)
	var body := Node3D.new()
	n.add_child(body)
	var shirt := Color.from_hsv(rng.randf(), rng.randf_range(0.4, 0.65), 0.92)
	var pants: Color = [Color("3b4a7a"), Color("5a4636"), Color("2e2e3a"), Color("c94b45"), Color("4f7fc4")][rng.randi() % 5]
	var skin: Color = [Color("f2c9a8"), Color("d9a27e"), Color("a8714e"), Color("7a4e32")][rng.randi() % 4]
	var hair: Color = [Color("2b2220"), Color("6b4226"), Color("d8b45a"), Color("b7b7b7"), Color("a3402e")][rng.randi() % 5]
	var h := rng.randf_range(0.9, 1.08)
	body.scale = Vector3(1, h, 1)
	for x in [-0.11, 0.11]:
		Build.put(body, Build.capsule_mesh(0.11, 0.75), Vector3(x, 0.38, 0), Build.mat(pants))
	Build.put(body, Build.capsule_mesh(0.27, 0.85), Vector3(0, 1.05, 0), Build.mat(shirt))
	Build.put(body, Build.sphere_mesh(0.23), Vector3(0, 1.66, 0), Build.mat(skin))
	Build.put(body, Build.sphere_mesh(0.245, 0.3), Vector3(0, 1.79, -0.03), Build.mat(hair))
	for x in [-0.08, 0.08]:
		Build.put(body, Build.sphere_mesh(0.035), Vector3(x, 1.69, 0.2), Build.mat(Color("1d1d26")), Vector3.ZERO, false)
	if rng.randf() < 0.3:
		Build.put(body, Build.cyl_mesh(0.18, 0.2, 0.18), Vector3(0, 1.92, 0), Build.mat(shirt.darkened(0.3)))
		Build.put(body, Build.cyl_mesh(0.32, 0.32, 0.03), Vector3(0, 1.84, 0), Build.mat(shirt.darkened(0.3)))
	var bag := Node3D.new()
	body.add_child(bag)
	Build.box(bag, Vector3(0.3, 0.34, 0.16), Vector3(0.36, 0.62, 0.05), Color("d9b38c"), false, Vector3.ZERO, false)
	Build.put(bag, Build.sphere_mesh(0.07), Vector3(0.33, 0.82, 0.05), Build.mat(Color("6cc24a")), Vector3.ZERO, false)
	Build.put(bag, Build.cyl_mesh(0.04, 0.04, 0.1), Vector3(0.4, 0.84, 0.05), Build.mat(Color("e0a85a")), Vector3.ZERO, false)
	bag.visible = false
	var mood := Sprite3D.new()
	mood.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mood.pixel_size = 0.006
	mood.position = Vector3(0, 2.25, 0)
	mood.visible = false
	n.add_child(mood)
	return {"node": n, "body": body, "target": Vector3.ZERO, "yaw": 0.0, "phase": rng.randf() * 3.0, "bag": bag, "mood": mood, "mood_id": 0}


func apply_npcs(ids: PackedInt32Array, pos: PackedVector3Array, yaw: PackedFloat32Array, vis: PackedByteArray) -> void:
	var seen := {}
	for i in ids.size():
		var id := ids[i]
		seen[id] = true
		if not npc_views.has(id):
			var v := _make_npc(id)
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
	for id in npc_views.keys():
		if not seen.has(id):
			(npc_views[id]["node"] as Node).queue_free()
			npc_views.erase(id)


func _make_truck(kind: int) -> Node3D:
	var n := Node3D.new()
	truck_root.add_child(n)
	var cargo: Color = [Color("f39c3d"), Color("4fb36b"), Color("4f86d6"), Color("7d5fc4")][clampi(kind, 0, 3)]
	Build.box(n, Vector3(2.2, 2.0, 1.8), Vector3(0, 1.35, 1.9), Color("f7f7fa"))
	Build.put(n, Build.box_mesh(Vector3(2.0, 0.8, 0.1)), Vector3(0, 1.75, 2.82), Build.mat(Color("2a3450"), 0.2), Vector3.ZERO, false)
	Build.box(n, Vector3(2.3, 2.5, 3.8), Vector3(0, 1.65, -1.0), cargo)
	Build.box(n, Vector3(2.0, 0.3, 5.6), Vector3(0, 0.45, 0), Color("3a3a42"), false, Vector3.ZERO, false)
	for x in [-1.05, 1.05]:
		for z in [1.9, -0.4, -2.0]:
			Build.put(n, Build.cyl_mesh(0.42, 0.42, 0.35), Vector3(x, 0.42, z), Build.mat(Color("2b2b33")), Vector3(0, 0, PI / 2))
	var lbl: String = ["IMPORT", "LOCAL", "EXPORT", "OUR TRUCK"][clampi(kind, 0, 3)]
	for side in [-1.0, 1.0]:
		Build.label(n, lbl, Vector3(side * 1.17, 1.8, -1.0), 48, Color.WHITE, cargo.darkened(0.4), Vector3(0, side * PI / 2, 0))
	return n


func apply_trucks(ids: PackedInt32Array, pos: PackedVector3Array, yaw: PackedFloat32Array, kind: PackedByteArray) -> void:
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
	for l in s.get("lots", []):
		var def := Layout.lot_by_id(l["id"])
		if not def.is_empty():
			_set_lot_visual(def, l["kind"], float(l.get("progress", 0.0)))
	infra_view.apply(s)
	life.apply(s)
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
