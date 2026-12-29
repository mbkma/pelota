## Makes the goals the coach suggests at the start of a season, from careful to daring, and looks at
## the end how many were reached: that decides about the player's reputation, by which sponsors pay
## and the best people of the trade choose whom they work for.
class_name SeasonGoals
extends RefCounted

enum Ambition { CAREFUL, AMBITIOUS, DARING }

const NAMES: Dictionary[Ambition, String] = {
	Ambition.CAREFUL: "One Step at a Time",
	Ambition.AMBITIOUS: "Aim High",
	Ambition.DARING: "All or Nothing",
}
## Share of the ranking at the start to finish with
const RANK_SHARE: Dictionary[Ambition, float] = {
	Ambition.CAREFUL: 0.9,
	Ambition.AMBITIOUS: 0.65,
	Ambition.DARING: 0.4,
}
## Reputation for a goal reached (x) and missed (y); popularity and the trust of the coach change by
## a share of it
const REPUTATION: Dictionary[Ambition, Vector2] = {
	Ambition.CAREFUL: Vector2(3.0, -4.0),
	Ambition.AMBITIOUS: Vector2(6.0, -4.0),
	Ambition.DARING: Vector2(10.0, -5.0),
}
const POPULARITY_SHARE: float = 0.4
const TRUST_SHARE: float = 1.0


## The goals of `ambition` for the player of `season`, as things stand.
static func suggested(season: Season, ambition: Ambition) -> Array[SeasonGoal]:
	var rank: int = season.rank_of(season.player)
	var goals: Array[SeasonGoal] = []
	goals.append(_goal(SeasonGoal.Kind.RANK, maxi(floori(rank * RANK_SHARE[ambition]), 1)))
	var wins: int = roundi(lerpf(12.0, 45.0, pow(rank, -0.5)))
	var titles: int = clampi(roundi(8.0 * pow(rank, -0.5)), 1, 6)
	match ambition:
		Ambition.CAREFUL:
			goals.append(_goal(SeasonGoal.Kind.WINS, wins))
		Ambition.AMBITIOUS:
			goals.append(_goal(SeasonGoal.Kind.TITLES, titles))
		Ambition.DARING:
			goals.append(_goal(SeasonGoal.Kind.TITLES, titles + 1))
	if ambition == Ambition.AMBITIOUS:
		var surface_title: SeasonGoal = _goal(SeasonGoal.Kind.SURFACE_TITLE, 1)
		surface_title.surface = _missing_surface(season)
		goals.append(surface_title)
	else:
		var rounds: int = clampi(roundi(7.0 - log(rank) / log(2.0)), 1, 7)
		goals.append(
			_goal(
				SeasonGoal.Kind.GRAND_SLAM,
				mini(rounds + (2 if ambition == Ambition.DARING else 0), 7)
			)
		)
	return goals


static func agree(season: Season, ambition: Ambition) -> void:
	season.career.goals = suggested(season, ambition)
	season.career.ambition = ambition


## The season is over: what came of the goals.
static func review(season: Season) -> void:
	var career: Career = season.career
	if career.goals.is_empty():
		return
	var worth: Vector2 = REPUTATION[career.ambition]
	var reached: int = 0
	var change: float = 0.0
	for goal in career.goals:
		var is_reached: bool = goal.is_reached(season)
		reached += int(is_reached)
		change += worth.x if is_reached else worth.y
	career.reputation = clampf(career.reputation + change, 0.0, 100.0)
	career.popularity = clampf(career.popularity + change * POPULARITY_SHARE, 0.0, 100.0)
	TeamSpirit.change(career, StaffMember.Role.COACH, change * TRUST_SHARE)
	CareerNews.goals_reviewed(season, reached, career.goals.size())


static func _goal(kind: SeasonGoal.Kind, target: int) -> SeasonGoal:
	var goal := SeasonGoal.new()
	goal.kind = kind
	goal.target = target
	return goal


## A surface the player has not won a title on yet, grass last.
static func _missing_surface(season: Season) -> CourtSurface.Type:
	var order: Array[CourtSurface.Type] = [
		CourtSurface.Type.CLAY, CourtSurface.Type.HARD, CourtSurface.Type.GRASS
	]
	for type in order:
		if not season.results.any(
			func(result: SeasonResult) -> bool:
				return result.is_title() and result.info.surface == type
		):
			return type
	return order[0]
