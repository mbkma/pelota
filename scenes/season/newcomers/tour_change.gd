## Lets the tour change from one season to the next: everybody gets a year older, old players and
## those who fall out of the ranking end their careers, and young ones take their places. The young
## come from the outsiders, whom the user's player may have met in a qualifying before.
class_name TourChange
extends RefCounted

## Outsiders waiting for a place on the tour
const OUTSIDERS: int = 24
## Age at which players stop getting better, how many stat points they gain or lose per year for
## each year they are younger or older (up to five), and how much that varies
const BEST_AGE: float = 27.0
const LEVEL_PER_YEAR: float = 0.3
const LEVEL_SPREAD: float = 1.2
const MAX_LEVEL: float = 8.0
## Share of the way to their potential a newcomer goes in a year, and how much that varies
const GROWTH: Vector2 = Vector2(0.12, 0.34)
## Age from which players may retire, the chance for each year above it, and how much more it is for
## a player ranked past LOW_RANK
const RETIREMENT_AGE: int = 33
const RETIREMENT_CHANCE: float = 0.09
const LOW_RANK: int = 70
const LOW_RANK_CHANCE: float = 0.2
## Places that become free every year at least: the lowest ranked from MIN_LEAVING_AGE on leave
const MIN_NEW: int = 4
const MIN_LEAVING_AGE: int = 26
## Ranks a newcomer's first points are those of
const FIRST_RANKS: Vector2i = Vector2i(85, 128)


## Finds the outsiders missing to OUTSIDERS.
static func fill_outsiders(season: Season) -> void:
	while season.outsiders.size() < OUTSIDERS:
		season.outsiders.append(Newcomers.invent(taken_names(season), season.number))


## Last names nobody new may have
static func taken_names(season: Season) -> PackedStringArray:
	var names: PackedStringArray = []
	for player in GlobalGameData.get_players():
		names.append(player.last_name)
	for entry in season.entries + season.outsiders:
		names.append(entry.player.last_name)
	return names


## Changes the tour for the season that begins. The ranking is that of the end of the last one.
static func apply(season: Season) -> void:
	var order: Array[SeasonEntry] = season.ranking()
	var leaving: Array[SeasonEntry] = _leaving(season, order)
	for entry in season.entries + season.outsiders:
		if entry.player != season.player:
			_grow_older(entry, season.number)
	leaving.sort_custom(
		func(a: SeasonEntry, b: SeasonEntry) -> bool: return order.find(a) < order.find(b)
	)
	for entry in leaving:
		season.entries.erase(entry)
		CareerNews.retired(season, entry, order.find(entry) + 1)
	fill_outsiders(season)
	season.outsiders.sort_custom(
		func(a: SeasonEntry, b: SeasonEntry) -> bool:
			return a.player.stats.average() > b.player.stats.average()
	)
	for place in leaving.size():
		var entry: SeasonEntry = season.outsiders.pop_front()
		entry.previous_points = Season.start_points(randi_range(FIRST_RANKS.x, FIRST_RANKS.y))
		entry.points.resize(entry.previous_points.size())
		entry.points.fill(SeasonEntry.NOT_PLAYED)
		season.entries.append(entry)
		if place < 2:
			CareerNews.newcomer(season, entry)
	fill_outsiders(season)


static func _leaving(season: Season, order: Array[SeasonEntry]) -> Array[SeasonEntry]:
	var leaving: Array[SeasonEntry] = []
	for i in order.size():
		var age: int = order[i].age_in(season.number)
		if order[i].player == season.player or age < RETIREMENT_AGE:
			continue
		var chance: float = RETIREMENT_CHANCE * (age - RETIREMENT_AGE + 1)
		if i >= LOW_RANK:
			chance += LOW_RANK_CHANCE
		if randf() < chance:
			leaving.append(order[i])
	for i in range(order.size() - 1, -1, -1):
		if leaving.size() >= MIN_NEW:
			break
		if order[i].player == season.player or order[i] in leaving:
			continue
		if order[i].age_in(season.number) >= MIN_LEAVING_AGE:
			leaving.append(order[i])
	return leaving


static func _grow_older(entry: SeasonEntry, number: int) -> void:
	var age: int = entry.age_in(number)
	if entry.is_newcomer and age < BEST_AGE:
		var stats: PlayerStatsProfile = entry.player.stats
		var room: float = maxf(entry.potential - stats.average(), 0.0)
		PlayerGenerator.shift_to_level(
			stats, stats.average() + room * randf_range(GROWTH.x, GROWTH.y)
		)
		return
	var younger: float = clampf(BEST_AGE - age, -5.0, 5.0)
	entry.level = clampf(
		entry.level + randfn(LEVEL_PER_YEAR * younger, LEVEL_SPREAD), -MAX_LEVEL, MAX_LEVEL
	)
