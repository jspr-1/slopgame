class_name Kit
extends RefCounted
## Procedural model kit: bevelled boxes, lathed shapes, tubes, faceted blobs and flat
## polygons, all merged into a few vertex-coloured meshes per model.
##
## A model is built in local space with a Kit instance, then commit() turns it into one
## MeshInstance3D per material class (matte, satin, metal, glass, window, glow, ...),
## so a whole detailed building costs a handful of draw calls. Colours live in the
## vertices, so there are no textures and nothing gets blurry up close.

## Material classes. Each is one shared material for the whole game.
const MATTE := "matte"      # painted render, concrete, plastic
const SATIN := "satin"      # painted metal, tiles, enamel
const METAL := "metal"      # steel, chrome, railings
const GLASS := "glass"      # reflective glazing that never lights up
const WINDOW := "window"    # glazing that glows warm at night
const CLEAR := "clear"      # see-through glass (shop fronts, greenhouse)
const GLOW := "glow"        # lamp heads, signs: glow at night
const LEAF := "leaf"        # foliage: matte with a little translucency feel
const TIMBER := "timber"    # wood with procedural grain (Surfaces)
const SLATE := "slate"      # stone with mottling and fine veins (Surfaces)
const FACET := "facet"      # dark brushed-metal panels (Surfaces)
const BRONZE := "bronze"    # satin bronze trim (Surfaces)

static var _mats := {}
static var _templates := {}

var _data := {}             # class -> {v, n, c, i}
var _stack: Array[Transform3D] = [Transform3D.IDENTITY]


# ---------------------------------------------------------------- materials

## The shared material for a class. World changes WINDOW/GLOW emission for day and night.
static func material(cls: String) -> Material:
	if _mats.has(cls):
		return _mats[cls]
	var surf: Dictionary = {TIMBER: Surfaces.WOOD, SLATE: Surfaces.STONE, FACET: Surfaces.FACET, BRONZE: Surfaces.BRONZE}
	if surf.has(cls):
		_mats[cls] = Surfaces.make(surf[cls])
		return _mats[cls]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = Color.WHITE
	m.metallic_specular = 0.35
	match cls:
		MATTE:
			m.roughness = 0.82
		SATIN:
			m.roughness = 0.42
			m.metallic_specular = 0.5
		METAL:
			m.roughness = 0.3
			m.metallic = 0.65
		GLASS:
			m.roughness = 0.06
			m.metallic = 0.35
			m.metallic_specular = 0.9
		WINDOW:
			m.roughness = 0.08
			m.metallic = 0.3
			m.metallic_specular = 0.9
			m.emission_enabled = true
			m.emission = Color(1.0, 0.8, 0.5)
			m.emission_energy_multiplier = 0.0
		CLEAR:
			m.roughness = 0.04
			m.metallic_specular = 0.9
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		GLOW:
			m.roughness = 0.3
			m.emission_enabled = true
			m.emission = Color(1.0, 0.86, 0.62)
			m.emission_energy_multiplier = 0.0
		LEAF:
			m.roughness = 0.9
			m.metallic_specular = 0.2
			m.backlight_enabled = true
			m.backlight = Color(0.25, 0.32, 0.12)
	_mats[cls] = m
	return m


# ---------------------------------------------------------------- transform stack

## Work in a local frame: everything added until pop() is placed through it.
func push(pos: Vector3, rot_y := 0.0, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot) if rot != Vector3.ZERO else Basis(Vector3.UP, rot_y)
	_stack.append(_stack[-1] * Transform3D(b, pos))


func push_xf(xf: Transform3D) -> void:
	_stack.append(_stack[-1] * xf)


func pop() -> void:
	if _stack.size() > 1:
		_stack.pop_back()


func _buf(cls: String) -> Dictionary:
	if not _data.has(cls):
		_data[cls] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	return _data[cls]


