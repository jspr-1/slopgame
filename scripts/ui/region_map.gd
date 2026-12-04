class_name RegionMap
extends Control
## The map (M, from anywhere). Starts on the village seen from above; scroll or pinch to zoom out
## into the country around it: other towns and production sites, roads, and every shipment
## moving along them. Hover anything for details, click a place to trade with it.

signal action(a: Dictionary)
signal closed
signal stamp(form: Dictionary, a: Dictionary)

const TOWN_SPAN_KM := 0.275           # the village is about this wide
const TOWN_CENTER := Vector2(-0.016, 0.0)
const FADE := Vector2(0.36, 0.56)      # zoom range where the village fades into the country map
const STATUS_COLOR := {"ok": Color("3f9e6e"), "late": Color("e89a3c"), "broken": Color("d9534f")}
const STATUS_TEXT := {"ok": "On time", "late": "Delayed", "broken": "Broken down"}
const DIR_COLOR := {"in": Color("f39c3d"), "out": Color("4f86d6"), "hub": Color("7d5fc4")}

var state := {}
var world: World
var player: Node3D
var z := 0.0
var cam := TOWN_CENTER
var selected_node := ""
var selected_ship := -1
var hover := {}
var _state_ms := 0
var _canvas: Control
var _town: Control
var _region: Control
var _overlay: Control
var _side: VBoxContainer
var _clock: Label
var _pending := false
var _drag_from := Vector2.ZERO
var _dragging := false
var _press := false
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.15, 0.3, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + s, 24)
	add_child(margin)
	var panel := PanelContainer.new()
	margin.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	v.add_child(header)
	header.add_child(UITheme.sym("map", 34))
	header.add_child(UITheme.label("Map", 28))
	var town_btn := UITheme.ibtn("house", "Village")
	town_btn.pressed.connect(func(): fly_to(0.0, TOWN_CENTER))
	Tip.on(town_btn, "Zoom to the village")
	header.add_child(town_btn)
	var region_btn := UITheme.ibtn("map", "Country")
	region_btn.pressed.connect(func(): fly_to(1.0, Region.BOUNDS.get_center()))
	Tip.on(region_btn, "Zoom out to the country")
	header.add_child(region_btn)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	_clock = UITheme.label("", 18, UITheme.MUTED)
	header.add_child(_clock)
	var close := UITheme.ibtn("cross", "", false)
	close.pressed.connect(close_panel)
	Tip.on(close, "Close (M)")
	Tip.on(_clock, "Time and town money")
	header.add_child(close)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	v.add_child(body)
	_canvas = Control.new()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.clip_contents = true
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.gui_input.connect(_canvas_input)
	_canvas.draw.connect(_draw_back)
	body.add_child(_canvas)
	_region = _layer(_draw_region)
	_town = _layer(_draw_town)
	_overlay = _layer(_draw_overlay)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(440, 0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_constant_override("separation", 10)
	sc.add_child(_side)


func _layer(f: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(f)
	_canvas.add_child(c)
	return c


func open() -> void:
	visible = true
	_rebuild()


func close_panel() -> void:
	if visible:
		visible = false
		closed.emit()


func update_state(s: Dictionary) -> void:
	state = s
	_state_ms = Time.get_ticks_msec()
	if not visible:
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_pending = true
		return
	_rebuild()


func _process(_d: float) -> void:
	if not visible:
		return
	if _pending and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_pending = false
		_rebuild()
	var t := fade()
	_town.modulate.a = 1.0 - t
	_town.visible = t < 0.999
	for c in [_canvas, _region, _town, _overlay]:
		c.queue_redraw()


func _send(a: Dictionary) -> void:
	action.emit(a)


# ---------------------------------------------------------------- view

func fade() -> float:
	return smoothstep(FADE.x, FADE.y, z)


func ppk() -> float:
	return ppk_at(z)


## Pixels per km at a zoom level. The zoom moves quickly through the in-between scales
## (nothing to see there), and slowly near the village and near the whole country.
func ppk_at(zz: float) -> float:
	var sz := _canvas.size
	var p_town := minf(sz.x * 0.92 / TOWN_SPAN_KM, sz.y * 0.92 / 0.165)
	var p_region := minf(sz.x / Region.BOUNDS.size.x, sz.y / Region.BOUNDS.size.y) * 0.96
	var a := [Vector2(0.0, log(p_town)), Vector2(0.35, log(p_town / 3.0)), Vector2(0.6, log(p_region * 3.0)), Vector2(1.0, log(p_region))]
	for i in range(1, a.size()):
		if zz <= a[i].x or i == a.size() - 1:
			return exp(lerpf(a[i - 1].y, a[i].y, clampf((zz - a[i - 1].x) / (a[i].x - a[i - 1].x), 0.0, 1.0)))
	return p_region


func to_screen(km: Vector2) -> Vector2:
	return (km - cam) * ppk() + _canvas.size * 0.5


func to_km(px: Vector2) -> Vector2:
	return (px - _canvas.size * 0.5) / ppk() + cam


func _m_to_screen(m: Vector2) -> Vector2:
	return to_screen(m / 1000.0)


func fly_to(goal_z: float, goal_cam: Vector2) -> void:
	if _tween:
		_tween.kill()
	var z0 := z
	var c0 := cam
	_tween = create_tween()
	_tween.tween_method(_fly_step.bind(z0, goal_z, c0, goal_cam), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Zoom in log steps and move the camera in step with the view size, so the flight stays smooth.
func _fly_step(k: float, z0: float, z1: float, c0: Vector2, c1: Vector2) -> void:
	z = lerpf(z0, z1, k)
	var span0 := 1.0 / ppk_at(z0)
	var span1 := 1.0 / ppk_at(z1)
	var w := 0.0 if absf(span1 - span0) < 1e-9 else clampf((1.0 / ppk_at(z) - span0) / (span1 - span0), 0.0, 1.0)
	cam = c0.lerp(c1, w)


func _zoom_at(px: Vector2, dz: float) -> void:
	if _tween:
		_tween.kill()
	var before := to_km(px)
	z = clampf(z + dz, 0.0, 1.0)
	cam += before - to_km(px)
	_clamp_cam()


func _clamp_cam() -> void:
	var b := Region.BOUNDS
	cam = Vector2(clampf(cam.x, b.position.x, b.end.x), clampf(cam.y, b.position.y, b.end.y))


func _canvas_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at(mb.position, -0.04 * maxf(1.0, mb.factor))
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at(mb.position, 0.04 * maxf(1.0, mb.factor))
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if mb.pressed:
				_press = true
				_dragging = false
				_drag_from = mb.position
			else:
				if _press and not _dragging and mb.button_index == MOUSE_BUTTON_LEFT:
					_click(mb.position)
				_press = false
				_dragging = false
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if _press and (mm.position.distance_to(_drag_from) > 5.0 or _dragging):
			_dragging = true
			if _tween:
				_tween.kill()
			cam -= mm.relative / ppk()
			_clamp_cam()
		hover = _pick(mm.position)
	elif e is InputEventPanGesture:
		var pg := e as InputEventPanGesture
		_zoom_at(_canvas.get_local_mouse_position(), pg.delta.y * 0.02)
	elif e is InputEventMagnifyGesture:
		var mg := e as InputEventMagnifyGesture
		_zoom_at(mg.position, (1.0 - mg.factor) * 0.6)


func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not (e is InputEventKey) or not e.pressed:
		return
	var k := (e as InputEventKey).physical_keycode
	if k in [KEY_EQUAL, KEY_KP_ADD]:
		_zoom_at(_canvas.size * 0.5, -0.06)
	elif k in [KEY_MINUS, KEY_KP_SUBTRACT]:
		_zoom_at(_canvas.size * 0.5, 0.06)


func _click(px: Vector2) -> void:
	var h := _pick(px)
	selected_node = ""
	selected_ship = -1
	if h.get("kind", "") == "node":
		selected_node = h["id"]
	elif h.get("kind", "") == "ship":
		selected_ship = h["id"]
	_rebuild()


## What is under the mouse: a shipment, a place, or nothing.
func _pick(px: Vector2) -> Dictionary:
	if state.is_empty() or not state.has("region"):
		return {}
	for s in _ships():
		if _ship_screen(s)[0].distance_to(px) < 18.0:
			return {"kind": "ship", "id": s["id"]}
	if fade() > 0.2:
		for id in Region.NODES:
			if to_screen(Region.node_pos(id)).distance_to(px) < 22.0:
				return {"kind": "node", "id": id}
	return {}


# ---------------------------------------------------------------- shipments, extrapolated between snapshots

func now_minutes() -> float:
	if state.is_empty():
		return 0.0
	var real := (Time.get_ticks_msec() - _state_ms) / 1000.0
	return float(state.get("minutes", 0.0)) + real * Simulation.GAME_MIN_PER_SEC * float(state.get("speed", 1.0))


func _ships() -> Array:
	return state.get("region", {}).get("ships", [])


func _ship_dist(s: Dictionary) -> float:
	var extra_h := maxf(0.0, (now_minutes() - float(state.get("minutes", 0.0))) / 60.0 - float(s["stall"]))
	return minf(float(s["total"]), float(s["dist"]) + extra_h * Region.SPEED_KMH)


func _ship_path(s: Dictionary) -> PackedVector2Array:
	var legs: Array = s["legs"]
	var out := PackedVector2Array()
	for i in range(1, legs.size()):
		var r := Region.route(legs[i - 1], legs[i])
		for j in r.size():
			if j == 0 and not out.is_empty():
				continue
			out.append(r[j])
	return out


## Screen position and direction of a shipment.
func _ship_screen(s: Dictionary) -> Array:
	var at := Region.along(_ship_path(s), _ship_dist(s))
	var p: Vector2 = at[0]
	# inside the village, keep trucks on the road out of town instead of a single dot
	return [to_screen(p), at[1]]


func _ship_title(s: Dictionary) -> String:
	var nm: String = Region.NODES[s["node"]]["name"]
	var what := _cargo_text(s["cargo"])
	return "%s  ·  %s" % [what, ("%s > Village" % nm) if s["dir"] == "in" else ("Village > %s" % nm)]


func _cargo_text(cargo: Dictionary) -> String:
	var parts := []
	for g in cargo:
		parts.append("%d %s" % [int(cargo[g]), Region.good_name(g).to_lower()])
	return ", ".join(parts)


func _ship_eta(s: Dictionary) -> float:
	var extra := maxf(0.0, (now_minutes() - float(state.get("minutes", 0.0))) / 60.0)
	return maxf(0.0, float(s["eta"]) - extra)


func _ship_phase(s: Dictionary) -> String:
	if s["mode"] == "hub":
		if s["dir"] == "in":
			return "driving out empty to pick up" if _ship_dist(s) < float(s["total"]) * 0.5 else "bringing the load home"
		return "delivering" if not s["delivered"] else "driving home empty"
	return "on the way"


# ---------------------------------------------------------------- drawing

func _draw_back() -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color("a9d3ea"))


func _draw_region() -> void:
	if _canvas.size.x < 50.0 or _canvas.size.y < 50.0:
		return
	var ci := _region
	var font := ThemeDB.fallback_font
	var k := ppk()
	var t := fade()
	var land := PackedVector2Array()
	for p in Region.LAND:
		land.append(to_screen(p))
	# clip to the view first: zoomed in, the coastline is far off screen and too big to fill directly
	var view := Rect2(Vector2(-20, -20), _canvas.size + Vector2(40, 40))
	var view_poly := PackedVector2Array([view.position, Vector2(view.end.x, view.position.y), view.end, Vector2(view.position.x, view.end.y)])
	for piece in Geometry2D.intersect_polygons(land, view_poly):
		ci.draw_colored_polygon(piece, Color("dcebc6"))
	if k < 50.0:
		land.append(land[0])
		ci.draw_polyline(land, Color("f4f8ec"), 3.0, true)
	ci.draw_circle(to_screen(Region.LAKE), 14.0 * k, Color("a9d3ea"))
	var river := PackedVector2Array()
	for p in Region.RIVER:
		river.append(to_screen(p))
	ci.draw_polyline(river, Color("8fc3e3"), clampf(1.2 * k, 1.5, 6.0), true)
	for f in Region.FORESTS:
		for o in [Vector2(0, 0), Vector2(6, 3), Vector2(-5, 4), Vector2(2, -5)]:
			ci.draw_circle(to_screen(f + o), 5.0 * k, Color("a9c98a"))
	for m in Region.MOUNTAINS:
		var c := to_screen(m)
		var h := 12.0 * k
		if not view.grow(h).has_point(c):
			continue
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h, h * 0.6), c + Vector2(0, -h * 0.8), c + Vector2(h, h * 0.6)]), Color("b9b2a2"))
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.3, -h * 0.4), c + Vector2(0, -h * 0.8), c + Vector2(h * 0.3, -h * 0.4)]), Color("f4f4f0"))
	# roads
	var rw := clampf(1.6 * k, 2.0, 7.0)
	for r in Region.ROADS:
		var pts := PackedVector2Array()
		for p in Region._edge(r[0], r[1]):
			pts.append(to_screen(p))
		ci.draw_polyline(pts, Color("b7ab8c"), rw + 2.5, true)
		ci.draw_polyline(pts, Color("fbf6e6"), rw, true)
	if state.is_empty() or not state.has("region"):
		return
	var reg: Dictionary = state["region"]
	# route of the selected place
	if selected_node != "" and selected_node != "village":
		var route := Region.route("village", selected_node)
		var pts2 := PackedVector2Array()
		for p in route:
			pts2.append(to_screen(p))
		ci.draw_polyline(pts2, Color(0.31, 0.5, 0.77, 0.55), rw + 6.0, true)
	# places
	var a := clampf(t * 1.4, 0.0, 1.0)
	for id in Region.NODES:
		var def: Dictionary = Region.NODES[id]
		var c2 := to_screen(def["pos"])
		if not view.grow(200.0).has_point(c2):
			continue
		if id == "village":
			if t < 0.4:
				continue
			Icons.place_badge(ci, "home", c2, 17.0, Color(1, 1, 1, 0.0))
			ci.draw_arc(c2, 22.0 + 3.0 * sin(Time.get_ticks_msec() / 300.0), 0, TAU, 40, Color(0.89, 0.39, 0.35, 0.6 * a), 2.0, true)
			_tag(ci, font, c2 + Vector2(0, 30), "Your village", 15, a, true)
			continue
		var sel: bool = id == selected_node or (hover.get("kind", "") == "node" and hover.get("id", "") == id)
		Icons.place_badge(ci, def["type"], c2, 19.0 if sel else 16.0, Color("26324d") if id == selected_node else Color(0, 0, 0, 0))
		var nd: Dictionary = reg["nodes"].get(id, {})
		if nd.get("event", "") != "":
			ci.draw_circle(c2 + Vector2(14, -14), 8.0, UITheme.WARN)
			ci.draw_string(font, c2 + Vector2(11, -9), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		if a <= 0.02:
			continue
		_tag(ci, font, c2 + Vector2(0, 30), "%s  ·  %s" % [def["name"], Region.time_text(Region.hours("village", id))], 14, a, true)
		_chips(ci, font, c2 + Vector2(0, 48), id, nd, a)


## Rows of little good icons under a place: what it sells (bring in) and what it buys (send out).
## The ring colour says how good a deal it is compared with the other places: green best, amber close, red pricey.
func _chips(ci: CanvasItem, font: Font, at: Vector2, id: String, nd: Dictionary, a: float) -> void:
	var rows := [["in", nd.get("sells", {})], ["out", nd.get("buys", {})]]
	var y := at.y
	for row in rows:
		var goods: Dictionary = row[1]
		if goods.is_empty():
			continue
		var n := goods.size()
		var x0 := at.x - (n * 22.0 + 26.0) * 0.5
		var tag_col: Color = DIR_COLOR[row[0]]
		ci.draw_rect(Rect2(Vector2(x0 - 2, y - 11), Vector2(n * 22.0 + 30.0, 22)), Color(1, 1, 1, 0.82 * a))
		ci.draw_string(font, Vector2(x0 + 1, y + 5), "in" if row[0] == "in" else "out", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(tag_col.darkened(0.2), a))
		var x := x0 + 34.0
		for g in goods:
			var col := _deal_color(g, id, row[0])
			ci.draw_circle(Vector2(x, y), 9.5, Color(col, a))
			ci.draw_circle(Vector2(x, y), 7.5, Color(1, 1, 1, a))
			Icons.good(ci, g, Vector2(x, y), 6.0)
			x += 22.0
		y += 24.0


## Traffic light for a good at a place, compared with every other place that trades it.
func _deal_color(g: String, id: String, dir: String) -> Color:
	var nodes: Dictionary = state["region"]["nodes"]
	var key := "landed" if dir == "in" else "net"
	var side := "sells" if dir == "in" else "buys"
	var mine: float = nodes[id][side][g][key]
	var best := mine
	for other in nodes:
		var d: Dictionary = nodes[other][side]
		if d.has(g):
			best = minf(best, d[g][key]) if dir == "in" else maxf(best, d[g][key])
	var gap := (mine - best) / maxf(0.01, absf(best)) if dir == "in" else (best - mine) / maxf(0.01, absf(best))
	if gap <= 0.001:
		return UITheme.GOOD
	return UITheme.WARN if gap < 0.15 else UITheme.BAD


func _tag(ci: CanvasItem, font: Font, c: Vector2, text: String, size: int, a: float, bold := false, keep_inside := false) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if keep_inside:
		c.x = clampf(c.x, w * 0.5 + 10.0, _canvas.size.x - w * 0.5 - 10.0)
	ci.draw_rect(Rect2(c - Vector2(w * 0.5 + 6, size * 0.75), Vector2(w + 12, size * 1.4)), Color(1, 1, 1, 0.88 * a))
	ci.draw_string(font, c + Vector2(-w * 0.5, size * 0.38), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(UITheme.INK, a))
	if bold:
		ci.draw_string(font, c + Vector2(-w * 0.5 + 0.6, size * 0.38), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(UITheme.INK, a * 0.6))


func _draw_town() -> void:
	if _canvas.size.x < 50.0 or _canvas.size.y < 50.0:
		return
	if state.is_empty() or not state.has("parcels"):
		return
	var ci := _town
	var k := ppk() / 1000.0
	var a := _m_to_screen(Layout.WORLD_MIN)
	var b := _m_to_screen(Layout.WORLD_MAX)
	ci.draw_rect(Rect2(a, b - a), Color("cfe8b8"))
	TownMap.draw(ci, state, _m_to_screen, k, "", "", z < 0.3)
	var font := ThemeDB.fallback_font
	# where the roads leave town
	var east := []
	var west := []
	for id in Region.NODES:
		if id == "village":
			continue
		(west if Region.village_side(id) == "west" else east).append(Region.NODES[id]["name"])
	if z < 0.25:
		_tag(ci, font, _m_to_screen(Vector2(Layout.EDGE_EAST.x - 4, -10)), "highway to " + ", ".join(east) + "  →", 13, 1.0, false, true)
		_tag(ci, font, _m_to_screen(Vector2(Layout.EDGE_WEST.x + 30, -10)), "←  farm road to " + ", ".join(west), 13, 1.0, false, true)
	# trucks in town, coloured like in the street: orange import, green local, blue export, purple our own
	if world:
		var cols := [Color("f39c3d"), Color("4fb36b"), Color("4f86d6"), Color("7d5fc4")]
		for tv in world.truck_views.values():
			var n: Node3D = tv["node"]
			var p := _m_to_screen(Vector2(n.position.x, n.position.z))
			var dir := Vector2(sin(n.rotation.y), cos(n.rotation.y))
			Icons.truck(ci, p, clampf(4.0 * k, 7.0, 16.0), cols[clampi(int(tv.get("kind", 1)), 0, 3)], dir.x < 0.0)
		for rv in world.remote_views.values():
			var rn: Node3D = rv["node"]
			_person(ci, font, _m_to_screen(Vector2(rn.position.x, rn.position.z)), (rv["label"] as Label3D).text, Color("4f86d6"))
		if is_instance_valid(player):
			_person(ci, font, _m_to_screen(Vector2(player.global_position.x, player.global_position.z)), "You", Color("e2645a"))


func _person(ci: CanvasItem, font: Font, p: Vector2, name: String, col: Color) -> void:
	ci.draw_circle(p, 7.0, Color.WHITE)
	ci.draw_circle(p, 5.0, col)
	ci.draw_string(font, p + Vector2(9, 5), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.INK)


func _draw_overlay() -> void:
	if _canvas.size.x < 50.0 or _canvas.size.y < 50.0:
		return
	if state.is_empty() or not state.has("region"):
		return
	var ci := _overlay
	var font := ThemeDB.fallback_font
	# shipments, drawn above both maps
	var hs: int = hover.get("id", -1) if hover.get("kind", "") == "ship" else -1
	for s in _ships():
		var big: bool = s["id"] == selected_ship or s["id"] == hs
		if big:
			var path := _ship_path(s)
			var d := _ship_dist(s)
			var end_d: float = s["deliver_km"] if not s["delivered"] else s["total"]
			var pts := PackedVector2Array()
			var steps := 24
			for i in steps + 1:
				pts.append(to_screen(Region.along(path, lerpf(d, end_d, float(i) / steps))[0]))
			ci.draw_polyline(pts, Color(0.15, 0.2, 0.32, 0.5), 3.0, true)
		var sp: Array = _ship_screen(s)
		if Rect2(Vector2(-60, -60), _canvas.size + Vector2(120, 120)).has_point(sp[0]):
			_ship_glyph(ci, s, sp[0], sp[1], big)
	_legend(ci, font)
	if hover.get("kind", "") == "ship":
		for s in _ships():
			if s["id"] == hover["id"]:
				_ship_tip(ci, font, s)
	elif hover.get("kind", "") == "node" and hover["id"] != "village":
		_node_tip(ci, font, hover["id"])


func _ship_glyph(ci: CanvasItem, s: Dictionary, p: Vector2, dir: Vector2, big: bool) -> void:
	var st: Color = STATUS_COLOR.get(s["status"], UITheme.GOOD)
	var body: Color = DIR_COLOR["hub"] if s["mode"] == "hub" else DIR_COLOR[s["dir"]]
	var sc := 1.25 if big else 1.0
	var r := Rect2(p - Vector2(22, 13) * sc, Vector2(44, 26) * sc)
	ci.draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Color(0.1, 0.15, 0.3, 0.25))
	ci.draw_rect(r, Color.WHITE)
	ci.draw_rect(r, st, false, 3.0)
	Icons.truck(ci, p + Vector2(-7, 1) * sc, 10.0 * sc, body, dir.x < -0.05)
	var g: String = s["cargo"].keys()[0] if not s["cargo"].is_empty() else ""
	if g != "" and not (s["mode"] == "hub" and s["dir"] == "in" and _ship_dist(s) < float(s["total"]) * 0.5) and not (s["dir"] == "out" and s["delivered"]):
		Icons.good(ci, g, p + Vector2(12, 0) * sc, 7.0 * sc)
	ci.draw_circle(r.position + Vector2(r.size.x, 0), 5.0, st)


