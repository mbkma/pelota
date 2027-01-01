## Matches between two CPU players for a number of points, and the end of one in a season. Nobody
## waits: the breaks are skipped. A match that stops, breaks a rule or reports an error fails.
extends TestSuite

const MATCH_SCENE: String = "res://scenes/match/tennis_match.tscn"
const PLAYER_DIR: String = "res://scenes/player/resources/data/"
## Seconds of match time without a point after which a match counts as stopped: a long rally and the
## walk back take less.
const STALLED_SECONDS: float = 90.0

var _match: TennisMatch
var _manager: MatchManager
var _points: Array[PointReport] = []
var _frames_since_point: int = 0
var _is_finished: bool = false


func after_each() -> void:
	if is_instance_valid(_match):
		_match.queue_free()
		await get_tree().process_frame
	for slot: SavedMatch.Slot in SavedMatch.Slot.values():
		SavedMatch.delete_saved(slot)
	SaveFiles.delete(Season.FILE_NAME)
	GlobalGameData.season = null
	GlobalGameData.tournament = null
	GlobalGameData.resumed_match = null
	CourtSurface.current = CourtSurface.of_type(CourtSurface.Type.HARD)


## Seed 5 of these two once stopped after four points, never to be seen again.
func test_match_that_once_froze() -> void:
	await _play(5, "djokovic", "medvedev", 12)


func test_match_on_clay() -> void:
	CourtSurface.current = CourtSurface.of_type(CourtSurface.Type.CLAY)
	await _play(2, "ruud", "fritz", 6)
	check(
		_match.match_manager.court.marks.multimesh.visible_instance_count > 0,
		"the ball leaves marks"
	)


func test_match_on_grass() -> void:
	CourtSurface.current = CourtSurface.of_type(CourtSurface.Type.GRASS)
	await _play(3, "alcaraz", "shelton", 6)


## The player's match of a season's tournament, continued at 5-0 40-0: once it is over the
## tournament has the result, and the season goes on.
func test_season_match_counts() -> void:
	seed(4)
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	GlobalGameData.start_season(players[0])
	var berlin: TournamentInfo = load("res://scenes/tournament/events/berlin_cup.tres")
	GlobalGameData.season.week = berlin.week
	GlobalGameData.season.enter(berlin)
	GlobalGameData.start_season_event()
	var own_match: TournamentMatch = GlobalGameData.tournament.player_match()
	var opponent: PlayerData = own_match.opponent_of(players[0])
	var data := MatchData.new()
	data.score.best_of_sets = 1
	for point in 5 * 4 + 3:
		data.add_point(0)
	var devices: Array[int] = [InputDevice.NO_DEVICE_ID, InputDevice.NO_DEVICE_ID]
	(
		SavedMatch
		. create(
			[players[0], opponent],
			devices,
			SavedMatch.Slot.SEASON,
			false,
			Venue.with_surface(CourtSurface.Type.GRASS),
			data
		)
		. save()
	)
	GlobalGameData.prepare_tournament_match()
	check(GlobalGameData.resumed_match != null, "the match is continued")
	check_equal(CourtSurface.current.type, CourtSurface.Type.GRASS, "Berlin is played on grass")
	await _play_on(60)
	check(_manager.match_data.score.is_match_over(), "the match is over")
	check(own_match.is_played(), "the tournament has the result")
	check(not SavedMatch.load_saved(SavedMatch.Slot.SEASON), "nothing left to continue")
	check_equal(Season.load_saved().tournament.current_round, 1, "the round is saved")


## Plays `max_points` of a match; `random_seed` repeats it.
func _play(random_seed: int, name0: String, name1: String, max_points: int) -> void:
	seed(random_seed)
	GlobalGameData.set_match_players(
		load(PLAYER_DIR + name0 + ".tres"), load(PLAYER_DIR + name1 + ".tres")
	)
	GlobalGameData.best_of_sets = 1
	await _play_on(max_points)


## Plays the match GlobalGameData is set up for.
func _play_on(max_points: int) -> void:
	GlobalGameData.set_match_input_devices(InputDevice.NO_DEVICE_ID, InputDevice.NO_DEVICE_ID)
	_points = []
	_frames_since_point = 0
	_is_finished = false
	_match = load(MATCH_SCENE).instantiate()
	_manager = _match.match_manager
	# Nobody watches: that is a quarter faster.
	_match.get_node("Crowd").count = 0.0
	_match.get_node("Crowd").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_match)
	_manager.point_played.connect(_on_point_played)
	_manager.players_placed.connect(_check_ball_kids)
	_manager.match_finished.connect(func(_winner: int) -> void: _is_finished = true)
	_manager.set_break_started.connect(
		func(_set_number: int) -> void: _manager.continue_after_set_break.call_deferred()
	)
	while not _is_finished and _points.size() < max_points:
		await get_tree().process_frame
		_frames_since_point += 1
		if _manager.warm_up.is_running():
			_manager.warm_up.end()
		if not _manager.is_ball_in_play():
			_manager.skip_prompt.skipped.emit()
		if _frames_since_point > STALLED_SECONDS * 60:
			check(false, "the match stopped: %s" % _state())
			return
	print("      %d points, %.1f shots a rally" % [_points.size(), _rally_length()])


func _on_point_played(report: PointReport) -> void:
	_points.append(report)
	_frames_since_point = 0


## With the players the ball kids are back in their places, even in the middle of fetching a ball.
func _check_ball_kids() -> void:
	for kid: BallKid in _match.get_node("BallKids").get_children():
		if not kid.is_in_place():
			check(false, "%s is not in place for the next point" % kid.name)


## Shots of an average rally, the serve included
func _rally_length() -> float:
	var shots: int = 0
	for report in _points:
		shots += report.rally_length
	return float(shots) / maxi(_points.size(), 1)


## What everybody is doing, to find out why a match stopped.
func _state() -> String:
	var parts: PackedStringArray = [
		"%d points" % _points.size(), MatchManager.MatchState.keys()[_manager.current_state]
	]
	for player: Player in [_match.player0, _match.player1]:
		(
			parts
			. append(
				(
					"%s at %s, target %s, phase %s, stroke %s, decided %s, processing %s, gesture %s"
					% [
						player.name,
						player.global_position.snappedf(0.1),
						player.get_movement_target(),
						MatchLifecycleBus.Phase.keys()[player.get_lifecycle_bus().get_phase()],
						player.queued_stroke != null,
						player.controller.get_stroke() != null,
						player.is_processing() and player.can_process(),
						player.model.animator.get_gesture(),
					]
				)
			)
		)
	if is_instance_valid(_manager.ball):
		parts.append("ball at %s" % _manager.ball.global_position.snappedf(0.1))
	return "; ".join(parts)
