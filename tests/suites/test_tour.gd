## What makes a career more than tournaments: the changing tour, qualifying, playing for the
## country, tactics, goals, the rival, the team's trust and injuries.
extends TestSuite

const CUP: String = "nations_cup"


func before_each() -> void:
	seed(11)


func after_each() -> void:
	SaveFiles.delete(Season.FILE_NAME)
	GlobalGameData.season = null
	GlobalGameData.tournament = null


func test_names_and_faces_of_newcomers() -> void:
	var taken: PackedStringArray = []
	for i in 60:
		var entry: SeasonEntry = Newcomers.invent(taken, 3)
		var player: PlayerData = entry.player
		check(player.last_name not in taken, "%s is new" % player.last_name)
		taken.append(player.last_name)
		check(player.body != null and player.appearance != null and player.racket != null, "a look")
		check(
			ResourceLoader.exists(CountryFlag.FLAG_DIR + player.country_code + ".svg"),
			"flag of %s" % player.country
		)
		check_equal(entry.age_in(5), player.age + 2, "older two seasons later")
		check(ScoutingReport.of(player).patterns.size() > 0, "can be scouted")
	check_equal(Newcomers.invent([], 1, "JPN").player.country_code, "JPN", "of a country")


## Old players go, young ones come, and the best of them get to the top.
func test_tour_changes() -> void:
	var season: Season = _season(60)
	var start: Array = season.entries.map(func(e: SeasonEntry) -> PlayerData: return e.player)
	for year in 6:
		season.week = SeasonCalendar.WEEKS + 1
		for entry in season.entries:
			entry.points.fill(randi() % 50)
		season.start_next_season()
		check_equal(season.entries.size(), start.size(), "a full tour")
		check_equal(season.outsiders.size(), TourChange.OUTSIDERS, "others wait")
	var newcomers: Array[SeasonEntry] = season.entries.filter(
		func(e: SeasonEntry) -> bool: return e.is_newcomer
	)
	check(newcomers.size() >= 6 * TourChange.MIN_NEW - 4, "%d newcomers" % newcomers.size())
	var best: float = 0.0
	for entry in newcomers:
		best = maxf(best, entry.player.stats.average())
	check(best > 77.0, "the best of them: %.1f" % best)
	check_equal(season.age_of(season.player), season.player.age + 6, "the player gets older")
	season.save()
	var loaded: Season = Season.load_saved()
	check_equal(loaded.entries.size(), start.size(), "saved")
	check_equal(
		loaded.outsiders[0].player.full_name(), season.outsiders[0].player.full_name(), "with names"
	)


## Who is ranked too low plays the qualifying first; who wins it plays the main draw the same week.
func test_qualifying() -> void:
	var ways: Dictionary[bool, int] = {true: 0, false: 0}
	for run in 40:
		if ways[true] > 0 and ways[false] > 0:
			break
		var season: Season = _season(110)
		var info: TournamentInfo = _event(
			"melbourne_open" if season.player.country_code != "AUS" else "us_open"
		)
		season.week = info.week
		check(season.needs_qualifying(info), "no. 111 has to qualify")
		season.enter(info)
		season.start_event()
		check(season.is_qualifying(), "the qualifying comes first")
		check_equal(season.current_event(), info, "of the tournament entered")
		check(season.tournament.has_entrant(season.player), "with the player")
		check_equal(season.tournament.matches.size(), 4, "eight players")
		season.tournament.finish()
		season.finish_week()
		var got_in: bool = season.tournament != null
		ways[got_in] += 1
		if got_in:
			check_equal(season.week, info.week, "still the same week")
			check(season.tournament.has_entrant(season.player), "in the main draw")
			check_equal(season.tournament.info, info, "of the tournament")
			season.tournament.finish()
			season.finish_week()
		var result: SeasonResult = season.result_of_event(season.events().find(info))
		check_equal(result.lost_qualifying, not got_in, "result")
		check(season.week > info.week, "the week is over")
	check(ways[true] > 0 and ways[false] > 0, "ways: %s" % ways)


func test_events_of_countries() -> void:
	var season: Season = _season(0)
	var olympics: TournamentInfo = _event("olympic_tournament")
	var index: int = season.events().find(olympics)
	check(index not in season.events_in(olympics.week), "not in the first season")
	season.number = 3
	check(index in season.events_in(olympics.week), "but in the third")
	season.week = olympics.week
	season.enter(olympics)
	season.start_event()
	var counts: Dictionary[String, int] = {}
	for m in season.tournament.matches:
		for player in m.players:
			counts[player.country_code] = counts.get(player.country_code, 0) + 1
	check(counts.values().max() <= 3, "three players of a country at most: %s" % counts)
	var before: int = season.own_entry().ranking_points()
	season.tournament.finish()
	season.finish_week()
	check_equal(season.own_entry().ranking_points(), before, "no points")
	var last: SeasonResult = season.result_of_event(index)
	if last.rounds_won == 5:
		check_equal(last.medal, SeasonResult.Medal.GOLD, "gold for the champion")
	var low: Season = _season(120)
	low.entries[120].player = low.player
	var better: int = 0
	for entry in low.ranking():
		if entry.player == low.player:
			break
		better += int(entry.player.country_code == low.player.country_code)
	check_equal(low.entry_refusal(_event(CUP)).is_empty(), better < 3, "selected by the country")


