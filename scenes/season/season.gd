## A career on the tour, season by season: a year of weeks with tournaments on all surfaces, a world
## ranking and rivals. The user plays one player, everybody else is simulated.
##
## The user plans the player's weeks (see Career): which tournaments to enter, as the ranking
## allows, and what to work on in the others, alone or with players who accept an invitation.
##
## The ranking works like the real one: the points of a tournament replace those of the same
## tournament a year before, so a good result has to be defended. The first season starts from the
## players' real ranking. Results also move the players' form, which makes them play better or
## worse at the next tournaments, and over the years young players get better, old ones retire and
## new ones join the tour (see TourChange).
## The player the user meets most becomes the rival, and enters the same small tournaments.
class_name Season
extends Resource

const FILE_NAME: String = "season.tres"
## Ranking points at the start of the first season: those of the best player, and how fast they
## fall with the rank
const START_POINTS: float = 10000.0
const START_POINTS_FALL: float = 0.9
## Matches against a player that make a rival
const RIVAL_MEETINGS: int = 2
## The calendar of seasons saved before there were weeks (see _upgrade)
const OLD_CALENDAR: PackedStringArray = [
	"Australian Open",
	"Buenos Aires Cup",
	"Miami Masters",
	"Barcelona Cup",
	"Madrid Masters",
	"Roland-Garros",
	"Berlin Cup",
	"Wimbledon",
	"Toronto Masters",
	"US Open",
	"Shanghai Masters",
	"Season Finals",
]
## Share of the rounds a seed's place promises that it is expected to win
const SEED_EXPECTATION: float = 0.8

@export var player: PlayerData
## 1 for the first season
@export var number: int = 1
@export var entries: Array[SeasonEntry] = []
## Young players without a place on the tour, who play the qualifying (see TourChange)
@export var outsiders: Array[SeasonEntry] = []
## Week of the season (from 1); past the last one the season is over
@export var week: int = 1
## The player's ratings, energy, money, team and plans
@export var career: Career
## Index in the calendar of the tournament being played
@export var event_index: int = 0
## The tournament being played, null in between
@export var tournament: Tournament
## The qualifying the player finished this week, null without one
@export var qualifying: Tournament
## Sets of the player's own matches
@export var best_of_sets: int = 3
## Whether the player only plays the key moments of their matches (see KeyMoments)
@export var key_moments_only: bool = false
## Finished tournaments of all seasons, the oldest first
@export var results: Array[SeasonResult] = []
## World ranking at the end of each finished season
@export var year_end_ranks: Array[int] = []

var calendar: SeasonCalendar = SeasonCalendar.load_calendar()


## A new career of `own_player` among `ranked` (best ranked first).
static func create(ranked: Array[PlayerData], own_player: PlayerData, sets: int) -> Season:
	var season := Season.new()
	season.player = own_player
	season.best_of_sets = sets
	var field: Array[PlayerData] = ranked.duplicate()
	if not field.has(own_player):
		field.append(own_player)
	for i in field.size():
		var entry := SeasonEntry.new()
		entry.player = field[i]
		entry.previous_points = start_points(i + 1)
		entry.points.resize(entry.previous_points.size())
		entry.points.fill(SeasonEntry.NOT_PLAYED)
		season.entries.append(entry)
	TourChange.fill_outsiders(season)
	season.career = Career.create(own_player, season.rank_of(own_player))
	season.career.offer_deals(season.rank_of(own_player))
	CareerNews.season_begins(season)
	return season


static func load_saved() -> Season:
	var saved := SaveFiles.load_resource(FILE_NAME) as Season
	if not saved:
		return null
	if not saved.career:
		saved._upgrade()
	saved._fill_gaps()
	return saved


func save() -> void:
	SaveFiles.save_resource(self, FILE_NAME)


func events() -> Array[TournamentInfo]:
	return calendar.events


## Indices of the tournaments that begin in `in_week` of this season.
func events_in(in_week: int) -> Array[int]:
	return calendar.events_starting_in(in_week).filter(
		func(index: int) -> bool: return events()[index].is_held_in(number)
	)


func is_over() -> bool:
	return week > SeasonCalendar.WEEKS


