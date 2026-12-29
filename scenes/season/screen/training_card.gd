## What the player does this week and what it brings, with buttons to plan it and to play the
## training's drill on court.
class_name TrainingCard
extends PanelContainer

signal plan_requested
signal drill_requested
## The player wants to play with the injury, or to rest it
signal injury_plan_changed

@onready var _plan_label: Label = %PlanLabel
@onready var _detail_label: Label = %DetailLabel
@onready var _plan_button: Button = %PlanButton
@onready var _drill_button: Button = %DrillButton
@onready var _injury_button: Button = %InjuryButton


func _ready() -> void:
	_plan_button.pressed.connect(plan_requested.emit)
	_drill_button.pressed.connect(drill_requested.emit)
	_injury_button.pressed.connect(injury_plan_changed.emit)


func show_season(season: Season) -> void:
	var career: Career = season.career
	var plan: WeekPlan = career.plan_of(season.week)
	var is_off: bool = season.is_over() or career.is_sidelined()
	_injury_button.visible = InjuryCare.can_play(career) and not season.is_over()
	_injury_button.text = tr("Rest It") if career.plays_injured else tr("Play With It")
	_injury_button.disabled = season.tournament != null
	_drill_button.visible = not _injury_button.visible
	_plan_button.disabled = is_off or season.is_week_fixed()
	_drill_button.disabled = (
		is_off
		or plan.kind != WeekPlan.Kind.TRAINING
		or not plan.skill.drill
		or career.drill_medal != Career.NO_DRILL
	)
	if season.is_over():
		_plan_label.text = tr("Season break")
		_detail_label.text = ""
	elif career.is_injured() and not career.is_sidelined():
		_plan_label.text = plan.text()
		_detail_label.text = (
			tr("You play with the injury. It does not heal, and may get worse: %s")
			% tr(InjuryCare.current(career).effect)
		)
	elif career.is_sidelined():
		_plan_label.text = tr(career.injury)
		_detail_label.text = tr("Weeks until you are fit: %d") % career.injury_weeks
	else:
		_plan_label.text = plan.text()
		_detail_label.text = _detail(career, plan)


func _detail(career: Career, plan: WeekPlan) -> String:
	if career.drill_medal != Career.NO_DRILL:
		return "%s\n%s" % [effect_text(career, plan), tr("The drill on court has made it better.")]
	if plan.kind == WeekPlan.Kind.TRAINING and plan.skill.drill:
		return (
			"%s\n%s"
			% [effect_text(career, plan), tr("Play its drill on court: a medal makes it better.")]
		)
	return effect_text(career, plan)


## What a week of `plan` brings and takes: "+0.8  ·  Energy -11  ·  $600".
static func effect_text(career: Career, plan: WeekPlan) -> String:
	var parts: PackedStringArray = []
	if plan.kind == WeekPlan.Kind.TRAINING:
		var skill: String = TranslationServer.translate(plan.skill.display_name)
		parts.append("%s %+.1f" % [skill, career.gain_of(plan)])
	elif plan.kind == WeekPlan.Kind.TACTICS:
		var tactic: String = TranslationServer.translate(plan.tactic.display_name)
		parts.append("%s %+d%%" % [tactic, roundi(career.tactics_gain(plan.tactic))])
	elif plan.kind == WeekPlan.Kind.HEALTH:
		var health: String = TranslationServer.translate("Health")
		parts.append("%s %+.1f" % [health, career.health_work_gain()])
	var energy: String = TranslationServer.translate("Energy")
	if plan.kind == WeekPlan.Kind.TOURNAMENT:
		parts.append(
			TranslationServer.translate("Energy %d per match") % -roundi(career.rules.match_effort)
		)
	else:
		parts.append("%s %+d" % [energy, roundi(career.energy_change(plan))])
	if career.cost_of(plan) > 0:
		parts.append(LedgerEntry.money_text(-career.cost_of(plan)))
	return "  ·  ".join(parts)
