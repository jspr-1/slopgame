class_name HallModel
extends RefCounted
## The Town Hall: a round timber drum on a dark stone plinth, crowned by a faceted crystal roof
## with angled windows, and a lattice steel bell tower beside it. Everything is built with Kit in
## the hall's own frame: centre of the drum at the origin, the entrance facing +Z.
##
## Exterior only. The rooms inside are still the old layout (placed by World inside HALL_ROOM),
## standing in the round hall until the interior gets its own design pass.

const R_IN := 11.6           # inside face of the outer wall
const R_STONE := 12.0        # outside face of the stone plinth
const R_WALL := 12.06        # glazing line of the timber drum
const R_SLAT := 12.45        # outer face of the timber fins
const PLINTH_H := 3.4        # stone ground floor
const DRUM_TOP := 8.0        # top of the timber drum (roof deck)
const CEILING := 7.6         # the hall's ceiling inside
const WIN_Y0 := 4.45         # ribbon window band
const WIN_Y1 := 6.95
const DOOR_HALF := 3.4       # half width of the entrance cut in the plinth
const DOOR_H := 2.75
const GLASS_Z := 10.1        # the glass entrance wall, set back in the cut
const GAP_HALF := 1.55       # the open doorway in the glass wall
const TOWER := Vector3(16.6, 0, -3.2)   # the bell tower, right of the drum
const TOWER_H := 16.5

# Pastel take on the moodboard: warm slate instead of black granite, honey timber, a dusky
# blue-grey crystal. Strong accents: brass lettering and bells.
const STONE_DK := Color("5b5e66")
const STONE_LT := Color("cfccc4")
const JOINT := Color("383a40")
const TIMBER := [Color("dcae7a"), Color("d2a16d"), Color("e3b987"), Color("cc9a66")]
const TIMBER_DK := Color("6a5243")
const BRONZE := Color("6e5a46")
const FRAME := Color("3b3e46")
const CRYSTAL := Color("3a4460")
const SEAM := Color("9aa4b6")
const BRASS := Color("d9ad55")
const BELL := Color("b98a4a")
const GRAPHITE := Color("3d424c")
const ROOF := Color("74767c")
const PAVING := Color("dcd8cf")
const INNER := Color("f1ebe0")
const FLOOR := Color("e6ddcc")


static func chord_z() -> float:
	return sqrt(R_STONE * R_STONE - DOOR_HALF * DOOR_HALF)


## Angle (from +Z, turning toward +X) where the entrance cut starts, at radius r.
static func cut_angle(r: float) -> float:
	return asin(DOOR_HALF / r)


static func at(r: float, a: float, y := 0.0) -> Vector3:
	return Vector3(r * sin(a), y, r * cos(a))


## A box standing on the circle of radius r at angle a, its local Z pointing outward.
static func _ring_box(k: Kit, r: float, a: float, size: Vector3, y: float, color: Color, cls := Kit.MATTE, bevel := -1.0) -> void:
	k.push(at(r, a, y), a)
	k.box(size, Vector3.ZERO, color, cls, bevel)
	k.pop()


## The whole exterior plus the hall's shell (inner walls, floor, ceiling) and its collision.
static func build(k: Kit, body: Node3D) -> void:
	_plinth(k, body)
	_entrance(k, body)
	_drum(k)
	_roof(k)
	_crystal(k)
	_shell(k, body)
	_forecourt(k, body)
	k.push(TOWER)
	_bell_tower(k, body)
	k.pop()


# ---------------------------------------------------------------- stone plinth