func _append(cls: String, t: Array, xf: Transform3D, color: Color) -> void:
	var d := _buf(cls)
	var v: PackedVector3Array = d["v"]
	var n: PackedVector3Array = d["n"]
	var c: PackedColorArray = d["c"]
	var idx: PackedInt32Array = d["i"]
	var base := v.size()
	var tv: PackedVector3Array = t[0]
	var tn: PackedVector3Array = t[1]
	var ti: PackedInt32Array = t[2]
	var full := _stack[-1] * xf
	var nb := full.basis.inverse().transposed()
	for k in tv.size():
		v.append(full * tv[k])
		n.append((nb * tn[k]).normalized())
		c.append(color)
	for k in ti.size():
		idx.append(base + ti[k])
	# reflected transforms flip the winding
	if full.basis.determinant() < 0.0:
		for k in range(idx.size() - ti.size(), idx.size(), 3):
			var tmp := idx[k + 1]
			idx[k + 1] = idx[k + 2]
			idx[k + 2] = tmp
	d["v"] = v
	d["n"] = n
	d["c"] = c
	d["i"] = idx


# ---------------------------------------------------------------- primitives

## A box with rounded edges. bevel < 0 picks one from the size.
func box(size: Vector3, pos: Vector3, color: Color, cls := MATTE, bevel := -1.0, rot := Vector3.ZERO) -> void:
	if bevel < 0.0:
		bevel = clampf(minf(size.x, minf(size.y, size.z)) * 0.18, 0.006, 0.05)
	_append(cls, _rbox(size, bevel), Transform3D(Basis.from_euler(rot), pos), color)


## A box from corner to corner (handy for frames and trims).
func box_ab(a: Vector3, b: Vector3, color: Color, cls := MATTE, bevel := -1.0) -> void:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	box(hi - lo, (lo + hi) / 2.0, color, cls, bevel)


## A shape turned on a lathe around +Y. profile: Array of Vector2(radius, y), bottom to top.
func lathe(profile: Array, pos: Vector3, color: Color, cls := MATTE, segs := 16, rot := Vector3.ZERO, scale := Vector3.ONE) -> void:
	var xf := Transform3D(Basis.from_euler(rot).scaled(scale), pos)
	_append(cls, _lathe(profile, segs), xf, color)


func cyl(r: float, h: float, pos: Vector3, color: Color, cls := MATTE, segs := 16, rot := Vector3.ZERO, bevel := -1.0) -> void:
	if bevel < 0.0:
		bevel = clampf(minf(r, h) * 0.15, 0.004, 0.04)
	var p: Array
	if bevel > 0.0005:
		var b := bevel
		p = [Vector2(0, -h / 2), Vector2(r - b, -h / 2), Vector2(r - b * 0.3, -h / 2 + b * 0.3), Vector2(r, -h / 2 + b),
			Vector2(r, h / 2 - b), Vector2(r - b * 0.3, h / 2 - b * 0.3), Vector2(r - b, h / 2), Vector2(0, h / 2)]
	else:
		p = [Vector2(0, -h / 2), Vector2(r, -h / 2), Vector2(r, h / 2), Vector2(0, h / 2)]
	lathe(p, pos, color, cls, segs, rot)


## A round bar from a to b.
func tube(a: Vector3, b: Vector3, r: float, color: Color, cls := METAL, segs := 8) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.0001:
		return
	var y := d / l
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var xf := Transform3D(Basis(x, y, z), (a + b) / 2.0)
	var key := "tube|%d" % segs
	if not _templates.has(key):
		_templates[key] = _lathe([Vector2(0, -0.5), Vector2(1, -0.5), Vector2(1, 0.5), Vector2(0, 0.5)], segs)
	xf.basis = xf.basis.scaled_local(Vector3(r, l, r))
	_append(cls, _templates[key], xf, color)


## A soft faceted blob (foliage, bushes, rocks). jitter makes it irregular.
func blob(radius: Vector3, pos: Vector3, color: Color, cls := LEAF, detail := 1, seed := 0, jitter := 0.12) -> void:
	_append(cls, _ico(detail, seed, jitter), Transform3D(Basis.from_scale(radius), pos), color)


func sphere(r: float, pos: Vector3, color: Color, cls := MATTE, detail := 2) -> void:
	_append(cls, _ico(detail, 0, 0.0, true), Transform3D(Basis.from_scale(Vector3.ONE * r), pos), color)


## A flat polygon (convex, points in order). Two-sided if both is true.
func poly(pts: Array, color: Color, cls := MATTE, both := false) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var i := PackedInt32Array()
	var nrm: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	for p in pts:
		v.append(p)
		n.append(-nrm)
	for k in range(1, pts.size() - 1):
		i.append_array([0, k, k + 1])
	_append(cls, [v, n, i], Transform3D.IDENTITY, color)
	if both:
		var rv := pts.duplicate()
		rv.reverse()
		poly(rv, color, cls, false)