func _legend(ci: CanvasItem, font: Font) -> void:
	var p := Vector2(12, _canvas.size.y - 34)
	ci.draw_rect(Rect2(p - Vector2(6, 8), Vector2(330, 32)), Color(1, 1, 1, 0.85))
	var x := p.x
	for k in ["in", "out", "hub"]:
		Icons.truck(ci, Vector2(x + 10, p.y + 8), 9.0, DIR_COLOR[k])
		Sym.draw(ci, {"in": "down", "out": "up", "hub": "house"}[k], Vector2(x + 30, p.y + 8), 7.0, UITheme.INK)
		x += 50
	x += 8
	for k in ["ok", "late", "broken"]:
		ci.draw_circle(Vector2(x + 6, p.y + 8), 6.0, STATUS_COLOR[k])
		Sym.draw(ci, {"ok": "check", "late": "clock", "broken": "wrench"}[k], Vector2(x + 22, p.y + 8), 7.0, UITheme.INK)
		x += 40


func _tip_box(ci: CanvasItem, lines: Array) -> void:
	# lines: [text, size, color, icon_kind, icon_id]
	var font := ThemeDB.fallback_font
	var w := 0.0
	var h := 12.0
	for l in lines:
		w = maxf(w, font.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1]).x + (24.0 if l.size() > 3 else 0.0))
		h += l[1] + 8.0
	var m := _canvas.get_local_mouse_position() + Vector2(18, 18)
	if m.x + w + 24 > _canvas.size.x:
		m.x -= w + 60
	if m.y + h > _canvas.size.y:
		m.y -= h + 30
	ci.draw_rect(Rect2(m + Vector2(0, 3), Vector2(w + 24, h)), Color(0.1, 0.15, 0.3, 0.2))
	ci.draw_rect(Rect2(m, Vector2(w + 24, h)), Color(0.15, 0.2, 0.32, 0.94))
	var y := m.y + 8
	for l in lines:
		var x := m.x + 12
		if l.size() > 3:
			ci.draw_circle(Vector2(x + 8, y + l[1] * 0.55), 10.0, Color.WHITE)
			Icons.good(ci, l[4], Vector2(x + 8, y + l[1] * 0.55), 7.0)
			x += 24
		ci.draw_string(font, Vector2(x, y + l[1]), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], l[2])
		y += l[1] + 8.0


