class_name Models
extends RefCounted
## The village's buildings, props and vehicles, generated with Kit.
## Every function builds in the local space of a model whose front faces +Z.

# ---------------------------------------------------------------- palette
# Pastels like the reference blue shop and beige office, with a few strong accents.
const CREAM := Color("ecdfbd")
const CREAM_DARK := Color("d9c79c")
const SAND := Color("e6d3ad")
const OFFWHITE := Color("f3f1ec")
const STONE := Color("d4d2cc")
const CONCRETE := Color("bdbcb8")
const SHOP_BLUE := Color("4f74b3")
const DUSK_BLUE := Color("6f8cc0")
const NAVY := Color("2e3450")
const SAGE := Color("93a89c")
const CHARCOAL := Color("41454f")
const FRAME_DARK := Color("4a4f5c")
const STEEL := Color("c7ccd3")
const CORAL := Color("df5a43")
const SUN := Color("f2c84b")
const LEAF := Color("8cc152")
const LEAF_DEEP := Color("5fa04e")
const WOOD := Color("b58a62")
const GLASS_TEAL := Color("86bdb8")
const GLASS_BLUE := Color("8fb6cc")
const GLASS_DARK := Color("5e7f88")
const ASPHALT := Color("60656f")

const HOUSE_WALLS := [Color("93a89c"), Color("ecdfbd"), Color("c9d8e8"), Color("f0d2c4"), Color("dfe5d0"), Color("e7dcef")]
const HOUSE_TRIMS := [Color("e2c48f"), Color("ffffff"), Color("f3efe6"), Color("ffffff"), Color("c99b6d"), Color("ffffff")]
const HOUSE_ROOFS := [Color("6f7480"), Color("c8664f"), Color("4f6d9a"), Color("8a6a5a"), Color("5d7a6a"), Color("7a6f96")]
const DOORS := [Color("3e5f8a"), Color("c65a46"), Color("4f8a6e"), Color("2f3446"), Color("b48452"), Color("6a5a96")]

static var _text_mats := {}
static var _font: Font


# ---------------------------------------------------------------- 3D letters

## Extruded 3D lettering. glow=true makes it light up at night (shared GLOW material).
## Raised 3D letters. `pos` is the centre of the letters on the surface they stand on; the back of
## the letters sits flush on it. With `max_w` the letters shrink so they never run past the sign.
static func text(parent: Node3D, txt: String, pos: Vector3, height: float, color: Color, glow := false, depth := 0.06, rot_y := 0.0, max_w := 0.0) -> MeshInstance3D:
	if _font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Inter", "Helvetica Neue", "Arial", "Segoe UI", "DejaVu Sans", "sans-serif"])
		f.font_weight = 700
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_font = f
	var tm := TextMesh.new()
	tm.text = txt
	tm.font = _font
	tm.font_size = 64
	tm.pixel_size = height / 46.0
	tm.depth = depth
	tm.curve_step = 1.0
	if max_w > 0.0:
		var w := tm.get_aabb().size.x
		if w > max_w:
			tm.pixel_size *= max_w / w
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.rotation.y = rot_y
	mi.position = pos + Basis(Vector3.UP, rot_y) * Vector3(0, 0, depth / 2 + 0.002)
	var key := "%s|%s" % [color.to_html(), glow]
	if not _text_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.45
		if glow:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = 0.0
		_text_mats[key] = m
	mi.material_override = _text_mats[key]
	parent.add_child(mi)
	return mi


## Night glow for the lettering made by text(glow=true).
static func set_text_glow(e: float) -> void:
	for k in _text_mats:
		var m: StandardMaterial3D = _text_mats[k]
		if m.emission_enabled:
			m.emission_energy_multiplier = e


# ---------------------------------------------------------------- building parts

## A wall in the XY plane (front at +Z) with rectangular holes cut in one row.
## holes: Array of [x0, x1, y0, y1] in wall coordinates (x from -w/2).
static func wall_holes(k: Kit, w: float, h: float, t: float, center: Vector3, holes: Array, color: Color, body: Node3D = null) -> void:
	var xs: Array = [-w / 2.0]
	var sorted := holes.duplicate()
	sorted.sort_custom(func(a, b): return a[0] < b[0])
	for hl in sorted:
		xs.append(hl[0])
		xs.append(hl[1])
	xs.append(w / 2.0)
	# solid spans between holes
	for i in range(0, xs.size(), 2):
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 - x0 > 0.01:
			_wall_piece(k, Vector3(x1 - x0, h, t), center + Vector3((x0 + x1) / 2, 0, 0), color, body)
	# above and below each hole
	for hl in sorted:
		var hw: float = hl[1] - hl[0]
		var cx: float = (hl[0] + hl[1]) / 2.0
		var y0: float = hl[2]
		var y1: float = hl[3]
		if y0 > 0.01:
			_wall_piece(k, Vector3(hw, y0, t), center + Vector3(cx, -h / 2 + y0 / 2, 0), color, body)
		if h - y1 > 0.01:
			_wall_piece(k, Vector3(hw, h - y1, t), center + Vector3(cx, -h / 2 + (y1 + h) / 2, 0), color, body)


static func _wall_piece(k: Kit, size: Vector3, pos: Vector3, color: Color, body: Node3D) -> void:
	k.box(size, pos, color, Kit.MATTE, 0.01)
	if body != null:
		Build.add_box_shape(body, size, pos)


## A door (faces +Z, bottom at y = 0) with frame, panels and handle.
static func door(k: Kit, pos: Vector3, w: float, h: float, color: Color, frame: Color, glazed := false) -> void:
	k.push(pos)
	k.box(Vector3(w, h, 0.06), Vector3(0, h / 2, 0.03), color, Kit.SATIN, 0.01)
	if glazed:
		k.box(Vector3(w * 0.6, h * 0.45, 0.02), Vector3(0, h * 0.66, 0.065), GLASS_BLUE, Kit.WINDOW, 0.0)
	else:
		k.box(Vector3(w * 0.62, h * 0.32, 0.03), Vector3(0, h * 0.7, 0.07), color.lightened(0.06), Kit.SATIN, 0.012)
	k.box(Vector3(w * 0.62, h * 0.3, 0.03), Vector3(0, h * 0.27, 0.07), color.lightened(0.06), Kit.SATIN, 0.012)
	k.box(Vector3(0.05, 0.22, 0.04), Vector3(w * 0.36, h * 0.48, 0.1), Color("d8c27a"), Kit.METAL, 0.01)
	k.box(Vector3(0.12, 0.03, 0.06), Vector3(w * 0.33, h * 0.48, 0.13), Color("d8c27a"), Kit.METAL, 0.01)
	# frame
	k.box(Vector3(0.12, h + 0.1, 0.16), Vector3(-w / 2 - 0.06, (h + 0.1) / 2, 0.06), frame)
	k.box(Vector3(0.12, h + 0.1, 0.16), Vector3(w / 2 + 0.06, (h + 0.1) / 2, 0.06), frame)
	k.box(Vector3(w + 0.36, 0.16, 0.2), Vector3(0, h + 0.1, 0.08), frame)
	k.pop()


## Front steps: n steps up to a landing at height h, width w, starting at the wall (z = 0).
static func steps(k: Kit, pos: Vector3, w: float, n: int, rise: float, run: float, color: Color, rails := false) -> void:
	k.push(pos)
	for i in n:
		var top := rise * (n - i)
		k.box(Vector3(w, top, run), Vector3(0, top / 2, run * (i + 0.5)), color, Kit.MATTE, 0.02)
	if rails:
		for x in [-w / 2 + 0.06, w / 2 - 0.06]:
			var top_p := Vector3(x, rise * n + 0.9, 0.15)
			var bot_p := Vector3(x, 0.9, run * n)
			k.tube(top_p, bot_p, 0.025, CHARCOAL)
			k.tube(Vector3(x, rise * n, 0.15), top_p, 0.025, CHARCOAL)
			k.tube(Vector3(x, 0, run * n), bot_p, 0.025, CHARCOAL)
	k.pop()


## A flat roof edge: parapet walls with a bevelled coping, roof surface inside.
static func parapet(k: Kit, w: float, d: float, y: float, h: float, color: Color, coping: Color, roof := Color("a9a9a6"), t := 0.3) -> void:
	k.box(Vector3(w - 2 * t, 0.06, d - 2 * t), Vector3(0, y + 0.03, 0), roof, Kit.MATTE, 0.0)
	for s in [-1.0, 1.0]:
		k.box(Vector3(w, h, t), Vector3(0, y + h / 2, s * (d / 2 - t / 2)), color, Kit.MATTE, 0.02)
		k.box(Vector3(t, h, d - 2 * t), Vector3(s * (w / 2 - t / 2), y + h / 2, 0), color, Kit.MATTE, 0.02)
		k.box(Vector3(w + 0.1, 0.1, t + 0.1), Vector3(0, y + h + 0.05, s * (d / 2 - t / 2)), coping, Kit.MATTE, 0.03)
		k.box(Vector3(t + 0.1, 0.1, d + 0.1), Vector3(s * (w / 2 - t / 2), y + h + 0.05, 0), coping, Kit.MATTE, 0.03)


## A pitched (gable) roof over a w x d box whose walls end at y. Ridge runs along Z.
static func gable_roof(k: Kit, w: float, d: float, y: float, rise: float, roof: Color, gable: Color, fascia: Color, over := 0.45) -> void:
	k.extrude([Vector2(-w / 2, 0), Vector2(0, rise), Vector2(w / 2, 0)], d, Vector3(0, y, 0), gable)
	var th := atan2(rise, w / 2)
	var run := w / 2 + over
	var l := run / cos(th)
	var thick := 0.16
	for s in [-1.0, 1.0]:
		var cx: float = s * run / 2
		var cy: float = y + rise - run * tan(th) / 2
		var off: Vector3 = Vector3(s * sin(th), cos(th), 0) * (thick / 2 + 0.02)
		k.box(Vector3(l, thick, d + over * 2), Vector3(cx, cy, 0) + off, roof, Kit.MATTE, 0.04, Vector3(0, 0, -s * th))
		# fascia board along the eave and a gutter
		var ex: float = s * (run - 0.02)
		var ey: float = y + rise - run * tan(th) - 0.04
		k.box(Vector3(0.06, 0.2, d + over * 2), Vector3(ex, ey, 0), fascia, Kit.MATTE, 0.02)
		k.cyl(0.07, d + over * 2, Vector3(ex + s * 0.08, ey - 0.02, 0), Color("e6e6e2"), Kit.SATIN, 10, Vector3(PI / 2, 0, 0), 0.0)
	# bargeboards on the gable ends
	for z in [-1.0, 1.0]:
		for s in [-1.0, 1.0]:
			var cx2: float = s * run / 2
			var cy2: float = y + rise - run * tan(th) / 2
			var off2: Vector3 = Vector3(s * sin(th), cos(th), 0) * 0.02
			k.box(Vector3(l + 0.05, 0.24, 0.07), Vector3(cx2, cy2, z * (d / 2 + over + 0.01)) + off2, fascia, Kit.MATTE, 0.02, Vector3(0, 0, -s * th))
	k.box(Vector3(0.3, 0.14, d + over * 2 + 0.1), Vector3(0, y + rise + 0.1, 0), roof.darkened(0.15), Kit.MATTE, 0.05)


## A downpipe from a roof edge to the ground (at wall face, local x/z).
static func downpipe(k: Kit, x: float, z: float, top: float, color := Color("dcdcd8")) -> void:
	k.cyl(0.05, top - 0.2, Vector3(x, (top - 0.2) / 2 + 0.1, z), color, Kit.SATIN, 10, Vector3.ZERO, 0.0)
	for y in range(1, int(top), 2):
		k.cyl(0.065, 0.05, Vector3(x, y, z), color.darkened(0.1), Kit.SATIN, 10, Vector3.ZERO, 0.0)
	k.box(Vector3(0.12, 0.08, 0.25), Vector3(x, 0.12, z + 0.06), color, Kit.SATIN, 0.02)


## A rooftop water tank on legs (like the reference tenement).
static func water_tank(k: Kit, pos: Vector3, color := Color("e9d9a6")) -> void:
	for a in 4:
		var ang := a * PI / 2 + PI / 4
		var p := pos + Vector3(cos(ang) * 0.55, 0, sin(ang) * 0.55)
		k.tube(p, p + Vector3(0, 1.0, 0), 0.04, Color("8a8f98"))
	k.cyl(0.85, 0.08, pos + Vector3(0, 1.0, 0), Color("8a8f98"), Kit.METAL, 16)
	k.lathe([Vector2(0, 0), Vector2(0.72, 0), Vector2(0.75, 0.05), Vector2(0.75, 1.5), Vector2(0.8, 1.55), Vector2(0.06, 2.05), Vector2(0, 2.08)], pos + Vector3(0, 1.04, 0), color, Kit.MATTE, 20)
	for y in [0.45, 0.95]:
		k.cyl(0.77, 0.05, pos + Vector3(0, 1.04 + y, 0), color.darkened(0.2), Kit.METAL, 20, Vector3.ZERO, 0.0)


# ---------------------------------------------------------------- houses

## A house on an 8 x 8 footprint. Three styles; idx varies colours and details.
static func house(k: Kit, idx: int, s: Vector3) -> void:
	var st := idx % 3
	var wall: Color = HOUSE_WALLS[idx % HOUSE_WALLS.size()]
	var trim: Color = HOUSE_TRIMS[idx % HOUSE_TRIMS.size()]
	var roof: Color = HOUSE_ROOFS[idx % HOUSE_ROOFS.size()]
	var doorc: Color = DOORS[idx % DOORS.size()]
	var w := s.x
	var d := s.z
	var fz := d / 2
	var plinth := 0.45
	# plinth and main volume
	var h := 6.2 if st == 0 else (4.4 if st == 1 else 5.6)
	k.box(Vector3(w + 0.1, plinth, d + 0.1), Vector3(0, plinth / 2, 0), STONE.darkened(0.05), Kit.MATTE, 0.03)
	k.box(Vector3(w, h - plinth, d), Vector3(0, plinth + (h - plinth) / 2, 0), wall, Kit.MATTE, 0.03)
	var rng := RandomNumberGenerator.new()
	rng.seed = idx * 31 + 5
	match st:
		0:
			# two-storey townhouse: cornice, string course, water tank or roof hatch
			k.box(Vector3(w + 0.16, 0.14, d + 0.16), Vector3(0, 3.25, 0), wall.darkened(0.08), Kit.MATTE, 0.04)
			parapet(k, w + 0.2, d + 0.2, h, 0.55, wall, wall.lightened(0.15), Color("9e9fa0"), 0.25)
			k.box(Vector3(w + 0.5, 0.22, d + 0.5), Vector3(0, h + 0.18, 0), wall.lightened(0.12), Kit.MATTE, 0.06)
			for y in [1.75, 4.6]:
				for x in [-2.6, 0.0, 2.6]:
					if y < 3.0 and absf(x) < 0.1:
						continue
					_house_window(k, Vector3(x, y, fz), 1.15, 1.6, trim, rng)
			for y2 in [1.75, 4.6]:
				for z in [-1.8, 1.8]:
					k.push(Vector3(w / 2, 0, z), PI / 2)
					_house_window(k, Vector3(0, y2, 0), 1.0, 1.5, trim, rng)
					k.pop()
					k.push(Vector3(-w / 2, 0, z), -PI / 2)
					_house_window(k, Vector3(0, y2, 0), 1.0, 1.5, trim, rng)
					k.pop()
			if idx % 2 == 0:
				water_tank(k, Vector3(1.8, h, -1.6))
			else:
				k.box(Vector3(2.0, 1.6, 1.6), Vector3(-1.6, h + 0.8, -1.8), wall.darkened(0.05), Kit.MATTE, 0.05)
				door(k, Vector3(-1.6, h, -1.0), 0.8, 1.4, wall.darkened(0.25), wall.lightened(0.1))
			k.ac_unit(Vector3(w / 2 + 0.17, 3.9, 0.0), Color("f0f1f2"), PI / 2)
			k.roof_vent(Vector3(-2.4, h, 1.6), Color("d9dbde"), 1)
		1:
			# cottage with a pitched roof and a porch
			gable_roof(k, w, d, h, 2.6, roof, wall, trim)
			for x in [-2.5, 2.5]:
				_house_window(k, Vector3(x, 2.2, fz), 1.3, 1.5, trim, rng, true)
			for z in [-1.8, 1.8]:
				for side in [-1.0, 1.0]:
					k.push(Vector3(side * w / 2, 0, z), side * PI / 2)
					_house_window(k, Vector3(0, 2.2, 0), 1.0, 1.3, trim, rng)
					k.pop()
			# gable window
			_house_window(k, Vector3(0, h + 0.85, fz), 0.8, 0.9, trim, rng)
			# chimney
			k.box(Vector3(0.8, 2.6, 0.8), Vector3(2.0, h + 1.9, -1.8), Color("b9705a"), Kit.MATTE, 0.04)
			k.box(Vector3(0.95, 0.14, 0.95), Vector3(2.0, h + 3.25, -1.8), Color("cfcfca"), Kit.MATTE, 0.04)
			# porch roof on two posts
			k.box(Vector3(2.6, 0.12, 1.5), Vector3(0, 2.95, fz + 0.75), roof, Kit.MATTE, 0.04, Vector3(-0.12, 0, 0))
			for x in [-1.15, 1.15]:
				k.box(Vector3(0.14, 2.6, 0.14), Vector3(x, 1.75, fz + 1.35), trim, Kit.MATTE, 0.03)
			downpipe(k, w / 2 - 0.15, fz + 0.12, h)
			downpipe(k, -w / 2 + 0.15, fz + 0.12, h)
		_:
			# modern block: cladding panel, big window, flat slab roof
			k.box(Vector3(w + 0.9, 0.28, d + 0.9), Vector3(0, h + 0.14, 0), OFFWHITE, Kit.MATTE, 0.07)
			k.box(Vector3(3.2, h - plinth - 0.2, 0.08), Vector3(-2.2, plinth + (h - plinth) / 2, fz + 0.04), WOOD, Kit.MATTE, 0.02)
			for i in 10:
				k.box(Vector3(0.02, h - plinth - 0.2, 0.02), Vector3(-3.7 + i * 0.32, plinth + (h - plinth) / 2, fz + 0.09), WOOD.darkened(0.15), Kit.MATTE, 0.0)
			k.window(2.6, 2.4, Vector3(2.1, 2.4, fz), FRAME_DARK, Kit.WINDOW if rng.randf() < 0.6 else Kit.GLASS, 3, GLASS_BLUE, false)
			k.window(1.6, 1.0, Vector3(-2.2, 4.0, fz + 0.08), FRAME_DARK, Kit.WINDOW, 0, GLASS_BLUE, false)
			for side in [-1.0, 1.0]:
				k.push(Vector3(side * w / 2, 0, 0), side * PI / 2)
				k.window(3.0, 1.3, Vector3(0, 3.2, 0), FRAME_DARK, Kit.WINDOW if rng.randf() < 0.5 else Kit.GLASS, 3, GLASS_BLUE, false)
				k.pop()
			k.ac_unit(Vector3(-w / 2 - 0.17, 1.6, -1.5), Color("f0f1f2"), -PI / 2)
			k.roof_vent(Vector3(-2.0, h + 0.28, -1.5), Color("dfe1e3"), 2)
			k.railing(Vector3(-w / 2 - 0.3, h + 0.28, fz + 0.3), Vector3(w / 2 + 0.3, h + 0.28, fz + 0.3), 0.9, STEEL, 1.4)
	# front door, steps and lamp (door left of centre on the modern block)
	var dx := 0.0 if st != 2 else -0.0
	if st == 2:
		dx = 0.2
		door(k, Vector3(dx, plinth, fz + 0.08), 1.0, 2.2, doorc, FRAME_DARK, true)
	else:
		door(k, Vector3(dx, plinth, fz), 1.05, 2.25, doorc, trim)
	steps(k, Vector3(dx, 0, fz), 1.7, 3, plinth / 3, 0.32, STONE, st == 0)
	k.wall_lamp(Vector3(dx + 0.95, plinth + 2.0, fz + 0.02))
	# house number plate
	k.box(Vector3(0.28, 0.2, 0.03), Vector3(dx - 0.85, plinth + 1.9, fz + 0.03), NAVY, Kit.SATIN, 0.01)
	# front path, mailbox, shrubs and a low hedge
	k.box(Vector3(1.6, 0.06, 2.0), Vector3(dx, 0.03, fz + 2.0), Color("dcd8cf"), Kit.MATTE, 0.02)
	k.box(Vector3(0.08, 1.0, 0.08), Vector3(1.5, 0.5, fz + 2.9), CHARCOAL, Kit.SATIN, 0.01)
	k.box(Vector3(0.32, 0.34, 0.5), Vector3(1.5, 1.12, fz + 2.9), DOORS[(idx + 2) % DOORS.size()], Kit.SATIN, 0.08)
	for x in [-1.9, 1.9]:
		k.blob(Vector3(0.75, 0.55, 0.6), Vector3(x, 0.45, fz + 0.75), [LEAF, LEAF_DEEP][(idx + int(x > 0)) % 2], Kit.LEAF, 1, idx + int(x * 10), 0.12)
	for x in [-3.2, 3.2]:
		k.box(Vector3(1.6, 0.7, 0.6), Vector3(x, 0.35, fz + 2.6), LEAF_DEEP, Kit.LEAF, 0.22)



