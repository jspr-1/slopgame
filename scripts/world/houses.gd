class_name Houses
extends RefCounted
## Residential houses by the income class of the people who live in them.
##
##   0 low:    small red, ochre or dark-timber cottages on rubble-stone plinths, with woodpiles,
##             little porches, lanterns and a tin roof.
##   1 middle: bigger board-and-batten or lap-sided houses with dormers, glazed entries, porches
##             or a carport, on cut granite plinths.
##   2 high:   modern two-storey houses: dark honed stone below, birch fins above, corner glass,
##             skylights, bollard lights.
##
## Every house is built from modular parts (walls with cladding, windows, doors, roofs, porches,
## dormers, chimneys, woodpiles, lights, plants), picked and varied by a seed, so no two are the
## same. Like the rest of the village it is pure geometry with vertex colours, no textures.
##
## The front faces +Z and the front wall always stands at z = FRONT, so a house of any size keeps
## the street line and Layout.door_point() of an 8 x 8 plot. Houses grow sideways (at most
## MAX_HALF_W either side, to fit 12 m plots) and backwards.

const FRONT := 4.0
const MAX_HALF_W := 5.8

## Footprint of each tier (width, height to ridge, depth) for planning and props.
const SIZE := [Vector3(10.0, 6.8, 7.0), Vector3(11.4, 8.2, 8.6), Vector3(11.4, 8.8, 9.4)]

const TRIM := Color("f2ede1")
const TRIM_CREAM := Color("eadfc6")
const GUTTER := Color("8b8f96")
const GLASS := Color("8fb3c4")
const FRAME_DARK := Color("2e3136")
const BIRCH := Color("dcc39b")
const STONE_DARK := Color("3d4147")
const ROOF_DARK := Color("3a3e45")
const BRICK := Color("a5553f")
const LOG_END := Color("d9b98b")
const BARK := Color("7a5a40")

var k: Kit
var rng := RandomNumberGenerator.new()
var tier := 0
var variant := 0
var shapes: Array = []          # [size, center] boxes for collision and street-prop footprints
var door := Vector3(0, 0, FRONT)
var lit := 0.55                 # share of windows that light up at night


## Build a house into kit k (local space, front +Z). Adds collision boxes to body when given.
## Returns {"shapes": [[size, center], ...], "door": local door point, "tier", "variant"}.
static func build(kit: Kit, body: Node3D, income: int, seed: int) -> Dictionary:
	var h := Houses.new()
	h.k = kit
	h.tier = clampi(income, 0, 2)
	h.rng.seed = seed * 7349 + 11 + h.tier * 101
	h.variant = posmod(seed, 3)
	match h.tier:
		0:
			h._low()
		1:
			h._mid()
		_:
			h._high()
	if body != null:
		for s in h.shapes:
			Build.add_box_shape(body, s[0], s[1])
	return {"shapes": h.shapes, "door": h.door, "tier": h.tier, "variant": h.variant}


# ================================================================ helpers

func _jit(c: Color, a := 0.04) -> Color:
	return Color.from_hsv(c.h + rng.randf_range(-a, a) * 0.25, clampf(c.s + rng.randf_range(-a, a), 0, 1), clampf(c.v + rng.randf_range(-a, a), 0, 1))


func _pick(a: Array) -> Variant:
	return a[rng.randi() % a.size()]


func _shape(size: Vector3, center: Vector3) -> void:
	shapes.append([size, center])


func _glass_cls() -> String:
	return Kit.WINDOW if rng.randf() < lit else Kit.GLASS


## A wall face: push a frame whose plane is z = 0 facing +Z, x across, y up from the ground.
## side: 0 front, 1 right, 2 back, 3 left of a w x d box centred at (cx, cz).
func _face(cx: float, cz: float, w: float, d: float, side: int) -> float:
	match side:
		0:
			k.push(Vector3(cx, 0, cz + d / 2), 0.0)
			return w
		1:
			k.push(Vector3(cx + w / 2, 0, cz), PI / 2)
			return d
		2:
			k.push(Vector3(cx, 0, cz - d / 2), PI)
			return w
		_:
			k.push(Vector3(cx - w / 2, 0, cz), -PI / 2)
			return d


## Parts of [a, b] not covered by any of the given [lo, hi] spans.
static func _gaps(a: float, b: float, cuts: Array) -> Array:
	var segs := [[a, b]]
	for c in cuts:
		var out := []
		for s in segs:
			if c[1] <= s[0] or c[0] >= s[1]:
				out.append(s)
				continue
			if c[0] > s[0]:
				out.append([s[0], c[0]])
			if c[1] < s[1]:
				out.append([c[1], s[1]])
		segs = out
	return segs.filter(func(s): return s[1] - s[0] > 0.04)


## Top of a wall at x: the eave height, plus the gable triangle when rise > 0.
static func _top(x: float, w: float, h1: float, rise: float) -> float:
	if rise <= 0.0:
		return h1
	return h1 + rise * maxf(0.0, 1.0 - absf(x) / (w / 2))


## Cladding on the current face frame between heights h0 and h1 (plus a gable of `rise`).
## holes: [x0, x1, y0, y1] openings to leave clear (windows and doors with their casings).
func _clad(style: String, w: float, h0: float, h1: float, rise: float, color: Color, holes: Array) -> void:
	match style:
		"batten":
			var n := int(floor((w - 0.3) / 0.42))
			var x0 := -n * 0.42 / 2
			for i in n + 1:
				var x := x0 + i * 0.42
				var top := _top(x, w, h1, rise) - 0.04
				var cuts := []
				for hl in holes:
					if x > hl[0] - 0.05 and x < hl[1] + 0.05:
						cuts.append([hl[2], hl[3]])
				for s in _gaps(h0, top, cuts):
					k.box(Vector3(0.07, s[1] - s[0], 0.04), Vector3(x, (s[0] + s[1]) / 2, 0.02), color.darkened(0.07), Kit.MATTE, 0.0)
		"fin":
			var n2 := int(floor((w - 0.1) / 0.14))
			var xs := -n2 * 0.14 / 2
			for i in n2 + 1:
				var x2 := xs + i * 0.14
				var top2 := _top(x2, w, h1, rise) - 0.03
				var cuts2 := []
				for hl in holes:
					if x2 > hl[0] - 0.03 and x2 < hl[1] + 0.03:
						cuts2.append([hl[2], hl[3]])
				var fc := _jit(color, 0.03)
				for s in _gaps(h0, top2, cuts2):
					k.box(Vector3(0.045, s[1] - s[0], 0.1), Vector3(x2, (s[0] + s[1]) / 2, 0.05), fc, Kit.MATTE, 0.0)
		"board":
			# tight vertical boards: fine dark grooves
			var n3 := int(floor((w - 0.1) / 0.18))
			var xb := -n3 * 0.18 / 2
			for i in n3 + 1:
				var x3 := xb + i * 0.18
				var top3 := _top(x3, w, h1, rise) - 0.02
				var cuts3 := []
				for hl in holes:
					if x3 > hl[0] - 0.02 and x3 < hl[1] + 0.02:
						cuts3.append([hl[2], hl[3]])
				for s in _gaps(h0, top3, cuts3):
					k.box(Vector3(0.022, s[1] - s[0], 0.012), Vector3(x3, (s[0] + s[1]) / 2, 0.006), color.darkened(0.22), Kit.MATTE, 0.0)
		"lap", "log":
			var log := style == "log"
			var step := 0.25 if log else 0.2
			var y := h0 + step * 0.5
			while y < h1 + rise - 0.1:
				var half := w / 2
				if y > h1 and rise > 0.0:
					half = w / 2 * (1.0 - (y - h1) / rise) - 0.05
					if half < 0.15:
						break
				var cuts4 := []
				for hl in holes:
					if y > hl[2] - 0.05 and y < hl[3] + 0.05:
						cuts4.append([hl[0], hl[1]])
				var ext := 0.14 if log and y < h1 else 0.0
				for s in _gaps(-half - ext, half + ext, cuts4):
					if log:
						k.box(Vector3(s[1] - s[0], step - 0.02, 0.1), Vector3((s[0] + s[1]) / 2, y, 0.0), _jit(color, 0.03), Kit.MATTE, 0.045)
					else:
						k.box(Vector3(s[1] - s[0], 0.035, 0.03), Vector3((s[0] + s[1]) / 2, y - step / 2 + 0.02, 0.015), color.darkened(0.12), Kit.MATTE, 0.0)
				y += step
		"stone":
			# honed stone slabs in running bond, with fine joints
			var th := 0.6
			var tw := 1.2
			var row := 0
			var y2 := h0
			while y2 < h1 - 0.05:
				var yt := minf(y2 + th, h1)
				var off := tw / 2 if row % 2 == 1 else 0.0
				var x4 := -w / 2 - off
				while x4 < w / 2:
					var xa := maxf(x4, -w / 2)
					var xb2 := minf(x4 + tw, w / 2)
					var clear := true
					for hl in holes:
						if xb2 > hl[0] and xa < hl[1] and yt > hl[2] and y2 < hl[3]:
							clear = false
							break
					if clear and xb2 - xa > 0.1:
						k.box(Vector3(xb2 - xa - 0.025, yt - y2 - 0.025, 0.035), Vector3((xa + xb2) / 2, (y2 + yt) / 2, 0.0175), _jit(color, 0.025), Kit.SATIN, 0.006)
					x4 += tw
				y2 = yt
				row += 1


## Vertical corner boards on the four corners of a w x d box.
func _corners(cx: float, cz: float, w: float, d: float, h0: float, h1: float, color: Color, t := 0.16) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := Vector3(cx + sx * (w / 2 + 0.02 - t / 2), (h0 + h1) / 2, cz + sz * (d / 2 + 0.03))
			k.box(Vector3(t, h1 - h0, 0.05), p, color, Kit.MATTE, 0.01)
			var q := Vector3(cx + sx * (w / 2 + 0.03), (h0 + h1) / 2, cz + sz * (d / 2 + 0.02 - t / 2))
			k.box(Vector3(0.05, h1 - h0, t), q, color, Kit.MATTE, 0.01)


