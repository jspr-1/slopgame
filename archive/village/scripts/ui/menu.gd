class_name Menu
extends Control
## Start screen: pick a name, then host a game or join a friend by IP.

signal host_pressed(player_name: String, port: int)
signal join_pressed(player_name: String, ip: String, port: int)

var _name: LineEdit
var _ip: LineEdit
var _port: LineEdit
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("8fc3ee")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UITheme.label("Village Mayors", 44))
	v.add_child(UITheme.label("Run a small town together: walk its streets, grow its economy.", 16, UITheme.MUTED))
	v.add_child(HSeparator.new())
	v.add_child(UITheme.label("Your name", 15, UITheme.MUTED))
	_name = LineEdit.new()
	_name.text = Net.player_name if Net.player_name != "Mayor" else "Mayor " + str(randi() % 90 + 10)
	_name.max_length = 20
	v.add_child(_name)
	var host := Button.new()
	host.text = "Host a new village"
	host.custom_minimum_size.y = 48
	host.pressed.connect(func(): host_pressed.emit(_name.text.strip_edges(), _port_value()))
	v.add_child(host)
	var halls := HBoxContainer.new()
	halls.add_theme_constant_override("separation", 8)
	v.add_child(halls)
	var hall := Button.new()
	hall.text = "City Hall"
	hall.custom_minimum_size.y = 40
	hall.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hall.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/city_hall.tscn"))
	halls.add_child(hall)
	# the same hall staffed by the ready-made character pack
	var hall_b := Button.new()
	hall_b.text = "City Hall B"
	hall_b.custom_minimum_size.y = 40
	hall_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hall_b.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/city_hall_kit.tscn"))
	halls.add_child(hall_b)
	v.add_child(HSeparator.new())
	v.add_child(UITheme.label("Join a friend on your network (their IP is shown on their screen)", 15, UITheme.MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_ip = LineEdit.new()
	_ip.placeholder_text = "192.168.1.23"
	_ip.text = "127.0.0.1"
	_ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_ip)
	var join := Button.new()
	join.text = "  Join  "
	join.pressed.connect(func(): join_pressed.emit(_name.text.strip_edges(), _ip.text.strip_edges(), _port_value()))
	row.add_child(join)
	var prow := HBoxContainer.new()
	v.add_child(prow)
	prow.add_child(UITheme.label("Port  ", 15, UITheme.MUTED))
	_port = LineEdit.new()
	_port.text = str(Net.DEFAULT_PORT)
	_port.custom_minimum_size.x = 110
	prow.add_child(_port)
	_status = UITheme.label("", 15, UITheme.BAD)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)


func _port_value() -> int:
	var p := _port.text.to_int()
	return p if p > 1024 and p < 65536 else Net.DEFAULT_PORT


func set_status(text: String, good := false) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", UITheme.ACCENT if good else UITheme.BAD)
