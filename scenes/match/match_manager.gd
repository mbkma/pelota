## Manages match state, scoring, and game flow for tennis matches. The match is saved after
## every point until it is over, and continues a saved match picked in the menus (see SavedMatch).
class_name MatchManager
extends PlaySession

## Emitted whenever the match active ball reference changes
signal active_ball_changed(ball: Ball)
## Emitted when the players begin to warm up
signal match_started
## Emitted when the players have warmed up and the match is about to begin
signal warm_up_ended
## Emitted after a point, once it is scored
signal point_played(report: PointReport)
## Emitted when a first serve is missed and the second is to follow
signal serve_missed
## Emitted when a player has won the match
signal match_finished(winner_index: int)
## Emitted when a set has ended and the match pauses until continue_after_set_break()
signal set_break_started(set_number: int)
## Emitted when play resumes after a set break
signal set_break_ended

enum MatchState { NOT_STARTED, IDLE, SERVE, SECOND_SERVE, PLAY, FAULT, GAME_OVER }

## Rally length (shots, serve included) that excites the crowd the most
const MOST_EXCITING_RALLY_SHOTS: int = 12
## Seconds the ball flies on after a first serve fault or a let before the serve is taken again
const SERVE_AGAIN_BREAK: float = 2.0
## Seconds at least between the end of a point and the players walking to their positions for the
## next, after the calmest and the most exciting point: time for the crowd to react. A point ending
## a game adds GAME_BREAK_BONUS. The break goes on until the umpire and the commentators have
## finished; a story of theirs is a cutscene that can be skipped (see _hold_break).
const POINT_BREAK: Vector2 = Vector2(3.5, 5.0)
const GAME_BREAK_BONUS: float = 2.0
## Seconds the next point waits at most for the players still walking to their positions
const WALK_BREAK: float = 3.0

@export var player0: Player
@export var player1: Player
@export var court: Court
@export var stadium: Stadium
@export var television_hud: TelevisionHud
@export var umpire: Umpire
@export var crowd: Crowd
@export var cameras: MatchCameras
@export var commentary: Commentary
@export var skip_prompt: SkipPrompt
@export var warm_up: WarmUp

## Ball in play, null between points
var ball: Ball
## Reference to the last player who hit the ball
var last_hitter: Player
var match_data: MatchData

var current_state: MatchState = MatchState.NOT_STARTED:
	set(value):
		if value != current_state:
			current_state = value
			DebugLogger.log(self, "State changed to: %s" % MatchState.keys()[value])

## Half of the court the serve must land in
var valid_serve_zone: Court.CourtRegion
## Half of the court the next bounce must land in
var valid_rally_zone: Court.CourtRegion
## Number of ground contacts since the last stroke
var ground_contacts: int = 0

## Ball of a finished point; stays on court until the next serve
var _finished_ball: Ball
## Whether the current serve clipped the net cord (a let if it lands in the service box)
var _serve_clipped_net: bool = false
## Serve (1 or 2) that started the current rally, 0 while no serve was in
var _point_serve_number: int = 0
## Whether the current point is a break point
var _point_is_break_point: bool = false
## Seconds the current break has lasted (see _hold_break), and whether it was skipped
var _break_seconds: float = 0.0
var _break_skipped: bool = false
## How the current point ended, once it has
var _point_ending: PointReport.Ending = PointReport.Ending.WINNER
## How hard the shot in the air makes the next one, and whether the last one was forced by it
var _shot_pressure := ShotPressure.new()
var _last_shot_forced: bool = false
## Whether each player volleyed during the current point
var _point_volleyed: Array[bool] = [false, false]


