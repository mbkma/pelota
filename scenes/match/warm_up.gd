## The players' warm-up before the match: they rally through the middle, while the TV graphics
## compare them (see HeadToHeadCard), tell about each one in close-up (see PlayerFactsCard) and say
## how to beat a CPU opponent (see ScoutingCard). Balls out of play are replaced from the net, like
## a ball kid does.
class_name WarmUp
extends Node

## Where a ball is tossed to a player from (m; z on the player's side of the net), how fast (m/s)
## and how far in front of the player it bounces (m)
const FEED_POSITION: Vector3 = Vector3(3.0, 1.2, 1.5)
const FEED_SPEED: float = 9.0
const FEED_BOUNCE_AHEAD: float = 4.0
## Distance (m) of the players from the net in the rally
const RALLY_DEPTH: float = 13.0

@export var match_manager: MatchManager
@export var head_to_head: HeadToHeadCard
@export var player_facts: PlayerFactsCard
@export var scouting_card: ScoutingCard
@export var scout: MatchScout
@export var rivalry_card: RivalryCard
## Seconds the players rally; then they let the ball go
@export_range(0.0, 120.0, 1.0, "suffix:s") var rally_time: float = 40.0
## Seconds the rivalry is shown before the players are compared
@export_range(0.0, 20.0, 0.5, "suffix:s") var rivalry_time: float = 5.0
## Seconds the graphics take to fade in
@export_range(0.0, 2.0, 0.05, "suffix:s") var graphics_fade_time: float = 0.3
## Seconds a ball lies dead before the next one is played
@export_range(0.0, 5.0, 0.1, "suffix:s") var ball_pause: float = 0.8

var _is_running: bool = false
## Whether the players have been compared already
var _compared: bool = false
## Seconds since the warm-up began, and since the ball is dead
var _seconds: float = 0.0
var _dead_seconds: float = 0.0
## Index of the player who gets the next ball
var _turn: int = 0


func _ready() -> void:
	_hide_graphics()
	match_manager.cameras.warm_up_shot_shown.connect(_on_shot_shown)


func _physics_process(delta: float) -> void:
	if not _is_running:
		return
	_seconds += delta
	_dead_seconds = 0.0 if _is_ball_live() else _dead_seconds + delta
	_update_rally()


## The players start to warm up.
func begin() -> void:
	var players: Array[PlayerData] = []
	for player in _players():
		var side: float = signf(player.global_position.z)
		player.set_warming_up(true)
		player.place_at(Vector3(0.0, player.global_position.y, side * RALLY_DEPTH))
		player.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.RALLY)
		players.append(player.player_data)
	var forms: Array[float] = [
		GlobalGameData.form_of(players[0]), GlobalGameData.form_of(players[1])
	]
	head_to_head.show_players(
		players, match_manager.match_data.score.best_of_sets, CourtSurface.current, forms
	)
	_compared = false
	_turn = 0
	_seconds = 0.0
	_is_running = true
	_feed()


## Ends the warm-up, also in the middle of it; the players are fresh again.
func end() -> void:
	_is_running = false
	_hide_graphics()
	for player in _players():
		player.set_warming_up(false)


## Shows the graphic that goes with the picture: the comparison over the first shot of the court,
## the facts about a player over the player's close-up, and the scouting card over the last shot.
func _on_shot_shown(shot: MatchCameras.Shot, player: Player) -> void:
	_hide_graphics()
	if not is_running():
		return
	if player:
		player_facts.show_player(player.player_data)
		_fade_in(player_facts)
	elif shot == MatchCameras.Shot.PICKED and not _compared:
		_compared = true
		_compare_players()
	elif shot == MatchCameras.Shot.PICKED and scout.scouted_player():
		scouting_card.show_player(scout.scouted_player().player_data)
		_fade_in(scouting_card)


## Shows the comparison, against the rival of a career after the story of the two.
func _compare_players() -> void:
	var season: Season = GlobalGameData.season
	var rival: SeasonEntry = season.rival() if season else null
	if rival and rival.player == match_manager.player1.player_data and rival.history:
		rivalry_card.show_rivalry(season.player, rival)
		_fade_in(rivalry_card)
		await get_tree().create_timer(rivalry_time, false).timeout
		if not rivalry_card.visible:
			return
		rivalry_card.hide()
	_fade_in(head_to_head)


func _fade_in(graphic: Control) -> void:
	graphic.modulate.a = 0.0
	graphic.show()
	create_tween().tween_property(graphic, ^"modulate:a", 1.0, graphics_fade_time)


func _hide_graphics() -> void:
	head_to_head.hide()
	player_facts.hide()
	scouting_card.hide()
	rivalry_card.hide()


func is_running() -> bool:
	return _is_running


func _players() -> Array[Player]:
	return [match_manager.player0, match_manager.player1]


func _update_rally() -> void:
	var is_over: bool = _seconds >= rally_time
	if is_over:
		for player in _players():
			(player.controller as WarmUpController).returns_balls = false
	if _dead_seconds < ball_pause:
		return
	if is_over:
		_is_running = false
	else:
		_feed()


## A ball in the rally counts until it has bounced twice.
func _is_ball_live() -> bool:
	var ball: Ball = match_manager.ball
	return is_instance_valid(ball) and ball.bounces_since_stroke < 2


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