## The tournament the player plays this week, null for a week without one.
func current_event() -> TournamentInfo:
	if tournament:
		return events()[event_index]
	if is_over() or career.is_sidelined():
		return null
	var plan: WeekPlan = career.plan_of(week)
	if plan.kind != WeekPlan.Kind.TOURNAMENT or not _is_qualified_for(plan.event):
		return null
	return plan.event


## The next week from now on with a tournament the player entered, 0 if there is none.
func next_event_week() -> int:
	for later in range(week, SeasonCalendar.WEEKS + 1):
		if career.plan_of(later).kind == WeekPlan.Kind.TOURNAMENT:
			return later
	return 0


## The surface of the next tournament the player entered, a hard court without one.
func next_surface() -> CourtSurface.Type:
	var next: int = next_event_week()
	return career.plan_of(next).event.surface if next > 0 else CourtSurface.Type.HARD


## The tournament the player entered that is played in `in_week`, also in its second week.
func entered_event_in(in_week: int) -> TournamentInfo:
	for start in [in_week, in_week - 1]:
		var plan: WeekPlan = career.plan_of(start)
		if plan.kind == WeekPlan.Kind.TOURNAMENT:
			var is_out: bool = start < in_week and _lost_qualifying(plan.event)
			if start + plan.event.category.weeks > in_week and not is_out:
				return plan.event
	return null


## Why the player may not enter `info`, "" if they may. At home a wild card makes up for the
## ranking.
func entry_refusal(info: TournamentInfo) -> String:
	var category: TournamentCategory = info.category
	if info.week < week or (info.week == week and is_week_fixed()):
		return TranslationServer.translate("Too late")
	if career.is_sidelined() and info.week < week + career.injury_weeks:
		return TranslationServer.translate("Injured")
	if info.category.is_national() and not _is_qualified_for(info):
		return (
			TranslationServer.translate("Only for the best %d of your country")
			% category.players_per_country
		)
	if not _is_qualified_for(info):
		return (
			TranslationServer.translate("Only for the best %d of the season") % category.draw_size
		)
	return _ranking_refusal(info)


func _ranking_refusal(info: TournamentInfo) -> String:
	var category: TournamentCategory = info.category
	var rank: int = rank_of(player)
	if category.best_rank > 0 and rank < category.best_rank:
		return TranslationServer.translate("Only from rank %d on") % category.best_rank
	if not needs_wild_card(info) or _has_wild_card(info):
		return ""
	var worst_rank: int = category.qualifying_rank if category.qualifying else category.worst_rank
	if worst_rank > 0 and rank > worst_rank:
		return TranslationServer.translate("Only for the top %d") % worst_rank
	return ""


func _has_wild_card(info: TournamentInfo) -> bool:
	return info.country_code == player.country_code


## Whether the ranking alone is not enough to enter `info`.
func needs_wild_card(info: TournamentInfo) -> bool:
	return info.category.worst_rank > 0 and rank_of(player) > info.category.worst_rank


## Whether the player has to win the qualifying of `info` first.
func needs_qualifying(info: TournamentInfo) -> bool:
	return info.category.qualifying != null and needs_wild_card(info) and not _has_wild_card(info)


## Enters `info`; the plans for its weeks are dropped.
func enter(info: TournamentInfo) -> void:
	for taken in range(info.week, info.week + info.category.weeks):
		_drop_plan(taken)
	career.plans[info.week] = WeekPlan.tournament(info)


func withdraw(info: TournamentInfo) -> void:
	_drop_plan(info.week)


func has_entered(info: TournamentInfo) -> bool:
	return career.plan_of(info.week).event == info


## Plans `plan` for `in_week`; a tournament entered for it is off.
func set_plan(in_week: int, plan: WeekPlan) -> void:
	_drop_plan(in_week)
	career.plans[in_week] = plan


## The players by ranking points, best first.
func ranking() -> Array[SeasonEntry]:
	return _sorted(func(entry: SeasonEntry) -> int: return entry.ranking_points())


## The players by the points of this season only: the best play the last tournament.
func race() -> Array[SeasonEntry]:
	return _sorted(func(entry: SeasonEntry) -> int: return entry.season_points())


