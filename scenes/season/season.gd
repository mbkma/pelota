## A career on the tour, season by season: a calendar of tournaments on all surfaces, a world
## ranking and rivals. The user plays one player, everybody else is simulated.
##
## The ranking works like the real one: the points of a tournament replace those of the same
## tournament a year before, so a good result has to be defended. The first season starts from the
## players' real ranking. Results also move the players' form, which makes them play better or
## worse at the next tournaments. The player the user meets most becomes the rival, and enters the
## same small tournaments.
class_name Season
extends Resource

const FILE_NAME: String = "season.tres"
## Ranking points at the start of the first season: those of the best player, and how fast they
## fall with the rank
const START_POINTS: float = 10000.0
const START_POINTS_FALL: float = 0.9
## Matches against a player that make a rival
const RIVAL_MEETINGS: int = 2
## Field of a small tournament: players from the top of the ranking, and down to which rank the
## others come from
const CUP_TOP_PLAYERS: int = 5
const CUP_TOP_RANK: int = 12
const CUP_LOWEST_RANK: int = 90
## Share of the rounds a seed's place promises that it is expected to win
const SEED_EXPECTATION: float = 0.8

@export var player: PlayerData
## 1 for the first season
@export var number: int = 1
@export var entries: Array[SeasonEntry] = []
## Index in the calendar of the tournament being played, or to be played next
@export var event_index: int = 0
## The tournament being played, null in between
@export var tournament: Tournament
## Sets of the player's own matches
@export var best_of_sets: int = 3
## Finished tournaments of all seasons, the oldest first
@export var results: Array[SeasonResult] = []
## World ranking at the end of each finished season
@export var year_end_ranks: Array[int] = []


## A new career of `own_player` among `ranked` (best ranked first).
static func create(ranked: Array[PlayerData], own_player: PlayerData, sets: int) -> Season:
	var season := Season.new()
	season.player = own_player
	season.best_of_sets = sets
	var field: Array[PlayerData] = ranked.duplicate()
	if not field.has(own_player):
		field[-1] = own_player
	for i in field.size():
		var entry := SeasonEntry.new()
		entry.player = field[i]
		entry.previous_points = _start_points(i + 1)
		entry.points.resize(entry.previous_points.size())
		entry.points.fill(SeasonEntry.NOT_PLAYED)
		season.entries.append(entry)
	return season


static func load_saved() -> Season:
	return SaveFiles.load_resource(FILE_NAME) as Season


func save() -> void:
	SaveFiles.save_resource(self, FILE_NAME)


func events() -> Array[TournamentInfo]:
	return SeasonCalendar.load_calendar().events


func is_over() -> bool:
	return event_index >= events().size()


## The tournament being played or to be played next, null once the season is over.
func current_event() -> TournamentInfo:
	return null if is_over() else events()[event_index]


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


## Whether the player may play the next tournament.
func is_qualified() -> bool:
	var category: TournamentCategory = current_event().category
	return not category.qualified_only or race().find(own_entry()) < category.draw_size


## Draws the next tournament. Without the player (not qualified) all of it is simulated.
func start_event() -> void:
	var info: TournamentInfo = current_event()
	var plays: bool = is_qualified()
	tournament = Tournament.create(info, _field(info), player if plays else null, best_of_sets)
	for entry in entries:
		tournament.forms[entry.player] = entry.form
	if not plays:
		tournament.finish()


## Books the finished tournament: points, form, records and the result; the next one is up.
func finish_event() -> void:
	assert(tournament and tournament.is_over(), "The tournament is not over")
	var category: TournamentCategory = tournament.info.category
	for entry in entries:
		if not tournament.has_entrant(entry.player):
			entry.points[event_index] = 0
			entry.rest()
			continue
		var record: Vector2i = tournament.win_loss(entry.player)
		entry.points[event_index] = category.points_for(record.x)
		entry.wins += record.x
		entry.losses += record.y
		entry.titles += int(record.x == category.round_count())
		entry.update_form(record.x, _expected_rounds(entry.player))
	if tournament.player:
		best_of_sets = tournament.best_of_sets
		_book_meetings()
	results.append(_result())
	tournament = null
	event_index += 1
	if is_over():
		year_end_ranks.append(rank_of(player))


