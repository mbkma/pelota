## Goals for a season that belong together, what they are worth, and a button to agree on them.
class_name GoalPackage
extends PanelContainer

signal agreed

@onready var _name_label: Label = %NameLabel
@onready var _goals: VBoxContainer = %Goals
@onready var _worth_label: Label = %WorthLabel
@onready var _agree_button: Button = %AgreeButton


func _ready() -> void:
	_agree_button.pressed.connect(agreed.emit)


func show_goals(season: Season, ambition: SeasonGoals.Ambition) -> void:
	_name_label.text = tr(SeasonGoals.NAMES[ambition])
	for child in _goals.get_children():
		_goals.remove_child(child)
		child.queue_free()
	for goal in SeasonGoals.suggested(season, ambition):
		var label := Label.new()
		label.text = goal.text()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override(&"font_size", 20)
		_goals.add_child(label)
	var worth: Vector2 = SeasonGoals.REPUTATION[ambition]
	_worth_label.text = tr("Reputation for each: %+d reached, %+d missed") % [worth.x, worth.y]


func focus_button() -> void:
	_agree_button.grab_focus()