func rank_of(ranked_player: PlayerData) -> int:
	return ranking().find(entry_of(ranked_player)) + 1


## Null for a player without a place on the tour.
func entry_of(entry_player: PlayerData) -> SeasonEntry:
	for entry in entries:
		if entry.player == entry_player:
			return entry
	return null


func own_entry() -> SeasonEntry:
	return entry_of(player)


## The player the user met most, the closest record first; null until there is one.
func rival() -> SeasonEntry:
	var best: SeasonEntry = null
	for entry in entries:
		if entry.meetings() < RIVAL_MEETINGS:
			continue
		if best == null or _rivalry(entry) > _rivalry(best):
			best = entry
	return best


## How old `player_asked` is now.
func age_of(player_asked: PlayerData) -> int:
	if player_asked == player:
		return career.age
	for entry in entries + outsiders:
		if entry.player == player_asked:
			return entry.age_in(number)
	return player_asked.age


## The ratings of `rated` in this career.
func stats_of(rated: PlayerData) -> PlayerStatsProfile:
	return InjuryCare.match_stats(career) if rated == player else rated.stats


## Draws the tournament the player plays this week, or its qualifying if that has to be won first.
func start_event() -> void:
	var info: TournamentInfo = current_event()
	event_index = events().find(info)
	var field := SeasonField.new(self)
	if needs_qualifying(info) and not qualifying:
		tournament = _draw(Qualifying.info_of(info), field.qualifying_entrants(info), player)
		tournament.best_of_sets = Qualifying.BEST_OF_SETS
		tournament.key_moments_only = key_moments_only
		return
	tournament = _draw(info, field.entrants(info, field.busy_players(info), true), player)
	tournament.key_moments_only = key_moments_only
	CareerNews.rival_ahead(self)


## Whether the qualifying of a tournament is being played.
func is_qualifying() -> bool:
	return tournament != null and tournament.is_qualifying()


## Ends the week: books the player's tournament if there was one, simulates the others, and has the
## player live through it. A tournament of two weeks ends both. After a qualifying that was won the
## week goes on with the main draw.
func finish_week() -> void:
	assert(not tournament or tournament.is_over(), "The tournament is not over")
	if tournament:
		_book_meetings()
	if is_qualifying():
		qualifying = tournament
		tournament = null
		if Qualifying.leads_on(self, qualifying):
			start_event()
			return
	elif tournament:
		best_of_sets = tournament.best_of_sets
	var weeks: int = tournament.info.category.weeks if tournament else 1
	for i in weeks:
		_end_week()


## Goes on to the next season: this season's points are now those to defend.
func start_next_season() -> void:
	assert(is_over(), "The season is not over")
	number += 1
	week = 1
	for entry in entries:
		# An event that is not held every year stays unplayed.
		for i in entry.points.size():
			entry.previous_points[i] = maxi(entry.points[i], 0)
		entry.points.fill(SeasonEntry.NOT_PLAYED)
		entry.wins = 0
		entry.losses = 0
		entry.titles = 0
		entry.rest()
	TourChange.apply(self)
	career.start_year(number)
	career.offer_deals(rank_of(player))
	CareerNews.season_begins(self)


## The player's result at calendar event `index` this season, null if not played yet.
func result_of_event(index: int) -> SeasonResult:
	for result in results:
		if result.season == number and result.info == events()[index]:
			return result
	return null


## Tournaments the player won, over all seasons.
func title_count() -> int:
	return results.filter(func(result: SeasonResult) -> bool: return result.is_title()).size()


func _is_qualified_for(info: TournamentInfo) -> bool:
	if info.category.is_national():
		return NationalTeams.is_selected(self, info.category)
	return not info.category.qualified_only or race().find(own_entry()) < info.category.draw_size


## Whether what is planned for this week has begun and cannot be changed any more.
func is_week_fixed() -> bool:
	return tournament != null or career.drill_medal != Career.NO_DRILL


## Drops what is planned for `in_week`, also a tournament that began the week before.
func _drop_plan(in_week: int) -> void:
	var entered: TournamentInfo = entered_event_in(in_week)
	career.plans.erase(entered.week if entered else in_week)


