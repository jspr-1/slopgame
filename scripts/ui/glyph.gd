class_name Glyph
extends Control
## One icon, an arrow (icon_name "arrow", dir), a warmth face ("face", dir = 0-4) or an actor badge.

var icon_name := ""
var tint := Icons.INK
var dir := 0
var good_up := true
var actor := {}


func set_icon(n: String, d := 0) -> void:
	icon_name = n
	dir = d
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var s := minf(size.x, size.y) * 0.45
	if not actor.is_empty():
		Icons.actor_badge(self, actor, c, s)
	elif icon_name == "arrow":
		Icons.arrow(self, c, s * 0.8, dir, good_up)
	elif icon_name == "face":
		Icons.face(self, c, s, dir)
	elif icon_name != "":
		Icons.draw(self, icon_name, c, s, tint)