## A house window with frame, sill, lintel and sometimes shutters or a flower box.
static func _house_window(k: Kit, pos: Vector3, w: float, h: float, trim: Color, rng: RandomNumberGenerator, shutters := false) -> void:
	var lit := rng.randf() < 0.55
	k.window(w, h, pos, trim, Kit.WINDOW if lit else Kit.GLASS, 1, GLASS_BLUE)
	k.box(Vector3(w + 0.24, 0.14, 0.14), pos + Vector3(0, h / 2 + 0.07, 0.07), trim.darkened(0.05), Kit.MATTE, 0.03)
	if shutters:
		for s in [-1.0, 1.0]:
			k.box(Vector3(0.42, h, 0.05), pos + Vector3(s * (w / 2 + 0.25), 0, 0.03), trim.darkened(0.35), Kit.SATIN, 0.015)
			for i in 6:
				k.box(Vector3(0.36, 0.02, 0.03), pos + Vector3(s * (w / 2 + 0.25), -h / 2 + 0.15 + i * h / 6.5, 0.065), trim.darkened(0.42), Kit.SATIN, 0.0)
	elif rng.randf() < 0.35:
		k.box(Vector3(w, 0.22, 0.24), pos + Vector3(0, -h / 2 - 0.16, 0.16), WOOD, Kit.MATTE, 0.02)
		for i in 3:
			k.blob(Vector3(0.18, 0.13, 0.12), pos + Vector3(-w / 3 + i * w / 3, -h / 2 + 0.0, 0.17), [Color("f28fb0"), LEAF, Color("f7d354")][i], Kit.LEAF, 0, i)


# ---------------------------------------------------------------- street furniture

static func street_lamp(k: Kit, arm_dir := 1.0) -> void:
	k.cyl(0.2, 0.3, Vector3(0, 0.15, 0), CHARCOAL, Kit.SATIN, 16)
	k.lathe([Vector2(0.09, 0.3), Vector2(0.07, 1.2), Vector2(0.06, 5.0), Vector2(0.0, 5.02)], Vector3.ZERO, CHARCOAL, Kit.SATIN, 12)
	k.tube(Vector3(0, 4.85, 0), Vector3(0, 5.0, arm_dir * 1.1), 0.04, CHARCOAL, Kit.SATIN)
	k.box(Vector3(0.36, 0.12, 0.75), Vector3(0, 5.0, arm_dir * 1.35), CHARCOAL, Kit.SATIN, 0.04)
	k.box(Vector3(0.28, 0.02, 0.6), Vector3(0, 4.935, arm_dir * 1.35), Color("fff5dd"), Kit.GLOW, 0.0)


static func bench(k: Kit, wood := WOOD, frame := CHARCOAL) -> void:
	for i in 3:
		k.box(Vector3(1.9, 0.05, 0.13), Vector3(0, 0.46, -0.16 + i * 0.16), wood, Kit.MATTE, 0.02)
	for i in 2:
		k.box(Vector3(1.9, 0.12, 0.04), Vector3(0, 0.66 + i * 0.17, -0.3 - i * 0.03), wood, Kit.MATTE, 0.015, Vector3(-0.15, 0, 0))
	for x in [-0.8, 0.8]:
		k.box(Vector3(0.06, 0.44, 0.06), Vector3(x, 0.22, 0.14), frame, Kit.SATIN, 0.01)
		k.box(Vector3(0.06, 0.9, 0.06), Vector3(x, 0.45, -0.25), frame, Kit.SATIN, 0.01, Vector3(-0.15, 0, 0))
		k.box(Vector3(0.06, 0.05, 0.5), Vector3(x, 0.42, -0.04), frame, Kit.SATIN, 0.01)
		k.box(Vector3(0.05, 0.04, 0.42), Vector3(x, 0.66, 0.0), frame, Kit.SATIN, 0.01)


static func bin(k: Kit, pos: Vector3, color := Color("5f8f6a")) -> void:
	k.lathe([Vector2(0, 0), Vector2(0.2, 0), Vector2(0.24, 0.8), Vector2(0.26, 0.82), Vector2(0.26, 0.9), Vector2(0.0, 0.92)], pos, color, Kit.SATIN, 16)
	k.cyl(0.15, 0.04, pos + Vector3(0, 0.92, 0), Color("2a2d33"), Kit.MATTE, 16, Vector3.ZERO, 0.0)


static func wheelie_bin(k: Kit, pos: Vector3, color: Color, rot_y := 0.0) -> void:
	k.push(pos, rot_y)
	k.box(Vector3(0.58, 0.95, 0.72), Vector3(0, 0.55, 0), color, Kit.SATIN, 0.05)
	k.box(Vector3(0.64, 0.07, 0.8), Vector3(0, 1.06, 0.02), color.darkened(0.2), Kit.SATIN, 0.03)
	for x in [-0.25, 0.25]:
		k.cyl(0.09, 0.06, Vector3(x, 0.1, -0.33), Color("222428"), Kit.MATTE, 12, Vector3(0, 0, PI / 2), 0.01)
	k.pop()


static func bollard(k: Kit, pos: Vector3, color := CHARCOAL) -> void:
	k.lathe([Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.8), Vector2(0.08, 0.88), Vector2(0, 0.9)], pos, color, Kit.SATIN, 12)
	k.cyl(0.105, 0.05, pos + Vector3(0, 0.7, 0), Color("e8e8e8"), Kit.SATIN, 12, Vector3.ZERO, 0.0)


static func sign_post(k: Kit, pos: Vector3, plate: Color, h := 2.2, rot_y := 0.0) -> void:
	k.push(pos, rot_y)
	k.cyl(0.035, h, Vector3(0, h / 2, 0), STEEL, Kit.METAL, 8)
	k.box(Vector3(0.45, 0.6, 0.03), Vector3(0, h - 0.3, 0.04), plate, Kit.SATIN, 0.02)
	k.box(Vector3(0.38, 0.53, 0.01), Vector3(0, h - 0.3, 0.06), plate.lightened(0.08), Kit.SATIN, 0.0)
	k.pop()


# ---------------------------------------------------------------- vehicles

## A small rounded classic convertible (the coral roadster from the reference).
static func roadster(k: Kit, color := CORAL) -> void:
	var body := color
	k.box(Vector3(1.7, 0.55, 4.0), Vector3(0, 0.58, 0), body, Kit.SATIN, 0.24)
	k.box(Vector3(1.66, 0.35, 1.5), Vector3(0, 0.86, 1.15), body, Kit.SATIN, 0.17, Vector3(0.12, 0, 0))
	k.box(Vector3(1.66, 0.35, 1.4), Vector3(0, 0.86, -1.25), body, Kit.SATIN, 0.17, Vector3(-0.1, 0, 0))
	# interior and seats
	k.box(Vector3(1.4, 0.1, 1.5), Vector3(0, 0.88, -0.1), Color("e9dcc3"), Kit.MATTE, 0.03)
	for x in [-0.36, 0.36]:
		k.box(Vector3(0.55, 0.5, 0.18), Vector3(x, 1.1, -0.55), Color("efe4cf"), Kit.MATTE, 0.08, Vector3(-0.2, 0, 0))
	k.box(Vector3(1.4, 0.38, 0.03), Vector3(0, 1.12, 0.52), Color("a9c6d6"), Kit.GLASS, 0.0, Vector3(-0.5, 0, 0))
	k.tube(Vector3(-0.7, 0.95, 0.42), Vector3(-0.7, 1.32, 0.62), 0.02, STEEL)
	k.tube(Vector3(0.7, 0.95, 0.42), Vector3(0.7, 1.32, 0.62), 0.02, STEEL)
	k.cyl(0.17, 0.03, Vector3(-0.36, 1.08, 0.25), Color("2e2e33"), Kit.SATIN, 16, Vector3(0.9, 0, 0), 0.0)
	# lights and bumpers
	for x in [-0.6, 0.6]:
		k.sphere(0.13, Vector3(x, 0.75, 1.92), Color("fffbe8"), Kit.GLOW)
		k.box(Vector3(0.2, 0.1, 0.05), Vector3(x, 0.62, -1.99), Color("c0392b"), Kit.SATIN, 0.02)
	k.box(Vector3(1.6, 0.07, 0.08), Vector3(0, 0.4, 2.03), STEEL, Kit.METAL, 0.03)
	k.box(Vector3(1.6, 0.07, 0.08), Vector3(0, 0.4, -2.03), STEEL, Kit.METAL, 0.03)
	_wheels(k, 0.84, [1.3, -1.3], 0.34, 0.22)


static func hatchback(k: Kit, color: Color) -> void:
	k.box(Vector3(1.75, 0.75, 3.9), Vector3(0, 0.68, 0), color, Kit.SATIN, 0.22)
	k.box(Vector3(1.6, 0.62, 2.3), Vector3(0, 1.32, -0.3), color, Kit.SATIN, 0.2)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.03, 0.42, 1.9), Vector3(s * 0.8, 1.36, -0.3), GLASS_DARK, Kit.GLASS, 0.0)
	k.box(Vector3(1.4, 0.45, 0.03), Vector3(0, 1.35, 0.86), GLASS_DARK, Kit.GLASS, 0.0, Vector3(-0.55, 0, 0))
	k.box(Vector3(1.4, 0.4, 0.03), Vector3(0, 1.36, -1.46), GLASS_DARK, Kit.GLASS, 0.0, Vector3(0.35, 0, 0))
	for x in [-0.62, 0.62]:
		k.box(Vector3(0.32, 0.12, 0.05), Vector3(x, 0.86, 1.94), Color("fffbe8"), Kit.GLOW, 0.03)
		k.box(Vector3(0.28, 0.12, 0.05), Vector3(x, 0.92, -1.94), Color("c0392b"), Kit.SATIN, 0.03)
	k.box(Vector3(1.78, 0.18, 0.12), Vector3(0, 0.42, 1.96), Color("3a3d44"), Kit.SATIN, 0.05)
	k.box(Vector3(1.78, 0.18, 0.12), Vector3(0, 0.42, -1.96), Color("3a3d44"), Kit.SATIN, 0.05)
	_wheels(k, 0.86, [1.25, -1.25], 0.34, 0.24)


static func _wheels(k: Kit, track: float, zs: Array, r: float, w: float) -> void:
	for z in zs:
		for s in [-1.0, 1.0]:
			k.cyl(r, w, Vector3(s * track, r, z), Color("26272b"), Kit.MATTE, 20, Vector3(0, 0, PI / 2), 0.06)
			k.cyl(r * 0.55, w + 0.02, Vector3(s * track, r, z), Color("d5d8dd"), Kit.METAL, 16, Vector3(0, 0, PI / 2), 0.02)


## A delivery truck. cargo colours the box (role), cab is white.
static func truck(k: Kit, cargo: Color) -> void:
	var cab := Color("f4f4f2")
	k.box(Vector3(2.15, 0.4, 6.0), Vector3(0, 0.62, 0), Color("34363d"), Kit.SATIN, 0.05)
	# cab
	k.box(Vector3(2.2, 1.55, 1.75), Vector3(0, 1.45, 2.05), cab, Kit.SATIN, 0.18)
	k.box(Vector3(2.15, 0.55, 1.4), Vector3(0, 2.45, 1.95), cab, Kit.SATIN, 0.2)
	k.box(Vector3(2.0, 0.85, 0.04), Vector3(0, 2.05, 2.93), GLASS_DARK, Kit.GLASS, 0.0, Vector3(-0.12, 0, 0))
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.04, 0.7, 0.9), Vector3(s * 1.1, 2.05, 2.15), GLASS_DARK, Kit.GLASS, 0.0)
		k.tube(Vector3(s * 1.1, 2.0, 2.75), Vector3(s * 1.35, 2.1, 2.75), 0.025, CHARCOAL, Kit.SATIN)
		k.box(Vector3(0.08, 0.35, 0.18), Vector3(s * 1.38, 2.05, 2.75), CHARCOAL, Kit.SATIN, 0.03)
		k.box(Vector3(0.03, 1.1, 0.03), Vector3(s * 1.105, 1.35, 1.25), cab.darkened(0.15), Kit.SATIN, 0.0)
	k.box(Vector3(1.4, 0.4, 0.06), Vector3(0, 1.1, 2.93), Color("3a3d44"), Kit.SATIN, 0.03)
	for i in 4:
		k.box(Vector3(1.3, 0.03, 0.04), Vector3(0, 0.96 + i * 0.09, 2.965), Color("6a6d75"), Kit.METAL, 0.0)
	for x in [-0.82, 0.82]:
		k.box(Vector3(0.34, 0.2, 0.06), Vector3(x, 1.12, 2.93), Color("fffbe8"), Kit.GLOW, 0.04)
	k.box(Vector3(2.3, 0.3, 0.2), Vector3(0, 0.75, 3.0), Color("3a3d44"), Kit.SATIN, 0.06)
	# cargo box with ribs and rear doors
	k.box(Vector3(2.35, 2.55, 3.9), Vector3(0, 2.15, -0.95), cargo, Kit.SATIN, 0.08)
	for s in [-1.0, 1.0]:
		for i in 6:
			k.box(Vector3(0.04, 2.4, 0.06), Vector3(s * 1.18, 2.15, -2.6 + i * 0.66), cargo.darkened(0.1), Kit.SATIN, 0.01)
		k.box(Vector3(0.06, 0.4, 3.6), Vector3(s * 1.18, 2.15, -0.95), Color.WHITE.lerp(cargo, 0.25), Kit.SATIN, 0.02)
	k.box(Vector3(2.2, 2.4, 0.04), Vector3(0, 2.15, -2.91), cargo.darkened(0.08), Kit.SATIN, 0.01)
	k.box(Vector3(0.03, 2.3, 0.05), Vector3(0, 2.15, -2.93), cargo.darkened(0.3), Kit.SATIN, 0.0)
	for x in [-0.35, 0.35]:
		k.tube(Vector3(x, 1.2, -2.96), Vector3(x, 3.1, -2.96), 0.02, STEEL)
	for x in [-0.9, 0.9]:
		k.box(Vector3(0.22, 0.14, 0.05), Vector3(x, 0.78, -2.93), Color("d0453a"), Kit.SATIN, 0.02)
	_wheels(k, 0.95, [2.0, -0.6, -1.9], 0.46, 0.32)