func _ready() -> void:
	set_meta("logger_name", "MatchManager")
	var resumed: SavedMatch = GlobalGameData.resumed_match
	# Restarting the match starts it anew.
	GlobalGameData.resumed_match = null
	if resumed:
		match_data = resumed.match_data
	else:
		match_data = MatchData.new()
		match_data.score.best_of_sets = GlobalGameData.best_of_sets
		SavedMatch.delete_saved(_is_tournament_match())

	var players: Array[Player] = [player0, player1]
	for i in players.size():
		var player: Player = players[i]
		player.opponent = players[1 - i]
		player.session = self
		player.ball_hit.connect(_on_player_ball_hit.bind(i))
		player.ball_spawned.connect(set_active_ball)
		active_ball_changed.connect(player.set_active_ball)
		var bus: MatchLifecycleBus = player.get_lifecycle_bus()
		bus.serve_requested.connect(_on_player_serve_requested)
		bus.serve_completed.connect(_on_player_serve_completed)
		bus.point_ended.connect(stadium.stop_serve_clocks.unbind(1))
		television_hud.set_player(i, player.player_data)
		cameras.register_player_view(player)
	skip_prompt.skipped.connect(_on_break_skipped)
	active_ball_changed.connect(crowd.follow_ball)
	active_ball_changed.connect(umpire.follow_ball)
	umpire.set_players([player0.player_data, player1.player_data])
	active_ball_changed.connect(_aim_ball_camera)
	television_hud.start_broadcast(match_data.score)
	stadium.show_match_time(match_data.elapsed_seconds)
	stadium.show_bench_equipment(players)
	_update_players_for_next_point()
	stadium.aim_ball_camera(get_server())

	await place_players()
	if not resumed:
		await _hold_warm_up()
	await umpire.call_ready_play()
	cameras.open_match()
	_start_point()


## Handle debug input (T key to add point for testing)
func _unhandled_key_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_pressed() and event.keycode == KEY_T:
		add_point(randi() % 2)


func _physics_process(delta: float) -> void:
	_break_seconds += delta
	_shot_pressure.advance(delta)
	if current_state == MatchState.NOT_STARTED or current_state == MatchState.GAME_OVER:
		return
	for i in 2:
		var player: Player = get_player(i)
		var horizontal := Vector3(player.velocity.x, 0.0, player.velocity.z)
		match_data.statistics[i].distance_covered += horizontal.length() * delta


## Set active ball and connect its signals
func set_active_ball(b: Ball) -> void:
	if is_instance_valid(ball) and ball != b:
		_remove_balls()

	ball = b
	active_ball_changed.emit(ball)
	if ball:
		ball.on_ground.connect(_on_ball_on_ground)
		ball.on_net_cord.connect(_on_ball_on_net_cord)


func get_player(index: int) -> Player:
	return player0 if index == 0 else player1


func get_player_index(player: Player) -> int:
	return 0 if player == player0 else 1


func get_server() -> Player:
	return get_player(match_data.get_server())


func is_return_of_serve(_player: Player) -> bool:
	return match_data.rally_length == 1


## Whether a player is serving or a rally is on, in the match (not in the warm-up).
func is_ball_in_play() -> bool:
	if current_state == MatchState.NOT_STARTED:
		return false
	return [player0, player1].any(
		func(player: Player) -> bool:
			return (
				player.get_lifecycle_bus().get_phase()
				in [MatchLifecycleBus.Phase.SERVING, MatchLifecycleBus.Phase.RALLY]
			)
	)


func is_second_serve() -> bool:
	return current_state == MatchState.SECOND_SERVE


func get_opponent_position(player: Player) -> Vector3:
	return player.opponent.global_position


## Resumes the match after a set break.
func continue_after_set_break() -> void:
	set_break_ended.emit()


