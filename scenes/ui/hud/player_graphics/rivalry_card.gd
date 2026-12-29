## TV graphic before a match against the player's rival (see Season.rival): the record between the
## two and their latest meetings.
class_name RivalryCard
extends PanelContainer

## Meetings shown, the latest first
@export var meetings_shown: int = 5

@onready var _own_name_label: Label = %OwnNameLabel
@onready var _rival_name_label: Label = %RivalNameLabel
@onready var _record_label: Label = %RecordLabel
@onready var _meetings: VBoxContainer = %Meetings


func show_rivalry(player: PlayerData, rival: SeasonEntry) -> void:
	_own_name_label.text = player.last_name
	_rival_name_label.text = rival.player.last_name
	_record_label.text = "%d : %d" % [rival.beaten, rival.lost_to]
	for row in _meetings.get_children():
		_meetings.remove_child(row)
		row.queue_free()
	var history: Array[Meeting] = rival.history.duplicate()
	history.reverse()
	for meeting: Meeting in history.slice(0, meetings_shown):
		var row := Label.new()
		row.text = meeting.text()
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.theme_type_variation = &"BoldLabel" if meeting.is_final else &"MutedLabel"
		row.add_theme_font_size_override(&"font_size", 24)
		_meetings.add_child(row)
