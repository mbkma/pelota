## A kind of animations in the animation viewer, found by their names (see AnimationCatalog).
class_name AnimationCategory
extends Resource

@export var title: String = ""
## Names of its animations without the player's (e.g. "forehand_2_up" of Sinner's); * stands for any
## characters
@export var patterns: PackedStringArray = []


func holds(animation_name: String) -> bool:
	for pattern in patterns:
		if animation_name.match(pattern):
			return true
	return false
