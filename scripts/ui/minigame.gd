class_name MiniGame
extends Control
## Small hands-on moments instead of plain button presses:
##   stamp:  drag the stamp onto the form to approve it (builds, contracts, decisions)
##   ribbon: drag the scissors across the ribbon to open a new building
##   talk:   haggle a manager's wage with the slider, then stamp the contract

signal action(a: Dictionary)
signal closed

var mode := ""
var form := {}
var pending := {}
var cand := {}
var biz_id := ""
var _canvas: Control
var _done := false
var _t := 0.0
var _shake := 0.0
var _cut_from := Vector2.INF
var _cut_at := -1.0
var _confetti: Array = []
var _offer := 0.0
var _talk_box: Control
var _slider: HSlider
var _deal: Button
var _offer_l: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.1, 0.2, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_input_canvas)
	_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(_canvas)
	_talk_box = PanelContainer.new()
	add_child(_talk_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_talk_box.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	h.add_child(Tip.on(UITheme.sym("coin", 28), "Your wage offer per day"))
	_slider = HSlider.new()
	_slider.custom_minimum_size = Vector2(320, 28)
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.step = 1.0
	_slider.value_changed.connect(func(x): _offer = x; _offer_l.text = UITheme.money(x) + "/d"; _deal.disabled = Council.offer_mood(cand, _offer) < 0.0; _canvas.queue_redraw())
	h.add_child(Tip.on(_slider, "Drag to change the offer"))
	_offer_l = UITheme.label("", 22)
	_offer_l.custom_minimum_size.x = 90
	h.add_child(_offer_l)
	var bh := HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 12)
	v.add_child(bh)
	var no := UITheme.ibtn("cross", "", true)
	no.pressed.connect(close_game)
	Tip.on(no, "Walk away")
	bh.add_child(no)
	_deal = UITheme.ibtn("hand", "Deal", false, true, 18)
	_deal.pressed.connect(_talk_deal)
	Tip.on(_deal, "Offer this wage")
	bh.add_child(_deal)


func busy() -> bool:
	return visible


func stamp(f: Dictionary, a: Dictionary) -> void:
	mode = "stamp"
	form = f
	pending = a
	_start()


func ribbon(lot_id: String, what: String) -> void:
	mode = "ribbon"
	pending = {"type": "ribbon", "lot": lot_id}
	form = {"icon": what}
	_cut_from = Vector2.INF
	_cut_at = -1.0
	_confetti = []
	_start()


func talk(c: Dictionary, b_id: String, b_name: String) -> void:
	mode = "talk"
	cand = c
	biz_id = b_id
	form = {"title": b_name}
	_slider.min_value = roundf(c["ask"] * 0.6)
	_slider.max_value = roundf(c["ask"] * 1.25)
	_slider.value = roundf(c["ask"] * 0.75)
	_offer = _slider.value
	_offer_l.text = UITheme.money(_offer) + "/d"
	_deal.disabled = Council.offer_mood(cand, _offer) < 0.0
	_start()


func _start() -> void:
	_done = false
	_t = 0.0
	visible = true
	_talk_box.visible = mode == "talk"
	if mode == "talk":
		_talk_box.reset_size()
		_talk_box.position = Vector2((size.x - _talk_box.size.x) * 0.5, size.y * 0.5 + 150)
	_canvas.queue_redraw()


func close_game() -> void:
	if visible:
		visible = false
		closed.emit()


func _talk_deal() -> void:
	var c := cand
	stamp({"icon": "person", "title": c["name"], "lines": [["dot:" + c["trait"], Council.TRAIT_NAME[c["trait"]]], ["coin", UITheme.money(_offer) + "/d"], [Sym.BIZ_ICON.get(biz_id, "house"), form["title"]]]},
		{"type": "hire", "biz": biz_id, "cand": c["id"], "offer": _offer})


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_shake = maxf(0.0, _shake - delta * 3.0)
	for p in _confetti:
		p["v"].y += 500.0 * delta
		p["p"] += p["v"] * delta
	if mode == "ribbon" and _cut_at >= 0.0 and _t - _cut_at > 1.3:
		_finish()
	if mode == "stamp" and _done and _t > 0.5:
		_finish()
	_canvas.queue_redraw()


