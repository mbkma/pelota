## A stroke animation and the stroke types it plays. Where its racket meets the ball (the racket's
## sweet spot at the animation's `hit` marker) follows from the animation on the player's body
## (see Model.get_contact_point).
class_name StrokeClip
extends Resource

## How the feet stand to the net at contact: OPEN side by side, the chest turned against the hips,
## CLOSED the front foot stepped in toward the ball, the hips turned along. ANY plays for both.
## RUNNING is hit at full speed, far out to the side, the player running on through the ball.
enum Stance { ANY, OPEN, CLOSED, RUNNING }

## Animation in the player AnimationLibrary. Must have a `hit` marker
## and must be an input of the StrokeSelect transition in the player AnimationTree.
@export var animation: StringName
## Stroke types this clip can play.
@export var stroke_types: Array[Stroke.StrokeType] = []
## The stance this clip is hit in.
@export var stance: Stance = Stance.ANY
## Which of the player's versions of the stroke this clip belongs to, from 0: a player who hits a
## stroke in several ways picks one for every ball (see Model.update_stance). The clips of one
## version are the stroke at different heights.
@export var version: int = 0
## Seconds after contact until the player recovers from the stroke, if it takes longer than usual:
## one who stretched or slid far for the ball first comes to a stop and pushes off again, on the
## legs of the clip.
@export_range(0.0, 1.5, 0.05, "suffix:s") var recovery_time: float = 0.0


func supports(stroke_type: Stroke.StrokeType) -> bool:
	return stroke_type in stroke_types


func has_stance(wanted: Stance) -> bool:
	return stance == wanted or stance == Stance.ANY and wanted != Stance.RUNNING


## Whether this clip plays in the same situations as `other`, so that a player's own one replaces it
## (at whatever contact height).
func replaces(other: StrokeClip) -> bool:
	return has_stance(other.stance) and other.stroke_types.all(supports)