# ---------------------------------------------------------------- trees

## Tree variants for MultiMesh. Returns an ArrayMesh with trunk and foliage.
static func tree_mesh(variant: int) -> ArrayMesh:
	var k := Kit.new()
	var bark := Color("8a6a52")
	match variant:
		0:
			# round deciduous: a cluster of faceted blobs
			k.lathe([Vector2(0.26, 0), Vector2(0.18, 0.5), Vector2(0.14, 2.6), Vector2(0.0, 2.8)], Vector3.ZERO, bark, Kit.MATTE, 8)
			k.tube(Vector3(0, 1.9, 0), Vector3(0.6, 2.7, 0.2), 0.08, bark, Kit.MATTE, 6)
			k.tube(Vector3(0, 2.1, 0), Vector3(-0.5, 2.9, -0.2), 0.07, bark, Kit.MATTE, 6)
			k.blob(Vector3(1.6, 1.4, 1.6), Vector3(0, 3.5, 0), Color("86bf55"), Kit.LEAF, 1, 1, 0.12)
			k.blob(Vector3(1.1, 1.0, 1.1), Vector3(0.95, 3.1, 0.4), Color("7cb84f"), Kit.LEAF, 1, 2, 0.12)
			k.blob(Vector3(1.0, 0.95, 1.0), Vector3(-0.9, 3.3, -0.3), Color("8fc65c"), Kit.LEAF, 1, 3, 0.12)
			k.blob(Vector3(0.9, 0.85, 0.9), Vector3(0.2, 4.5, -0.2), Color("98cc62"), Kit.LEAF, 1, 4, 0.12)
		1:
			# tall clipped lollipop (like the reference street trees)
			k.lathe([Vector2(0.14, 0), Vector2(0.11, 0.4), Vector2(0.09, 2.2), Vector2(0.0, 2.3)], Vector3.ZERO, bark, Kit.MATTE, 8)
			k.box(Vector3(1.5, 2.6, 1.5), Vector3(0, 3.4, 0), Color("8cc152"), Kit.LEAF, 0.6)
		2:
			# conifer: stacked faceted cones
			k.lathe([Vector2(0.18, 0), Vector2(0.14, 1.2), Vector2(0.0, 1.3)], Vector3.ZERO, bark, Kit.MATTE, 8)
			for i in 4:
				var r := 1.6 - i * 0.33
				var y := 1.0 + i * 1.05
				k.lathe([Vector2(0, 0), Vector2(r, 0.15), Vector2(r * 0.95, 0.3), Vector2(0, 1.7)], Vector3(0, y, 0), Color("5f9f62").lightened(i * 0.04), Kit.LEAF, 7, Vector3(0, i * 0.4, 0))
		_:
			# wide low tree with an irregular crown
			k.lathe([Vector2(0.3, 0), Vector2(0.2, 0.6), Vector2(0.17, 2.0), Vector2(0.0, 2.2)], Vector3.ZERO, bark, Kit.MATTE, 8)
			k.tube(Vector3(0, 1.6, 0), Vector3(1.0, 2.6, 0.3), 0.1, bark, Kit.MATTE, 6)
			k.tube(Vector3(0, 1.7, 0), Vector3(-0.9, 2.5, -0.4), 0.09, bark, Kit.MATTE, 6)
			k.blob(Vector3(1.5, 1.0, 1.4), Vector3(0.9, 3.0, 0.3), Color("9bc95d"), Kit.LEAF, 1, 11, 0.14)
			k.blob(Vector3(1.4, 1.0, 1.3), Vector3(-0.9, 2.9, -0.4), Color("8bc055"), Kit.LEAF, 1, 12, 0.14)
			k.blob(Vector3(1.3, 1.1, 1.3), Vector3(0, 3.6, 0), Color("a5d06a"), Kit.LEAF, 1, 13, 0.14)
	return k.to_mesh()


# ---------------------------------------------------------------- walk-in shells

## Walls, floor and ceiling of a building you can walk into, door gap at +Z centre.
## holes: extra openings in the front wall as [x0, x1, y0, y1]. Adds collision to body.
static func shell(k: Kit, body: Node3D, size: Vector3, wall: Color, door_w: float, door_h: float, holes := [], inner := Color("f1ede4"), floor_c := Color("e9e3d6")) -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	var t := 0.4
	# outer skin (exterior colour) and a thin inner lining (interior colour)
	_wall_piece(k, Vector3(w, h, t), Vector3(0, h / 2, -d / 2 + t / 2), wall, body)
	_wall_piece(k, Vector3(t, h, d - 2 * t), Vector3(-w / 2 + t / 2, h / 2, 0), wall, body)
	_wall_piece(k, Vector3(t, h, d - 2 * t), Vector3(w / 2 - t / 2, h / 2, 0), wall, body)
	var all := holes.duplicate()
	all.append([-door_w / 2, door_w / 2, 0.0, door_h])
	wall_holes(k, w, h, t, Vector3(0, h / 2, d / 2 - t / 2), all, wall, body)
	# interior lining: lighter walls, skirting
	k.box(Vector3(w - 2 * t, h - 0.1, 0.02), Vector3(0, h / 2, -d / 2 + t + 0.01), inner, Kit.MATTE, 0.0)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.02, h - 0.1, d - 2 * t), Vector3(s * (w / 2 - t - 0.01), h / 2, 0), inner, Kit.MATTE, 0.0)
		k.box(Vector3(0.04, 0.14, d - 2 * t), Vector3(s * (w / 2 - t - 0.03), 0.07, 0), inner.darkened(0.25), Kit.SATIN, 0.01)
	k.box(Vector3(w - 2 * t, 0.14, 0.04), Vector3(0, 0.07, -d / 2 + t + 0.03), inner.darkened(0.25), Kit.SATIN, 0.01)
	# floor with a soft tile grid
	k.box(Vector3(w - 2 * t, 0.04, d - t), Vector3(0, 0.02, t / 2), floor_c, Kit.SATIN, 0.0)
	var gx := -w / 2 + t + 1.2
	while gx < w / 2 - t - 0.1:
		k.box(Vector3(0.025, 0.006, d - 2 * t), Vector3(gx, 0.043, 0), floor_c.darkened(0.08), Kit.MATTE, 0.0)
		gx += 1.2
	var gz := -d / 2 + t + 1.2
	while gz < d / 2 - t - 0.1:
		k.box(Vector3(w - 2 * t, 0.006, 0.025), Vector3(0, 0.043, gz), floor_c.darkened(0.08), Kit.MATTE, 0.0)
		gz += 1.2
	# ceiling with light panels
	k.box(Vector3(w - 2 * t, 0.1, d - 2 * t), Vector3(0, h - 0.05, 0), inner.lightened(0.3), Kit.MATTE, 0.0)
	var px := -w / 2 + 2.5
	while px < w / 2 - 1.5:
		var pz := -d / 2 + 2.5
		while pz < d / 2 - 1.5:
			k.box(Vector3(1.1, 0.04, 1.1), Vector3(px, h - 0.12, pz), Color("fffdf5"), Kit.GLOW, 0.01)
			pz += 3.5
		px += 3.5
	# door reveal
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.08, door_h, t + 0.04), Vector3(s * (door_w / 2 + 0.02), door_h / 2, d / 2 - t / 2), wall.darkened(0.12), Kit.SATIN, 0.01)
	k.box(Vector3(door_w + 0.12, 0.08, t + 0.04), Vector3(0, door_h, d / 2 - t / 2), wall.darkened(0.12), Kit.SATIN, 0.01)


## Lay rectangular tiles over a wall face (front at +Z, z = face) avoiding holes.
static func tile_face(k: Kit, w: float, h: float, y0: float, z: float, tw: float, th: float, color: Color, holes := [], alt := Color(0, 0, 0, 0)) -> void:
	var nx := maxi(1, int(round(w / tw)))
	var ny := maxi(1, int(round(h / th)))
	var cw := w / nx
	var ch := h / ny
	for j in ny:
		for i in nx:
			var x0 := -w / 2 + i * cw
			var yb := y0 + j * ch
			var skip := false
			for hl in holes:
				if x0 + cw > hl[0] + 0.01 and x0 < hl[1] - 0.01 and yb + ch > hl[2] + 0.01 and yb < hl[3] - 0.01:
					skip = true
					break
			if skip:
				continue
			var c := color
			if alt.a > 0.0 and (i * 7 + j * 3) % 5 == 0:
				c = alt
			k.box(Vector3(cw - 0.03, ch - 0.03, 0.04), Vector3(x0 + cw / 2, yb + ch / 2, z + 0.02), c, Kit.SATIN, 0.012)


# ---------------------------------------------------------------- Town Hall

static func town_hall(k: Kit, body: Node3D, s: Vector3) -> void:
	var w := s.x
	var h := s.y
	var d := s.z
	var fz := d / 2
	var wall := CREAM
	var dark := FRAME_DARK
	shell(k, body, s, wall, 3.0, 3.4, [], Color("f3eee3"), Color("e6dfd0"))
	# stone plinth and floor band
	for side in 4:
		k.push(Vector3.ZERO, side * PI / 2)
		var span := w if side % 2 == 0 else d
		var depth := d if side % 2 == 0 else w
		if side == 0:
			for seg in [[-w / 2, -1.6], [1.6, w / 2]]:
				k.box(Vector3(seg[1] - seg[0], 0.55, 0.12), Vector3((seg[0] + seg[1]) / 2, 0.275, depth / 2 + 0.06), STONE, Kit.MATTE, 0.03)
		else:
			k.box(Vector3(span, 0.55, 0.12), Vector3(0, 0.275, depth / 2 + 0.06), STONE, Kit.MATTE, 0.03)
		k.box(Vector3(span + 0.1, 0.2, 0.14), Vector3(0, 3.55, depth / 2 + 0.07), CREAM_DARK, Kit.MATTE, 0.04)
		# pilasters with windows between them
		var n := int(round(span / 2.6))
		var bay := span / n
		for i in n + 1:
			var px := -span / 2 + i * bay
			if side == 0 and absf(px) < 2.6:
				continue
			k.box(Vector3(0.36, h - 0.55, 0.16), Vector3(clampf(px, -span / 2 + 0.18, span / 2 - 0.18), 0.55 + (h - 0.55) / 2, depth / 2 + 0.08), CREAM.lightened(0.18), Kit.MATTE, 0.03)
		for i in n:
			var cx := -span / 2 + (i + 0.5) * bay
			if side == 0 and absf(cx) < 2.7:
				continue
			for y in [1.95, 5.3]:
				var lit := (i + side + int(y)) % 3 != 0
				k.window(bay - 0.9, 2.2, Vector3(cx, y, depth / 2), dark, Kit.WINDOW if lit else Kit.GLASS, 2, GLASS_TEAL, false)
				k.box(Vector3(bay - 0.7, 0.08, 0.2), Vector3(cx, y - 1.15, depth / 2 + 0.1), CREAM_DARK, Kit.MATTE, 0.02)
		k.pop()
	# deep cornice, parapet and roof kit
	k.box(Vector3(w + 0.7, 0.75, d + 0.7), Vector3(0, h + 0.37, 0), CREAM_DARK.lightened(0.15), Kit.MATTE, 0.08)
	k.box(Vector3(w + 0.85, 0.12, d + 0.85), Vector3(0, h + 0.06, 0), CREAM_DARK, Kit.MATTE, 0.04)
	parapet(k, w + 0.7, d + 0.7, h + 0.75, 0.5, CREAM_DARK.lightened(0.15), OFFWHITE, Color("a3a39f"), 0.3)
	for p in [Vector3(-4.5, h + 0.8, -2.5), Vector3(-2.8, h + 0.8, -2.5)]:
		k.roof_vent(p, Color("e8e9eb"), 0)
	k.roof_vent(Vector3(3.8, h + 0.8, -2.0), Color("e5e7ea"), 2)
	k.roof_vent(Vector3(5.6, h + 0.8, -2.0), Color("e5e7ea"), 2)
	k.ladder(Vector3(w / 2 - 1.5, 0, -d / 2 - 0.08), h + 1.25, STEEL, PI)
	# entrance portal (navy), canopy and glass sidelights
	k.box(Vector3(0.7, 5.2, 1.0), Vector3(-2.15, 2.6, fz + 0.5), NAVY, Kit.SATIN, 0.05)
	k.box(Vector3(0.7, 5.2, 1.0), Vector3(2.15, 2.6, fz + 0.5), NAVY, Kit.SATIN, 0.05)
	k.box(Vector3(5.0, 0.9, 1.0), Vector3(0, 5.65, fz + 0.5), NAVY, Kit.SATIN, 0.05)
	k.box(Vector3(4.2, 0.16, 2.4), Vector3(0, 3.62, fz + 1.2), OFFWHITE, Kit.MATTE, 0.05)
	for x in [-1.25, 1.25]:
		k.box(Vector3(0.5, 0.03, 0.5), Vector3(x, 3.53, fz + 1.6), Color("fff3da"), Kit.GLOW, 0.01)
	k.window(3.0, 1.3, Vector3(0, 4.45, fz + 0.04), dark, Kit.WINDOW, 3, GLASS_TEAL, false)
	# entrance mat and forecourt paving
	k.box(Vector3(2.6, 0.02, 1.4), Vector3(0, 0.012, fz + 0.9), Color("4b4f5a"), Kit.MATTE, 0.0)
	var tz := fz + 0.1
	while tz < fz + 4.9:
		var tx := -w / 2
		var row := int((tz - fz) / 1.0)
		while tx < w / 2 - 0.01:
			k.box(Vector3(0.97, 0.06, 0.97), Vector3(tx + 0.5, 0.03, tz + 0.5), STONE if (row + int(tx)) % 4 != 0 else STONE.darkened(0.06), Kit.MATTE, 0.012)
			tx += 1.0
		tz += 1.0
	# planters with clipped trees and three flags
	for x in [-6.2, 6.2]:
		k.planter(Vector3(x, 0, fz + 2.2), Vector2(1.4, 1.4), OFFWHITE, LEAF)
	for i in 3:
		var fx := -1.6 + i * 1.6 + 8.8   # clear of the utility pole at the forecourt corner
		k.lathe([Vector2(0.09, 0), Vector2(0.07, 0.3), Vector2(0.045, 9.0), Vector2(0.0, 9.05)], Vector3(fx - 2.0, 0, fz + 3.6), STEEL, Kit.METAL, 10)
		k.sphere(0.09, Vector3(fx - 2.0, 9.12, fz + 3.6), SUN, Kit.METAL, 1)
		var fc: Color = [DUSK_BLUE, CORAL, SUN][i]
		k.box(Vector3(1.6, 1.0, 0.03), Vector3(fx - 2.0 + 0.85, 8.3, fz + 3.6), fc, Kit.MATTE, 0.01, Vector3(0, 0.15, 0))
	# side details
	for side in [-1.0, 1.0]:
		k.ac_unit(Vector3(side * (w / 2 + 0.25), 3.0, -3.5), Color("eef0f2"), side * PI / 2)
		downpipe(k, side * (w / 2 + 0.1), d / 2 - 0.3, h)
		k.wall_lamp(Vector3(side * 2.85, 2.8, fz + 0.04))


