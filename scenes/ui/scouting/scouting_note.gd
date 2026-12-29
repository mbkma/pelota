## A line of the scouting card: what is known, and below it what to do about it.
class_name ScoutingNote
extends VBoxContainer

@onready var _text_label: Label = %TextLabel
@onready var _tip_label: Label = %TipLabel


func show_note(text: String, tip: String = "") -> void:
	_text_label.text = text
	_tip_label.text = tip
	_tip_label.visible = not tip.is_empty()
