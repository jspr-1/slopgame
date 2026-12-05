class_name CargoVehicle
extends Node3D
## A cargo company vehicle (scenes/cargo/*.tscn). Wheels roll with the distance driven and the
## front pivots steer; small parts fade out at distance. The semi scene holds the tractor and,
## as a separate top-level child, the trailer that the world places from the trailer's yaw.

@export var asset := "van"

var wheels: Array = []        # [Node3D, radius]
var pivots: Array[Node3D] = []
var trailer: CargoVehicle
var last := Vector3.INF
var last_yaw := 0.0


func _ready() -> void:
	var spec: Dictionary = CargoData.VEHICLES.get(asset, {})
	var r: float = spec.get("wheel_r", 0.45)
	for n in find_children("W_*", "Node3D", true, false):
		if n.name.ends_with("_steer"):
			pivots.append(n)
		elif n is MeshInstance3D:
			wheels.append([n, r])
	for n in find_children("*_detail", "MeshInstance3D", true, false):
		(n as MeshInstance3D).visibility_range_end = 55.0
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in get_children():
		if c is CargoVehicle:
			trailer = c
			trailer.top_level = true


## Rolls the wheels by a signed distance and turns the front wheels.
func roll(dist: float, steer: float) -> void:
	for w in wheels:
		(w[0] as Node3D).rotate_x(dist / float(w[1]))
	for p in pivots:
		p.rotation.y = lerp_angle(p.rotation.y, steer, 0.3)


## Follows the sim: position and yaw of the reference point (and the trailer's yaw).
func follow(pos: Vector3, yaw: float, tyaw: float) -> void:
	var spec: Dictionary = CargoData.VEHICLES.get(asset, {})
	if last != Vector3.INF:
		var mv := pos - last
		mv.y = 0.0
		var f := Vector3(sin(yaw), 0, cos(yaw))
		var ds := mv.dot(f)
		var steer := 0.0
		if absf(ds) > 0.002:
			steer = clampf(atan(float(spec.get("wb", 3.0)) * angle_difference(last_yaw, yaw) / ds), -0.6, 0.6)
		roll(ds, steer)
		if trailer:
			var tf := Vector3(sin(tyaw), 0, cos(tyaw))
			trailer.roll(mv.dot(tf), 0.0)
	last = pos
	last_yaw = yaw
	position = pos
	rotation.y = yaw
	if trailer:
		var lt: float = CargoData.VEHICLES["semi_trailer"]["lt"]
		var tf2 := Vector3(sin(tyaw), 0, cos(tyaw))
		trailer.global_transform = Transform3D(Basis(Vector3.UP, tyaw), pos - tf2 * lt)
