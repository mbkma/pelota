## A skill of the player: its rating as a bar, and how much it changed this season. The tooltip
## says what that does to the stroke.
class_name SkillRow
extends HBoxContainer

@onready var _name_label: Label = %NameLabel
@onready var _bar: ProgressBar = %Bar
@onready var _value_label: Label = %ValueLabel
@onready var _change_label: Label = %ChangeLabel


func show_skill(skill: Skill, career: Career) -> void:
	var value: float = skill.value(career.stats)
	var change: float = value - skill.value(career.season_start_stats)
	_name_label.text = tr(skill.display_name)
	_bar.value = value
	_value_label.text = str(roundi(value))
	tooltip_text = SkillEffect.new(career).text_of(skill)
	_change_label.text = "%+.1f" % change
	_change_label.add_theme_color_override(
		&"font_color", Palette.TEAL_LIGHT if change >= 0.0 else Palette.RED_LIGHT
	)
