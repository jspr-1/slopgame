class_name LineChart
extends Control
## Tiny line chart: a list of series, each {values: Array, color: Color, label: String}.

var series: Array = []
var title := ""
var unit := ""


func _init() -> void:
	custom_minimum_size = Vector2(380, 190)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func setup(t: String, s: Array, u := "") -> LineChart:
	title = t
	series = s
	unit = u
	queue_redraw()
	return self


## Hover tip: the values at the hour under the mouse.
func tip_at(p: Vector2) -> Array:
	var plot := Rect2(54, 38, size.x - 68, size.y - 56)
	var n := 0
	for s in series:
		n = maxi(n, s["values"].size())
	if n < 2 or p.x < plot.position.x - 6.0 or p.x > plot.end.x + 6.0:
		return []
	var i := clampi(roundi((p.x - plot.position.x) / plot.size.x * (n - 1)), 0, n - 1)
	var ago := n - 1 - i
	var rows := []
	for s in series:
		var vals: Array = s["values"]
		var j: int = i - (n - vals.size())
		if j < 0 or j >= vals.size():
			continue
		var v: float = vals[j]
		var txt := UITheme.money(v) if s["label"] == "$" else (("%d%%" % roundi(v * 100.0)) if absf(v) <= 1.0 and s["label"] in ["mood"] else ("%.2f" % v if absf(v) < 20 else str(int(v))))
		rows.append(["", {"$": "Money", "pop": "Villagers", "mood": "Mood"}.get(s["label"], s["label"]), txt])
	return ["Now" if ago == 0 else "%dh ago" % ago, rows]


func _draw() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color.WHITE
	bg.set_corner_radius_all(14)
	bg.anti_aliasing = true
	draw_style_box(bg, Rect2(Vector2.ZERO, size))
	var font := get_theme_default_font()
	draw_string(font, Vector2(14, 24), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.INK)
	var lx := size.x - 12.0
	for i in range(series.size() - 1, -1, -1):
		var s: Dictionary = series[i]
		var w := font.get_string_size(s["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		lx -= w
		draw_string(font, Vector2(lx, 22), s["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, s["color"])
		lx -= 22.0
		draw_rect(Rect2(lx + 4, 13, 12, 4), s["color"])
	var plot := Rect2(54, 38, size.x - 68, size.y - 56)
	var lo := INF
	var hi := -INF
	var n := 0
	for s in series:
		for v in s["values"]:
			lo = minf(lo, v)
			hi = maxf(hi, v)
		n = maxi(n, s["values"].size())
	if n < 2:
		draw_string(font, plot.position + Vector2(0, plot.size.y / 2), "...", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.MUTED)
		return
	if is_equal_approx(lo, hi):
		lo -= 1.0
		hi += 1.0
	var pad := (hi - lo) * 0.1
	lo -= pad
	hi += pad
	for k in 3:
		var f := float(k) / 2.0
		var y := plot.position.y + plot.size.y * (1.0 - f)
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color(0.85, 0.88, 0.94), 1.0)
		var val := lerpf(lo, hi, f)
		var txt := ("%.2f" % val) if absf(hi - lo) < 20 else str(int(val))
		draw_string(font, Vector2(6, y + 5), unit + txt, HORIZONTAL_ALIGNMENT_LEFT, 46, 12, UITheme.MUTED)
	for s in series:
		var vals: Array = s["values"]
		if vals.size() < 2:
			continue
		var pts := PackedVector2Array()
		for i in vals.size():
			var x := plot.position.x + plot.size.x * float(i + n - vals.size()) / float(n - 1)
			var y: float = plot.position.y + plot.size.y * (1.0 - (vals[i] - lo) / (hi - lo))
			pts.append(Vector2(x, y))
		draw_polyline(pts, s["color"], 2.5, true)
		draw_circle(pts[pts.size() - 1], 4.0, s["color"])
	draw_string(font, Vector2(plot.position.x, size.y - 6), "last %d hours" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.MUTED)
