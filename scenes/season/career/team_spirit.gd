## The trust between the player and the team (see Career.trust): it grows and falls with what the
## player does, by the personality of each. Who trusts the player works better; who does not may
## leave, preferably for the rival.
class_name TeamSpirit
extends RefCounted

## Share of the way back to an ordinary relationship the trust goes every week
const EVERYDAY: float = 0.02
## Trust from which somebody has only good words, and up to which only bad ones
const GOOD: float = 65.0
const BAD: float = 35.0


## How much better or worse somebody works with `trust` than usual, as a factor.
static func factor(career: Career, role: StaffMember.Role) -> float:
	var limits: Vector2 = career.rules.trust_factor
	return remap(career.trust.get(role, career.rules.first_trust), 0.0, 100.0, limits.x, limits.y)


static func change(career: Career, role: int, amount: float) -> void:
	if career.staff.has(role):
		var trust: float = career.trust.get(role, career.rules.first_trust)
		career.trust[role] = clampf(trust + amount, 0.0, 100.0)


## A week of `plan` has gone by, with `matches` played and `result` (null without a tournament).
static func live_week(season: Season, plan: WeekPlan, matches: int, result: SeasonResult) -> void:
	var career: Career = season.career
	for role: StaffMember.Role in career.staff.keys():
		var member: StaffMember = career.staff[role]
		if member.personality:
			var trust: float = career.trust.get(role, career.rules.first_trust)
			change(career, role, (50.0 - trust) * EVERYDAY)
			change(career, role, _week_change(career, member.personality, plan, matches, result))
			if _is_leaving(career, member):
				career.let_go(role)
				CareerNews.left_for(season, member)


## What `member` thinks about working with the player.
static func words(career: Career, member: StaffMember) -> String:
	var trust: float = career.trust.get(member.role, career.rules.first_trust)
	if trust >= GOOD:
		return member.personality.good_words
	return member.personality.bad_words if trust <= BAD else member.personality.usual_words


static func _week_change(
	career: Career, character: Personality, plan: WeekPlan, matches: int, result: SeasonResult
) -> float:
	var sum: float = character.per_week
	match plan.kind:
		WeekPlan.Kind.TRAINING, WeekPlan.Kind.TACTICS:
			sum += character.training_week
		WeekPlan.Kind.HEALTH:
			sum += character.health_week
		WeekPlan.Kind.REST:
			var is_tired: bool = career.energy < career.rules.fresh_energy or career.is_injured()
			sum += character.needed_rest if is_tired else character.idle_rest
	if career.energy < career.rules.tired_energy:
		sum += character.exhausted
	if matches > 0 and career.is_injured():
		sum += character.played_injured
	if result and result.rounds_won != SeasonResult.NOT_ENTERED:
		sum += character.per_win * result.rounds_won
		if result.is_title():
			sum += character.title
		elif result.rounds_won == 0:
			sum += character.first_round_loss
	return sum


static func _is_leaving(career: Career, member: StaffMember) -> bool:
	return (
		member.personality.can_leave
		and career.trust.get(member.role, career.rules.first_trust) < career.rules.trust_to_stay
		and randf() < career.rules.leaving_chance
	)