## A window in the current face frame. y is the bottom of the glass.
## kind: "cottage" (white casing, six panes), "mid" (casing, transom), "slim" (dark, no casing),
## "pane" (dark frame, one sheet), "small" (four panes).
func _win(x: float, y: float, w: float, h: float, kind: String, trim: Color) -> void:
	var cls := _glass_cls()
	k.push(Vector3(x, y + h / 2, 0))
	var dark := kind == "slim" or kind == "pane"
	var frame := FRAME_DARK if dark else trim
	var sash := FRAME_DARK if dark else trim.darkened(0.04)
	# reveal and glass, set back from the cladding
	k.box(Vector3(w, h, 0.03), Vector3(0, 0, -0.005), GLASS.darkened(0.15) if cls == Kit.GLASS else GLASS, cls, 0.0)
	var t := 0.06
	k.box(Vector3(w, t, 0.08), Vector3(0, h / 2 - t / 2, 0.03), sash, Kit.SATIN, 0.008)
	k.box(Vector3(w, t, 0.08), Vector3(0, -h / 2 + t / 2, 0.03), sash, Kit.SATIN, 0.008)
	k.box(Vector3(t, h, 0.08), Vector3(-w / 2 + t / 2, 0, 0.03), sash, Kit.SATIN, 0.008)
	k.box(Vector3(t, h, 0.08), Vector3(w / 2 - t / 2, 0, 0.03), sash, Kit.SATIN, 0.008)
	var m := 0.035
	match kind:
		"cottage":
			k.box(Vector3(m, h - t, 0.05), Vector3(0, 0, 0.03), sash, Kit.SATIN, 0.0)
			for fy: float in [-1.0 / 6.0, 1.0 / 6.0]:
				k.box(Vector3(w - t, m, 0.05), Vector3(0, fy * h, 0.03), sash, Kit.SATIN, 0.0)
		"small":
			k.box(Vector3(m, h - t, 0.05), Vector3(0, 0, 0.03), sash, Kit.SATIN, 0.0)
			k.box(Vector3(w - t, m, 0.05), Vector3(0, 0, 0.03), sash, Kit.SATIN, 0.0)
		"mid":
			k.box(Vector3(m * 1.4, h - t, 0.06), Vector3(0, 0, 0.03), sash, Kit.SATIN, 0.0)
			k.box(Vector3(w - t, m * 1.4, 0.06), Vector3(0, h * 0.22, 0.03), sash, Kit.SATIN, 0.0)
		"slim":
			if h > 1.6:
				k.box(Vector3(w - t, m * 1.3, 0.06), Vector3(0, -h * 0.18, 0.03), sash, Kit.SATIN, 0.0)
	if not dark:
		# casing boards, a capped head and a sloped sill
		var c := 0.13
		k.box(Vector3(c, h + 0.12, 0.05), Vector3(-w / 2 - c / 2, 0, 0.065), trim, Kit.MATTE, 0.01)
		k.box(Vector3(c, h + 0.12, 0.05), Vector3(w / 2 + c / 2, 0, 0.065), trim, Kit.MATTE, 0.01)
		k.box(Vector3(w + 2 * c + 0.06, 0.16, 0.06), Vector3(0, h / 2 + 0.1, 0.07), trim, Kit.MATTE, 0.01)
		k.box(Vector3(w + 2 * c + 0.14, 0.05, 0.12), Vector3(0, h / 2 + 0.2, 0.08), trim.darkened(0.05), Kit.MATTE, 0.01)
		k.box(Vector3(w + 2 * c + 0.1, 0.07, 0.16), Vector3(0, -h / 2 - 0.06, 0.09), trim, Kit.MATTE, 0.012, Vector3(0.12, 0, 0))
	else:
		# deep dark reveal and a thin metal sill
		k.box(Vector3(w + 0.08, 0.04, 0.18), Vector3(0, -h / 2 - 0.02, 0.07), FRAME_DARK.lightened(0.1), Kit.METAL, 0.005)
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(0.04, h + 0.08, 0.14), Vector3(sx * (w / 2 + 0.02), 0, 0.05), FRAME_DARK, Kit.SATIN, 0.005)
		k.box(Vector3(w + 0.08, 0.04, 0.14), Vector3(0, h / 2 + 0.02, 0.05), FRAME_DARK, Kit.SATIN, 0.005)
	k.pop()


## The hole a window or door leaves in the cladding (including its casing).
static func _hole(x: float, y: float, w: float, h: float, casing := 0.15) -> Array:
	return [x - w / 2 - casing, x + w / 2 + casing, y - casing * 0.7, y + h + casing + 0.12]


## A plank door with a small window (cottages and middle houses), in the current face frame.
func _plank_door(x: float, y: float, w: float, h: float, color: Color, trim: Color, glazed := false) -> void:
	k.push(Vector3(x, y, 0))
	k.box(Vector3(w, h, 0.06), Vector3(0, h / 2, 0.01), color, Kit.SATIN, 0.008)
	var n := int(round(w / 0.16))
	for i in range(1, n):
		k.box(Vector3(0.015, h - 0.06, 0.01), Vector3(-w / 2 + w * i / n, h / 2, 0.045), color.darkened(0.25), Kit.MATTE, 0.0)
	if glazed:
		k.box(Vector3(w * 0.62, h * 0.5, 0.02), Vector3(0, h * 0.62, 0.05), GLASS, _glass_cls(), 0.0)
		k.box(Vector3(0.03, h * 0.5, 0.04), Vector3(0, h * 0.62, 0.06), color.darkened(0.1), Kit.SATIN, 0.0)
		for fy: float in [0.45, 0.62, 0.79]:
			k.box(Vector3(w * 0.62, 0.03, 0.04), Vector3(0, h * fy, 0.06), color.darkened(0.1), Kit.SATIN, 0.0)
	else:
		k.box(Vector3(w * 0.5, h * 0.18, 0.02), Vector3(0, h * 0.78, 0.05), GLASS, _glass_cls(), 0.0)
		k.box(Vector3(0.03, h * 0.18, 0.04), Vector3(0, h * 0.78, 0.06), color.darkened(0.1), Kit.SATIN, 0.0)
		# z-brace
		k.box(Vector3(w * 0.8, 0.07, 0.03), Vector3(0, h * 0.25, 0.055), color.lightened(0.05), Kit.MATTE, 0.0)
		k.box(Vector3(w * 0.8, 0.07, 0.03), Vector3(0, h * 0.55, 0.055), color.lightened(0.05), Kit.MATTE, 0.0)
	k.box(Vector3(0.04, 0.2, 0.04), Vector3(w * 0.36, h * 0.47, 0.08), Color("2b2b2b"), Kit.METAL, 0.005)
	# casing and a small cornice
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(0.14, h + 0.08, 0.06), Vector3(sx * (w / 2 + 0.07), (h + 0.08) / 2, 0.07), trim, Kit.MATTE, 0.01)
	k.box(Vector3(w + 0.42, 0.18, 0.07), Vector3(0, h + 0.15, 0.075), trim, Kit.MATTE, 0.01)
	k.box(Vector3(w + 0.52, 0.05, 0.14), Vector3(0, h + 0.26, 0.09), trim.darkened(0.05), Kit.MATTE, 0.01)
	k.pop()


## A tall modern door: oak leaf with a slim glass strip in a dark frame.
func _modern_door(x: float, y: float, w: float, h: float) -> void:
	k.push(Vector3(x, y, 0))
	k.box(Vector3(w + 0.16, h + 0.08, 0.12), Vector3(0, (h + 0.08) / 2, -0.02), FRAME_DARK, Kit.SATIN, 0.01)
	k.box(Vector3(w, h, 0.06), Vector3(0, h / 2, 0.03), Color("b88a5a"), Kit.SATIN, 0.006)
	for i in 6:
		k.box(Vector3(0.012, h - 0.04, 0.01), Vector3(-w / 2 + w * (i + 1) / 7.0, h / 2, 0.065), Color("9a6f45"), Kit.MATTE, 0.0)
	k.box(Vector3(0.14, h * 0.82, 0.02), Vector3(-w * 0.26, h * 0.5, 0.07), GLASS, _glass_cls(), 0.0)
	k.box(Vector3(0.03, 0.9, 0.05), Vector3(w * 0.34, h * 0.5, 0.1), Color("c9ccd1"), Kit.METAL, 0.005)
	k.pop()


## A pitched roof: ridge along local X at height y + rise over a w (along ridge) x d (span) box
## centred at c. rot turns it (PI / 2 puts the ridge along Z). Returns a frame for skylights.
func _roof(c: Vector3, rot: float, w: float, d: float, y: float, rise: float, roof: Color, trim: Color, ox := 0.35, oe := 0.45, seams := true, gable_fill := Color(0, 0, 0, 0), thin := false) -> Dictionary:
	k.push(Vector3(c.x, 0, c.z), rot)
	var th := atan2(rise, d / 2)
	if gable_fill.a > 0.0:
		k.extrude([Vector2(-d / 2, 0), Vector2(0, rise), Vector2(d / 2, 0)], w, Vector3(0, y, 0), gable_fill, Kit.MATTE, PI / 2)
	var run := d / 2 + oe
	var l := run / cos(th)
	var thick := 0.1 if thin else 0.16
	var lw := w + 2 * ox
	for s: float in [1.0, -1.0]:
		var nrm := Vector3(0, cos(th), s * sin(th))
		var ctr := Vector3(0, y + rise - run * tan(th) / 2, s * run / 2) + nrm * (thick / 2 + 0.02)
		var rr := Vector3(s * th, 0, 0)
		k.box(Vector3(lw, thick, l), ctr, roof, Kit.MATTE, 0.02, rr)
		if seams:
			var n := int(floor(lw / 0.48))
			for i in n:
				var x := -lw / 2 + 0.24 + i * lw / n
				k.box(Vector3(0.035, 0.05, l - 0.02), ctr + nrm * (thick / 2 + 0.02) + Vector3(x, 0, 0), roof.lightened(0.07), Kit.SATIN, 0.0, rr)
		# fascia and gutter along the eave
		var ey := y + rise - run * tan(th) - 0.05
		var ez := s * (run + 0.01)
		k.box(Vector3(lw, 0.2 if not thin else 0.12, 0.05), Vector3(0, ey, ez), trim, Kit.MATTE, 0.01)
		if not thin:
			k.cyl(0.07, lw, Vector3(0, ey - 0.03, ez + s * 0.08), GUTTER, Kit.SATIN, 10, Vector3(0, 0, PI / 2), 0.0)
		# bargeboards along the gable edges
		for sx: float in [-1.0, 1.0]:
			var bc := Vector3(sx * (lw / 2 + 0.02), y + rise - run * tan(th) / 2, s * run / 2) + nrm * 0.02
			k.box(Vector3(0.06, 0.24 if not thin else 0.16, l + 0.04), bc, trim, Kit.MATTE, 0.01, rr)
	k.box(Vector3(lw + 0.06, 0.1, 0.26), Vector3(0, y + rise + 0.12 * (1.0 if not thin else 0.6), 0), roof.darkened(0.12), Kit.SATIN, 0.03)
	k.pop()
	return {"c": c, "rot": rot, "w": w, "d": d, "y": y, "rise": rise, "th": th, "thick": thick}


## Local frame on a roof plane: s = 1 the front slope (+Z of the roof frame), t metres down the
## slope from the ridge, x along the ridge. +Y of the frame is the roof normal.
func _on_roof(rf: Dictionary, s: float, x: float, t: float) -> void:
	var th: float = rf["th"]
	k.push(Vector3(rf["c"].x, 0, rf["c"].z), rf["rot"])
	var p := Vector3(x, rf["y"] + rf["rise"] - t * sin(th), s * t * cos(th))
	p += Vector3(0, cos(th), s * sin(th)) * (rf["thick"] + 0.02)
	k.push_xf(Transform3D(Basis.from_euler(Vector3(s * th, 0, 0)), p))