## Furniture inside the Town Hall around the mayor's desk.
static func town_hall_interior(k: Kit, body: Node3D, s: Vector3) -> void:
	var back := -s.z / 2 + 0.4
	# rug with border
	k.box(Vector3(6.0, 0.025, 7.0), Vector3(0, 0.055, 0), Color("c75a4e"), Kit.MATTE, 0.01)
	k.box(Vector3(5.4, 0.02, 6.4), Vector3(0, 0.07, 0), Color("d97a62"), Kit.MATTE, 0.0)
	# desk: top, modesty panel, drawer pedestals
	k.box(Vector3(3.7, 0.08, 1.35), Vector3(0, 0.95, back + 2.2), Color("a8774f"), Kit.SATIN, 0.03)
	k.box(Vector3(3.4, 0.6, 0.05), Vector3(0, 0.6, back + 2.75), Color("8f6240"), Kit.SATIN, 0.01)
	for x in [-1.35, 1.35]:
		k.box(Vector3(0.8, 0.9, 1.2), Vector3(x, 0.47, back + 2.2), Color("96693f"), Kit.SATIN, 0.03)
		for y in [0.25, 0.55, 0.8]:
			k.box(Vector3(0.7, 0.24, 0.02), Vector3(x, y, back + 2.81), Color("a8774f"), Kit.SATIN, 0.008)
			k.box(Vector3(0.18, 0.03, 0.03), Vector3(x, y + 0.04, back + 2.83), STEEL, Kit.METAL, 0.01)
	Build.add_box_shape(body, Vector3(3.7, 1.0, 1.35), Vector3(0, 0.5, back + 2.2))
	# monitor, keyboard, lamp, papers
	k.box(Vector3(1.5, 0.9, 0.06), Vector3(0, 1.45, back + 1.9), Color("2a3040"), Kit.SATIN, 0.03)
	k.box(Vector3(0.12, 0.35, 0.08), Vector3(0, 1.1, back + 1.85), Color("2a3040"), Kit.SATIN, 0.02)
	k.box(Vector3(0.5, 0.02, 0.3), Vector3(0, 1.0, back + 1.85), Color("2a3040"), Kit.SATIN, 0.01)
	k.box(Vector3(0.9, 0.025, 0.3), Vector3(0, 1.0, back + 2.35), Color("e5e6ea"), Kit.SATIN, 0.01)
	k.box(Vector3(0.45, 0.01, 0.6), Vector3(-1.2, 1.0, back + 2.2), OFFWHITE, Kit.MATTE, 0.0, Vector3(0, 0.2, 0))
	k.lathe([Vector2(0.12, 0), Vector2(0.1, 0.03), Vector2(0.02, 0.04), Vector2(0.02, 0.45), Vector2(0.0, 0.46)], Vector3(1.4, 0.99, back + 1.9), CHARCOAL, Kit.SATIN, 12)
	k.lathe([Vector2(0.03, 0), Vector2(0.16, -0.12), Vector2(0.0, -0.12)], Vector3(1.4, 1.58, back + 1.9), SUN, Kit.SATIN, 12)
	# chair
	k.box(Vector3(0.62, 0.1, 0.6), Vector3(0, 0.5, back + 1.0), Color("3b4a7a"), Kit.MATTE, 0.04)
	k.box(Vector3(0.62, 0.7, 0.1), Vector3(0, 0.9, back + 0.72), Color("3b4a7a"), Kit.MATTE, 0.04, Vector3(-0.1, 0, 0))
	k.cyl(0.04, 0.4, Vector3(0, 0.27, back + 1.0), CHARCOAL, Kit.METAL, 8)
	for a in 5:
		var ang := a * TAU / 5.0
		k.tube(Vector3(0, 0.08, back + 1.0), Vector3(cos(ang) * 0.32, 0.05, back + 1.0 + sin(ang) * 0.32), 0.025, CHARCOAL, Kit.METAL, 6)
	# village plan board on the back wall
	k.box(Vector3(6.2, 2.8, 0.06), Vector3(0, 3.0, back + 0.04), Color("4a4f5c"), Kit.SATIN, 0.03)
	k.box(Vector3(5.9, 2.5, 0.03), Vector3(0, 3.0, back + 0.08), Color("e9f0e1"), Kit.MATTE, 0.0)
	k.box(Vector3(5.6, 0.12, 0.03), Vector3(0, 3.0, back + 0.1), Color("9aa3b2"), Kit.MATTE, 0.0)
	k.box(Vector3(0.12, 2.2, 0.03), Vector3(-1.5, 3.0, back + 0.1), Color("9aa3b2"), Kit.MATTE, 0.0)
	k.box(Vector3(0.12, 2.2, 0.03), Vector3(1.5, 3.0, back + 0.1), Color("9aa3b2"), Kit.MATTE, 0.0)
	for i in 6:
		k.box(Vector3(0.55, 0.42, 0.03), Vector3(-2.2 + i * 0.9, 2.55 + (i % 2) * 0.95, back + 0.11), HOUSE_WALLS[i], Kit.MATTE, 0.01)
	# plants in pots and a bookshelf
	for x in [-s.x / 2 + 1.2, s.x / 2 - 1.2]:
		k.lathe([Vector2(0, 0), Vector2(0.28, 0), Vector2(0.36, 0.6), Vector2(0.38, 0.64), Vector2(0, 0.64)], Vector3(x, 0, back + 1.0), Color("d9774f"), Kit.SATIN, 16)
		k.blob(Vector3(0.6, 0.75, 0.6), Vector3(x, 1.25, back + 1.0), LEAF_DEEP, Kit.LEAF, 1, int(x), 0.15)
	k.push(Vector3(-s.x / 2 + 0.75, 0, -1.0), PI / 2)
	k.box(Vector3(2.4, 2.4, 0.5), Vector3(0, 1.2, 0), Color("b98a5e"), Kit.SATIN, 0.03)
	for y in [0.45, 1.1, 1.75]:
		k.box(Vector3(2.2, 0.5, 0.3), Vector3(0, y + 0.27, 0.12), Color("8f6240"), Kit.MATTE, 0.0)
		var bx := -1.0
		var rng := RandomNumberGenerator.new()
		rng.seed = int(y * 100)
		while bx < 0.95:
			var bw := rng.randf_range(0.05, 0.11)
			var bh := rng.randf_range(0.32, 0.46)
			k.box(Vector3(bw, bh, 0.26), Vector3(bx + bw / 2, y + 0.04 + bh / 2, 0.15), [CORAL, DUSK_BLUE, SUN, SAGE, NAVY, OFFWHITE][rng.randi() % 6], Kit.MATTE, 0.01)
			bx += bw + 0.01
	k.pop()


# ---------------------------------------------------------------- Grocery (blue tiled shop)

const STORE_HOLES := [[-8.3, -2.9, 0.45, 3.35], [2.9, 8.3, 0.45, 3.35]]

static func grocery(k: Kit, body: Node3D, s: Vector3) -> void:
	var w := s.x
	var h := s.y
	var d := s.z
	var fz := d / 2
	var blue := SHOP_BLUE
	var cream := Color("ecdcb0")
	shell(k, body, s, blue.darkened(0.1), 3.0, 3.0, STORE_HOLES, Color("f6f4ef"), Color("e8e6e0"))
	# blue tile cladding on every side
	var door_hole := [-1.5, 1.5, 0.0, 3.0]
	var front_holes := STORE_HOLES.duplicate()
	front_holes.append([-2.6, 2.6, 0.0, 4.3])
	for side in 4:
		k.push(Vector3.ZERO, side * PI / 2)
		var span := w if side % 2 == 0 else d
		var depth := d if side % 2 == 0 else w
		var holes: Array = front_holes if side == 0 else []
		if side == 1:
			holes = [[-3.0, -1.2, 1.4, 2.5], [-0.4, 1.4, 1.4, 2.5]]
		tile_face(k, span, h - 0.05, 0.0, depth / 2, 0.92, 0.62, blue, holes, blue.lightened(0.07))
		k.pop()
	# storefront glazing in the two openings: clear glass, mullions, transom
	for hl in STORE_HOLES:
		var cx: float = (hl[0] + hl[1]) / 2.0
		var hw: float = hl[1] - hl[0]
		var hh: float = hl[3] - hl[2]
		k.box(Vector3(hw, hh, 0.03), Vector3(cx, hl[2] + hh / 2, fz - 0.15), Color(0.72, 0.9, 0.88, 0.28), Kit.CLEAR, 0.0)
		for i in 5:
			var mx: float = hl[0] + hw * i / 4.0
			k.box(Vector3(0.09, hh, 0.16), Vector3(clampf(mx, hl[0] + 0.045, hl[1] - 0.045), hl[2] + hh / 2, fz - 0.12), FRAME_DARK, Kit.SATIN, 0.015)
		for y in [hl[2], hl[3], hl[3] - 0.75]:
			k.box(Vector3(hw, 0.09, 0.16), Vector3(cx, clampf(y, hl[2] + 0.045, hl[3] - 0.045), fz - 0.12), FRAME_DARK, Kit.SATIN, 0.015)
		k.box(Vector3(hw + 0.1, 0.1, 0.32), Vector3(cx, hl[2] - 0.04, fz + 0.06), CONCRETE, Kit.MATTE, 0.02)
	# cream entrance portal around the door
	k.box(Vector3(0.75, 4.3, 0.55), Vector3(-1.95, 2.15, fz + 0.2), cream, Kit.MATTE, 0.04)
	k.box(Vector3(0.75, 4.3, 0.55), Vector3(1.95, 2.15, fz + 0.2), cream, Kit.MATTE, 0.04)
	k.box(Vector3(4.65, 1.3, 0.55), Vector3(0, 3.65, fz + 0.2), cream, Kit.MATTE, 0.04)
	k.window(2.9, 0.95, Vector3(0, 3.55, fz + 0.48), FRAME_DARK, Kit.WINDOW, 3, GLASS_TEAL, false)
	# side windows (real holes would show shelves; these read as frosted)
	k.push(Vector3(w / 2, 0, 0), PI / 2)
	k.window(1.8, 1.1, Vector3(-2.1, 1.95, 0.0), FRAME_DARK, Kit.WINDOW, 0, GLASS_TEAL, false)
	k.window(1.8, 1.1, Vector3(0.5, 1.95, 0.0), FRAME_DARK, Kit.WINDOW, 0, GLASS_TEAL, false)
	k.pop()
	# thick cream parapet frame (the reference shop's signature)
	var ph := 1.15
	k.box(Vector3(w + 0.6, 0.06, d + 0.6), Vector3(0, h + 0.03, 0), Color("a9a8a4"), Kit.MATTE, 0.0)
	for sd in [-1.0, 1.0]:
		k.box(Vector3(w + 0.6, ph, 0.55), Vector3(0, h + ph / 2 - 0.05, sd * (d / 2 + 0.3 - 0.275)), cream, Kit.MATTE, 0.06)
		k.box(Vector3(0.55, ph, d + 0.6 - 1.1), Vector3(sd * (w / 2 + 0.3 - 0.275), h + ph / 2 - 0.05, 0), cream, Kit.MATTE, 0.06)
	# rooftop kit: AC units, vents, a ladder hooked over the parapet
	for p in [Vector3(-4.0, h, -2.0), Vector3(-2.7, h, -2.0)]:
		k.roof_vent(p, Color("eceef0"), 2)
	for p in [Vector3(3.0, h, -3.0), Vector3(3.8, h, -3.0), Vector3(5.5, h, 1.0), Vector3(6.3, h, 1.0)]:
		k.roof_vent(p, Color("eceef0"), 0)
	k.ladder(Vector3(5.0, h - 0.3, -d / 2 - 0.3), ph - 0.1, STEEL, PI)
	# wall details: AC units, lamp, downpipe
	k.push(Vector3(-w / 2, 0, 0), -PI / 2)
	k.ac_unit(Vector3(1.8, 3.5, 0.17), Color("eceef0"))
	k.ac_unit(Vector3(1.8, 2.6, 0.17), Color("eceef0"))
	k.wall_lamp(Vector3(-0.8, 3.0, 0.04))
	k.pop()
	downpipe(k, -w / 2 - 0.08, -d / 2 + 0.3, h)
	k.wall_lamp(Vector3(-8.6, 3.7, fz + 0.05))
	k.wall_lamp(Vector3(8.6, 3.7, fz + 0.05))
	# bins, an accessible ramp rail, the pole sign and parking sign
	wheelie_bin(k, Vector3(-w / 2 - 0.6, 0, -1.0), CORAL, PI / 2)
	wheelie_bin(k, Vector3(-w / 2 - 0.6, 0, -0.2), CORAL, PI / 2)
	wheelie_bin(k, Vector3(-w / 2 - 0.65, 0, 0.7), Color("3a3d44"), PI / 2)
	k.railing(Vector3(3.0, 0, fz + 1.0), Vector3(8.2, 0, fz + 1.0), 0.95, STEEL, 1.3)
	sign_post(k, Vector3(-8.8, 0, fz + 1.2), Color("3d6fc4"))
	k.push(Vector3(w / 2 + 1.0, 0, fz + 1.0))
	k.cyl(0.08, 5.4, Vector3(0, 2.7, 0), STEEL, Kit.METAL, 10)
	k.box(Vector3(1.3, 0.38, 0.4), Vector3(0, 4.1, 0), SUN, Kit.SATIN, 0.06)
	k.cyl(0.95, 0.18, Vector3(0, 5.65, 0), CORAL, Kit.SATIN, 32, Vector3(PI / 2, 0, 0), 0.06)
	k.pop()


## Shelving unit for one good (the product boxes on it are separate nodes).
static func shop_shelf(k: Kit, x: float) -> void:
	k.box(Vector3(0.12, 1.95, 5.0), Vector3(x, 0.975, -2.0), Color("eef0f2"), Kit.SATIN, 0.02)
	k.box(Vector3(1.0, 0.12, 5.0), Vector3(x, 0.06, -2.0), Color("d6d9de"), Kit.SATIN, 0.02)
	for y in [0.45, 1.05, 1.65]:
		k.box(Vector3(1.02, 0.05, 5.0), Vector3(x, y, -2.0), Color("c8a982"), Kit.SATIN, 0.012)
		k.box(Vector3(1.02, 0.08, 0.02), Vector3(x, y - 0.03, 0.51), SUN, Kit.SATIN, 0.0)
	for z in [-4.5, 0.5]:
		k.box(Vector3(1.0, 1.95, 0.05), Vector3(x, 0.975, z), Color("e3e6ea"), Kit.SATIN, 0.015)


static func shop_counter(k: Kit, pos: Vector3) -> void:
	k.box(Vector3(3.0, 0.95, 1.0), pos + Vector3(0, 0.475, 0), Color("4f9e8c"), Kit.SATIN, 0.04)
	k.box(Vector3(3.1, 0.05, 1.1), pos + Vector3(0, 0.97, 0), Color("f3efe6"), Kit.SATIN, 0.02)
	k.box(Vector3(0.5, 0.12, 0.42), pos + Vector3(0.5, 1.06, 0), Color("2a3040"), Kit.SATIN, 0.03)
	k.box(Vector3(0.46, 0.32, 0.04), pos + Vector3(0.5, 1.28, -0.12), Color("2a3040"), Kit.SATIN, 0.02, Vector3(-0.3, 0, 0))
	k.box(Vector3(0.38, 0.24, 0.01), pos + Vector3(0.5, 1.285, -0.095), Color("8cf0a0"), Kit.GLOW, 0.0, Vector3(-0.3, 0, 0))
	for i in 3:
		k.box(Vector3(0.4, 0.3, 0.3), pos + Vector3(-1.0 + i * 0.12, 1.15, 0.2), [CORAL, SUN, LEAF][i], Kit.MATTE, 0.03)


# ---------------------------------------------------------------- Depot (warehouse)

