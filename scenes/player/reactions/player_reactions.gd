## Shows what a player feels after a point: how it ended, how important it was and the player's
## state of mind (see PlayerMentalState) decide whether the player clenches the fist, roars, looks
## at the strings or hangs the head. One beaten by an ace or a winner straightens up out of its
## stance, or runs out, and turns away. The look on the face goes along (see FaceModifier).
class_name PlayerReactions
extends Node

@export var player: Player
@export var model: Model
@export var reactions: Array[PlayerReaction] = []
@export_group("When")
## Seconds after the end of the point the player reacts (shortest, longest)
@export var delay: Vector2 = Vector2(0.15, 0.45)
## Excitement (see PointReport.excitement) from which the winner of a point is glad, and from which
## the winner of one that decides something triumphs
@export_range(0.0, 1.0, 0.05) var joy_excitement: float = 0.45
@export_range(0.0, 1.0, 0.05) var triumph_excitement: float = 0.75
## Chance that a player shows joy at that excitement; it rises to certainty with the excitement
@export_range(0.0, 1.0, 0.05) var joy_chance: float = 0.4
## Chance of annoyance at a mistake of a calm player, and of one under full pressure
@export var annoyance_chance: Vector2 = Vector2(0.2, 0.8)
## Confidence (see PlayerMentalState) below which a player who loses an important point is dejected
## rather than annoyed
@export_range(0.0, 1.0, 0.05) var dejected_confidence: float = 0.5
@export_group("Beaten")
## Moving faster than this (m/s) as the point ends, a beaten player was running for the ball
@export_range(0.0, 6.0, 0.1, "suffix:m/s") var running_speed: float = 1.2
## It runs out until it is this slow (m/s) before it lets the arms and the head drop
@export_range(0.0, 6.0, 0.1, "suffix:m/s") var run_out_speed: float = 2.0

## Number of reactions so far: a newer one takes over
var _count: int = 0
var _last: PlayerReaction


## Reacts to the point of `report`; `won` tells whether the player won it.
func react_to(report: PointReport, won: bool) -> void:
	var mood: int = _mood_of_winner(report) if won else _mood_of_loser(report)
	if mood == -1:
		return
	var was_running: bool = _speed() > running_speed
	var count: int = _count
	await get_tree().create_timer(randf_range(delay.x, delay.y), false).timeout
	while mood == PlayerReaction.Mood.BEATEN and _is_running_out():
		await get_tree().physics_frame
	if count == _count:
		show_mood(
			mood as PlayerReaction.Mood,
			PlayerReaction.Before.RUNNING if was_running else PlayerReaction.Before.STANDING
		)


## Shows one of the reactions of `mood` that goes on from what the player did `before`, not the last
## one again if there is another.
func show_mood(
	mood: PlayerReaction.Mood, before: PlayerReaction.Before = PlayerReaction.Before.ANYTHING
) -> void:
	var fitting: Array[PlayerReaction] = reactions.filter(
		func(reaction: PlayerReaction) -> bool:
			return (
				reaction.mood == mood
				and (
					before == PlayerReaction.Before.ANYTHING
					or reaction.before in [PlayerReaction.Before.ANYTHING, before]
				)
			)
	)
	if fitting.size() > 1:
		fitting.erase(_last)
	if fitting.is_empty():
		return
	var weights := PackedFloat32Array(
		fitting.map(func(reaction: PlayerReaction) -> float: return reaction.weight)
	)
	play(fitting[RandomNumberGenerator.new().rand_weighted(weights)])


func play(reaction: PlayerReaction) -> void:
	# Whoever still plays a stroke for the ball (see Player.end_point) finishes it first.
	if player.is_playing_out() or model.held_ball.visible:
		return
	_count += 1
	_last = reaction
	if not reaction.animation.is_empty():
		model.animator.play_gesture(
			reaction.animation, reaction.plays, reaction.fade_in, false, reaction.walking
		)
	show_expression(reaction.expression, reaction.expression_time)


## Shows the look `expression` on the face for `seconds`.
func show_expression(expression: FaceExpression, seconds: float) -> void:
	var count: int = _count
	model.expression = expression
	await get_tree().create_timer(seconds, false).timeout
	if count == _count:
		model.expression = null


## Ends a reaction still going on, e.g. as the next point starts.
func stop() -> void:
	_count += 1
	model.expression = null
	if _last and model.animator.get_gesture() == _last.animation:
		model.animator.stop_gesture()


## Mood of the point's winner, -1 for none.
func _mood_of_winner(report: PointReport) -> int:
	var excitement: float = report.excitement()
	var decided: bool = report.set_ended or report.is_break() or report.match_ended
	if report.match_ended or (decided and excitement >= triumph_excitement):
		return PlayerReaction.Mood.TRIUMPH
	# One escaping from a break or set point shows it as well.
	if report.importance >= Score.PointImportance.BREAK:
		excitement += 0.2 * player.mental_state.pressure
	if excitement < joy_excitement:
		return -1
	var chance: float = lerpf(
		joy_chance, 1.0, inverse_lerp(joy_excitement, triumph_excitement, excitement)
	)
	return PlayerReaction.Mood.JOY if randf() < chance else -1


## Mood of the point's loser, -1 for none.
func _mood_of_loser(report: PointReport) -> int:
	var mind: PlayerMentalState = player.mental_state
	var lost_much: bool = report.set_ended or report.is_break() or report.match_ended
	if lost_much or report.importance >= Score.PointImportance.SET:
		if report.match_ended or mind.confidence < dejected_confidence or not report.is_error():
			return PlayerReaction.Mood.DEJECTION
		return PlayerReaction.Mood.ANNOYANCE
	if not report.is_error():
		return PlayerReaction.Mood.BEATEN
	var chance: float = lerpf(
		annoyance_chance.x, annoyance_chance.y, 1.0 - mind.pressure_modifier()
	)
	if report.ending == PointReport.Ending.DOUBLE_FAULT:
		chance += 0.25
	return PlayerReaction.Mood.ANNOYANCE if randf() < chance else -1


## Whether the player still runs on, or ends its stroke for the ball it did not get.
func _is_running_out() -> bool:
	return _speed() > run_out_speed or model.animator.get_stroke_share() > 0.5


func _speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()
