class_name CargoHubView
extends Node3D
## One cargo hub level (scenes/cargo/hub_lN.tscn). The GLB holds the shell, the office (the only
## interior), collision and the named markers; this script tunes it for the game: small parts fade
## out at distance, the office gets a ceiling light, windows glow at night like the town's.

@export var level := 1

var _glass: Array[StandardMaterial3D] = []


func _ready() -> void:
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name.ends_with("_detail"):
			mi.visibility_range_end = 60.0
			mi.visibility_range_end_margin = 6.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m is StandardMaterial3D and String(m.resource_name) == "cargo_glass":
				var g := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				g.emission_enabled = true
				g.emission = Color(1.0, 0.8, 0.5)
				g.emission_energy_multiplier = 0.0
				mi.set_surface_override_material(s, g)
				_glass.append(g)
	var desk := marker("M_desk")
	if desk:
		var light := OmniLight3D.new()
		light.position = desk.position + Vector3(0, 1.9, 0.8)
		light.omni_range = 6.0
		light.light_energy = 0.9
		light.light_color = Color(1.0, 0.9, 0.75)
		add_child(light)


func marker(n: String) -> Node3D:
	return find_child(n, true, false) as Node3D


func _process(_d: float) -> void:
	var e := Kit.material(Kit.WINDOW).emission_energy_multiplier
	for g in _glass:
		g.emission_energy_multiplier = e