static func depot(k: Kit, body: Node3D, s: Vector3) -> void:
	var w := s.x
	var h := s.y
	var d := s.z
	var fz := d / 2
	var clad := Color("b9c7d6")
	var base := Color("c9c6be")
	k.box(Vector3(w, h, d), Vector3(0, h / 2, 0), clad, Kit.MATTE, 0.04)
	Build.add_box_shape(body, Vector3(w, h, d), Vector3(0, h / 2, 0))
	for side in 4:
		k.push(Vector3.ZERO, side * PI / 2)
		var span := w if side % 2 == 0 else d
		var depth := d if side % 2 == 0 else w
		k.box(Vector3(span + 0.1, 1.2, 0.12), Vector3(0, 0.6, depth / 2 + 0.06), base, Kit.MATTE, 0.03)
		# vertical cladding ribs
		var x := -span / 2 + 0.25
		while x < span / 2:
			if not (side == 0 and absf(x) < 3.3) and not (side == 0 and x > 5.0 and x < 8.2):
				k.box(Vector3(0.09, h - 1.3, 0.07), Vector3(x, 1.2 + (h - 1.2) / 2, depth / 2 + 0.035), clad.darkened(0.06), Kit.SATIN, 0.012)
			x += 0.5
		# clerestory window band
		var nwin := int(span / 3.2)
		for i in nwin:
			var cx := -span / 2 + (i + 0.5) * span / nwin
			if side == 0 and absf(cx) < 3.6:
				continue
			k.window(2.2, 0.9, Vector3(cx, h - 1.3, depth / 2 + 0.07), Color("e7ebf0"), Kit.WINDOW if (i + side) % 2 == 0 else Kit.GLASS, 3, GLASS_BLUE, false)
		k.pop()
	# parapet and roof units
	k.box(Vector3(w + 0.3, 0.5, d + 0.3), Vector3(0, h + 0.25, 0), Color("5d7290"), Kit.SATIN, 0.06)
	for p in [Vector3(-6.0, h + 0.5, -2.0), Vector3(-3.5, h + 0.5, -2.0), Vector3(4.0, h + 0.5, 2.5)]:
		k.roof_vent(p, Color("e1e4e8"), 2)
	k.roof_vent(Vector3(7.0, h + 0.5, -3.0), STEEL, 1)
	# roll-up door with slats, frame and guard posts
	k.box(Vector3(6.4, 5.3, 0.25), Vector3(0, 2.65, fz + 0.08), Color("8a93a6"), Kit.SATIN, 0.04)
	k.box(Vector3(6.0, 5.0, 0.12), Vector3(0, 2.5, fz + 0.14), Color("f0a040"), Kit.SATIN, 0.02)
	for i in 24:
		k.box(Vector3(6.0, 0.035, 0.05), Vector3(0, 0.2 + i * 0.205, fz + 0.21), Color("d8862b"), Kit.SATIN, 0.0)
	k.box(Vector3(6.6, 0.55, 0.6), Vector3(0, 5.55, fz + 0.3), Color("5d6b80"), Kit.SATIN, 0.05)
	for x in [-3.6, 3.6]:
		k.lathe([Vector2(0, 0), Vector2(0.14, 0), Vector2(0.14, 1.1), Vector2(0.1, 1.2), Vector2(0, 1.2)], Vector3(x, 0, fz + 0.6), SUN, Kit.SATIN, 12)
		for y in [0.3, 0.7]:
			k.cyl(0.145, 0.15, Vector3(x, y, fz + 0.6), Color("2e2f34"), Kit.SATIN, 12, Vector3.ZERO, 0.0)
	# loading dock with bumpers, steps and rail
	k.box(Vector3(5.0, 1.1, 2.8), Vector3(6.5, 0.55, fz + 1.4), Color("9aa0aa"), Kit.MATTE, 0.04)
	Build.add_box_shape(body, Vector3(5.0, 1.1, 2.8), Vector3(6.5, 0.55, fz + 1.4))
	k.box(Vector3(5.0, 0.08, 0.15), Vector3(6.5, 1.1, fz + 2.76), SUN, Kit.SATIN, 0.02)
	for x in [4.8, 8.2]:
		k.box(Vector3(0.35, 0.5, 0.18), Vector3(x, 0.65, fz + 2.88), Color("2e2f34"), Kit.MATTE, 0.05)
	k.railing(Vector3(9.0, 1.1, fz + 0.2), Vector3(9.0, 1.1, fz + 2.7), 1.0, SUN, 1.25)
	steps(k, Vector3(4.1, 0, fz + 1.4), 1.0, 4, 1.1 / 4.0, 0.28, Color("9aa0aa"), false)
	k.box(Vector3(2.2, 2.3, 0.08), Vector3(6.5, 2.25, fz + 0.04), Color("f3f1ec"), Kit.SATIN, 0.02)
	k.box(Vector3(5.6, 0.14, 2.2), Vector3(6.5, 3.8, fz + 1.1), Color("e8e9ec"), Kit.SATIN, 0.04)
	for x in [4.0, 9.0]:
		k.tube(Vector3(x, 3.75, fz + 2.1), Vector3(x, 5.2, fz + 0.05), 0.03, STEEL)
	# sign panel and wall lamps
	k.box(Vector3(7.4, 1.3, 0.12), Vector3(0, 6.65, fz + 0.12), Color("f5f3ee"), Kit.SATIN, 0.04)   # fits between the clerestory windows
	k.box(Vector3(7.6, 0.12, 0.16), Vector3(0, 5.95, fz + 0.12), NAVY, Kit.SATIN, 0.02)
	for x in [-4.0, 4.0]:
		k.wall_lamp(Vector3(x, 5.0, fz + 0.04), CHARCOAL)
	downpipe(k, -w / 2 + 0.2, fz + 0.1, h)
	downpipe(k, w / 2 - 0.2, fz + 0.1, h)
	# pallets stacked by the wall
	for i in 3:
		_pallet(k, Vector3(-w / 2 + 1.5, 0.08 + i * 0.16, -d / 2 - 1.0))
	_pallet(k, Vector3(-w / 2 + 3.0, 0.08, -d / 2 - 1.0))


static func _pallet(k: Kit, pos: Vector3) -> void:
	for x in [-0.5, 0.0, 0.5]:
		k.box(Vector3(0.1, 0.1, 1.2), pos + Vector3(x, -0.02, 0), WOOD.lightened(0.1), Kit.MATTE, 0.01)
	for z in [-0.5, -0.17, 0.17, 0.5]:
		k.box(Vector3(1.1, 0.03, 0.14), pos + Vector3(0, 0.045, z), WOOD.lightened(0.18), Kit.MATTE, 0.006)


# ---------------------------------------------------------------- Farm

static func barn(k: Kit, body: Node3D, s: Vector3) -> void:
	var w := s.x
	var d := s.z
	var h := 5.0
	var red := Color("c8513f")
	var white := Color("f4f1ea")
	k.box(Vector3(w, h, d), Vector3(0, h / 2, 0), red, Kit.MATTE, 0.03)
	Build.add_box_shape(body, Vector3(w, h, d), Vector3(0, h / 2, 0))
	for side in 4:
		k.push(Vector3.ZERO, side * PI / 2)
		var span := w if side % 2 == 0 else d
		var depth := d if side % 2 == 0 else w
		var x := -span / 2 + 0.3
		while x < span / 2:
			if not (side == 0 and absf(x) < 2.2):
				k.box(Vector3(0.07, h - 0.3, 0.06), Vector3(x, h / 2 + 0.15, depth / 2 + 0.03), red.darkened(0.12), Kit.MATTE, 0.01)
			x += 0.6
		k.box(Vector3(span + 0.08, 0.3, 0.1), Vector3(0, 0.15, depth / 2 + 0.05), Color("8f8a82"), Kit.MATTE, 0.02)
		for cx in [-span / 2 + 0.08, span / 2 - 0.08]:
			k.box(Vector3(0.18, h, 0.14), Vector3(cx, h / 2, depth / 2 + 0.07), white, Kit.MATTE, 0.02)
		if side != 0:
			k.window(1.0, 1.0, Vector3(0, 2.6, depth / 2 + 0.06), white, Kit.WINDOW, 1, GLASS_BLUE)
		k.pop()
	gable_roof(k, w, d, h, 3.4, Color("eeece6"), red, white, 0.5)
	# big doors with X braces, hayloft door
	var fz := d / 2
	for sx in [-1.0, 1.0]:
		k.push(Vector3(sx * 1.0, 0, fz + 0.06))
		k.box(Vector3(2.0, 3.6, 0.1), Vector3(0, 1.8, 0), red.darkened(0.2), Kit.MATTE, 0.02)
		for e in [[-0.95, 0.0], [0.95, 0.0]]:
			k.box(Vector3(0.14, 3.6, 0.08), Vector3(e[0], 1.8, 0.08), white, Kit.MATTE, 0.02)
		k.box(Vector3(2.0, 0.14, 0.08), Vector3(0, 3.53, 0.08), white, Kit.MATTE, 0.02)
		k.box(Vector3(2.0, 0.14, 0.08), Vector3(0, 0.07, 0.08), white, Kit.MATTE, 0.02)
		k.box(Vector3(0.14, 4.0, 0.06), Vector3(0, 1.8, 0.1), white, Kit.MATTE, 0.02, Vector3(0, 0, 0.5))
		k.box(Vector3(0.14, 4.0, 0.06), Vector3(0, 1.8, 0.1), white, Kit.MATTE, 0.02, Vector3(0, 0, -0.5))
		k.pop()
	k.box(Vector3(4.4, 0.14, 0.4), Vector3(0, 3.75, fz + 0.15), white, Kit.MATTE, 0.03)
	k.box(Vector3(1.6, 1.5, 0.08), Vector3(0, h + 1.0, fz + 0.05), red.darkened(0.2), Kit.MATTE, 0.02)
	k.box(Vector3(1.8, 0.12, 0.1), Vector3(0, h + 1.8, fz + 0.08), white, Kit.MATTE, 0.02)
	k.box(Vector3(0.14, 2.0, 0.06), Vector3(0, h + 1.0, fz + 0.1), white, Kit.MATTE, 0.02, Vector3(0, 0, 0.75))
	k.tube(Vector3(-0.6, h + 2.2, fz + 0.5), Vector3(0.6, h + 2.2, fz + 0.5), 0.05, Color("6b6f7a"))
	k.wall_lamp(Vector3(2.75, 3.85, fz + 0.06), CHARCOAL)
	# name board between the door header and the hayloft (letters go on it in World)
	k.box(Vector3(4.4, 0.7, 0.06), Vector3(0, 4.45, fz + 0.09), white, Kit.MATTE, 0.015)
	# silo: ribbed steel with a blue dome and a cage ladder
	var sp := Vector3(-9.5, 0, -1.0)
	k.cyl(2.3, 0.4, sp + Vector3(0, 0.2, 0), CONCRETE, Kit.MATTE, 28)
	k.cyl(2.2, 10.0, sp + Vector3(0, 5.2, 0), Color("dfe3ea"), Kit.METAL, 28, Vector3.ZERO, 0.0)
	for y in range(1, 10):
		k.cyl(2.24, 0.06, sp + Vector3(0, 0.2 + y * 1.0, 0), Color("c5cad3"), Kit.METAL, 28, Vector3.ZERO, 0.0)
	k.lathe([Vector2(2.3, 0), Vector2(2.25, 0.15), Vector2(1.9, 0.9), Vector2(1.2, 1.6), Vector2(0.5, 1.95), Vector2(0.0, 2.05)], sp + Vector3(0, 10.2, 0), Color("4f7fc4"), Kit.SATIN, 28)
	k.cyl(0.3, 0.4, sp + Vector3(0, 12.4, 0), Color("4f7fc4"), Kit.SATIN, 12)
	k.push(sp + Vector3(2.25, 0, 0), PI / 2)
	for x in [-0.22, 0.22]:
		k.tube(Vector3(x, 0.4, 0.15), Vector3(x, 10.2, 0.15), 0.025, STEEL)
	var yy := 0.7
	while yy < 10.2:
		k.tube(Vector3(-0.22, yy, 0.15), Vector3(0.22, yy, 0.15), 0.018, STEEL)
		yy += 0.35
	k.pop()
	Build.add_cyl_shape(body, 2.2, 10.0, sp + Vector3(0, 5.0, 0))
	# hay bales and a water trough
	for i in 3:
		k.cyl(0.7, 1.2, Vector3(8.0, 0.7, -2.0 + i * 1.6), Color("e8c766"), Kit.MATTE, 20, Vector3(0, 0, PI / 2), 0.12)
		k.cyl(0.71, 0.06, Vector3(8.0, 0.7, -2.0 + i * 1.6), Color("d4ae4e"), Kit.MATTE, 20, Vector3(0, 0, PI / 2), 0.0)
	k.box(Vector3(2.2, 0.6, 0.8), Vector3(7.5, 0.3, 3.5), Color("9aa3ad"), Kit.METAL, 0.06)
	k.box(Vector3(2.0, 0.02, 0.6), Vector3(7.5, 0.55, 3.5), Color("7fb6d6"), Kit.GLASS, 0.0)


# ---------------------------------------------------------------- lots and small businesses

static func bakery(k: Kit, body: Node3D) -> void:
	var s := Vector3(9, 4.5, 8)
	var fz := s.z / 2
	var wall := Color("f2d6c6")
	k.box(Vector3(s.x, s.y, s.z), Vector3(0, s.y / 2, 0), wall, Kit.MATTE, 0.03)
	Build.add_box_shape(body, s, Vector3(0, s.y / 2, 0))
	k.box(Vector3(s.x + 0.1, 0.5, s.z + 0.1), Vector3(0, 0.25, 0), Color("8a5a3c"), Kit.MATTE, 0.03)
	parapet(k, s.x + 0.2, s.z + 0.2, s.y, 0.45, wall, OFFWHITE, Color("a7a49e"), 0.25)
	# shop window and door
	k.window(5.0, 2.0, Vector3(-1.2, 1.75, fz), Color("8a5a3c"), Kit.WINDOW, 3, Color("f2dcb4"), false)
	door(k, Vector3(3.0, 0, fz), 1.1, 2.4, Color("8a5a3c"), OFFWHITE, true)
	# striped fabric awning with a scalloped edge
	for i in 9:
		var c := Color("8a5a3c") if i % 2 == 0 else Color("fbf3e4")
		var x := -4.0 + i * 1.0
		k.box(Vector3(1.0, 0.06, 1.6), Vector3(x, 3.25, fz + 0.72), c, Kit.MATTE, 0.02, Vector3(0.38, 0, 0))
		k.cyl(0.5, 0.06, Vector3(x, 2.94, fz + 1.5), c, Kit.MATTE, 12, Vector3(PI / 2, 0, 0), 0.0)
	k.box(Vector3(9.1, 0.12, 0.12), Vector3(0, 3.55, fz + 0.06), CHARCOAL, Kit.SATIN, 0.03)
	# bread on display, chalkboard, bench
	for i in 5:
		k.box(Vector3(0.6, 0.18, 0.3), Vector3(-3.2 + i * 1.0, 0.9, fz - 0.15), Color("d99a4e"), Kit.MATTE, 0.08)
	k.push(Vector3(1.8, 0, fz + 1.4), -0.3)
	k.box(Vector3(0.6, 0.9, 0.04), Vector3(0, 0.55, 0.15), Color("2b2e33"), Kit.MATTE, 0.01, Vector3(-0.2, 0, 0))
	k.box(Vector3(0.6, 0.9, 0.04), Vector3(0, 0.55, -0.15), Color("2b2e33"), Kit.MATTE, 0.01, Vector3(0.2, 0, 0))
	k.pop()
	for x in [-3.6, 3.9]:
		k.planter(Vector3(x, 0, fz + 0.6), Vector2(0.7, 0.7), OFFWHITE, LEAF, false, int(x))
	k.ac_unit(Vector3(s.x / 2 + 0.17, 2.6, -1.5), Color("eef0f2"), PI / 2)
	k.roof_vent(Vector3(-2.0, s.y, -2.0), STEEL, 1)


static func greenhouse(k: Kit, body: Node3D) -> void:
	var s := Vector3(9, 3.2, 8)
	var white := Color("f3f3f0")
	var glass := Color(0.78, 0.94, 0.9, 0.22)
	Build.add_box_shape(body, Vector3(s.x, s.y + 1.6, s.z), Vector3(0, (s.y + 1.6) / 2, 0))
	k.box(Vector3(s.x + 0.2, 0.4, s.z + 0.2), Vector3(0, 0.2, 0), STONE, Kit.MATTE, 0.03)
	# glass skin
	for sd in [-1.0, 1.0]:
		k.box(Vector3(s.x, s.y, 0.03), Vector3(0, 0.4 + s.y / 2, sd * s.z / 2), glass, Kit.CLEAR, 0.0)
		k.box(Vector3(0.03, s.y, s.z), Vector3(sd * s.x / 2, 0.4 + s.y / 2, 0), glass, Kit.CLEAR, 0.0)
	var th := atan2(1.6, s.x / 2)
	var l := (s.x / 2) / cos(th)
	for sd in [-1.0, 1.0]:
		k.box(Vector3(l, 0.03, s.z), Vector3(sd * s.x / 4, 0.4 + s.y + 0.8, 0), glass, Kit.CLEAR, 0.0, Vector3(0, 0, -sd * th))
	for sd in [-1.0, 1.0]:
		k.poly([Vector3(-s.x / 2, 0.4 + s.y, sd * s.z / 2), Vector3(0, 0.4 + s.y + 1.6, sd * s.z / 2), Vector3(s.x / 2, 0.4 + s.y, sd * s.z / 2)], glass, Kit.CLEAR, true)
	# white frame
	var x := -s.x / 2
	while x <= s.x / 2 + 0.01:
		for sd in [-1.0, 1.0]:
			k.box(Vector3(0.08, s.y, 0.08), Vector3(x, 0.4 + s.y / 2, sd * s.z / 2), white, Kit.SATIN, 0.015)
		x += s.x / 6
	var z := -s.z / 2
	while z <= s.z / 2 + 0.01:
		for sd in [-1.0, 1.0]:
			k.box(Vector3(0.08, s.y, 0.08), Vector3(sd * s.x / 2, 0.4 + s.y / 2, z), white, Kit.SATIN, 0.015)
			k.box(Vector3(l, 0.08, 0.08), Vector3(sd * s.x / 4, 0.4 + s.y + 0.8, z), white, Kit.SATIN, 0.015, Vector3(0, 0, -sd * th))
		z += s.z / 4
	for sd in [-1.0, 1.0]:
		k.box(Vector3(s.x, 0.1, 0.1), Vector3(0, 0.4 + s.y, sd * s.z / 2), white, Kit.SATIN, 0.02)
		k.box(Vector3(0.1, 0.1, s.z), Vector3(sd * s.x / 2, 0.4 + s.y, 0), white, Kit.SATIN, 0.02)
		k.box(Vector3(s.x, 0.06, 0.06), Vector3(0, 0.4 + s.y * 0.55, sd * s.z / 2), white, Kit.SATIN, 0.015)
	k.box(Vector3(0.14, 0.14, s.z + 0.1), Vector3(0, 0.4 + s.y + 1.6, 0), white, Kit.SATIN, 0.03)
	# planting beds with rows of plants
	for bx in [-2.8, 0.0, 2.8]:
		k.box(Vector3(1.4, 0.55, s.z - 1.4), Vector3(bx, 0.68, 0), Color("8a5a3c"), Kit.MATTE, 0.04)
		k.box(Vector3(1.25, 0.04, s.z - 1.55), Vector3(bx, 0.96, 0), Color("5c4433"), Kit.MATTE, 0.0)
		for i in 7:
			k.blob(Vector3(0.32, 0.3, 0.32), Vector3(bx, 1.15, -3.0 + i), [LEAF, LEAF_DEEP, Color("a5d06a")][i % 3], Kit.LEAF, 1, i + int(bx), 0.15)
			if i % 2 == 0:
				k.sphere(0.07, Vector3(bx + 0.15, 1.2, -3.0 + i + 0.1), CORAL, Kit.SATIN, 1)


