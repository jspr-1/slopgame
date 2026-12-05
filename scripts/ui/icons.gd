class_name Icons
extends RefCounted
## Every icon in the game, drawn from primitives so the UI needs no words. Icons.draw(ci, name, centre,
## half-size, colour) on any CanvasItem in its _draw. Shapes are fat and round to match the cartoon hall.

const INK := Color(0.17, 0.18, 0.17)
const GOOD := Color(0.36, 0.62, 0.38)
const BAD := Color(0.84, 0.33, 0.28)
const GOLD := Color(0.95, 0.74, 0.25)
const PAPER := Color(0.98, 0.96, 0.9)
const SKY := Color(0.42, 0.62, 0.84)


static func _p(c: Vector2, s: float, x: float, y: float) -> Vector2:
	return c + Vector2(x, y) * s


static func _poly(ci: CanvasItem, c: Vector2, s: float, pts: Array, col: Color) -> void:
	var pv := PackedVector2Array()
	for p in pts:
		pv.append(c + Vector2(p[0], p[1]) * s)
	ci.draw_colored_polygon(pv, col)


static func _line(ci: CanvasItem, c: Vector2, s: float, pts: Array, col: Color, w: float) -> void:
	var pv := PackedVector2Array()
	for p in pts:
		pv.append(c + Vector2(p[0], p[1]) * s)
	ci.draw_polyline(pv, col, maxf(1.5, w * s), true)


static func _rrect(ci: CanvasItem, r: Rect2, rad: float, col: Color) -> void:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	ci.draw_rect(Rect2(r.position + Vector2(rad, 0), r.size - Vector2(rad * 2, 0)), col)
	ci.draw_rect(Rect2(r.position + Vector2(0, rad), r.size - Vector2(0, rad * 2)), col)
	for k in [r.position + Vector2(rad, rad), r.position + Vector2(r.size.x - rad, rad),
			r.position + Vector2(rad, r.size.y - rad), r.position + r.size - Vector2(rad, rad)]:
		ci.draw_circle(k, rad, col)


static func _box(ci: CanvasItem, c: Vector2, s: float, x0: float, y0: float, x1: float, y1: float, col: Color, rad := 0.12) -> void:
	_rrect(ci, Rect2(c + Vector2(x0, y0) * s, Vector2(x1 - x0, y1 - y0) * s), rad * s, col)


static func _arc(ci: CanvasItem, c: Vector2, s: float, x: float, y: float, r: float, a0: float, a1: float, col: Color, w: float) -> void:
	ci.draw_arc(c + Vector2(x, y) * s, r * s, a0, a1, 24, col, maxf(1.5, w * s), true)


static func _dot(ci: CanvasItem, c: Vector2, s: float, x: float, y: float, r: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(x, y) * s, r * s, col)


## Arrow up (+1), down (-1) or a flat dash (0).
static func arrow(ci: CanvasItem, c: Vector2, s: float, dir: int, good_when_up := true) -> void:
	if dir == 0:
		_box(ci, c, s, -0.6, -0.14, 0.6, 0.14, Color(0.55, 0.55, 0.52), 0.14)
		return
	var good := (dir > 0) == good_when_up
	var col := GOOD if good else BAD
	var f := -1.0 if dir > 0 else 1.0
	_poly(ci, c, s, [[0, 0.9 * f], [-0.75, 0.0], [-0.3, 0.0], [-0.3, -0.85 * f], [0.3, -0.85 * f], [0.3, 0.0], [0.75, 0.0]], col)


static func face(ci: CanvasItem, c: Vector2, s: float, warmth: int) -> void:
	var cols := [BAD, Color(0.93, 0.56, 0.3), Color(0.85, 0.8, 0.55), Color(0.6, 0.78, 0.45), GOOD]
	_dot(ci, c, s, 0, 0, 0.92, cols[clampi(warmth, 0, 4)])
	_dot(ci, c, s, -0.32, -0.22, 0.11, INK)
	_dot(ci, c, s, 0.32, -0.22, 0.11, INK)
	var bend: float = [-0.5, -0.25, 0.0, 0.25, 0.5][clampi(warmth, 0, 4)]
	var pts := []
	for k in 9:
		var t := -1.0 + k / 4.0
		pts.append([t * 0.42, 0.32 + bend * (1.0 - t * t) * 0.55])
	_line(ci, c, s, pts, INK, 0.11)
	if warmth == 0:
		_line(ci, c, s, [[-0.5, -0.5], [-0.18, -0.36]], INK, 0.1)
		_line(ci, c, s, [[0.5, -0.5], [0.18, -0.36]], INK, 0.1)


