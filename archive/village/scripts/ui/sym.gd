class_name Sym
extends RefCounted
## Small symbols drawn from shapes, so panels can use pictures instead of words.
## Goods ("bread", "milk", ...) and "util:water" style ids work too.

const INK := Color("26324d")
const GOODS := ["vegetables", "milk", "bread", "household", "wheat", "pellets", "chlorine", "biomass", "materials"]
const BIZ_ICON := {"store": "cart", "warehouse": "crate", "farm": "wheat", "bakery": "bread", "greenhouse": "vegetables",
	"hub": "truck", "office": "house", "school": "cap", "construction": "crane", "waterworks": "util:water", "power_plant": "util:power", "gasworks": "util:gas",
	"datacenter": "util:internet", "exchange": "util:phone"}


static func color_of(id: String) -> Color:
	if id.begins_with("util:"):
		return Infra.UTIL_COLOR.get(id.substr(5), INK)
	return {"coin": Color("d9a52b"), "smile": Color("3f9e6e"), "frown": Color("d9534f"), "warn": Color("e89a3c"),
		"check": Color("3f9e6e"), "star": Color("e8b923"), "bolt": Color("f2b632"), "drop": Color("4fa3e0"),
		"heart": Color("e2645a"), "sun": Color("f2b632"), "cap": Color("2e3450"), "leaf": Color("5fa04e"), "vote": Color("4f7fc4"), "megaphone": Color("e2645a"), "fist": Color("d9534f"), "down": Color("d9534f"), "up": Color("3f9e6e")}.get(id, INK)


static func _p(ci: CanvasItem, pts: Array, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), col)


