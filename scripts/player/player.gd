class_name Player
extends CharacterBody3D
## First-person mayor. The camera follows the physics body with interpolation,
## so movement stays smooth on 60 Hz and high-refresh screens alike.

const WALK := 4.6
const SPRINT := 8.5
const ACCEL := 11.0
const AIR_ACCEL := 3.0
const JUMP := 4.8
const GRAVITY := 14.0
const EYE := 1.62

var cam: Camera3D
var yaw := 0.0
var pitch := 0.0
var sensitivity := 0.0022
var controls_enabled := true
var hover := false                 # screenshot poses above the ground stay put
var _bob := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.8
	cs.shape = shape
	cs.position.y = 0.9
	add_child(cs)
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50)
	cam = Camera3D.new()
	cam.top_level = true
	cam.fov = 74.0
	cam.near = 0.05
	cam.far = 900.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.current = true
	yaw = rotation.y
	rotation = Vector3.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and controls_enabled:
		yaw -= event.relative.x * sensitivity
		pitch = clampf(pitch - event.relative.y * sensitivity, deg_to_rad(-88), deg_to_rad(88))


func _physics_process(delta: float) -> void:
	if hover:
		return
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_y := Basis(Vector3.UP, yaw)
	var dir := basis_y * Vector3(input.x, 0, input.y)
	var spd := SPRINT if Input.is_action_pressed("sprint") and controls_enabled else WALK
	var target := dir * spd
	var a := ACCEL if is_on_floor() else AIR_ACCEL
	velocity.x = lerpf(velocity.x, target.x, 1.0 - exp(-a * delta))
	velocity.z = lerpf(velocity.z, target.z, 1.0 - exp(-a * delta))
	if is_on_floor():
		if controls_enabled and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if global_position.y < -10.0:
		global_position = Vector3(0, 1, 4)
		velocity = Vector3.ZERO


func _process(delta: float) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hspeed > 0.5:
		_bob += delta * hspeed * 1.9
	else:
		_bob = lerpf(_bob, round(_bob / PI) * PI, 1.0 - exp(-8.0 * delta))
	var bob := Vector3(0, absf(sin(_bob)) * 0.045, 0)
	var origin := get_global_transform_interpolated().origin
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), origin + Vector3(0, EYE, 0) + bob)


func look_dir() -> Vector3:
	return -cam.global_transform.basis.z


func eye_pos() -> Vector3:
	return cam.global_position
