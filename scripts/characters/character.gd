class_name Character
extends Node3D
## One modular character: the shared rig (assets/characters/characters.glb) keeping one part per slot,
## coloured from a recipe (see Wardrobe). Faces +Z. Clips: Idle, IdleB, Walk, Talk, HandsBack, Sit,
## SitType, Wave. Walk is in place at CharacterParts.WALK_SPEED metres a second (times the scale).

const GLB := "res://assets/characters/characters.glb"
static var _scene: PackedScene

var recipe := {}
var skeleton: Skeleton3D
var anim: AnimationPlayer
var clip := ""
var _look: LookAtModifier3D
var _look_on := 0.0
var _look_want := 0.0


static func make(r: Dictionary) -> Character:
	var c := Character.new()
	c.build(r)
	return c


func build(r: Dictionary) -> void:
	recipe = r
	if _scene == null:
		_scene = load(GLB)
	var inst: Node3D = _scene.instantiate()
	inst.name = "Model"
	add_child(inst)
	skeleton = inst.find_children("*", "Skeleton3D", true, false)[0]
	anim = inst.find_children("*", "AnimationPlayer", true, false)[0]
	var keep := {}
	for n in Wardrobe.part_names(r):
		keep[n] = true
	var mats := {}
	for mi: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if not keep.has(str(mi.name)):
			mi.get_parent().remove_child(mi)
			mi.free()
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i)
			var key := sm.resource_name if sm else "skin"
			if not mats.has(key):
				mats[key] = Wardrobe.material(key, r)
			mi.set_surface_override_material(i, mats[key])
	# an untucked top covers the waist of the trousers: cut that part away so it can never poke through
	var top: Dictionary = CharacterParts.PARTS.get(r.get("top", ""), {})
	if top.has("hem") and mats.has("bottom") and mats["bottom"] is ShaderMaterial:
		(mats["bottom"] as ShaderMaterial).set_shader_parameter("cut_above", float(top["hem"]) + 0.025)
	scale = Vector3.ONE * float(r.get("scale", 1.0))
	for a in anim.get_animation_list():
		anim.get_animation(a).loop_mode = Animation.LOOP_NONE if a == "Wave" else Animation.LOOP_LINEAR
	anim.playback_default_blend_time = 0.3


func walk_speed() -> float:
	return CharacterParts.WALK_SPEED * scale.x


func play(name_: String, blend := 0.35, speed := 1.0, from := -1.0) -> void:
	if clip == name_ and anim.is_playing():
		anim.speed_scale = speed
		return
	clip = name_
	anim.play(name_, blend)
	anim.speed_scale = speed
	if from >= 0.0:
		anim.seek(fmod(from, anim.current_animation_length), true)


## Turn the head toward a node (the player); amount fades in and out smoothly.
func look_at_node(target: Node3D, on: bool) -> void:
	if _look == null:
		_look = LookAtModifier3D.new()
		_look.bone_name = "head"
		_look.forward_axis = SkeletonModifier3D.BONE_AXIS_MINUS_Z
		_look.primary_rotation_axis = Vector3.AXIS_Y
		_look.use_angle_limitation = true
		_look.symmetry_limitation = true
		_look.primary_limit_angle = deg_to_rad(140.0)
		_look.primary_damp_threshold = 0.7
		_look.secondary_limit_angle = deg_to_rad(70.0)
		_look.secondary_damp_threshold = 0.7
		_look.duration = 0.45
		_look.transition_type = Tween.TRANS_SINE
		_look.influence = 0.0
		skeleton.add_child(_look)
	if target and _look.target_node.is_empty():
		_look.target_node = _look.get_path_to(target)
	_look_want = 0.85 if on else 0.0


func _process(delta: float) -> void:
	if _look:
		_look_on = move_toward(_look_on, _look_want, delta * 1.8)
		_look.influence = smoothstep(0.0, 1.0, _look_on)
		_look.active = _look_on > 0.001
