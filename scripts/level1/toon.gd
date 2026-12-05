class_name Toon
extends RefCounted
## Small builders for props in the hall's rounded cartoon language: pillowy boxes (a sphere pulled out
## to a box, so every edge is round), discs, posts and flat matte colours.

static var _mats := {}
static var _boxes := {}


static func mat(hex: String, rough := 0.85) -> StandardMaterial3D:
	var key := "%s_%.2f" % [hex, rough]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(hex)
		m.roughness = rough
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		_mats[key] = m
	return _mats[key]


static func rounded_box_mesh(size: Vector3, r: float) -> ArrayMesh:
	r = minf(r, minf(size.x, minf(size.y, size.z)) * 0.5 - 0.001)
	var key := "%s_%.3f" % [size, r]
	if _boxes.has(key):
		return _boxes[key]
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 24
	sm.rings = 12
	var arr := sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var half := size / 2.0 - Vector3(r, r, r)
	for i in v.size():
		var p := v[i]
		v[i] = p * r + Vector3(signf(p.x) * half.x, signf(p.y) * half.y, signf(p.z) * half.z)
	arr[Mesh.ARRAY_VERTEX] = v
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_boxes[key] = am
	return am


static func box(parent: Node3D, pos: Vector3, size: Vector3, hex: String, r := 0.06, collide := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = rounded_box_mesh(size, r)
	mi.material_override = mat(hex)
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


static func cyl(parent: Node3D, pos: Vector3, r: float, h: float, hex: String, r_top := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r if r_top < 0.0 else r_top
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 20
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat(hex)
	mi.position = pos + Vector3(0, h / 2.0, 0)
	parent.add_child(mi)
	return mi


static func ball(parent: Node3D, pos: Vector3, r: float, hex: String, squash := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat(hex)
	mi.position = pos
	mi.scale = squash
	parent.add_child(mi)
	return mi


## Ground height under a point (the model's trimesh colliders), or fallback.
static func ground(space: PhysicsDirectSpaceState3D, x: float, z: float, from_y := 30.0, fallback := 0.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, from_y - 60.0, z))
	var hit := space.intersect_ray(q)
	return float(hit["position"].y) if hit else fallback
