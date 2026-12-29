## The tactics the player has learned, and the plan for the next match. A plan that is followed
## makes the player better: the more, the better it has been trained, the better it suits both
## players, and the less often the opponent has seen it.
class_name Playbook
extends Resource

## Share of the bonus of a plan that was never trained
const UNTRAINED: float = 0.3
## Fit (see Tactic.fit) of a plan that does not suit the match at all and of a perfect one, and what
## it is worth then
const FIT: Vector2 = Vector2(-7.0, 9.0)
const FIT_WORTH: Vector2 = Vector2(0.15, 1.0)
## What is left of the bonus each time the opponent has seen the plan
const SEEN_BEFORE: float = 0.75
## Share of the bonus a player gets who plays a match by the plan as well as can be expected
const SIMULATED_SHARE: float = 0.8

## How well each tactic is trained, 0 to 100
@export var knowledge: Dictionary[Tactic, float] = {}
## The plan for the next match, null for none
@export var plan: Tactic
## Full name of the opponent the plan is for
@export var prepared_for: String = ""


func knowledge_of(tactic: Tactic) -> float:
	return knowledge.get(tactic, 0.0)


func learn(tactic: Tactic, amount: float) -> void:
	knowledge[tactic] = clampf(knowledge_of(tactic) + amount, 0.0, 100.0)


## How many stat points better the player of `season` plays against `opponent` who follows `tactic`
## all the time.
func bonus(season: Season, tactic: Tactic, opponent: PlayerData) -> float:
	var fit: float = tactic.fit(season.career.stats, season.stats_of(opponent))
	var entry: SeasonEntry = season.entry_of(opponent)
	var seen: int = entry.study.times_seen(tactic) if entry and entry.study else 0
	return (
		season.career.rules.plan_bonus
		* lerpf(UNTRAINED, 1.0, knowledge_of(tactic) / 100.0)
		* lerpf(FIT_WORTH.x, FIT_WORTH.y, clampf(inverse_lerp(FIT.x, FIT.y, fit), 0.0, 1.0))
		* pow(SEEN_BEFORE, seen)
	)


## The plan that promises most against `opponent`.
func best_plan(season: Season, opponent: PlayerData) -> Tactic:
	var best: Tactic = null
	for tactic in season.career.rules.tactics:
		if not best or bonus(season, tactic, opponent) > bonus(season, best, opponent):
			best = tactic
	return best


## Gets ready for the next match of the season, against `opponent`: with the plan the coach advises,
## without a coach with none. The player may pick another one.
func prepare(season: Season, opponent: PlayerData) -> void:
	if prepared_for == opponent.full_name():
		return
	prepared_for = opponent.full_name()
	var has_coach: bool = season.career.staff.has(StaffMember.Role.COACH)
	pick(season, best_plan(season, opponent) if has_coach else null, opponent)


## Makes `tactic` (null for none) the plan for the next match, against `opponent`.
func pick(season: Season, tactic: Tactic, opponent: PlayerData) -> void:
	plan = tactic
	season.tournament.plan_bonus = (
		bonus(season, tactic, opponent) * SIMULATED_SHARE if tactic else 0.0
	)


## A match against `opponent` is over: they remember the plan and what the player has shown (null if
## it was simulated). The next match needs a new plan.
func note_match(season: Season, opponent: PlayerData, shown: MatchTendencies) -> void:
	var entry: SeasonEntry = season.entry_of(opponent)
	if entry:
		if not entry.study:
			entry.study = OpponentStudy.new()
		entry.study.note_match(plan, shown)
	plan = null
	prepared_for = ""