func _ship_tip(ci: CanvasItem, font: Font, s: Dictionary) -> void:
	var st: String = s["status"]
	var lines := [[_ship_title(s), 16, Color.WHITE]]
	for g in s["cargo"]:
		lines.append(["%d" % int(s["cargo"][g]), 14, Color("dfe6f5"), "good", g])
	lines.append(["%s  ·  %s" % [UITheme.money(s["value"]), s["owner_name"]], 14, Color("dfe6f5")])
	lines.append(["%s  %s" % [STATUS_TEXT[st], Region.time_text(_ship_eta(s))], 14, STATUS_COLOR[st].lightened(0.3)])
	if s["delay_text"] != "":
		lines.append([s["delay_text"], 13, Color("f2c27a")])
	_tip_box(ci, lines)


func _node_tip(ci: CanvasItem, font: Font, id: String) -> void:
	var def: Dictionary = Region.NODES[id]
	var nd: Dictionary = state["region"]["nodes"].get(id, {})
	var lines := [["%s  ·  %s" % [def["name"], Region.time_text(Region.hours("village", id))], 16, Color.WHITE]]
	for g in nd.get("sells", {}):
		var e: Dictionary = nd["sells"][g]
		lines.append(["in  $%.2f  >  $%.2f" % [e["p"], e["landed"]], 14, _deal_color(g, id, "in").lightened(0.35), "good", g])
	for g in nd.get("buys", {}):
		var e2: Dictionary = nd["buys"][g]
		lines.append(["out  $%.2f  >  $%.2f" % [e2["p"], e2["net"]], 14, _deal_color(g, id, "out").lightened(0.35), "good", g])
	if nd.get("event", "") != "":
		lines.append([nd["event"], 13, Color("f2c27a")])
	_tip_box(ci, lines)


