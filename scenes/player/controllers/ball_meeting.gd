## Where a human player can meet the opponent's ball, placed once from its real flight when it
## comes in and kept until it is cleared for the next ball (see HumanController).
class_name BallMeeting
extends RefCounted

## Ball height (m) at which a player stepping in takes a rising ball, and farthest (m) it gives
## ground
const STEP_IN_HEIGHT: float = 1.0
const GIVE_GROUND: float = 3.0

## Where the ball can be met with a groundstroke; null until it is placed, or if the ball does not
## bounce on this side
var window: ContactWindow = null
## Ideal position to meet the ball; null until it is placed, or if the ball cannot be met
var position: Variant = null
## Positions of the earliest and the latest groundstroke contact; empty for a volley
var position_range := PackedVector3Array()
## Whether the ball lands behind the player: a lob it has to run after
var lands_behind: bool = false
## Side the player turns to for the ball (see expected_stroke), null until it does
var _forehand_side: Variant = null
var _placed: bool = false


## Places it for the ball coming in to the player of `controller`, unless it already is: from high
## on the rise to where it drops to a player who gives ground.
func place(controller: Controller) -> void:
	if _placed:
		return
	clear()
	_placed = true
	var trajectory: Array[TrajectoryStep] = controller.player.ball.predict_trajectory()
	window = controller.contact_window(trajectory, Controller.MAX_RETREAT, STEP_IN_HEIGHT, false)
	if window:
		var farther: ContactWindow = controller.contact_window(trajectory, GIVE_GROUND)
		window.late_depth = maxf(window.late_depth, farther.late_depth)
	for landing in trajectory:
		if landing.bounces == 1:
			lands_behind = absf(landing.point.z) > absf(controller.player.global_position.z)
			break
	var step: TrajectoryStep = controller.get_ideal_contact_step(trajectory, window)
	if not step:
		return
	position = controller.ideal_position_for_step(step)
	if not step.is_volley_contact():
		var steps: Array[TrajectoryStep] = window.steps_in(trajectory)
		position_range.append(controller.ideal_position_for_step(steps.front()))
		position_range.append(controller.ideal_position_for_step(steps.back()))


func clear() -> void:
	window = null
	position = null
	position_range = PackedVector3Array()
	lands_behind = false
	_forehand_side = null
	_placed = false


## The groundstroke `player` turns for before it has decided how to play the ball met at `step`
## (null if it cannot be met); null for a volley, which has no turn.
func expected_stroke(player: Player, step: TrajectoryStep) -> Stroke:
	if not step or step.is_volley_contact():
		return null
	var side: float = (step.point - player.global_position).dot(player.model.forehand_direction())
	if _forehand_side == null or absf(side) > HumanController.SIDE_SWITCH_MARGIN:
		_forehand_side = side > 0.0
	return HumanController.STROKES.create_rally_stroke(
		player, step, InputDevice.Action.STRIKE, _forehand_side
	)


## Whether the ball moves toward the baseline of `player` and has not passed the player yet.
func is_incoming(player: Player) -> bool:
	var ball: Ball = player.ball
	if not is_instance_valid(ball):
		return false
	var own_side: float = signf(player.global_position.z)
	var ball_in_front: bool = (ball.global_position.z - player.global_position.z) * own_side < 0.0
	return ball.velocity.z * own_side > 0.0 and (ball_in_front or _flies_overhead(ball))


## Whether the ball is between `player` and its own baseline: it got past the player.
func has_passed(player: Player) -> bool:
	var ball: Ball = player.ball
	if not is_instance_valid(ball):
		return true
	var own_side: float = signf(player.global_position.z)
	var is_behind: bool = (ball.global_position.z - player.global_position.z) * own_side > 0.0
	return is_behind and not _flies_overhead(ball)


## Whether a ball behind the player can still be played farther back (a lob it runs after).
func _flies_overhead(ball: Ball) -> bool:
	return (
		window != null
		and lands_behind
		and ball.bounces_since_stroke <= 1
		and absf(ball.global_position.z) < window.late_depth
	)