## Add a point to the winner and handle score update
func add_point(winner: int) -> void:
	_record_point_statistics(winner)
	var score: Score = match_data.score
	var completed_sets_before: int = score.completed_sets.size()
	var games_before: int = score.games_played
	var excitement: float = _point_excitement()
	var report: PointReport = _report_point(winner)
	match_data.add_point(winner)
	var game_ended: bool = score.games_played > games_before
	if game_ended:
		get_player(winner).mental_state.on_game_result(true)
		get_player(1 - winner).mental_state.on_game_result(false)
	_update_players_for_next_point()
	television_hud.on_point_played(match_data, winner)
	stadium.show_match_time(match_data.elapsed_seconds)
	umpire.call_point(score, winner)
	report.game_ended = game_ended
	report.set_ended = score.completed_sets.size() > completed_sets_before
	report.match_ended = score.is_match_over()
	point_played.emit(report)
	if score.is_match_over():
		SavedMatch.delete_saved(_is_tournament_match())
		_end_match(winner)
		return
	_save_match()
	stadium.aim_ball_camera(get_server())
	cameras.reframe_tv_cameras()
	var point_break: float = (
		lerpf(POINT_BREAK.x, POINT_BREAK.y, excitement) + (GAME_BREAK_BONUS if game_ended else 0.0)
	)
	await _hold_break(
		point_break, cameras.cover_story.bind(get_player(winner), excitement, game_ended)
	)
	if score.completed_sets.size() > completed_sets_before:
		await _hold_set_break()
	else:
		await _wait_for_walking_players()
	await place_players()
	_start_point()


## Position players based on current server and game state
func place_players() -> void:
	var score: Score = match_data.score
	var server_index: int = match_data.get_server()
	var deuce_side: bool = score.is_deuce_court()
	var ends_switched: bool = score.are_ends_switched()

	_place_player(player0, server_index == 0, deuce_side, not ends_switched)
	# Wait one frame to avoid collisions
	await get_tree().physics_frame
	_place_player(player1, server_index == 1, deuce_side, ends_switched)
	var front_player: Player = player0 if player0.global_position.z > 0.0 else player1
	stadium.track_players(front_player, front_player.opponent)
	cameras.track_players(front_player, front_player.opponent)
	var human_player: Player = _get_single_human_player()
	if human_player:
		cameras.show_from_behind(human_player)


func _place_player(
	player: Player, is_server: bool, serve_from_deuce_side: bool, on_front_end: bool
) -> void:
	var marker: Vector3 = stadium.positions[_get_player_position(
		is_server, serve_from_deuce_side, on_front_end
	)]
	if is_server:
		player.place_to_serve(marker)
	else:
		player.return_position.take(player.return_position.spot_for(marker, is_second_serve()))


## Where `player` serves or returns the next point from.
func get_next_position(player: Player) -> Variant:
	var score: Score = match_data.score
	if score.is_match_over() or current_state == MatchState.NOT_STARTED:
		return null
	var is_server: bool = player == get_server()
	var marker: Vector3 = stadium.positions[_get_player_position(
		is_server, score.is_deuce_court(), (player == player0) != score.are_ends_switched()
	)]
	if is_server:
		return player.get_serve_spot(marker)
	return player.return_position.spot_for(marker, is_second_serve())


## Starts a point with the first serve. The serve must land on the far half, and the rally
## zone flips from there with every valid bounce.
func _start_point() -> void:
	valid_serve_zone = (
		Court.CourtRegion.BACK_SINGLES_BOX
		if get_server().position.z > 0
		else Court.CourtRegion.FRONT_SINGLES_BOX
	)
	valid_rally_zone = valid_serve_zone
	_point_serve_number = 0
	_point_is_break_point = match_data.score.is_break_point()
	_point_volleyed = [false, false]
	current_state = MatchState.SERVE
	_request_serve()


## Puts the players in position and lets the server serve (first or second serve, or a let); the
## light bars of a fault go out.
func _request_serve() -> void:
	court.clear_fault()
	match_data.rally_length = 0
	_serve_clipped_net = false
	_stop_players()
	_remove_balls()
	await place_players()
	get_server().request_serve()


## Lets the ball of a missed serve or a let fly on for SERVE_AGAIN_BREAK, no longer counting, then
## serves again.
func _serve_again_after_break() -> void:
	_end_point_for_players()
	_retire_ball()
	await get_tree().create_timer(SERVE_AGAIN_BREAK, false).timeout
	while commentary.is_busy():
		await get_tree().process_frame
	_request_serve()