## Goes on to the next season: this season's points are now those to defend.
func start_next_season() -> void:
	assert(is_over(), "The season is not over")
	number += 1
	event_index = 0
	for entry in entries:
		entry.previous_points = entry.points.duplicate()
		entry.points.fill(SeasonEntry.NOT_PLAYED)
		entry.wins = 0
		entry.losses = 0
		entry.titles = 0
		entry.rest()


## The player's result at calendar event `index` this season, null if not played yet.
func result_of_event(index: int) -> SeasonResult:
	for result in results:
		if result.season == number and result.info == events()[index]:
			return result
	return null


## Tournaments the player won, over all seasons.
func title_count() -> int:
	return results.filter(func(result: SeasonResult) -> bool: return result.is_title()).size()


## The entrants of `info`, best ranked first.
func _field(info: TournamentInfo) -> Array[PlayerData]:
	var category: TournamentCategory = info.category
	var order: Array[SeasonEntry] = race() if category.qualified_only else ranking()
	var picked: Array[SeasonEntry] = order.slice(0, category.draw_size)
	if category.is_small:
		picked = _cup_field(order, category.draw_size)
	var field: Array[PlayerData] = []
	for entry in order:
		if entry in picked:
			field.append(entry.player)
	return field


## A small tournament has a few of the best and many from further down, never the same ones. The
## user's player and the rival are always there.
func _cup_field(order: Array[SeasonEntry], size: int) -> Array[SeasonEntry]:
	var picked: Array[SeasonEntry] = [own_entry()]
	if rival():
		picked.append(rival())
	var top: Array[SeasonEntry] = order.slice(0, CUP_TOP_RANK)
	var others: Array[SeasonEntry] = order.slice(CUP_TOP_RANK, CUP_LOWEST_RANK)
	top.shuffle()
	others.shuffle()
	for entry: SeasonEntry in top.slice(0, CUP_TOP_PLAYERS) + others:
		if picked.size() < size and entry not in picked:
			picked.append(entry)
	return picked


## Matches the seeding promises `entrant` to win: a seed gets nearly as far as its place (even the
## first does not win every tournament), an unseeded player half a round.
func _expected_rounds(entrant: PlayerData) -> float:
	var seed_number: int = tournament.seed_of(entrant)
	if seed_number == 0:
		return 0.5
	var place: float = log(float(tournament.info.category.draw_size) / seed_number) / log(2.0)
	return SEED_EXPECTATION * place


func _book_meetings() -> void:
	for own_match in tournament.matches_of(player):
		var opponent: SeasonEntry = entry_of(own_match.opponent_of(player))
		if own_match.get_winner() == player:
			opponent.beaten += 1
		else:
			opponent.lost_to += 1


func _result() -> SeasonResult:
	var final: TournamentMatch = tournament.final_match()
	var result := SeasonResult.new()
	result.season = number
	result.info = tournament.info
	result.champion = final.get_winner()
	result.finalist = final.get_loser()
	result.score = final.score
	if tournament.player:
		result.rounds_won = tournament.win_loss(player).x
		result.points = own_entry().points[event_index]
	return result


func _sorted(points_of: Callable) -> Array[SeasonEntry]:
	var order: Array[SeasonEntry] = entries.duplicate()
	# Equal points: the order of the first season's start
	order.sort_custom(
		func(a: SeasonEntry, b: SeasonEntry) -> bool:
			var a_points: int = points_of.call(a)
			var b_points: int = points_of.call(b)
			if a_points != b_points:
				return a_points > b_points
			return entries.find(a) < entries.find(b)
	)
	return order


static func _rivalry(entry: SeasonEntry) -> int:
	return entry.meetings() + 2 * mini(entry.beaten, entry.lost_to)


## The points a player of `rank` starts the first season with, spread over the tournaments by
## their weight; the last one counts for those who would have played it.
static func _start_points(rank: int) -> Array[int]:
	var calendar: Array[TournamentInfo] = SeasonCalendar.load_calendar().events
	var weights: Array[float] = []
	var sum: float = 0.0
	for info in calendar:
		var plays: bool = not info.category.qualified_only or rank <= info.category.draw_size
		weights.append(float(info.category.points[0]) if plays else 0.0)
		sum += weights[-1]
	var spread: Array[int] = []
	for weight in weights:
		spread.append(roundi(START_POINTS * pow(rank, -START_POINTS_FALL) * weight / sum))
	return spread
