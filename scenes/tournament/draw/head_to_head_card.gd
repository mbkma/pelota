## The head to head of a match of the draw: both players with their chance to win the match
## (from simulated matches, see MatchSimulator) on a ring between them, the result once played,
## and the tale of the tape: ranking, age, height, hand, tournament record and how they serve,
## return and rally. Also shown on TV before a match (see WarmUp).
class_name HeadToHeadCard
extends PanelContainer

## Win chance of the first of two players per pairing, number of sets, surface and form, computed
## once
static var _win_chances: Dictionary = {}

## Simulated matches behind a win chance
@export var win_chance_runs: int = 300

@onready var _round_label: Label = %RoundLabel
@onready var _avatars: Array[PlayerAvatar] = [%LeftAvatar, %RightAvatar]
@onready var _percent_labels: Array[Label] = [%LeftPercentLabel, %RightPercentLabel]
@onready var _ring: TextureProgressBar = %Ring
@onready var _first_name_labels: Array[Label] = [%LeftFirstNameLabel, %RightFirstNameLabel]
@onready var _last_name_labels: Array[Label] = [%LeftLastNameLabel, %RightLastNameLabel]
@onready var _flags: Array[CountryFlag] = [%LeftFlag, %RightFlag]
@onready var _code_labels: Array[Label] = [%LeftCodeLabel, %RightCodeLabel]
@onready var _caption_label: Label = %CaptionLabel
@onready var _ranking_row: TapeRow = %RankingRow
@onready var _age_row: TapeRow = %AgeRow
@onready var _height_row: TapeRow = %HeightRow
@onready var _plays_row: TapeRow = %PlaysRow
@onready var _tournament_row: TapeRow = %TournamentRow
@onready var _serve_row: RatingRow = %ServeRow
@onready var _return_row: RatingRow = %ReturnRow
@onready var _rally_row: RatingRow = %RallyRow


## Shows `tournament_match` of `tournament`.
func show_match(tournament_match: TournamentMatch, tournament: Tournament) -> void:
	var players: Array[PlayerData] = tournament_match.players
	var best_of: int = (
		tournament.best_of_sets
		if tournament_match.has_player(tournament.player)
		else tournament.info.category.best_of_sets
	)
	show_players(
		players, best_of, tournament.info.court_surface(), tournament.forms_of(tournament_match)
	)
	_round_label.text = tournament.round_name(tournament_match.round_index)
	if tournament_match.is_played():
		_caption_label.text = (
			tr("%s won %s") % [tournament_match.get_winner().short_name(), tournament_match.score]
		)
	_tournament_row.show_values(
		_win_loss(tournament.win_loss(players[0])), _win_loss(tournament.win_loss(players[1]))
	)
	_tournament_row.show()


## Shows two players about to play over `best_of` sets on `surface`, in their `forms` (see
## MatchSimulator.play).
func show_players(
	players: Array[PlayerData], best_of: int, surface: CourtSurface, forms: Array[float]
) -> void:
	_round_label.text = ""
	_tournament_row.hide()
	_caption_label.text = tr("Win chance  ·  best of %d sets") % best_of
	var stats: Array[PlayerStatsProfile] = [
		GlobalGameData.stats_of(players[0]), GlobalGameData.stats_of(players[1])
	]
	var chance: float = _win_chance(players, best_of, surface, forms, stats)
	_ring.value = chance
	_percent_labels[0].text = "%d%%" % roundi(chance * 100.0)
	_percent_labels[1].text = "%d%%" % (100 - roundi(chance * 100.0))
	for i in 2:
		_avatars[i].show_player(players[i])
		_first_name_labels[i].text = players[i].first_name
		_last_name_labels[i].text = players[i].last_name
		_flags[i].country_code = players[i].country_code
		_code_labels[i].text = players[i].country_code
	_ranking_row.show_values(_ranking(players[0]), _ranking(players[1]))
	_age_row.show_values(_age(players[0]), _age(players[1]))
	_height_row.show_values("%d cm" % players[0].height, "%d cm" % players[1].height)
	_plays_row.show_values(_hand(players[0]), _hand(players[1]))
	_serve_row.show_ratings(
		MatchSimulator.serve_rating(stats[0]), MatchSimulator.serve_rating(stats[1])
	)
	_return_row.show_ratings(
		MatchSimulator.return_rating(stats[0]), MatchSimulator.return_rating(stats[1])
	)
	_rally_row.show_ratings(
		MatchSimulator.baseline_rating(stats[0]), MatchSimulator.baseline_rating(stats[1])
	)


## Chance that the first of `players` wins, simulated once per pairing.
func _win_chance(
	players: Array[PlayerData],
	best_of_sets: int,
	surface: CourtSurface,
	forms: Array[float],
	stats: Array[PlayerStatsProfile]
) -> float:
	var key: Array = [
		players[0],
		players[1],
		best_of_sets,
		surface,
		forms[0],
		forms[1],
		stats[0].average(),
		stats[1].average(),
	]
	if not _win_chances.has(key):
		_win_chances[key] = MatchSimulator.win_chance(
			players[0], players[1], best_of_sets, win_chance_runs, surface, forms, stats
		)
	return _win_chances[key]


static func _ranking(player: PlayerData) -> String:
	var rank: int = GlobalGameData.rank_of(player)
	return "#%d" % rank if rank > 0 else "-"


static func _age(player: PlayerData) -> String:
	return str(GlobalGameData.age_of(player))


static func _hand(player: PlayerData) -> String:
	return (
		TranslationServer.translate("Left")
		if player.hand == "L"
		else TranslationServer.translate("Right")
	)


static func _win_loss(record: Vector2i) -> String:
	return "%d-%d" % [record.x, record.y]