func _end_match(winner_index: int) -> void:
	current_state = MatchState.GAME_OVER
	_end_point_for_players()
	_retire_ball()
	match_finished.emit(winner_index)


## Swap rally zone from back to front or vice versa
func _swap_valid_rally_zone() -> void:
	valid_rally_zone = (
		Court.CourtRegion.BACK_SINGLES_BOX
		if valid_rally_zone == Court.CourtRegion.FRONT_SINGLES_BOX
		else Court.CourtRegion.FRONT_SINGLES_BOX
	)


## Handle ball landing on ground (serve, rally, or fault detection)
func _on_ball_on_ground() -> void:
	match current_state:
		MatchState.SERVE, MatchState.SECOND_SERVE:
			_process_serve_ground_contact()
		MatchState.PLAY:
			_process_rally_ground_contact()

	if current_state == MatchState.FAULT:
		_handle_fault()


## A serve in the service box starts the rally; a serve that clipped the net cord on its way
## in is a let and replayed. A first serve out is followed by the second serve, a second
## serve out is a double fault.
func _process_serve_ground_contact() -> void:
	var in_box: bool = court.is_ball_in_court_region(ball.position, _get_valid_service_box())
	if in_box and _serve_clipped_net:
		umpire.call_let()
		_serve_again_after_break()
		return

	var is_first_serve: bool = current_state == MatchState.SERVE
	var server_statistics: MatchStatistics = match_data.statistics[match_data.get_server()]
	if is_first_serve:
		server_statistics.first_serves_total += 1
	if in_box:
		if is_first_serve:
			server_statistics.first_serves_in += 1
		_point_serve_number = 1 if is_first_serve else 2
		current_state = MatchState.PLAY
		ground_contacts += 1
		_swap_valid_rally_zone()
		return

	if is_first_serve:
		if _ball_crossed_net():
			_call_fault()
		current_state = MatchState.SECOND_SERVE
		_serve_again_after_break()
		serve_missed.emit()
	else:
		# Double fault: the point ends.
		server_statistics.double_faults += 1
		current_state = MatchState.FAULT


## A bounce in the valid half flips the zone for the next one; a second bounce or a bounce
## outside ends the point.
func _process_rally_ground_contact() -> void:
	if not court.is_ball_in_court_region(ball.position, valid_rally_zone):
		current_state = MatchState.FAULT
		return
	ground_contacts += 1
	if ground_contacts == 1:
		_swap_valid_rally_zone()
	else:
		current_state = MatchState.FAULT


## The electronic line calling calls a ball out: the umpire's "Fault" and the red light bars at the
## net.
func _call_fault() -> void:
	umpire.call_fault()
	court.signal_fault()


## Whether the ball landed on the other side of the net than the last hitter's.
func _ball_crossed_net() -> bool:
	return signf(ball.position.z) != signf(last_hitter.position.z)


## Ends the point: the last hitter wins it if the ball bounced in, otherwise loses it.
func _handle_fault() -> void:
	var crossed_net: bool = _ball_crossed_net()
	_end_point_for_players()
	_retire_ball()
	crowd.cheer(_point_excitement())

	var point_winner: Player
	var last_hitter_statistics: MatchStatistics = match_data.statistics[get_player_index(
		last_hitter
	)]
	if ground_contacts == 0:
		# Out; a ball into the net is not called.
		if crossed_net:
			_call_fault()
		_point_ending = PointReport.Ending.OUT if crossed_net else PointReport.Ending.NET
		if _point_serve_number == 0:
			_point_ending = PointReport.Ending.DOUBLE_FAULT
		point_winner = last_hitter.opponent
		# Out or into the net; a missed second serve is already counted as a double fault.
		if _point_serve_number > 0:
			last_hitter_statistics.errors += 1
			if not _last_shot_forced:
				last_hitter_statistics.unforced_errors += 1
	else:
		point_winner = last_hitter
		_point_ending = (
			PointReport.Ending.NET_WINNER
			if _point_volleyed[get_player_index(last_hitter)]
			else PointReport.Ending.WINNER
		)
		if match_data.rally_length == 1:
			_point_ending = PointReport.Ending.ACE
		# Not reached by the opponent; an unreturned serve is counted as an ace.
		if match_data.rally_length > 1:
			last_hitter_statistics.winners += 1

	current_state = MatchState.IDLE
	ground_contacts = 0
	add_point(get_player_index(point_winner))