static func _plinth(k: Kit, body: Node3D) -> void:
	var ac := cut_angle(R_STONE)
	var arc := TAU - 2.0 * ac
	# foot: a pale concrete step all round
	k.lathe([Vector2(R_STONE + 0.28, 0.0), Vector2(R_STONE + 0.28, 0.14), Vector2(R_STONE + 0.22, 0.17), Vector2(R_STONE - 0.1, 0.17)], Vector3.ZERO, STONE_LT, Kit.MATTE, 96)
	# two courses of big slate panels, the upper one staggered, fine joints from the bevels
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var courses := [[0.17, 1.82], [1.82, 3.28]]
	var n := 34
	for ci in courses.size():
		var y0: float = courses[ci][0]
		var y1: float = courses[ci][1]
		var pieces: Array = []
		var step := arc / n
		if ci == 0:
			for i in n:
				pieces.append([ac + i * step, ac + (i + 1) * step])
		else:
			pieces.append([ac, ac + step * 0.5])
			for i in n - 1:
				pieces.append([ac + step * (i + 0.5), ac + step * (i + 1.5)])
			pieces.append([ac + arc - step * 0.5, ac + arc])
		for p in pieces:
			var a0: float = p[0]
			var a1: float = p[1]
			var am := (a0 + a1) * 0.5
			var w := 2.0 * R_STONE * sin((a1 - a0) * 0.5)
			var tone := STONE_DK.lightened(rng.randf_range(-0.04, 0.05))
			var r := R_STONE * cos((a1 - a0) * 0.5) - 0.17
			_ring_box(k, r, am, Vector3(w - 0.035, y1 - y0 - 0.035, 0.34), (y0 + y1) * 0.5, tone, Kit.SLATE, 0.025)
	# a service door at the back, left
	k.push(at(R_STONE, PI + 0.55), PI + 0.55)
	k.box(Vector3(1.5, 2.45, 0.2), Vector3(0, 1.4, 0.02), BRONZE, Kit.BRONZE, 0.02)
	k.box(Vector3(1.2, 2.2, 0.12), Vector3(0, 1.28, 0.08), GRAPHITE, Kit.SATIN, 0.01)
	k.box(Vector3(0.05, 0.35, 0.05), Vector3(0.42, 1.2, 0.17), Models.STEEL, Kit.METAL, 0.01)
	k.box(Vector3(1.9, 0.08, 0.9), Vector3(0, 2.75, 0.45), GRAPHITE, Kit.SATIN, 0.02)
	k.box(Vector3(1.6, 0.14, 0.9), Vector3(0, 0.07, 0.6), STONE_LT, Kit.MATTE, 0.02)
	k.wall_lamp(Vector3(1.05, 2.2, 0.12), FRAME)
	k.pop()
	# shadow gap and bronze coping between stone and timber
	k.lathe([Vector2(R_STONE - 0.08, 3.28), Vector2(R_STONE - 0.08, 3.36)], Vector3.ZERO, JOINT, Kit.MATTE, 96)
	k.lathe([Vector2(R_STONE + 0.02, 3.36), Vector2(R_STONE + 0.02, 3.4)], Vector3.ZERO, BRONZE, Kit.BRONZE, 96)
	# collision: the round wall, open at the entrance cut
	var cn := 40
	var cstep := arc / cn
	for i in cn:
		var a := ac + (i + 0.5) * cstep
		var w2 := 2.0 * (R_STONE + 0.1) * sin(cstep * 0.5) + 0.1
		var c := at(R_STONE - 0.2, a, DRUM_TOP * 0.5)
		Build.add_box_shape(body, Vector3(w2, DRUM_TOP, 0.5), c, Vector3(0, a, 0))


# ---------------------------------------------------------------- entrance

static func _entrance(k: Kit, body: Node3D) -> void:
	var cz := chord_z()
	var depth := cz - GLASS_Z
	# flat stone face above the cut, carrying the name in brass
	k.box(Vector3(DOOR_HALF * 2.0, PLINTH_H - 0.12 - DOOR_H, depth + 0.3), Vector3(0, (DOOR_H + PLINTH_H - 0.12) * 0.5, GLASS_Z + depth * 0.5 - 0.15), STONE_DK, Kit.SLATE, 0.03)
	# bronze frame round the cut
	k.box(Vector3(DOOR_HALF * 2.0 + 0.2, 0.12, 0.16), Vector3(0, DOOR_H + 0.06, cz + 0.02), BRONZE, Kit.BRONZE, 0.02)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.12, DOOR_H + 0.1, 0.16), Vector3(s * (DOOR_HALF + 0.04), DOOR_H * 0.5 + 0.05, cz + 0.02), BRONZE, Kit.BRONZE, 0.02)
		# side cheeks of the cut, in stone
		k.box(Vector3(0.36, DOOR_H, depth + 0.4), Vector3(s * (DOOR_HALF - 0.18), DOOR_H * 0.5, GLASS_Z + depth * 0.5 - 0.2), STONE_DK.lightened(0.03), Kit.SLATE, 0.02)
		Build.add_box_shape(body, Vector3(0.36, DOOR_H, depth + 0.4), Vector3(s * (DOOR_HALF - 0.18), DOOR_H * 0.5, GLASS_Z + depth * 0.5 - 0.2))
	# timber soffit with downlights
	k.box(Vector3(DOOR_HALF * 2.0 - 0.72, 0.04, depth + 0.1), Vector3(0, DOOR_H - 0.02, GLASS_Z + depth * 0.5), TIMBER[0], Kit.TIMBER, 0.0)
	var sx := -DOOR_HALF + 0.55
	while sx < DOOR_HALF - 0.4:
		k.box(Vector3(0.05, 0.05, depth + 0.1), Vector3(sx, DOOR_H - 0.05, GLASS_Z + depth * 0.5), TIMBER_DK, Kit.TIMBER, 0.0)
		sx += 0.32
	for x in [-1.9, 0.0, 1.9]:
		k.cyl(0.12, 0.03, Vector3(x, DOOR_H - 0.075, GLASS_Z + depth * 0.5), Color("fff1d8"), Kit.GLOW, 12, Vector3.ZERO, 0.0)
	# glass entrance wall: side lights, transom over the open doorway, sliding leaves parked
	for s in [-1.0, 1.0]:
		var w := DOOR_HALF - 0.36 - GAP_HALF
		var cx: float = s * (GAP_HALF + w * 0.5)
		k.window(w, DOOR_H, Vector3(cx, DOOR_H * 0.5, GLASS_Z - 0.06), FRAME, Kit.WINDOW, 3, Color("9cc3cf"), false)
		Build.add_box_shape(body, Vector3(w, DOOR_H, 0.2), Vector3(cx, DOOR_H * 0.5, GLASS_Z))
		# a door leaf slid open behind the side light
		k.box(Vector3(GAP_HALF - 0.1, 2.25, 0.05), Vector3(s * (GAP_HALF + 0.7), 1.14, GLASS_Z - 0.2), Color("a9cbd3"), Kit.CLEAR, 0.0)
		k.box(Vector3(0.05, 2.25, 0.07), Vector3(s * (GAP_HALF + 0.03), 1.14, GLASS_Z - 0.2), FRAME, Kit.SATIN, 0.01)
		# wall lamps on the cheeks
		k.push(Vector3(s * (DOOR_HALF - 0.37), 2.05, GLASS_Z + depth * 0.55), -s * PI / 2)
		k.box(Vector3(0.14, 0.36, 0.08), Vector3(0, 0, 0.04), FRAME, Kit.SATIN, 0.02)
		k.box(Vector3(0.1, 0.3, 0.02), Vector3(0, 0, 0.09), Color("fff0d0"), Kit.GLOW, 0.005)
		k.pop()
	k.box(Vector3(GAP_HALF * 2.0, DOOR_H - 2.32, 0.04), Vector3(0, (DOOR_H + 2.32) * 0.5, GLASS_Z - 0.05), Color("9cc3cf"), Kit.WINDOW, 0.0)
	k.box(Vector3(GAP_HALF * 2.0 + 0.1, 0.09, 0.14), Vector3(0, 2.3, GLASS_Z - 0.05), FRAME, Kit.SATIN, 0.01)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.09, DOOR_H, 0.14), Vector3(s * GAP_HALF, DOOR_H * 0.5, GLASS_Z - 0.05), FRAME, Kit.SATIN, 0.01)
	# door mat and threshold
	k.box(Vector3(GAP_HALF * 2.0 - 0.2, 0.025, depth - 0.2), Vector3(0, 0.085, GLASS_Z + depth * 0.5), Color("4a4d55"), Kit.MATTE, 0.0)
	k.box(Vector3(GAP_HALF * 2.0, 0.02, 0.24), Vector3(0, 0.08, GLASS_Z - 0.05), BRONZE, Kit.BRONZE, 0.0)


