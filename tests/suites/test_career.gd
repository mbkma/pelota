## The career in a season: entries, training, invitations, energy, health, money and the team, and
## the screen that shows it all.
extends TestSuite

const SCREEN: String = "res://scenes/season/season_screen.tscn"


func before_each() -> void:
	seed(7)


func after_each() -> void:
	SaveFiles.delete(Season.FILE_NAME)
	GlobalGameData.season = null
	GlobalGameData.tournament = null


func test_ranking_decides_about_entries() -> void:
	var low: Season = _season(99)
	check(low.entry_refusal(_event("miami_masters")).is_empty(), "no. 100 at a Masters")
	check(low.needs_qualifying(_event("miami_masters")), "which has to be qualified for")
	check(low.entry_refusal(_event("canberra_challenger")).is_empty(), "no. 100 at a Challenger")
	check(low.entry_refusal(_event("melbourne_open")).is_empty(), "no. 100 at a Grand Slam")
	var high: Season = _season(4)
	check(high.entry_refusal(_event("miami_masters")).is_empty(), "no. 5 at a Masters")
	check(not high.entry_refusal(_event("canberra_challenger")).is_empty(), "no. 5 at a Challenger")
	high.week = 12
	check(not high.entry_refusal(_event("miami_masters")).is_empty(), "too late")


func test_tournament_takes_its_weeks() -> void:
	var season: Season = _season(10)
	var slam: TournamentInfo = _event("melbourne_open")
	season.set_plan(4, WeekPlan.health_work())
	season.enter(slam)
	check_equal(season.entered_event_in(4), slam, "also played in the second week")
	check(not season.career.plans.has(4), "what was planned there is dropped")
	season.set_plan(4, WeekPlan.rest())
	check(not season.has_entered(slam), "planning something else withdraws from it")
	season.finish_week()
	season.finish_week()
	season.finish_week()
	var result: SeasonResult = season.result_of_event(season.events().find(slam))
	check_equal(result.rounds_won, SeasonResult.NOT_ENTERED, "played without the player")


func test_training_improves_the_skill() -> void:
	var season: Season = _season(80)
	var career: Career = season.career
	var serve: Skill = career.rules.skills[0]
	var before: float = serve.value(career.stats)
	var alone: float = career.gain_of(WeekPlan.training(serve))
	var with_best: float = career.gain_of(WeekPlan.training(serve, season.ranking()[0].player))
	check(with_best > alone * 1.15, "a partner makes it better")
	career.drill_medal = Drill.Medal.GOLD
	check(career.gain_of(WeekPlan.training(serve)) > alone * 1.4, "so does a gold medal")
	career.drill_medal = Career.NO_DRILL
	season.set_plan(1, WeekPlan.training(serve))
	season.finish_week()
	check_near(serve.value(career.stats), before + alone, 0.001, "serve")
	check_equal(serve.value(season.player.stats), before, "the player's own data stays")
	check(
		(
			career.rules.skills[1].value(career.stats)
			< career.rules.skills[1].value(career.season_start_stats)
		),
		"what is not trained gets a little worse"
	)


## Ratings above the usual win more matches.
func test_ratings_count_in_simulated_matches() -> void:
	var players: Array[PlayerData] = [_players()[60], _players()[61]]
	var better: PlayerStatsProfile = players[0].stats.duplicate()
	for skill in CareerRules.load_rules().skills:
		skill.change(better, 10.0)
	var usual: float = MatchSimulator.win_chance(players[0], players[1], 3, 400)
	var trained: float = MatchSimulator.win_chance(
		players[0], players[1], 3, 400, null, [0.0, 0.0], [better, players[1].stats]
	)
	check(trained > usual + 0.1, "%.2f with training, %.2f without" % [trained, usual])


func test_better_players_refuse_more_often() -> void:
	var season: Season = _season(60)
	var order: Array[SeasonEntry] = season.ranking()
	var last: float = 0.0
	for rank in [1, 10, 30, 70]:
		var chance: float = Invitations.acceptance(season, order[rank - 1].player, order)
		check(chance > last, "no. %d accepts with %.2f" % [rank, chance])
		last = chance
	check(Invitations.acceptance(season, order[0].player, order) < 0.1, "the best hardly ever")
	var alone: float = Invitations.acceptance(season, order[9].player, order)
	season.career.staff[StaffMember.Role.MANAGER] = (
		season.career.rules.staff_for(StaffMember.Role.MANAGER)[2]
	)
	check(Invitations.acceptance(season, order[9].player, order) > alone + 0.1, "a manager helps")


