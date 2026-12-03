class_name HUD
extends Control
## Always-on screen info: a few icons and numbers, prompts and news toasts.

var _stats: VBoxContainer
var _prompt: PanelContainer
var _prompt_label: Label
var _toasts: VBoxContainer
var _help: PanelContainer
var _host_info: Label
var _carry: PanelContainer
var _carry_box: HBoxContainer
var _paper: PanelContainer
var _seen_events := 0
var _first_state := true
var _t := 0.0

const KEYS := [["WASD", "walk"], ["Shift", "run"], ["E", "use"], ["Q", "close"], ["G", "drop"], ["M", "map"], ["N", "paper"], ["Esc", "mouse"], ["F1", "help"], ["F2", "speed"]]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := PanelContainer.new()
	top.theme_type_variation = "Hud"
	top.position = Vector2(20, 20)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 4)
	top.add_child(_stats)

	var cross := Control.new()
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.draw.connect(func(): cross.draw_circle(Vector2.ZERO, 3.0, Color(1, 1, 1, 0.9)); cross.draw_arc(Vector2.ZERO, 4.0, 0, TAU, 20, Color(0, 0, 0, 0.35), 1.0, true))
	add_child(cross)

	_prompt = PanelContainer.new()
	_prompt.theme_type_variation = "Toast"
	_prompt_label = UITheme.label("", 20, Color.WHITE)
	_prompt.add_child(_prompt_label)
	_prompt.visible = false
	add_child(_prompt)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 140)

	_carry = PanelContainer.new()
	_carry.theme_type_variation = "Hud"
	_carry_box = HBoxContainer.new()
	_carry.add_child(_carry_box)
	_carry.visible = false
	add_child(_carry)

	_paper = PanelContainer.new()
	_paper.theme_type_variation = "Hud"
	_paper.add_child(UITheme.chip("paper", "N", 18, UITheme.INK, 30))
	_paper.visible = false
	add_child(_paper)
	_paper.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_paper.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	_toasts = VBoxContainer.new()
	_toasts.alignment = BoxContainer.ALIGNMENT_END
	_toasts.add_theme_constant_override("separation", 6)
	add_child(_toasts)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 20)
	_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN

	_help = PanelContainer.new()
	_help.theme_type_variation = "Hud"
	var hv := VBoxContainer.new()
	_help.add_child(hv)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	hv.add_child(g)
	for k in KEYS:
		g.add_child(UITheme.label(k[0], 16, UITheme.ACCENT))
		g.add_child(UITheme.label(k[1], 15, UITheme.MUTED))
	_host_info = UITheme.label("", 15, UITheme.ACCENT)
	hv.add_child(_host_info)
	add_child(_help)
	_help.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_help.position.y += 70
	_help.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	get_tree().create_timer(25.0).timeout.connect(func(): _help.visible = false)


func _process(delta: float) -> void:
	_t += delta
	if _paper.visible:
		_paper.modulate.a = 0.75 + 0.25 * sin(_t * 4.0)


func set_host_info(addresses: Array, port: int) -> void:
	_host_info.text = "\n%s : %d" % ["  /  ".join(addresses), port]


func toggle_help() -> void:
	_help.visible = not _help.visible


func set_prompt(text: String) -> void:
	_prompt.visible = text != ""
	if _prompt_label.text != text:
		_prompt_label.text = text
		_prompt.reset_size()
		_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 140)


func set_carry(icon: String, text: String) -> void:
	_carry.visible = text != ""
	for c in _carry_box.get_children():
		c.queue_free()
	if text != "":
		_carry_box.add_child(UITheme.chip(icon, text, 17))
	_carry.reset_size()
	_carry.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 200)


func set_paper(unread: bool) -> void:
	_paper.visible = unread


func toast(text: String, seconds := 7.0, icon := "") -> void:
	var p := PanelContainer.new()
	p.theme_type_variation = "Toast"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	if icon != "":
		var iv := UITheme.sym(icon, 24, Color.WHITE if Sym.color_of(icon) == Sym.INK else Color(0, 0, 0, 0))
		h.add_child(iv)
	var l := UITheme.label(text, 16, Color.WHITE)
	h.add_child(l)
	_toasts.add_child(p)
	while _toasts.get_child_count() > 5:
		_toasts.get_child(0).free()
	var tw := p.create_tween()
	tw.tween_interval(seconds)
	tw.tween_property(p, "modulate:a", 0.0, 0.8)
	tw.tween_callback(p.queue_free)


func update_state(s: Dictionary) -> void:
	for c in _stats.get_children():
		c.queue_free()
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	_stats.add_child(r1)
	r1.add_child(UITheme.chip("clock", s["clock"].substr(s["clock"].find(" ", 4) + 1), 20))
	r1.add_child(UITheme.label("D%d" % s["day"], 17, UITheme.MUTED))
	if s["speed"] > 1.0:
		r1.add_child(UITheme.chip("play", "x%d" % int(s["speed"]), 16, UITheme.ACCENT))
	var b: Dictionary = s["budget_today"]
	var net := 0.0
	for k in ["income_tax", "sales_tax", "business_tax", "dividends", "utility_bills", "grants"]:
		net += b.get(k, 0.0)
	for k in ["wages", "upkeep", "building", "funding", "utility_imports", "subsidies", "pensions"]:
		net -= b.get(k, 0.0)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	_stats.add_child(r2)
	r2.add_child(UITheme.chip("coin", UITheme.money(s["treasury"]), 18, UITheme.GOOD if s["treasury"] >= 0 else UITheme.BAD))
	r2.add_child(UITheme.label(("+" if net >= 0 else "-") + UITheme.money(absf(net)), 15, UITheme.GOOD if net >= 0 else UITheme.BAD))
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 14)
	_stats.add_child(r3)
	r3.add_child(UITheme.chip("people", "%d/%d" % [s["pop"], s["cap"]], 17))
	var h: float = s["happiness"]
	r3.add_child(UITheme.chip("smile" if h >= 0.5 else "frown", "%d%%" % int(h * 100), 17, UITheme.GOOD if h > 0.55 else (UITheme.WARN if h > 0.35 else UITheme.BAD)))
	var ships: Array = s.get("region", {}).get("ships", [])
	var late := ships.filter(func(x): return x["status"] != "ok").size()
	r3.add_child(UITheme.chip("truck", "%d%s" % [ships.size(), (" (%d!)" % late) if late > 0 else ""], 17, UITheme.WARN if late > 0 else UITheme.INK))
	r3.add_child(UITheme.chip("star", Council.stage_name(s.get("council", {}).get("stage", 0)), 16, UITheme.MUTED))
	var ev: Array = s["events"]
	if _first_state:
		_first_state = false
		if not ev.is_empty():
			_seen_events = int(ev[ev.size() - 1]["n"])
			toast(ev[ev.size() - 1]["text"], 7.0, ev[ev.size() - 1].get("icon", ""))
		return
	for e in ev:
		if int(e["n"]) > _seen_events:
			toast(e["text"], 7.0, e.get("icon", ""))
	if not ev.is_empty():
		_seen_events = maxi(_seen_events, int(ev[ev.size() - 1]["n"]))