static func draw(ci: CanvasItem, id: String, c: Vector2, r: float, col := Color(0, 0, 0, 0)) -> void:
	if col.a == 0.0:
		col = color_of(id)
	var w := maxf(1.5, r * 0.16)
	if id in GOODS:
		Icons.good(ci, id, c, r)
		return
	if BIZ_ICON.has(id):
		draw(ci, BIZ_ICON[id], c, r)
		return
	if id.begins_with("util:"):
		_util(ci, id.substr(5), c, r, col)
		return
	match id:
		"coin":
			ci.draw_circle(c, r * 0.85, col)
			ci.draw_arc(c, r * 0.62, 0, TAU, 24, col.lightened(0.35), w * 0.7, true)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.1, -r * 0.4), Vector2(r * 0.2, r * 0.8)), col.lightened(0.45))
		"people":
			for dx in [-0.42, 0.42]:
				ci.draw_circle(c + Vector2(r * dx, -r * 0.35), r * 0.26, col)
				_p(ci, [c + Vector2(r * (dx - 0.4), r * 0.8), c + Vector2(r * (dx - 0.32), r * 0.05), c + Vector2(r * (dx + 0.32), r * 0.05), c + Vector2(r * (dx + 0.4), r * 0.8)], col)
		"person":
			ci.draw_circle(c + Vector2(0, -r * 0.4), r * 0.32, col)
			_p(ci, [c + Vector2(-r * 0.55, r * 0.85), c + Vector2(-r * 0.42, r * 0.02), c + Vector2(r * 0.42, r * 0.02), c + Vector2(r * 0.55, r * 0.85)], col)
		"smile", "frown", "meh":
			ci.draw_circle(c, r * 0.85, col)
			ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.2), r * 0.11, Color.WHITE)
			ci.draw_circle(c + Vector2(r * 0.3, -r * 0.2), r * 0.11, Color.WHITE)
			if id == "smile":
				ci.draw_arc(c + Vector2(0, r * 0.05), r * 0.42, 0.35, PI - 0.35, 12, Color.WHITE, w, true)
			elif id == "frown":
				ci.draw_arc(c + Vector2(0, r * 0.62), r * 0.38, PI + 0.5, TAU - 0.5, 12, Color.WHITE, w, true)
			else:
				ci.draw_line(c + Vector2(-r * 0.3, r * 0.35), c + Vector2(r * 0.3, r * 0.35), Color.WHITE, w)
		"bolt":
			_p(ci, [c + Vector2(r * 0.15, -r * 0.95), c + Vector2(-r * 0.55, r * 0.12), c + Vector2(-r * 0.05, r * 0.12), c + Vector2(-r * 0.2, r * 0.95), c + Vector2(r * 0.55, -r * 0.15), c + Vector2(r * 0.05, -r * 0.15)], col)
		"drop":
			ci.draw_circle(c + Vector2(0, r * 0.25), r * 0.55, col)
			_p(ci, [c + Vector2(0, -r * 0.95), c + Vector2(-r * 0.5, r * 0.1), c + Vector2(r * 0.5, r * 0.1)], col)
		"wifi":
			for i in 3:
				ci.draw_arc(c + Vector2(0, r * 0.6), r * (0.35 + i * 0.32), -PI * 0.8, -PI * 0.2, 12, col, w, true)
			ci.draw_circle(c + Vector2(0, r * 0.6), r * 0.13, col)
		"house":
			_p(ci, [c + Vector2(-r * 0.9, -r * 0.05), c + Vector2(0, -r * 0.85), c + Vector2(r * 0.9, -r * 0.05)], Color("e2645a"))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.65, -r * 0.1), Vector2(r * 1.3, r * 0.95)), col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.15, r * 0.35), Vector2(r * 0.3, r * 0.5)), Color.WHITE)
		"truck":
			Icons.truck(ci, c, r, Color("4f86d6") if col == INK else col)
		"v_van", "v_box", "v_curtain", "v_semi":
			_vehicle(ci, id.substr(2), c, r, col)
		"cart":
			ci.draw_line(c + Vector2(-r * 0.95, -r * 0.6), c + Vector2(-r * 0.6, -r * 0.6), col, w)
			_p(ci, [c + Vector2(-r * 0.6, -r * 0.45), c + Vector2(r * 0.9, -r * 0.45), c + Vector2(r * 0.65, r * 0.3), c + Vector2(-r * 0.4, r * 0.3)], col)
			ci.draw_circle(c + Vector2(-r * 0.3, r * 0.65), r * 0.17, col)
			ci.draw_circle(c + Vector2(r * 0.5, r * 0.65), r * 0.17, col)
		"tag":
			_p(ci, [c + Vector2(-r * 0.9, -r * 0.25), c + Vector2(-r * 0.4, -r * 0.75), c + Vector2(r * 0.9, -r * 0.75), c + Vector2(r * 0.9, r * 0.75), c + Vector2(-r * 0.4, r * 0.75), c + Vector2(-r * 0.9, r * 0.25)], col)
			ci.draw_circle(c + Vector2(-r * 0.45, 0), r * 0.15, Color.WHITE)
		"star":
			var pts := []
			for i in 10:
				var a := -PI / 2 + i * PI / 5
				pts.append(c + Vector2(cos(a), sin(a)) * r * (0.95 if i % 2 == 0 else 0.42))
			_p(ci, pts, col)
		"check":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, 0), c + Vector2(-r * 0.2, r * 0.5), c + Vector2(r * 0.75, -r * 0.55)]), col, w * 1.6, true)
		"cross":
			ci.draw_line(c + Vector2(-r * 0.6, -r * 0.6), c + Vector2(r * 0.6, r * 0.6), col, w * 1.4, true)
			ci.draw_line(c + Vector2(r * 0.6, -r * 0.6), c + Vector2(-r * 0.6, r * 0.6), col, w * 1.4, true)
		"warn":
			_p(ci, [c + Vector2(0, -r * 0.9), c + Vector2(r * 0.95, r * 0.8), c + Vector2(-r * 0.95, r * 0.8)], col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.08, -r * 0.35), Vector2(r * 0.16, r * 0.65)), Color.WHITE)
			ci.draw_circle(c + Vector2(0, r * 0.52), r * 0.1, Color.WHITE)
		"clock":
			ci.draw_arc(c, r * 0.8, 0, TAU, 28, col, w, true)
			ci.draw_line(c, c + Vector2(0, -r * 0.55), col, w)
			ci.draw_line(c, c + Vector2(r * 0.4, 0), col, w)
		"wrench":
			ci.draw_line(c + Vector2(-r * 0.6, r * 0.6), c + Vector2(r * 0.25, -r * 0.25), col, w * 1.8)
			ci.draw_arc(c + Vector2(r * 0.42, -r * 0.42), r * 0.38, -PI * 0.25, PI * 1.25, 14, col, w * 1.4, true)
		"hammer":
			ci.draw_line(c + Vector2(-r * 0.55, r * 0.8), c + Vector2(r * 0.2, -r * 0.2), Color("a8774f"), w * 1.6)
			_p(ci, [c + Vector2(-r * 0.15, -r * 0.75), c + Vector2(r * 0.85, r * 0.05), c + Vector2(r * 0.6, r * 0.35), c + Vector2(-r * 0.4, -r * 0.45)], col)
		"hand":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.5, -r * 0.1), Vector2(r * 1.0, r * 0.9)), col)
			for i in 4:
				ci.draw_rect(Rect2(c + Vector2(-r * 0.5 + i * r * 0.26, -r * 0.75), Vector2(r * 0.2, r * 0.7)), col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.85, r * 0.0), Vector2(r * 0.4, r * 0.2)), col)
		"scissors":
			ci.draw_arc(c + Vector2(-r * 0.45, r * 0.5), r * 0.25, 0, TAU, 14, col, w, true)
			ci.draw_arc(c + Vector2(r * 0.45, r * 0.5), r * 0.25, 0, TAU, 14, col, w, true)
			ci.draw_line(c + Vector2(-r * 0.3, r * 0.3), c + Vector2(r * 0.35, -r * 0.9), col, w)
			ci.draw_line(c + Vector2(r * 0.3, r * 0.3), c + Vector2(-r * 0.35, -r * 0.9), col, w)
		"stamp":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.7, r * 0.35), Vector2(r * 1.4, r * 0.35)), Color("d9534f"))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.2, -r * 0.3), Vector2(r * 0.4, r * 0.7)), col)
			ci.draw_circle(c + Vector2(0, -r * 0.55), r * 0.3, col)
		"paper":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.75, -r * 0.85), Vector2(r * 1.5, r * 1.7)), Color("f6f1e4"))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.75, -r * 0.85), Vector2(r * 1.5, r * 1.7)), col, false, maxf(1.0, w * 0.6))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.65), Vector2(r * 1.1, r * 0.3)), col)
			for i in 3:
				ci.draw_line(c + Vector2(-r * 0.55, -r * 0.1 + i * r * 0.28), c + Vector2(r * 0.55, -r * 0.1 + i * r * 0.28), col, maxf(1.0, w * 0.5))
		"map":
			_p(ci, [c + Vector2(-r * 0.9, -r * 0.6), c + Vector2(-r * 0.3, -r * 0.8), c + Vector2(r * 0.3, -r * 0.6), c + Vector2(r * 0.9, -r * 0.8), c + Vector2(r * 0.9, r * 0.6), c + Vector2(r * 0.3, r * 0.8), c + Vector2(-r * 0.3, r * 0.6), c + Vector2(-r * 0.9, r * 0.8)], Color("9ad66e"))
			ci.draw_line(c + Vector2(-r * 0.3, -r * 0.8), c + Vector2(-r * 0.3, r * 0.6), col, maxf(1.0, w * 0.6))
			ci.draw_line(c + Vector2(r * 0.3, -r * 0.6), c + Vector2(r * 0.3, r * 0.8), col, maxf(1.0, w * 0.6))
		"sun":
			ci.draw_circle(c, r * 0.45, col)
			for i in 8:
				var a := i * PI / 4
				ci.draw_line(c + Vector2(cos(a), sin(a)) * r * 0.6, c + Vector2(cos(a), sin(a)) * r * 0.92, col, w)
		"crate":
			ci.draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.7), Vector2(r * 1.6, r * 1.4)), Color("c08f5a"))
			ci.draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.7), Vector2(r * 1.6, r * 1.4)), Color("8a5a3c"), false, w * 0.7)
			ci.draw_line(c - Vector2(r * 0.8, r * 0.7), c + Vector2(r * 0.8, r * 0.7), Color("8a5a3c"), w * 0.7)
		"up", "down":
			var d := -1.0 if id == "up" else 1.0
			_p(ci, [c + Vector2(-r * 0.75, -d * r * 0.35), c + Vector2(r * 0.75, -d * r * 0.35), c + Vector2(0, d * r * 0.65)], col)
		"tax":
			ci.draw_circle(c + Vector2(-r * 0.45, -r * 0.45), r * 0.24, col)
			ci.draw_circle(c + Vector2(r * 0.45, r * 0.45), r * 0.24, col)
			ci.draw_line(c + Vector2(r * 0.7, -r * 0.7), c + Vector2(-r * 0.7, r * 0.7), col, w * 1.2)
		"zone":
			for i in 4:
				ci.draw_rect(Rect2(c + Vector2(-r * 0.85 + (i % 2) * r * 0.9, -r * 0.85 + int(i / 2) * r * 0.9), Vector2(r * 0.8, r * 0.8)), [Color("6cc24a"), Color("4f86d6"), Color("e0a040"), Color("9a7fe0")][i])
		"road":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.45, -r * 0.95), Vector2(r * 0.9, r * 1.9)), Color("5d6476"))
			for i in 3:
				ci.draw_rect(Rect2(c + Vector2(-r * 0.06, -r * 0.8 + i * r * 0.6), Vector2(r * 0.12, r * 0.35)), Color.WHITE)
		"gear":
			ci.draw_circle(c, r * 0.6, col)
			for i in 8:
				var a := i * PI / 4
				ci.draw_line(c + Vector2(cos(a), sin(a)) * r * 0.5, c + Vector2(cos(a), sin(a)) * r * 0.92, col, w * 1.6)
			ci.draw_circle(c, r * 0.25, Color.WHITE)
		"play":
			_p(ci, [c + Vector2(-r * 0.5, -r * 0.7), c + Vector2(r * 0.7, 0), c + Vector2(-r * 0.5, r * 0.7)], col)
		"plus", "minus":
			ci.draw_line(c + Vector2(-r * 0.6, 0), c + Vector2(r * 0.6, 0), col, w * 1.4)
			if id == "plus":
				ci.draw_line(c + Vector2(0, -r * 0.6), c + Vector2(0, r * 0.6), col, w * 1.4)
		"heart":
			ci.draw_circle(c + Vector2(-r * 0.35, -r * 0.2), r * 0.42, col)
			ci.draw_circle(c + Vector2(r * 0.35, -r * 0.2), r * 0.42, col)
			_p(ci, [c + Vector2(-r * 0.75, 0), c + Vector2(r * 0.75, 0), c + Vector2(0, r * 0.85)], col)
		"lock":
			ci.draw_arc(c + Vector2(0, -r * 0.2), r * 0.38, PI, TAU, 12, col, w, true)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.2), Vector2(r * 1.1, r * 0.95)), col)
		"town":
			Icons.place(ci, "town", c, r)
		"cap":
			_p(ci, [c + Vector2(-r * 0.95, -r * 0.25), c + Vector2(0, -r * 0.7), c + Vector2(r * 0.95, -r * 0.25), c + Vector2(0, r * 0.2)], col)
			_p(ci, [c + Vector2(-r * 0.55, 0), c + Vector2(r * 0.55, 0), c + Vector2(r * 0.5, r * 0.55), c + Vector2(-r * 0.5, r * 0.55)], col)
			ci.draw_line(c + Vector2(r * 0.75, -r * 0.3), c + Vector2(r * 0.75, r * 0.45), Color("e8b923"), w)
		"briefcase":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.4), Vector2(r * 1.7, r * 1.2)), Color("a8774f"))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.3, -r * 0.7), Vector2(r * 0.6, r * 0.32)), Color("a8774f"), false, w * 0.8)
			ci.draw_line(c + Vector2(-r * 0.85, r * 0.05), c + Vector2(r * 0.85, r * 0.05), Color("7a5230"), w * 0.7)
		"leaf":
			_p(ci, [c + Vector2(-r * 0.7, r * 0.7), c + Vector2(-r * 0.6, -r * 0.2), c + Vector2(0, -r * 0.75), c + Vector2(r * 0.75, -r * 0.8), c + Vector2(r * 0.6, 0), c + Vector2(r * 0.1, r * 0.55)], Color("5fa04e"))
			ci.draw_line(c + Vector2(-r * 0.7, r * 0.7), c + Vector2(r * 0.4, -r * 0.4), Color("e8f5dc"), w * 0.6)
		"apartments":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.9), Vector2(r * 1.2, r * 1.8)), Color("c9a0d0") if col == INK else col)
			for yy in 4:
				for xx in 2:
					ci.draw_rect(Rect2(c + Vector2(-r * 0.4 + xx * r * 0.5, -r * 0.72 + yy * r * 0.4), Vector2(r * 0.3, r * 0.24)), Color.WHITE)
		"crane":
			ci.draw_line(c + Vector2(-r * 0.3, r * 0.9), c + Vector2(-r * 0.3, -r * 0.8), Color("e8b923"), w * 1.4)
			ci.draw_line(c + Vector2(-r * 0.8, -r * 0.7), c + Vector2(r * 0.9, -r * 0.7), Color("e8b923"), w * 1.4)
			ci.draw_line(c + Vector2(r * 0.6, -r * 0.7), c + Vector2(r * 0.6, r * 0.1), col, w * 0.6)
			ci.draw_rect(Rect2(c + Vector2(r * 0.42, r * 0.1), Vector2(r * 0.36, r * 0.3)), col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.6), Vector2(r * 0.3, r * 0.3)), col)
		"vote":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.1), Vector2(r * 1.6, r * 0.95)), col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.4, -r * 0.15), Vector2(r * 0.8, r * 0.1)), Color.WHITE)
			_p(ci, [c + Vector2(-r * 0.3, -r * 0.9), c + Vector2(r * 0.35, -r * 0.9), c + Vector2(r * 0.35, -r * 0.2), c + Vector2(-r * 0.3, -r * 0.2)], Color("f6f1e4"))
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.15, -r * 0.55), c + Vector2(0, -r * 0.4), c + Vector2(r * 0.22, -r * 0.75)]), Color("3f9e6e"), w * 0.8)
		"megaphone":
			_p(ci, [c + Vector2(-r * 0.7, -r * 0.2), c + Vector2(r * 0.7, -r * 0.75), c + Vector2(r * 0.7, r * 0.75), c + Vector2(-r * 0.7, r * 0.2)], col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.95, -r * 0.25), Vector2(r * 0.3, r * 0.5)), col)
			ci.draw_line(c + Vector2(-r * 0.4, r * 0.2), c + Vector2(-r * 0.25, r * 0.75), col, w)
		"handshake":
			ci.draw_line(c + Vector2(-r * 0.95, -r * 0.1), c + Vector2(-r * 0.2, r * 0.3), Color("d9a27e"), w * 2.2)
			ci.draw_line(c + Vector2(r * 0.95, -r * 0.1), c + Vector2(r * 0.1, r * 0.3), Color("f2c9a8"), w * 2.2)
			ci.draw_circle(c + Vector2(-r * 0.05, r * 0.25), r * 0.28, Color("e6b791"))
			ci.draw_rect(Rect2(c + Vector2(-r * 1.0, -r * 0.35), Vector2(r * 0.3, r * 0.4)), col)
			ci.draw_rect(Rect2(c + Vector2(r * 0.7, -r * 0.35), Vector2(r * 0.3, r * 0.4)), col)
		"flag":
			ci.draw_line(c + Vector2(-r * 0.6, r * 0.95), c + Vector2(-r * 0.6, -r * 0.9), col, w)
			_p(ci, [c + Vector2(-r * 0.55, -r * 0.85), c + Vector2(r * 0.8, -r * 0.6), c + Vector2(-r * 0.55, -r * 0.1)], Color("e2645a") if col == INK else col)
		"fist":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.5, -r * 0.55), Vector2(r * 1.0, r * 0.75)), col)
			for i in 4:
				ci.draw_circle(c + Vector2(-r * 0.38 + i * r * 0.25, -r * 0.55), r * 0.14, col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.3, r * 0.15), Vector2(r * 0.6, r * 0.8)), col)
		"shady":
			ci.draw_circle(c, r * 0.85, Color("41454f"))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.7, -r * 0.3), Vector2(r * 0.6, r * 0.28)), Color.BLACK)
			ci.draw_rect(Rect2(c + Vector2(r * 0.1, -r * 0.3), Vector2(r * 0.6, r * 0.28)), Color.BLACK)
			ci.draw_line(c + Vector2(-r * 0.1, -r * 0.2), c + Vector2(r * 0.1, -r * 0.2), Color.BLACK, w)
			ci.draw_line(c + Vector2(-r * 0.3, r * 0.4), c + Vector2(r * 0.3, r * 0.35), Color.WHITE, w * 0.7)
		_:
			ci.draw_circle(c, r * 0.5, col)