func _off_roof() -> void:
	k.pop()
	k.pop()


## Roof height at a distance from the ridge line (in the roof frame).
static func _roof_y(rf: Dictionary, dist: float) -> float:
	return rf["y"] + rf["rise"] - dist * tan(rf["th"])


func _skylight(rf: Dictionary, s: float, x: float, t: float, w := 0.8, l := 1.1) -> void:
	_on_roof(rf, s, x, t)
	k.box(Vector3(w + 0.12, 0.12, l + 0.12), Vector3(0, 0.04, 0), FRAME_DARK, Kit.SATIN, 0.02)
	k.box(Vector3(w - 0.04, 0.03, l - 0.04), Vector3(0, 0.1, 0), GLASS, _glass_cls(), 0.0)
	k.box(Vector3(w + 0.14, 0.04, 0.08), Vector3(0, 0.1, -l / 2 - 0.02), FRAME_DARK.lightened(0.1), Kit.METAL, 0.005)
	_off_roof()


func _chimney(x: float, z: float, y0: float, y1: float, color: Color, stone := false) -> void:
	var w := 0.62
	if stone:
		k.box(Vector3(w, y1 - y0, w), Vector3(x, (y0 + y1) / 2, z), color.darkened(0.2), Kit.MATTE, 0.01)
		var y := y0
		while y < y1 - 0.05:
			var ch := minf(0.24, y1 - y)
			k.box(Vector3(w + 0.05 + rng.randf_range(-0.02, 0.02), ch - 0.03, w + 0.05 + rng.randf_range(-0.02, 0.02)), Vector3(x + rng.randf_range(-0.015, 0.015), y + ch / 2, z), _jit(color, 0.05), Kit.MATTE, 0.04)
			y += ch
	else:
		k.box(Vector3(w, y1 - y0, w), Vector3(x, (y0 + y1) / 2, z), color, Kit.MATTE, 0.01)
		var yy := y0 + 0.16
		while yy < y1 - 0.1:
			k.box(Vector3(w + 0.012, 0.018, w + 0.012), Vector3(x, yy, z), color.lightened(0.25), Kit.MATTE, 0.0)
			yy += 0.16
	k.box(Vector3(w + 0.14, 0.1, w + 0.14), Vector3(x, y1 + 0.05, z), Color("8c8c88"), Kit.MATTE, 0.02)
	k.cyl(0.1, 0.3, Vector3(x, y1 + 0.25, z), Color("6d6d6a"), Kit.SATIN, 10)


## Rubble stone plinth around a w x d box: irregular grey stones in two courses.
func _plinth_rubble(cx: float, cz: float, w: float, d: float, h: float) -> void:
	k.box(Vector3(w + 0.1, h, d + 0.1), Vector3(cx, h / 2, cz), Color("6f6d69"), Kit.MATTE, 0.03)
	for side in 4:
		var len := _face(cx, cz, w + 0.1, d + 0.1, side)
		var rows := 2
		for r in rows:
			var y := h * (r + 0.5) / rows
			var x := -len / 2 + rng.randf_range(0.0, 0.2)
			while x < len / 2 - 0.12:
				var sw := rng.randf_range(0.28, 0.5)
				var cxs := minf(x + sw / 2, len / 2 - sw / 2)
				var g := rng.randf_range(0.52, 0.74)
				var col := Color(g, g * rng.randf_range(0.97, 1.01), g * rng.randf_range(0.94, 1.0))
				k.blob(Vector3(sw / 2 + 0.03, h / rows / 2 + 0.03, 0.09), Vector3(cxs, y + rng.randf_range(-0.03, 0.03), 0.0), col, Kit.MATTE, 0, rng.randi() % 8, 0.16)
				x += sw + 0.03
		k.pop()


## Cut granite plinth: long blocks with fine joints.
func _plinth_granite(cx: float, cz: float, w: float, d: float, h: float, color := Color("a9a8a3")) -> void:
	k.box(Vector3(w + 0.04, h, d + 0.04), Vector3(cx, h / 2, cz), color.darkened(0.25), Kit.MATTE, 0.01)
	for side in 4:
		var len := _face(cx, cz, w + 0.04, d + 0.04, side)
		var x := -len / 2
		while x < len / 2 - 0.05:
			var bw := minf(rng.randf_range(0.9, 1.3), len / 2 - x)
			k.box(Vector3(bw - 0.025, h - 0.03, 0.06), Vector3(x + bw / 2, h / 2, 0.03), _jit(color, 0.03), Kit.MATTE, 0.012)
			x += bw
		k.pop()
	k.box(Vector3(w + 0.16, 0.05, d + 0.16), Vector3(cx, h + 0.02, cz), color.lightened(0.05), Kit.MATTE, 0.01)


## Box of a building volume (no cladding), y from h0 to h1, with a collision box from the ground.
func _volume(cx: float, cz: float, w: float, d: float, h0: float, h1: float, color: Color, collide_h := -1.0) -> void:
	k.box(Vector3(w, h1 - h0, d), Vector3(cx, (h0 + h1) / 2, cz), color, Kit.MATTE, 0.01)
	var ch := h1 if collide_h < 0.0 else collide_h
	_shape(Vector3(w, ch, d), Vector3(cx, ch / 2, cz))


func _steps_wood(x: float, z: float, w: float, top: float, n: int, color: Color) -> void:
	var rise := top / n
	for i in n:
		var y := top - rise * i
		k.box(Vector3(w, 0.06, 0.32), Vector3(x, y - 0.03, z + 0.3 * i + 0.16), _jit(color, 0.03), Kit.MATTE, 0.01)
		k.box(Vector3(w - 0.06, y - 0.06, 0.04), Vector3(x, (y - 0.06) / 2, z + 0.3 * i + 0.3), color.darkened(0.25), Kit.MATTE, 0.0)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(0.06, top, 0.3 * n), Vector3(x + sx * (w / 2 - 0.03), top / 2 - 0.05, z + 0.15 * n), color.darkened(0.15), Kit.MATTE, 0.01)


func _steps_stone(x: float, z: float, w: float, top: float, n: int, color: Color) -> void:
	var rise := top / n
	for i in n:
		var y := top - rise * i
		k.box(Vector3(w - i * 0.08, y, 0.34), Vector3(x, y / 2, z + 0.34 * i + 0.17), _jit(color, 0.03), Kit.MATTE, 0.03)


## Firewood stacked against a wall (local frame: back to -Z).
func _woodpile(pos: Vector3, w: float, h: float, rot := 0.0, roofed := false) -> void:
	k.push(pos, rot)
	var r := 0.085
	var rows := int(h / (r * 1.8))
	var cols := int(w / (r * 2.1))
	for j in rows:
		for i in cols - (j % 2):
			var x := -w / 2 + r + i * r * 2.1 + (r if j % 2 == 1 else 0.0)
			var c := LOG_END.darkened(rng.randf_range(0.0, 0.25))
			k.cyl(r + rng.randf_range(-0.012, 0.012), 0.5, Vector3(x, r + j * r * 1.75, 0), c, Kit.MATTE, 7, Vector3(PI / 2, 0, 0), 0.0)
	if roofed:
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(0.08, h + 0.35, 0.08), Vector3(sx * (w / 2 + 0.06), (h + 0.35) / 2, 0.2), BARK, Kit.MATTE, 0.01)
			k.box(Vector3(0.08, h + 0.5, 0.08), Vector3(sx * (w / 2 + 0.06), (h + 0.5) / 2, -0.25), BARK, Kit.MATTE, 0.01)
		k.box(Vector3(w + 0.4, 0.06, 0.8), Vector3(0, h + 0.45, -0.02), ROOF_DARK, Kit.MATTE, 0.01, Vector3(0.18, 0, 0))
		k.box(Vector3(w + 0.1, 0.06, 0.6), Vector3(0, 0.03, 0), BARK.darkened(0.2), Kit.MATTE, 0.0)
	k.pop()


## Firewood rack: an open timber frame with stacked logs (middle houses).
func _wood_rack(pos: Vector3, w: float, rot := 0.0) -> void:
	k.push(pos, rot)
	var fc := Color("6b5240")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-0.22, 0.22]:
			k.box(Vector3(0.07, 1.5, 0.07), Vector3(sx * w / 2, 0.75, sz), fc, Kit.MATTE, 0.01)
		k.box(Vector3(0.07, 0.07, 0.5), Vector3(sx * w / 2, 1.5, 0), fc, Kit.MATTE, 0.01)
	k.box(Vector3(w + 0.07, 0.07, 0.07), Vector3(0, 0.12, -0.22), fc, Kit.MATTE, 0.01)
	k.box(Vector3(w + 0.07, 0.07, 0.07), Vector3(0, 0.12, 0.22), fc, Kit.MATTE, 0.01)
	k.pop()
	_woodpile(pos + Basis(Vector3.UP, rot) * Vector3(0, 0.15, 0), w - 0.12, 1.1 * rng.randf_range(0.5, 1.0), rot)


func _lantern_post(pos: Vector3) -> void:
	k.box(Vector3(0.1, 1.4, 0.1), pos + Vector3(0, 0.7, 0), Color("3a3633"), Kit.SATIN, 0.01)
	k.box(Vector3(0.22, 0.04, 0.22), pos + Vector3(0, 1.42, 0), Color("2c2a28"), Kit.SATIN, 0.01)
	k.box(Vector3(0.16, 0.24, 0.16), pos + Vector3(0, 1.56, 0), Color("ffe3b0"), Kit.GLOW, 0.01)
	k.lathe([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.03, 0.14), Vector2(0, 0.16)], pos + Vector3(0, 1.68, 0), Color("2c2a28"), Kit.SATIN, 4, Vector3(0, PI / 4, 0))


## Wall lantern for cottages: a little glass box on a bracket (current face frame).
func _wall_lantern(x: float, y: float) -> void:
	k.box(Vector3(0.05, 0.3, 0.05), Vector3(x, y, 0.06), Color("2c2a28"), Kit.SATIN, 0.0)
	k.box(Vector3(0.04, 0.04, 0.22), Vector3(x, y + 0.1, 0.16), Color("2c2a28"), Kit.SATIN, 0.0)
	k.box(Vector3(0.14, 0.2, 0.14), Vector3(x, y - 0.06, 0.25), Color("ffe3b0"), Kit.GLOW, 0.005)
	k.lathe([Vector2(0.0, 0.0), Vector2(0.13, 0.0), Vector2(0.02, 0.1), Vector2(0, 0.12)], Vector3(x, y + 0.05, 0.25), Color("2c2a28"), Kit.SATIN, 4, Vector3(0, PI / 4, 0))


## A modern up/down wall light (current face frame).
func _cyl_light(x: float, y: float) -> void:
	k.box(Vector3(0.11, 0.3, 0.11), Vector3(x, y, 0.07), FRAME_DARK, Kit.SATIN, 0.015)
	k.box(Vector3(0.07, 0.02, 0.07), Vector3(x, y - 0.16, 0.07), Color("ffe6bf"), Kit.GLOW, 0.0)
	k.box(Vector3(0.07, 0.02, 0.07), Vector3(x, y + 0.16, 0.07), Color("ffe6bf"), Kit.GLOW, 0.0)


