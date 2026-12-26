## Motion blur of a swung racket (see MotionStreak): the area its head sweeps over.
class_name RacketStreak
extends MotionStreak

## Half the length (m) of the racket's head, measured along the racket from the sweet spot
const HEAD_REACH: float = 0.15

@export var racket: Racket


func _edges() -> PackedVector3Array:
	if not racket.is_visible_in_tree():
		return []
	var middle: Vector3 = racket.sweet_spot.global_position
	var along: Vector3 = (middle - racket.butt.global_position).normalized() * HEAD_REACH
	return [middle - along, middle + along]
