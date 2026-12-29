## Matches between two CPU players: one of a set from the first serve to the handshake, the others
## for a number of points. Nobody waits: the breaks are skipped. A match that stops, breaks a rule
## or reports an error fails.
extends TestSuite

const MATCH_SCENE: String = "res://scenes/match/tennis_match.tscn"
const PLAYER_DIR: String = "res://scenes/player/resources/data/"
## Seconds of match time without a point after which a match counts as stopped: a long rally and the
## walk back take less.
const STALLED_SECONDS: float = 90.0
## Points of the match the net play is watched in
const NET_PLAY_POINTS: int = 16
## Closer to the net than this (m) a player goes on to the net after a groundstroke
const CLOSE_TO_NET: float = 8.0
## Most swings that may miss the ball, as a share
const MOST_MISSED_SWINGS: float = 0.06

var _match: TennisMatch
var _manager: MatchManager
var _points: Array[PointReport] = []
var _frames_since_point: int = 0
var _is_finished: bool = false
var _swings: int = 0
var _missed_swings: int = 0
var _volleys: int = 0
var _needless_lobs: int = 0
var _approaches: int = 0
var _retreats: int = 0
var _is_swinging: Dictionary[Player, bool] = {}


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


func test_full_match() -> void:
	await _play(1, "alcaraz", "sinner")
	_check_result()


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


## Players who like the net and drop shots close in after a ball from around the service line and
## volley there, hardly ever swing at a ball they do not hit, and only lob an opponent at the
## baseline in despair.
func test_net_play() -> void:
	get_tree().physics_frame.connect(_watch_swings)
	get_tree().node_added.connect(_watch_player)
	await _play(2, "alcaraz", "federer", NET_PLAY_POINTS)
	get_tree().physics_frame.disconnect(_watch_swings)
	get_tree().node_added.disconnect(_watch_player)
	print(
		(
			"      %d swings, %d missed, %d volleys, %d approaches, %d retreats"
			% [_swings, _missed_swings, _volleys, _approaches, _retreats]
		)
	)
	check(_volleys >= 2, "the players volley")
	check(_approaches > _retreats, "short balls take the players to the net")
	check(_missed_swings <= _swings * MOST_MISSED_SWINGS, "the players hit what they swing at")
	check_equal(_needless_lobs, 0, "lobs without need over an opponent at the baseline")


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


## Only the key moments of a match are played: the statistics have the points in between, too, and
## the opponent learns from the match.
func test_key_moments() -> void:
	seed(6)
	var draft := PlayerDraft.new()
	draft.country = NamePools.load_pools().of_country("GER")
	draft.archetype = load("res://scenes/menus/create_player/archetypes/all_court.tres")
	draft.racket = PlayerGenerator.racket_names()[0]
	draft.pick_name([])
	var player: PlayerData = draft.build()
	GlobalGameData.start_season(player)
	var season: Season = GlobalGameData.season
	var info: TournamentInfo = load("res://scenes/tournament/events/adelaide_trophy.tres")
	season.key_moments_only = true
	season.enter(info)
	GlobalGameData.start_season_event()
	GlobalGameData.tournament.best_of_sets = 1
	var opponent: PlayerData = GlobalGameData.tournament.player_match().opponent_of(player)
	season.career.playbook.pick(season, season.career.rules.tactics[-1], opponent)
	GlobalGameData.prepare_tournament_match()
	await _play_on(1000)
	var data: MatchData = _manager.match_data
	check(data.score.is_match_over(), "the match is over")
	var won: int = data.statistics[0].total_points_won + data.statistics[1].total_points_won
	check(won > _points.size(), "%d of %d points were played" % [_points.size(), won])
	var study: OpponentStudy = season.entry_of(opponent).study
	check(study != null and study.plans.size() == 1, "the opponent has seen the plan")
	check(season.career.playbook.plan == null, "the next match needs a new plan")


## Plays a match of one set, at most `max_points` of it; `random_seed` repeats it.
func _play(random_seed: int, name0: String, name1: String, max_points: int = 1000) -> void:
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


func _check_result() -> void:
	var data: MatchData = _manager.match_data
	check(data.score.is_match_over(), "the match is over")
	var won: int = data.statistics[0].total_points_won + data.statistics[1].total_points_won
	check_equal(won, _points.size(), "points in the statistics")
	check(
		not SavedMatch.load_saved(SavedMatch.Slot.MATCH), "a finished match is not saved any more"
	)
	var rally: float = _rally_length()
	check(rally > 1.5 and rally < 12.0, "rallies of %.1f shots on average" % rally)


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
					"%s at %s, target %s, phase %s, stroke %s"
					% [
						player.name,
						player.global_position.snappedf(0.1),
						player.get_movement_target(),
						MatchLifecycleBus.Phase.keys()[player.get_lifecycle_bus().get_phase()],
						player.queued_stroke != null,
					]
				)
			)
		)
	if is_instance_valid(_manager.ball):
		parts.append("ball at %s" % _manager.ball.global_position.snappedf(0.1))
	return "; ".join(parts)


func _watch_player(node: Node) -> void:
	var player := node as Player
	if player:
		_is_swinging[player] = false
		player.ball_hit.connect(_on_ball_hit.bind(player))


func _on_ball_hit(player: Player) -> void:
	_is_swinging[player] = false
	var stroke: Stroke = player.queued_stroke
	if stroke.stroke_type == Stroke.StrokeType.SERVE or not _manager.is_ball_in_play():
		return
	if stroke.is_volley():
		_volleys += 1
		return
	var opponent_depth: float = absf(player.opponent.global_position.z)
	if stroke.is_lob() and opponent_depth > GameConstants.COURT_LENGTH_HALF:
		if absf(stroke.step.point.x) < ShotPlanner.DESPERATE_WIDTH:
			_needless_lobs += 1
	if absf(player.global_position.z) < CLOSE_TO_NET:
		_note_way_after.call_deferred(player)


func _note_way_after(player: Player) -> void:
	var target: Variant = player.get_movement_target()
	if target != null and absf(target.z) < absf(player.global_position.z):
		_approaches += 1
	else:
		_retreats += 1


func _watch_swings() -> void:
	for player: Player in _is_swinging:
		if not is_instance_valid(player):
			continue
		var stroke: Stroke = player.queued_stroke
		var is_rally_stroke: bool = stroke != null and stroke.stroke_type != Stroke.StrokeType.SERVE
		var swings: bool = (
			is_rally_stroke and player.get_current_state() == PlayerStateMachine.State.STROKING
		)
		if swings and not _is_swinging[player]:
			_swings += 1
		elif not swings and _is_swinging[player] and _manager.is_ball_in_play():
			_missed_swings += 1
		_is_swinging[player] = swings
