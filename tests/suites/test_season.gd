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
	var index: int = _index_of("Australian Open")
	season.week = season.events()[index].week
	var before: int = own.ranking_points()
	var defended: int = own.previous_points[index]
	_play_week(season, season.events()[index])
	var result: SeasonResult = season.result_of_event(index)
	check_equal(own.points[index], result.points, "points of the result")
	check_equal(
		own.points[index], result.info.category.points_for(result.rounds_won), "by the round"
	)
	check_equal(own.ranking_points(), before - defended + result.points, "ranking points")
	check_equal(season.week, season.events()[index].week + 2, "a Grand Slam takes two weeks")
	check(absf(own.form) <= SeasonEntry.MAX_FORM, "form in its range")


func test_seasons_go_on() -> void:
	var season: Season = _season(20)
	var held: int = 0
	for year in 2:
		held += (
			season
			. events()
			. filter(func(info: TournamentInfo) -> bool: return info.is_held_in(season.number))
			. size()
		)
		var entered: int = 0
		while not season.is_over():
			entered += int(_play_week(season, _first_open_event(season)))
		check(entered > 10, "only %d tournaments were open" % entered)
		check_equal(season.year_end_ranks.size(), year + 1, "year-end ranks")
		check_equal(season.results.size(), held, "every tournament has a result")
		var finals: SeasonResult = season.result_of_event(_index_of("Season Finals"))
		check(
			finals.champion in season.race().slice(0, 9).map(_player_of), "the best play the finals"
		)
		var totals: Dictionary[SeasonEntry, int] = {}
		for entry in season.entries:
			totals[entry] = entry.season_points()
		season.start_next_season()
		var stayed: int = 0
		for entry in season.entries:
			if entry in totals:
				stayed += 1
				check_equal(entry.ranking_points(), totals[entry], "points to be defended")
		check_equal(season.entries.size(), totals.size(), "a tour of the same size")
		check(stayed < totals.size(), "with new faces")
		check(season.own_entry() in totals, "the player stays")
	check(season.rival() != null, "somebody was met more than once")


## Nobody plays in two tournaments of a week, and the draws are full with and without the player.
func test_fields_of_a_week() -> void:
	var season: Season = _season(70)
	for event_name: String in ["Australian Open", "Rotterdam Cup", "Toronto Masters"]:
		var info: TournamentInfo = season.events()[_index_of(event_name)]
		season.week = info.week
		var taken: Array[PlayerData] = []
		for index in season.events_in(info.week):
			var event: TournamentInfo = season.events()[index]
			var field: Array[PlayerData] = SeasonField.new(season).entrants(event, taken, false)
			check_equal(field.size(), event.category.draw_size, "%s: size" % event.display_name)
			check(season.player not in field, "%s: without the player" % event.display_name)
			for entrant in field:
				check(entrant not in taken, "%s plays twice" % entrant.last_name)
			taken.append_array(field)


func test_rival_enters_the_small_tournaments() -> void:
	var season: Season = _season(0)
	season.entries[60].beaten = 2
	season.entries[60].lost_to = 2
	check_equal(season.rival(), season.entries[60], "the rival")
	var info: TournamentInfo = season.events()[_index_of("Buenos Aires Cup")]
	season.week = info.week
	season.enter(info)
	for run in 5:
		season.start_event()
		check(season.tournament.has_entrant(season.entries[60].player), "the rival plays")
		check(season.tournament.has_entrant(season.player), "so does the player")
		check_equal(season.tournament.matches.size(), 16, "in a draw of 32")
		season.tournament = null


func test_unqualified_player_sits_out_the_finals() -> void:
	var season: Season = _season(100)
	var index: int = _index_of("Season Finals")
	var info: TournamentInfo = season.events()[index]
	season.week = info.week
	for entry in season.entries:
		entry.points.fill(0)
		entry.points[index] = SeasonEntry.NOT_PLAYED
	for i in 8:
		season.entries[i].points[0] = 100 - i
	check(not season.entry_refusal(info).is_empty(), "not among the best 8")
	# Entered while still among them
	season.enter(info)
	check(season.current_event() == null, "no longer among the best 8")
	season.finish_week()
	check_equal(season.results[-1].info, info, "the finals are simulated")
	check_equal(season.results[-1].rounds_won, SeasonResult.NOT_ENTERED, "the player sat out")


