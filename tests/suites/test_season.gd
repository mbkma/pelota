## Tournaments of all sizes, and seasons: points, ranking, form, rivals and saving.
extends TestSuite


func before_each() -> void:
	seed(11)


func after_each() -> void:
	SaveFiles.delete(Season.FILE_NAME)
	SaveFiles.delete(Tournament.FILE_NAME)
	GlobalGameData.season = null
	GlobalGameData.tournament = null


func test_every_draw_keeps_the_seeds_apart() -> void:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	for info in SeasonCalendar.load_calendar().events:
		var category: TournamentCategory = info.category
		var tournament := Tournament.create(info, players, players[2], 3)
		var lines: Array[PlayerData] = []
		for m in tournament.matches:
			lines.append_array(m.players)
		check_equal(lines.size(), category.draw_size, "%s: size of the draw" % info.display_name)
		for player in players.slice(0, category.draw_size):
			check_equal(lines.count(player), 1, "%s: everybody once" % info.display_name)
		@warning_ignore("integer_division")
		var half: int = category.draw_size / 2
		check(
			(lines.find(players[0]) < half) != (lines.find(players[1]) < half),
			"%s: seeds 1 and 2 in different halves" % info.display_name
		)
		check_equal(
			tournament.round_name(tournament.round_count() - 1),
			"Final",
			"%s: last round" % info.display_name
		)


func test_tournament_ends_with_a_champion() -> void:
	for info in SeasonCalendar.load_calendar().events:
		var tournament := Tournament.create(info, GlobalGameData.get_ranked_players(), null, 3)
		tournament.finish()
		check(tournament.is_over(), "%s is over" % info.display_name)
		check_equal(tournament.matches.size(), info.category.draw_size - 1, "matches")
		check_equal(
			tournament.win_loss(tournament.champion()),
			Vector2i(info.category.round_count(), 0),
			"the champion won every match"
		)


func test_first_ranking_is_the_real_one() -> void:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	var season := Season.create(players, players[9], 3)
	var ranking: Array[SeasonEntry] = season.ranking()
	for i in players.size():
		check_equal(ranking[i].player, players[i], "place %d" % (i + 1))


func test_points_replace_those_of_last_season() -> void:
	var season: Season = _season(5)
	var own: SeasonEntry = season.own_entry()
	var before: int = own.ranking_points()
	var defended: int = own.previous_points[0]
	_play_event(season)
	var result: SeasonResult = season.result_of_event(0)
	check_equal(own.points[0], result.points, "points of the result")
	check_equal(own.points[0], result.info.category.points_for(result.rounds_won), "by the round")
	check_equal(own.ranking_points(), before - defended + result.points, "ranking points")
	check_equal(season.event_index, 1, "the next tournament is up")
	check(absf(own.form) <= SeasonEntry.MAX_FORM, "form in its range")


func test_seasons_go_on() -> void:
	var season: Season = _season(20)
	for year in 2:
		while not season.is_over():
			_play_event(season)
		check_equal(season.year_end_ranks.size(), year + 1, "year-end ranks")
		var finals: SeasonResult = season.result_of_event(season.events().size() - 1)
		check(
			finals.champion in season.race().slice(0, 9).map(_player_of), "the best play the finals"
		)
		var totals: Array = season.entries.map(
			func(e: SeasonEntry) -> int: return e.season_points()
		)
		season.start_next_season()
		check_equal(
			season.entries.map(func(e: SeasonEntry) -> int: return e.ranking_points()),
			totals,
			"last season's points are to be defended"
		)
	check_equal(season.results.size(), 2 * season.events().size(), "results")
	check(season.rival() != null, "somebody was met more than once")


func test_rival_enters_the_small_tournaments() -> void:
	var season: Season = _season(0)
	season.entries[60].beaten = 2
	season.entries[60].lost_to = 2
	check_equal(season.rival(), season.entries[60], "the rival")
	season.event_index = 1
	for run in 5:
		season.start_event()
		check(season.tournament.has_entrant(season.entries[60].player), "the rival plays")
		check(season.tournament.has_entrant(season.player), "so does the player")
		check_equal(season.tournament.matches.size(), 16, "in a draw of 32")


