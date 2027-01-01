## The picture of an input device that does what an InputHint asks for, again and again.
@abstract class_name DevicePicture
extends Control

## Buttons the lesson does not need are this pale.
const UNUSED := Color(1.0, 1.0, 1.0, 0.45)

var hint: InputHint:
	set(value):
		hint = value
		_time = 0.0
		if hint and is_node_ready():
			_mark_used()
			_show(0.0)

var _time: float = 0.0


func _ready() -> void:
	if hint:
		_mark_used()


func _process(delta: float) -> void:
	if hint and is_visible_in_tree():
		_time += delta
		_show(_time)


## Shows which buttons the hint needs.
@abstract func _mark_used() -> void

## Shows the device `time` seconds into the hint.
@abstract func _show(time: float) -> void