func _end_week() -> void:
	var rank_before: int = rank_of(player)
	var first_before: SeasonEntry = ranking()[0]
	var plan: WeekPlan = career.plan_of(week)
	var matches: int = 0
	var own_result: SeasonResult = null
	var taken: Array[PlayerData] = []
	if qualifying:
		matches = qualifying.matches_of(player).size()
		taken = _players_in(qualifying)
	if tournament:
		matches += tournament.matches_of(player).size()
		own_result = _book(tournament, event_index)
		taken.append_array(_players_in(tournament))
		tournament = null
	elif qualifying:
		pass
	elif plan.kind == WeekPlan.Kind.TOURNAMENT:
		# Injured or not qualified
		plan = WeekPlan.rest()
		career.plans.erase(week)
	for index in events_in(week):
		if entries[0].points[index] != SeasonEntry.NOT_PLAYED:
			continue
		var others: Tournament = _draw(
			events()[index], SeasonField.new(self).entrants(events()[index], taken, false), null
		)
		others.finish()
		taken.append_array(_players_in(others))
		_book(others, index)
	if qualifying:
		Qualifying.book(self, event_index, result_of_event(event_index))
		qualifying = null
	_live_week(plan, matches, own_result)
	CareerNews.ranking_changed(self, rank_before, first_before)
	career.best_rank = mini(career.best_rank, rank_of(player))
	career.rank_history.append(rank_of(player))
	_update_popularity(own_result)
	_check_deals()
	week += 1
	_bring_event()
	if is_over():
		year_end_ranks.append(rank_of(player))
		SeasonGoals.review(self)
		CareerNews.season_ends(self)
	else:
		CareerNews.week_begins(self)


## The player's side of the week: money, training, energy and health.
func _live_week(plan: WeekPlan, matches: int, own_result: SeasonResult) -> void:
	var rank: int = rank_of(player)
	var sponsors: int = career.sponsor_money(rank) + career.deal_money()
	career.book(LedgerEntry.Kind.SPONSORS, sponsors, number, week)
	if own_result:
		var prize: int = own_result.info.category.prize_for(own_result.rounds_won)
		career.book(LedgerEntry.Kind.PRIZE_MONEY, prize, number, week)
	if not career.is_injured() or matches > 0:
		var kind: LedgerEntry.Kind = LedgerEntry.Kind.TRAINING
		if plan.kind == WeekPlan.Kind.TOURNAMENT:
			kind = LedgerEntry.Kind.TRAVEL
		elif plan.kind == WeekPlan.Kind.HEALTH:
			kind = LedgerEntry.Kind.MEDICAL
		career.book(kind, -career.cost_of(plan), number, week)
		if plan.partner:
			CareerNews.trained_together(self, plan)
	TeamSpirit.live_week(self, plan, matches, own_result)
	for member in career.pay_team(number, week):
		CareerNews.left_unpaid(self, member)
	var was_injured: bool = career.is_injured()
	var new_injury: InjuryType = career.live_week(plan, matches)
	if new_injury:
		if not was_injured and new_injury.can_play:
			career.pending_event = career.rules.injury_event
		career.book(LedgerEntry.Kind.MEDICAL, -career.rules.injury_cost, number, week)
		if was_injured:
			CareerNews.injury_got_worse(self)
		else:
			CareerNews.injured(self)
	elif was_injured and not career.is_injured():
		CareerNews.fit_again(self)


func _update_popularity(own_result: SeasonResult) -> void:
	var rules: CareerRules = career.rules
	var popularity: float = lerpf(
		career.popularity, career.deserved_popularity(rank_of(player)), rules.popularity_drift
	)
	if own_result:
		popularity += own_result.rounds_won * rules.popularity_per_win
		if own_result.is_title():
			popularity += own_result.points / 1000.0 * rules.popularity_per_title
	career.popularity = clampf(popularity, 0.0, 100.0)


