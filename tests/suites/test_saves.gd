## Saving and loading matches and tournaments.
extends TestSuite


func after_each() -> void:
	SavedMatch.delete_saved(SavedMatch.Slot.MATCH)
	SavedMatch.delete_saved(SavedMatch.Slot.TOURNAMENT)


func test_match_goes_on_where_it_was_saved() -> void:
	seed(3)
	var data := MatchData.new()
	data.score.best_of_sets = 5
	for point in 137:
		data.rally_length = randi_range(1, 9)
		data.add_point(randi() % 2)
	var players: Array[PlayerData] = _players(2)
	var saved := SavedMatch.create(
		players,
		[0, InputDevice.NO_DEVICE_ID],
		SavedMatch.Slot.MATCH,
		true,
		Venue.with_surface(CourtSurface.Type.CLAY),
		data
	)
	saved.save()
	var loaded: SavedMatch = SavedMatch.load_saved(SavedMatch.Slot.MATCH)
	check(loaded != null, "the match is found")
	check(loaded.is_between(players[0], players[1]), "with its players")
	check(loaded.night_session, "at night")
	check_equal(loaded.surface, CourtSurface.Type.CLAY, "on clay")
	check_equal(loaded.venue.display_name, "Roland-Garros", "at its venue")
	check_equal(loaded.match_data.elapsed_seconds, data.elapsed_seconds, "match time")
	check_equal(_facts(loaded.match_data.score), _facts(data.score), "score")
	# The same points have to lead to the same end.
	while not data.score.is_match_over():
		var winner: int = randi() % 2
		data.add_point(winner)
		loaded.match_data.add_point(winner)
	check_equal(_facts(loaded.match_data.score), _facts(data.score), "score at the end")


func test_deleted_match_is_gone() -> void:
	var data := MatchData.new()
	(
		SavedMatch
		. create(_players(2), [0, 1], SavedMatch.Slot.MATCH, false, Venue.us_open(), data)
		. save()
	)
	SavedMatch.delete_saved(SavedMatch.Slot.MATCH)
	check(SavedMatch.load_saved(SavedMatch.Slot.MATCH) == null, "nothing to continue")


func _players(count: int) -> Array[PlayerData]:
	return GlobalGameData.get_ranked_players().slice(0, count)


func _facts(score: Score) -> Array:
	return [
		score.completed_sets,
		score.set_tiebreaks,
		score.sets,
		score.games,
		score.points,
		score.tiebreak_points,
		score.is_tiebreak,
		score.current_server,
		score.games_played,
	]
