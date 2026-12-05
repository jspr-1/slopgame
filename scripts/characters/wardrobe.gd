class_name Wardrobe
## Looks for the modular characters: palettes, fabrics, materials, and a recipe generator.
##
## A recipe is a Dictionary:
##   head: "head_A_open"        (A long jaw, B soft, C broad) x (open | closed smile)
##   hair: "hair_short" | ""    top: "top_blazer_shirt_m"   bottom: "bottom_trousers"   shoes: "shoes_oxford"
##   acc:  ["acc_glasses_round", "acc_watch", ...]
##   col:  { skin, hair, top, top2, bottom, shoe, sole, shoe2, trim, acc, tie, belt ... }  hex colours
##   fab:  { top: "knit", top2: "weave", bottom: "twill", ... }      optional fabric per slot
##   pat:  { top: ["floral", "#ffffff", 0.22] }                      optional pattern: mask, colour, tile (m)
##   scale: 1.0
## Every part is skinned to the same skeleton, so any combination works.

const SKIN := ["#f6d2b4", "#efc19c", "#e2a77f", "#c98b62", "#a86d48", "#82512f", "#5e3a22"]
const HAIR := ["#1f1a18", "#3b2a22", "#5a3a26", "#8a5a34", "#c98a4b", "#e3bd72", "#efd49a", "#b9b2a8", "#e8e4de", "#b5523b"]
const CLOTH := ["#2b3a5c", "#3f5f86", "#62b3d9", "#9fbad6", "#cfe0e3", "#f2f2f4", "#1d1d22", "#4a4a52", "#8d8d96",
		"#a27a4e", "#d9cbb8", "#ece0c8", "#e65a4b", "#c8443c", "#e8a33d", "#e8c13d", "#5f9e6e", "#3f7a5a", "#8fb08a",
		"#7a5a48", "#b07a5a", "#9a6fb0", "#e88fa6", "#f0b8c4"]
const TROUSERS := ["#2b3a5c", "#1d1d22", "#4a4a52", "#8d8d96", "#7a5a48", "#c9b48f", "#d9cbb8", "#3f5f86", "#5f6e4e"]

# fabric: [height map, tile (m), bump, groove shade, roughness, sheen]
const FABRICS := {
	"weave": ["h_weave", 0.045, 0.5, 0.10, 0.82, 0.22],
	"knit": ["h_knit", 0.05, 0.9, 0.16, 0.9, 0.3],
	"rib": ["h_rib", 0.06, 1.0, 0.18, 0.9, 0.3],
	"twill": ["h_twill", 0.06, 0.8, 0.16, 0.86, 0.2],
	"wool": ["h_wool", 0.07, 0.5, 0.12, 0.8, 0.2],
	"fleece": ["h_fleece", 0.12, 0.6, 0.12, 0.95, 0.35],
	"leather": ["h_leather", 0.08, 0.35, 0.06, 0.42, 0.15],
	"canvas": ["h_weave", 0.03, 0.7, 0.1, 0.85, 0.15],
	"hair": ["h_hair", 0.06, 0.9, 0.14, 0.5, 0.35],
	"silk": ["h_twill", 0.03, 0.2, 0.05, 0.4, 0.3],
}
const DEFAULT_FAB := {
	"tee": "knit", "longsleeve": "knit", "turtleneck": "rib", "sweater": "rib", "shirt": "weave", "shirt_short": "weave",
	"polo": "knit", "hoodie": "fleece", "blazer": "wool", "cardigan": "knit", "camp": "weave",
	"trousers": "wool", "jeans": "twill", "wide": "wool", "joggers": "fleece", "shorts": "twill", "skirt": "wool", "skirt_midi": "weave",
}

static var _tex := {}


static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load("res://assets/characters/tex/%s.png" % name)
	return _tex[name]


## Part names for a recipe, with the bare body pieces the garments do not cover.
static func part_names(r: Dictionary) -> Array:
	var names := ["body_neck", "body_hands", r.get("head", "head_A_open")]
	for k in ["hair", "top", "bottom", "shoes"]:
		var v: String = r.get(k, "")
		if v != "":
			names.append(v)
	for a in r.get("acc", []):
		names.append(a)
	var hidden := {}
	for n in names:
		var info: Dictionary = CharacterParts.PARTS.get(n, {})
		for h in info.get("hides", []):
			hidden[h] = true
	for b in ["body_arms", "body_legs"]:
		if not hidden.has(b):
			names.append(b)
	return names


static func _c(r: Dictionary, key: String, fallback: String) -> Color:
	return Color(r.get("col", {}).get(key, fallback))