## Pays the bonus of every contract whose goal is reached; a ranking counts at the end of the year.
func _check_deals() -> void:
	for deal in career.signed_deals():
		var progress: int = deal.progress(self)
		var is_done: bool = progress >= deal.target
		if deal.goal == SponsorDeal.Goal.RANK:
			is_done = week == SeasonCalendar.WEEKS and progress <= deal.target
		if deal.is_reached or not is_done:
			continue
		deal.is_reached = true
		career.book(LedgerEntry.Kind.SPONSORS, deal.bonus, number, week)
		CareerNews.goal_reached(self, deal)


## Now and then something comes up that asks for a decision.
func _bring_event() -> void:
	career.weeks_since_event += 1
	if career.pending_event:
		return
	if is_over() or career.is_injured() or career.weeks_since_event <= career.rules.event_pause:
		return
	if randf() >= career.rules.event_chance:
		return
	var possible: Array[CareerEvent] = career.rules.events.filter(
		func(event: CareerEvent) -> bool:
			return (
				event != career.last_event
				and event.can_happen(career, rival() != null, next_event_week() > 0)
			)
	)
	career.pending_event = possible.pick_random()
	career.last_event = career.pending_event
	career.weeks_since_event = 0


## A tournament of the season with everybody's form and level.
func _draw(info: TournamentInfo, field: Array[PlayerData], own_player: PlayerData) -> Tournament:
	var drawn: Tournament
	if info.category.is_team_event:
		var teams: Array[NationTeam] = NationalTeams.teams(self, info.category, own_player != null)
		drawn = TeamCup.create_cup(info, teams, own_player, best_of_sets)
	else:
		drawn = Tournament.create(info, field, own_player, best_of_sets)
	for entry in entries:
		drawn.forms[entry.player] = entry.form + entry.level
	drawn.forms[player] = own_entry().form + career.form()
	drawn.stats[player] = InjuryCare.match_stats(career)
	return drawn


## Books the finished tournament `index` of the calendar: points, form, records and the result.
func _book(finished: Tournament, index: int) -> SeasonResult:
	var category: TournamentCategory = finished.info.category
	for entry in entries:
		if not finished.has_entrant(entry.player):
			entry.points[index] = 0
			continue
		var record: Vector2i = finished.win_loss(entry.player)
		entry.points[index] = category.points_for(finished.rounds_won(entry.player))
		entry.wins += record.x
		entry.losses += record.y
		if category.is_team_event:
			continue
		entry.titles += int(record.x == category.round_count())
		entry.update_form(record.x, _expected_rounds(finished, entry.player))
	var result: SeasonResult = _result(finished, index)
	results.append(result)
	if category.is_national():
		NationalHonors.book(self, finished, result)
	else:
		CareerNews.tournament_over(self, finished, result)
	return result


func _players_in(drawn: Tournament) -> Array[PlayerData]:
	var players: Array[PlayerData] = []
	for m in drawn.round_matches(0):
		players.append_array(m.players)
	return players


## Matches the seeding promises `entrant` to win: a seed gets nearly as far as its place (even the
## first does not win every tournament), an unseeded player half a round.
static func _expected_rounds(played: Tournament, entrant: PlayerData) -> float:
	var seed_number: int = played.seed_of(entrant)
	if seed_number == 0:
		return 0.5
	var place: float = log(float(played.info.category.draw_size) / seed_number) / log(2.0)
	return SEED_EXPECTATION * place


func _book_meetings() -> void:
	for own_match in tournament.matches_of(player):
		var opponent: SeasonEntry = entry_of(own_match.opponent_of(player))
		# An outsider has no place on the tour yet.
		if not opponent:
			continue
		var meeting := Meeting.new()
		meeting.season = number
		meeting.event = events()[event_index]
		meeting.round_name = tournament.round_short_name(own_match.round_index)
		meeting.is_final = own_match == tournament.final_match() and not is_qualifying()
		meeting.won = own_match.get_winner() == player
		meeting.score = own_match.score
		opponent.history.append(meeting)
		opponent.beaten += int(meeting.won)
		opponent.lost_to += int(not meeting.won)
		if opponent == rival() and opponent.meetings() > RIVAL_MEETINGS:
			CareerNews.rival_met(self, meeting)