## A prism: the polygon `pts` (in the XY plane, convex, clockwise seen from +Z) extruded along Z.
func extrude(pts: Array, depth: float, pos: Vector3, color: Color, cls := MATTE, rot_y := 0.0) -> void:
	push(pos, rot_y)
	var f: Array = []
	var bk: Array = []
	for p in pts:
		f.append(Vector3(p.x, p.y, depth / 2))
		bk.append(Vector3(p.x, p.y, -depth / 2))
	var fr := f.duplicate()
	poly(fr, color, cls)
	var br := bk.duplicate()
	br.reverse()
	poly(br, color, cls)
	for k in pts.size():
		var k2 := (k + 1) % pts.size()
		poly([bk[k], bk[k2], f[k2], f[k]], color, cls)
	pop()


# ---------------------------------------------------------------- composite helpers

## A window set into a wall that faces +Z at z = 0: frame, mullions, sill, glass.
## style: 0 plain, 1 cross (four panes), 2 tall split, 3 storefront (no sill, many mullions)
func window(w: float, h: float, pos: Vector3, frame: Color, cls := WINDOW, style := 1, glass := Color("9fc4cf"), sill := true) -> void:
	push(pos)
	var t := 0.08 if style != 3 else 0.07
	var d := 0.12
	box(Vector3(w - 0.04, h - 0.04, 0.02), Vector3(0, 0, 0.012), glass, cls, 0.0)
	box(Vector3(w, t, d), Vector3(0, h / 2 - t / 2, d / 2), frame)
	box(Vector3(w, t, d), Vector3(0, -h / 2 + t / 2, d / 2), frame)
	box(Vector3(t, h, d), Vector3(-w / 2 + t / 2, 0, d / 2), frame)
	box(Vector3(t, h, d), Vector3(w / 2 - t / 2, 0, d / 2), frame)
	var mt := 0.045
	match style:
		1:
			box(Vector3(mt, h - t, 0.06), Vector3(0, 0, 0.045), frame)
			box(Vector3(w - t, mt, 0.06), Vector3(0, h * 0.12, 0.045), frame)
		2:
			box(Vector3(mt, h - t, 0.06), Vector3(0, 0, 0.045), frame)
			box(Vector3(w - t, mt, 0.06), Vector3(0, h * 0.28, 0.045), frame)
		3:
			var n := maxi(1, int(round(w / 1.3)))
			for k in range(1, n):
				box(Vector3(mt * 1.4, h - t, 0.07), Vector3(-w / 2 + w * k / n, 0, 0.05), frame)
			box(Vector3(w - t, mt * 1.4, 0.07), Vector3(0, h / 2 - minf(0.7, h * 0.22), 0.05), frame)
	if sill:
		box(Vector3(w + 0.16, 0.07, 0.2), Vector3(0, -h / 2 - 0.02, 0.1), frame.lightened(0.1))
	pop()


## A wall-mounted air-conditioning unit (front faces +Z).
func ac_unit(pos: Vector3, color := Color("eef0f2"), rot_y := 0.0, s := 1.0) -> void:
	push(pos, rot_y)
	box(Vector3(0.8, 0.55, 0.3) * s, Vector3.ZERO, color, SATIN, 0.04 * s)
	cyl(0.2 * s, 0.03, Vector3(-0.12 * s, 0, 0.15 * s), color.darkened(0.25), SATIN, 20, Vector3(PI / 2, 0, 0), 0.0)
	cyl(0.17 * s, 0.035, Vector3(-0.12 * s, 0, 0.152 * s), color.darkened(0.5), MATTE, 20, Vector3(PI / 2, 0, 0), 0.0)
	cyl(0.05 * s, 0.04, Vector3(-0.12 * s, 0, 0.16 * s), color.darkened(0.15), SATIN, 10, Vector3(PI / 2, 0, 0), 0.0)
	for k in 4:
		box(Vector3(0.012, 0.36, 0.012) * s, Vector3((-0.12 + (k - 1.5) * 0.09) * s, 0, 0.17 * s), color.darkened(0.1), SATIN, 0.0)
	for k in 4:
		box(Vector3(0.16, 0.012, 0.01) * s, Vector3(0.25 * s, (-0.15 + k * 0.1) * s, 0.152 * s), color.darkened(0.2), SATIN, 0.0)
	for x in [-0.3, 0.3]:
		box(Vector3(0.04, 0.04, 0.34) * s, Vector3(x * s, -0.3 * s, -0.02 * s), Color("9aa0a8"), METAL, 0.005)
	pop()


