## Something the player wants to reach in a season, agreed with the team at its start.
class_name SeasonGoal
extends Resource

enum Kind { RANK, WINS, TITLES, GRAND_SLAM, SURFACE_TITLE }

@export var kind: Kind = Kind.RANK
@export var target: int = 1
## Of a SURFACE_TITLE
@export var surface: CourtSurface.Type = CourtSurface.Type.CLAY


func text() -> String:
	match kind:
		Kind.RANK:
			return TranslationServer.translate("End the season in the top %d") % target
		Kind.TITLES:
			return TranslationServer.translate("Titles this season: %d") % target
		Kind.GRAND_SLAM:
			return TranslationServer.translate("Matches won at one Grand Slam: %d") % target
		Kind.SURFACE_TITLE:
			var name: String = CourtSurface.of_type(surface).display_name
			return (
				TranslationServer.translate("A title on this surface: %s")
				% TranslationServer.translate(name)
			)
	return TranslationServer.translate("Matches won this season: %d") % target


## The goal with how far the player of `season` has got.
func status_text(season: Season) -> String:
	if kind == Kind.RANK:
		return "%s  (%s)" % [text(), TranslationServer.translate("now %d") % progress(season)]
	return "%s  (%d/%d)" % [text(), mini(progress(season), target), target]


## How far the player of `season` has got; for a RANK the ranking, which has to be at most `target`.
func progress(season: Season) -> int:
	if kind == Kind.RANK:
		return season.rank_of(season.player)
	if kind == Kind.WINS:
		return season.own_entry().wins
	var best: int = 0
	var titles: int = 0
	for result in season.results:
		if result.season != season.number or result.rounds_won == SeasonResult.NOT_ENTERED:
			continue
		if result.info.category.weeks == 2:
			best = maxi(best, result.rounds_won)
		if result.is_title() and (kind == Kind.TITLES or result.info.surface == surface):
			titles += 1
	return best if kind == Kind.GRAND_SLAM else titles


func is_reached(season: Season) -> bool:
	return progress(season) <= target if kind == Kind.RANK else progress(season) >= target
