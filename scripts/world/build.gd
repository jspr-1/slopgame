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
	m.metallic_specular = 0.3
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


## A box with softly rounded edges (so small props catch the light like the buildings do).
static func box_mesh(size: Vector3) -> Mesh:
	var key := "box|%s" % size
	if not _meshes.has(key):
		var k := Kit.new()
		k.box(size, Vector3.ZERO, Color.WHITE, Kit.MATTE, clampf(minf(size.x, minf(size.y, size.z)) * 0.15, 0.004, 0.04))
		_meshes[key] = k.to_mesh()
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


## Text in the world. fit (metres) is the largest it may get: it shrinks to stay on its sign.
## A plate colour gives it its own backing board, sized to the text. Labels with a fit or a
## plate are printed flat on their surface: no outline, lit like paint.
static func label(parent: Node3D, text: String, pos: Vector3, size := 96, color := Color.WHITE, outline := Color(0.15, 0.2, 0.35), rot := Vector3.ZERO, fit := Vector2.ZERO, plate := Color(0, 0, 0, 0)) -> SignLabel:
	var l := SignLabel.new()
	l.text = text
	# render glyphs at a large size and scale them down, so text stays crisp up close
	l.font_size = maxi(size, 64)
	l.base_pixel = 0.01 * size / float(l.font_size)
	l.fit = fit
	l.plate_color = plate
	l.modulate = color
	l.outline_modulate = outline
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	if fit != Vector2.ZERO or plate.a > 0.0:
		l.outline_size = 0
		l.shaded = true
	else:
		l.outline_size = int(18.0 * l.font_size / float(size))
		l.shaded = false
	l.position = pos
	l.rotation = rot
	l.double_sided = fit == Vector2.ZERO and plate.a <= 0.0
	parent.add_child(l)
	l.refit()
	return l


## A small board with writing on it. `pos` is the centre of the board's back face, where it
## touches the wall; the writing shrinks to stay inside the board.
static func sign(parent: Node3D, text: String, pos: Vector3, board: Vector2, board_color: Color, color := Color.WHITE, rot := Vector3.ZERO, depth := 0.03) -> SignLabel:
	var off := Basis.from_euler(rot) * Vector3(0, 0, depth + 0.004)
	var l := label(parent, text, pos + off, 64, color, Color(0, 0, 0, 0), rot, board - Vector2(0.16, 0.1), board_color)
	l.plate_size = board
	l.plate_depth = depth
	l.refit()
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
	var k := Kit.new()
	Models.shell(k, b, size, wall, door_w, door_h)
	# plinth, cornice and a parapet roof in the roof colour
	k.box(Vector3(size.x + 0.12, 0.5, size.z + 0.12), Vector3(0, 0.25, 0), Models.STONE, Kit.MATTE, 0.03)
	k.box(Vector3(size.x + 0.5, 0.35, size.z + 0.5), Vector3(0, size.y + 0.17, 0), roof, Kit.SATIN, 0.06)
	Models.parapet(k, size.x + 0.5, size.z + 0.5, size.y + 0.35, 0.45, roof, roof.lightened(0.25), Color("a3a39f"), 0.25)
	for p in [Vector3(-size.x / 4, size.y + 0.35, -size.z / 4), Vector3(size.x / 4, size.y + 0.35, -size.z / 4)]:
		k.roof_vent(p, Color("e5e7ea"), 2)
	# panel joints on the outside walls
	for side in 4:
		k.push(Vector3.ZERO, side * PI / 2)
		var span := size.x if side % 2 == 0 else size.z
		var depth := size.z if side % 2 == 0 else size.x
		var x := -span / 2 + 2.0
		while x < span / 2 - 0.5:
			if side != 0:   # the front stays clean for windows and signs
				k.box(Vector3(0.12, size.y - 0.55, 0.06), Vector3(x, 0.5 + (size.y - 0.5) / 2, depth / 2 + 0.03), wall.darkened(0.05), Kit.MATTE, 0.015)
			x += 2.0
		k.box(Vector3(span + 0.02, 0.12, 0.08), Vector3(0, size.y * 0.62, depth / 2 + 0.04), wall.darkened(0.08), Kit.MATTE, 0.02)
		k.pop()
	for sd in [-1.0, 1.0]:
		Models.downpipe(k, sd * (size.x / 2 + 0.08), size.z / 2 - 0.3, size.y)
		k.wall_lamp(Vector3(sd * (door_w / 2 + 0.6), door_h + 0.3, size.z / 2 + 0.02))
	k.commit(b, "Shell")
	add_box_shape(b, Vector3(size.x + 0.5, 0.35, size.z + 0.5), Vector3(0, size.y + 0.17, 0))