## A rooftop vent stack / unit.
func roof_vent(pos: Vector3, color := Color("e9ebee"), kind := 0) -> void:
	match kind:
		0:
			box(Vector3(0.5, 0.7, 0.5), pos + Vector3(0, 0.35, 0), color, SATIN, 0.05)
			box(Vector3(0.6, 0.12, 0.6), pos + Vector3(0, 0.76, 0), color.darkened(0.05), SATIN, 0.03)
			box(Vector3(0.42, 0.1, 0.42), pos + Vector3(0, 0.86, 0), color.darkened(0.3), MATTE, 0.02)
		1:
			cyl(0.14, 0.7, pos + Vector3(0, 0.35, 0), color, METAL, 12)
			lathe([Vector2(0, 0.0), Vector2(0.26, 0.0), Vector2(0.24, 0.06), Vector2(0, 0.16)], pos + Vector3(0, 0.75, 0), color, METAL, 12)
		_:
			box(Vector3(1.2, 0.8, 0.9), pos + Vector3(0, 0.45, 0), color, SATIN, 0.05)
			cyl(0.32, 0.06, pos + Vector3(0, 0.88, 0), color.darkened(0.35), MATTE, 20, Vector3.ZERO, 0.0)
			cyl(0.36, 0.04, pos + Vector3(0, 0.87, 0), color.darkened(0.1), SATIN, 20, Vector3.ZERO, 0.01)
			for x in [-0.5, 0.5]:
				box(Vector3(0.1, 0.08, 0.9), pos + Vector3(x, 0.04, 0), Color("8c939c"), METAL, 0.01)


## A guard rail along a straight line (posts and two rails).
func railing(a: Vector3, b: Vector3, h := 1.0, color := Color("c9ced6"), spacing := 1.2, r := 0.025) -> void:
	var l := a.distance_to(b)
	var n := maxi(1, int(ceil(l / spacing)))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		tube(p, p + Vector3(0, h, 0), r, color)
	tube(a + Vector3(0, h, 0), b + Vector3(0, h, 0), r * 1.1, color)
	tube(a + Vector3(0, h * 0.5, 0), b + Vector3(0, h * 0.5, 0), r * 0.8, color)


## A roof access ladder hooked over a parapet (rungs along +Y, faces +Z).
func ladder(pos: Vector3, h: float, color := Color("d9dde3"), rot_y := 0.0) -> void:
	push(pos, rot_y)
	for x in [-0.22, 0.22]:
		tube(Vector3(x, 0, 0), Vector3(x, h, 0), 0.025, color)
		tube(Vector3(x, h, 0), Vector3(x, h + 0.35, -0.3), 0.025, color)
		tube(Vector3(x, h + 0.35, -0.3), Vector3(x, h, -0.6), 0.025, color)
	var y := 0.3
	while y < h:
		tube(Vector3(-0.22, y, 0), Vector3(0.22, y, 0), 0.018, color)
		y += 0.3
	pop()


## A wall lamp (faces +Z), glows at night.
func wall_lamp(pos: Vector3, color := Color("3a3f4a"), rot_y := 0.0) -> void:
	push(pos, rot_y)
	box(Vector3(0.16, 0.24, 0.05), Vector3(0, 0, 0.02), color, SATIN, 0.015)
	tube(Vector3(0, 0.05, 0.03), Vector3(0, 0.12, 0.3), 0.018, color)
	lathe([Vector2(0.0, 0.0), Vector2(0.15, -0.02), Vector2(0.14, 0.05), Vector2(0.04, 0.11), Vector2(0, 0.11)], Vector3(0, 0.03, 0.32), color, SATIN, 14)
	cyl(0.1, 0.02, Vector3(0, 0.01, 0.32), Color("fff3da"), GLOW, 14, Vector3.ZERO, 0.0)
	pop()


