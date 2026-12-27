## The rules of tennis scoring (see Score).
extends TestSuite


func test_game_to_love() -> void:
	var score := Score.new()
	_win_points(score, 0, 4)
	check_equal(score.games, [1, 0] as Array[int], "games")
	check_equal(score.points, [0, 0] as Array[int], "points start anew")
	check_equal(score.current_server, 1, "the serve changes")


func test_deuce_and_advantage() -> void:
	var score := Score.new()
	_win_points(score, 0, 3)
	_win_points(score, 1, 3)
	score.add_point(0)
	check_equal(score.points[0], Score.TennisPoint.AD, "advantage")
	score.add_point(1)
	check_equal(
		score.points,
		[Score.TennisPoint.FORTY, Score.TennisPoint.FORTY] as Array[int],
		"back to deuce"
	)
	_win_points(score, 1, 2)
	check_equal(score.games, [0, 1] as Array[int], "two points from deuce win the game")


func test_set_needs_two_games_lead() -> void:
	var score: Score = _score_at(5, 5)
	_win_points(score, 0, 4)
	check_equal(score.sets, [0, 0] as Array[int], "6-5 is no set")
	_win_points(score, 0, 4)
	check_equal(score.completed_sets, [Vector2i(7, 5)] as Array[Vector2i], "7-5 is one")


func test_tiebreak() -> void:
	var score: Score = _score_at(6, 6)
	check(score.is_tiebreak, "a tiebreak is played at 6-6")
	var first_server: int = score.current_server
	var servers: Array[int] = []
	for point in 12:
		servers.append(score.current_server)
		score.add_point(point % 2)
	var a: int = first_server
	var b: int = 1 - first_server
	check_equal(servers, [a, b, b, a, a, b, b, a, a, b, b, a] as Array[int], "serve order")
	score.add_point(0)
	check(score.is_tiebreak, "7-6 does not win a tiebreak")
	score.add_point(0)
	check_equal(score.completed_sets, [Vector2i(7, 6)] as Array[Vector2i], "8-6 does")
	check_equal(score.set_tiebreaks, [Vector2i(8, 6)] as Array[Vector2i], "its points are kept")
	check_equal(score.current_server, b, "the receiver of its first point serves the next set")


func test_match_ends_with_enough_sets() -> void:
	for best_of in [3, 5]:
		var score := Score.new()
		score.best_of_sets = best_of
		@warning_ignore("integer_division")
		var needed: int = best_of / 2 + 1
		_win_points(score, 1, 24 * needed - 1)
		check(not score.is_match_over(), "best of %d is not over before the last point" % best_of)
		check_equal(score.point_importance(1), Score.PointImportance.MATCH, "match point")
		score.add_point(1)
		check(score.is_match_over(), "best of %d is over after %d sets" % [best_of, needed])


func test_change_of_ends() -> void:
	var score := Score.new()
	var changes: Array[int] = []
	var switched: bool = score.are_ends_switched()
	for game in 6:
		_win_points(score, 0, 4)
		if score.are_ends_switched() != switched:
			changes.append(game + 1)
			switched = not switched
	check_equal(changes, [1, 3, 5] as Array[int], "ends change after odd games")


func test_point_importance() -> void:
	var score := Score.new()
	_win_points(score, 1, 3)
	check(score.is_break_point(), "0-40 is a break point")
	check_equal(score.point_importance(1), Score.PointImportance.BREAK, "for the receiver")
	check_equal(score.point_importance(0), Score.PointImportance.NORMAL, "not for the server")
	score = _score_at(5, 0)
	_win_points(score, 0, 3)
	check_equal(score.point_importance(0), Score.PointImportance.SET, "set point")
	check_equal(score.points, [3, 0] as Array[int], "looking ahead changes nothing")


## Whatever happens, a finished set is one that tennis knows.
func test_random_matches_are_valid() -> void:
	seed(1)
	for run in 300:
		var score := Score.new()
		score.best_of_sets = [1, 3, 5].pick_random()
		var points: int = 0
		while not score.is_match_over() and points < 2000:
			score.add_point(randi() % 2)
			points += 1
		check(score.is_match_over(), "the match ends")
		for games in score.completed_sets:
			var high: int = maxi(games.x, games.y)
			var low: int = mini(games.x, games.y)
			check((high == 6 and low <= 4) or (high == 7 and low >= 5), "set %d-%d" % [high, low])


func _win_points(score: Score, player: int, count: int) -> void:
	for point in count:
		score.add_point(player)


## A score at `games0`-`games1` in the first set, neither leading by two games on the way.
func _score_at(games0: int, games1: int) -> Score:
	var score := Score.new()
	for game in maxi(games0, games1):
		if game < games0:
			_win_points(score, 0, 4)
		if game < games1:
			_win_points(score, 1, 4)
	return score
