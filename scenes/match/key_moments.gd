## Lets the player step in only for the key moments of a tournament match (see
## Tournament.key_moments_only): the points in between are simulated with the chances of the
## MatchSimulator. A game that has come to a break, set or match point is played to its end, and so
## are the end of a close set, tiebreaks and the deciding set.
class_name KeyMoments
extends Node

## Freshness (see PlayerStamina) a simulated point costs, and meters run in it
const POINT_WEAR: float = 0.0015
const POINT_DISTANCE: float = 11.0
## Shots of a simulated point, at least and at most
const RALLY := Vector2i(1, 9)
## Shares of the first serves that are in, and of the points won on serve that are aces
const FIRST_SERVES_IN: float = 0.63
const ACES: float = 0.12
## Games both have from which on every point of a set is played
const CLOSE_GAMES: int = 4
const POINT_NAMES: Array[String] = ["0", "15", "30", "40", "AD"]

@export var match_manager: MatchManager
@export var card: KeyMomentCard

## Chance of each player to win a point on their serve, empty before the first one simulated
var _serve_chances: Array[float] = []
## The game (see Score.games_played) that is played to its end, -1 for none
var _key_game: int = -1


## Whether the next point is one to simulate.
func is_skipping() -> bool:
	var tournament: Tournament = GlobalGameData.tournament
	return tournament != null and tournament.key_moments_only and not _is_key()


## Simulates the points up to the next key moment and says on the card what it is about.
func play_on() -> void:
	var points: int = 0
	var won: int = 0
	var winner: int = 0
	while not _is_key():
		points += 1
		winner = _simulate_point()
		won += int(winner == 0)
	for i in 2:
		var player: Player = match_manager.get_player(i)
		player.start_freshness = maxf(
			player.get_freshness() - points * POINT_WEAR, PlayerStamina.MIN_FRESHNESS
		)
	var data: MatchData = match_manager.match_data
	match_manager.television_hud.on_point_played(data, winner)
	match_manager.stadium.show_match_time(data.elapsed_seconds)
	await card.show_moment(
		_title(), _situation(), tr("Without you: %d of %d points won") % [won, points]
	)


func _is_key() -> bool:
	var score: Score = match_manager.match_data.score
	if score.is_match_over() or score.is_tiebreak or _is_deciding_set() or _is_close_set():
		return true
	if score.games_played == _key_game:
		return true
	for i in 2:
		if score.point_importance(i) >= Score.PointImportance.BREAK:
			_key_game = score.games_played
			return true
	return false


func _is_deciding_set() -> bool:
	var score: Score = match_manager.match_data.score
	return score.best_of_sets > 1 and score.completed_sets.size() == score.best_of_sets - 1


func _is_close_set() -> bool:
	return match_manager.match_data.score.games.min() >= CLOSE_GAMES


## Plays a point without showing it. Returns who won it.
func _simulate_point() -> int:
	if _serve_chances.is_empty():
		_serve_chances = _find_serve_chances()
	var data: MatchData = match_manager.match_data
	var server: int = data.get_server()
	var winner: int = server if randf() < _serve_chances[server] else 1 - server
	data.rally_length = randi_range(RALLY.x, RALLY.y)
	_note_statistics(server, winner)
	var games: int = data.score.games_played
	data.add_point(winner)
	if data.score.games_played > games:
		for i in 2:
			match_manager.get_player(i).mental_state.on_game_result(i == winner)
	return winner


func _note_statistics(server: int, winner: int) -> void:
	var statistics: Array[MatchStatistics] = match_manager.match_data.statistics
	var serving: MatchStatistics = statistics[server]
	statistics[winner].total_points_won += 1
	serving.first_serves_total += 1
	if randf() < FIRST_SERVES_IN:
		serving.first_serves_in += 1
		serving.first_serve_points_played += 1
		serving.first_serve_points_won += int(winner == server)
	else:
		serving.second_serve_points_played += 1
		serving.second_serve_points_won += int(winner == server)
	if winner == server and randf() < ACES:
		serving.aces += 1
	elif randf() < 0.5:
		statistics[winner].winners += 1
	else:
		statistics[1 - winner].errors += 1
	for i in 2:
		statistics[i].distance_covered += POINT_DISTANCE


func _find_serve_chances() -> Array[float]:
	var ratings: Array[PlayerStatsProfile] = []
	var forms: Array[float] = []
	for i in 2:
		var player: PlayerData = match_manager.get_player(i).player_data
		ratings.append(GlobalGameData.stats_of(player))
		forms.append(GlobalGameData.form_of(player))
	forms[0] += GlobalGameData.tournament.plan_bonus
	return MatchSimulator.serve_chances(CourtSurface.current, forms, ratings)


## What makes the moment a key one, as the TV would call it.
func _title() -> String:
	var score: Score = match_manager.match_data.score
	var importance: int = maxi(score.point_importance(0), score.point_importance(1))
	if importance == Score.PointImportance.MATCH:
		return tr("MATCH POINT")
	if importance == Score.PointImportance.SET:
		return tr("SET POINT")
	if score.is_tiebreak:
		return tr("TIEBREAK")
	if importance == Score.PointImportance.BREAK:
		return tr("BREAK POINT")
	return tr("THE DECIDING SET") if _is_deciding_set() else tr("END OF THE SET")


## "4-4, 30-40, Sinner serves": the user's player first.
func _situation() -> String:
	var score: Score = match_manager.match_data.score
	var points: Array[int] = score.tiebreak_points if score.is_tiebreak else score.points
	var names: Array[String] = []
	for i in 2:
		names.append(str(points[i]) if score.is_tiebreak else POINT_NAMES[points[i]])
	return (
		tr("%d-%d, %s-%s, %s serves")
		% [
			score.games[0],
			score.games[1],
			names[0],
			names[1],
			match_manager.get_server().player_data.last_name,
		]
	)
