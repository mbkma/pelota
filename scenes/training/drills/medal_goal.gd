## A medal and the points it takes.
class_name MedalGoal
extends VBoxContainer

@export var medal: Drill.Medal = Drill.Medal.BRONZE

@onready var _icon: MedalIcon = $MedalIcon
@onready var _points_label: Label = $PointsLabel


## Shows the medal of `drill`; an outline until `points` are enough for it.
func show_goal(drill: Drill, points: int) -> void:
	var needed: int = drill.points_for(medal)
	_icon.medal = medal if points >= needed else Drill.Medal.NONE
	_points_label.text = str(needed)
	_points_label.modulate = MedalIcon.COLORS[medal]