static func cloth(color: Color, fabric: String, pat = null) -> ShaderMaterial:
	var f: Array = FABRICS.get(fabric, FABRICS["weave"])
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/character_cloth.gdshader")
	m.set_shader_parameter("color_a", color)
	m.set_shader_parameter("detail", tex(f[0]))
	m.set_shader_parameter("detail_tile", f[1])
	m.set_shader_parameter("detail_depth", f[2])
	m.set_shader_parameter("detail_shade", f[3])
	m.set_shader_parameter("roughness_v", f[4])
	m.set_shader_parameter("sheen", f[5])
	if pat is Array and pat.size() >= 2:
		m.set_shader_parameter("pattern", tex("p_" + str(pat[0])))
		m.set_shader_parameter("color_b", Color(pat[1]))
		m.set_shader_parameter("pattern_tile", pat[2] if pat.size() > 2 else 0.3)
		m.set_shader_parameter("pattern_on", 1.0)
	return m


static func std(color: Color, rough := 0.6, metal := 0.0, spec := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = spec
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	return m


static func _kind(part: String) -> String:
	# "top_blazer_shirt_m" -> "blazer", "bottom_skirt_midi" -> "skirt_midi"
	var p := part.split("_")
	if part.begins_with("top_"):
		return p[1] if p[1] != "shirt" or p.size() < 4 or p[2] != "short" else "shirt_short"
	return part.substr(part.find("_") + 1)


## The material for one surface, by the material name the part was modelled with.
static func material(slot: String, r: Dictionary) -> Material:
	var fab: Dictionary = r.get("fab", {})
	var pat: Dictionary = r.get("pat", {})
	match slot:
		"skin":
			var m := std(_c(r, "skin", SKIN[2]), 0.62, 0.0, 0.35)
			m.rim_enabled = true
			m.rim = 0.18
			m.rim_tint = 0.6
			return m
		"eye":
			return std(Color(0.02, 0.02, 0.025), 0.12, 0.0, 0.9)
		"eye_hl":
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(1, 1, 1)
			return m
		"brow":
			var cd: Dictionary = r.get("col", {})
			if cd.has("brow"):
				return std(Color(cd["brow"]), 0.7)
			var hc := _c(r, "hair", HAIR[1])
			return std(hc.darkened(0.35) if hc.v > 0.45 else hc, 0.7)
		"mouth":
			return std(Color("#5c2222"), 0.55, 0.0, 0.3)
		"teeth":
			return std(Color("#fbfaf6"), 0.35)
		"tongue":
			return std(Color("#e07c72"), 0.5)
		"hair", "hair2":
			var hc2 := _c(r, slot, r.get("col", {}).get("hair", HAIR[1]))
			return cloth(hc2, "hair")
		"top", "top2", "bottom", "acc", "acc2", "tie":
			var key := slot
			var default_fab := "weave"
			if slot == "top":
				default_fab = DEFAULT_FAB.get(_kind(r.get("top", "")), "weave")
			elif slot == "bottom":
				default_fab = DEFAULT_FAB.get(_kind(r.get("bottom", "")), "weave")
			elif slot == "top2":
				var t: String = r.get("top", "")
				default_fab = "weave" if t.contains("_shirt") or t.contains("_tie") else "knit"
			elif slot == "tie":
				default_fab = "silk"
			elif slot.begins_with("acc"):
				default_fab = "knit"
			var dflt := {"top": "#5f9e6e", "top2": "#f2f2f4", "bottom": "#2b3a5c", "acc": "#2f6fb0", "acc2": "#f2f2f4", "tie": "#7a2a2a"}[slot] as String
			return cloth(_c(r, key, dflt), fab.get(slot, default_fab), pat.get(slot))
		"shoe":
			var s: String = r.get("shoes", "")
			var leather := s.contains("oxford") or s.contains("boot") or s.contains("loafer") or s.contains("flat")
			return cloth(_c(r, "shoe", "#f2f2f2"), fab.get("shoe", "leather" if leather else "canvas"))
		"sole":
			return std(_c(r, "sole", "#f4f1ea"), 0.7)
		"shoe2":
			return std(_c(r, "shoe2", "#d0d0d8"), 0.6)
		"trim", "trim2":
			return std(_c(r, slot, "#2a2a2a" if slot == "trim" else "#f2f2f2"), 0.45)
		"belt":
			return std(_c(r, "belt", "#3b2a20"), 0.45)
		"metal":
			return std(_c(r, "metal", "#cfcfd4"), 0.25, 1.0)
		"gold":
			return std(_c(r, "gold", "#e2b13c"), 0.28, 1.0)
		"frame":
			return std(_c(r, "frame", "#2f2f33"), 0.3, 0.2)
		"lens":
			var m := StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.9, 0.95, 1.0, 0.16)
			m.roughness = 0.05
			m.metallic_specular = 1.0
			return m
		"paper":
			return std(_c(r, "paper", "#ffffff"), 0.8)
	return std(Color(0.8, 0.8, 0.8))