func _stop_players() -> void:
	player0.stop()
	player1.stop()


## Ends the point for both players (see Player.end_point).
func _end_point_for_players() -> void:
	player0.end_point()
	player1.end_point()


## The players warm up while the broadcast introduces the match; it can be skipped.
func _hold_warm_up() -> void:
	match_started.emit()
	warm_up.begin()
	cameras.cover_warm_up(player0)
	_break_skipped = false
	skip_prompt.open()
	await _wait_in_break(
		func() -> bool: return not warm_up.is_running() and not commentary.is_busy()
	)
	if not _break_skipped:
		warm_up_ended.emit()
	await _wait_in_break(func() -> bool: return not commentary.is_busy())
	skip_prompt.close()
	cameras.end_cutaways()
	warm_up.end()
	_remove_balls()
	active_ball_changed.emit(null)
	await place_players()


## Returns after `seconds` at least, once the umpire and the commentators have finished. While they
## tell a story `cover_story` shows it with other cameras, and it can be skipped.
func _hold_break(seconds: float, cover_story: Callable) -> void:
	_break_skipped = false
	_break_seconds = 0.0
	await _wait_in_break(
		func() -> bool: return commentary.is_telling_story() or _is_break_over(seconds)
	)
	if not commentary.is_telling_story():
		return
	cover_story.call()
	skip_prompt.open()
	await _wait_in_break(
		func() -> bool: return _is_break_over(seconds) and cameras.can_end_cutaways()
	)
	cameras.end_cutaways()
	_break_seconds = 0.0
	await _wait_in_break(func() -> bool: return _break_seconds >= MatchCameras.RETURN_LEAD)
	skip_prompt.close()


## Returns once both players have walked to their positions, after WALK_BREAK at the latest.
func _wait_for_walking_players() -> void:
	var over_at: float = _break_seconds + WALK_BREAK
	await _wait_in_break(
		func() -> bool:
			return (
				_break_seconds >= over_at
				or [player0, player1].all(
					func(player: Player) -> bool: return player.get_movement_target() == null
				)
			)
	)


## Returns once `is_over` or the break is skipped.
func _wait_in_break(is_over: Callable) -> void:
	while not _break_skipped and not is_over.call():
		await get_tree().process_frame


func _is_break_over(seconds: float) -> bool:
	return _break_seconds >= seconds and not umpire.is_calling() and not commentary.is_busy()


func _on_break_skipped() -> void:
	_break_skipped = true
	commentary.skip()


## Pauses the match after a set: the music plays and the statistics are shown until
## continue_after_set_break() is called.
func _hold_set_break() -> void:
	get_tree().call_group(MusicDirector.GROUP, &"resume")
	crowd.start_changeover()
	set_break_started.emit(match_data.score.completed_sets.size())
	await set_break_ended
	crowd.end_changeover()
	get_tree().call_group(MusicDirector.GROUP, &"stop")


## The point `winner` won, before it is scored: whether it ended a game, a set or the match is not
## known yet.
func _report_point(winner: int) -> PointReport:
	var score: Score = match_data.score
	var report := PointReport.new()
	report.winner = winner
	report.server = match_data.get_server()
	report.ending = _point_ending
	report.rally_length = match_data.rally_length
	report.was_break_point = _point_is_break_point
	report.was_tiebreak = score.is_tiebreak
	report.loser_scored = score.points[1 - winner] != Score.TennisPoint.LOVE
	return report


