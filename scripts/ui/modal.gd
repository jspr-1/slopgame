class_name Modal
extends Control
## A dimmed full-screen layer with one paper card in the middle and a round close button.
## While any Modal is open the clock stops and the mouse is free.

signal closed

var card: PanelContainer
var body: VBoxContainer
var closable := true


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.05, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	card = UiKit.card()
	center.add_child(card)
	var outer := UiKit.vbox(12)
	card.add_child(outer)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_END
	outer.add_child(top)
	_top = top
	body = UiKit.vbox(14)
	outer.add_child(body)


var _top: HBoxContainer


func _ready() -> void:
	if closable:
		var x := IconButton.make("cross", 44, close)
		_top.add_child(x)


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if closable and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_E, KEY_M]:
		get_viewport().set_input_as_handled()
		close()
