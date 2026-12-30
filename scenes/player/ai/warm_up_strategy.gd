## Shot selection in the warm-up: easy strokes through the middle, safely in, or in a drill
## where the player is to get the ball (see DrillRunner).
class_name WarmUpStrategy
extends PointStrategy

## Forward speed (m/s) of a groundstroke, and how high (m) it passes the net cord
const RALLY_SPEED: float = 23.0
const NET_CLEARANCE: float = 0.6
## Farthest (m) from the middle a groundstroke lands, and how deep (m from the net)
const RALLY_WIDTH: float = 0.8
const RALLY_DEPTH: float = 8.2
const RALLY_TOPSPIN: float = 0.5

## Where on the court the next stroke lands, null for the middle; how fast (m/s) it is and how high
## (m) it passes the net cord
var target: Variant = null
var speed: float = RALLY_SPEED
var net_clearance: float = NET_CLEARANCE


func compute_stroke(step: TrajectoryStep) -> Stroke:
	var stroke: Stroke = super(step)
	stroke.stroke_intent = AiPointContext.ShotIntent.SAFE
	stroke.net_miss = 0.0
	stroke.attack_power = 0.0
	var far_side: float = -signf(_player.global_position.z)
	if stroke.is_lob():
		stroke.stroke_type = stroke.swung_type()
		stroke.apex_height = 0.0
		stroke.stroke_spin.y = RALLY_TOPSPIN
	if stroke.stroke_type == Stroke.StrokeType.BACKHAND_SLICE:
		stroke.stroke_type = Stroke.StrokeType.BACKHAND
		stroke.stroke_spin.y = absf(stroke.stroke_spin.y)
	stroke.stroke_power = speed
	stroke.net_clearance = net_clearance
	stroke.stroke_target = Vector3(
		randf_range(-RALLY_WIDTH, RALLY_WIDTH), 0.0, far_side * RALLY_DEPTH
	)
	if target != null:
		stroke.stroke_target = target
	stroke.intended_stroke_power = stroke.stroke_power
	stroke.intended_stroke_target = stroke.stroke_target
	return stroke


## The shot stays as planned: nobody is played out of position.
func reaim(_stroke: Stroke) -> void:
	pass
