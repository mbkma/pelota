## What playing for the country brings: medals, and the love of the fans instead of points and
## money.
class_name NationalHonors
extends RefCounted

## Share of the category's glory for a silver and a bronze medal, and of the popularity that counts
## for the reputation, too
const SILVER_SHARE: float = 0.6
const BRONZE_SHARE: float = 0.4
const REPUTATION_SHARE: float = 0.5


## Books `played`, a finished event for countries, for the player of `season` with `result`.
static func book(season: Season, played: Tournament, result: SeasonResult) -> void:
	var category: TournamentCategory = played.info.category
	var share: float = 0.0
	if category.has_medals:
		var bronze: TournamentMatch = _bronze_match(season, played)
		result.medal = _medal_of(season.player, played, bronze)
		CareerNews.medals_won(season, played, bronze)
		share = (
			{
				SeasonResult.Medal.GOLD: 1.0,
				SeasonResult.Medal.SILVER: SILVER_SHARE,
				SeasonResult.Medal.BRONZE: BRONZE_SHARE,
			}
			. get(result.medal, 0.0)
		)
	else:
		result.country = (played as TeamCup).winning_team().country
		CareerNews.team_cup_won(season, played as TeamCup)
		if played.player:
			share = float(result.rounds_won) / played.round_count()
	var glory: float = category.glory * share
	season.career.popularity = clampf(season.career.popularity + glory, 0.0, 100.0)
	season.career.reputation = clampf(
		season.career.reputation + glory * REPUTATION_SHARE, 0.0, 100.0
	)


## The two who lost in the semifinals play for the bronze medal.
static func _bronze_match(season: Season, played: Tournament) -> TournamentMatch:
	var bronze := TournamentMatch.new()
	for semifinal in played.round_matches(played.round_count() - 2):
		bronze.players.append(semifinal.get_loser())
	var score: Score = MatchSimulator.play(
		bronze.players,
		played.info.category.best_of_sets,
		played.info.court_surface(),
		played.forms_of(bronze),
		[season.stats_of(bronze.players[0]), season.stats_of(bronze.players[1])]
	)
	bronze.record(0 if score.sets[0] > score.sets[1] else 1, score)
	return bronze


static func _medal_of(
	player: PlayerData, played: Tournament, bronze: TournamentMatch
) -> SeasonResult.Medal:
	match player:
		_ when not played.player:
			return SeasonResult.Medal.NONE
		_ when played.champion() == player:
			return SeasonResult.Medal.GOLD
		_ when played.finalist() == player:
			return SeasonResult.Medal.SILVER
		_ when bronze.get_winner() == player:
			return SeasonResult.Medal.BRONZE
	return SeasonResult.Medal.NONE
