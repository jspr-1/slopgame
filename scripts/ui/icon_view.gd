class_name IconView
extends Control
## A Control that shows one of the drawn icons (a good, a place or a truck), for use in panels.

var kind := "good"     # "good", "place", "truck", "dot", "sym"
var id := ""
var color := Color.WHITE


static func make(k: String, i: String, sz := 26.0, col := Color.WHITE) -> IconView:
	var v := IconView.new()
	v.kind = k
	v.id = i
	v.color = col
	v.custom_minimum_size = Vector2(sz, sz)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	return v


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.45
	match kind:
		"good":
			Icons.good(self, id, c, r)
		"place":
			Icons.place_badge(self, id, c, r * 0.95)
		"truck":
			Icons.truck(self, c, r, color)
		"dot":
			draw_circle(c, r * 0.6, color)
		"sym":
			Sym.draw(self, id, c, r, color if color != Color.WHITE else Color(0, 0, 0, 0))
