## A stroke animation and the stroke types it plays. Where its racket meets the ball (the racket's
## sweet spot at the animation's `hit` marker) follows from the animation on the player's body
## (see Model.get_contact_point).
class_name StrokeClip
extends Resource

## How the feet stand to the net at contact: OPEN side by side, the chest turned against the hips,
## CLOSED the front foot stepped in toward the ball, the hips turned along. ANY plays for both.
enum Stance { ANY, OPEN, CLOSED }

## Animation in the player AnimationLibrary. Must have a `hit` marker
## and must be an input of the StrokeSelect transition in the player AnimationTree.
@export var animation: StringName
## Stroke types this clip can play.
@export var stroke_types: Array[Stroke.StrokeType] = []
## Whether this clip returns a serve: a returner swings it instead of the other clips of its types.
@export var returns_serve: bool = false
## The stance this clip is hit in.
@export var stance: Stance = Stance.ANY
## Which of the player's versions of the stroke this clip belongs to, from 0: a player who hits a
## stroke in several ways picks one for every ball (see Model.update_stance). The clips of one
## version are the stroke at different heights.
@export var version: int = 0


func supports(stroke_type: Stroke.StrokeType) -> bool:
	return stroke_type in stroke_types


func has_stance(wanted: Stance) -> bool:
	return stance == Stance.ANY or stance == wanted


## Whether this clip plays in the same situations as `other`, so that a player's own one replaces it
## (at whatever contact height).
func replaces(other: StrokeClip) -> bool:
	return (
		returns_serve == other.returns_serve
		and (stance == Stance.ANY or stance == other.stance)
		and other.stroke_types.all(supports)
	)
