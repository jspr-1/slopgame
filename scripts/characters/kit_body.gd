class_name KitBody
extends Node3D
## A ready-made character from Quaternius' Ultimate Animated Character Pack (CC0, assets/characters_kit),
## with the pack's own animations. Same interface as Character, so an Npc can drive either:
## play(), look_at_node(), walk_speed() and `clip`. Our clip names map onto the pack's clips.

const DIR := "res://assets/characters_kit/"
const SCALE := 0.55               # the pack is ~3.3 units tall
const WALK := 0.9                 # metres per second of the pack's Walk at SCALE (planted foot speed)
const CLIPS := {"Idle": "Idle", "IdleB": "Idle", "Talk": "Idle", "HandsBack": "Idle", "Walk": "Walk", "WalkFormal": "Walk",
	"Wave": "Victory", "Sit": "SitDown", "SitType": "SitDown", "SitTalk": "SitDown"}
# seated: the last frame of SitDown, lifted onto our 0.53 m chairs (short legs dangle) and moved forward
# so the hips land over the seat
const SIT_OFFSET := Vector3(0, 0.287, 0.17)

static var _scenes := {}

var recipe := {}
var anim: AnimationPlayer
var clip := ""
var _model: Node3D
var _held := false


static func make(r: Dictionary) -> KitBody:
	var k := KitBody.new()
	k.build(r)
	return k


func build(r: Dictionary) -> void:
	recipe = r
	var path: String = DIR + str(r["kit"]) + ".gltf"
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var ps := _scenes[path] as PackedScene
	if ps == null:
		push_error("KitBody: could not load %s (is it imported?)" % path)
		_model = Node3D.new()
		add_child(_model)
		anim = AnimationPlayer.new()
		add_child(anim)
		return
	_model = ps.instantiate()
	_model.scale = Vector3.ONE * SCALE
	add_child(_model)
	anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	for a in anim.get_animation_list():
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR if a in ["Idle", "Walk", "Run", "Walk_Carry"] else Animation.LOOP_NONE
	anim.playback_default_blend_time = 0.3
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	scale = Vector3.ONE * float(r.get("scale", 1.0))


func walk_speed() -> float:
	return WALK * scale.x


func play(name_: String, blend := 0.35, speed := 1.0, from := -1.0) -> void:
	if not anim.has_animation(CLIPS.get(name_, "Idle")) and not anim.has_animation("Idle"):
		clip = name_
		return
	if clip == name_ and (anim.is_playing() or _held):
		anim.speed_scale = speed
		return
	clip = name_
	var a: String = CLIPS.get(name_, "Idle")
	if not anim.has_animation(a):
		a = "Idle"
	if a == "SitDown":
		# hold the seated end pose
		_held = true
		_model.position = SIT_OFFSET
		anim.play(a, 0.0)
		anim.seek(anim.current_animation_length, true)
		anim.pause()
		return
	_held = false
	_model.position = Vector3.ZERO
	anim.play(a, blend)
	anim.speed_scale = speed
	if from >= 0.0:
		anim.seek(fmod(from, anim.current_animation_length), true)


## The pack's heads are part of one mesh with no separate look rig; they keep their own animation.
func look_at_node(_target: Node3D, _on: bool) -> void:
	pass