func test_invitation_is_planned_or_declined() -> void:
	var season: Season = _season(60)
	var skill: Skill = season.career.rules.skills[1]
	var asked: Dictionary[bool, int] = {true: 0, false: 0}
	for entry in season.ranking().slice(20, 50):
		var accepts: bool = Invitations.invite(season, entry.player, skill, 2)
		asked[accepts] += 1
		if accepts:
			check_equal(season.career.plan_of(2).partner, entry.player, "planned")
		else:
			check(
				not Invitations.refusal(season, entry.player, 2, season.ranking()).is_empty(),
				"not asked twice"
			)
	check(asked[true] > 0 and asked[false] > 0, "answers: %s" % asked)
	var busy: String = Invitations.refusal(season, _players()[0], 3, season.ranking())
	check(busy.contains("Australian Open"), "the best plays the Grand Slam: '%s'" % busy)


func test_energy_and_health() -> void:
	var career: Career = _season(50).career
	var training: WeekPlan = WeekPlan.training(career.rules.skills[7])
	check(career.energy_change(training) < 0.0, "training is tiring")
	check(career.energy_change(WeekPlan.rest()) > 0.0, "rest is not")
	check(career.energy_change(WeekPlan.rest(), 7) < 0.0, "seven matches are")
	check_equal(career.form(), 0.0, "fresh")
	career.energy = 0.0
	check_equal(career.form(), -career.rules.tired_form, "without energy")
	career.health = 50.0
	career.live_week(WeekPlan.health_work(), 0)
	check(career.health > 50.0, "health work")


func test_injury_keeps_the_player_out() -> void:
	var season: Season = _season(50)
	season.career.injury = "Blister"
	season.career.injury_weeks = 2
	var trophy: TournamentInfo = _event("adelaide_trophy")
	season.enter(trophy)
	check(season.current_event() == null, "not with an injury")
	check(not season.entry_refusal(trophy).is_empty(), "nor can it be entered")
	season.finish_week()
	check(season.career.is_injured(), "a week left")
	season.finish_week()
	check(not season.career.is_injured(), "fit again")


func test_injuries_happen_most_to_tired_players() -> void:
	var injuries: Dictionary[float, int] = {}
	for energy: float in [100.0, 10.0]:
		injuries[energy] = 0
		var career: Career = _season(50).career
		for week in 2000:
			career.injury_weeks = 0
			career.energy = energy
			career.health = 60.0
			if career.live_week(WeekPlan.training(career.rules.skills[0]), 0):
				injuries[energy] += 1
				check(career.is_injured(), "injured")
	check(injuries[100.0] > 0, "also fresh ones get injured")
	check(injuries[10.0] > 2 * injuries[100.0], "injuries by energy: %s" % injuries)


func test_money() -> void:
	var season: Season = _season(80)
	var career: Career = season.career
	var before: int = career.balance
	var info: TournamentInfo = _event("canberra_challenger")
	season.enter(info)
	season.start_event()
	season.tournament.finish()
	season.finish_week()
	var rounds: int = season.result_of_event(season.events().find(info)).rounds_won
	var prize: int = info.category.prize_for(rounds)
	check_equal(career.season_sum(LedgerEntry.Kind.PRIZE_MONEY, 1), prize, "prize money")
	check_equal(career.season_sum(LedgerEntry.Kind.TRAVEL, 1), -info.category.travel_cost, "travel")
	var sum: int = 0
	for entry in career.ledger:
		sum += entry.amount
	check_equal(career.balance, before + sum, "every change is booked")
	check_equal(LedgerEntry.money_text(1250000), "$1,250,000", "text")
	check_equal(LedgerEntry.money_text(-800), "-$800", "text of a loss")


func test_team() -> void:
	var season: Season = _season(99)
	var career: Career = season.career
	var coaches: Array[StaffMember] = career.rules.staff_for(StaffMember.Role.COACH)
	check(not career.hire_refusal(coaches[2], 100).is_empty(), "the best coach wants a top player")
	career.balance = 100000
	check(career.hire_refusal(coaches[0], 100).is_empty(), "the first one does not")
	var alone: float = career.gain_of(WeekPlan.training(career.rules.skills[0]))
	career.hire(coaches[0], 1, 1)
	check_equal(career.balance, 100000 - 2 * coaches[0].wage, "signing")
	var coached: float = career.gain_of(WeekPlan.training(career.rules.skills[0]))
	check_near(coached, alone * 1.25, 0.001, "a coach makes training better")
	career.balance = 0
	season.finish_week()
	career.balance = -50000
	season.finish_week()
	check(career.staff.is_empty(), "nobody works without wages")


## Every role has somebody for everybody.
func test_rules_are_complete() -> void:
	var rules: CareerRules = CareerRules.load_rules()
	for role: StaffMember.Role in StaffMember.ROLE_NAMES:
		var members: Array[StaffMember] = rules.staff_for(role)
		check(
			members.any(func(m: StaffMember) -> bool: return m.needed_rank == 0), "role %d" % role
		)
	var rated: Array[StringName] = []
	for skill in rules.skills:
		rated.append_array(skill.ratings)
	var stats := PlayerStatsProfile.new()
	for property in stats.get_script().get_script_property_list():
		if property["type"] == TYPE_FLOAT:
			check_equal(rated.count(property["name"]), 1, "skills with %s" % property["name"])
	for info in SeasonCalendar.load_calendar().events:
		var category: TournamentCategory = info.category
		check_equal(category.prize_money.size(), category.points.size(), info.display_name)
		check(
			ResourceLoader.exists(CountryFlag.FLAG_DIR + info.country_code + ".svg"), info.location
		)