## A planter box with a small clipped tree or shrub.
func planter(pos: Vector3, size := Vector2(0.9, 0.9), box_color := Color("e8e4dc"), leaf := Color("8cc152"), tree := true, seed := 0) -> void:
	box(Vector3(size.x, 0.45, size.y), pos + Vector3(0, 0.225, 0), box_color, MATTE, 0.04)
	box(Vector3(size.x - 0.12, 0.04, size.y - 0.12), pos + Vector3(0, 0.44, 0), Color("6b5444"), MATTE, 0.0)
	if tree:
		cyl(0.05, 1.3, pos + Vector3(0, 1.05, 0), Color("8a6a4f"), MATTE, 8)
		# rounded "lollipop" crown like a clipped street tree
		box(Vector3(0.75, 1.15, 0.75), pos + Vector3(0, 2.05, 0), leaf, LEAF, 0.3)
	else:
		blob(Vector3(size.x * 0.42, 0.35, size.y * 0.42), pos + Vector3(0, 0.6, 0), leaf, LEAF, 1, seed, 0.1)


# ---------------------------------------------------------------- output

## Turn everything added so far into meshes under parent. Returns the created instances.
func commit(parent: Node3D, name := "Model") -> Array:
	var out: Array = []
	var cast := {}
	var noshadow := {}
	for cls in _data:
		var d: Dictionary = _data[cls]
		if (d["i"] as PackedInt32Array).is_empty():
			continue
		if cls == CLEAR or cls == GLOW:
			noshadow[cls] = d
		else:
			cast[cls] = d
	for gi in 2:
		var group: Dictionary = cast if gi == 0 else noshadow
		if group.is_empty():
			continue
		var am := ArrayMesh.new()
		for cls in group:
			var d2: Dictionary = group[cls]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = d2["v"]
			arr[Mesh.ARRAY_NORMAL] = d2["n"]
			arr[Mesh.ARRAY_COLOR] = d2["c"]
			arr[Mesh.ARRAY_INDEX] = d2["i"]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(am.get_surface_count() - 1, material(cls))
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = am
		if gi == 1:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		out.append(mi)
	_data.clear()
	return out


## The merged mesh without a node (for MultiMesh or reuse). Clears the kit.
func to_mesh() -> ArrayMesh:
	var am := ArrayMesh.new()
	for cls in _data:
		var d: Dictionary = _data[cls]
		if (d["i"] as PackedInt32Array).is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = d["v"]
		arr[Mesh.ARRAY_NORMAL] = d["n"]
		arr[Mesh.ARRAY_COLOR] = d["c"]
		arr[Mesh.ARRAY_INDEX] = d["i"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, material(cls))
	_data.clear()
	return am


# ---------------------------------------------------------------- mesh templates

## Rounded box template: arrays [verts, normals, indices].
static func _rbox(size: Vector3, r: float) -> Array:
	var key := "rb|%.3f|%.3f|%.3f|%.3f" % [size.x, size.y, size.z, r]
	if _templates.has(key):
		return _templates[key]
	var h := size / 2.0
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.98)
	var seg := 0 if r < 0.002 else (1 if r < 0.035 else 2)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var inner := h - Vector3.ONE * r
	# coordinates along one axis, dense in the rounded corners
	var coords := func(hh: float) -> PackedFloat32Array:
		var c := PackedFloat32Array()
		if seg == 0:
			c.append(-hh)
			c.append(hh)
			return c
		for k in seg + 1:
			c.append(-(hh - r) - r * sin((1.0 - float(k) / seg) * PI / 2.0))
		for k in range(seg, -1, -1):
			c.append((hh - r) + r * sin((1.0 - float(k) / seg) * PI / 2.0))
		return c
	var cx: PackedFloat32Array = coords.call(h.x)
	var cy: PackedFloat32Array = coords.call(h.y)
	var cz: PackedFloat32Array = coords.call(h.z)
	var axes := [cx, cy, cz]
	var hs := [h.x, h.y, h.z]
	for f in 6:
		var ax := f / 2              # fixed axis
		var sgn := 1.0 if f % 2 == 0 else -1.0
		var ua := (ax + 1) % 3
		var va := (ax + 2) % 3
		var cu: PackedFloat32Array = axes[ua]
		var cv: PackedFloat32Array = axes[va]
		var base := v.size()
		for j in cv.size():
			for i in cu.size():
				var p := Vector3.ZERO
				p[ax] = sgn * hs[ax]
				p[ua] = cu[i]
				p[va] = cv[j]
				var q := Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y), clampf(p.z, -inner.z, inner.z))
				var dir := p - q
				var nr := Vector3.ZERO
				nr[ax] = sgn
				if dir.length() > 0.00001 and seg > 0:
					nr = dir.normalized()
					p = q + nr * r
				v.append(p)
				n.append(nr)
		var w := cu.size()
		for j in cv.size() - 1:
			for i in w - 1:
				var a := base + j * w + i
				var b := a + 1
				var c := a + w
				var d := c + 1
				idx.append_array([a, c, b, b, c, d])
	_fix_winding(v, n, idx)
	var t := [v, n, idx]
	_templates[key] = t
	return t


