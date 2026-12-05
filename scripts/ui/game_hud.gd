class_name GameHud
extends Control
## The walking overlay: clock dial and day, votes-in countdown, the next appointment (who, when, which
## way), the interact prompt, toasts and the assistant's hint bubble. Icons and a few numbers only.

var sim: Sim
var cam: Camera3D
var target_pos := Vector3.ZERO      # where the next appointment is
var has_target := false
var prompt_icon := ""
var prompt_actor := {}
var hint_icon := ""
var _hint_t := 0.0
var _toasts: Array = []             # [{icon, actor, t}]
var fast := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func toast(icon_: String, actor := {}) -> void:
	_toasts.append({"icon": icon_, "actor": actor, "t": 3.5})


func hint(icon_: String) -> void:
	hint_icon = icon_
	_hint_t = 9.0


func _process(delta: float) -> void:
	for t in _toasts:
		t["t"] -= delta
	_toasts = _toasts.filter(func(t): return t["t"] > 0.0)
	if _hint_t > 0.0:
		_hint_t -= delta
		if _hint_t <= 0.0:
			hint_icon = ""
	queue_redraw()


func _plate(r: Rect2) -> void:
	Icons._rrect(self, r, 16, Color(0.98, 0.96, 0.9, 0.88))


func _num(p: Vector2, txt: String, fs: int, col := Icons.INK) -> float:
	var f := get_theme_default_font()
	draw_string(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


func _draw() -> void:
	if sim == null:
		return
	var vs := size
	var m := sim.minute()
	# centre dot
	draw_circle(vs / 2, 2.5, Color(1, 1, 1, 0.9))
	draw_arc(vs / 2, 3.5, 0, TAU, 16, Color(0, 0, 0, 0.35), 1.0)
	# --- clock + day (top left)
	_plate(Rect2(18, 18, 236, 84))
	var cc := Vector2(60, 60)
	draw_circle(cc, 32, Color(1, 1, 1))
	draw_arc(cc, 32, 0, TAU, 40, Icons.INK, 3.0, true)
	for k in 12:
		var a := k * TAU / 12.0
		draw_line(cc + Vector2(sin(a), -cos(a)) * 26, cc + Vector2(sin(a), -cos(a)) * 30, Icons.INK, 2.0)
	# working-day arc 08:30 - 17:30 and the appointments on it
	var day_end := int(sim.data.config["day_end"])
	var hm := func(mm: float) -> float: return fmod(mm / 60.0, 12.0) / 12.0 * TAU
	for a in sim.state["appointments"]:
		if a["status"] == "pending":
			var aa: float = hm.call(float(a["slot"]))
			draw_circle(cc + Vector2(sin(aa), -cos(aa)) * 23, 4.5, Color(str(sim.data.actor[a["actor"]]["color"])))
	var ah: float = hm.call(float(m))
	var am := float(m % 60) / 60.0 * TAU
	draw_line(cc, cc + Vector2(sin(ah), -cos(ah)) * 17, Icons.INK, 4.0, true)
	draw_line(cc, cc + Vector2(sin(am), -cos(am)) * 25, Icons.INK, 2.5, true)
	draw_circle(cc, 3.5, Icons.INK)
	if fast:
		Icons.draw(self, "wait", cc + Vector2(0, 42), 9, Icons.BAD)
	_num(Vector2(104, 52), "%02d:%02d" % [m / 60, m % 60], 24)
	# day pips: 7 per week, this week's days filled
	var day := sim.day()
	var wk := (day - 1) / 7
	for k in 7:
		var p := Vector2(110 + k * 18, 76)
		var dn := wk * 7 + k + 1
		draw_circle(p, 6.5, Icons.GOLD if dn == day else (Icons.INK if dn < day else Color(0.75, 0.74, 0.7)))
	_num(Vector2(236 - 26, 52), "", 10)
	# --- countdown to the vote (top right)
	var left := sim.days_left()
	_plate(Rect2(vs.x - 150, 18, 132, 70))
	Icons.draw(self, "ballot", Vector2(vs.x - 112, 53), 22)
	_num(Vector2(vs.x - 80, 66), str(left), 34)
	# --- next appointment (top centre)
	var nx := sim.next_appointment()
	if not nx.is_empty():
		var actor: Dictionary = sim.data.actor[nx["actor"]]
		var r := Rect2(vs.x / 2 - 130, 18, 260, 70)
		_plate(r)
		Icons.actor_badge(self, actor, Vector2(r.position.x + 38, 53), 24)
		Icons.draw(self, nx["kind"], Vector2(r.position.x + 92, 53), 18)
		var slot := int(nx["slot"])
		var due := slot - m
		var col := Icons.INK if due > 0 else (Icons.GOLD.darkened(0.2) if due > -int(sim.data.config["window_minutes"]) else Icons.BAD)
		_num(Vector2(r.position.x + 120, 66), "%02d:%02d" % [slot / 60, slot % 60], 26, col)
		if has_target and cam:
			var to := target_pos - cam.global_position
			var dist := Vector2(to.x, to.z).length()
			var fwd := -cam.global_transform.basis.z
			var ang := atan2(to.x, -to.z) - atan2(fwd.x, -fwd.z)
			var ac := Vector2(r.end.x - 34, 53)
			if dist < 3.0:
				Icons.draw(self, "check", ac, 14)
			else:
				var d := Vector2(sin(ang), -cos(ang))
				var n := Vector2(-d.y, d.x)
				draw_colored_polygon(PackedVector2Array([ac + d * 18, ac - d * 10 + n * 12, ac - d * 4, ac - d * 10 - n * 12]), Icons.GOOD)
				# up / down a floor
				var dy := target_pos.y - cam.global_position.y
				if absf(dy) > 2.5:
					Icons.arrow(self, ac + Vector2(26, 0), 8, 1 if dy > 0 else -1)
	# --- interact prompt (bottom centre)
	if prompt_icon != "" or not prompt_actor.is_empty():
		var pr := Rect2(vs.x / 2 - 64, vs.y * 0.62, 128, 64)
		_plate(pr)
		Icons._rrect(self, Rect2(pr.position + Vector2(12, 14), Vector2(36, 36)), 8, Color(1, 1, 1))
		draw_rect(Rect2(pr.position + Vector2(12, 14), Vector2(36, 36)), Icons.INK, false, 2.0)
		_num(pr.position + Vector2(22, 42), "E", 22)
		if not prompt_actor.is_empty():
			Icons.actor_badge(self, prompt_actor, pr.position + Vector2(90, 32), 22)
		else:
			Icons.draw(self, prompt_icon, pr.position + Vector2(90, 32), 20)
	# --- key strip (bottom right): T waits, Tab is the diary
	var kr := Rect2(vs.x - 196, vs.y - 74, 178, 56)
	_plate(kr)
	_key(kr.position + Vector2(12, 14), "T")
	Icons.draw(self, "wait", kr.position + Vector2(68, 28), 13)
	_key(kr.position + Vector2(98, 14), "M")
	Icons.draw(self, "diary", kr.position + Vector2(150, 28), 15)
	# --- toasts (right, under the countdown)
	var y := 110.0
	for t in _toasts:
		var a := clampf(float(t["t"]), 0.0, 1.0)
		Icons._rrect(self, Rect2(vs.x - 96, y, 78, 60), 14, Color(0.98, 0.96, 0.9, 0.9 * a))
		if not t["actor"].is_empty():
			Icons.actor_badge(self, t["actor"], Vector2(vs.x - 72, y + 30), 18)
			Icons.draw(self, t["icon"], Vector2(vs.x - 36, y + 30), 14)
		else:
			Icons.draw(self, t["icon"], Vector2(vs.x - 57, y + 30), 20)
		y += 68
	# --- hint bubble (bottom left): the assistant points at what to do next
	if hint_icon != "":
		var hr := Rect2(18, vs.y - 110, 170, 92)
		_plate(hr)
		Icons.actor_badge(self, sim.data.actor["assistant"], hr.position + Vector2(44, 46), 28)
		var bub := Rect2(hr.position + Vector2(84, 14), Vector2(72, 64))
		Icons._rrect(self, bub, 16, Color(1, 1, 1))
		draw_colored_polygon(PackedVector2Array([bub.position + Vector2(2, 38), bub.position + Vector2(-12, 50), bub.position + Vector2(10, 48)]), Color(1, 1, 1))
		Icons.draw(self, hint_icon, bub.get_center(), 22)


func _key(p: Vector2, k: String) -> void:
	Icons._rrect(self, Rect2(p, Vector2(30, 30)), 6, Color(1, 1, 1))
	draw_rect(Rect2(p, Vector2(30, 30)), Icons.INK, false, 1.5)
	_num(p + Vector2(8, 22), k, 18)