# ---------------------------------------------------------------- timber drum

static func _drum(k: Kit) -> void:
	# soffit under the overhang
	k.lathe([Vector2(R_STONE - 0.05, 3.4), Vector2(R_SLAT + 0.1, 3.4)], Vector3.ZERO, TIMBER_DK.lightened(0.25), Kit.TIMBER, 128)
	# backing wall above and below the window band (dark, like the gaps in the moodboard)
	k.lathe([Vector2(R_WALL, 3.4), Vector2(R_WALL, WIN_Y0)], Vector3.ZERO, TIMBER_DK, Kit.TIMBER, 128)
	k.lathe([Vector2(R_WALL, WIN_Y1), Vector2(R_WALL, DRUM_TOP)], Vector3.ZERO, TIMBER_DK, Kit.TIMBER, 128)
	# window band: sill and head in bronze
	k.lathe([Vector2(R_WALL, WIN_Y0 - 0.05), Vector2(R_WALL + 0.16, WIN_Y0 - 0.05), Vector2(R_WALL + 0.16, WIN_Y0), Vector2(R_WALL, WIN_Y0 + 0.02)], Vector3.ZERO, BRONZE, Kit.BRONZE, 128)
	k.lathe([Vector2(R_WALL, WIN_Y1 - 0.02), Vector2(R_WALL + 0.1, WIN_Y1), Vector2(R_WALL, WIN_Y1 + 0.04)], Vector3.ZERO, BRONZE, Kit.BRONZE, 128)
	var bays := 64
	var step := TAU / bays
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var bw := 2.0 * R_WALL * sin(step * 0.5)
	for i in bays:
		var a0 := i * step
		var am := a0 + step * 0.5
		# glazing, lit in a loose pattern at night
		var lit := rng.randf() < 0.72
		_ring_box(k, R_WALL - 0.02, am, Vector3(bw - 0.06, WIN_Y1 - WIN_Y0, 0.04), (WIN_Y0 + WIN_Y1) * 0.5, Color("98bccb") if lit else Color("86aebb"), Kit.WINDOW if lit else Kit.GLASS, 0.0)
		# mullion and transom
		_ring_box(k, R_WALL + 0.02, a0, Vector3(0.07, WIN_Y1 - WIN_Y0, 0.1), (WIN_Y0 + WIN_Y1) * 0.5, FRAME, Kit.SATIN, 0.01)
		_ring_box(k, R_WALL + 0.02, am, Vector3(bw, 0.05, 0.06), WIN_Y0 + 0.55, FRAME, Kit.SATIN, 0.01)
		# fins: a broad one on the mullion, a slim one in front of the glass
		var c1: Color = TIMBER[rng.randi() % TIMBER.size()]
		var c2: Color = TIMBER[rng.randi() % TIMBER.size()]
		_ring_box(k, R_SLAT - 0.18, a0, Vector3(0.2, DRUM_TOP - 3.42, 0.36), (DRUM_TOP + 3.42) * 0.5, c1, Kit.TIMBER, 0.03)
		for f in [1.0 / 3.0, 2.0 / 3.0]:
			_ring_box(k, R_SLAT - 0.15, a0 + step * f, Vector3(0.11, DRUM_TOP - 3.42, 0.28), (DRUM_TOP + 3.42) * 0.5, c2.darkened(0.04 * f), Kit.TIMBER, 0.025)
	# crown: timber fascia, dark coping
	k.lathe([Vector2(R_WALL, DRUM_TOP), Vector2(R_SLAT + 0.12, DRUM_TOP), Vector2(R_SLAT + 0.12, DRUM_TOP + 0.5)], Vector3.ZERO, Color("c99866"), Kit.TIMBER, 128)
	k.lathe([Vector2(R_SLAT + 0.16, DRUM_TOP + 0.5), Vector2(R_SLAT + 0.16, DRUM_TOP + 0.62), Vector2(R_IN + 0.1, DRUM_TOP + 0.62)], Vector3.ZERO, FRAME, Kit.SATIN, 128)
	k.lathe([Vector2(R_SLAT + 0.12, DRUM_TOP - 0.02), Vector2(R_SLAT + 0.14, DRUM_TOP + 0.02)], Vector3.ZERO, BRONZE, Kit.BRONZE, 128)