static func _lathe(profile: Array, segs: int) -> Array:
	var key := "la|%d|%s" % [segs, str(profile)]
	if _templates.has(key):
		return _templates[key]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for k in profile.size() - 1:
		var p0: Vector2 = profile[k]
		var p1: Vector2 = profile[k + 1]
		var d := p1 - p0
		if d.length() < 0.00001:
			continue
		var pn := Vector2(d.y, -d.x).normalized()   # outward in (r, y)
		var base := v.size()
		for s in segs + 1:
			var a := float(s) / segs * TAU
			var cs := cos(a)
			var sn := sin(a)
			v.append(Vector3(p0.x * cs, p0.y, p0.x * sn))
			v.append(Vector3(p1.x * cs, p1.y, p1.x * sn))
			var nr := Vector3(pn.x * cs, pn.y, pn.x * sn)
			n.append(nr)
			n.append(nr)
		for s in segs:
			var a0 := base + s * 2
			var b0 := a0 + 1
			var a1 := a0 + 2
			var b1 := a0 + 3
			idx.append_array([a0, b0, a1, a1, b0, b1])
	_fix_winding(v, n, idx)
	var t := [v, n, idx]
	_templates[key] = t
	return t


## Icosphere. flat=false gives smooth normals (round things), otherwise faceted (foliage).
static func _ico(detail: int, seed: int, jitter: float, smooth := false) -> Array:
	var key := "ico|%d|%d|%.2f|%s" % [detail, seed, jitter, smooth]
	if _templates.has(key):
		return _templates[key]
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for k in verts.size():
		verts[k] = verts[k].normalized()
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for _d in detail:
		var mid := {}
		var nf := []
		for f in faces:
			var m := []
			for e in 3:
				var a: int = f[e]
				var b: int = f[(e + 1) % 3]
				var k2 := "%d_%d" % [mini(a, b), maxi(a, b)]
				if not mid.has(k2):
					verts.append(((verts[a] + verts[b]) / 2.0).normalized())
					mid[k2] = verts.size() - 1
				m.append(mid[k2])
			nf.append([f[0], m[0], m[2]])
			nf.append([f[1], m[1], m[0]])
			nf.append([f[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		faces = nf
	if jitter > 0.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed * 7717 + 3
		for k in verts.size():
			verts[k] = verts[k] * (1.0 + rng.randf_range(-jitter, jitter))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for f in faces:
		var a3: Vector3 = verts[f[0]]
		var b3: Vector3 = verts[f[1]]
		var c3: Vector3 = verts[f[2]]
		var fn := (b3 - a3).cross(c3 - a3).normalized()
		if fn.dot(a3 + b3 + c3) < 0.0:
			fn = -fn
		var base := v.size()
		for p in [a3, c3, b3]:
			v.append(p)
			n.append(p.normalized() if smooth else fn)
		idx.append_array([base, base + 1, base + 2])
	_fix_winding(v, n, idx)
	var res := [v, n, idx]
	_templates[key] = res
	return res


## Godot draws clockwise triangles (seen from outside): flip any that face inward.
static func _fix_winding(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> void:
	for k in range(0, idx.size(), 3):
		var a := v[idx[k]]
		var tn := (v[idx[k + 1]] - a).cross(v[idx[k + 2]] - a)
		if tn.length_squared() < 1e-14:
			continue
		var avg := n[idx[k]] + n[idx[k + 1]] + n[idx[k + 2]]
		if tn.dot(avg) > 0.0:
			var tmp := idx[k + 1]
			idx[k + 1] = idx[k + 2]
			idx[k + 2] = tmp
