## What the players need to know about the play they are part of (a match or a training).
## The mouse is captured while playing; menus opening over the play show it (see MouseBlocker).
@abstract class_name PlaySession
extends Node


## A notification, unlike _ready, reaches this class also where a session has its own _ready.
func _notification(what: int) -> void:
	if what == NOTIFICATION_READY:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif what == NOTIFICATION_EXIT_TREE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Whether the next shot of `player` is the return of a serve.
@abstract func is_return_of_serve(player: Player) -> bool

## Whether the next serve is a second serve.
@abstract func is_second_serve() -> bool


## Whether the last serve of `player` was missed or a let, and it is about to serve again.
func is_serving_again(_player: Player) -> bool:
	return false


## Where `player` goes to after a point, to play the next one from; null if that is not known.
func get_next_position(_player: Player) -> Variant:
	return null


## Whether the CPU plays as well as the difficulty in the options says, instead of always the same.
func uses_difficulty() -> bool:
	return true


## Where the opponent of `player` stands, the one its shots are played against.
@abstract func get_opponent_position(player: Player) -> Vector3