# ---------------------------------------------------------------- roof

static func _roof(k: Kit) -> void:
	k.cyl(R_SLAT, 0.12, Vector3(0, DRUM_TOP - 0.06, 0), ROOF, Kit.MATTE, 96, Vector3.ZERO, 0.0)
	# inner face of the parapet
	k.lathe([Vector2(R_IN + 0.1, DRUM_TOP + 0.62), Vector2(R_IN + 0.1, DRUM_TOP)], Vector3.ZERO, Color("8e8c86"), Kit.MATTE, 96)
	# a walkway ring of pale slabs and the dark curb the crystal stands on
	k.lathe([Vector2(9.6, DRUM_TOP + 0.03), Vector2(10.9, DRUM_TOP + 0.03), Vector2(10.9, DRUM_TOP + 0.07), Vector2(9.6, DRUM_TOP + 0.07)], Vector3.ZERO, ROOF.darkened(0.12), Kit.MATTE, 96)
	k.lathe([Vector2(7.0, DRUM_TOP), Vector2(7.0, DRUM_TOP + 0.45), Vector2(6.6, DRUM_TOP + 0.5)], Vector3.ZERO, STONE_DK, Kit.SLATE, 64)
	k.cyl(6.62, 0.1, Vector3(0, DRUM_TOP + 0.45, 0), Color("4a4d55"), Kit.MATTE, 64, Vector3.ZERO, 0.0)
	# a roof hatch and a couple of low vents at the back
	k.box(Vector3(1.0, 0.45, 1.0), Vector3(-3.5, DRUM_TOP + 0.22, -9.2), Color("c9c9c4"), Kit.MATTE, 0.05)
	k.box(Vector3(1.1, 0.08, 1.1), Vector3(-3.5, DRUM_TOP + 0.48, -9.2), FRAME, Kit.SATIN, 0.02)
	for p in [Vector3(4.2, DRUM_TOP, -9.0), Vector3(5.5, DRUM_TOP, -8.2)]:
		k.roof_vent(p, Color("dfe1e4"), 0)


# ---------------------------------------------------------------- crystal

## Rings of points (bottom to top) for the faceted crown, then an apex.
static func _crystal_rings() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var y0 := DRUM_TOP + 0.5
	# [points, height, radius, radius jitter, height jitter, lean toward -Z]
	var spec := [[8, y0, 6.1, 0.35, 0.0, 0.0], [6, y0 + 3.9, 5.3, 0.6, 1.0, 0.3], [4, y0 + 7.1, 2.9, 0.5, 0.8, 0.7]]
	var rings: Array = []
	var off := 0.0
	for sp in spec:
		var n: int = sp[0]
		var ring: Array = []
		for i in n:
			var a := off + (i + rng.randf_range(-0.28, 0.28)) * TAU / n
			var r: float = sp[2] + rng.randf_range(-sp[3], sp[3])
			var y: float = sp[1] + rng.randf_range(-sp[4], sp[4])
			ring.append(Vector3(r * sin(a), y, r * cos(a) - sp[5]))
		rings.append(ring)
		off += PI / n + 0.4
	# the summit is a short ridge, higher at the back left, like a split rock
	rings.append([Vector3(-1.0, y0 + 10.3, -0.5), Vector3(1.3, y0 + 9.2, -1.7)])
	return rings


static func _ang(p: Vector3) -> float:
	return fposmod(atan2(p.x, p.z), TAU)