func _result(finished: Tournament, index: int) -> SeasonResult:
	var result := SeasonResult.new()
	result.season = number
	result.info = finished.info
	result.champion = finished.champion()
	result.finalist = finished.finalist()
	result.score = finished.final_score()
	if finished.player:
		result.rounds_won = finished.rounds_won(player)
		result.points = own_entry().points[index]
	return result


func _sorted(points_of: Callable) -> Array[SeasonEntry]:
	var points: Dictionary[SeasonEntry, int] = {}
	var places: Dictionary[SeasonEntry, int] = {}
	for i in entries.size():
		points[entries[i]] = points_of.call(entries[i])
		places[entries[i]] = i
	var order: Array[SeasonEntry] = entries.duplicate()
	# Equal points: the order of the first season's start
	order.sort_custom(
		func(a: SeasonEntry, b: SeasonEntry) -> bool:
			if points[a] != points[b]:
				return points[a] > points[b]
			return places[a] < places[b]
	)
	return order


## Brings a season saved before there were weeks up to date: its tournaments keep their points, the
## career begins now.
func _upgrade() -> void:
	var places: Array[int] = []
	for info in events():
		places.append(OLD_CALENDAR.find(info.display_name))
	var old_index: int = event_index
	for entry in entries:
		var old_previous: Array[int] = entry.previous_points
		var old_points: Array[int] = entry.points
		entry.previous_points = []
		entry.points = []
		for i in places.size():
			var is_old: bool = places[i] >= 0
			entry.previous_points.append(old_previous[places[i]] if is_old else 0)
			entry.points.append(old_points[places[i]] if is_old else SeasonEntry.NOT_PLAYED)
	career = Career.create(player, rank_of(player))
	career.offer_deals(rank_of(player))
	week = SeasonCalendar.WEEKS + 1
	if old_index < OLD_CALENDAR.size():
		event_index = places.find(old_index)
		week = events()[event_index].week
		if tournament:
			tournament.stats[player] = career.stats
			enter(events()[event_index])
	for i in places.size():
		if events()[i].week < week:
			for entry in entries:
				entry.points[i] = maxi(entry.points[i], 0)


## What seasons saved before there were outsiders, or with fewer tournaments, do not have
func _fill_gaps() -> void:
	TourChange.fill_outsiders(self)
	for entry in entries:
		while entry.points.size() < events().size():
			entry.previous_points.append(0)
			entry.points.append(0 if events()[entry.points.size()].week < week else -1)


func _lost_qualifying(info: TournamentInfo) -> bool:
	var result: SeasonResult = result_of_event(events().find(info))
	return result != null and result.lost_qualifying


static func _rivalry(entry: SeasonEntry) -> int:
	return entry.meetings() + 2 * mini(entry.beaten, entry.lost_to)


## The points a player of `rank` starts the first season with, spread over the tournaments they
## would have played by their weight. Of two in the same week that is one of them.
static func start_points(rank: int) -> Array[int]:
	var year: SeasonCalendar = SeasonCalendar.load_calendar()
	var weights: Array[float] = []
	var sum: float = 0.0
	for info in year.events:
		var weight: float = float(info.category.points[0])
		if not _would_play(info.category, rank):
			weight = 0.0
		elif _would_play_better(year, info, rank):
			weight = 0.0
		weights.append(weight)
		sum += weight
	# Rounded such that the sum is exact: the ranking is in the order of the sums.
	var total: float = START_POINTS * pow(rank, -START_POINTS_FALL)
	var spread: Array[int] = []
	var before: float = 0.0
	for weight in weights:
		var after: float = before + total * weight / sum
		spread.append(roundi(after) - roundi(before))
		before = after
	return spread


static func _would_play(category: TournamentCategory, rank: int) -> bool:
	if category.qualified_only:
		return rank <= category.draw_size
	if category.worst_rank > 0 and rank > category.worst_rank:
		return false
	return rank >= category.best_rank


static func _would_play_better(year: SeasonCalendar, info: TournamentInfo, rank: int) -> bool:
	for index in year.events_starting_in(info.week):
		var other: TournamentCategory = year.events[index].category
		if other.points[0] > info.category.points[0] and _would_play(other, rank):
			return true
	return false