func test_contracts_pay_for_goals() -> void:
	var season: Season = _season(50)
	var career: Career = season.career
	check_equal(career.deals.size(), career.rules.brands.size(), "an offer of every brand")
	var deal: SponsorDeal = career.deals[0]
	check_equal(deal.goal, SponsorDeal.Goal.WINS, "goal")
	career.sign_deal(deal)
	check_equal(career.signed_deals(), [deal] as Array[SponsorDeal], "signed")
	check(
		(
			(
				career
				. deals
				. filter(func(other: SponsorDeal) -> bool: return other.product == deal.product)
				. size()
			)
			== 1
		),
		"no other for the same product"
	)
	season.own_entry().wins = deal.target - 1
	season._check_deals()
	check(not deal.is_reached, "one win is missing")
	season.own_entry().wins += 1
	var before: int = career.balance
	season._check_deals()
	season._check_deals()
	check_equal(career.balance, before + deal.bonus, "the bonus is paid once")


func test_decisions() -> void:
	var season: Season = _season(50)
	var career: Career = season.career
	for role: StaffMember.Role in StaffMember.ROLE_NAMES:
		career.staff[role] = career.rules.staff_for(role)[0]
	season.enter(_event("canberra_challenger"))
	season.enter(_event("melbourne_open"))
	var seen: Dictionary[CareerEvent, bool] = {}
	for week in 900:
		season.week = 1
		career.energy = 40.0
		career.popularity = 50.0
		career.trust[StaffMember.Role.COACH] = [30.0, 50.0, 80.0].pick_random()
		season.enter(_event("melbourne_open"))
		season._bring_event()
		if career.pending_event:
			seen[career.pending_event] = true
			var choice: CareerChoice = career.pending_event.choices[0]
			var energy: float = career.energy
			choice.take(season)
			check_near(career.energy, clampf(energy + choice.energy, 0.0, 100.0), 0.01, "energy")
			check(career.pending_event == null, "decided")
	check_equal(seen.size(), career.rules.events.size() - 1, "all but that of a rival")


## The screen and its windows open, and the buttons do what they say.
func test_screen() -> void:
	GlobalGameData.start_season(_players()[70])
	var season: Season = GlobalGameData.season
	var screen: SeasonScreen = load(SCREEN).instantiate()
	add_child(screen)
	for week in [1, 3, 48]:
		screen._open_week(week)
		await get_tree().process_frame
		screen._week_window.close()
	var event: TournamentInfo = _event("adelaide_trophy")
	screen._open_week(1)
	screen._week_window._on_entry_toggled(event)
	check(season.has_entered(event), "entered")
	screen._week_window._on_plan_picked(WeekPlan.training(season.career.rules.skills[0]))
	check(not season.has_entered(event), "training instead")
	screen._partner_window.open(season, 1, season.career.rules.skills[0])
	for frame in 3:
		await get_tree().process_frame
	screen._partner_window.close()
	screen._week_window._on_entry_toggled(event)
	screen._week_window.close()
	check(screen._play_button.visible, "the tournament can be played")
	screen._simulate_button.pressed.emit()
	check_equal(season.week, 2, "the week is over")
	season.enter(_event("melbourne_open"))
	season.career.pending_event = null
	screen._next_event_button.pressed.emit()
	check(
		season.week == 3 or season.career.is_injured() or season.career.pending_event,
		"the next tournament is up"
	)
	screen._team_window.open(season)
	screen._team_window._on_hire_requested(season.career.rules.staff[0])
	screen._team_window.close()
	screen._sponsors_window.open(season)
	screen._sponsors_window._on_sign_requested(season.career.deals[0])
	screen._sponsors_window.close()
	season.career.pending_event = season.career.rules.events[0]
	screen._show_event()
	screen._event_window._on_choice_pressed(0)
	check(season.career.pending_event == null, "decided")
	for window: Node in [
		screen._finances_window,
		screen._news_window,
		screen._ranking_window,
		screen._career_window,
	]:
		window.open(season)
		for frame in 3:
			await get_tree().process_frame
		window.close()
	check_equal(Season.load_saved().career.staff.size(), 1, "saved")
	screen.queue_free()
	await get_tree().process_frame


func _players() -> Array[PlayerData]:
	return GlobalGameData.get_ranked_players()


func _season(player_index: int) -> Season:
	return Season.create(_players(), _players()[player_index], 3)


func _event(file_name: String) -> TournamentInfo:
	return load("res://scenes/tournament/events/%s.tres" % file_name)
