class_name ResKit
extends RefCounted
## The residential swap kit made in Blender (blender/residential/build.py): module meshes
## from the exported glb files, their tags and sockets from kit.json, and the game
## materials for each material slot and finish.
##
## Meshes carry material slots by name (wall, roof, trim, ...). One mesh serves every
## finish: a building swaps only the "wall" and "roof" materials.

const DIR := "res://assets/buildings/residential/"
const TEX := DIR + "textures/"

static var data := {}            # kit.json
static var _meshes := {}         # module name -> Mesh
static var _mats := {}           # key -> Material
static var _loaded := false
static var glass_mat: StandardMaterial3D


static func ensure() -> bool:
	if _loaded:
		return true
	var f := FileAccess.open(DIR + "kit.json", FileAccess.READ)
	if f == null:
		push_error("ResKit: kit.json missing")
		return false
	data = JSON.parse_string(f.get_as_text())
	var files := {}
	for n in data["modules"]:
		files[data["modules"][n]["file"]] = true
	for file in files:
		var ps: PackedScene = load(DIR + file)
		if ps == null:
			push_error("ResKit: cannot load " + file)
			continue
		var inst := ps.instantiate()
		_collect(inst)
		inst.free()
	_loaded = true
	return true


static func _collect(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		_meshes[String(n.name)] = (n as MeshInstance3D).mesh
	for c in n.get_children():
		_collect(c)


static func mesh(name: String) -> Mesh:
	return _meshes.get(name)


static func module(name: String) -> Dictionary:
	return data["modules"].get(name, {})


static func has(name: String) -> bool:
	return _meshes.has(name)


static func family(f: String) -> Dictionary:
	return data["families"][f]


## Every part that fits a socket type at a placement (ground / upper).
static func parts_for(socket: String, placement: String) -> Array:
	var out := []
	for n in data["modules"]:
		var m: Dictionary = data["modules"][n]
		if m["kind"] == "part" and m.get("socket", "") == socket and placement in m["placement"]:
			out.append(n)
	out.sort()
	return out


# ---------------------------------------------------------------- materials

static func _tex_mat(key: String, tex: String, rough := 0.85, tint := Color.WHITE, normal := 1.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + tex + "_a.png")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(TEX + tex + "_n.png")
	m.normal_scale = normal
	m.roughness = rough
	m.metallic_specular = 0.35
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m


static func _flat(key: String, c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.4
	_mats[key] = m
	return m


static func glass() -> StandardMaterial3D:
	if glass_mat == null:
		glass_mat = StandardMaterial3D.new()
		glass_mat.albedo_color = Color("5d7480")
		glass_mat.roughness = 0.06
		glass_mat.metallic = 0.35
		glass_mat.metallic_specular = 0.9
		glass_mat.emission_enabled = true
		glass_mat.emission = Color(1.0, 0.78, 0.48)
		glass_mat.emission_energy_multiplier = 0.0
	return glass_mat


## Night glow of windows (0 by day, 1 at night). The world calls this from set_time.
static func set_night(f: float) -> void:
	glass().emission_energy_multiplier = f * 1.6


## Material for a slot of a building with the given wall finish, roof and door colour.
static func material(slot: String, finish: String, roof: String, door_col: Color) -> Material:
	if finish.begins_with("gc_"):
		var paint := Color.TRANSPARENT
		match slot:
			"wall":
				paint = {"gc_render_white": Color("f5e6ca"), "gc_render_yellow": Color("edc57d"), "gc_timber_grey": Color("a4c7b5")}.get(finish, Color("f5e6ca"))
			"timber": paint = Color("bd8259")
			"trim": paint = Color("ebd5a7")
			"frame", "metal": paint = Color("364853")
			"fabric", "pot": paint = Color("d87c61")
			"roof": paint = Color("586d78")
			"leaf": paint = Color("75a46d")
		if paint.a > 0.0:
			var mat := _flat("gc_paint|" + paint.to_html(), paint, 0.88)
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			return mat
	match slot:
		"wall":
			return _tex_mat("w|" + finish, finish, 0.88)
		"roof":
			return _tex_mat("r|" + roof, roof, 0.7 if roof == "roof_seam" else 0.85)
		"membrane":
			return _tex_mat("membrane", "roof_flat", 0.9, Color(0.85, 0.85, 0.85))
		"plinth":
			return _tex_mat("plinth", "stone", 0.9, Color(0.72, 0.7, 0.66))
		"trim":
			return _tex_mat("trim", "stone", 0.8)
		"timber":
			return _tex_mat("timber", "timber", 0.75)
		"bark":
			return _tex_mat("bark", "timber", 0.95, Color(0.45, 0.36, 0.3))
		"brickg":
			return _tex_mat("brickg", "brick_garden", 0.9)
		"paving":
			return _tex_mat("paving", "paving", 0.9)
		"cobble":
			return _tex_mat("cobble", "cobble", 0.92)
		"gravel":
			return _tex_mat("gravel", "gravel", 0.95)
		"grass":
			return _tex_mat("grass", "grass", 0.95)
		"soil":
			return _tex_mat("soil", "soil", 0.98)
		"glass":
			return glass()
		"glow":
			return Kit.material(Kit.GLOW)
		"door":
			return _flat("door|" + door_col.to_html(), door_col, 0.55)
		"frame":
			return _flat("frame", Color("2b2d2f"), 0.5)
		"metal":
			return _flat("metal", Color("2e3133"), 0.35, 0.6)
		"leaf":
			var m := _flat("leaf", Color("5d7f3a"), 0.9)
			m.backlight_enabled = true
			m.backlight = Color(0.22, 0.3, 0.1)
			return m
		"flower":
			return _flat("flower", Color("b88ad0"), 0.8)
		"flowerw":
			return _flat("flowerw", Color("f1efe6"), 0.8)
		"fabric":
			return _flat("fabric", Color("efe8d8"), 0.9)
		"pot":
			return _flat("pot", Color("b5653f"), 0.85)
		"hay":
			return _flat("hay", Color("d7b55e"), 0.95)
	return _flat("?" + slot, Color.MAGENTA)
