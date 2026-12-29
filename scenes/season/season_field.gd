## Picks who plays a tournament of the season: the best ranked players at the big ones, a few of the
## best and many from further down at the small ones, and those who are not good enough for the main
## draw in the qualifying. Nobody plays twice in a week.
class_name SeasonField
extends RefCounted

## Ranks the best players of a small tournament come from
const TOP_RANKS: int = 12
## Players of the tour in a qualifying, at most; the others are outsiders
const RANKED_IN_QUALIFYING: float = 0.5

var _season: Season


func _init(season: Season) -> void:
	_season = season


## The entrants of `info`, best ranked first: without those of `taken`, who play elsewhere, and with
## or without the user's player.
func entrants(info: TournamentInfo, taken: Array[PlayerData], with_own: bool) -> Array[PlayerData]:
	var category: TournamentCategory = info.category
	if category.is_national():
		return NationalTeams.entrants(_season, category, taken, with_own)
	var order: Array[SeasonEntry] = _season.race() if category.qualified_only else _season.ranking()
	var free: Array[SeasonEntry] = order.filter(
		func(entry: SeasonEntry) -> bool:
			return entry.player not in taken and entry.player != _season.player
	)
	var picked: Array[SeasonEntry] = []
	if with_own:
		picked.append(_season.own_entry())
	if category.is_small:
		picked.append_array(_small_field(free, category, category.draw_size - picked.size()))
	else:
		picked.append_array(free.slice(0, category.draw_size - picked.size()))
	var field: Array[PlayerData] = []
	for entry in order:
		if entry in picked:
			field.append(entry.player)
	_fill_up(field, category.draw_size)
	return field


## The user's player and those they have to beat to get into the main draw of `info`.
func qualifying_entrants(info: TournamentInfo) -> Array[PlayerData]:
	var category: TournamentCategory = info.category
	var size: int = category.qualifying.draw_size
	var main_draw: Array[PlayerData] = entrants(info, busy_players(info), false)
	var others: Array[SeasonEntry] = _season.ranking().slice(category.worst_rank).filter(
		func(entry: SeasonEntry) -> bool:
			return entry.player != _season.player and entry.player not in main_draw
	)
	others.shuffle()
	others.resize(mini(others.size(), roundi(size * RANKED_IN_QUALIFYING)))
	others.append(_season.own_entry())
	var field: Array[PlayerData] = []
	for entry in _season.ranking():
		if entry in others:
			field.append(entry.player)
	_fill_up(field, size)
	return field


## The players of this week's big tournament, who cannot play `info` as well.
func busy_players(info: TournamentInfo) -> Array[PlayerData]:
	var busy: Array[PlayerData] = []
	for index in _season.events_in(_season.week):
		var other: TournamentInfo = _season.events()[index]
		if other != info and not other.category.is_small and not other.category.is_national():
			busy.append_array(entrants(other, [], false))
	return busy


## Outsiders take the places nobody of the tour is there for.
func _fill_up(field: Array[PlayerData], size: int) -> void:
	var outsiders: Array[SeasonEntry] = _season.outsiders.duplicate()
	outsiders.shuffle()
	while field.size() < size:
		field.append(outsiders.pop_back().player)


## `size` of the `free` players for a small tournament: a few of the best and many from further
## down, never the same ones. The rival is there if the user's player is.
func _small_field(
	free: Array[SeasonEntry], category: TournamentCategory, size: int
) -> Array[SeasonEntry]:
	var picked: Array[SeasonEntry] = []
	var own_rival: SeasonEntry = _season.rival()
	if size < category.draw_size and own_rival in free and category.best_rank == 0:
		picked.append(own_rival)
	var first: int = maxi(category.best_rank - 1, TOP_RANKS)
	var order: Array[SeasonEntry] = _season.ranking()
	var last: int = category.worst_rank if category.worst_rank > 0 else order.size()
	var top: Array[SeasonEntry] = order.slice(0, TOP_RANKS)
	var others: Array[SeasonEntry] = order.slice(first, last)
	top.shuffle()
	others.shuffle()
	# Whoever is left if too few of them are free
	var rest: Array[SeasonEntry] = free.duplicate()
	rest.reverse()
	for entry: SeasonEntry in top.slice(0, category.top_players) + others + rest:
		if picked.size() < size and entry in free and entry not in picked:
			picked.append(entry)
	return picked