# ------------------------------------------------------------------ random recipes

const TOPS_M := ["tee", "longsleeve", "turtleneck", "sweater", "shirt", "shirt_short", "polo", "hoodie", "blazer_shirt", "blazer_tie", "blazer_tee", "camp_tee"]
const TOPS_F := ["tee", "longsleeve", "turtleneck", "sweater", "shirt", "hoodie", "blazer_tee", "blazer_shirt", "cardigan_tee", "camp_tee"]
const HAIR_M := ["short", "quiff", "curly", "messy", "buzz"]
const HAIR_F := ["bob", "long", "ponytail", "bun", "pixie", "curly"]


static func random(seed_: int, fem := -1, formal := -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var f := fem if fem >= 0 else rng.randi() % 2
	var fit := "f" if f == 1 else "m"
	var r := {}
	r["head"] = "head_%s_%s" % [["A", "C"][rng.randi() % 2] if f == 0 else "B", ["open", "closed"][rng.randi() % 2]]
	r["hair"] = "hair_" + (HAIR_F if f == 1 else HAIR_M)[rng.randi() % (HAIR_F if f == 1 else HAIR_M).size()]
	var tops := TOPS_F if f == 1 else TOPS_M
	var top: String = tops[rng.randi() % tops.size()]
	if formal == 1:
		top = ["blazer_shirt", "blazer_tee", "shirt"][rng.randi() % 3] if f == 1 else ["blazer_shirt", "blazer_tie", "shirt"][rng.randi() % 3]
	r["top"] = "top_%s_%s" % [top, fit]
	var bottoms := ["trousers", "jeans", "wide", "skirt", "skirt_midi"] if f == 1 else ["trousers", "jeans", "joggers", "shorts", "trousers"]
	r["bottom"] = "bottom_" + bottoms[rng.randi() % bottoms.size()]
	if top.begins_with("blazer") and formal == 1:
		r["bottom"] = "bottom_" + (["trousers", "skirt", "wide"][rng.randi() % 3] if f == 1 else "trousers")
	var shoes := ["sneaker", "runner", "loafer", "boot", "flat"] if f == 1 else ["sneaker", "runner", "oxford", "loafer", "workboot"]
	if r["top"].contains("blazer"):
		shoes = ["oxford", "loafer"] if f == 0 else ["flat", "boot", "loafer"]
	r["shoes"] = "shoes_" + shoes[rng.randi() % shoes.size()]
	var col := {}
	col["skin"] = SKIN[rng.randi() % SKIN.size()]
	col["hair"] = HAIR[rng.randi() % HAIR.size()]
	col["top"] = CLOTH[rng.randi() % CLOTH.size()]
	col["top2"] = ["#f2f2f4", "#1d1d22", "#cfe0e3", "#ece0c8"][rng.randi() % 4]
	col["bottom"] = TROUSERS[rng.randi() % TROUSERS.size()]
	if r["bottom"] == "bottom_jeans":
		col["bottom"] = ["#3f5f86", "#2f4a6e", "#7ea2c4"][rng.randi() % 3]
	if r["top"].contains("blazer") and rng.randf() < 0.5:
		col["bottom"] = col["top"]
	col["shoe"] = ["#f2f2f2", "#1c1c1c", "#e8c13d", "#e65a4b", "#2f6fb0", "#c58b56", "#8d8d96"][rng.randi() % 7]
	col["sole"] = ["#f4f1ea", "#c58b56", "#2d2d2d"][rng.randi() % 3]
	col["shoe2"] = ["#f2f2f2", "#1c1c1c", "#2f6fb0", "#e65a4b"][rng.randi() % 4]
	r["col"] = col
	var acc := []
	if rng.randf() < 0.3:
		acc.append(["acc_glasses_round", "acc_glasses_square"][rng.randi() % 2])
	if f == 1 and rng.randf() < 0.5:
		acc.append("acc_earrings")
	if rng.randf() < 0.4:
		acc.append("acc_watch")
	r["acc"] = acc
	if r["top"].contains("camp"):
		r["pat"] = {"top": ["floral", "#ffffff", 0.24]}
	r["scale"] = rng.randf_range(0.97, 1.03) * (0.95 if f == 1 else 1.0)
	return r