func test_nations_cup() -> void:
	var season: Season = _season(2)
	var info: TournamentInfo = _event(CUP)
	season.week = info.week
	season.enter(info)
	season.start_event()
	var cup: TeamCup = season.tournament as TeamCup
	check_equal(cup.teams.size(), 8, "teams")
	for team in cup.teams:
		check_equal(team.players.size(), 3, "players of %s" % team.country)
	check(cup.player_match() != null, "the player has a match")
	while cup.player_match():
		cup.simulate_player_match()
	cup.finish()
	check(cup.is_over(), "over")
	check_equal(cup.matches.size(), 3 * (4 + 2 + 1), "matches")
	var winners: int = 0
	for team in cup.teams:
		winners += int(cup.rounds_won(team.players[0]) == 3)
	check_equal(winners, 1, "one team wins three ties")
	check_equal(cup.rounds_won(cup.champion()), 3, "the champion's")
	season.save()
	check(Season.load_saved().tournament is TeamCup, "saved in the middle of it")
	season.finish_week()
	var result: SeasonResult = season.result_of_event(season.events().find(info))
	check(not result.country.is_empty(), "a country won: %s" % result.text())


func test_tactics_are_learned_and_studied() -> void:
	var season: Season = _season(40)
	var career: Career = season.career
	var tactic: Tactic = career.rules.tactics[2]
	var opponent: SeasonEntry = season.entries[10]
	var untrained: float = career.playbook.bonus(season, tactic, opponent.player)
	check(untrained > 0.0, "a plan helps")
	season.set_plan(1, WeekPlan.tactics(tactic))
	season.finish_week()
	check(career.playbook.knowledge_of(tactic) > 20.0, "learned")
	var trained: float = career.playbook.bonus(season, tactic, opponent.player)
	check(trained > untrained, "helps more")
	var shown := MatchTendencies.new()
	shown.deuce_serves = [0, 0, 12]
	for i in 3:
		career.playbook.plan = tactic
		career.playbook.note_match(season, opponent.player, shown)
	check(career.playbook.plan == null, "every match needs its own plan")
	check(career.playbook.bonus(season, tactic, opponent.player) < trained * 0.6, "known by now")
	var memory := OpponentMemory.new()
	opponent.study.recall(memory)
	check(memory.serve_habit(1, OpponentMemory.ServeSpot.WIDE) > 0.8, "the serve is expected")
	check_equal(memory.serve_habit(-1, OpponentMemory.ServeSpot.WIDE), 0.0, "only on that side")
	season.save()
	var loaded: Season = Season.load_saved()
	check_equal(loaded.entries[10].study.times_seen(tactic), 3, "saved")
	check(loaded.career.playbook.knowledge_of(tactic) > 20.0, "knowledge, too")


func test_goals_decide_about_the_reputation() -> void:
	for is_good: bool in [true, false]:
		var season: Season = _season(30)
		for ambition: SeasonGoals.Ambition in SeasonGoals.NAMES:
			check_equal(SeasonGoals.suggested(season, ambition).size(), 3, "goals")
		SeasonGoals.agree(season, SeasonGoals.Ambition.AMBITIOUS)
		for goal in season.career.goals:
			check(not goal.text().is_empty(), goal.text())
			goal.target = (1000 if goal.kind == SeasonGoal.Kind.RANK else 0) if is_good else 0
			if not is_good and goal.kind != SeasonGoal.Kind.RANK:
				goal.target = 100
		SeasonGoals.review(season)
		check_equal(season.career.reputation > 50.0, is_good, "reputation")
		var best: StaffMember = season.career.rules.staff[1]
		season.career.balance = 1000000
		var needed: int = best.needed_rank
		check_equal(
			season.career.hire_refusal(best, needed + 3).is_empty(), is_good, "the good coach comes"
		)


func test_rivalry_has_a_history() -> void:
	var season: Season = _season(0)
	var info: TournamentInfo = _event("miami_masters")
	season.week = info.week
	season.enter(info)
	season.start_event()
	season.tournament.finish()
	season.finish_week()
	var noted: int = 0
	for entry in season.entries:
		noted += entry.history.size()
		check_equal(entry.history.size(), entry.meetings(), "every meeting")
		for meeting in entry.history:
			check(meeting.text().contains("Miami"), meeting.text())
	check(noted > 0, "meetings")
	season.entries[7].beaten = 3
	season.entries[7].lost_to = 2
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	season.tournament = Tournament.create(info, players, season.player, 3)
	var before: int = season.career.news.size()
	CareerNews.rival_ahead(season)
	check_equal(season.career.news.size(), before + 1, season.career.news[-1].body_text())