static func _util(ci: CanvasItem, u: String, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c, r * 0.92, col)
	var w := Color.WHITE
	match u:
		"water":
			draw(ci, "drop", c, r * 0.6, w)
		"power":
			draw(ci, "bolt", c, r * 0.65, w)
		"gas":
			ci.draw_circle(c + Vector2(0, r * 0.15), r * 0.32, w)
			_p(ci, [c + Vector2(0, -r * 0.6), c + Vector2(-r * 0.3, r * 0.1), c + Vector2(r * 0.3, r * 0.1)], w)
		"internet":
			draw(ci, "wifi", c + Vector2(0, -r * 0.08), r * 0.6, w)
		"phone":
			ci.draw_arc(c, r * 0.42, PI * 0.75, PI * 1.75, 12, w, maxf(2.0, r * 0.22), true)
			ci.draw_circle(c + Vector2(cos(PI * 0.75), sin(PI * 0.75)) * r * 0.42, r * 0.14, w)
			ci.draw_circle(c + Vector2(cos(PI * 1.75), sin(PI * 1.75)) * r * 0.42, r * 0.14, w)


## The four cargo company vehicles as side silhouettes (nose to the right) in their liveries.
static func _vehicle(ci: CanvasItem, k: String, c: Vector2, r: float, col: Color) -> void:
	var paint: Color = {"van": Color("d6a032"), "box": Color("8aa070"), "curtain": Color("566a92"), "semi": Color("1f5052")}[k]
	if col != INK and col != color_of("v_" + k):
		paint = col
	var box := Color("eeeee8") if col == INK or col == color_of("v_" + k) else col.lightened(0.5)
	var y0 := c.y + r * 0.45
	var L := r * 1.9
	var x0 := c.x - L / 2
	var wr := r * 0.17
	match k:
		"van":
			_p(ci, [Vector2(x0 + L * 0.1, y0), Vector2(x0 + L * 0.1, y0 - r * 0.9), Vector2(x0 + L * 0.66, y0 - r * 0.9), Vector2(x0 + L * 0.84, y0 - r * 0.45), Vector2(x0 + L * 0.9, y0 - r * 0.38), Vector2(x0 + L * 0.9, y0)], paint)
			ci.draw_line(Vector2(x0 + L * 0.2, y0 - r * 0.2), Vector2(x0 + L * 0.34, y0 - r * 0.7), Color("f4ecd2"), r * 0.08)
			ci.draw_line(Vector2(x0 + L * 0.27, y0 - r * 0.2), Vector2(x0 + L * 0.41, y0 - r * 0.7), Color("f4ecd2"), r * 0.08)
			for x in [0.27, 0.74]:
				ci.draw_circle(Vector2(x0 + L * x, y0), wr, INK)
		"box", "curtain":
			var boxc := box if k == "box" else paint.lightened(0.1)
			var bl := 0.62 if k == "box" else 0.7
			ci.draw_rect(Rect2(x0, y0 - r * 1.0, L * bl, r * 0.9), boxc)
			_p(ci, [Vector2(x0 + L * (bl + 0.03), y0), Vector2(x0 + L * (bl + 0.03), y0 - r * 0.85), Vector2(x0 + L * 0.98, y0 - r * 0.85), Vector2(x0 + L, y0 - r * 0.6), Vector2(x0 + L, y0)], paint)
			var sc := Color("5a8a5e") if k == "box" else Color("f4ecd2")
			ci.draw_line(Vector2(x0 + L * 0.08, y0 - r * 0.35), Vector2(x0 + L * 0.32, y0 - r * 0.6), sc, r * 0.07)
			ci.draw_line(Vector2(x0 + L * 0.08, y0 - r * 0.5), Vector2(x0 + L * 0.32, y0 - r * 0.75), sc, r * 0.07)
			var xs := [0.16, 0.84] if k == "box" else [0.1, 0.22, 0.86]
			for x in xs:
				ci.draw_circle(Vector2(x0 + L * x, y0), wr, INK)
		"semi":
			ci.draw_rect(Rect2(x0 - r * 0.1, y0 - r * 1.05, L * 0.74, r * 0.92), box)
			_p(ci, [Vector2(x0 + L * 0.76, y0), Vector2(x0 + L * 0.76, y0 - r * 1.0), Vector2(x0 + L * 0.98, y0 - r * 1.0), Vector2(x0 + L * 1.02, y0 - r * 0.7), Vector2(x0 + L * 1.02, y0)], paint)
			ci.draw_line(Vector2(x0 + L * 0.05, y0 - r * 0.35), Vector2(x0 + L * 0.3, y0 - r * 0.6), Color("5a8a5e"), r * 0.07)
			ci.draw_line(Vector2(x0 + L * 0.05, y0 - r * 0.5), Vector2(x0 + L * 0.3, y0 - r * 0.75), Color("5a8a5e"), r * 0.07)
			for x in [0.0, 0.1, 0.2, 0.68, 0.94]:
				ci.draw_circle(Vector2(x0 + L * x, y0), wr * 0.9, INK)
