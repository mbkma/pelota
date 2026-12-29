## Invites other players to a training week. Whether they come depends on the ranking, on the
## sessions together before and on the team (see Career.acceptance).
class_name Invitations
extends RefCounted


## Why `partner` cannot train with the player of `season` in `week`, whatever they think of it: ""
## if they can. `order` is the ranking.
static func refusal(
	season: Season, partner: PlayerData, week: int, order: Array[SeasonEntry]
) -> String:
	if partner in season.career.declined:
		return TranslationServer.translate("Said no")
	for index in season.events_in(week):
		var info: TournamentInfo = season.events()[index]
		var category: TournamentCategory = info.category
		if not (category.is_small or category.qualified_only or category.is_national()):
			if order.find(season.entry_of(partner)) < info.category.draw_size:
				return (
					TranslationServer.translate("Plays the %s")
					% (TranslationServer.translate(info.display_name))
				)
	return ""


## Chance that `partner` accepts to train with the player.
static func acceptance(season: Season, partner: PlayerData, order: Array[SeasonEntry]) -> float:
	var entry: SeasonEntry = season.entry_of(partner)
	return season.career.acceptance(
		partner, order.find(entry) + 1, order.find(season.own_entry()) + 1, entry == season.rival()
	)


## Asks `partner` to work on `skill` with the player in `week`. Returns whether they accept: then it
## is planned, otherwise they cannot be asked again this week.
static func invite(season: Season, partner: PlayerData, skill: Skill, week: int) -> bool:
	if randf() >= acceptance(season, partner, season.ranking()):
		season.career.declined.append(partner)
		return false
	season.set_plan(week, WeekPlan.training(skill, partner))
	return true
