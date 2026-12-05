class_name Icons
extends RefCounted
## Little icons drawn from shapes (no image files): goods, places and trucks.
## c is the center, r about half the icon's size.

const INK := Color("26324d")


static func _poly(ci: CanvasItem, pts: Array, col: Color) -> void:
	var p := PackedVector2Array(pts)
	var box := Rect2(p[0], Vector2.ZERO)
	for v in p:
		box = box.expand(v)
	if box.size.x < 0.5 or box.size.y < 0.5:
		return
	ci.draw_colored_polygon(p, col)


static func good(ci: CanvasItem, g: String, c: Vector2, r: float) -> void:
	var col := Region.good_color(g)
	match g:
		"vegetables":
			_poly(ci, [c + Vector2(-r * 0.35, -r * 0.35), c + Vector2(r * 0.35, -r * 0.35), c + Vector2(0, r * 0.95)], Color("f08a2c"))
			for a in [-0.5, 0.0, 0.5]:
				ci.draw_line(c + Vector2(0, -r * 0.35), c + Vector2(r * 0.5 * a, -r * 0.95), col, maxf(1.5, r * 0.22))
		"milk":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.42, -r * 0.3), Vector2(r * 0.84, r * 1.2)), Color("f7f9ff"))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.42, -r * 0.3), Vector2(r * 0.84, r * 1.2)), col, false, maxf(1.0, r * 0.12))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.2, -r * 0.8), Vector2(r * 0.4, r * 0.5)), col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.42, r * 0.15), Vector2(r * 0.84, r * 0.3)), col)
		"bread":
			ci.draw_circle(c + Vector2(-r * 0.35, r * 0.05), r * 0.55, col)
			ci.draw_circle(c + Vector2(r * 0.35, r * 0.05), r * 0.55, col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.35, -r * 0.5), Vector2(r * 0.7, r * 1.1)), col)
			for x in [-0.4, 0.0, 0.4]:
				ci.draw_line(c + Vector2(r * (x - 0.12), -r * 0.2), c + Vector2(r * (x + 0.12), r * 0.25), Color("f6dcb0"), maxf(1.0, r * 0.14))
		"household":
			ci.draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.6), Vector2(r * 1.6, r * 1.3)), Color("c9a479"))
			ci.draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.6), Vector2(r * 1.6, r * 0.35)), Color("b08a5e"))
			ci.draw_rect(Rect2(c - Vector2(r * 0.12, r * 0.6), Vector2(r * 0.24, r * 1.3)), col)
		"wheat":
			ci.draw_line(c + Vector2(0, r * 0.95), c + Vector2(0, -r * 0.2), Color("b08a3c"), maxf(1.0, r * 0.14))
			for i in 4:
				var y := -r * 0.85 + i * r * 0.3
				ci.draw_circle(c + Vector2(-r * 0.2, y), r * 0.19, col)
				ci.draw_circle(c + Vector2(r * 0.2, y), r * 0.19, col)
		"materials":
			for i in 3:
				ci.draw_rect(Rect2(c + Vector2(-r * 0.85 + (i % 2) * r * 0.1, r * 0.35 - i * r * 0.42), Vector2(r * 1.6, r * 0.36)), Color("c06a52") if i != 1 else Color("d9a066"))
				ci.draw_rect(Rect2(c + Vector2(-r * 0.85 + (i % 2) * r * 0.1, r * 0.35 - i * r * 0.42), Vector2(r * 1.6, r * 0.36)), Color("8a4a3a"), false, maxf(1.0, r * 0.08))
		"pellets":
			for p in [Vector2(-0.45, 0.4), Vector2(0.05, 0.45), Vector2(0.5, 0.38), Vector2(-0.2, 0.0), Vector2(0.3, 0.0), Vector2(0.05, -0.4)]:
				ci.draw_circle(c + p * r, r * 0.3, col)
		"chlorine":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.4), Vector2(r * 1.1, r * 1.3)), Color("eaf6f8"))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.4), Vector2(r * 1.1, r * 1.3)), col, false, maxf(1.0, r * 0.14))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.15, -r * 0.8), Vector2(r * 0.3, r * 0.4)), col)
			ci.draw_circle(c + Vector2(0, r * 0.25), r * 0.25, col)
		"biomass":
			_poly(ci, [c + Vector2(-r * 0.9, r * 0.8), c + Vector2(r * 0.9, r * 0.8), c + Vector2(r * 0.3, -r * 0.3), c + Vector2(-r * 0.4, -r * 0.2)], col)
			ci.draw_circle(c + Vector2(r * 0.1, -r * 0.45), r * 0.3, Color("6cae45"))
		_:
			ci.draw_circle(c, r * 0.7, col)


