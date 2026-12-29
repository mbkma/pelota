## What the player does about an injury (see Career.injury): rest until it has healed, or play with
## it, with worse strokes or legs and the risk that it gets worse.
class_name InjuryCare
extends RefCounted

## Share of the penalty that stays after a medical timeout
const TREATED_SHARE: float = 0.45
## Weeks more once it has got worse
const WORSE_WEEKS := Vector2i(1, 3)


## The injury the player has, null without one.
static func current(career: Career) -> InjuryType:
	for type in career.rules.injuries:
		if type.display_name == career.injury and career.is_injured():
			return type
	return null


static func can_play(career: Career) -> bool:
	var type: InjuryType = current(career)
	return type != null and type.can_play


## The ratings the player plays with: with an injury worse than what they have trained.
static func match_stats(career: Career) -> PlayerStatsProfile:
	var type: InjuryType = current(career)
	if not type:
		return career.stats
	return type.impaired(career.stats, TREATED_SHARE if career.is_treated else 1.0)


## Whether there is something for a medical timeout: once per match.
static func can_be_treated(career: Career) -> bool:
	return current(career) != null and not career.is_treated


## A week with `matches` played goes by. Returns whether the injury got worse.
static func live_week(career: Career, matches: int) -> bool:
	career.is_treated = false
	var type: InjuryType = current(career)
	if matches == 0 or not type:
		career.injury_weeks -= 1
		if career.injury_weeks <= 0:
			career.injury_weeks = 0
			career.injury = ""
			career.plays_injured = false
		return false
	# It does not heal while it is played with.
	if randf() < pow(1.0 - type.risk, matches):
		return false
	career.injury_weeks += randi_range(WORSE_WEEKS.x, WORSE_WEEKS.y)
	career.plays_injured = false
	return true
