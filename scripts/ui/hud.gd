class_name HUD
extends Control
## Always-on screen info: clock, treasury, population, prompts and news toasts.

var _clock: Label
var _money: Label
var _pop: Label
var _happy: Label
var _cargo: Label
var _prompt: PanelContainer
var _prompt_label: Label
var _toasts: VBoxContainer
var _help: PanelContainer
var _host_info: Label
var _carry: PanelContainer
var _carry_label: Label
var _seen_events := 0
var _first_state := true

const HELP := "WASD  walk      Shift  run      Space  jump\nE  use / interact (hold on valves and work sites)\nQ  close a valve      G  put down what you carry\nM  map: the village and the country, cargo on the road\nEsc  free the mouse / close      F1  this help\nF2  render scale (faster)\n\nTown Hall desk: mayor's dashboard (stats, taxes, utilities, building)\nTown Hall table: planning table (zones, roads, hookups)\nShop counter, depot door, farm barn: run that business\nUtility plants: walk in and run the machines by hand"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := PanelContainer.new()
	top.theme_type_variation = "Hud"
	top.position = Vector2(20, 20)
	add_child(top)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	top.add_child(v)
	_clock = UITheme.label("Day 1 07:00", 20)
	_money = UITheme.label("Treasury $0", 17)
	_pop = UITheme.label("Population 0", 17)
	_happy = UITheme.label("Happiness 0%", 17)
	_cargo = UITheme.label("", 15, UITheme.MUTED)
	for l in [_clock, _money, _pop, _happy, _cargo]:
		v.add_child(l)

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
	_carry_label = UITheme.label("", 17, UITheme.INK)
	_carry.add_child(_carry_label)
	_carry.visible = false
	add_child(_carry)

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
	hv.add_child(UITheme.label("Controls", 18))
	hv.add_child(UITheme.label(HELP, 15, UITheme.MUTED))
	_host_info = UITheme.label("", 15, UITheme.ACCENT)
	hv.add_child(_host_info)
	add_child(_help)
	_help.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_help.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	get_tree().create_timer(25.0).timeout.connect(func(): _help.visible = false)


func set_host_info(addresses: Array, port: int) -> void:
	_host_info.text = "\nYou are hosting. Friends join with:\n%s   (port %d)" % ["  or  ".join(addresses), port]


func toggle_help() -> void:
	_help.visible = not _help.visible


func set_prompt(text: String) -> void:
	_prompt.visible = text != ""
	if _prompt_label.text != text:
		_prompt_label.text = text
		_prompt.reset_size()
		_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 140)


func set_carry(text: String) -> void:
	_carry.visible = text != ""
	_carry_label.text = text
	_carry.reset_size()
	_carry.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 200)


func toast(text: String, seconds := 7.0) -> void:
	var p := PanelContainer.new()
	p.theme_type_variation = "Toast"
	var l := UITheme.label(text, 15, Color.WHITE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 420
	p.add_child(l)
	_toasts.add_child(p)
	while _toasts.get_child_count() > 5:
		_toasts.get_child(0).free()
	var tw := p.create_tween()
	tw.tween_interval(seconds)
	tw.tween_property(p, "modulate:a", 0.0, 0.8)
	tw.tween_callback(p.queue_free)


func update_state(s: Dictionary) -> void:
	_clock.text = "%s   %s" % [s["clock"], ("(%dx speed)" % int(s["speed"])) if s["speed"] > 1.0 else ""]
	_money.text = "Treasury  " + UITheme.money(s["treasury"])
	_pop.text = "Population  %d / %d     Jobs  %d / %d" % [s["pop"], s["cap"], s["employed"], s["jobs_total"]]
	_happy.text = "Happiness  %d%%" % int(s["happiness"] * 100)
	_happy.add_theme_color_override("font_color", UITheme.GOOD if s["happiness"] > 0.55 else (UITheme.WARN if s["happiness"] > 0.35 else UITheme.BAD))
	var ships: Array = s.get("region", {}).get("ships", [])
	var late := ships.filter(func(x): return x["status"] != "ok").size()
	_cargo.text = "Cargo on the road  %d%s     [M] map" % [ships.size(), ("  (%d delayed)" % late) if late > 0 else ""]
	_cargo.add_theme_color_override("font_color", UITheme.WARN if late > 0 else UITheme.MUTED)
	var ev: Array = s["events"]
	if _first_state:
		_first_state = false
		if not ev.is_empty():
			_seen_events = int(ev[ev.size() - 1]["n"])
			toast(ev[ev.size() - 1]["text"])
		return
	for e in ev:
		if int(e["n"]) > _seen_events:
			toast("%s  %s" % [e["t"], e["text"]])
	if not ev.is_empty():
		_seen_events = maxi(_seen_events, int(ev[ev.size() - 1]["n"]))
