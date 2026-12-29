## Says which key moment of the match the player steps in for (see KeyMoments).
class_name KeyMomentCard
extends PanelContainer

@export_range(0.0, 10.0, 0.1, "suffix:s") var shown_time: float = 3.0
@export_range(0.0, 2.0, 0.05, "suffix:s") var fade_time: float = 0.3

@onready var _title_label: Label = %TitleLabel
@onready var _situation_label: Label = %SituationLabel
@onready var _note_label: Label = %NoteLabel


func _ready() -> void:
	hide()


## Shows the card for a while; returns when it is gone.
func show_moment(moment: String, situation: String, note: String) -> void:
	_title_label.text = moment
	_situation_label.text = situation
	_note_label.text = note
	modulate.a = 0.0
	show()
	var tween: Tween = create_tween()
	tween.tween_property(self, ^"modulate:a", 1.0, fade_time)
	tween.tween_interval(shown_time)
	tween.tween_property(self, ^"modulate:a", 0.0, fade_time)
	await tween.finished
	hide()