## How exciting the finished point was, in [0, 1]: long rallies, and big points.
func _point_excitement() -> float:
	var rally: float = clampf(
		float(match_data.rally_length - 1) / (MOST_EXCITING_RALLY_SHOTS - 1), 0.0, 1.0
	)
	var big_point_bonus: float = 0.25 if _point_is_break_point else 0.0
	return clampf(rally + big_point_bonus, 0.0, 1.0)


## Records serve, return, net and point statistics for a point won by `winner`.
func _record_point_statistics(winner: int) -> void:
	var server: int = match_data.get_server()
	var receiver: int = 1 - server
	var stats: Array[MatchStatistics] = match_data.statistics
	stats[winner].total_points_won += 1

	match _point_serve_number:
		1:
			stats[server].first_serve_points_played += 1
			if winner == server:
				stats[server].first_serve_points_won += 1
		2:
			stats[server].second_serve_points_played += 1
			if winner == server:
				stats[server].second_serve_points_won += 1
	if _point_serve_number > 0 and match_data.rally_length == 1 and winner == server:
		stats[server].aces += 1

	if _point_is_break_point:
		stats[receiver].break_points_played += 1
		stats[server].break_points_faced += 1
		if winner == receiver:
			stats[receiver].break_points_won += 1
		else:
			stats[server].break_points_saved += 1

	for i in 2:
		if _point_volleyed[i]:
			stats[i].net_points_played += 1
			if winner == i:
				stats[i].net_points_won += 1


## Gets the players ready for the next point: their minds on the score, and as sweaty as the
## match time makes them.
func _update_players_for_next_point() -> void:
	if match_data.score.is_match_over():
		return
	for i in 2:
		var player: Player = get_player(i)
		player.mental_state.before_point(match_data.score, i)
		player.model.sweat_after_match_time(match_data.elapsed_seconds)


## Ends the ball's part in the point: it no longer counts but stays on court until the next
## serve.
func _retire_ball() -> void:
	if not is_instance_valid(ball):
		return
	ball.on_ground.disconnect(_on_ball_on_ground)
	ball.on_net_cord.disconnect(_on_ball_on_net_cord)
	_finished_ball = ball
	ball = null
	active_ball_changed.emit(null)


## Removes the balls from the court when the next serve starts.
func _remove_balls() -> void:
	for old_ball in [ball, _finished_ball]:
		if is_instance_valid(old_ball):
			old_ball.queue_free()
	ball = null
	_finished_ball = null


## Service box the serve must land in: the one diagonal to the server.
func _get_valid_service_box() -> Court.CourtRegion:
	var deuce_side: bool = match_data.score.is_deuce_court()
	if valid_serve_zone == Court.CourtRegion.BACK_SINGLES_BOX:
		return (
			Court.CourtRegion.LEFT_BACK_SERVICE_BOX
			if deuce_side
			else Court.CourtRegion.RIGHT_BACK_SERVICE_BOX
		)
	return (
		Court.CourtRegion.RIGHT_FRONT_SERVICE_BOX
		if deuce_side
		else Court.CourtRegion.LEFT_FRONT_SERVICE_BOX
	)


## Saves the match to continue it from the next point.
func _save_match() -> void:
	var players: Array[PlayerData] = [player0.player_data, player1.player_data]
	var devices: Array[int] = [
		GlobalGameData.get_match_input_device(0), GlobalGameData.get_match_input_device(1)
	]
	SavedMatch.create(players, devices, _is_tournament_match(), match_data).save()


func _is_tournament_match() -> bool:
	return GlobalGameData.tournament != null


## The human controlled player when exactly one player is human, otherwise null.
func _get_single_human_player() -> Player:
	var human_players: Array[Player] = []
	for player in [player0, player1]:
		if player.controller is HumanController:
			human_players.append(player)
	return human_players[0] if human_players.size() == 1 else null