static func place(ci: CanvasItem, type: String, c: Vector2, r: float) -> void:
	var w := Color.WHITE
	match type:
		"home":
			_poly(ci, [c + Vector2(-r * 0.75, -r * 0.05), c + Vector2(0, -r * 0.75), c + Vector2(r * 0.75, -r * 0.05)], w)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.1), Vector2(r * 1.1, r * 0.8)), w)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.15, r * 0.25), Vector2(r * 0.3, r * 0.45)), Color("e2645a"))
		"town":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.75, -r * 0.2), Vector2(r * 0.45, r * 0.9)), w)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.22, -r * 0.7), Vector2(r * 0.45, r * 1.4)), w)
			ci.draw_rect(Rect2(c + Vector2(r * 0.3, -r * 0.4), Vector2(r * 0.45, r * 1.1)), w)
		"port":
			_poly(ci, [c + Vector2(-r * 0.85, r * 0.15), c + Vector2(r * 0.85, r * 0.15), c + Vector2(r * 0.55, r * 0.7), c + Vector2(-r * 0.55, r * 0.7)], w)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.5, -r * 0.3), Vector2(r * 0.45, r * 0.45)), w)
			ci.draw_rect(Rect2(c + Vector2(0.05 * r, -r * 0.45), Vector2(r * 0.45, r * 0.6)), w)
			ci.draw_line(c + Vector2(r * 0.6, r * 0.15), c + Vector2(r * 0.6, -r * 0.8), w, maxf(1.0, r * 0.12))
		"industry":
			_poly(ci, [c + Vector2(-r * 0.8, r * 0.7), c + Vector2(-r * 0.8, -r * 0.05), c + Vector2(-r * 0.4, -r * 0.35), c + Vector2(-r * 0.4, -r * 0.05),
				c + Vector2(0, -r * 0.35), c + Vector2(0, -r * 0.05), c + Vector2(r * 0.8, -r * 0.05), c + Vector2(r * 0.8, r * 0.7)], w)
			ci.draw_rect(Rect2(c + Vector2(r * 0.35, -r * 0.85), Vector2(r * 0.25, r * 0.8)), w)
		"mine":
			_poly(ci, [c + Vector2(-r * 0.85, r * 0.7), c + Vector2(-r * 0.1, -r * 0.75), c + Vector2(r * 0.85, r * 0.7)], w)
			ci.draw_circle(c + Vector2(0, r * 0.55), r * 0.3, Color("3a3f4e"))
		"farm":
			_poly(ci, [c + Vector2(-r * 0.7, -r * 0.05), c + Vector2(-r * 0.35, -r * 0.6), c + Vector2(r * 0.35, -r * 0.6), c + Vector2(r * 0.7, -r * 0.05)], w)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.7, -r * 0.1), Vector2(r * 1.4, r * 0.8)), w)
			ci.draw_line(c + Vector2(-r * 0.25, r * 0.1), c + Vector2(r * 0.25, r * 0.6), Color("c9a050"), maxf(1.0, r * 0.12))
			ci.draw_line(c + Vector2(r * 0.25, r * 0.1), c + Vector2(-r * 0.25, r * 0.6), Color("c9a050"), maxf(1.0, r * 0.12))
		"dairy":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.75, -r * 0.1), Vector2(r * 0.9, r * 0.8)), w)
			_poly(ci, [c + Vector2(-r * 0.8, -r * 0.1), c + Vector2(-r * 0.3, -r * 0.55), c + Vector2(r * 0.2, -r * 0.1)], w)
			ci.draw_rect(Rect2(c + Vector2(r * 0.3, -r * 0.7), Vector2(r * 0.4, r * 1.4)), w)
			ci.draw_circle(c + Vector2(r * 0.5, -r * 0.7), r * 0.2, w)
		_:
			ci.draw_circle(c, r * 0.5, w)


const PLACE_COLOR := {"home": Color("e2645a"), "town": Color("4f86d6"), "port": Color("3a8fb0"), "industry": Color("7a7f90"),
	"mine": Color("6b5a4e"), "farm": Color("c9a050"), "dairy": Color("6cae45")}


static func place_badge(ci: CanvasItem, type: String, c: Vector2, r: float, ring := Color(0, 0, 0, 0)) -> void:
	ci.draw_circle(c + Vector2(0, r * 0.12), r * 1.04, Color(0.1, 0.15, 0.3, 0.25))
	ci.draw_circle(c, r, PLACE_COLOR.get(type, Color("8890a0")))
	if ring.a > 0.0:
		ci.draw_arc(c, r + 3.0, 0, TAU, 40, ring, 3.0, true)
	ci.draw_arc(c, r, 0, TAU, 40, Color.WHITE, maxf(1.5, r * 0.1), true)
	place(ci, type, c, r * 0.62)


## A truck seen from the side, pointing right (or left if flip). body colours the cargo box.
static func truck(ci: CanvasItem, c: Vector2, r: float, body: Color, flip := false) -> void:
	var s := -1.0 if flip else 1.0
	ci.draw_rect(Rect2(c + Vector2(-r * 0.95 if not flip else r * 0.95 - r * 1.25, -r * 0.6), Vector2(r * 1.25, r * 0.85)), body)
	var cab_x := r * 0.35 * s
	ci.draw_rect(Rect2(c + Vector2(cab_x if not flip else cab_x - r * 0.6, -r * 0.3), Vector2(r * 0.6, r * 0.55)), Color("f7f7fa"))
	ci.draw_rect(Rect2(c + Vector2((r * 0.62) * s - (0.0 if not flip else r * 0.25), -r * 0.22), Vector2(r * 0.25, r * 0.2)), Color("2a3450"))
	for x in [-0.6, 0.55]:
		ci.draw_circle(c + Vector2(r * x * s, r * 0.32), r * 0.22, Color("2b2b33"))


static func arrow_trend(ci: CanvasItem, c: Vector2, r: float, trend: float, good_when_up: bool) -> void:
	if trend == 0.0:
		ci.draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), UITheme.MUTED, 2.0)
		return
	var up := trend > 0.0
	var col := UITheme.GOOD if up == good_when_up else UITheme.BAD
	var d := -1.0 if up else 1.0
	_poly(ci, [c + Vector2(-r, -d * r * 0.6), c + Vector2(r, -d * r * 0.6), c + Vector2(0, d * r * 0.8)], col)
