## "Skip" with the button for it, shown during the breaks of a match (see MatchManager): the
## confirm button of the menus (Space, Enter or A) ends the break.
class_name SkipPrompt
extends MarginContainer

signal skipped

## Seconds before a break can be skipped, so that a late stroke of the point does not skip it
@export_range(0.0, 3.0, 0.1, "suffix:s") var guard_time: float = 1.0

@onready var _keyboard_icon: TextureRect = %KeyboardIcon
@onready var _gamepad_icon: TextureRect = %GamepadIcon
@onready var _guard_timer: Timer = $GuardTimer


func _ready() -> void:
	_guard_timer.timeout.connect(show)
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		close()
		skipped.emit()


## A break begins: it can be skipped once the guard time is over.
func open() -> void:
	var has_gamepad: bool = not Input.get_connected_joypads().is_empty()
	_gamepad_icon.visible = has_gamepad
	_keyboard_icon.visible = not has_gamepad
	_guard_timer.start(maxf(guard_time, 0.01))


func close() -> void:
	_guard_timer.stop()
	hide()
