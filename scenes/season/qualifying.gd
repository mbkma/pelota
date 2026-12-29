## The qualifying of a tournament the user's player is ranked too low for: two or three short
## matches for a place in the main draw, which is played in the same week. Who loses the last of
## them may still get in for somebody who is injured, as a lucky loser.
class_name Qualifying
extends RefCounted

const LUCKY_LOSER_CHANCE: float = 0.3
## Sets of the player's matches
const BEST_OF_SETS: int = 1


## The tournament played for a place in `info`: the same, with the draw and the points of its
## qualifying.
static func info_of(info: TournamentInfo) -> TournamentInfo:
	var qualifying: TournamentInfo = info.duplicate()
	qualifying.category = info.category.qualifying
	return qualifying


## Whether the player gets from the finished `qualifying` into the main draw.
static func leads_on(season: Season, qualifying: Tournament) -> bool:
	if qualifying.champion() == season.player:
		CareerNews.qualified(season, qualifying, false)
		return true
	var is_last_round: bool = qualifying.final_match().has_player(season.player)
	if is_last_round and randf() < LUCKY_LOSER_CHANCE:
		CareerNews.qualified(season, qualifying, true)
		return true
	return false


## Books what the qualifying of this week brought besides a place in the main draw: ranking points,
## and prize money for those who did not get in.
static func book(season: Season, index: int, result: SeasonResult) -> void:
	var played: Tournament = season.qualifying
	var category: TournamentCategory = played.info.category
	var rounds: int = played.win_loss(season.player).x
	season.own_entry().points[index] += category.points_for(rounds)
	result.points += category.points_for(rounds)
	if result.rounds_won != SeasonResult.NOT_ENTERED:
		return
	result.lost_qualifying = true
	season.career.book(
		LedgerEntry.Kind.PRIZE_MONEY, category.prize_for(rounds), season.number, season.week
	)