# ---------------------------------------------------------------- side panel

func _rebuild() -> void:
	if state.is_empty() or not state.has("region"):
		return
	_clock.text = "%s     %s" % [state["clock"], UITheme.money(state["treasury"])]
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	if selected_node != "" and selected_node != "village" and Region.NODES.has(selected_node):
		_node_panel(selected_node)
	elif selected_ship >= 0 and _ships().any(func(s): return s["id"] == selected_ship):
		_ship_panel(selected_ship)
	else:
		selected_node = ""
		selected_ship = -1
		_overview()


func _card(title := "", icon := "") -> VBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Card"
	_side.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	if title != "" or icon != "":
		v.add_child(UITheme.chip(icon, title, 19))
	return v


func _row(parent: Control, sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h


func _btn(text: String, a: Dictionary, enabled := true, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.theme_type_variation = "SoftButton"
	if tip != "":
		Tip.on(b, tip)
	if not enabled:
		# soft buttons show "selected" when disabled elsewhere; here disabled means "can't right now"
		var grey := StyleBoxFlat.new()
		grey.bg_color = Color("eef1f6")
		grey.set_corner_radius_all(10)
		grey.content_margin_left = 8
		grey.content_margin_right = 8
		grey.content_margin_top = 6
		grey.content_margin_bottom = 6
		b.add_theme_stylebox_override("disabled", grey)
		b.add_theme_color_override("font_disabled_color", Color("b0b8c8"))
	if not a.is_empty():
		b.pressed.connect(func(): _send(a))
	return b


func _wrap(text: String, size := 14, color := UITheme.MUTED) -> Label:
	var l := UITheme.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _bar(parent: Control, frac: float, col: Color, w := 120.0) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 12)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("e3ebf8"))
		c.draw_rect(Rect2(Vector2.ZERO, Vector2(c.size.x * clampf(frac, 0.0, 1.0), c.size.y)), col))
	parent.add_child(c)


