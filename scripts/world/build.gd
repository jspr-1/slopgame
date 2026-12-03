class_name Build
extends RefCounted
## Small helpers to make the soft, clay-like low-poly look out of primitive shapes.

static var _mats := {}
static var _meshes := {}


static func mat(color: Color, rough := 0.85, emission := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), rough, emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic_specular = 0.25
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.7
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


static func glass(color: Color) -> StandardMaterial3D:
	var key := "glass|" + color.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 0.8
	_mats[key] = m
	return m


static func box_mesh(size: Vector3) -> BoxMesh:
	var key := "box|%s" % size
	if not _meshes.has(key):
		var m := BoxMesh.new()
		m.size = size
		_meshes[key] = m
	return _meshes[key]


static func sphere_mesh(r: float, h := -1.0) -> SphereMesh:
	if h < 0:
		h = r * 2.0
	var key := "sph|%.2f|%.2f" % [r, h]
	if not _meshes.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = h
		m.radial_segments = 24
		m.rings = 12
		_meshes[key] = m
	return _meshes[key]


static func cyl_mesh(top: float, bottom: float, h: float, segs := 16) -> CylinderMesh:
	var key := "cyl|%.2f|%.2f|%.2f|%d" % [top, bottom, h, segs]
	if not _meshes.has(key):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = h
		m.radial_segments = segs
		m.rings = 1
		_meshes[key] = m
	return _meshes[key]


static func capsule_mesh(r: float, h: float) -> CapsuleMesh:
	var key := "cap|%.2f|%.2f" % [r, h]
	if not _meshes.has(key):
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = h
		m.radial_segments = 16
		m.rings = 6
		_meshes[key] = m
	return _meshes[key]


static func prism_mesh(size: Vector3) -> PrismMesh:
	var key := "prism|%s" % size
	if not _meshes.has(key):
		var m := PrismMesh.new()
		m.size = size
		_meshes[key] = m
	return _meshes[key]


static func put(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = material
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A box. If the parent is a StaticBody3D and collide is true, it gets a matching collision shape.
static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, collide := false, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := put(parent, box_mesh(size), pos, mat(color), rot, shadow)
	if collide:
		add_box_shape(parent, size, pos, rot)
	return mi


static func add_box_shape(parent: Node3D, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	if not parent is CollisionObject3D:
		return
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	cs.rotation = rot
	parent.add_child(cs)


static func add_cyl_shape(parent: Node3D, r: float, h: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	cs.position = pos
	parent.add_child(cs)


static func label(parent: Node3D, text: String, pos: Vector3, size := 96, color := Color.WHITE, outline := Color(0.15, 0.2, 0.35), rot := Vector3.ZERO) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = color
	l.outline_modulate = outline
	l.outline_size = 18
	l.position = pos
	l.rotation = rot
	l.shaded = false
	l.double_sided = false
	parent.add_child(l)
	return l


## A static building root placed and turned in the world.
static func body_at(parent: Node3D, pos2: Vector2, rot: float, name := "") -> StaticBody3D:
	var b := StaticBody3D.new()
	if name != "":
		b.name = name
	b.position = Vector3(pos2.x, 0, pos2.y)
	b.rotation.y = rot
	parent.add_child(b)
	return b


## Hollow building (walls with a door gap at +Z, flat roof) that the player can walk into.
static func hollow(b: StaticBody3D, size: Vector3, wall: Color, roof: Color, door_w := 2.6, door_h := 3.0) -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	var t := 0.4
	box(b, Vector3(w, h, t), Vector3(0, h / 2, -d / 2 + t / 2), wall, true)
	box(b, Vector3(t, h, d), Vector3(-w / 2 + t / 2, h / 2, 0), wall, true)
	box(b, Vector3(t, h, d), Vector3(w / 2 - t / 2, h / 2, 0), wall, true)
	var seg := (w - door_w) / 2.0
	box(b, Vector3(seg, h, t), Vector3(-(door_w / 2 + seg / 2), h / 2, d / 2 - t / 2), wall, true)
	box(b, Vector3(seg, h, t), Vector3(door_w / 2 + seg / 2, h / 2, d / 2 - t / 2), wall, true)
	box(b, Vector3(door_w, h - door_h, t), Vector3(0, door_h + (h - door_h) / 2, d / 2 - t / 2), wall, true)
	box(b, Vector3(w + 0.8, 0.45, d + 0.8), Vector3(0, h + 0.22, 0), roof, true)
	# floor and ceiling inside
	box(b, Vector3(w - 2 * t, 0.04, d - 2 * t), Vector3(0, 0.02, 0), Color("ece6da"), false, Vector3.ZERO, false)
	box(b, Vector3(door_w, 0.04, t), Vector3(0, 0.02, d / 2 - t / 2), Color("ece6da"), false, Vector3.ZERO, false)
	# ceiling so the roof's underside is light
	box(b, Vector3(w - 2 * t, 0.1, d - 2 * t), Vector3(0, h - 0.05, 0), wall.lightened(0.3), false, Vector3.ZERO, false)