static func hub(k: Kit, body: Node3D, large: bool) -> Vector3:
	var s := Vector3(14, 5.5, 10) if large else Vector3(8.5, 4.5, 7.5)
	var wall := Color("dfe2ea")
	var trim := Color("7d5fc4")
	var c := Vector3(0, 0, -0.5)
	k.box(s, c + Vector3(0, s.y / 2, 0), wall, Kit.MATTE, 0.04)
	Build.add_box_shape(body, s, c + Vector3(0, s.y / 2, 0))
	k.box(Vector3(s.x + 0.08, 0.9, s.z + 0.08), c + Vector3(0, 0.45, 0), Color("c8c5be"), Kit.MATTE, 0.03)
	k.box(Vector3(s.x + 0.4, 0.45, s.z + 0.4), c + Vector3(0, s.y + 0.2, 0), trim, Kit.SATIN, 0.06)
	var front := s.z / 2 - 0.5
	var doors := 3 if large else 2
	var w := (s.x - 1.0) / doors
	for i in doors:
		var x := -s.x / 2 + 0.5 + w * (i + 0.5)
		var dh := s.y * 0.68
		k.box(Vector3(w - 0.3, dh + 0.25, 0.2), Vector3(x, dh / 2 + 0.1, front + 0.06), Color("6c7282"), Kit.SATIN, 0.03)
		k.box(Vector3(w - 0.6, dh, 0.1), Vector3(x, dh / 2, front + 0.12), Color("9aa0ad"), Kit.SATIN, 0.02)
		var y := 0.2
		while y < dh:
			k.box(Vector3(w - 0.6, 0.03, 0.04), Vector3(x, y, front + 0.18), Color("858b99"), Kit.SATIN, 0.0)
			y += 0.22
		k.wall_lamp(Vector3(x, dh + 0.55, front + 0.04), CHARCOAL)
	k.box(Vector3(s.x * 0.6, 0.9, 0.1), Vector3(0, s.y - 0.6, front + 0.08), OFFWHITE, Kit.SATIN, 0.03)
	k.roof_vent(c + Vector3(-s.x / 4, s.y + 0.4, 0), Color("e1e4e8"), 2)
	k.box(Vector3(s.x + 6, 0.04, 6), Vector3(0, 0.02, front + 3.2), Color("8d9099"), Kit.MATTE, 0.0)
	for i in doors:
		var x2 := -s.x / 2 + 0.5 + w * (i + 0.5)
		k.box(Vector3(0.12, 0.02, 5.0), Vector3(x2 + w / 2, 0.045, front + 3.0), Color("efe9d2"), Kit.MATTE, 0.0)
	return s


static func construction(k: Kit, body: Node3D, large: bool, progress: float) -> void:
	var hx := 8.2 if large else 4.2
	var hz := 6.2 if large else 4.2
	var full := 6.5 if large else 4.0
	var h := 0.5 + full * progress
	# concrete core rising floor by floor
	k.box(Vector3(hx * 2 - 0.9, 0.5, hz * 2 - 0.9), Vector3(0, 0.25, 0), CONCRETE, Kit.MATTE, 0.03)
	if h > 0.6:
		k.box(Vector3(hx * 2 - 1.6, h - 0.5, hz * 2 - 1.6), Vector3(0, 0.5 + (h - 0.5) / 2, 0), Color("cfccc4"), Kit.MATTE, 0.03)
		var y := 0.5 + 2.0
		while y < h:
			k.box(Vector3(hx * 2 - 1.4, 0.16, hz * 2 - 1.4), Vector3(0, y, 0), Color("bdbab2"), Kit.MATTE, 0.03)
			y += 2.0
	Build.add_box_shape(body, Vector3(hx * 2 - 0.9, h, hz * 2 - 0.9), Vector3(0, h / 2, 0))
	# scaffold: tubes and planks
	var sh := minf(h + 1.5, full + 1.5)
	for xx in [-hx, hx]:
		for zz in [-hz, hz]:
			k.tube(Vector3(xx, 0, zz), Vector3(xx, sh, zz), 0.04, Color("b9bec6"))
	var lv := 1.8
	while lv < sh:
		for sd in [-1.0, 1.0]:
			k.tube(Vector3(-hx, lv, sd * hz), Vector3(hx, lv, sd * hz), 0.035, Color("b9bec6"))
			k.tube(Vector3(sd * hx, lv, -hz), Vector3(sd * hx, lv, hz), 0.035, Color("b9bec6"))
			k.box(Vector3(hx * 2, 0.05, 0.5), Vector3(0, lv - 0.05, sd * (hz - 0.3)), WOOD.lightened(0.1), Kit.MATTE, 0.01)
			k.tube(Vector3(-hx, lv + 1.0, sd * hz), Vector3(hx, lv + 1.0, sd * hz), 0.03, Color("f0a040"))
		lv += 1.8
	# two posts for the progress board, behind the barriers
	for px in [-0.6, 0.6]:
		k.box(Vector3(0.08, 1.85, 0.08), Vector3(px, 0.925, hz + 0.55), WOOD.darkened(0.15), Kit.MATTE, 0.01)
	# barriers and cones along the front
	for i in 4:
		var bx := -hx + 1.2 + i * (hx * 2 - 2.4) / 3.0
		k.box(Vector3(1.4, 0.3, 0.06), Vector3(bx, 0.85, hz + 1.0), Color("f2f2f2"), Kit.SATIN, 0.02)
		k.box(Vector3(0.45, 0.3, 0.07), Vector3(bx - 0.4, 0.85, hz + 1.0), CORAL, Kit.SATIN, 0.0)
		k.box(Vector3(0.45, 0.3, 0.07), Vector3(bx + 0.4, 0.85, hz + 1.0), CORAL, Kit.SATIN, 0.0)
		for lx in [-0.6, 0.6]:
			k.box(Vector3(0.06, 1.0, 0.06), Vector3(bx + lx, 0.5, hz + 1.0), Color("e8e8e8"), Kit.SATIN, 0.01)
			k.box(Vector3(0.1, 0.05, 0.5), Vector3(bx + lx, 0.03, hz + 1.0), Color("3a3d44"), Kit.SATIN, 0.01)
	for i in 3:
		var cx := hx + 0.8
		k.lathe([Vector2(0, 0), Vector2(0.22, 0), Vector2(0.22, 0.04), Vector2(0.14, 0.05), Vector2(0.03, 0.7), Vector2(0, 0.72)], Vector3(cx, 0, hz - 1.0 - i * 1.4), Color("f08a3a"), Kit.SATIN, 12)
		k.cyl(0.1, 0.1, Vector3(cx, 0.4, hz - 1.0 - i * 1.4), OFFWHITE, Kit.SATIN, 12, Vector3.ZERO, 0.0)
	# a pile of bricks on a pallet
	_pallet(k, Vector3(-hx - 1.2, 0.08, 1.0))
	for j in 3:
		k.box(Vector3(1.0, 0.24, 1.0), Vector3(-hx - 1.2, 0.27 + j * 0.25, 1.0), Color("c06a52"), Kit.MATTE, 0.02)


static func empty_lot(k: Kit, large: bool, sz: Vector2) -> void:
	k.box(Vector3(sz.x, 0.06, sz.y), Vector3(0, 0.03, 0), Color("cdb38c") if not large else Color("b9b4a8"), Kit.MATTE, 0.02)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(sz.x * 13 + sz.y)
	for i in 10:
		k.blob(Vector3(0.12, 0.06, 0.1) * rng.randf_range(0.7, 1.6), Vector3(rng.randf_range(-sz.x / 2 + 0.5, sz.x / 2 - 0.5), 0.07, rng.randf_range(-sz.y / 2 + 0.5, sz.y / 2 - 0.5)), Color("b4a796"), Kit.MATTE, 0, i, 0.2)
	for i in 6:
		k.blob(Vector3(0.3, 0.2, 0.3), Vector3(rng.randf_range(-sz.x / 2 + 0.5, sz.x / 2 - 0.5), 0.12, rng.randf_range(-sz.y / 2 + 0.5, sz.y / 2 - 0.5)), Color("9cc068"), Kit.LEAF, 0, i, 0.25)
	for c in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		var p := Vector3(c.x * (sz.x / 2 - 0.3), 0, c.z * (sz.y / 2 - 0.3))
		k.box(Vector3(0.08, 0.7, 0.08), p + Vector3(0, 0.35, 0), WOOD, Kit.MATTE, 0.01)
		k.box(Vector3(0.09, 0.14, 0.09), p + Vector3(0, 0.62, 0), Color("f0a040"), Kit.SATIN, 0.01)
	# survey string between the stakes
	var y := 0.55
	var a := Vector3(-(sz.x / 2 - 0.3), y, -(sz.y / 2 - 0.3))
	var b := Vector3(sz.x / 2 - 0.3, y, -(sz.y / 2 - 0.3))
	var c2 := Vector3(sz.x / 2 - 0.3, y, sz.y / 2 - 0.3)
	var d := Vector3(-(sz.x / 2 - 0.3), y, sz.y / 2 - 0.3)
	for e in [[a, b], [b, c2], [c2, d], [d, a]]:
		k.tube(e[0], e[1], 0.008, Color("f2f2f2"), Kit.MATTE, 4)


## The wooden sign board at the front of an empty lot (text is a separate label).
static func lot_sign(k: Kit, front: float) -> void:
	for x in [-0.8, 0.8]:
		k.box(Vector3(0.12, 2.05, 0.12), Vector3(x, 1.025, front - 0.1), WOOD.darkened(0.15), Kit.MATTE, 0.02)   # behind the board
	k.box(Vector3(2.3, 1.1, 0.08), Vector3(0, 1.6, front), OFFWHITE, Kit.SATIN, 0.03)
	k.box(Vector3(2.4, 0.08, 0.14), Vector3(0, 2.2, front), DUSK_BLUE, Kit.SATIN, 0.02)


# ---------------------------------------------------------------- park

static func fountain(k: Kit) -> void:
	k.lathe([Vector2(0, 0), Vector2(2.9, 0), Vector2(2.9, 0.55), Vector2(2.8, 0.65), Vector2(2.5, 0.65), Vector2(2.5, 0.2), Vector2(0, 0.2)], Vector3.ZERO, Color("dcdad4"), Kit.MATTE, 40)
	k.cyl(2.5, 0.06, Vector3(0, 0.5, 0), Color("8fc9e3"), Kit.GLASS, 40, Vector3.ZERO, 0.0)
	k.lathe([Vector2(0, 0), Vector2(0.45, 0), Vector2(0.32, 0.3), Vector2(0.28, 1.4), Vector2(0.36, 1.6), Vector2(0, 1.6)], Vector3(0, 0.2, 0), Color("e2e0da"), Kit.MATTE, 20)
	k.lathe([Vector2(0, 0), Vector2(0.2, 0), Vector2(1.1, 0.25), Vector2(1.15, 0.35), Vector2(1.0, 0.35), Vector2(0, 0.25)], Vector3(0, 1.75, 0), Color("e2e0da"), Kit.MATTE, 28)
	k.cyl(0.98, 0.04, Vector3(0, 2.07, 0), Color("8fc9e3"), Kit.GLASS, 28, Vector3.ZERO, 0.0)
	k.lathe([Vector2(0, 0), Vector2(0.12, 0), Vector2(0.08, 0.5), Vector2(0.2, 0.6), Vector2(0, 0.75)], Vector3(0, 2.05, 0), Color("e2e0da"), Kit.MATTE, 14)
	# falling water sheets
	k.lathe([Vector2(1.12, 0.0), Vector2(1.2, -0.6), Vector2(1.35, -1.2)], Vector3(0, 2.1, 0), Color(0.75, 0.9, 0.98, 0.35), Kit.CLEAR, 28)
	k.lathe([Vector2(0.05, 0.0), Vector2(0.3, 0.25), Vector2(0.6, 0.1), Vector2(0.75, -0.1)], Vector3(0, 2.8, 0), Color(0.75, 0.9, 0.98, 0.45), Kit.CLEAR, 20)


static func swing_set(k: Kit) -> void:
	var y := Color("f2c84b")
	for x in [-1.8, 1.8]:
		k.tube(Vector3(x, 0, -0.9), Vector3(x, 2.4, 0), 0.06, y, Kit.SATIN)
		k.tube(Vector3(x, 0, 0.9), Vector3(x, 2.4, 0), 0.06, y, Kit.SATIN)
	k.tube(Vector3(-1.9, 2.4, 0), Vector3(1.9, 2.4, 0), 0.07, y, Kit.SATIN)
	for sx in [-0.8, 0.8]:
		for cx in [-0.25, 0.25]:
			k.tube(Vector3(sx + cx, 2.38, 0), Vector3(sx + cx, 0.55, 0), 0.015, Color("e39a3b"), Kit.METAL)
		k.box(Vector3(0.62, 0.05, 0.28), Vector3(sx, 0.53, 0), Color("c0683e"), Kit.SATIN, 0.02)


static func slide(k: Kit) -> void:
	var y := Color("f2c84b")
	for x in [-0.35, 0.35]:
		k.tube(Vector3(x, 0, -1.6), Vector3(x, 2.1, -1.2), 0.04, y, Kit.SATIN)
		k.tube(Vector3(x, 2.1, -1.2), Vector3(x, 2.7, -1.15), 0.04, y, Kit.SATIN)
	var r := 0.25
	while r < 2.0:
		k.tube(Vector3(-0.35, r, -1.6 + r * 0.19), Vector3(0.35, r, -1.6 + r * 0.19), 0.025, y, Kit.SATIN)
		r += 0.3
	k.box(Vector3(0.8, 0.06, 0.6), Vector3(0, 2.1, -1.0), y, Kit.SATIN, 0.02)
	var th := atan2(2.1, 2.6)
	var l := sqrt(2.1 * 2.1 + 2.6 * 2.6)
	k.box(Vector3(0.66, 0.05, l), Vector3(0, 1.1, 0.55), Color("b9bec7"), Kit.METAL, 0.02, Vector3(th, 0, 0))
	for x in [-0.33, 0.33]:
		k.box(Vector3(0.05, 0.22, l), Vector3(x, 1.2, 0.55), Color("aab0ba"), Kit.METAL, 0.02, Vector3(th, 0, 0))
	k.box(Vector3(0.66, 0.05, 0.5), Vector3(0, 0.12, 2.0), Color("b9bec7"), Kit.METAL, 0.02)


static func sandbox(k: Kit) -> void:
	k.box(Vector3(2.8, 0.18, 2.8), Vector3(0, 0.09, 0), Color("efd88f"), Kit.MATTE, 0.06)
	for sd in [-1.0, 1.0]:
		k.box(Vector3(3.0, 0.3, 0.2), Vector3(0, 0.15, sd * 1.4), WOOD, Kit.MATTE, 0.03)
		k.box(Vector3(0.2, 0.3, 2.6), Vector3(sd * 1.4, 0.15, 0), WOOD, Kit.MATTE, 0.03)
	for c in [Vector2(-1.4, -1.4), Vector2(1.4, -1.4), Vector2(-1.4, 1.4), Vector2(1.4, 1.4)]:
		k.box(Vector3(0.34, 0.36, 0.34), Vector3(c.x, 0.18, c.y), Color("c67a4f"), Kit.MATTE, 0.04)
	k.blob(Vector3(0.5, 0.18, 0.4), Vector3(0.3, 0.2, -0.2), Color("e8cf86"), Kit.MATTE, 1, 3, 0.1)


# ---------------------------------------------------------------- people