static func draw(ci: CanvasItem, name: String, c: Vector2, s: float, col := INK) -> void:
	match name:
		"coin", "budget":
			_dot(ci, c, s, 0, 0, 0.85, GOLD)
			_arc(ci, c, s, 0, 0, 0.62, 0, TAU, GOLD.darkened(0.25), 0.1)
			_box(ci, c, s, -0.1, -0.42, 0.1, 0.42, GOLD.darkened(0.3), 0.08)
		"budget_down":
			draw(ci, "coin", c + Vector2(-0.25, 0) * s, s * 0.8)
			arrow(ci, c + Vector2(0.62, 0.2) * s, s * 0.45, -1)
		"tax":
			_dot(ci, c, s, 0, 0, 0.85, GOLD)
			_line(ci, c, s, [[-0.38, 0.42], [0.38, -0.42]], INK, 0.13)
			_dot(ci, c, s, -0.3, -0.28, 0.15, INK)
			_dot(ci, c, s, 0.3, 0.28, 0.15, INK)
		"subsidy":
			_dot(ci, c, s, -0.1, 0.08, 0.75, GOLD)
			_box(ci, c, s, 0.3, -0.85, 0.5, -0.15, GOOD, 0.08)
			_box(ci, c, s, 0.05, -0.6, 0.75, -0.4, GOOD, 0.08)
			_arc(ci, c, s, -0.1, 0.08, 0.5, 0, TAU, GOLD.darkened(0.25), 0.09)
		"permit":
			_box(ci, c, s, -0.62, -0.85, 0.62, 0.85, PAPER, 0.12)
			_box(ci, c, s, -0.42, -0.55, 0.42, -0.42, Color(0.7, 0.68, 0.62), 0.05)
			_box(ci, c, s, -0.42, -0.25, 0.25, -0.12, Color(0.7, 0.68, 0.62), 0.05)
			_dot(ci, c, s, 0.2, 0.42, 0.3, BAD)
			_line(ci, c, s, [[0.05, 0.42], [0.17, 0.54], [0.36, 0.3]], PAPER, 0.08)
		"service", "service_up", "service_down":
			# broom
			_line(ci, c, s, [[0.55, -0.85], [-0.05, 0.2]], Color(0.6, 0.42, 0.26), 0.14)
			_poly(ci, c, s, [[-0.3, 0.05], [0.18, 0.32], [-0.18, 0.92], [-0.82, 0.55]], GOLD.darkened(0.1))
			if name == "service_up":
				arrow(ci, c + Vector2(0.62, 0.45) * s, s * 0.38, 1)
			elif name == "service_down":
				arrow(ci, c + Vector2(0.62, 0.45) * s, s * 0.38, -1)
		"promise":
			_arc(ci, c, s, -0.28, 0, 0.42, 0, TAU, SKY, 0.2)
			_arc(ci, c, s, 0.28, 0, 0.42, 0, TAU, SKY.darkened(0.2), 0.2)
		"broken":
			_arc(ci, c, s, -0.42, 0, 0.36, 0.6, TAU - 0.6, BAD, 0.2)
			_arc(ci, c, s, 0.42, 0, 0.36, PI + 0.6, PI + TAU - 0.6, BAD, 0.2)
		"jobs", "person", "jobs_up", "jobs_down":
			_dot(ci, c, s, 0, -0.45, 0.32, col)
			_poly(ci, c, s, [[-0.62, 0.9], [-0.5, 0.15], [-0.2, -0.05], [0.2, -0.05], [0.5, 0.15], [0.62, 0.9]], col)
			if name == "jobs":
				_poly(ci, c, s, [[-0.42, -0.55], [-0.32, -0.88], [0.32, -0.88], [0.42, -0.55]], GOLD)
				_box(ci, c, s, -0.52, -0.6, 0.52, -0.5, GOLD.darkened(0.15), 0.04)
			if name == "jobs_up":
				arrow(ci, c + Vector2(0.65, -0.2) * s, s * 0.4, 1)
			elif name == "jobs_down":
				arrow(ci, c + Vector2(0.65, -0.2) * s, s * 0.4, -1)
		"statement", "megaphone", "megaphone_up":
			var mc := BAD if name == "megaphone" else (GOOD if name == "megaphone_up" else SKY)
			_poly(ci, c, s, [[-0.75, -0.22], [0.45, -0.75], [0.45, 0.75], [-0.75, 0.22]], mc)
			_box(ci, c, s, -0.9, -0.28, -0.6, 0.28, mc.darkened(0.25), 0.08)
			_box(ci, c, s, -0.55, 0.2, -0.3, 0.75, mc.darkened(0.25), 0.08)
			_arc(ci, c, s, 0.5, 0, 0.32, -0.9, 0.9, mc, 0.1)
		"restraint":
			_dot(ci, c, s, 0, 0, 0.86, BAD)
			_box(ci, c, s, -0.32, -0.05, 0.32, 0.45, PAPER, 0.15)
			for k in 4:
				_box(ci, c, s, -0.3 + k * 0.165, -0.55, -0.18 + k * 0.165, 0.05, PAPER, 0.06)
		"industry", "factory_down", "factory_up":
			_poly(ci, c, s, [[-0.9, 0.85], [-0.9, -0.1], [-0.4, -0.4], [-0.4, -0.1], [0.1, -0.4], [0.1, -0.1], [0.5, -0.4], [0.5, 0.85]], Color(0.66, 0.42, 0.33))
			_box(ci, c, s, 0.55, -0.9, 0.82, 0.85, Color(0.55, 0.36, 0.3), 0.06)
			_box(ci, c, s, -0.7, 0.3, -0.45, 0.6, GOLD, 0.04)
			_box(ci, c, s, -0.2, 0.3, 0.05, 0.6, GOLD, 0.04)
			if name == "factory_down":
				arrow(ci, c + Vector2(0.4, -0.55) * s, s * 0.4, -1)
			elif name == "factory_up":
				arrow(ci, c + Vector2(0.4, -0.55) * s, s * 0.4, 1)
			else:
				_dot(ci, c, s, 0.72, -1.0, 0.14, Color(0.8, 0.8, 0.8))
		"retail", "shop_down":
			_box(ci, c, s, -0.78, -0.2, 0.78, 0.85, Color(0.95, 0.9, 0.8), 0.06)
			for k in 4:
				var cc := BAD if k % 2 == 0 else PAPER
				_poly(ci, c, s, [[-0.9 + k * 0.45, -0.75], [-0.45 + k * 0.45, -0.75], [-0.45 + k * 0.45, -0.2], [-0.9 + k * 0.45, -0.2]], cc)
			for k in 4:
				_dot(ci, c, s, -0.675 + k * 0.45, -0.2, 0.225, BAD if k % 2 == 0 else PAPER)
			_box(ci, c, s, -0.22, 0.25, 0.22, 0.85, Color(0.45, 0.6, 0.47), 0.05)
			if name == "shop_down":
				arrow(ci, c + Vector2(0.6, 0.4) * s, s * 0.4, -1)
		"construction":
			_box(ci, c, s, -0.5, -0.8, -0.3, 0.85, GOLD.darkened(0.1), 0.04)
			_box(ci, c, s, -0.9, -0.85, 0.85, -0.65, GOLD.darkened(0.1), 0.05)
			_line(ci, c, s, [[0.6, -0.65], [0.6, 0.1]], INK, 0.05)
			_box(ci, c, s, 0.42, 0.1, 0.78, 0.38, Color(0.5, 0.55, 0.6), 0.04)
			_box(ci, c, s, -0.9, 0.7, 0.9, 0.9, INK, 0.05)
		"prices", "price_up", "price_down":
			_poly(ci, c, s, [[-0.85, -0.15], [-0.15, -0.85], [0.8, -0.85], [0.8, 0.1], [0.1, 0.8]], Color(0.95, 0.75, 0.55))
			_dot(ci, c, s, 0.45, -0.5, 0.13, INK)
			if name == "price_up":
				arrow(ci, c + Vector2(-0.4, 0.45) * s, s * 0.42, 1, false)
			elif name == "price_down":
				arrow(ci, c + Vector2(-0.4, 0.45) * s, s * 0.42, -1, false)
		"approval", "star":
			var pts := []
			for k in 10:
				var a := -PI / 2 + k * TAU / 10.0
				var r := 0.92 if k % 2 == 0 else 0.4
				pts.append([cos(a) * r, sin(a) * r + 0.06])
			_poly(ci, c, s, pts, GOLD)
		"election", "ballot":
			_box(ci, c, s, -0.8, -0.1, 0.8, 0.9, SKY, 0.12)
			_box(ci, c, s, -0.45, -0.2, 0.45, -0.05, INK, 0.04)
			_poly(ci, c, s, [[-0.35, -0.12], [-0.3, -0.9], [0.4, -0.85], [0.35, -0.12]], PAPER)
			_line(ci, c, s, [[-0.15, -0.5], [0.0, -0.35], [0.22, -0.68]], GOOD, 0.09)
		"promises":
			draw(ci, "promise", c, s)
		"clock":
			_dot(ci, c, s, 0, 0, 0.88, PAPER)
			_arc(ci, c, s, 0, 0, 0.84, 0, TAU, col, 0.1)
			_line(ci, c, s, [[0, 0], [0, -0.55]], col, 0.11)
			_line(ci, c, s, [[0, 0], [0.38, 0.12]], col, 0.11)
		"paper":
			_box(ci, c, s, -0.85, -0.7, 0.85, 0.75, PAPER, 0.08)
			_box(ci, c, s, -0.7, -0.55, 0.7, -0.3, INK, 0.04)
			_box(ci, c, s, -0.7, -0.15, -0.05, 0.4, Color(0.6, 0.7, 0.8), 0.04)
			for k in 3:
				_box(ci, c, s, 0.08, -0.12 + k * 0.2, 0.7, -0.04 + k * 0.2, Color(0.6, 0.6, 0.58), 0.03)
			_box(ci, c, s, -0.7, 0.5, 0.7, 0.58, Color(0.6, 0.6, 0.58), 0.03)
		"briefing", "notes":
			_box(ci, c, s, -0.85, -0.6, 0.85, 0.8, Color(0.55, 0.68, 0.52), 0.1)
			_box(ci, c, s, -0.85, -0.78, -0.15, -0.5, Color(0.55, 0.68, 0.52), 0.08)
			_box(ci, c, s, -0.7, -0.42, 0.75, 0.68, PAPER, 0.06)
			arrow(ci, c + Vector2(-0.3, 0.12) * s, s * 0.3, 1)
			arrow(ci, c + Vector2(0.3, 0.12) * s, s * 0.3, -1)
		"diary", "calendar":
			_box(ci, c, s, -0.8, -0.65, 0.8, 0.85, PAPER, 0.12)
			_box(ci, c, s, -0.8, -0.65, 0.8, -0.25, BAD, 0.1)
			_box(ci, c, s, -0.5, -0.9, -0.35, -0.5, INK, 0.05)
			_box(ci, c, s, 0.35, -0.9, 0.5, -0.5, INK, 0.05)
			for k in 3:
				_dot(ci, c, s, -0.45 + k * 0.45, 0.1, 0.1, col)
				_dot(ci, c, s, -0.45 + k * 0.45, 0.5, 0.1, col)
		"phone":
			_poly(ci, c, s, [[-0.85, -0.35], [-0.55, -0.7], [-0.25, -0.4], [-0.45, -0.1], [0.1, 0.45], [0.4, 0.25], [0.7, 0.55], [0.35, 0.85], [-0.2, 0.6], [-0.65, 0.15]], col)
		"decree":
			_box(ci, c, s, -0.65, -0.85, 0.65, 0.75, PAPER, 0.1)
			for k in 3:
				_box(ci, c, s, -0.45, -0.6 + k * 0.25, 0.45, -0.5 + k * 0.25, Color(0.65, 0.63, 0.58), 0.03)
			_dot(ci, c, s, 0.3, 0.5, 0.33, BAD)
			_poly(ci, c, s, [[0.12, 0.7], [0.05, 1.0], [0.25, 0.85]], BAD)
			_poly(ci, c, s, [[0.48, 0.7], [0.55, 1.0], [0.35, 0.85]], BAD)
		"stamp", "sign":
			_box(ci, c, s, -0.7, 0.45, 0.7, 0.8, BAD, 0.08)
			_box(ci, c, s, -0.18, -0.4, 0.18, 0.45, Color(0.6, 0.42, 0.26), 0.05)
			_dot(ci, c, s, 0, -0.55, 0.32, Color(0.6, 0.42, 0.26))
		"handshake", "deal":
			_poly(ci, c, s, [[-0.95, -0.1], [-0.45, -0.45], [0.1, -0.2], [0.4, 0.15], [0.2, 0.4], [-0.5, 0.25]], Color(0.93, 0.74, 0.58))
			_poly(ci, c, s, [[0.95, -0.1], [0.45, -0.45], [-0.15, -0.35], [-0.3, -0.1], [0.0, 0.05], [0.25, 0.5], [0.6, 0.3]], Color(0.8, 0.58, 0.42))
			_box(ci, c, s, -1.0, -0.3, -0.75, 0.25, SKY, 0.05)
			_box(ci, c, s, 0.75, -0.3, 1.0, 0.25, Color(0.66, 0.42, 0.33), 0.05)
		"check", "accept":
			_line(ci, c, s, [[-0.7, 0.05], [-0.22, 0.55], [0.75, -0.55]], GOOD if col == INK else col, 0.26)
		"cross", "refuse", "decline":
			_line(ci, c, s, [[-0.6, -0.6], [0.6, 0.6]], BAD if col == INK else col, 0.24)
			_line(ci, c, s, [[0.6, -0.6], [-0.6, 0.6]], BAD if col == INK else col, 0.24)
		"counter":
			_line(ci, c, s, [[-0.8, -0.3], [0.6, -0.3]], col, 0.16)
			_poly(ci, c, s, [[0.9, -0.3], [0.45, -0.65], [0.45, 0.05]], col)
			_line(ci, c, s, [[0.8, 0.35], [-0.6, 0.35]], col, 0.16)
			_poly(ci, c, s, [[-0.9, 0.35], [-0.45, 0.0], [-0.45, 0.7]], col)
		"door", "exit", "leave":
			_box(ci, c, s, -0.55, -0.9, 0.55, 0.9, Color(0.6, 0.42, 0.26), 0.1)
			_box(ci, c, s, -0.38, -0.72, 0.38, 0.9, Color(0.75, 0.56, 0.38), 0.06)
			_dot(ci, c, s, 0.22, 0.1, 0.09, GOLD)
		"moon", "home":
			_dot(ci, c, s, 0, 0, 0.8, Color(0.97, 0.92, 0.72))
			_dot(ci, c, s, 0.38, -0.3, 0.65, Color(0.24, 0.27, 0.36) if col == INK else col)
		"wait", "ff":
			_poly(ci, c, s, [[-0.85, -0.6], [0.0, 0.0], [-0.85, 0.6]], col)
			_poly(ci, c, s, [[0.0, -0.6], [0.85, 0.0], [0.0, 0.6]], col)
		"play":
			_poly(ci, c, s, [[-0.55, -0.8], [0.8, 0.0], [-0.55, 0.8]], col)
		"continue":
			_arc(ci, c, s, 0, 0, 0.62, -PI * 0.2, PI * 1.45, col, 0.2)
			_poly(ci, c, s, [[0.62, -0.85], [0.95, -0.25], [0.3, -0.3]], col)
		"walk":
			_dot(ci, c, s, 0.1, -0.7, 0.2, col)
			_line(ci, c, s, [[0.05, -0.45], [-0.1, 0.15], [-0.5, 0.85]], col, 0.16)
			_line(ci, c, s, [[-0.1, 0.15], [0.35, 0.45], [0.3, 0.88]], col, 0.16)
			_line(ci, c, s, [[-0.45, -0.1], [0.0, -0.35], [0.45, -0.05]], col, 0.14)
		"cafe":
			var mug := Color(0.79, 0.47, 0.25)
			_box(ci, c, s, -0.7, -0.35, 0.4, 0.6, mug, 0.18)
			_arc(ci, c, s, 0.45, 0.1, 0.25, -PI / 2, PI / 2, mug, 0.12)
			_box(ci, c, s, -0.9, 0.65, 0.65, 0.8, mug.darkened(0.3), 0.06)
			_line(ci, c, s, [[-0.35, -0.55], [-0.25, -0.75], [-0.35, -0.95]], Color(0.7, 0.7, 0.7), 0.07)
			_line(ci, c, s, [[0.0, -0.55], [0.1, -0.75], [0.0, -0.95]], Color(0.7, 0.7, 0.7), 0.07)
		"office", "visit":
			_box(ci, c, s, -0.9, -0.05, 0.9, 0.2, Color(0.75, 0.56, 0.38), 0.06)
			_box(ci, c, s, -0.75, 0.2, -0.6, 0.85, Color(0.6, 0.42, 0.26), 0.04)
			_box(ci, c, s, 0.6, 0.2, 0.75, 0.85, Color(0.6, 0.42, 0.26), 0.04)
			_dot(ci, c, s, 0.0, -0.55, 0.28, col)
			_box(ci, c, s, -0.35, -0.3, 0.35, -0.05, col, 0.12)
		"commissioner":
			draw(ci, "coin", c + Vector2(0.45, 0.4) * s, s * 0.45)
			draw(ci, "office", c + Vector2(-0.15, -0.1) * s, s * 0.8, col)
		"offsite":
			draw(ci, "cafe", c, s, col)
		"review":
			draw(ci, "star", c, s * 0.9)
		"lock":
			_arc(ci, c, s, 0, -0.25, 0.4, PI, TAU, col, 0.16)
			_box(ci, c, s, -0.62, -0.25, 0.62, 0.85, col, 0.12)
			_dot(ci, c, s, 0, 0.25, 0.12, PAPER)
		"hall":
			_poly(ci, c, s, [[-0.95, -0.35], [0.0, -0.9], [0.95, -0.35]], Color(0.95, 0.86, 0.68))
			for k in 4:
				_box(ci, c, s, -0.78 + k * 0.45, -0.25, -0.6 + k * 0.45, 0.65, Color(0.95, 0.86, 0.68), 0.04)
			_box(ci, c, s, -0.95, 0.7, 0.95, 0.88, Color(0.95, 0.86, 0.68), 0.04)
		"truck":
			_box(ci, c, s, -0.95, -0.55, 0.3, 0.45, PAPER, 0.08)
			_box(ci, c, s, 0.35, -0.2, 0.95, 0.45, SKY, 0.1)
			_dot(ci, c, s, -0.55, 0.55, 0.22, INK)
			_dot(ci, c, s, 0.6, 0.55, 0.22, INK)
		"arrow_r":
			_poly(ci, c, s, [[0.9, 0], [0.1, -0.7], [0.1, -0.3], [-0.85, -0.3], [-0.85, 0.3], [0.1, 0.3], [0.1, 0.7]], col)
		"key_e":
			_box(ci, c, s, -0.85, -0.85, 0.85, 0.85, PAPER, 0.2)
		"debug":
			_arc(ci, c, s, 0, 0, 0.55, 0, TAU, col, 0.22)
			for k in 8:
				var a := k * TAU / 8.0
				_box(ci, c + Vector2(cos(a), sin(a)) * 0.72 * s, s, -0.12, -0.12, 0.12, 0.12, col, 0.04)
		_:
			_dot(ci, c, s, 0, 0, 0.5, col)


## The colour badge for an actor: a disc in their colour with their role icon.
static func actor_badge(ci: CanvasItem, actor: Dictionary, c: Vector2, s: float) -> void:
	var col := Color(str(actor.get("color", "#888888")))
	ci.draw_circle(c, s, col)
	ci.draw_arc(c, s, 0, TAU, 32, col.darkened(0.3), maxf(2.0, s * 0.08), true)
	var icon := {"finance": "coin", "industry": "industry", "retail": "retail", "assistant": "notes", "press": "paper"}.get(actor.get("role", ""), "person") as String
	draw(ci, icon, c, s * 0.55, PAPER)
