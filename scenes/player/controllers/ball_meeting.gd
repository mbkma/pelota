## Where a human player can meet the opponent's ball, placed once from its real flight when it
## comes in and kept until it is cleared for the next ball (see HumanController).
class_name BallMeeting
extends RefCounted

## Where the ball can be met with a groundstroke; null until it is placed, or if the ball does not
## bounce on this side
var window: ContactWindow = null
## Ideal position to meet the ball; null until it is placed, or if the ball cannot be met
var position: Variant = null
## Positions of the earliest and the latest groundstroke contact; empty for a volley
var position_range := PackedVector3Array()
## Whether the ball lands behind the player: a lob it has to run after
var lands_behind: bool = false
var _placed: bool = false


## Places it for the ball coming in to the player of `controller`, unless it already is.
func place(controller: Controller) -> void:
	if _placed:
		return
	clear()
	_placed = true
	var trajectory: Array[TrajectoryStep] = controller.player.ball.predict_trajectory()
	window = controller.contact_window(trajectory)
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
	_placed = false
