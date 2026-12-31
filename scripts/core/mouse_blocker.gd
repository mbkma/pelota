## The mouse is only captured while a match or a training is played (see PlaySession): the menus,
## also those opening over the play (see OverlaidWindow.makes_mouse_visible), and tools like the
## animation viewer always have a free mouse, with or without a gamepad.
## With a gamepad connected the play ignores the captured mouse, so that touching it does nothing.
extends Node


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS


## Whether mouse input is ignored
func is_locked() -> bool:
	return (
		Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		and not Input.get_connected_joypads().is_empty()
	)


## Runs after the _input of every scene node (autoloads come first in the tree), so it only
## keeps mouse events from the GUI and the unhandled input.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse and is_locked():
		get_viewport().set_input_as_handled()