func _bollard(pos: Vector3) -> void:
	k.box(Vector3(0.14, 0.8, 0.14), pos + Vector3(0, 0.4, 0), FRAME_DARK, Kit.SATIN, 0.015)
	k.box(Vector3(0.15, 0.08, 0.15), pos + Vector3(0, 0.66, 0), Color("ffe6bf"), Kit.GLOW, 0.005)


func _shrub(pos: Vector3, s := 1.0, color := Color(0, 0, 0, 0)) -> void:
	var c: Color = color if color.a > 0.0 else _pick([Color("7fae5a"), Color("6a9c58"), Color("8db864")])
	k.blob(Vector3(0.55, 0.45, 0.5) * s, pos + Vector3(0, 0.35 * s, 0), _jit(c, 0.05), Kit.LEAF, 1, rng.randi() % 9, 0.14)


func _grass_tuft(pos: Vector3) -> void:
	var c := _jit(Color("a3b46a"), 0.06)
	for i in 5:
		var a := i * TAU / 5 + rng.randf() * 0.5
		var tip := pos + Vector3(cos(a) * 0.22, rng.randf_range(0.45, 0.7), sin(a) * 0.22)
		k.tube(pos + Vector3(0, 0.0, 0), tip, 0.025, c, Kit.LEAF, 4)


func _spruce(pos: Vector3, h: float) -> void:
	k.cyl(0.09, 0.5, pos + Vector3(0, 0.25, 0), BARK, Kit.MATTE, 6)
	var c := _jit(Color("3f6b4a"), 0.04)
	for i in 4:
		var y := 0.35 + i * h * 0.2
		var r := h * 0.32 * (1.0 - i * 0.2)
		k.lathe([Vector2(0, 0), Vector2(r, 0.0), Vector2(r * 0.9, 0.06), Vector2(0, h * 0.34)], pos + Vector3(0, y, 0), c.lightened(i * 0.03), Kit.LEAF, 9, Vector3(0, i * 0.5, 0))


func _birch(pos: Vector3, h: float) -> void:
	k.cyl(0.07, h * 0.7, pos + Vector3(0, h * 0.35, 0), Color("ebe8e0"), Kit.MATTE, 7)
	for i in 4:
		k.box(Vector3(0.15, 0.03, 0.15), pos + Vector3(0, h * 0.1 + i * h * 0.15, 0), Color("3c3c3c"), Kit.MATTE, 0.0)
	for i in 3:
		var o := Vector3(rng.randf_range(-0.4, 0.4), h * 0.72 + i * 0.35, rng.randf_range(-0.4, 0.4))
		k.blob(Vector3(0.75, 0.65, 0.75), pos + o, _jit(Color("9cc25c"), 0.05), Kit.LEAF, 1, rng.randi() % 9, 0.16)


func _mailbox(pos: Vector3, color: Color) -> void:
	k.box(Vector3(0.08, 1.0, 0.08), pos + Vector3(0, 0.5, 0), Color("4a3f36"), Kit.MATTE, 0.01)
	k.box(Vector3(0.28, 0.28, 0.46), pos + Vector3(0, 1.12, 0), color, Kit.SATIN, 0.06)
	k.box(Vector3(0.03, 0.14, 0.03), pos + Vector3(0.16, 1.24, -0.1), Color("d8483a"), Kit.SATIN, 0.0)


## Stepping stones or pavers from the door out to the sidewalk.
func _path(x: float, z0: float, z1: float, kind: String) -> void:
	match kind:
		"stones":
			var z := z0 + 0.3
			while z < z1:
				var g := rng.randf_range(0.62, 0.74)
				k.blob(Vector3(rng.randf_range(0.28, 0.36), 0.05, rng.randf_range(0.22, 0.28)), Vector3(x + rng.randf_range(-0.12, 0.12), 0.02, z), Color(g, g, g * 0.97), Kit.MATTE, 0, rng.randi() % 8, 0.12)
				z += 0.58
		"pavers":
			var z2 := z0
			while z2 < z1 - 0.1:
				k.box(Vector3(1.3, 0.06, 0.38), Vector3(x, 0.03, z2 + 0.2), _jit(Color("c9c5bc"), 0.03), Kit.MATTE, 0.01)
				z2 += 0.42
		_:
			var z3 := z0
			while z3 < z1 - 0.2:
				k.box(Vector3(1.6, 0.06, 0.9), Vector3(x, 0.03, z3 + 0.48), _jit(Color("b9b8b3"), 0.015), Kit.SATIN, 0.01)
				z3 += 1.0


# ================================================================ low income

func _low() -> void:
	var v := variant
	lit = 0.5
	var wall: Color = _jit([Color("a9473a"), Color("d39b47"), Color("5a4e45")][v], 0.03)
	var trim: Color = TRIM if v != 1 or rng.randf() < 0.5 else TRIM_CREAM
	var roof: Color = _pick([Color("4c4e54"), Color("5e4b40"), Color("47423f")]) if v != 0 else _pick([Color("4c4e54"), Color("6a4a3e")])
	var w: float = [7.2, 6.6, 7.0][v] + rng.randf_range(-0.2, 0.2)
	var d := 6.0 + rng.randf_range(-0.2, 0.3)
	var ph := 0.55
	var h := 3.45 + rng.randf_range(-0.1, 0.15)
	var rise := d / 2 * tan(deg_to_rad(rng.randf_range(36, 41)))
	var cz := FRONT - d / 2
	var style := "log" if v == 2 else "batten"
	var dw := 0.95
	var dh := 2.05
	_plinth_rubble(0, cz, w, d, ph)
	_volume(0, cz, w, d, ph, h, wall, h + rise * 0.5)
	# front: two windows and the door
	var wx := w / 2 - 1.35
	var wy := ph + 0.85
	var ww := 0.9
	var wh := 1.2
	var kind: String = "cottage" if rng.randf() < 0.7 else "small"
	var fw := _face(0, cz, w, d, 0)
	var holes := [_hole(0, ph, dw, dh), _hole(-wx, wy, ww, wh), _hole(wx, wy, ww, wh)]
	_clad(style, fw, ph, h, 0.0, wall, holes)
	_win(-wx, wy, ww, wh, kind, trim)
	_win(wx, wy, ww, wh, kind, trim)
	_plank_door(0, ph, dw, dh, _pick([Color("8a6a4a"), Color("6f5640"), Color("9a7b5a")]), trim)
	k.box(Vector3(fw + 0.06, 0.12, 0.06), Vector3(0, ph + 0.06, 0.04), trim if v != 2 else wall.darkened(0.2), Kit.MATTE, 0.01)
	k.pop()
	# gable ends: one ground window and an attic window
	for side: int in [1, 3]:
		var sw := _face(0, cz, w, d, side)
		var sx := rng.randf_range(-0.9, 0.9)
		var gh := [_hole(sx, wy, ww, wh), _hole(0, h + 0.35, 0.6, 0.75)]
		_clad(style, sw, ph, h, rise, wall, gh)
		_win(sx, wy, ww, wh, kind, trim)
		_win(0, h + 0.35, 0.6, 0.75, "small", trim)
		k.pop()
	var bw := _face(0, cz, w, d, 2)
	var bh := [_hole(-1.4, wy, ww, wh), _hole(1.6, wy + 0.3, 0.7, 0.8)]
	_clad(style, bw, ph, h, 0.0, wall, bh)
	_win(-1.4, wy, ww, wh, kind, trim)
	_win(1.6, wy + 0.3, 0.7, 0.8, "small", trim)
	k.pop()
	if v != 2:
		_corners(0, cz, w, d, ph, h, trim)
	_roof(Vector3(0, 0, cz), 0.0, w, d, h, rise, roof, trim, 0.32, 0.42, true, wall)
	# chimney through the ridge
	var chx := (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.8, w / 2 - 1.0)
	_chimney(chx, cz - 0.3, h + rise - 0.6, h + rise + 0.9, BRICK if v != 1 else Color("8d8a84"), v == 1)
	# downpipes at the front corners
	for sx: float in [-1.0, 1.0]:
		Models.downpipe(k, sx * (w / 2 - 0.1), FRONT + 0.14, h, GUTTER)
	door = Vector3(0, 0, FRONT + 0.8)
	match v:
		0:
			# open porch: a deck on the plinth, gabled roof on two posts, wooden steps
			var pw := 2.3
			var pd := 1.45
			k.box(Vector3(pw, 0.1, pd), Vector3(0, ph - 0.05, FRONT + pd / 2), Color("8f7356"), Kit.MATTE, 0.01)
			for i in int(pd / 0.14):
				k.box(Vector3(pw - 0.02, 0.012, 0.012), Vector3(0, ph + 0.002, FRONT + 0.14 * (i + 0.5)), Color("6f573f"), Kit.MATTE, 0.0)
			k.box(Vector3(pw - 0.1, ph - 0.1, pd - 0.1), Vector3(0, (ph - 0.1) / 2, FRONT + pd / 2), Color("5d564e"), Kit.MATTE, 0.01)
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(0.13, 2.25, 0.13), Vector3(sx * (pw / 2 - 0.1), ph + 1.12, FRONT + pd - 0.1), trim, Kit.MATTE, 0.015)
				k.box(Vector3(0.08, 0.5, 0.08), Vector3(sx * (pw / 2 - 0.25), ph + 2.05, FRONT + pd - 0.25), trim, Kit.MATTE, 0.01, Vector3(0, 0, sx * 0.7))
				# side railing with balusters
				k.box(Vector3(0.06, 0.06, pd - 0.2), Vector3(sx * (pw / 2 - 0.1), ph + 0.85, FRONT + pd / 2 - 0.05), trim, Kit.MATTE, 0.005)
				for i in 5:
					k.box(Vector3(0.04, 0.8, 0.04), Vector3(sx * (pw / 2 - 0.1), ph + 0.42, FRONT + 0.15 + i * (pd - 0.35) / 4), trim, Kit.MATTE, 0.0)
			_roof(Vector3(0, 0, FRONT + pd / 2 + 0.05), PI / 2, pd + 0.1, pw + 0.1, ph + 2.25, 0.85, roof, trim, 0.12, 0.2, true, wall)
			_steps_wood(0, FRONT + pd, 1.5, ph, 3, Color("9a7d5e"))
			door = Vector3(0, 0, FRONT + pd + 1.0)
			k.push(Vector3(0, 0, FRONT))
			_wall_lantern(dw / 2 + 0.35, ph + 1.75)
			k.pop()
			_woodpile(Vector3(-w / 2 - 0.35, 0, cz - 1.0), 1.6, 1.1, PI / 2)
			_shape(Vector3(0.7, 1.2, 1.8), Vector3(-w / 2 - 0.35, 0.6, cz - 1.0))
		1:
			# lean-to woodshed on the left, a hood on brackets over the door, stone steps
			var sw2 := 2.1
			var sd := 3.6
			var sz := FRONT - 0.35 - sd / 2
			var sx2 := -w / 2 - sw2 / 2
			k.box(Vector3(sw2, 2.45, sd), Vector3(sx2, 1.225, sz), wall.darkened(0.05), Kit.MATTE, 0.01)
			_shape(Vector3(sw2, 2.6, sd), Vector3(sx2, 1.3, sz))
			var lf := _face(sx2, sz, sw2, sd, 0)
			_clad("batten", lf, 0.0, 2.45, 0.0, wall.darkened(0.05), [[-0.25, 0.75, 0.0, 2.05]])
			_plank_door(0.25, 0.05, 0.8, 1.85, Color("6f5640"), trim)
			k.pop()
			var lf2 := _face(sx2, sz, sw2, sd, 3)
			_clad("batten", lf2, 0.0, 2.45, 0.0, wall.darkened(0.05), [])
			k.pop()
			k.box(Vector3(sw2 + 0.5, 0.1, sd + 0.5), Vector3(sx2 - 0.1, 2.75, sz), roof, Kit.MATTE, 0.02, Vector3(0, 0, 0.2))
			for i in int((sd + 0.5) / 0.48):
				k.box(Vector3(sw2 + 0.5, 0.045, 0.035), Vector3(sx2 - 0.1, 2.82, sz - (sd + 0.5) / 2 + 0.24 + i * 0.48), roof.lightened(0.07), Kit.SATIN, 0.0, Vector3(0, 0, 0.2))
			k.box(Vector3(0.05, 0.16, sd + 0.5), Vector3(sx2 - sw2 / 2 - 0.33, 2.52, sz), trim, Kit.MATTE, 0.01)
			_woodpile(Vector3(sx2 + 0.2, 0, FRONT + 0.45), 1.3, 0.9, 0.0)
			_shape(Vector3(1.4, 1.0, 0.6), Vector3(sx2 + 0.2, 0.5, FRONT + 0.45))
			# door hood on brackets
			_roof(Vector3(0, 0, FRONT + 0.45), PI / 2, 0.9, 1.6, ph + 2.45, 0.55, roof, trim, 0.05, 0.12, true, wall.lightened(0.05), true)
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(0.07, 0.6, 0.07), Vector3(sx * 0.68, ph + 2.15, FRONT + 0.25), trim, Kit.MATTE, 0.01, Vector3(-0.75, 0, 0))
			_steps_stone(0, FRONT, 1.5, ph, 2, Color("9c9a95"))
			door = Vector3(0, 0, FRONT + 1.4)
			k.push(Vector3(0, 0, FRONT))
			_wall_lantern(dw / 2 + 0.35, ph + 1.75)
			k.pop()
		_:
			# enclosed glazed porch with small panes and its own gable
			var pw3 := 2.5
			var pd3 := 1.7
			var pz := FRONT + pd3 / 2
			k.box(Vector3(pw3 + 0.1, ph, pd3), Vector3(0, ph / 2, pz), Color("6f6d69"), Kit.MATTE, 0.02)
			k.box(Vector3(pw3, 2.4, pd3), Vector3(0, ph + 1.2, pz), wall.darkened(0.08), Kit.MATTE, 0.01)
			_shape(Vector3(pw3, 3.2, pd3), Vector3(0, 1.6, pz))
			for side: int in [0, 1, 3]:
				var pf := _face(0, pz, pw3, pd3, side)
				# lower boards, upper band of small panes
				_clad("board", pf, ph, ph + 1.0, 0.0, wall, [])
				var n := 3 if side == 0 else 2
				var gw := (pf - 0.3) / n
				for i in n:
					var gx2 := -pf / 2 + 0.15 + gw * (i + 0.5)
					if side == 0 and i == 1:
						continue
					_win(gx2, ph + 1.05, gw - 0.1, 1.15, "small", trim)
				if side == 0:
					_plank_door(0, ph, 0.85, 2.0, Color("6f5640"), trim, true)
				k.box(Vector3(pf, 0.1, 0.06), Vector3(0, ph + 1.0, 0.05), trim, Kit.MATTE, 0.01)
				k.pop()
			_corners(0, pz, pw3, pd3, ph, ph + 2.4, trim, 0.12)
			_roof(Vector3(0, 0, pz + 0.1), PI / 2, pd3 + 0.2, pw3, ph + 2.4, 0.95, roof, trim, 0.12, 0.25, true, wall)
			_steps_wood(0, FRONT + pd3, 1.3, ph, 3, Color("7d6a55"))
			door = Vector3(0, 0, FRONT + pd3 + 1.0)
			_woodpile(Vector3(w / 2 + 0.35, 0, cz - 0.6), 1.8, 1.2, -PI / 2, true)
			_shape(Vector3(0.9, 1.6, 2.2), Vector3(w / 2 + 0.4, 0.8, cz - 0.6))
	# yard: stepping stones, a lantern post or mailbox, shrubs and tufts
	_path(0, door.z - 0.6, FRONT + 3.6, "stones")
	if rng.randf() < 0.5:
		_lantern_post(Vector3(1.1, 0, FRONT + 3.0))
	_mailbox(Vector3(-1.2, 0, FRONT + 3.1), _pick([Color("c94b3f"), Color("3f6f9a"), Color("e0b048")]))
	for i in 3:
		_grass_tuft(Vector3(rng.randf_range(-w / 2, w / 2), 0, FRONT + rng.randf_range(0.3, 2.6)))
	_shrub(Vector3(w / 2 - 0.5, 0, FRONT + 0.6), 0.9)
	if v != 1:
		_shrub(Vector3(-w / 2 + 0.5, 0, FRONT + 0.6), 0.8)
	if rng.randf() < 0.5:
		# a rain barrel by a downpipe
		var bx := (w / 2 + 0.35) * (1.0 if v != 2 else -1.0)
		k.cyl(0.32, 0.85, Vector3(bx, 0.43, FRONT - 0.4), Color("5d7a8a"), Kit.SATIN, 14)
		k.cyl(0.335, 0.05, Vector3(bx, 0.6, FRONT - 0.4), Color("4d6573"), Kit.SATIN, 14, Vector3.ZERO, 0.0)