func _finish() -> void:
	var a := pending
	pending = {}
	visible = false
	if not a.is_empty():
		action.emit(a)
	closed.emit()


func _paper_rect() -> Rect2:
	var sz := Vector2(480, 560)
	return Rect2((size - sz) * 0.5 + Vector2(sin(_shake * 40.0) * _shake * 10.0, 0), sz)


func _box_rect() -> Rect2:
	var r := _paper_rect()
	return Rect2(r.position + Vector2(r.size.x * 0.5 - 90, r.size.y - 190), Vector2(180, 140))


func _ribbon_y() -> float:
	return size.y * 0.5


func _input_canvas(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		close_game()
		return
	match mode:
		"stamp":
			if _done:
				return
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				if _box_rect().grow(20).has_point(e.position):
					_done = true
					_t = 0.0
					form["at"] = e.position
				else:
					_shake = 1.0
		"ribbon":
			if _cut_at >= 0.0:
				return
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
				_cut_from = e.position if e.pressed else Vector2.INF
			elif e is InputEventMouseMotion and _cut_from != Vector2.INF:
				var y := _ribbon_y()
				if (_cut_from.y - y) * (e.position.y - y) < 0.0 and absf(e.position.x - size.x * 0.5) < 260.0:
					_cut_at = _t
					for i in 60:
						_confetti.append({"p": Vector2(size.x * 0.5 + randf_range(-60, 60), y), "v": Vector2(randf_range(-300, 300), randf_range(-520, -180)),
							"c": Color.from_hsv(randf(), 0.7, 1.0), "s": randf_range(4, 9)})
				_canvas.queue_redraw()


func _draw_canvas() -> void:
	var font := get_theme_default_font()
	var mouse := _canvas.get_local_mouse_position()
	match mode:
		"stamp":
			var r := _paper_rect()
			_canvas.draw_rect(Rect2(r.position + Vector2(8, 10), r.size), Color(0, 0, 0, 0.2))
			_canvas.draw_rect(r, Color("fbf7ec"))
			_canvas.draw_rect(Rect2(r.position, Vector2(r.size.x, 10)), Color("4f7fc4"))
			Sym.draw(_canvas, form.get("icon", "paper"), r.position + Vector2(r.size.x * 0.5, 80), 44)
			var title: String = form.get("title", "")
			var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			_canvas.draw_string(font, r.position + Vector2((r.size.x - tw) * 0.5, 168), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UITheme.INK)
			var y := 220.0
			for ln in form.get("lines", []):
				var ic: String = ln[0]
				if ic.begins_with("dot:"):
					_canvas.draw_circle(r.position + Vector2(90, y), 13, Council.TRAIT_COLOR[ic.substr(4)])
				else:
					Sym.draw(_canvas, ic, r.position + Vector2(90, y), 15)
				_canvas.draw_string(font, r.position + Vector2(120, y + 9), ln[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UITheme.INK)
				y += 46.0
			var br := _box_rect()
			_canvas.draw_dashed_line(br.position, br.position + Vector2(br.size.x, 0), UITheme.MUTED, 2.0, 8.0)
			_canvas.draw_dashed_line(br.position + Vector2(0, br.size.y), br.end, UITheme.MUTED, 2.0, 8.0)
			_canvas.draw_dashed_line(br.position, br.position + Vector2(0, br.size.y), UITheme.MUTED, 2.0, 8.0)
			_canvas.draw_dashed_line(br.position + Vector2(br.size.x, 0), br.end, UITheme.MUTED, 2.0, 8.0)
			if _done:
				var at: Vector2 = form.get("at", br.get_center())
				var k := clampf(_t / 0.12, 0.0, 1.0)
				var rad := lerpf(90.0, 58.0, k)
				_canvas.draw_arc(at, rad, 0, TAU, 40, Color(0.85, 0.2, 0.2, 0.85), 7.0, true)
				_canvas.draw_arc(at, rad - 12, 0, TAU, 40, Color(0.85, 0.2, 0.2, 0.6), 3.0, true)
				Sym.draw(_canvas, "check", at, rad * 0.55, Color(0.85, 0.2, 0.2, 0.9))
			else:
				var bob := sin(_t * 5.0) * 4.0
				Sym.draw(_canvas, "stamp", mouse + Vector2(0, -30 + bob), 40)
		"ribbon":
			var y := _ribbon_y()
			var cx := size.x * 0.5
			for sx in [-280.0, 280.0]:
				_canvas.draw_rect(Rect2(Vector2(cx + sx - 10, y - 120), Vector2(20, 300)), Color("d8c3a5"))
				_canvas.draw_circle(Vector2(cx + sx, y - 124), 16, Color("f2c94c"))
			var cut := _cut_at >= 0.0
			var fall := clampf((_t - _cut_at) * 1.6, 0.0, 1.0) if cut else 0.0
			var red := Color("d9342b")
			if not cut:
				_canvas.draw_line(Vector2(cx - 280, y), Vector2(cx + 280, y), red, 18.0)
				_canvas.draw_colored_polygon(PackedVector2Array([Vector2(cx, y), Vector2(cx - 50, y - 34), Vector2(cx - 50, y + 34)]), red.darkened(0.1))
				_canvas.draw_colored_polygon(PackedVector2Array([Vector2(cx, y), Vector2(cx + 50, y - 34), Vector2(cx + 50, y + 34)]), red.darkened(0.1))
				_canvas.draw_circle(Vector2(cx, y), 14, red.darkened(0.25))
			else:
				_canvas.draw_line(Vector2(cx - 280, y), Vector2(cx - 280 + 270 * cos(fall * 1.3), y + 270 * sin(fall * 1.3)), red, 18.0)
				_canvas.draw_line(Vector2(cx + 280, y), Vector2(cx + 280 - 270 * cos(fall * 1.3), y + 270 * sin(fall * 1.3)), red, 18.0)
			Sym.draw(_canvas, form.get("icon", "house"), Vector2(cx, y - 200), 70)
			for p in _confetti:
				_canvas.draw_rect(Rect2(p["p"], Vector2(p["s"], p["s"] * 0.6)), p["c"])
			if not cut:
				Sym.draw(_canvas, "scissors", mouse, 34)
				if _cut_from != Vector2.INF:
					_canvas.draw_line(_cut_from, mouse, Color(1, 1, 1, 0.5), 3.0)
		"talk":
			var c := Vector2(size.x * 0.5, size.y * 0.5 - 60)
			var pr := Rect2(c - Vector2(260, 200), Vector2(520, 360))
			_canvas.draw_rect(pr, Color(0.97, 0.98, 1.0))
			var mood := Council.offer_mood(cand, _offer)
			var col: Color = Council.TRAIT_COLOR.get(cand.get("trait", "careful"), UITheme.ACCENT)
			_canvas.draw_circle(c + Vector2(0, -40), 90, col)
			_canvas.draw_circle(c + Vector2(-30, -60), 10, Color.WHITE)
			_canvas.draw_circle(c + Vector2(30, -60), 10, Color.WHITE)
			var mc := c + Vector2(0, -10)
			if mood >= 0.35:
				_canvas.draw_arc(mc + Vector2(0, -12), 34, 0.4, PI - 0.4, 16, Color.WHITE, 7.0, true)
			elif mood >= 0.0:
				_canvas.draw_line(mc + Vector2(-28, 10), mc + Vector2(28, 10), Color.WHITE, 7.0)
			else:
				_canvas.draw_arc(mc + Vector2(0, 40), 30, PI + 0.5, TAU - 0.5, 16, Color.WHITE, 7.0, true)
			var nm := "%s  ·  %s" % [cand.get("name", ""), Council.TRAIT_NAME.get(cand.get("trait", ""), "")]
			var tw2 := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			_canvas.draw_string(font, Vector2(c.x - tw2 * 0.5, c.y + 90), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UITheme.INK)
			var ask := "%s/d ?" % UITheme.money(cand.get("ask", 0.0))
			var tw3 := font.get_string_size(ask, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			_canvas.draw_string(font, Vector2(c.x - tw3 * 0.5, c.y + 125), ask, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UITheme.MUTED)
