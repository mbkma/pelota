## What the player does in a week of the season.
class_name WeekPlan
extends Resource

enum Kind {
	REST,
	## Work on a skill, alone or with a partner
	TRAINING,
	## Strength and prevention: fewer injuries
	HEALTH,
	TOURNAMENT,
	## Learn a tactic (see Playbook)
	TACTICS,
}

@export var kind: Kind = Kind.REST
@export var skill: Skill
## The player who trains with the user's, null for training alone
@export var partner: PlayerData
@export var event: TournamentInfo
@export var tactic: Tactic


static func rest() -> WeekPlan:
	return WeekPlan.new()


static func health_work() -> WeekPlan:
	var plan := WeekPlan.new()
	plan.kind = Kind.HEALTH
	return plan


static func training(trained_skill: Skill, with: PlayerData = null) -> WeekPlan:
	var plan := WeekPlan.new()
	plan.kind = Kind.TRAINING
	plan.skill = trained_skill
	plan.partner = with
	return plan


static func tactics(learned: Tactic) -> WeekPlan:
	var plan := WeekPlan.new()
	plan.kind = Kind.TACTICS
	plan.tactic = learned
	return plan


static func tournament(info: TournamentInfo) -> WeekPlan:
	var plan := WeekPlan.new()
	plan.kind = Kind.TOURNAMENT
	plan.event = info
	return plan


func text() -> String:
	match kind:
		Kind.TRAINING:
			var trained: String = TranslationServer.translate(skill.display_name)
			return "%s  +  %s" % [trained, partner.short_name()] if partner else trained
		Kind.HEALTH:
			return TranslationServer.translate("Health Work")
		Kind.TOURNAMENT:
			return TranslationServer.translate(event.display_name)
		Kind.TACTICS:
			return TranslationServer.translate(tactic.display_name)
	return TranslationServer.translate("Rest")