# ================================================================ middle income

func _mid() -> void:
	var v := variant
	lit = 0.6
	var wall: Color = _jit([Color("d29b4e"), Color("5b6f8c"), Color("a88a6c")][v], 0.03)
	if v == 0 and rng.randf() < 0.35:
		wall = _jit(Color("8fa38c"), 0.03)   # sage
	var trim: Color = TRIM_CREAM if v == 0 else TRIM
	var roof := _jit(ROOF_DARK, 0.02)
	var w := 9.0 if v != 2 else 8.2
	var cx := 0.0 if v != 2 else -1.4
	var d := 7.4 + rng.randf_range(-0.2, 0.3)
	var ph := 0.5
	var h := 4.3 if v != 1 else 5.6
	var rise := d / 2 * tan(deg_to_rad(rng.randf_range(35, 40)))
	if v == 1:
		rise = d / 2 * tan(deg_to_rad(42))
	var cz := FRONT - d / 2
	var style := "batten" if v != 2 else "lap"
	_plinth_granite(cx, cz, w, d, ph)
	_volume(cx, cz, w, d, ph, h, wall, h + rise * 0.5)
	var wy := ph + 0.8
	var ww := 1.05
	var wh := 1.4
	var dw := 1.0
	var dh := 2.15
	var dx := -cx   # the door stays on the plot's centre line
	# front
	var ff := _face(cx, cz, w, d, 0)
	var fx: Array = [dx - 2.4, dx + 2.4] if v != 2 else [dx - 2.5, dx + 1.9]
	var holes := [_hole(dx, ph, dw, dh)]
	for x in fx:
		holes.append(_hole(x, wy, ww, wh))
	if v == 1:
		for x in fx:
			holes.append(_hole(x, 3.3, ww * 0.9, 1.25))
	_clad(style, ff, ph, h, 0.0, wall, holes)
	for x in fx:
		_win(x, wy, ww, wh, "mid", trim)
		if v == 1:
			_win(x, 3.3, ww * 0.9, 1.25, "mid", trim)
	_plank_door(dx, ph, dw, dh, _pick([Color("8a6446"), Color("b0825a"), Color("4c5a6e")]), trim, true)
	k.box(Vector3(ff + 0.04, 0.14, 0.07), Vector3(0, ph + 0.07, 0.04), wall.darkened(0.2), Kit.MATTE, 0.01)
	if v == 2:
		for sx: float in [-1.0, 1.0]:
			_wall_lantern(dx + sx * (dw / 2 + 0.4), ph + 1.8)
	k.pop()
	# gable ends: two ground windows and a pair upstairs
	for side: int in [1, 3]:
		var sf := _face(cx, cz, w, d, side)
		var gy := h + 0.1 if v != 1 else 3.3
		var gh := [_hole(-1.7, wy, ww, wh), _hole(1.7, wy, ww, wh), _hole(-0.55, gy, 0.75, 1.15), _hole(0.55, gy, 0.75, 1.15)]
		_clad(style, sf, ph, h, rise, wall, gh)
		for x: float in [-1.7, 1.7]:
			_win(x, wy, ww, wh, "mid", trim)
		for x: float in [-0.55, 0.55]:
			_win(x, gy, 0.75, 1.15, "mid", trim)
		if v == 1:
			_win(0, h + 0.6, 0.6, 0.6, "small", trim)
		k.pop()
	var bf := _face(cx, cz, w, d, 2)
	var bh := [_hole(-2.3, wy, ww, wh), _hole(0.4, wy, ww, wh), _hole(2.6, wy + 0.3, 0.8, 1.0)]
	_clad(style, bf, ph, h, 0.0, wall, bh)
	_win(-2.3, wy, ww, wh, "mid", trim)
	_win(0.4, wy, ww, wh, "mid", trim)
	_win(2.6, wy + 0.3, 0.8, 1.0, "mid", trim)
	k.pop()
	_corners(cx, cz, w, d, ph, h, trim, 0.18)
	var rf := _roof(Vector3(cx, 0, cz), 0.0, w, d, h, rise, roof, trim, 0.35, 0.5, true, wall)
	if rng.randf() < 0.75 or v == 2:
		var chx := cx + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(1.2, w / 2 - 1.2)
		_chimney(chx, cz - 0.4, h + rise - 0.6, h + rise + 1.0, BRICK)
	for sx: float in [-1.0, 1.0]:
		Models.downpipe(k, cx + sx * (w / 2 - 0.12), FRONT + 0.15, h, GUTTER)
	door = Vector3(dx, 0, FRONT + 1.2)
	var th: float = rf["th"]
	match v:
		0:
			# shed dormer with a band of windows
			var dwd := 3.6 + rng.randf_range(-0.3, 0.3)
			var zf := FRONT - 0.9
			var yb := h + 0.9 * tan(th)
			var yt := yb + 1.45
			var zb := FRONT - (yt - 0.15 - h) / tan(th)
			var dd := zf - zb
			k.box(Vector3(dwd, yt - yb + 0.4, dd), Vector3(0, (yb - 0.4 + yt) / 2, (zf + zb) / 2), wall, Kit.MATTE, 0.01)
			var df := _face(0, (zf + zb) / 2, dwd, dd, 0)
			var dhl := []
			for i in 3:
				dhl.append(_hole(-dwd / 3 + i * dwd / 3, yb + 0.25, 0.8, 0.9, 0.1))
			_clad("batten", df, yb, yt, 0.0, wall, dhl)
			for i in 3:
				_win(-dwd / 3 + i * dwd / 3, yb + 0.25, 0.8, 0.9, "small", trim)
			k.pop()
			for side: int in [1, 3]:
				_face(0, (zf + zb) / 2, dwd, dd, side)
				_clad("batten", dd, yb, yt, 0.0, wall, [])
				k.pop()
			k.box(Vector3(dwd + 0.4, 0.12, dd + 0.4), Vector3(0, yt + 0.12, (zf + zb) / 2 + 0.1), roof, Kit.MATTE, 0.02, Vector3(0.08, 0, 0))
			k.box(Vector3(dwd + 0.42, 0.16, 0.05), Vector3(0, yt + 0.06, zf + 0.3), trim, Kit.MATTE, 0.01)
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(0.14, yt - yb, 0.05), Vector3(sx * (dwd / 2 - 0.05), (yb + yt) / 2, zf + 0.03), trim, Kit.MATTE, 0.01)
			# glazed entry with a flat roof
			var ew := 2.5
			var ed := 1.5
			var ez := FRONT + ed / 2
			k.box(Vector3(ew + 0.08, ph, ed + 0.04), Vector3(0, ph / 2, ez), Color("a9a8a3"), Kit.MATTE, 0.01)
			_shape(Vector3(ew, 3.1, ed), Vector3(0, 1.55, ez))
			for side: int in [0, 1, 3]:
				var ef := _face(0, ez, ew, ed, side)
				k.box(Vector3(ef, 0.55, 0.12), Vector3(0, ph + 0.27, -0.06), wall, Kit.MATTE, 0.01)
				var n := 3 if side == 0 else 1
				var gw := (ef - 0.1) / n
				for i in n:
					var gx := -ef / 2 + 0.05 + gw * (i + 0.5)
					if side == 0 and i == 1:
						_plank_door(gx, ph, gw - 0.18, 2.15, Color("b0825a"), trim, true)
						continue
					_win(gx, ph + 0.6, gw - 0.12, 1.7, "mid", trim)
				k.pop()
			k.box(Vector3(ew, 2.6, ed), Vector3(0, ph + 1.3, ez - 0.05), GLASS.darkened(0.35), Kit.MATTE, 0.0)
			k.box(Vector3(ew + 0.35, 0.22, ed + 0.3), Vector3(0, ph + 2.75, ez + 0.1), trim, Kit.MATTE, 0.02)
			k.box(Vector3(ew + 0.3, 0.06, ed + 0.25), Vector3(0, ph + 2.88, ez + 0.1), roof, Kit.SATIN, 0.01)
			_steps_stone(0, FRONT + ed, 1.6, ph, 2, Color("aaa9a4"))
			door = Vector3(0, 0, FRONT + ed + 1.0)
			_wood_rack(Vector3(w / 2 + 0.45, 0, cz - 1.0), 1.6, -PI / 2)
			_shape(Vector3(0.6, 1.6, 1.8), Vector3(w / 2 + 0.45, 0.8, cz - 1.0))
		1:
			# cross gable over the door and a full-width porch on turned posts
			var gw2 := 3.2
			var gd := 2.4
			var gz := FRONT - gd / 2
			var gtop := h + 1.4
			k.box(Vector3(gw2, gtop - h + 0.4, gd), Vector3(0, (h - 0.4 + gtop) / 2, gz), wall, Kit.MATTE, 0.01)
			var gf := _face(0, gz, gw2, gd, 0)
			var grise := gw2 / 2 * tan(deg_to_rad(45))
			_clad("batten", gf, h - 0.3, gtop, grise, wall, [_hole(0, h, 0.9, 1.25)])
			_win(0, h, 0.9, 1.25, "mid", trim)
			k.pop()
			_roof(Vector3(0, 0, gz - 0.4), PI / 2, gd + 0.8, gw2, gtop, grise, roof, trim, 0.3, 0.3, true, wall)
			# porch
			var pd := 2.0
			var pw := w - 0.6
			var pz := FRONT + pd / 2
			k.box(Vector3(pw, 0.12, pd), Vector3(0, ph - 0.06, pz), Color("9c7a58"), Kit.MATTE, 0.01)
			for i in int(pw / 0.14):
				k.box(Vector3(0.012, 0.012, pd - 0.02), Vector3(-pw / 2 + 0.14 * (i + 0.5), ph + 0.002, pz), Color("7d5f44"), Kit.MATTE, 0.0)
			k.box(Vector3(pw - 0.1, ph - 0.12, pd - 0.1), Vector3(0, (ph - 0.12) / 2, pz), Color("6e6760"), Kit.MATTE, 0.01)
			var posts := 5
			for i in posts:
				var px := -pw / 2 + 0.12 + i * (pw - 0.24) / (posts - 1)
				k.lathe([Vector2(0.09, 0), Vector2(0.09, 0.25), Vector2(0.06, 0.3), Vector2(0.07, 0.55), Vector2(0.05, 0.8), Vector2(0.06, 2.1), Vector2(0.09, 2.2), Vector2(0.09, 2.45)], Vector3(px, ph, FRONT + pd - 0.12), trim, Kit.MATTE, 10)
			for sx: float in [-1.0, 1.0]:
				var a := Vector3(sx * pw / 2 - sx * 0.12, ph, FRONT + 0.1)
				var b := Vector3(sx * pw / 2 - sx * 0.12, ph, FRONT + pd - 0.12)
				var c := Vector3(sx * 0.85, ph, FRONT + pd - 0.12)
				for seg in [[a, b], [b, c]]:
					var p0: Vector3 = seg[0]
					var p1: Vector3 = seg[1]
					k.box_ab(p0 + Vector3(-0.03, 0.82, -0.03), p1 + Vector3(0.03, 0.9, 0.03), trim, Kit.MATTE, 0.005)
					var n2 := int(p0.distance_to(p1) / 0.13)
					for i in n2:
						var q := p0.lerp(p1, (i + 0.5) / n2)
						k.box(Vector3(0.035, 0.8, 0.035), q + Vector3(0, 0.42, 0), trim, Kit.MATTE, 0.0)
			k.box(Vector3(pw + 0.3, 0.1, pd + 0.35), Vector3(0, ph + 2.7, pz + 0.12), roof, Kit.MATTE, 0.02, Vector3(0.14, 0, 0))
			for i in int((pw + 0.3) / 0.48):
				k.box(Vector3(0.035, 0.045, pd + 0.35), Vector3(-(pw + 0.3) / 2 + 0.24 + i * 0.48, ph + 2.77, pz + 0.12), roof.lightened(0.07), Kit.SATIN, 0.0, Vector3(0.14, 0, 0))
			k.box(Vector3(pw + 0.3, 0.18, 0.05), Vector3(0, ph + 2.52, FRONT + pd + 0.28), trim, Kit.MATTE, 0.01)
			_shape(Vector3(pw, 3.2, pd), Vector3(0, 1.6, pz))
			_steps_wood(0, FRONT + pd, 1.6, ph, 2, Color("9c7a58"))
			door = Vector3(0, 0, FRONT + pd + 0.9)
			k.push(Vector3(0, 0, FRONT))
			_cyl_light(dw / 2 + 0.4, ph + 1.85)
			k.pop()
		_:
			# carport on the right, open on three sides, with a car under it
			var cw := 2.9
			var cd := 6.2
			var ccx := cx + w / 2 + cw / 2
			var ccz := FRONT - 0.3 - cd / 2
			k.box(Vector3(cw, 0.08, cd), Vector3(ccx, 0.04, ccz), Color("b9b5ab"), Kit.MATTE, 0.01)
			for zz: float in [ccz - cd / 2 + 0.15, ccz, ccz + cd / 2 - 0.15]:
				k.box(Vector3(0.14, 2.55, 0.14), Vector3(ccx + cw / 2 - 0.12, 1.27, zz), wall.darkened(0.3), Kit.MATTE, 0.01)
			k.box(Vector3(0.18, 0.28, cd + 0.1), Vector3(ccx + cw / 2 - 0.12, 2.6, ccz), wall.darkened(0.25), Kit.MATTE, 0.01)
			k.box(Vector3(cw + 0.5, 0.1, cd + 0.5), Vector3(ccx + 0.1, 2.85, ccz), roof, Kit.MATTE, 0.02, Vector3(0, 0, -0.12))
			for i in int((cd + 0.5) / 0.48):
				k.box(Vector3(cw + 0.5, 0.045, 0.035), Vector3(ccx + 0.1, 2.92, ccz - (cd + 0.5) / 2 + 0.24 + i * 0.48), roof.lightened(0.07), Kit.SATIN, 0.0, Vector3(0, 0, -0.12))
			# slatted back wall
			for i in 14:
				k.box(Vector3(cw - 0.1, 0.09, 0.03), Vector3(ccx, 0.25 + i * 0.17, ccz - cd / 2 + 0.05), wall.darkened(0.1), Kit.MATTE, 0.0)
			_shape(Vector3(0.3, 2.9, cd), Vector3(ccx + cw / 2 - 0.12, 1.45, ccz))
			_shape(Vector3(cw, 2.9, 0.2), Vector3(ccx, 1.45, ccz - cd / 2 + 0.1))
			k.push(Vector3(ccx - 0.05, 0.08, ccz - 0.2), 0.0)
			Models.hatchback(k, _pick([Color("8fb3d9"), Color("c9c5bd"), Color("b5524a"), Color("3f4652")]))
			k.pop()
			_shape(Vector3(1.9, 1.5, 4.0), Vector3(ccx - 0.05, 0.75, ccz - 0.2))
			_steps_stone(dx, FRONT, 1.5, ph, 2, Color("aaa9a4"))
			door = Vector3(dx, 0, FRONT + 1.2)
			_wood_rack(Vector3(cx - w / 2 - 0.45, 0, cz - 0.5), 1.6, PI / 2)
			_shape(Vector3(0.6, 1.6, 1.8), Vector3(cx - w / 2 - 0.45, 0.8, cz - 0.5))
	# yard
	_path(door.x, door.z - 0.7, FRONT + 3.6, "pavers")
	_mailbox(Vector3(door.x - 1.3, 0, FRONT + 3.2), _pick([Color("3f6f9a"), Color("2f3a46"), Color("c94b3f")]))
	for sx: float in [-1.0, 1.0]:
		var ex := door.x + sx * rng.randf_range(2.0, 3.2)
		if absf(ex) < MAX_HALF_W - 0.6 and not (v == 2 and ex > cx + w / 2 - 0.3):
			_shrub(Vector3(ex, 0, FRONT + rng.randf_range(0.5, 0.9) + (2.0 if v == 1 else 0.0)), rng.randf_range(0.8, 1.1))
	if v != 2 and rng.randf() < 0.6:
		_birch(Vector3((w / 2 + 0.2) * (1.0 if rng.randf() < 0.5 else -1.0), 0, FRONT + 2.6), 4.0)


