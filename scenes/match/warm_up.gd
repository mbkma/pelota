## The players' warm-up before the match: they rally through the middle, then take turns serving,
## while the TV graphics compare them (see HeadToHeadCard) and tell about each one in close-up
## (see PlayerFactsCard). Balls out of play are replaced from the
## net, like a ball kid does.
class_name WarmUp
extends Node

enum Stage { NONE, RALLY, TO_SERVE, SERVE }

## Where a ball is tossed to a player from (m; z on the player's side of the net), how fast (m/s)
## and how far in front of the player it bounces (m)
const FEED_POSITION: Vector3 = Vector3(3.0, 1.2, 1.5)
const FEED_SPEED: float = 9.0
const FEED_BOUNCE_AHEAD: float = 4.0
## Distance (m) of the players from the net in the rally
const RALLY_DEPTH: float = 13.0
## The spot (m) the players serve from
const SERVE_SPOT: Vector2 = Vector2(1.0, 12.5)

@export var match_manager: MatchManager
@export var head_to_head: HeadToHeadCard
@export var player_facts: PlayerFactsCard
## Seconds the players rally; then they let the ball go
@export_range(0.0, 120.0, 1.0, "suffix:s") var rally_time: float = 27.0
## Serves of each player
@export_range(0, 10) var serves: int = 2
## Seconds the graphics take to fade in
@export_range(0.0, 2.0, 0.05, "suffix:s") var graphics_fade_time: float = 0.3
## Seconds a ball lies dead before the next one is played
@export_range(0.0, 5.0, 0.1, "suffix:s") var ball_pause: float = 0.8

var _stage: Stage = Stage.NONE
## Whether the players have been compared already
var _compared: bool = false
## Seconds of the current stage, and since the ball is dead
var _stage_seconds: float = 0.0
var _dead_seconds: float = 0.0
var _serves_left: int = 0
## Index of the player who gets the next ball or serves next
var _turn: int = 0


func _ready() -> void:
	_hide_graphics()
	match_manager.cameras.warm_up_shot_shown.connect(_on_shot_shown)


func _physics_process(delta: float) -> void:
	if _stage == Stage.NONE:
		return
	_stage_seconds += delta
	_dead_seconds = 0.0 if _is_ball_live() else _dead_seconds + delta
	match _stage:
		Stage.RALLY:
			_update_rally()
		Stage.TO_SERVE:
			if _players().all(_is_in_place) and _dead_seconds > ball_pause:
				_start_stage(Stage.SERVE)
				_serve()
		Stage.SERVE:
			if _is_serve_over():
				_serve()


## The players start to warm up.
func begin() -> void:
	var players: Array[PlayerData] = []
	for player in _players():
		var side: float = signf(player.global_position.z)
		player.set_warming_up(true)
		player.place_at(Vector3(0.0, player.global_position.y, side * RALLY_DEPTH))
		player.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.RALLY)
		players.append(player.player_data)
	head_to_head.show_players(players, match_manager.match_data.score.best_of_sets)
	_compared = false
	_turn = 0
	_serves_left = 2 * serves
	_start_stage(Stage.RALLY)
	_feed()


## Ends the warm-up, also in the middle of it; the players are fresh again.
func end() -> void:
	_stage = Stage.NONE
	_hide_graphics()
	for player in _players():
		player.set_warming_up(false)


## Shows the graphic that goes with the picture: the comparison over the first shot of the court,
## the facts about a player over the player's close-up.
func _on_shot_shown(shot: MatchCameras.Shot, player: Player) -> void:
	_hide_graphics()
	if not is_running():
		return
	if player:
		player_facts.show_player(player.player_data)
		_fade_in(player_facts)
	elif shot == MatchCameras.Shot.PICKED and not _compared:
		_compared = true
		_fade_in(head_to_head)


func _fade_in(graphic: Control) -> void:
	graphic.modulate.a = 0.0
	graphic.show()
	create_tween().tween_property(graphic, ^"modulate:a", 1.0, graphics_fade_time)


func _hide_graphics() -> void:
	head_to_head.hide()
	player_facts.hide()


func is_running() -> bool:
	return _stage != Stage.NONE


func _players() -> Array[Player]:
	return [match_manager.player0, match_manager.player1]


func _start_stage(stage: Stage) -> void:
	_stage = stage
	_stage_seconds = 0.0
	_dead_seconds = 0.0


func _update_rally() -> void:
	var is_over: bool = _stage_seconds >= rally_time
	if is_over:
		for player in _players():
			(player.controller as WarmUpController).returns_balls = false
	if _dead_seconds < ball_pause:
		return
	if not is_over:
		_feed()
		return
	if _serves_left == 0:
		_stage = Stage.NONE
		return
	_start_stage(Stage.TO_SERVE)
	for player in _players():
		player.request_move_to(_serve_spot(player))


## A ball in the rally counts until it has bounced twice.
func _is_ball_live() -> bool:
	var ball: Ball = match_manager.ball
	return is_instance_valid(ball) and ball.bounces_since_stroke < 2


func _is_serve_over() -> bool:
	var phase: MatchLifecycleBus.Phase = _players()[1 - _turn].get_lifecycle_bus().get_phase()
	return phase == MatchLifecycleBus.Phase.RALLY and _dead_seconds >= ball_pause


## Tosses a ball from the net to the player whose turn it is.
func _feed() -> void:
	var player: Player = _players()[_turn]
	_turn = 1 - _turn
	_dead_seconds = 0.0
	var side: float = signf(player.global_position.z)
	var ball: Ball = player.ball_scene.instantiate()
	ball.initial_position = FEED_POSITION * Vector3(side, 1.0, side)
	var bounce := Vector3(
		player.global_position.x + 0.5 * side,
		0.0,
		player.global_position.z - FEED_BOUNCE_AHEAD * side
	)
	ball.initial_velocity = ball.calculate_velocity(
		ball.initial_position, bounce, FEED_SPEED * side, Vector3.ZERO, 0.0
	)
	match_manager.get_parent().add_child(ball)
	match_manager.set_active_ball(ball)


## The next player serves; after the last serve the warm-up is over.
func _serve() -> void:
	if _serves_left == 0:
		_stage = Stage.NONE
		return
	_serves_left -= 1
	_dead_seconds = 0.0
	_players()[_turn].request_serve()
	_turn = 1 - _turn


func _serve_spot(player: Player) -> Vector3:
	var side: float = signf(player.global_position.z)
	return Vector3(SERVE_SPOT.x * side, player.global_position.y, SERVE_SPOT.y * side)


func _is_in_place(player: Player) -> bool:
	return player.global_position.distance_to(_serve_spot(player)) < 0.3 or _stage_seconds > 5.0
