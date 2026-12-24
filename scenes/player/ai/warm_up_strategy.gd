## Shot selection in the warm-up: easy strokes through the middle and serves at half pace, safely
## in.
class_name WarmUpStrategy
extends PointStrategy

## Forward speed (m/s) of a groundstroke, and how high (m) it passes the net cord
const RALLY_SPEED: float = 23.0
const NET_CLEARANCE: float = 0.6
## Farthest (m) from the middle a groundstroke lands, and how deep (m from the net)
const RALLY_WIDTH: float = 0.8
const RALLY_DEPTH: float = 8.2
## Share of the player's serve speed, and where the serve lands (m from the middle, from the net):
## wide of the other player
const SERVE_SPEED_FACTOR: float = 0.72
const SERVE_WIDTH: float = 2.4
const SERVE_DEPTH: float = 5.0


func compute_stroke(step: TrajectoryStep) -> Stroke:
	var stroke: Stroke = super(step)
	stroke.stroke_intent = AiPointContext.ShotIntent.SAFE
	stroke.net_miss = 0.0
	stroke.attack_power = 0.0
	var far_side: float = -signf(_player.global_position.z)
	if stroke.stroke_type == Stroke.StrokeType.SERVE:
		stroke.stroke_power *= SERVE_SPEED_FACTOR
		var box_side: float = -signf(_player.global_position.x)
		stroke.stroke_target = Vector3(box_side * SERVE_WIDTH, 0.0, far_side * SERVE_DEPTH)
	else:
		if stroke.stroke_type == Stroke.StrokeType.BACKHAND_SLICE:
			stroke.stroke_type = Stroke.StrokeType.BACKHAND
			stroke.stroke_spin.y = absf(stroke.stroke_spin.y)
		stroke.stroke_power = RALLY_SPEED
		stroke.net_clearance = NET_CLEARANCE
		stroke.stroke_target = Vector3(
			randf_range(-RALLY_WIDTH, RALLY_WIDTH), 0.0, far_side * RALLY_DEPTH
		)
	stroke.intended_stroke_power = stroke.stroke_power
	stroke.intended_stroke_target = stroke.stroke_target
	return stroke


## The shot stays as planned: nobody is played out of position.
func reaim(_stroke: Stroke) -> void:
	pass