# ================================================================ high income

func _high() -> void:
	var v := variant
	lit = 0.75
	var birch := _jit(BIRCH, 0.02)
	var stone := _jit(STONE_DARK, 0.015)
	var roof := ROOF_DARK.darkened(0.08)
	match v:
		0:
			_high_cantilever(birch, stone, roof)
		1:
			_high_l(birch, stone, roof)
		_:
			_high_twin(birch, stone, roof)
	# common yard: concrete slabs, bollards, spruces and grasses
	_path(door.x, door.z - 0.6, FRONT + 3.7, "slabs")
	for i in 2:
		for sx: float in [-1.0, 1.0]:
			_bollard(Vector3(door.x + sx * 1.15, 0, FRONT + 1.6 + i * 1.6))
	for sx: float in [-1.0, 1.0]:
		var gx := door.x + sx * rng.randf_range(2.4, 3.4)
		if absf(gx) < MAX_HALF_W - 0.4:
			k.box(Vector3(1.6, 0.25, 0.9), Vector3(gx, 0.125, FRONT + 2.7), Color("8d8a83"), Kit.SATIN, 0.02)
			k.box(Vector3(1.5, 0.04, 0.8), Vector3(gx, 0.25, FRONT + 2.7), Color("5b4a3c"), Kit.MATTE, 0.0)
			for i in 3:
				_grass_tuft(Vector3(gx - 0.5 + i * 0.5, 0.25, FRONT + 2.7))
	if rng.randf() < 0.8:
		var tx := (MAX_HALF_W - 0.5) * (1.0 if rng.randf() < 0.5 else -1.0)
		_spruce(Vector3(tx, 0, FRONT - 0.2 - rng.randf_range(0, 1.5)), rng.randf_range(4.0, 5.5))