func test_unqualified_player_sits_out_the_finals() -> void:
	var season: Season = _season(100)
	season.event_index = season.events().size() - 1
	for entry in season.entries:
		entry.points.fill(0)
		entry.points[-1] = SeasonEntry.NOT_PLAYED
	for i in 8:
		season.entries[i].points[0] = 100 - i
	check(not season.is_qualified(), "not among the best 8")
	season.start_event()
	check(season.tournament.is_over(), "the finals are simulated")
	season.finish_event()
	check_equal(season.results[-1].rounds_won, SeasonResult.NOT_ENTERED, "the player sat out")
	check(season.is_over(), "the season is over")


func test_season_is_saved_with_its_tournament() -> void:
	GlobalGameData.start_season(GlobalGameData.get_ranked_players()[3])
	GlobalGameData.start_season_event()
	GlobalGameData.season.own_entry().form = 2.5
	GlobalGameData.tournament.forms[GlobalGameData.season.player] = 2.5
	GlobalGameData.tournament.simulate_player_match()
	GlobalGameData.save_tournament()
	var season: Season = GlobalGameData.season
	var loaded: Season = Season.load_saved()
	check_equal(loaded.player, season.player, "player")
	check_equal(loaded.own_entry().form, 2.5, "form")
	check_equal(loaded.tournament.info, season.tournament.info, "tournament")
	check_equal(loaded.tournament.current_round, 1, "round")
	check_equal(loaded.tournament.forms.get(season.player), 2.5, "forms")
	check_equal(loaded.tournament.matches.size(), 64 + 32, "matches")
	GlobalGameData.continue_season(loaded, 0)
	GlobalGameData.tournament.finish()
	GlobalGameData.finish_season_event()
	check_equal(Season.load_saved().event_index, 1, "the next tournament")


func test_tournament_saved_before_there_were_others() -> void:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	var old := Tournament.create(TournamentInfo.us_open(), players, players[0], 3)
	old.info = null
	old.save()
	check_equal(Tournament.load_saved().info, TournamentInfo.us_open(), "it was the US Open")


## Clay suits the clay specialists, and a player in form wins more.
func test_surface_and_form_count_in_simulated_matches() -> void:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	var bonus: Callable = func(p: PlayerData) -> float:
		return CourtSurface.of_type(CourtSurface.Type.CLAY).specialist_bonus(p.stats)
	var order: Array[PlayerData] = players.duplicate()
	order.sort_custom(
		func(a: PlayerData, b: PlayerData) -> bool: return bonus.call(a) > bonus.call(b)
	)
	var chances: Dictionary[CourtSurface.Type, float] = {}
	for type: CourtSurface.Type in [CourtSurface.Type.CLAY, CourtSurface.Type.GRASS]:
		chances[type] = MatchSimulator.win_chance(
			order[0], order[-1], 3, 250, CourtSurface.of_type(type)
		)
	check(
		chances[CourtSurface.Type.CLAY] > chances[CourtSurface.Type.GRASS],
		"%s beats %s more often on clay: %s" % [order[0].last_name, order[-1].last_name, chances]
	)
	var in_form: float = MatchSimulator.win_chance(players[5], players[6], 3, 250, null, [5.0, 0.0])
	var out_of_form: float = MatchSimulator.win_chance(
		players[5], players[6], 3, 250, null, [-5.0, 0.0]
	)
	check(in_form > out_of_form + 0.1, "form: %.2f and %.2f" % [in_form, out_of_form])


func _season(player_index: int) -> Season:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	return Season.create(players, players[player_index], 3)


func _play_event(season: Season) -> void:
	season.start_event()
	season.tournament.finish()
	season.finish_event()


func _player_of(entry: SeasonEntry) -> PlayerData:
	return entry.player
