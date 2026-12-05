class_name Npc
extends Node3D
## A City Hall character: sits at a desk, stands at a post or chats, or walks a route through the halls.
## Walkers steer round each other (passing on the right), stop for the player, open doors (the scene
## reads `opens_doors`), and pause at their stops. Everyone turns their head toward a player close by;
## people standing about give a wave the first time the player comes near.

enum Mode { SIT, STAND, WALK }

var mode := Mode.STAND
var body                       # Character (modular kit) or KitBody (ready-made pack)
var idle_clip := "Idle"
var route: Array = []          # [{p: Vector3, wait: float, clip: String, face: float (deg, or NAN)}]
var player: Node3D
var look_target: Node3D
var walkers: Array = []        # every walking Npc (for avoidance)
var opens_doors := false
var speed := 1.0

var _i := 0
var _wait := 0.0
var _yaw := 0.0
var _waved := false
var _wave_t := 0.0
var _blocked := 0.0
var _steer := Vector3.ZERO


func setup(r: Dictionary, m: int, clip := "Idle") -> Npc:
	body = KitBody.make(r) if r.has("kit") else Character.make(r)
	add_child(body)
	mode = m
	idle_clip = clip
	speed = body.walk_speed()
	opens_doors = m == Mode.WALK
	# something solid for the player to bump into
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.26 if m != Mode.SIT else 0.34
	cap.height = 1.7 if m != Mode.SIT else 1.3
	cs.shape = cap
	cs.position = Vector3(0, cap.height / 2, 0.0 if m != Mode.SIT else 0.12)
	sb.add_child(cs)
	add_child(sb)
	var start := "Walk" if m == Mode.WALK else clip
	body.play(start, 0.0, randf_range(0.93, 1.07) if m != Mode.WALK else 1.0, randf() * 6.0)
	return self


func face(yaw: float) -> void:
	_yaw = yaw
	rotation.y = yaw


func _physics_process(delta: float) -> void:
	_heads_up(delta)
	if mode != Mode.WALK or route.is_empty():
		return
	var tgt: Dictionary = route[_i]
	if _wait > 0.0:
		_wait -= delta
		if not is_nan(tgt.get("face", NAN)):
			_turn(deg_to_rad(tgt["face"]), delta, 4.0)
		if _wait <= 0.0:
			_i = (_i + 1) % route.size()
		return
	var to: Vector3 = tgt["p"] - global_position
	to.y = 0.0
	var stop: float = tgt.get("wait", 0.0)
	if to.length() < (0.22 if stop > 0.0 else 0.7):
		if stop > 0.0:
			_wait = stop * randf_range(0.85, 1.2)
			body.play(tgt.get("clip", "Idle"), 0.4)
		else:
			_i = (_i + 1) % route.size()
		return
	var dir := to.normalized()
	# stop for the player standing right in front
	if player:
		var pp := player.global_position - global_position
		pp.y = 0.0
		var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
		if pp.length() < 1.15 and fwd.dot(pp.normalized()) > 0.55:
			_blocked += delta
			body.play("Idle", 0.3)
			_turn(atan2(pp.x, pp.z), delta, 2.0)
			return
	_blocked = 0.0
	# pass other walkers on the right: push sideways, harder the closer they are
	var push := Vector3.ZERO
	for o: Npc in walkers:
		if o == self:
			continue
		var d := o.global_position - global_position
		d.y = 0.0
		var dl := d.length()
		if dl < 1.6 and dl > 0.001:
			var right := Vector3(-dir.z, 0, dir.x)
			var ahead := dir.dot(d / dl)
			if ahead > -0.2:
				push += (right * 0.9 - d / dl * 0.6) * (1.6 - dl) / 1.6 * (0.5 + ahead)
	_steer = _steer.lerp(push, 1.0 - exp(-4.0 * delta))
	var want_dir := (dir + _steer).normalized()
	_turn(atan2(want_dir.x, want_dir.z), delta, 5.0)
	var f := Vector3(sin(_yaw), 0, cos(_yaw))
	var k := clampf(f.dot(want_dir) * 1.3 - 0.1, 0.3, 1.0)
	global_position += f * speed * k * delta
	body.play("Walk", 0.3, k)


func _turn(want: float, delta: float, rate: float) -> void:
	_yaw = lerp_angle(_yaw, want, 1.0 - exp(-rate * delta))
	rotation.y = _yaw


func _heads_up(delta: float) -> void:
	if player == null:
		return
	var pp := player.global_position - global_position
	pp.y = 0.0
	var dist := pp.length()
	var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
	var in_front := dist > 0.01 and fwd.dot(pp / dist) > -0.1
	body.look_at_node(look_target, dist < 3.6 and in_front)
	if mode == Mode.STAND and idle_clip != "Talk":
		if _wave_t > 0.0:
			_wave_t -= delta
			if _wave_t <= 0.0:
				body.play(idle_clip, 0.5)
		elif not _waved and dist < 3.2 and fwd.dot(pp / maxf(dist, 0.01)) > 0.5:
			_waved = true
			_wave_t = 2.0
			body.play("Wave", 0.3)
		elif dist > 8.0:
			_waved = false