## Variation A: dark stone ground floor, birch-fin upper floor cantilevered over the entrance,
## corner glass, a low pitched roof with skylights.
func _high_cantilever(birch: Color, stone: Color, roof: Color) -> void:
	var w := 10.6
	var d := 8.2
	var cz := FRONT - d / 2
	var g := 3.2          # ground floor height
	var u := 6.3          # top of upper floor walls
	var can := 1.1        # cantilever
	var rise := (d + can) / 2 * tan(deg_to_rad(24))
	k.box(Vector3(w + 0.3, 0.12, d + 0.3), Vector3(0, 0.06, cz), Color("9a9893"), Kit.SATIN, 0.01)
	_volume(0, cz, w, d, 0.12, g, stone)
	# upper floor volume, pushed forward
	var ucz := cz + can / 2
	var ud := d + can
	_volume(0, ucz, w, ud, g, u, birch, u + rise * 0.5)
	k.box(Vector3(w + 0.02, 0.2, ud + 0.02), Vector3(0, g + 0.1, ucz), Color("2a2c30"), Kit.SATIN, 0.005)
	# soffit under the cantilever: warm wood
	k.box(Vector3(w - 0.1, 0.04, can), Vector3(0, g - 0.02, FRONT + can / 2), Color("c49a6a"), Kit.MATTE, 0.0)
	for i in int(w / 0.12):
		k.box(Vector3(0.02, 0.02, can), Vector3(-w / 2 + 0.1 + i * 0.12, g - 0.05, FRONT + can / 2), Color("a87e52"), Kit.MATTE, 0.0)
	for sx: float in [-1.0, 1.0]:
		k.push(Vector3(0, 0, FRONT + can), 0.0)
		_cyl_light(sx * 1.1, g - 0.35)
		k.pop()
	# ground floor: door left of a big sliding window, slim window right of door
	var gf := _face(0, cz, w, d, 0)
	var holes := [_hole(0, 0.12, 1.1, 2.45, 0.05), _hole(3.0, 0.12, 3.2, 2.6, 0.05), _hole(-2.6, 0.12, 0.6, 2.6, 0.05)]
	_clad("stone", gf, 0.12, g, 0.0, stone, holes)
	_modern_door(0, 0.12, 1.1, 2.45)
	_win(3.0, 0.12, 3.2, 2.6, "pane", TRIM)
	k.box(Vector3(0.05, 2.6, 0.08), Vector3(3.0, 1.42, 0.04), FRAME_DARK, Kit.SATIN, 0.0)
	_win(-2.6, 0.12, 0.6, 2.6, "pane", TRIM)
	# wood slat screen by the door
	for i in 7:
		k.box(Vector3(0.05, 2.5, 0.12), Vector3(-1.0 - i * 0.11, 1.37, 0.12), Color("b88a5a"), Kit.MATTE, 0.0)
	k.pop()
	# upper floor front: corner glass on the right, slim windows left
	var uf := _face(0, ucz, w, ud, 0)
	var cw := 3.0
	var uh := [[w / 2 - cw - 0.05, w / 2 + 0.1, g + 0.35, u - 0.2], _hole(-3.6, g + 0.6, 0.55, 2.0, 0.05), _hole(-1.7, g + 0.6, 0.55, 2.0, 0.05)]
	_clad("fin", uf, g + 0.2, u, 0.0, birch, uh)
	_win(-3.6, g + 0.6, 0.55, 2.0, "slim", TRIM)
	_win(-1.7, g + 0.6, 0.55, 2.0, "slim", TRIM)
	_win(w / 2 - cw / 2 - 0.02, g + 0.4, cw, u - g - 0.65, "pane", TRIM)
	k.box(Vector3(0.05, u - g - 0.65, 0.08), Vector3(w / 2 - cw / 2 - 0.02, (g + 0.4 + u - 0.25) / 2, 0.04), FRAME_DARK, Kit.SATIN, 0.0)
	k.pop()
	var rf2 := _face(0, ucz, w, ud, 1)
	var rh := [[ud / 2 - 2.2, ud / 2 + 0.1, g + 0.35, u - 0.2], _hole(-1.2, g + 0.6, 0.55, 2.0, 0.05)]
	_clad("fin", rf2, g + 0.2, u, rise, birch, rh)
	_win(ud / 2 - 1.1, g + 0.4, 2.15, u - g - 0.65, "pane", TRIM)
	_win(-1.2, g + 0.6, 0.55, 2.0, "slim", TRIM)
	# no post where the two corner panes meet
	k.pop()
	var rg := _face(0, cz, w, d, 1)
	_clad("stone", rg, 0.12, g, 0.0, stone, [_hole(1.0, 0.8, 1.6, 1.5, 0.05)])
	_win(1.0, 0.8, 1.6, 1.5, "pane", TRIM)
	k.pop()
	for side: int in [2, 3]:
		var sf := _face(0, ucz, w, ud, side)
		var sh := [_hole(0.8, g + 0.6, 0.55, 2.0, 0.05)] if side == 3 else [_hole(-2.0, g + 0.6, 0.55, 2.0, 0.05), _hole(1.5, g + 0.6, 0.55, 2.0, 0.05)]
		_clad("fin", sf, g + 0.2, u, rise if side == 3 else 0.0, birch, sh)
		for hl in sh:
			_win((hl[0] + hl[1]) / 2, g + 0.6, 0.55, 2.0, "slim", TRIM)
		k.pop()
		var lf := _face(0, cz, w, d, side)
		var lh := [_hole(-1.0, 0.8, 0.6, 1.6, 0.05)] if side == 3 else [_hole(1.6, 0.12, 2.4, 2.5, 0.05)]
		_clad("stone", lf, 0.12, g, 0.0, stone, lh)
		if side == 3:
			_win(-1.0, 0.8, 0.6, 1.6, "slim", TRIM)
		else:
			_win(1.6, 0.12, 2.4, 2.5, "pane", TRIM)
		k.pop()
	var rf := _roof(Vector3(0, 0, ucz), 0.0, w, ud, u, rise, roof, Color("2a2c30"), 0.15, 0.2, true, birch, true)
	_skylight(rf, 1.0, -2.6, 1.3)
	_skylight(rf, 1.0, -0.8, 1.3)
	if rng.randf() < 0.6:
		_skylight(rf, -1.0, 1.5, 1.4)
	door = Vector3(0, 0, FRONT + 1.0)


