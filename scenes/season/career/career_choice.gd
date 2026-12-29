## An answer to a CareerEvent and what it does.
class_name CareerChoice
extends Resource

@export var title: String = ""
@export var energy: float = 0.0
@export var health: float = 0.0
## Stat points of form
@export var form: float = 0.0
@export var popularity: float = 0.0
## Money, in weeks of what the sponsors pay
@export var sponsor_weeks: float = 0.0
@export var better_skill: Skill
@export var worse_skill: Skill
@export_group("Team and Tournaments")
## Trust of whom the event is about
@export var trust: float = 0.0
## Whether the player withdraws from the next tournament
@export var withdraws: bool = false
@export_group("Injury")
@export var plays_injured: bool = false
@export var injury_weeks: int = 0


## What it does, as text: "Popularity +4  ·  Energy -6"
func effect_text(money: int) -> String:
	var parts: PackedStringArray = []
	if money != 0:
		parts.append(LedgerEntry.money_text(money))
	_add(parts, TranslationServer.translate("Popularity"), popularity)
	_add(parts, TranslationServer.translate("Form"), form)
	_add(parts, TranslationServer.translate("Energy"), energy)
	_add(parts, TranslationServer.translate("Health"), health)
	if better_skill:
		_add(parts, TranslationServer.translate(better_skill.display_name), 1.0)
	if worse_skill:
		_add(parts, TranslationServer.translate(worse_skill.display_name), -1.0)
	if injury_weeks != 0:
		parts.append(TranslationServer.translate("Weeks of injury %+d") % injury_weeks)
	_add(parts, TranslationServer.translate("Trust"), trust)
	return "  ·  ".join(parts)


static func _add(parts: PackedStringArray, title_text: String, change: float) -> void:
	if change != 0.0:
		parts.append("%s %s" % [title_text, ("%+.1f" % change).trim_suffix(".0")])


## Takes this decision: the player of `season` lives with what it brings.
func take(season: Season) -> void:
	var career: Career = season.career
	var paid: int = career.money_of(self, season.rank_of(season.player))
	career.book(
		LedgerEntry.Kind.SPONSORS if paid > 0 else LedgerEntry.Kind.MEDICAL,
		paid,
		season.number,
		season.week
	)
	career.energy = clampf(career.energy + energy, 0.0, 100.0)
	career.health = clampf(career.health + health, 0.0, 100.0)
	career.popularity = clampf(career.popularity + popularity, 0.0, 100.0)
	var own: SeasonEntry = season.own_entry()
	own.form = clampf(own.form + form, -SeasonEntry.MAX_FORM, SeasonEntry.MAX_FORM)
	if better_skill:
		better_skill.change(career.stats, 1.0)
	if worse_skill:
		worse_skill.change(career.stats, -1.0)
	if career.pending_event:
		TeamSpirit.change(career, career.pending_event.role, trust)
	if withdraws and season.next_event_week() > 0:
		season.withdraw(career.plan_of(season.next_event_week()).event)
	if career.is_injured():
		career.plays_injured = plays_injured
		career.injury_weeks = maxi(career.injury_weeks + injury_weeks, 1)
	career.pending_event = null
