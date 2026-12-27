## The ball kids of a match: once a point is over, the nearest one on the ball's side of the net
## brings it off the court, if there is time for it before the next serve. In play they all watch
## the ball.
class_name BallKids
extends Node3D

@export var match_manager: MatchManager
## Seconds after the end of the point a kid sets off
@export_range(0.0, 5.0, 0.1, "suffix:s") var reaction_time: float = 0.9
## Farthest a kid runs for a ball, between points and between two serves
@export_range(1.0, 30.0, 0.5, "suffix:m") var reach: float = 11.0
@export_range(1.0, 30.0, 0.5, "suffix:m") var reach_between_serves: float = 5.0


func _ready() -> void:
	match_manager.active_ball_changed.connect(_follow_ball)
	match_manager.point_played.connect(func(_report: PointReport) -> void: _clear_court(reach))
	match_manager.serve_missed.connect(_clear_court.bind(reach_between_serves))
	for player: Player in [match_manager.player0, match_manager.player1]:
		player.get_lifecycle_bus().serve_requested.connect(_send_home.unbind(1))


func _clear_court(farthest: float) -> void:
	await get_tree().create_timer(reaction_time, false).timeout
	# The next serve may be on its way already.
	var ball: Ball = match_manager.get_visible_ball()
	if ball == null or ball == match_manager.ball:
		return
	var nearest: BallKid = null
	var distance: float = farthest
	for kid: BallKid in find_children("*", "BallKid", false):
		if not kid.is_waiting() or signf(kid.position.z) != signf(ball.global_position.z):
			continue
		var way: float = (
			Vector2(
				kid.global_position.x - ball.global_position.x,
				kid.global_position.z - ball.global_position.z
			)
			. length()
		)
		if way < distance:
			distance = way
			nearest = kid
	if nearest:
		nearest.fetch(ball)


func _follow_ball(ball: Ball) -> void:
	for kid: BallKid in find_children("*", "BallKid", false):
		kid.follow_ball(ball)


func _send_home() -> void:
	for kid: BallKid in find_children("*", "BallKid", false):
		kid.return_home()