## Variation B: L-shape. A birch-and-stone main house with skylights and a gabled wing that
## steps forward with a glass gable end; the entrance sits in the corner under a flat canopy.
func _high_l(birch: Color, stone: Color, roof: Color) -> void:
	var mw := 7.4
	var mcx := -MAX_HALF_W + mw / 2
	var md := 8.0
	var mcz := FRONT - md / 2
	var h := 3.7
	var rise := md / 2 * tan(deg_to_rad(36))
	k.box(Vector3(11.3, 0.12, md + 0.3), Vector3(0, 0.06, mcz), Color("9a9893"), Kit.SATIN, 0.01)
	_volume(mcx, mcz, mw, md, 0.12, h, birch, h + rise * 0.5)
	# the left half of the main house is dark stone, the rest birch fins
	var split := -1.0
	_face(mcx, mcz, mw, md, 0)
	var sx0 := split - mcx
	k.box(Vector3(sx0 + mw / 2, h - 0.12, 0.06), Vector3((-mw / 2 + sx0) / 2, (0.12 + h) / 2, 0.0), stone, Kit.MATTE, 0.0)
	k.push(Vector3((-mw / 2 + sx0) / 2, 0, 0.03))
	var wc := (-mw / 2 + 1.6) - (-mw / 2 + sx0) / 2
	_clad("stone", sx0 + mw / 2, 0.12, h, 0.0, stone, [[wc - 1.1, wc + 1.1, 0.12, 2.65]])
	k.pop()
	_win(-mw / 2 + 1.6, 0.12, 2.0, 2.5, "pane", TRIM)
	k.push(Vector3((sx0 + mw / 2) / 2, 0, 0))
	_clad("fin", mw / 2 - sx0, 0.12, h, 0.0, birch, [[-0.35, 0.35, 0.4, 2.7]])
	_win(0, 0.5, 0.55, 2.1, "slim", TRIM)
	k.pop()
	k.pop()
	for side: int in [2, 3]:
		var sf := _face(mcx, mcz, mw, md, side)
		var sh := [_hole(0, 0.6, 1.4, 1.8, 0.05), _hole(0, h + 0.3, 0.9, 1.3, 0.05)] if side == 3 else [_hole(-1.5, 0.6, 1.4, 1.8, 0.05), _hole(1.8, 0.6, 0.6, 1.8, 0.05)]
		_clad("fin" if side == 2 else "stone", sf, 0.12, h, 0.0, birch if side == 2 else stone, sh)
		if side == 3:
			_clad("fin", sf, h, h, rise, birch, [sh[1]])
		_win((sh[0][0] + sh[0][1]) / 2, 0.6, 1.4, 1.8, "pane", TRIM)
		if side == 3:
			_win(0, h + 0.3, 0.9, 1.3, "pane", TRIM)
		else:
			_win(1.8, 0.6, 0.6, 1.8, "slim", TRIM)
		k.pop()
	var rf := _roof(Vector3(mcx, 0, mcz), 0.0, mw, md, h, rise, roof, Color("2a2c30"), 0.12, 0.25, true, birch, true)
	for i in 3:
		_skylight(rf, 1.0, -2.2 + i * 1.3, 1.5, 0.75, 1.15)
	_skylight(rf, -1.0, -1.0, 1.5)
	# the wing: gable to the street, steps forward, glass gable end
	var ww := MAX_HALF_W - (mcx + mw / 2)
	var wcx := mcx + mw / 2 + ww / 2
	var wd := 8.4
	var wfront := FRONT + 1.5
	var wcz := wfront - wd / 2
	var wh := 3.4
	var wrise := ww / 2 * tan(deg_to_rad(38))
	_volume(wcx, wcz, ww, wd, 0.12, wh, stone, wh + wrise * 0.5)
	var wf := _face(wcx, wcz, ww, wd, 0)
	# deep birch-lined frame around full-height glass
	k.box(Vector3(ww - 0.5, wh + wrise - 0.4, 0.1), Vector3(0, 0, 0), stone, Kit.MATTE, 0.0)
	var gw := ww - 0.7
	_win(0, 0.12, gw, wh - 0.2, "pane", TRIM)
	for i in 2:
		k.box(Vector3(0.05, wh - 0.2, 0.08), Vector3(-gw / 2 + gw * (i + 1) / 3.0, 0.12 + (wh - 0.2) / 2, 0.04), FRAME_DARK, Kit.SATIN, 0.0)
	# triangular glass in the gable
	var tri := wrise - 0.35
	k.extrude([Vector2(-gw / 2 + 0.05, 0), Vector2(0, tri), Vector2(gw / 2 - 0.05, 0)], 0.03, Vector3(0, wh + 0.02, 0.0), GLASS, _glass_cls())
	k.box(Vector3(gw, 0.08, 0.1), Vector3(0, wh - 0.04, 0.05), FRAME_DARK, Kit.SATIN, 0.0)
	k.box(Vector3(0.05, tri, 0.08), Vector3(0, wh + tri / 2, 0.04), FRAME_DARK, Kit.SATIN, 0.0)
	# birch reveal around the glass
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(0.3, wh, 0.5), Vector3(sx * (ww / 2 - 0.15), wh / 2 + 0.06, 0.25), birch, Kit.MATTE, 0.01)
	k.pop()
	for side: int in [1, 2]:
		var sf2 := _face(wcx, wcz, ww, wd, side)
		var hh := [_hole(1.0, 0.5, 2.2, 2.1, 0.05)] if side == 1 else []
		_clad("fin", sf2, 0.12, wh, 0.0, birch, hh)
		if side == 1:
			_win(1.0, 0.5, 2.2, 2.1, "pane", TRIM)
		k.pop()
	var wrf := _roof(Vector3(wcx, 0, wcz), PI / 2, wd, ww, wh, wrise, roof, Color("2a2c30"), 0.25, 0.15, true, birch, true)
	_skylight(wrf, -1.0, -1.5, 1.0, 0.7, 1.0)
	_skylight(wrf, 1.0, 1.4, 1.0, 0.7, 1.0)
	# entrance in the corner: oak door under a flat canopy with a warm soffit
	var dxe := split + 1.0 + (mcx + mw / 2 - split - 1.0) / 2
	k.push(Vector3(dxe, 0, FRONT + 0.02))
	k.box(Vector3(2.0, 2.7, 0.06), Vector3(0, 1.41, 0.0), Color("c49a6a"), Kit.MATTE, 0.0)
	for i in 14:
		k.box(Vector3(0.05, 2.6, 0.05), Vector3(-0.95 + i * 0.145, 1.41, 0.04), Color("a87e52"), Kit.MATTE, 0.0)
	_modern_door(0, 0.12, 1.05, 2.45)
	_cyl_light(0.9, 2.1)
	k.pop()
	k.box(Vector3(mcx + mw / 2 - split + 0.4, 0.22, 1.7), Vector3((split + mcx + mw / 2) / 2, 2.95, FRONT + 0.85), Color("2a2c30"), Kit.SATIN, 0.01)
	k.box(Vector3(mcx + mw / 2 - split + 0.3, 0.03, 1.6), Vector3((split + mcx + mw / 2) / 2, 2.83, FRONT + 0.85), Color("c49a6a"), Kit.MATTE, 0.0)
	door = Vector3(dxe, 0, FRONT + 1.2)


## Variation C: twin gables to the street in dark boards, birch-lined gable fronts with glass
## balconies, and a flat-roofed oak entrance block on the side.
func _high_twin(birch: Color, stone: Color, roof: Color) -> void:
	var gw := 4.7
	var d := 8.8
	var cz := FRONT - d / 2
	var h := 6.1
	var rise := gw / 2 * tan(deg_to_rad(48))
	var dark := Color("34373c")
	var xs := [-MAX_HALF_W + gw / 2, -MAX_HALF_W + gw * 1.5]
	k.box(Vector3(11.4, 0.12, d + 0.3), Vector3(0, 0.06, cz), Color("9a9893"), Kit.SATIN, 0.01)
	for gi in 2:
		var gx: float = xs[gi]
		var fz := FRONT - (0.0 if gi == 0 else 0.6)
		var gcz := fz - d / 2
		_volume(gx, gcz, gw, d, 0.12, h, dark, h + rise * 0.5)
		# ground floor stone, recessed birch-lined gable front above
		var f := _face(gx, gcz, gw, d, 0)
		_clad("stone", gw, 0.12, 3.1, 0.0, stone, [_hole(0.0, 0.12, 2.6, 2.6, 0.05)])
		_win(0.0, 0.12, 2.6, 2.6, "pane", TRIM)
		k.box(Vector3(0.05, 2.6, 0.08), Vector3(0, 1.42, 0.04), FRAME_DARK, Kit.SATIN, 0.0)
		# dark frame of the gable, birch inside
		k.box(Vector3(gw - 0.5, h - 3.1, 0.06), Vector3(0, (3.1 + h) / 2, -0.02), birch, Kit.MATTE, 0.0)
		var bw := gw - 0.5
		var br := (rise - 0.45) * 0.98
		k.extrude([Vector2(-bw / 2, 0), Vector2(0, br), Vector2(bw / 2, 0)], 0.06, Vector3(0, h, -0.02), birch)
		k.push(Vector3(0, 0, 0.02))
		_clad("fin", gw - 0.5, 3.1, h, rise - 0.45, birch, [[-1.2, 1.2, 3.2, h + 1.0]])
		k.pop()
		_win(0, 3.25, 2.3, h - 3.25 - 0.1, "pane", TRIM)
		var tri := rise - 0.8
		k.extrude([Vector2(-1.05, 0), Vector2(0, tri), Vector2(1.05, 0)], 0.03, Vector3(0, h - 0.02, -0.01), GLASS, _glass_cls())
		k.box(Vector3(2.3, 0.06, 0.08), Vector3(0, h - 0.04, 0.04), FRAME_DARK, Kit.SATIN, 0.0)
		k.box(Vector3(0.05, h - 3.35, 0.08), Vector3(0, (h + 3.25) / 2, 0.04), FRAME_DARK, Kit.SATIN, 0.0)
		# dark frame around the gable recess
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(0.25, h - 3.1, 0.4), Vector3(sx * (gw / 2 - 0.125), (3.1 + h) / 2, 0.15), dark, Kit.MATTE, 0.01)
		# glass balcony on the first floor
		k.box(Vector3(gw - 0.3, 0.18, 1.1), Vector3(0, 3.1, 0.55), Color("2a2c30"), Kit.SATIN, 0.01)
		k.box(Vector3(gw - 0.35, 0.04, 1.05), Vector3(0, 3.2, 0.55), Color("c49a6a"), Kit.MATTE, 0.0)
		k.box(Vector3(gw - 0.36, 0.95, 0.03), Vector3(0, 3.7, 1.06), Color("bcd3dc"), Kit.CLEAR, 0.0)
		k.box(Vector3(gw - 0.34, 0.05, 0.06), Vector3(0, 4.2, 1.06), Color("8c939c"), Kit.METAL, 0.005)
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(0.03, 0.95, 1.0), Vector3(sx * (gw / 2 - 0.18), 3.7, 0.55), Color("bcd3dc"), Kit.CLEAR, 0.0)
		_cyl_light(gw / 2 - 0.45, 2.3)
		k.pop()
		for side: int in [1, 2, 3]:
			if side == 1 and gi == 0:
				continue   # the twins touch
			if side == 3 and gi == 1:
				continue
			var sf := _face(gx, gcz, gw, d, side)
			var sh := []
			if side != 2:
				sh = [_hole(-1.5, 0.5, 1.6, 2.0, 0.05), _hole(1.6, 3.8, 0.55, 1.9, 0.05), _hole(-0.4, 3.8, 0.55, 1.9, 0.05)]
			else:
				sh = [_hole(0, 0.12, 2.4, 2.5, 0.05), _hole(0, 3.6, 1.6, 1.8, 0.05)]
			_clad("board", sf, 0.12, h, rise if side == 2 else 0.0, dark, sh)
			for hl in sh:
				var hw: float = hl[1] - hl[0] - 0.1
				_win((hl[0] + hl[1]) / 2, hl[2] + 0.035, hw, hl[3] - hl[2] - 0.12 - 0.05 - 0.035, "pane" if hw > 1.0 else "slim", TRIM)
			k.pop()
		_roof(Vector3(gx, 0, gcz), PI / 2, d, gw, h, rise, roof, Color("2a2c30"), 0.2, 0.12, true, dark, true)
	# entrance block: flat roof, oak cladding
	var ex0: float = xs[1] + gw / 2
	var ew := MAX_HALF_W - ex0
	var ecx := ex0 + ew / 2
	var ed := 4.0
	var ecz := FRONT - 0.2 - ed / 2
	_volume(ecx, ecz, ew, ed, 0.12, 3.1, Color("b88a5a"))
	for side: int in [0, 1]:
		var ef := _face(ecx, ecz, ew, ed, side)
		var eh := [_hole(0, 0.12, 0.95, 2.45, 0.08)] if side == 0 else [_hole(0.6, 0.8, 1.2, 1.4, 0.05)]
		_clad("fin", ef, 0.12, 3.1, 0.0, Color("b88a5a"), eh)
		if side == 0:
			_modern_door(0, 0.12, 0.95, 2.45)
			_cyl_light(0.85, 2.0)
		else:
			_win(0.6, 0.8, 1.2, 1.4, "pane", TRIM)
		k.pop()
	k.box(Vector3(ew + 0.3, 0.26, ed + 0.6), Vector3(ecx, 3.2, ecz + 0.2), Color("2a2c30"), Kit.SATIN, 0.01)
	door = Vector3(ecx, 0, FRONT + 1.0)