## Triangles between two closed rings, walking both by angle.
static func _strip(a: Array, b: Array) -> Array:
	var out: Array = []
	var sa := a.duplicate()
	var sb := b.duplicate()
	sa.sort_custom(func(p, q): return _ang(p) < _ang(q))
	var base := _ang(sa[0])
	sb.sort_custom(func(p, q): return fposmod(_ang(p) - base, TAU) < fposmod(_ang(q) - base, TAU))
	var i := 0
	var j := 0
	var na := sa.size()
	var nb := sb.size()
	while i < na or j < nb:
		var ai := fposmod(_ang(sa[(i + 1) % na]) - base, TAU) if i + 1 < na else TAU
		var bj := fposmod(_ang(sb[(j + 1) % nb]) - base, TAU) if j + 1 < nb else TAU + fposmod(_ang(sb[0]) - base, TAU)
		if j >= nb or (i < na and ai <= bj):
			out.append([sa[i % na], sa[(i + 1) % na], sb[j % nb]])
			i += 1
		else:
			out.append([sa[i % na], sb[j % nb], sb[(j + 1) % nb]])
			j += 1
	return out


static func _crystal(k: Kit) -> void:
	var rings := _crystal_rings()
	var tris: Array = []
	for ri in rings.size() - 1:
		tris.append_array(_strip(rings[ri], rings[ri + 1]))
	var centre := Vector3(0, DRUM_TOP + 3.5, -0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var edges := {}
	var fi := 0
	for t in tris:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var m := (a + b + c) / 3.0
		var nrm := (b - a).cross(c - a).normalized()
		if nrm.dot(m - centre) < 0.0:
			nrm = -nrm
			var tmp := b
			b = c
			c = tmp
		# Kit.poly wants the points so that (b-a)x(c-a) points into the solid
		var face := [a, c, b]
		var tone := CRYSTAL.lightened(rng.randf_range(-0.08, 0.12)) if nrm.y < 0.55 else CRYSTAL.lightened(rng.randf_range(0.08, 0.2))
		k.poly(face, tone, Kit.FACET)
		var area := (b - a).cross(c - a).length() * 0.5
		var window := area > 3.0 and nrm.y < 0.8 and (fi % 3 == 1)
		if window:
			_facet_window(k, a, b, c, nrm)
		elif area > 3.0:
			_facet_seams(k, a, b, c, nrm, tone)
		for e in [[a, b], [b, c], [c, a]]:
			var key := _edge_key(e[0], e[1])
			edges[key] = e
		fi += 1
	for key in edges:
		var e: Array = edges[key]
		k.tube(e[0], e[1], 0.04, SEAM, Kit.METAL, 6)
	# a glazed cap ring where the crystal meets the curb
	k.lathe([Vector2(6.6, DRUM_TOP + 0.5), Vector2(6.45, DRUM_TOP + 0.62)], Vector3.ZERO, FRAME, Kit.SATIN, 64)


static func _edge_key(a: Vector3, b: Vector3) -> String:
	var s1 := str(a.snapped(Vector3.ONE * 0.01))
	var s2 := str(b.snapped(Vector3.ONE * 0.01))
	return s1 + s2 if s1 < s2 else s2 + s1


## An angled window set into a facet: glass inset, dark frame.
static func _facet_window(k: Kit, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var m := (a + b + c) / 3.0
	var f := 0.6
	var lift := n * 0.03
	var wa := m + (a - m) * f + lift
	var wb := m + (b - m) * f + lift
	var wc := m + (c - m) * f + lift
	k.poly([wa, wc, wb], Color("a7c6d6"), Kit.WINDOW)
	for e in [[wa, wb], [wb, wc], [wc, wa]]:
		k.tube(e[0], e[1], 0.06, FRAME, Kit.METAL, 6)
	# one mullion from the top corner down the middle
	var top: Vector3 = wa
	for p in [wb, wc]:
		if p.y > top.y:
			top = p
	var others := [wa, wb, wc].filter(func(p): return p != top)
	k.tube(top, (others[0] + others[1]) * 0.5, 0.035, FRAME, Kit.METAL, 6)


## Fine standing seams across a plain facet, parallel to its longest edge.
static func _facet_seams(k: Kit, a: Vector3, b: Vector3, c: Vector3, n: Vector3, tone: Color) -> void:
	var pts := [a, b, c]
	var best := 0
	var bl := 0.0
	for i in 3:
		var l: float = (pts[(i + 1) % 3] - pts[i]).length()
		if l > bl:
			bl = l
			best = i
	var p0: Vector3 = pts[best]
	var p1: Vector3 = pts[(best + 1) % 3]
	var opp: Vector3 = pts[(best + 2) % 3]
	for t in [0.33, 0.66]:
		var q0: Vector3 = p0.lerp(opp, t) + n * 0.015
		var q1: Vector3 = p1.lerp(opp, t) + n * 0.015
		k.tube(q0, q1, 0.018, tone.darkened(0.2), Kit.SATIN, 4)


# ---------------------------------------------------------------- the hall inside

static func _shell(k: Kit, body: Node3D) -> void:
	var ac := cut_angle(R_IN)
	var arc := TAU - 2.0 * ac
	# inner lining: panels up to the plinth top (open at the entrance), full rings above
	var n := 48
	var step := arc / n
	for i in n:
		var a := ac + (i + 0.5) * step
		var w := 2.0 * R_IN * sin(step * 0.5) + 0.02
		_ring_box(k, R_IN - 0.02, a, Vector3(w, PLINTH_H, 0.04), PLINTH_H * 0.5, INNER, Kit.MATTE, 0.0)
		_ring_box(k, R_IN - 0.06, a, Vector3(w, 0.14, 0.04), 0.07, INNER.darkened(0.25), Kit.SATIN, 0.0)
	k.lathe([Vector2(R_IN, WIN_Y0), Vector2(R_IN, PLINTH_H)], Vector3.ZERO, INNER, Kit.MATTE, 96)
	k.lathe([Vector2(R_IN, CEILING), Vector2(R_IN, WIN_Y1)], Vector3.ZERO, INNER, Kit.MATTE, 96)
	# window reveals
	k.lathe([Vector2(R_WALL, WIN_Y0), Vector2(R_IN, WIN_Y0)], Vector3.ZERO, INNER.darkened(0.05), Kit.MATTE, 96)
	k.lathe([Vector2(R_IN, WIN_Y1), Vector2(R_WALL, WIN_Y1)], Vector3.ZERO, INNER.darkened(0.08), Kit.MATTE, 96)
	# lining of the cut's inner corners
	for s in [-1.0, 1.0]:
		var z0 := R_IN * cos(ac)
		k.box(Vector3(0.04, DOOR_H, z0 - GLASS_Z + 0.1), Vector3(s * (DOOR_HALF - 0.38), DOOR_H * 0.5, (z0 + GLASS_Z) * 0.5), INNER, Kit.MATTE, 0.0)
	k.box(Vector3(DOOR_HALF * 2.0, PLINTH_H - DOOR_H, 0.04), Vector3(0, (PLINTH_H + DOOR_H) * 0.5, GLASS_Z - 0.2), INNER, Kit.MATTE, 0.0)
	# floor with ring joints, ceiling with a ring of light panels
	k.cyl(R_IN + 0.05, 0.06, Vector3(0, 0.05, 0), FLOOR, Kit.SATIN, 96, Vector3.ZERO, 0.0)
	for r in [3.0, 6.0, 9.0]:
		k.lathe([Vector2(r - 0.02, 0.081), Vector2(r + 0.02, 0.081)], Vector3.ZERO, FLOOR.darkened(0.1), Kit.MATTE, 64)
	k.cyl(R_IN + 0.05, 0.12, Vector3(0, CEILING + 0.06, 0), INNER.lightened(0.4), Kit.MATTE, 96, Vector3.ZERO, 0.0)
	for ring in [[3.0, 6], [7.2, 14]]:
		for i in ring[1]:
			var a2: float = (i + 0.5) * TAU / ring[1]
			k.box(Vector3(1.0, 0.04, 1.0), at(ring[0], a2, CEILING - 0.02), Color("fffdf5"), Kit.GLOW, 0.01, Vector3(0, a2, 0))


# ---------------------------------------------------------------- forecourt

static func _forecourt(k: Kit, body: Node3D) -> void:
	var cz := chord_z()
	# paved ring path round the drum
	k.lathe([Vector2(R_STONE + 0.2, 0.04), Vector2(13.4, 0.04), Vector2(13.4, 0.0)], Vector3.ZERO, PAVING, Kit.SLATE, 96)
	k.lathe([Vector2(13.4, 0.0), Vector2(13.4, 0.07), Vector2(13.5, 0.07), Vector2(13.5, 0.0)], Vector3.ZERO, STONE_LT.darkened(0.08), Kit.MATTE, 96)
	for i in 72:
		var a := i * TAU / 72.0
		_ring_box(k, 12.8, a, Vector3(0.025, 0.012, 1.2), 0.045, PAVING.darkened(0.12), Kit.MATTE, 0.0)
	# the plaza out to the pavement: big slabs with fine joints
	var z0 := 7.0
	var z1 := 16.05
	var x1 := 9.6
	k.box(Vector3(x1 * 2.0, 0.05, z1 - z0), Vector3(0, 0.025, (z0 + z1) * 0.5), PAVING, Kit.SLATE, 0.0)
	var x := -x1 + 1.6
	while x < x1 - 0.1:
		k.box(Vector3(0.025, 0.012, z1 - z0), Vector3(x, 0.052, (z0 + z1) * 0.5), PAVING.darkened(0.1), Kit.MATTE, 0.0)
		x += 1.6
	var z := z1 - 1.2
	while z > z0:
		k.box(Vector3(x1 * 2.0, 0.012, 0.025), Vector3(0, 0.052, z), PAVING.darkened(0.1), Kit.MATTE, 0.0)
		z -= 1.2
	k.box(Vector3(x1 * 2.0 + 0.2, 0.08, 0.2), Vector3(0, 0.04, z1 - 0.1), STONE_LT.darkened(0.06), Kit.MATTE, 0.02)
	# a band of darker slate leading to the door
	k.box(Vector3(GAP_HALF * 2.0 + 0.8, 0.012, z1 - cz - 0.3), Vector3(0, 0.054, (cz + z1) * 0.5), PAVING.darkened(0.07), Kit.MATTE, 0.0)
	# curved planters hugging the drum either side of the entrance
	for s in [-1.0, 1.0]:
		var a0 := deg_to_rad(27.0)
		var a1 := deg_to_rad(58.0)
		var segs := 12
		for i in segs:
			var a: float = s * lerpf(a0, a1, (i + 0.5) / segs)
			var w := 14.6 * (a1 - a0) / segs + 0.04
			_ring_box(k, 14.65, a, Vector3(w, 0.5, 0.22), 0.25, STONE_DK.lightened(0.08), Kit.SLATE, 0.02)
			_ring_box(k, 13.65, a, Vector3(w * 0.94, 0.5, 0.22), 0.25, STONE_DK.lightened(0.08), Kit.SLATE, 0.02)
			_ring_box(k, 14.15, a, Vector3(w, 0.04, 0.8), 0.44, Color("6b5444"), Kit.MATTE, 0.0)
			if i % 2 == 0:
				k.blob(Vector3(0.55, 0.42, 0.42), at(14.15, a, 0.7), Models.LEAF_DEEP if i % 4 == 0 else Models.LEAF, Kit.LEAF, 1, i + int(s * 5), 0.12)
		for e in [a0, a1]:
			_ring_box(k, 14.15, s * e, Vector3(0.22, 0.5, 1.22), 0.25, STONE_DK.lightened(0.08), Kit.SLATE, 0.02)
		# a slim birch in each planter
		var tp := at(14.15, s * deg_to_rad(48.0))
		k.cyl(0.07, 3.0, tp + Vector3(0, 1.9, 0), Color("ece7dc"), Kit.MATTE, 8)
		k.blob(Vector3(0.9, 1.3, 0.9), tp + Vector3(0, 3.9, 0), Color("9fcf6a"), Kit.LEAF, 1, int(s * 3) + 4, 0.15)
		k.blob(Vector3(0.6, 0.8, 0.6), tp + Vector3(0.35 * s, 3.2, 0.3), Color("8cc152"), Kit.LEAF, 1, int(s * 3) + 7, 0.15)
	# ground uplights washing the stone at night
	for i in 15:
		var a := deg_to_rad(-70.0 + i * 10.0)
		if absf(sin(a) * 12.5) < DOOR_HALF + 0.3:
			continue
		var p := at(12.5, a, 0.05)
		k.cyl(0.09, 0.03, p, Color("fff1d8"), Kit.GLOW, 10, Vector3.ZERO, 0.0)
		k.cyl(0.12, 0.02, p - Vector3(0, 0.01, 0), FRAME, Kit.SATIN, 10, Vector3.ZERO, 0.0)
	# name monument: a low slate block, brass letters added by World
	k.box(Vector3(3.4, 0.85, 0.55), Vector3(-6.8, 0.425 + 0.05, 14.7), STONE_DK, Kit.SLATE, 0.04)
	k.box(Vector3(3.5, 0.06, 0.62), Vector3(-6.8, 0.9, 14.7), BRONZE, Kit.BRONZE, 0.02)
	Build.add_box_shape(body, Vector3(3.4, 0.9, 0.55), Vector3(-6.8, 0.45, 14.7))
	# flagpoles on the right, flags flying away from the street corner
	for i in 3:
		var fp := Vector3(5.2 + i * 1.4, 0, 14.4)
		k.cyl(0.16, 0.12, fp + Vector3(0, 0.1, 0), STONE_DK, Kit.SLATE, 12)
		k.lathe([Vector2(0.075, 0), Vector2(0.06, 0.3), Vector2(0.04, 8.6), Vector2(0.0, 8.65)], fp + Vector3(0, 0.15, 0), Models.STEEL, Kit.METAL, 10)
		k.sphere(0.08, fp + Vector3(0, 8.85, 0), BRASS, Kit.METAL, 1)
		var fc: Color = [Models.DUSK_BLUE, Models.CORAL, Models.SUN][i]
		k.box(Vector3(1.5, 0.95, 0.03), fp + Vector3(-0.8, 8.2, 0), fc, Kit.MATTE, 0.01, Vector3(0, -0.12, 0))
	# bike rack by the door
	for i in 4:
		var bp := Vector3(4.4 + i * 0.6, 0, 12.9)
		k.tube(bp + Vector3(0, 0.05, -0.3), bp + Vector3(0, 0.75, -0.3), 0.03, GRAPHITE, Kit.METAL, 6)
		k.tube(bp + Vector3(0, 0.05, 0.3), bp + Vector3(0, 0.75, 0.3), 0.03, GRAPHITE, Kit.METAL, 6)
		k.tube(bp + Vector3(0, 0.75, -0.3), bp + Vector3(0, 0.75, 0.3), 0.03, GRAPHITE, Kit.METAL, 6)


# ---------------------------------------------------------------- bell tower

static func _bell_tower(k: Kit, body: Node3D) -> void:
	var levels := [0.35, 3.1, 5.8, 8.3, 10.6, 12.8, TOWER_H]
	var hw0 := 1.25
	var hw1 := 0.8
	var hw := func(y: float) -> float: return lerpf(hw0, hw1, y / TOWER_H)
	# footings
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box(Vector3(0.55, 0.35, 0.55), Vector3(sx * hw0, 0.175, sz * hw0), STONE_LT, Kit.MATTE, 0.04)
			k.box(Vector3(0.3, 0.04, 0.3), Vector3(sx * hw0, 0.37, sz * hw0), GRAPHITE, Kit.METAL, 0.01)
			Build.add_box_shape(body, Vector3(0.5, 3.0, 0.5), Vector3(sx * hw0, 1.5, sz * hw0))
	k.box(Vector3(hw0 * 2.0 + 1.4, 0.04, hw0 * 2.0 + 1.4), Vector3(0, 0.02, 0), Color("b9b5ac"), Kit.MATTE, 0.0)
	# legs
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.tube(Vector3(sx * hw0, 0.35, sz * hw0), Vector3(sx * hw1, TOWER_H + 0.1, sz * hw1), 0.085, GRAPHITE, Kit.METAL, 8)
	# rings and cross bracing, open in the bell chamber
	for li in levels.size():
		var y: float = levels[li]
		var h: float = hw.call(y)
		var c := [Vector3(-h, y, -h), Vector3(h, y, -h), Vector3(h, y, h), Vector3(-h, y, h)]
		for i in 4:
			k.tube(c[i], c[(i + 1) % 4], 0.055, GRAPHITE, Kit.METAL, 6)
		if li + 1 >= levels.size():
			continue
		var y2: float = levels[li + 1]
		var h2: float = hw.call(y2)
		var c2 := [Vector3(-h2, y2, -h2), Vector3(h2, y2, -h2), Vector3(h2, y2, h2), Vector3(-h2, y2, h2)]
		if y >= 12.5:
			continue
		for i in 4:
			k.tube(c[i], c2[(i + 1) % 4], 0.035, GRAPHITE, Kit.METAL, 6)
			k.tube(c[(i + 1) % 4], c2[i], 0.035, GRAPHITE, Kit.METAL, 6)
	# the bells: a big one in the chamber, a small one below
	_bell(k, Vector3(0, 14.6, 0), 0.62, levels[5], hw.call(14.6))
	_bell(k, Vector3(0, 11.8, 0), 0.38, 0.0, hw.call(11.8))
	# top platform with a rail
	var ht := hw1 + 0.35
	k.box(Vector3(ht * 2.0, 0.1, ht * 2.0), Vector3(0, TOWER_H + 0.15, 0), GRAPHITE, Kit.METAL, 0.02)
	var cr := [Vector3(-ht, TOWER_H + 0.2, -ht), Vector3(ht, TOWER_H + 0.2, -ht), Vector3(ht, TOWER_H + 0.2, ht), Vector3(-ht, TOWER_H + 0.2, ht)]
	for i in 4:
		k.tube(cr[i] + Vector3(0, 0.75, 0), cr[(i + 1) % 4] + Vector3(0, 0.75, 0), 0.03, GRAPHITE, Kit.METAL, 6)
		k.tube(cr[i], cr[i] + Vector3(0, 0.75, 0), 0.03, GRAPHITE, Kit.METAL, 6)
	# spire with a brass finial and a small warm beacon
	k.lathe([Vector2(0.14, 0.0), Vector2(0.1, 0.4), Vector2(0.05, 3.6), Vector2(0.0, 3.7)], Vector3(0, TOWER_H + 0.2, 0), GRAPHITE, Kit.METAL, 10)
	k.sphere(0.13, Vector3(0, TOWER_H + 4.0, 0), BRASS, Kit.METAL, 1)
	k.sphere(0.09, Vector3(0, TOWER_H + 1.0, 0.12), Color("ffd9a0"), Kit.GLOW, 1)


static func _bell(k: Kit, pos: Vector3, r: float, _beam_y: float, h: float) -> void:
	# headstock beam across the frame
	k.box(Vector3(h * 2.0, 0.14, 0.18), pos + Vector3(0, r * 1.25 + 0.07, 0), GRAPHITE, Kit.METAL, 0.02)
	k.lathe([Vector2(0.0, r * 1.25), Vector2(r * 0.42, r * 1.22), Vector2(r * 0.55, r * 1.05), Vector2(r * 0.62, r * 0.5),
		Vector2(r * 0.8, r * 0.12), Vector2(r * 1.0, -0.02 * r), Vector2(r * 0.96, -0.06 * r), Vector2(r * 0.86, 0.0)], pos, BELL, Kit.METAL, 20)
	k.lathe([Vector2(r * 0.87, 0.0), Vector2(r * 0.7, 0.45 * r)], pos, BELL.darkened(0.45), Kit.METAL, 20)
	k.sphere(r * 0.14, pos + Vector3(0, r * 0.1, 0), BELL.darkened(0.3), Kit.METAL, 1)
	k.lathe([Vector2(r * 0.66, r * 0.42), Vector2(r * 0.68, r * 0.48), Vector2(r * 0.65, r * 0.54)], pos, BELL.lightened(0.2), Kit.METAL, 20)