func test_season_is_saved_with_its_tournament() -> void:
	GlobalGameData.start_season(GlobalGameData.get_ranked_players()[3])
	var season: Season = GlobalGameData.season
	season.week = 3
	season.enter(season.events()[_index_of("Australian Open")])
	season.own_entry().form = 2.5
	season.career.stats.forehand = 55.0
	season.career.plans[9] = WeekPlan.training(
		season.career.rules.skills[2], GlobalGameData.get_ranked_players()[8]
	)
	GlobalGameData.start_season_event()
	GlobalGameData.tournament.forms[season.player] = 2.5
	GlobalGameData.tournament.simulate_player_match()
	GlobalGameData.save_tournament()
	var loaded: Season = Season.load_saved()
	check_equal(loaded.player, season.player, "player")
	check_equal(loaded.own_entry().form, 2.5, "form")
	check_equal(loaded.career.stats.forehand, 55.0, "trained rating")
	check_equal(loaded.career.plan_of(9).skill, season.career.rules.skills[2], "planned skill")
	check_equal(loaded.career.plan_of(9).partner, season.career.plan_of(9).partner, "partner")
	check_equal(loaded.career.news.size(), season.career.news.size(), "news")
	check_equal(loaded.tournament.info, season.tournament.info, "tournament")
	check_equal(loaded.tournament.current_round, 1, "round")
	check_equal(loaded.tournament.forms.get(season.player), 2.5, "forms")
	check_equal(loaded.tournament.stats_of(season.player).forehand, 55.0, "ratings in the draw")
	check_equal(loaded.tournament.matches.size(), 64 + 32, "matches")
	GlobalGameData.continue_season(loaded, 0)
	GlobalGameData.tournament.finish()
	GlobalGameData.finish_season_week()
	check_equal(Season.load_saved().week, 5, "the week after")


## A season saved before there were weeks and a career goes on with its points.
func test_old_season_is_brought_up_to_date() -> void:
	var season: Season = _season(30)
	season.career = null
	season.week = 1
	season.event_index = 2
	for entry in season.entries:
		var previous: Array[int] = []
		var points: Array[int] = []
		for i in Season.OLD_CALENDAR.size():
			previous.append(100 + i)
			points.append(10 + i if i < 2 else SeasonEntry.NOT_PLAYED)
		entry.previous_points = previous
		entry.points = points
	var expected: int = season.own_entry().ranking_points()
	season.save()
	var loaded: Season = Season.load_saved()
	check(loaded.career != null, "there is a career")
	check_equal(loaded.own_entry().ranking_points(), expected, "ranking points")
	check_equal(loaded.own_entry().points[_index_of("Buenos Aires Cup")], 11, "a result")
	check_equal(loaded.week, loaded.events()[_index_of("Miami Masters")].week, "week")


func test_tournament_saved_before_there_were_others() -> void:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	var old := Tournament.create(TournamentInfo.us_open(), players, players[0], 3)
	old.info = null
	old.save()
	check_equal(Tournament.load_saved().info, TournamentInfo.us_open(), "it was the US Open")


## Clay suits the clay specialists, and a player in form wins more.
func test_surface_and_form_count_in_simulated_matches() -> void:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	var clay: CourtSurface = CourtSurface.of_type(CourtSurface.Type.CLAY)
	var bonus: Callable = func(p: PlayerData) -> float: return clay.specialist_bonus(p.stats)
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


## The chance of a game is that of its points played one by one.
func test_simulated_games_follow_from_the_points() -> void:
	for point_chance: float in [0.45, 0.64, 0.85]:
		var held: int = 0
		for game in 4000:
			var points: Array[int] = [0, 0]
			while maxi(points[0], points[1]) < 4 or absi(points[0] - points[1]) < 2:
				points[0 if randf() < point_chance else 1] += 1
			held += int(points[0] > points[1])
		check_near(MatchSimulator.hold_chance(point_chance), held / 4000.0, 0.03, "held games")


func _season(player_index: int) -> Season:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	return Season.create(players, players[player_index], 3)


func _index_of(event_name: String) -> int:
	var events: Array[TournamentInfo] = SeasonCalendar.load_calendar().events
	return events.find_custom(
		func(info: TournamentInfo) -> bool: return info.display_name == event_name
	)


func _first_open_event(season: Season) -> TournamentInfo:
	for index in season.events_in(season.week):
		if season.entry_refusal(season.events()[index]).is_empty():
			return season.events()[index]
	return null


## Lives through a week, with `info` played unless it is null. Returns whether it was.
func _play_week(season: Season, info: TournamentInfo) -> bool:
	if info:
		season.enter(info)
		season.start_event()
		# The main draw follows a qualifying that was won.
		while season.tournament:
			season.tournament.finish()
			season.finish_week()
		return true
	season.finish_week()
	return false


func _player_of(entry: SeasonEntry) -> PlayerData:
	return entry.player