func test_team_trusts_or_leaves() -> void:
	var season: Season = _season(20)
	var career: Career = season.career
	var coach: StaffMember = career.rules.staff[1]
	career.hire(coach, 1, 1)
	check_near(career.strength(coach.role), coach.strength, 0.001, "as good as expected at first")
	for week in 4:
		TeamSpirit.live_week(season, WeekPlan.training(career.rules.skills[0]), 0, null)
	check(career.strength(coach.role) > coach.strength, "better with trust")
	check(career.gain_of(WeekPlan.training(coach.specialty)) > 0.0, "specialty")
	career.trust[coach.role] = 5.0
	career.energy = 100.0
	for week in 60:
		TeamSpirit.live_week(season, WeekPlan.rest(), 0, null)
	check(not career.staff.has(coach.role), "gone without trust")
	check(career.news[-1].headline_text().contains(coach.full_name), "and in the newspaper")


func test_playing_with_an_injury() -> void:
	var season: Season = _season(20)
	var career: Career = season.career
	career.injury = "Shoulder Inflammation"
	career.injury_weeks = 4
	check(career.is_sidelined(), "out at first")
	career.pending_event = career.rules.injury_event
	career.rules.injury_event.choices[1].take(season)
	check(career.is_injured() and not career.is_sidelined(), "plays with it")
	var hurt: PlayerStatsProfile = season.stats_of(season.player)
	check_equal(hurt.serve_power, career.stats.serve_power - 14.0, "the serve suffers")
	check_equal(hurt.forehand, career.stats.forehand, "the forehand does not")
	career.is_treated = true
	check(season.stats_of(season.player).serve_power > hurt.serve_power, "treatment helps")
	var info: TournamentInfo = _event("adelaide_trophy")
	check(season.entry_refusal(info).is_empty(), "a tournament can be entered")
	var worse: int = 0
	for run in 60:
		career.injury_weeks = 4
		career.injury = "Shoulder Inflammation"
		career.plays_injured = true
		worse += int(InjuryCare.live_week(career, 3))
		check(career.injury_weeks >= 4, "it does not heal")
	check(worse > 10 and worse < 50, "worse %d times" % worse)
	career.plays_injured = true
	for week in 12:
		InjuryCare.live_week(career, 0)
	check(not career.is_injured() and not career.plays_injured, "healed")


func _season(player_index: int) -> Season:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	return Season.create(players, players[player_index], 3)


func _event(file_name: String) -> TournamentInfo:
	return load("res://scenes/tournament/events/%s.tres" % file_name)


func test_own_player() -> void:
	for style: String in PlayerGenerator.STYLE_STATS:
		var draft := PlayerDraft.new()
		draft.country = NamePools.load_pools().pick()
		draft.archetype = load("res://scenes/menus/create_player/archetypes/%s.tres" % style)
		draft.racket = PlayerGenerator.racket_names()[0]
		draft.pick_name([])
		draft.randomize_look()
		draft.backhand = randi_range(1, 2)
		var player: PlayerData = draft.build()
		check(absf(player.stats.average() - PlayerDraft.FIRST_LEVEL) < 2.0, "a beginner's ratings")
		var season: Season = Season.create(GlobalGameData.get_ranked_players(), player, 3)
		check(season.rank_of(player) > 100, "starts outside the top 100")
		check_equal(season.career.age, PlayerDraft.FIRST_AGE, "age")
		check(
			season.events().any(
				func(info: TournamentInfo) -> bool: return season.entry_refusal(info).is_empty()
			),
			"there is a tournament to play"
		)


func test_coach_makes_a_plan() -> void:
	var season: Season = Season.create(
		GlobalGameData.get_ranked_players(), GlobalGameData.get_ranked_players()[40], 3
	)
	var info: TournamentInfo = load("res://scenes/tournament/events/adelaide_trophy.tres")
	season.enter(info)
	season.start_event()
	var playbook: Playbook = season.career.playbook
	var opponent: PlayerData = season.tournament.player_match().opponent_of(season.player)
	playbook.prepare(season, opponent)
	check(playbook.plan == null, "no plan without a coach")
	playbook.prepared_for = ""
	season.career.hire(season.career.rules.staff_for(StaffMember.Role.COACH)[0], 1, 1)
	playbook.prepare(season, opponent)
	check(playbook.plan != null and season.tournament.plan_bonus > 0.0, "the coach has a plan")
	playbook.pick(season, null, opponent)
	playbook.prepare(season, opponent)
	check(playbook.plan == null, "the player may play without one")
