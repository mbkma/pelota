## One stroke of the player in a rally drill (see Drill.steps), and where the partner plays the ball
## after it. Places on the court are given as in Drill.
class_name DrillStep
extends Resource

## What to do, shown before the stroke
@export var text: String
## The stroke that counts
@export var shot: Drill.Shot = Drill.Shot.ANY
## The mat to hit on the other side; for a serve in the box of a serve from the right side
@export var zone: Rect2

@export_group("Reply")
## Where the partner's ball bounces
@export var reply: Vector2 = Vector2(0.0, 8.5)
@export_range(10.0, 35.0, 0.5, "suffix:m/s") var reply_speed: float = 23.0
## Height the partner's ball passes the net cord by
@export_range(0.1, 2.0, 0.05, "suffix:m") var reply_clearance: float = 0.6


## This step for a point that starts from the left side instead of the right one
func mirrored() -> DrillStep:
	var step: DrillStep = duplicate()
	step.zone.position.x = -zone.end.x
	step.reply.x = -reply.x
	return step
