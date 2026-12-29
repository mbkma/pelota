## Shows for a while after a point how well the player follows the plan for the match (see
## PlanWatch), and what it is worth.
class_name PlanNote
extends PanelContainer

@export_range(0.0, 10.0, 0.1, "suffix:s") var shown_time: float = 3.5
@export_range(0.0, 2.0, 0.05, "suffix:s") var fade_time: float = 0.25

var _tween: Tween

@onready var _name_label: Label = %NameLabel
@onready var _state_label: Label = %StateLabel
@onready var _bar: ProgressBar = %Bar


func _ready() -> void:
	modulate.a = 0.0


func show_share(plan: String, share: float, worth: float, followed: bool) -> void:
	_name_label.text = plan
	_state_label.text = (tr("To plan: %+.1f") if followed else tr("Off the plan: %+.1f")) % worth
	_state_label.add_theme_color_override(
		&"font_color", Palette.TEAL_LIGHT if followed else Palette.AMBER
	)
	_bar.value = share
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, fade_time)
	_tween.tween_interval(shown_time)
	_tween.tween_property(self, ^"modulate:a", 0.0, fade_time)