func _stock_color(have: float, target: float) -> Color:
	var r := have / maxf(1.0, target)
	if r < 0.3:
		return UITheme.BAD
	if r < 0.7:
		return UITheme.WARN
	if r > 1.5:
		return UITheme.ACCENT
	return UITheme.GOOD


func _overview() -> void:
	var reg: Dictionary = state["region"]
	var ships := _ships()
	var c := _card("%d" % ships.size(), "truck")
	Tip.on(c.get_child(0), "Trucks on the road: click one to follow")
	for s in ships:
		_ship_row(c, s)
	var wh: Dictionary = state["biz"]["warehouse"]
	var d := _card("Depot", "crate")
	var top := _row(d)
	top.add_child(Tip.on(UITheme.chip("coin", UITheme.money(wh["cash"]), 16, UITheme.GOOD if wh["cash"] > 200 else UITheme.BAD), "Depot cash: it pays for trades"))
	top.add_child(_btn("+$500", {"type": "fund", "biz": "warehouse", "amount": 500}, state["treasury"] >= 500.0, "Give the depot $500 from the town"))
	if wh["mode"] == "npc":
		d.add_child(Tip.on(UITheme.chip("lock", "Private", 14, UITheme.WARN), "Private owner trades, not you"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	d.add_child(grid)
	for g in Region.DEPOT_GOODS:
		var have: float = wh["stock"].get(g, 0.0)
		var target: float = wh["targets"].get(g, 40.0)
		grid.add_child(IconView.make("good", g, 24))
		grid.add_child(UITheme.label(Region.good_name(g), 15))
		_bar(grid, have / maxf(1.0, target * 1.5), _stock_color(have, target), 110)
		Tip.on(grid.get_child(grid.get_child_count() - 1), "Stock vs target: %d / %d" % [int(have), int(target)])
		grid.add_child(Tip.on(UITheme.label("%d" % int(have), 14, UITheme.MUTED), "In stock"))

	var hub: Dictionary = reg["hub"]
	var tr := _card("Hub" if not hub.is_empty() else "Firm", "truck")
	if hub.is_empty():
		tr.add_child(Tip.on(UITheme.chip("clock", "~%s/h" % UITheme.money(Region.firm_fee(1.0, Region.REF_QTY)), 14, UITheme.MUTED), "Hired haulage: cost per hour on the road"))
	else:
		var hr := _row(tr, 4)
		for i in hub["trucks"]:
			var busy: bool = i < hub["out"]
			var idle_no_driver: bool = i >= hub["drivers"]
			hr.add_child(Tip.on(IconView.make("truck", "", 30, Color("c9d1e0") if idle_no_driver else (DIR_COLOR["hub"] if not busy else Color("b8a8e0"))), "No driver" if idle_no_driver else ("Out on a trip" if busy else "Ready")))
		hr.add_child(Tip.on(UITheme.chip("person", "%d" % hub["drivers"], 14), "Drivers"))
		tr.add_child(Tip.on(UITheme.chip("clock", "$%.2f/h  vs  ~%s" % [hub["rate"], UITheme.money(Region.firm_fee(1.0, Region.REF_QTY))], 14, UITheme.MUTED), "Own trucks vs hired, per hour"))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		tr.add_child(flow)
		for g in Region.GOODS:
			var mode: String = reg["transport"].get(g, "auto")
			var box := HBoxContainer.new()
			box.add_child(IconView.make("good", g, 22))
			var b := _btn("own" if mode == "auto" else "firm", {"type": "transport", "good": g, "mode": "firm" if mode == "auto" else "auto"}, true, Region.good_name(g) + (": own trucks" if mode == "auto" else ": hired firm"))
			box.add_child(b)
			flow.add_child(box)
	var so: Array = reg["standing"]
	if not so.is_empty():
		var o := _card("08:00", "clock")
		Tip.on(o.get_child(0), "Daily orders, every day at 08:00")
		for e in so:
			var r := _row(o)
			r.add_child(IconView.make("good", e["good"], 22))
			r.add_child(Tip.on(UITheme.label("%s%d  %s" % ["+" if e["dir"] == "in" else "-", int(e["qty"]), Region.NODES[e["node"]]["name"]], 15), "Buy daily from" if e["dir"] == "in" else "Sell daily to"))
			r.add_child(_btn("Stop", {"type": "standing_cancel", "id": e["id"]}, true, "Cancel this daily order"))


func _ship_row(parent: Control, s: Dictionary) -> void:
	var p := PanelContainer.new()
	p.theme_type_variation = "Tile"
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			selected_ship = s["id"]
			selected_node = ""
			_rebuild())
	parent.add_child(p)
	Tip.on(p, ("Import from " if s["dir"] == "in" else "Export to ") + Region.NODES[s["node"]]["name"] + ": " + STATUS_TEXT[s["status"]].to_lower() + ", arrives in " + Region.time_text(_ship_eta(s)), _cargo_rows(s["cargo"]))
	var v := VBoxContainer.new()
	p.add_child(v)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	v.add_child(r)
	r.add_child(IconView.make("dot", "", 16, STATUS_COLOR[s["status"]]))
	r.add_child(IconView.make("truck", "", 24, DIR_COLOR["hub"] if s["mode"] == "hub" else DIR_COLOR[s["dir"]]))
	for g in s["cargo"]:
		r.add_child(IconView.make("good", g, 22))
	var nm: String = Region.NODES[s["node"]]["name"]
	r.add_child(UITheme.label(nm, 15))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(sp)
	r.add_child(UITheme.label(Region.time_text(_ship_eta(s)), 15, STATUS_COLOR[s["status"]].darkened(0.1)))
	var frac: float = float(s["dist"]) / maxf(1.0, float(s["deliver_km"] if not s["delivered"] else s["total"]))
	_bar(v, frac, STATUS_COLOR[s["status"]], 380)


func _cargo_rows(cargo: Dictionary) -> Array:
	var rows := []
	for g in cargo:
		rows.append([g, Region.good_name(g), "%d" % int(cargo[g])])
	return rows


func _node_panel(id: String) -> void:
	var def: Dictionary = Region.NODES[id]
	var nd: Dictionary = state["region"]["nodes"][id]
	var reg: Dictionary = state["region"]
	var wh: Dictionary = state["biz"]["warehouse"]
	var can_trade: bool = wh["mode"] != "npc"
	var c := _card()
	var h := _row(c)
	h.add_child(IconView.make("place", def["type"], 44))
	var hv := VBoxContainer.new()
	h.add_child(hv)
	hv.add_child(UITheme.label(def["name"], 24))
	var hours := Region.hours("village", id)
	hv.add_child(Tip.on(UITheme.chip("clock", "%s  ·  %d km" % [Region.time_text(hours), int(Region.poly_length(Region.route("village", id)))], 14, UITheme.MUTED), "Drive time · distance from the village"))
	var sp0 := Control.new()
	sp0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp0)
	var back := UITheme.ibtn("cross", "", true, true, 13)
	back.pressed.connect(_back)
	Tip.on(back, "Back")
	h.add_child(back)
	if nd["event"] != "":
		c.add_child(Tip.on(UITheme.chip("warn", nd["event"], 14, UITheme.WARN), "Local event: moves prices here"))
	if not can_trade:
		c.add_child(Tip.on(UITheme.chip("lock", "Depot private", 14, UITheme.WARN), "The depot's private owner trades, not you"))

	var sells: Dictionary = nd["sells"]
	if not sells.is_empty():
		var bc := _card("Buy", "down")
		Tip.on(bc.get_child(0), "Goods you can buy here")
		for g in sells:
			var e: Dictionary = sells[g]
			_trade_tile(bc, id, g, "in", e["p"], e["trend"], e["landed"], "> $%.2f" % e["landed"], e["avail"], can_trade and g in Region.DEPOT_GOODS)
	var buys: Dictionary = nd["buys"]
	if not buys.is_empty():
		var sc := _card("Sell", "up")
		Tip.on(sc.get_child(0), "Goods they buy from you")
		for g in buys:
			var e2: Dictionary = buys[g]
			var have: float = wh["stock"].get(g, 0.0)
			_trade_tile(sc, id, g, "out", e2["p"], e2["trend"], e2["net"], "> $%.2f   ·   %d" % [e2["net"], int(have)], e2["want"], can_trade, have)
	var tc := _card()
	var hub: Dictionary = reg["hub"]
	var tr2 := _row(tc, 12)
	tr2.add_child(Tip.on(UITheme.chip("truck", "30:  ~%s" % UITheme.money(Region.firm_fee(hours, 30.0)), 14, UITheme.MUTED), "Hired firm: cost to haul 30"))
	if not hub.is_empty():
		tr2.add_child(Tip.on(UITheme.chip("house", "%d/%d  ~%s  %s" % [hub["free"], hub["trucks"], UITheme.money(hub["rate"] * hours * 2.0), Region.time_text(hours * 2.0)], 14, UITheme.MUTED), "Own trucks free · round-trip cost · round-trip time"))


