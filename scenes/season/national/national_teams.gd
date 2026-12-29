## Picks who plays for a country: the best ranked players of each, as many as the event allows. The
## teams of a TeamCup are those of the best countries, and always that of the user's player.
class_name NationalTeams
extends RefCounted

## Rank a place counts as that nobody of the tour can take
const MISSING_RANK: int = 200


## Whether the player of `season` is among the best of their country, for `category`.
static func is_selected(season: Season, category: TournamentCategory) -> bool:
	var better: int = 0
	for entry in season.ranking():
		if entry.player == season.player:
			return better < category.players_per_country
		better += int(entry.player.country_code == season.player.country_code)
	return false


## The entrants of an event for single players, best ranked first.
static func entrants(
	season: Season, category: TournamentCategory, taken: Array[PlayerData], with_own: bool
) -> Array[PlayerData]:
	var field: Array[PlayerData] = []
	var counts: Dictionary[String, int] = {}
	for entry in season.ranking():
		var is_own: bool = entry.player == season.player
		if entry.player in taken or (is_own and not with_own):
			continue
		var code: String = entry.player.country_code
		if counts.get(code, 0) < category.players_per_country:
			counts[code] = counts.get(code, 0) + 1
			field.append(entry.player)
	if with_own and field.find(season.player) >= category.draw_size:
		field.erase(season.player)
		field.insert(category.draw_size - 1, season.player)
	return field.slice(0, category.draw_size)


## The teams of a TeamCup, the best first.
static func teams(
	season: Season, category: TournamentCategory, with_own: bool
) -> Array[NationTeam]:
	var by_code: Dictionary[String, NationTeam] = {}
	var ranks: Dictionary[NationTeam, int] = {}
	var order: Array[SeasonEntry] = season.ranking()
	for i in order.size():
		var player: PlayerData = order[i].player
		if player == season.player and not with_own:
			continue
		if not by_code.has(player.country_code):
			var founded := NationTeam.new()
			founded.country = player.country
			founded.country_code = player.country_code
			by_code[player.country_code] = founded
			ranks[founded] = MISSING_RANK * TeamCup.SINGLES
		var team: NationTeam = by_code[player.country_code]
		if team.players.size() < TeamCup.SINGLES:
			team.players.append(player)
			ranks[team] += i + 1 - MISSING_RANK
	var best: Array[NationTeam] = by_code.values()
	best.sort_custom(func(a: NationTeam, b: NationTeam) -> bool: return ranks[a] < ranks[b])
	var own_team: NationTeam = by_code.get(season.player.country_code)
	if with_own and best.find(own_team) >= category.draw_size:
		best.insert(category.draw_size - 1, own_team)
	best = best.slice(0, category.draw_size)
	for team in best:
		_complete(season, team)
	return best


## Outsiders help out where a country has too few players on the tour.
static func _complete(season: Season, team: NationTeam) -> void:
	for outsider in season.outsiders:
		if outsider.player.country_code == team.country_code:
			if team.players.size() < TeamCup.SINGLES:
				team.players.append(outsider.player)
	while team.players.size() < TeamCup.SINGLES:
		var names: PackedStringArray = TourChange.taken_names(season)
		var player: PlayerData = Newcomers.invent(names, season.number, team.country_code).player
		player.country = team.country
		player.country_code = team.country_code
		team.players.append(player)
