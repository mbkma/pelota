## A tactic to pick as the plan for the next match: what to do, how well it is trained and how much
## better the player plays with it.
class_name TacticRow
extends MarginContainer

signal picked

@onready var _button: Button = %Button
@onready var _name_label: Label = %NameLabel
@onready var _coach_label: Label = %CoachLabel
@onready var _description_label: Label = %DescriptionLabel
@onready var _knowledge_label: Label = %KnowledgeLabel
@onready var _bonus_label: Label = %BonusLabel


func _ready() -> void:
	_button.pressed.connect(picked.emit)


func show_tactic(season: Season, tactic: Tactic, opponent: PlayerData, is_advised: bool) -> void:
	var playbook: Playbook = season.career.playbook
	_name_label.text = tr(tactic.display_name)
	_coach_label.visible = is_advised
	_description_label.text = tr(tactic.description)
	_button.tooltip_text = tr(tactic.advice)
	_knowledge_label.text = tr("Trained: %d%%") % roundi(playbook.knowledge_of(tactic))
	_bonus_label.text = "%+.1f" % playbook.bonus(season, tactic, opponent)
	_button.theme_type_variation = (
		&"CalendarCellNow" if playbook.plan == tactic else &"CalendarCell"
	)


func focus_button() -> void:
	_button.grab_focus()
