extends Node3D
## Asset preview for the cargo kit: loads GLBs or scenes, frames cameras, saves screenshots.
## godot -- --assets=res://a.glb,res://b.glb --shots=x,y,z,tx,ty,tz;... --out=/tmp/p --spacing=70

var _shots: Array = []
var _out := "/tmp/cargo_preview"
var _cam: Camera3D
var _i := 0
var _wait := 0


func _ready() -> void:
	var assets: PackedStringArray = []
	var spacing := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--assets="):
			assets = a.substr(9).split(",")
		elif a.begins_with("--shots="):
			for s in a.substr(8).split(";"):
				var f := s.split_floats(",")
				if f.size() >= 6:
					_shots.append(f)
		elif a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--spacing="):
			spacing = a.substr(10).to_float()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.78, 0.93)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.88)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("7fae57")
	ground.material_override = gm
	ground.position.y = -0.01
	add_child(ground)
	var road := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(600, 0.04, 7.0)
	road.mesh = bm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color("5f6670")
	road.material_override = rm
	road.position = Vector3(0, 0.0, 5.7)
	add_child(road)
	for i in assets.size():
		var res = load(assets[i])
		if res is PackedScene:
			var n: Node3D = (res as PackedScene).instantiate()
			n.position.x = i * spacing
			add_child(n)
	_cam = Camera3D.new()
	_cam.fov = 50
	_cam.far = 1500
	add_child(_cam)
	DirAccess.make_dir_recursive_absolute(_out)


func _process(_d: float) -> void:
	if _i >= _shots.size():
		get_tree().quit()
		return
	var s: PackedFloat64Array = _shots[_i]
	_cam.position = Vector3(s[0], s[1], s[2])
	_cam.look_at(Vector3(s[3], s[4], s[5]))
	if s.size() >= 7:
		_cam.fov = s[6]
	_wait += 1
	if _wait < 6:
		return
	_wait = 0
	get_viewport().get_texture().get_image().save_png("%s/shot_%02d.png" % [_out, _i])
	print("PREVIEW shot ", _i)
	_i += 1