## Get the stadium position of a player from its role, the serve side and its end.
## Deuce is the right side as seen from the player's own baseline.
func _get_player_position(
	is_server: bool, serve_from_deuce_side: bool, on_front_end: bool
) -> Stadium.StadiumPosition:
	if on_front_end:
		if is_server:
			return (
				Stadium.StadiumPosition.SERVE_FRONT_RIGHT
				if serve_from_deuce_side
				else Stadium.StadiumPosition.SERVE_FRONT_LEFT
			)
		return (
			Stadium.StadiumPosition.RECEIVE_FRONT_RIGHT
			if serve_from_deuce_side
			else Stadium.StadiumPosition.RECEIVE_FRONT_LEFT
		)
	if is_server:
		return (
			Stadium.StadiumPosition.SERVE_BACK_LEFT
			if serve_from_deuce_side
			else Stadium.StadiumPosition.SERVE_BACK_RIGHT
		)
	return (
		Stadium.StadiumPosition.RECEIVE_BACK_LEFT
		if serve_from_deuce_side
		else Stadium.StadiumPosition.RECEIVE_BACK_RIGHT
	)


## The ball camera follows the ball in play, and the server while none is.
func _aim_ball_camera(active_ball: Ball) -> void:
	if active_ball:
		stadium.aim_ball_camera(active_ball)
	else:
		stadium.aim_ball_camera(get_server())


## A serve that clips the net cord and lands in the service box is a let and is replayed.
func _on_ball_on_net_cord() -> void:
	if current_state == MatchState.SERVE or current_state == MatchState.SECOND_SERVE:
		_serve_clipped_net = true


func _on_player_serve_requested(serving_player: Player) -> void:
	if current_state != MatchState.NOT_STARTED and serving_player == get_server():
		# The last point is over for the receiver as well.
		serving_player.opponent.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.IDLE)
		# The serve clock only runs before a first serve.
		if not is_second_serve():
			stadium.start_serve_clocks()
		cameras.frame_return(serving_player.opponent)


func _on_player_serve_completed(serving_player: Player) -> void:
	if current_state == MatchState.NOT_STARTED or serving_player != get_server():
		return
	serving_player.opponent.get_lifecycle_bus().set_phase(MatchLifecycleBus.Phase.RALLY)
	cameras.settle_after_serve()
	if ball:
		stadium.show_serve_speed(ball)
		match_data.statistics[get_player_index(serving_player)].record_serve_speed(
			ball.velocity.length() * 3.6, current_state == MatchState.SERVE
		)
	stadium.stop_serve_clocks()


func _on_player_ball_hit(player_index: int) -> void:
	var player: Player = get_player(player_index)
	# Neither a ball in the warm-up nor one hit back after the point ended counts.
	if current_state == MatchState.NOT_STARTED or player.ball != ball:
		return
	_judge_shot(player)
	match_data.rally_length += 1
	if player.queued_stroke.is_volley():
		_point_volleyed[player_index] = true
	if current_state == MatchState.PLAY:
		if ground_contacts == 0:
			_swap_valid_rally_zone()
		ground_contacts = 0
	last_hitter = player


## Notes whether the opponent's shot forced the one `player` just hit, and watches this one.
func _judge_shot(player: Player) -> void:
	var is_serve: bool = match_data.rally_length == 0
	var is_return: bool = is_return_of_serve(player)
	var depth: float = 0.0
	if not player.queued_stroke.is_volley():
		depth = ContactQuality.depth_pressure(ball.last_bounce_position.z, is_return)
	_last_shot_forced = _shot_pressure.is_forcing(
		player.global_position, depth, is_return and _point_serve_number == 1
	)
	_shot_pressure.watch_shot(
		0.0 if is_serve else ball.velocity.length(), player.opponent.global_position
	)