## A villager in the soft clay style. Built standing at the origin, facing +Z.
static func person(k: Kit, shirt: Color, pants: Color, skin: Color, hair: Color, style: int, hat := false) -> void:
	var shoe := Color("2f3036")
	for x in [-0.11, 0.11]:
		k.box(Vector3(0.15, 0.1, 0.26), Vector3(x, 0.05, 0.03), shoe, Kit.SATIN, 0.045)
		k.box(Vector3(0.16, 0.78, 0.19), Vector3(x, 0.48, 0), pants, Kit.MATTE, 0.07)
	k.box(Vector3(0.4, 0.14, 0.24), Vector3(0, 0.86, 0), pants, Kit.MATTE, 0.06)
	# torso: shirt or jacket, slightly tapered
	k.lathe([Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.21, 0.08), Vector2(0.23, 0.45), Vector2(0.21, 0.56), Vector2(0.12, 0.62), Vector2(0.0, 0.63)], Vector3(0, 0.84, 0), shirt, Kit.MATTE, 16, Vector3.ZERO, Vector3(1.05, 1.0, 0.68))
	if style % 3 == 1:
		# open jacket over a light shirt
		k.box(Vector3(0.12, 0.44, 0.04), Vector3(0, 1.17, 0.14), Color("f2efe8"), Kit.MATTE, 0.02)
	elif style % 3 == 2:
		k.box(Vector3(0.44, 0.05, 0.3), Vector3(0, 1.4, 0), shirt.lightened(0.25), Kit.MATTE, 0.02)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.12, 0.56, 0.14), Vector3(sx * 0.27, 1.14, 0.0), shirt, Kit.MATTE, 0.055, Vector3(0, 0, sx * 0.08))
		k.sphere(0.06, Vector3(sx * 0.3, 0.84, 0.0), skin, Kit.MATTE, 1)
	k.cyl(0.06, 0.1, Vector3(0, 1.5, 0), skin, Kit.MATTE, 10, Vector3.ZERO, 0.0)
	# head with hair and a nose
	k.lathe([Vector2(0, 0), Vector2(0.1, 0.01), Vector2(0.15, 0.08), Vector2(0.16, 0.18), Vector2(0.14, 0.27), Vector2(0.07, 0.32), Vector2(0, 0.33)], Vector3(0, 1.53, 0), skin, Kit.MATTE, 16)
	k.box(Vector3(0.04, 0.05, 0.04), Vector3(0, 1.69, 0.16), skin.darkened(0.06), Kit.MATTE, 0.015)
	for x in [-0.055, 0.055]:
		k.sphere(0.022, Vector3(x, 1.73, 0.145), Color("23232b"), Kit.SATIN, 1)
	match style % 4:
		0:
			k.lathe([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.175, 0.07), Vector2(0.14, 0.16), Vector2(0.06, 0.2), Vector2(0, 0.205)], Vector3(0, 1.7, -0.015), hair, Kit.MATTE, 16)
		1:
			k.lathe([Vector2(0.0, 0.0), Vector2(0.175, 0.0), Vector2(0.18, 0.1), Vector2(0.14, 0.18), Vector2(0, 0.2)], Vector3(0, 1.69, -0.02), hair, Kit.MATTE, 16)
			k.box(Vector3(0.3, 0.32, 0.12), Vector3(0, 1.62, -0.11), hair, Kit.MATTE, 0.05)
		2:
			k.lathe([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.05), Vector2(0.12, 0.12), Vector2(0, 0.14)], Vector3(0, 1.73, -0.02), hair, Kit.MATTE, 16)
			k.sphere(0.08, Vector3(0, 1.82, -0.15), hair, Kit.MATTE, 1)
		_:
			k.lathe([Vector2(0.0, 0.0), Vector2(0.168, 0.0), Vector2(0.17, 0.06), Vector2(0.1, 0.13), Vector2(0, 0.14)], Vector3(0, 1.73, -0.01), hair, Kit.MATTE, 16)
	if hat:
		k.cyl(0.27, 0.025, Vector3(0, 1.86, 0), shirt.darkened(0.35), Kit.MATTE, 18, Vector3.ZERO, 0.01)
		k.lathe([Vector2(0, 0), Vector2(0.17, 0), Vector2(0.15, 0.14), Vector2(0.0, 0.16)], Vector3(0, 1.86, 0), shirt.darkened(0.35), Kit.MATTE, 16)


## A four-storey apartment block for a small lot: pastel render, balconies, a roof terrace.
static func apartments(k: Kit, body: Node3D, idx: int) -> void:
	var w := 8.0
	var d := 8.0
	var fz := d / 2
	var floors := 4
	var fh := 3.0
	var plinth := 0.4
	var h := plinth + floors * fh
	var wall: Color = [Color("f0d2c4"), Color("c9d8e8"), Color("dfe5d0"), Color("ecdfbd")][absi(idx) % 4]
	var accent: Color = [Color("c8664f"), Color("4f6d9a"), Color("5d7a6a"), Color("c99b6d")][absi(idx) % 4]
	k.box(Vector3(w + 0.1, plinth, d + 0.1), Vector3(0, plinth / 2, 0), STONE.darkened(0.05), Kit.MATTE, 0.03)
	k.box(Vector3(w, h - plinth, d), Vector3(0, plinth + (h - plinth) / 2, 0), wall, Kit.MATTE, 0.03)
	Build.add_box_shape(body, Vector3(w, h, d), Vector3(0, h / 2, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = idx * 17 + 3
	for f in floors:
		var y := plinth + f * fh
		# floor band
		k.box(Vector3(w + 0.12, 0.16, d + 0.12), Vector3(0, y + fh, 0), wall.darkened(0.07), Kit.MATTE, 0.03)
		for x in [-2.4, 2.4]:
			if f == 0 and x < 0.0:
				continue
			k.window(1.5, 1.7, Vector3(x, y + 1.55, fz), OFFWHITE, Kit.WINDOW if rng.randf() < 0.6 else Kit.GLASS, 1, GLASS_BLUE, f == 0)
			if f > 0:
				# balcony with a glass rail and a plant
				k.box(Vector3(2.2, 0.14, 1.0), Vector3(x, y + 0.08, fz + 0.5), OFFWHITE, Kit.MATTE, 0.03)
				k.box(Vector3(2.2, 0.9, 0.04), Vector3(x, y + 0.6, fz + 1.0), accent.lightened(0.35), Kit.SATIN, 0.01)
				k.tube(Vector3(x - 1.1, y + 1.07, fz + 1.0), Vector3(x + 1.1, y + 1.07, fz + 1.0), 0.025, STEEL)
				if rng.randf() < 0.6:
					k.blob(Vector3(0.22, 0.28, 0.22), Vector3(x + 0.7, y + 0.42, fz + 0.65), [LEAF, LEAF_DEEP, Color("f28fb0")][rng.randi() % 3], Kit.LEAF, 0, f)
		for side in [-1.0, 1.0]:
			k.push(Vector3(side * w / 2, 0, 0), side * PI / 2)
			for z in [-1.9, 1.9]:
				k.window(1.1, 1.5, Vector3(z, y + 1.55, 0), OFFWHITE, Kit.WINDOW if rng.randf() < 0.5 else Kit.GLASS, 1, GLASS_BLUE)
			k.pop()
		k.ac_unit(Vector3(w / 2 + 0.17, y + 2.4, -2.6), Color("f0f1f2"), PI / 2, 0.8)
	# stairwell: a coloured strip with small windows above the entrance
	k.box(Vector3(1.6, h - plinth + 0.6, 0.2), Vector3(-2.0, plinth + (h - plinth + 0.6) / 2, fz + 0.1), accent, Kit.MATTE, 0.04)
	for f in range(1, floors):
		k.window(0.7, 1.0, Vector3(-2.0, plinth + f * fh + 1.6, fz + 0.2), OFFWHITE, Kit.WINDOW, 0, GLASS_BLUE, false)
	door(k, Vector3(-2.0, plinth, fz + 0.2), 1.1, 2.3, NAVY, OFFWHITE, true)
	k.box(Vector3(2.0, 0.12, 1.3), Vector3(-2.0, plinth + 2.65, fz + 0.75), OFFWHITE, Kit.MATTE, 0.04)
	steps(k, Vector3(-2.0, 0, fz + 0.2), 1.8, 2, plinth / 2, 0.3, STONE)
	# roof: parapet, terrace rail, water tank, vents
	parapet(k, w + 0.2, d + 0.2, h, 0.5, wall, wall.lightened(0.15), Color("9e9fa0"), 0.25)
	water_tank(k, Vector3(2.2, h, -2.0))
	k.roof_vent(Vector3(-2.2, h, -2.2), Color("d9dbde"), 1)
	k.box(Vector3(3.4, 0.08, 2.2), Vector3(-1.4, h + 0.04, 1.4), WOOD, Kit.MATTE, 0.01)
	# bike rack and planters by the door
	for i in 3:
		k.tube(Vector3(0.4 + i * 0.6, 0.0, fz + 1.4), Vector3(0.4 + i * 0.6, 0.0, fz + 1.4) + Vector3(0, 0.7, 0), 0.03, CHARCOAL)
	k.planter(Vector3(-3.4, 0, fz + 0.7), Vector2(0.7, 0.7), OFFWHITE, LEAF, true, idx)
	k.box(Vector3(1.6, 0.06, 2.2), Vector3(-2.0, 0.03, fz + 2.1), Color("dcd8cf"), Kit.MATTE, 0.02)


## The village school: two storeys, bright window bands, a bell turret and a fenced yard.
static func school(k: Kit, body: Node3D) -> void:
	var s := Vector3(9, 7.0, 8)
	var fz := s.z / 2
	var wall := Color("f6e3b4")
	var band := Color("e2645a")
	k.box(Vector3(s.x + 0.1, 0.45, s.z + 0.1), Vector3(0, 0.225, 0), STONE.darkened(0.05), Kit.MATTE, 0.03)
	k.box(Vector3(s.x, s.y - 0.45, s.z), Vector3(0, 0.45 + (s.y - 0.45) / 2, 0), wall, Kit.MATTE, 0.03)
	Build.add_box_shape(body, s, Vector3(0, s.y / 2, 0))
	for y in [1.9, 5.0]:
		k.box(Vector3(s.x + 0.08, 1.7, 0.06), Vector3(0, y, fz + 0.02), band.lightened(0.25) if y < 3.0 else Color("6fa8dc").lightened(0.2), Kit.MATTE, 0.02)
		for x in [-3.2, -1.6, 1.6, 3.2]:
			k.window(1.3, 1.4, Vector3(x, y, fz + 0.05), OFFWHITE, Kit.WINDOW, 3, GLASS_BLUE, false)
	k.box(Vector3(s.x + 0.12, 0.16, s.z + 0.12), Vector3(0, 3.5, 0), wall.darkened(0.08), Kit.MATTE, 0.03)
	gable_roof(k, s.x, s.z, s.y, 2.2, Color("4f6d9a"), wall, OFFWHITE)
	# bell turret with a clock
	k.box(Vector3(1.4, 1.6, 1.4), Vector3(0, s.y + 2.4, 0.0), OFFWHITE, Kit.MATTE, 0.04)
	k.cyl(0.42, 0.06, Vector3(0, s.y + 2.5, 0.72), Color("fbfbf7"), Kit.SATIN, 20, Vector3(PI / 2, 0, 0), 0.0)
	k.box(Vector3(0.04, 0.3, 0.02), Vector3(0, s.y + 2.6, 0.76), NAVY, Kit.MATTE, 0.0)
	k.box(Vector3(0.22, 0.04, 0.02), Vector3(0.1, s.y + 2.5, 0.76), NAVY, Kit.MATTE, 0.0)
	k.lathe([Vector2(0, 0), Vector2(1.0, 0), Vector2(0, 1.2)], Vector3(0, s.y + 3.2, 0), band, Kit.MATTE, 4, Vector3(0, PI / 4, 0))
	# entrance with canopy
	door(k, Vector3(0, 0.45, fz), 1.6, 2.4, Color("3e5f8a"), OFFWHITE, true)
	k.box(Vector3(3.0, 0.14, 1.6), Vector3(0, 3.0, fz + 0.8), band, Kit.MATTE, 0.04)
	for x in [-1.35, 1.35]:
		k.tube(Vector3(x, 0, fz + 1.5), Vector3(x, 2.95, fz + 1.5), 0.05, OFFWHITE, Kit.SATIN, 10)
	steps(k, Vector3(0, 0, fz), 2.4, 3, 0.15, 0.3, STONE)
	# a fenced yard on one side with a hopscotch and a little climbing frame
	k.box(Vector3(2.4, 0.04, 3.4), Vector3(-3.1, 0.02, fz + 2.4), Color("e8b0a0"), Kit.MATTE, 0.01)
	for i in 5:
		k.box(Vector3(0.36, 0.01, 0.36), Vector3(-3.1, 0.05, fz + 1.2 + i * 0.5), OFFWHITE, Kit.MATTE, 0.0)
	for x in [-4.4, -1.8]:
		k.tube(Vector3(x, 0, fz + 0.8), Vector3(x, 0, fz + 4.1), 0.03, STEEL)
		k.tube(Vector3(x, 0.9, fz + 0.8), Vector3(x, 0.9, fz + 4.1), 0.03, STEEL)
	k.tube(Vector3(-4.4, 0.9, fz + 4.1), Vector3(-1.8, 0.9, fz + 4.1), 0.03, STEEL)
	for i in 4:
		k.tube(Vector3(2.3 + i * 0.5, 0, fz + 2.0), Vector3(2.3 + i * 0.5, 1.4, fz + 2.0), 0.04, [band, SUN, Color("6fa8dc"), LEAF][i])
	k.tube(Vector3(2.3, 1.4, fz + 2.0), Vector3(3.8, 1.4, fz + 2.0), 0.04, SUN)
	k.ac_unit(Vector3(s.x / 2 + 0.17, 2.0, -1.5), Color("eef0f2"), PI / 2)


# ---------------------------------------------------------------- the construction company

const SITE_YELLOW := Color("f2b632")
const HIVIS := Color("f08a3a")


## The builders' pickup: a yellow flatbed with a beacon, ladders and planks.
static func builder_van(k: Kit) -> void:
	k.box(Vector3(2.0, 0.35, 5.2), Vector3(0, 0.6, 0), Color("34363d"), Kit.SATIN, 0.05)
	k.box(Vector3(2.05, 1.4, 1.9), Vector3(0, 1.35, 1.55), SITE_YELLOW, Kit.SATIN, 0.18)
	k.box(Vector3(1.95, 0.6, 1.5), Vector3(0, 2.3, 1.4), SITE_YELLOW, Kit.SATIN, 0.2)
	k.box(Vector3(1.85, 0.8, 0.04), Vector3(0, 1.95, 2.5), GLASS_DARK, Kit.GLASS, 0.0, Vector3(-0.12, 0, 0))
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.04, 0.6, 0.9), Vector3(s * 1.03, 2.0, 1.6), GLASS_DARK, Kit.GLASS, 0.0)
	for x in [-0.75, 0.75]:
		k.box(Vector3(0.32, 0.18, 0.06), Vector3(x, 1.05, 2.5), Color("fffbe8"), Kit.GLOW, 0.04)
	k.box(Vector3(0.5, 0.18, 0.3), Vector3(0, 2.68, 1.4), Color("f07a2a"), Kit.GLOW, 0.06)
	# flatbed with sides, planks and a ladder rack
	k.box(Vector3(2.05, 0.12, 3.0), Vector3(0, 0.84, -1.0), Color("6a6d75"), Kit.METAL, 0.02)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.06, 0.45, 3.0), Vector3(s * 1.0, 1.1, -1.0), Color("6a6d75"), Kit.METAL, 0.01)
	k.box(Vector3(0.6, 0.3, 2.6), Vector3(-0.45, 1.05, -1.0), WOOD, Kit.MATTE, 0.02)
	k.box(Vector3(0.5, 0.5, 0.5), Vector3(0.5, 1.15, -1.8), Color("c06a52"), Kit.MATTE, 0.03)
	for x in [-0.6, 0.6]:
		k.tube(Vector3(x, 1.3, 0.2), Vector3(x, 2.4, 0.2), 0.03, CHARCOAL, Kit.SATIN)
	k.ladder(Vector3(0, 2.45, -0.6), 3.4, Color("c9ced6"), 0.0)
	_wheels(k, 0.9, [1.5, -1.6], 0.42, 0.3)


static func excavator(k: Kit, arm := 0.0) -> void:
	k.box(Vector3(2.2, 0.55, 3.2), Vector3(0, 0.3, 0), Color("2f3036"), Kit.SATIN, 0.12)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.5, 0.6, 3.4), Vector3(s * 1.0, 0.32, 0), Color("3a3d44"), Kit.SATIN, 0.2)
	k.cyl(0.9, 0.25, Vector3(0, 0.72, 0), Color("4a4f5c"), Kit.SATIN, 18)
	k.box(Vector3(2.0, 1.0, 2.2), Vector3(0, 1.35, -0.3), SITE_YELLOW, Kit.SATIN, 0.15)
	k.box(Vector3(1.0, 1.2, 1.1), Vector3(-0.45, 2.3, 0.3), SITE_YELLOW, Kit.SATIN, 0.12)
	k.box(Vector3(0.9, 0.9, 0.04), Vector3(-0.45, 2.35, 0.86), GLASS_DARK, Kit.GLASS, 0.0)
	k.box(Vector3(1.9, 0.5, 0.6), Vector3(0, 1.2, -1.45), Color("2f3036"), Kit.SATIN, 0.08)
	# boom and arm reaching forward and down
	var a := Vector3(0.45, 1.6, 0.6)
	var b := Vector3(0.45, 3.2 - arm, 2.4)
	var c := Vector3(0.45, 1.0 - arm, 3.6)
	k.tube(a, b, 0.17, SITE_YELLOW, Kit.SATIN, 8)
	k.tube(b, c, 0.13, SITE_YELLOW, Kit.SATIN, 8)
	k.box(Vector3(0.8, 0.55, 0.6), c + Vector3(0, -0.2, 0.15), Color("4a4f5c"), Kit.SATIN, 0.05)