func _trade_tile(parent: Control, id: String, g: String, dir: String, price: float, trend: float, _ref: float, sub: String, room: int, enabled: bool, have := 1e9) -> void:
	var p := PanelContainer.new()
	p.theme_type_variation = "Tile"
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	v.add_child(r)
	var dc := _deal_color(g, id, dir)
	r.add_child(Tip.on(IconView.make("dot", "", 16, dc), "Best deal around" if dc == UITheme.GOOD else ("Poor deal" if dc == UITheme.BAD else "Okay deal")))
	r.add_child(IconView.make("good", g, 28))
	var nm := UITheme.label(Region.good_name(g), 17)
	nm.custom_minimum_size.x = 120
	r.add_child(nm)
	r.add_child(Tip.on(UITheme.label("$%.2f" % price, 18), "Their price" if dir == "in" else "They pay"))
	var arrow := Control.new()
	arrow.custom_minimum_size = Vector2(16, 16)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow.draw.connect(func(): Icons.arrow_trend(arrow, Vector2(8, 8), 6.0, trend, dir == "out"))
	Tip.on(arrow, "Price since yesterday")
	r.add_child(arrow)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(sp)
	_bar(r, room / 200.0, UITheme.ACCENT.lightened(0.3), 50)
	Tip.on(r.get_child(r.get_child_count() - 1), ("For sale: %d" if dir == "in" else "They want: %d") % room)
	v.add_child(Tip.on(UITheme.chip("truck", sub, 13, UITheme.MUTED), "Price at your door, with transport" if dir == "in" else "What you keep after transport · in stock"))
	if not g in Region.DEPOT_GOODS:
		v.add_child(Tip.on(UITheme.chip("bolt", "auto", 13, UITheme.MUTED), "Plants order this themselves"))
		return
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 6)
	v.add_child(br)
	var verb := "+" if dir == "in" else "-"
	for q in [10, 30]:
		br.add_child(_btn("%s%d" % [verb, q], {"type": "trade", "node": id, "good": g, "qty": q, "dir": dir}, enabled and room >= q and have >= q,
			"~" + UITheme.money(price * q)))
	var standing := false
	for o in state["region"]["standing"]:
		if o["node"] == id and o["good"] == g and o["dir"] == dir:
			standing = true
	var sa := {"type": "standing", "node": id, "good": g, "qty": 20, "dir": dir}
	if standing:
		br.add_child(_btn("Stop daily", sa, enabled, "Cancel the daily order"))
	else:
		var db := _btn("Daily %s20" % verb, {}, enabled, "Every day at 08:00")
		db.pressed.connect(func(): stamp.emit({"icon": g, "title": Region.NODES[id]["name"], "lines": [["clock", "08:00"], [g, "%s20  ~%s" % [verb, UITheme.money(price * 20)]]]}, sa))
		br.add_child(db)


