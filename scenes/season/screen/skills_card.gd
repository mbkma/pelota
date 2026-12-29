## What the player can do: a row per skill.
class_name SkillsCard
extends PanelContainer

@export var row_scene: PackedScene

@onready var _rows: VBoxContainer = %Rows


func show_season(season: Season) -> void:
	var skills: Array[Skill] = season.career.rules.skills
	while _rows.get_child_count() < skills.size():
		_rows.add_child(row_scene.instantiate())
	for i in skills.size():
		(_rows.get_child(i) as SkillRow).show_skill(skills[i], season.career)
