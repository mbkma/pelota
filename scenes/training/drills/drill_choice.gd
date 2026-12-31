## A good answer to the balls of a drill (see Drill.choices): what to play and where to. Any one of
## a drill's choices is right.
class_name DrillChoice
extends Resource

## When to take the ball
enum Take {
	ANY,
	## Stepping in, before it kicks up
	ON_THE_RISE,
}

## Earliness (see ContactWindow) from which on a ball is taken on the rise
const RISING: float = 0.75

@export var shot: Drill.Shot = Drill.Shot.ANY
@export var take: Take = Take.ANY
## Where the ball has to land, for a ball that comes to the player's right side (from its left side
## it is mirrored); without a size anywhere in the court
@export var area: Rect2


## The area for a ball that comes to the left side if `from_left`
func area_for(from_left: bool) -> Rect2:
	var side: Rect2 = area
	if from_left:
		side.position.x = -area.end.x
	return side


## Whether `stroke` is this answer, wherever it lands
func matches(stroke: Stroke) -> bool:
	if take == Take.ON_THE_RISE and stroke.earliness < RISING:
		return false
	return Drill.is_shot(shot, stroke)