func _back() -> void:
	selected_node = ""
	selected_ship = -1
	_rebuild()


func _ship_panel(sid: int) -> void:
	var s: Dictionary = {}
	for x in _ships():
		if x["id"] == sid:
			s = x
	var c := _card()
	var h := _row(c)
	h.add_child(IconView.make("truck", "", 40, DIR_COLOR["hub"] if s["mode"] == "hub" else DIR_COLOR[s["dir"]]))
	h.add_child(Tip.on(UITheme.sym("down" if s["dir"] == "in" else "up", 22), "Import" if s["dir"] == "in" else "Export"))
	h.add_child(UITheme.label(Region.NODES[s["node"]]["name"], 22))
	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp1)
	var back := UITheme.ibtn("cross", "", true, true, 13)
	back.pressed.connect(_back)
	Tip.on(back, "Back")
	h.add_child(back)
	var cr := _row(c, 14)
	for g in s["cargo"]:
		cr.add_child(Tip.on(UITheme.chip(g, "%d" % int(s["cargo"][g]), 17), Region.good_name(g)))
	var st: String = s["status"]
	var sr := _row(c)
	sr.add_child(IconView.make("dot", "", 18, STATUS_COLOR[st]))
	sr.add_child(Tip.on(UITheme.chip("clock", "%s  %s" % [STATUS_TEXT[st], Region.time_text(_ship_eta(s))], 17, STATUS_COLOR[st].darkened(0.15)), "Status · time to arrival"))
	if s["delay_text"] != "":
		c.add_child(Tip.on(UITheme.chip("warn", s["delay_text"], 14, UITheme.WARN), "Why it's late"))
	var mr := _row(c, 14)
	mr.add_child(Tip.on(UITheme.chip("coin", UITheme.money(s["value"]), 16), "Value of the cargo"))
	mr.add_child(Tip.on(UITheme.chip("truck", UITheme.money(s["fee"]), 16), "Transport fee"))
	mr.add_child(Tip.on(UITheme.chip(Sym.BIZ_ICON.get(s["owner_name"], "person"), s["owner_name"], 15, UITheme.MUTED), "Whose order"))