static func tower_crane(k: Kit, h: float, jib_yaw: float) -> void:
	k.box(Vector3(2.0, 0.5, 2.0), Vector3(0, 0.25, 0), CONCRETE, Kit.MATTE, 0.04)
	var m := 0.7
	for x in [-m / 2, m / 2]:
		for z in [-m / 2, m / 2]:
			k.tube(Vector3(x, 0.5, z), Vector3(x, h, z), 0.05, SITE_YELLOW, Kit.SATIN, 6)
	var y := 1.0
	while y < h:
		k.tube(Vector3(-m / 2, y, -m / 2), Vector3(m / 2, y + 0.8, -m / 2), 0.025, SITE_YELLOW, Kit.SATIN, 4)
		k.tube(Vector3(-m / 2, y, m / 2), Vector3(m / 2, y + 0.8, m / 2), 0.025, SITE_YELLOW, Kit.SATIN, 4)
		y += 0.8
	k.push(Vector3(0, h, 0), jib_yaw)
	k.box(Vector3(1.1, 0.9, 1.1), Vector3(0, 0.45, 0), OFFWHITE, Kit.SATIN, 0.08)
	k.box(Vector3(0.5, 0.4, 9.5), Vector3(0, 1.05, 3.6), SITE_YELLOW, Kit.SATIN, 0.03)
	k.box(Vector3(0.5, 0.4, 3.0), Vector3(0, 1.05, -1.8), SITE_YELLOW, Kit.SATIN, 0.03)
	k.box(Vector3(0.9, 0.9, 1.0), Vector3(0, 0.8, -2.9), CONCRETE, Kit.MATTE, 0.04)
	k.tube(Vector3(0, 1.9, 0), Vector3(0, 1.2, 8.0), 0.02, CHARCOAL, Kit.METAL, 4)
	k.tube(Vector3(0, 1.9, 0), Vector3(0, 1.2, -3.0), 0.02, CHARCOAL, Kit.METAL, 4)
	k.box(Vector3(0.1, 2.0, 0.1), Vector3(0, 2.0, 0), SITE_YELLOW, Kit.SATIN, 0.0)
	k.tube(Vector3(0, 0.85, 6.0), Vector3(0, -2.0, 6.0), 0.015, CHARCOAL, Kit.METAL, 4)
	k.box(Vector3(0.3, 0.2, 0.3), Vector3(0, -2.1, 6.0), Color("e2645a"), Kit.SATIN, 0.03)
	k.pop()


static func mixer(k: Kit) -> void:
	k.box(Vector3(2.1, 0.4, 5.4), Vector3(0, 0.62, 0), Color("34363d"), Kit.SATIN, 0.05)
	k.box(Vector3(2.1, 1.5, 1.6), Vector3(0, 1.4, 1.9), OFFWHITE, Kit.SATIN, 0.18)
	k.box(Vector3(1.9, 0.75, 0.04), Vector3(0, 1.75, 2.71), GLASS_DARK, Kit.GLASS, 0.0, Vector3(-0.1, 0, 0))
	k.lathe([Vector2(0, 0), Vector2(0.7, 0), Vector2(1.05, 0.9), Vector2(1.0, 1.9), Vector2(0.55, 2.9), Vector2(0.3, 3.1), Vector2(0, 3.1)],
		Vector3(0, 1.95, -2.2), Color("e2645a"), Kit.SATIN, 16, Vector3(-PI / 2 + 0.25, 0, 0))
	for i in 3:
		k.tube(Vector3(-1.0, 1.4 + i * 0.25, -0.4 - i * 0.9), Vector3(1.0, 1.4 + i * 0.25, -0.4 - i * 0.9), 0.03, OFFWHITE, Kit.SATIN, 6)
	_wheels(k, 0.95, [1.9, -0.9, -2.0], 0.46, 0.32)


## A builder in a hard hat and a hi-vis vest, with a hammer or a shovel.
static func crew_member(k: Kit, seed: int, tool := 0) -> void:
	var lk := People.look(seed)
	person(k, HIVIS, Color("3b4a7a"), lk["skin"], lk["hair"], 2, false)
	k.box(Vector3(0.44, 0.06, 0.32), Vector3(0, 1.2, 0), Color("f4f4ec"), Kit.MATTE, 0.01)
	k.lathe([Vector2(0, 0), Vector2(0.2, 0), Vector2(0.19, 0.08), Vector2(0.12, 0.15), Vector2(0, 0.17)], Vector3(0, 1.82, 0), SITE_YELLOW, Kit.SATIN, 14)
	k.cyl(0.23, 0.02, Vector3(0, 1.83, 0.02), SITE_YELLOW, Kit.SATIN, 14, Vector3.ZERO, 0.0)
	if tool == 0:
		k.tube(Vector3(0.32, 0.9, 0.1), Vector3(0.38, 1.25, 0.35), 0.025, WOOD, Kit.MATTE, 6)
		k.box(Vector3(0.1, 0.08, 0.22), Vector3(0.38, 1.27, 0.38), CHARCOAL, Kit.SATIN, 0.01)
	else:
		k.tube(Vector3(0.3, 0.2, 0.3), Vector3(0.32, 1.3, 0.1), 0.025, WOOD, Kit.MATTE, 6)
		k.box(Vector3(0.24, 0.3, 0.03), Vector3(0.3, 0.12, 0.32), Color("8a8f98"), Kit.METAL, 0.01)


## The construction company's yard: an office cabin, a shed, a fence, pallets, and its machines.
static func builder_yard(k: Kit, body: Node3D, s: Vector3, tier: int, teams: Array) -> void:
	var hx := s.x / 2
	var hz := s.z / 2
	k.box(Vector3(s.x, 0.06, s.z), Vector3(0, 0.03, 0), Color("cfc8b8"), Kit.MATTE, 0.02)
	# office cabin on the left with a sign board, shed at the back
	k.box(Vector3(4.6, 2.7, 3.0), Vector3(-hx + 2.6, 1.45, hz - 2.0), Color("f2efe6"), Kit.MATTE, 0.06)
	k.box(Vector3(4.8, 0.15, 3.2), Vector3(-hx + 2.6, 2.85, hz - 2.0), SITE_YELLOW, Kit.MATTE, 0.04)
	k.window(1.4, 0.9, Vector3(-hx + 1.7, 1.7, hz - 0.49), CHARCOAL, Kit.WINDOW, 1, GLASS_BLUE, false)
	door(k, Vector3(-hx + 3.6, 0.1, hz - 0.49), 0.9, 2.1, Color("4f6d9a"), CHARCOAL)
	Build.add_box_shape(body, Vector3(4.6, 2.8, 3.0), Vector3(-hx + 2.6, 1.4, hz - 2.0))
	k.box(Vector3(7.0, 3.6, 3.4), Vector3(hx - 4.0, 1.8, -hz + 2.0), Color("9aa3ad"), Kit.SATIN, 0.05)
	for i in 8:
		k.box(Vector3(0.05, 3.4, 0.05), Vector3(hx - 7.3 + i * 0.95, 1.8, -hz + 3.72), Color("7f8893"), Kit.METAL, 0.0)
	k.box(Vector3(7.3, 0.15, 3.7), Vector3(hx - 4.0, 3.65, -hz + 2.0), Color("6f7480"), Kit.SATIN, 0.03)
	Build.add_box_shape(body, Vector3(7.0, 3.6, 3.4), Vector3(hx - 4.0, 1.8, -hz + 2.0))
	# fence posts and mesh along the sides and back
	for side in [-1.0, 1.0]:
		k.tube(Vector3(side * hx, 0, -hz), Vector3(side * hx, 0, hz - 0.4), 0.03, STEEL, Kit.METAL, 6)
		k.tube(Vector3(side * hx, 1.8, -hz), Vector3(side * hx, 1.8, hz - 0.4), 0.03, STEEL, Kit.METAL, 6)
		var z := -hz
		while z <= hz - 0.3:
			k.tube(Vector3(side * hx, 0, z), Vector3(side * hx, 1.85, z), 0.035, STEEL, Kit.METAL, 6)
			z += 2.0
	k.box(Vector3(s.x, 1.7, 0.02), Vector3(0, 0.9, -hz), Color(0.75, 0.78, 0.8), Kit.METAL, 0.0)
	# pallets of bricks and timber
	for i in 3:
		_pallet(k, Vector3(-hx + 1.4 + i * 1.6, 0.08, -hz + 1.5))
		k.box(Vector3(1.0, 0.7, 1.0), Vector3(-hx + 1.4 + i * 1.6, 0.5, -hz + 1.5), Color("c06a52") if i != 1 else WOOD, Kit.MATTE, 0.03)
	k.box(Vector3(0.6, 0.3, 4.0), Vector3(-1.0, 0.15, -1.0), WOOD.lightened(0.1), Kit.MATTE, 0.02)
	# machines the company owns, by equipment tier
	if tier >= 1:
		k.push(Vector3(0.5, 0, 1.6), 0.0)
		builder_van(k)
		k.pop()
	if tier >= 2:
		k.push(Vector3(hx - 2.2, 0, 2.0), -0.3)
		excavator(k)
		k.pop()
	if tier >= 3:
		k.push(Vector3(hx - 1.2, 0, -hz + 0.4), 0.0)
		tower_crane(k, 11.0, 2.4)
		k.pop()
	if tier >= 4:
		k.push(Vector3(-hx + 5.2, 0, -1.5), PI / 2)
		mixer(k)
		k.pop()
	for i in teams.size():
		k.box(Vector3(0.8, 0.8, 0.8), Vector3(-hx + 0.8, 0.4, -1.0 + i * 1.0), Color("e2645a") if teams[i] == "road" else Color("4f86d6"), Kit.SATIN, 0.1)
	for i in 3:
		k.lathe([Vector2(0, 0), Vector2(0.22, 0), Vector2(0.22, 0.04), Vector2(0.14, 0.05), Vector2(0.03, 0.7), Vector2(0, 0.72)], Vector3(-1.5 + i * 0.7, 0, hz + 0.4), HIVIS, Kit.SATIN, 12)


## A building site by stage: foundation pit, frame, walls, roof, finishing. Machines by tier.
static func site(k: Kit, body: Node3D, large: bool, progress: float, active: bool, tier: int, tall := false) -> void:
	var hx := 8.2 if large else 4.2
	var hz := 6.2 if large else 4.2
	var full := 6.5 if large else (12.0 if tall else 4.4)
	var stage := Builder.stage_of(progress)
	var in_stage := progress * Builder.STAGES.size() - stage
	var ground := Color("b08a62")
	k.box(Vector3(hx * 2 + 0.6, 0.05, hz * 2 + 0.6), Vector3(0, 0.025, 0), Color("c9b08a"), Kit.MATTE, 0.02)
	if stage == 0:
		# the pit being dug, a dirt mound, pegs and string
		var depth := 0.15 + in_stage * 0.7
		k.box(Vector3(hx * 2 - 1.0, 0.04, hz * 2 - 1.0), Vector3(0, 0.05, 0), ground.darkened(0.2 + in_stage * 0.2), Kit.MATTE, 0.0)
		k.blob(Vector3(1.4 + in_stage, 0.5 + in_stage * 0.6, 1.2 + in_stage * 0.5), Vector3(-hx + 0.6, 0.2, -hz + 0.6), ground, Kit.MATTE, 1, 7, 0.2)
		for xx in [-hx + 0.5, hx - 0.5]:
			for zz in [-hz + 0.5, hz - 0.5]:
				k.box(Vector3(0.06, 0.6, 0.06), Vector3(xx, 0.3, zz), WOOD, Kit.MATTE, 0.0)
		k.tube(Vector3(-hx + 0.5, 0.5, hz - 0.5), Vector3(hx - 0.5, 0.5, hz - 0.5), 0.01, Color("f2f2f2"), Kit.MATTE, 4)
		k.tube(Vector3(-hx + 0.5, 0.5, -hz + 0.5), Vector3(hx - 0.5, 0.5, -hz + 0.5), 0.01, Color("f2f2f2"), Kit.MATTE, 4)
		if depth > 0.5:
			k.box(Vector3(hx * 2 - 1.4, 0.12, hz * 2 - 1.4), Vector3(0, 0.12, 0), CONCRETE.darkened(0.1), Kit.MATTE, 0.0)
	else:
		k.box(Vector3(hx * 2 - 0.9, 0.5, hz * 2 - 0.9), Vector3(0, 0.25, 0), CONCRETE, Kit.MATTE, 0.03)
		Build.add_box_shape(body, Vector3(hx * 2 - 0.9, 0.5, hz * 2 - 0.9), Vector3(0, 0.25, 0))
		var top := 0.5 + full * (in_stage if stage == 1 else 1.0)
		# frame: columns and beams
		var cols := 4 if large else 3
		for i in cols:
			for zz in [-hz + 0.9, hz - 0.9]:
				var x := -hx + 0.9 + i * (hx * 2 - 1.8) / (cols - 1)
				k.box(Vector3(0.3, top - 0.5, 0.3), Vector3(x, 0.5 + (top - 0.5) / 2, zz), Color("d8d4cc"), Kit.MATTE, 0.02)
		var y := 0.5 + 2.4
		while y < top:
			for zz in [-hz + 0.9, hz - 0.9]:
				k.box(Vector3(hx * 2 - 1.6, 0.25, 0.3), Vector3(0, y, zz), Color("cfccc4"), Kit.MATTE, 0.02)
			k.box(Vector3(hx * 2 - 1.6, 0.18, hz * 2 - 1.6), Vector3(0, y - 0.1, 0), Color("bdbab2"), Kit.MATTE, 0.02)
			y += 2.4 if not tall else 3.0
		if stage >= 2:
			# walls rising in pale render, with window holes as dark panes
			var wh := full * (in_stage if stage == 2 else 1.0)
			k.box(Vector3(hx * 2 - 1.5, wh, hz * 2 - 1.5), Vector3(0, 0.5 + wh / 2, 0), Color("ece6da"), Kit.MATTE, 0.02)
			Build.add_box_shape(body, Vector3(hx * 2 - 1.5, wh, hz * 2 - 1.5), Vector3(0, 0.5 + wh / 2, 0))
			var wy := 1.8
			while wy < wh:
				for wx in [-hx * 0.5, hx * 0.5]:
					k.box(Vector3(1.2, 1.2, 0.04), Vector3(wx, 0.5 + wy, hz - 0.73), Color("4a525e"), Kit.MATTE, 0.0)
				wy += 2.6 if not tall else 3.0
		if stage >= 3:
			var ry := 0.5 + full
			var rr := in_stage if stage == 3 else 1.0
			k.box(Vector3((hx * 2 - 1.2) * rr, 0.3, hz * 2 - 1.2), Vector3(-(hx * 2 - 1.2) * (1.0 - rr) / 2, ry + 0.15, 0), Color("8a6a5a") if not large else Color("9e9fa0"), Kit.MATTE, 0.03)
		if stage >= 4:
			# finishing: paint buckets, a fresh door, planters waiting
			k.box(Vector3(1.1, 2.2, 0.08), Vector3(0, 1.6, hz - 0.7), Color("3e5f8a"), Kit.SATIN, 0.02)
			for i in 3:
				k.cyl(0.18, 0.3, Vector3(-hx + 1.2 + i * 0.45, 0.15, hz + 0.3), [Color("f0d2c4"), Color("c9d8e8"), OFFWHITE][i], Kit.SATIN, 10)
	# scaffold while frame/walls/roof go up
	if stage >= 1 and stage <= 3:
		var sh := 0.5 + full + 1.2
		for xx in [-hx, hx]:
			for zz in [-hz, hz]:
				k.tube(Vector3(xx, 0, zz), Vector3(xx, sh, zz), 0.04, Color("b9bec6"))
		var lv := 1.8
		while lv < sh:
			for sd in [-1.0, 1.0]:
				k.tube(Vector3(-hx, lv, sd * hz), Vector3(hx, lv, sd * hz), 0.035, Color("b9bec6"))
				k.box(Vector3(hx * 2, 0.05, 0.5), Vector3(0, lv - 0.05, sd * (hz - 0.3)), WOOD.lightened(0.1), Kit.MATTE, 0.01)
				k.tube(Vector3(-hx, lv + 1.0, sd * hz), Vector3(hx, lv + 1.0, sd * hz), 0.03, HIVIS)
			lv += 1.8
	# barriers along the front
	for i in 4:
		var bx := -hx + 1.2 + i * (hx * 2 - 2.4) / 3.0
		k.box(Vector3(1.4, 0.3, 0.06), Vector3(bx, 0.85, hz + 1.0), Color("f2f2f2"), Kit.SATIN, 0.02)
		k.box(Vector3(0.45, 0.3, 0.07), Vector3(bx - 0.4, 0.85, hz + 1.0), CORAL, Kit.SATIN, 0.0)
		k.box(Vector3(0.45, 0.3, 0.07), Vector3(bx + 0.4, 0.85, hz + 1.0), CORAL, Kit.SATIN, 0.0)
		for lx in [-0.6, 0.6]:
			k.box(Vector3(0.06, 1.0, 0.06), Vector3(bx + lx, 0.5, hz + 1.0), Color("e8e8e8"), Kit.SATIN, 0.01)
	# materials on a pallet
	_pallet(k, Vector3(-hx - 1.2, 0.08, 1.0))
	for j in 3:
		k.box(Vector3(1.0, 0.24, 1.0), Vector3(-hx - 1.2, 0.27 + j * 0.25, 1.0), Color("c06a52"), Kit.MATTE, 0.02)
	if not active:
		return
	# the machines at work: an excavator on the pit, a crane over tall buildings, a mixer for walls
	if stage == 0 and tier >= 2:
		k.push(Vector3(hx + 1.8, 0, -1.0), -PI / 2)
		excavator(k, 0.6)
		k.pop()
	if (large or tall) and stage >= 1 and stage <= 3 and tier >= 3:
		k.push(Vector3(hx + 1.6, 0, -hz + 1.0), 0.0)
		tower_crane(k, full + 6.0, -2.2)
		k.pop()
	if stage == 2 and tier >= 4:
		k.push(Vector3(hx + 2.0, 0, hz - 2.0), PI)
		mixer(k)
		k.pop()
