## The world ranking, and the player's form and rival.
@tool
class_name RankingWindow
extends OverlaidWindow

## Words for the form, from this form (stat points) on, the best first
const FORM_WORDS: Dictionary[float, String] = {
	3.0: "Unstoppable",
	1.0: "In good form",
	-1.0: "Steady",
	-3.0: "Struggling",
	-100.0: "Out of form"
}

## Meetings with the rival shown, the latest first
@export var meetings_shown: int = 8
@export var row_scene: PackedScene

@onready var _scroll: ScrollContainer = %Scroll
@onready var _list: VBoxContainer = %List
@onready var _form_label: Label = %FormLabel
@onready var _form_bar: ProgressBar = %FormBar
@onready var _rival_row: Control = %RivalRow
@onready var _rival_avatar: PlayerAvatar = %RivalAvatar
@onready var _rival_name_label: Label = %RivalNameLabel
@onready var _rival_record_label: Label = %RivalRecordLabel
@onready var _meetings: VBoxContainer = %Meetings
@onready var _no_rival_label: Label = %NoRivalLabel


func open(season: Season) -> void:
	show()
	_show_form(season.own_entry().form + season.career.form())
	_show_rival(season.rival())
	_show_ranking(season)


func _show_ranking(season: Season) -> void:
	for row in _list.get_children():
		_list.remove_child(row)
		row.queue_free()
	var ranking: Array[SeasonEntry] = season.ranking()
	var own: RankingRow = null
	for i in ranking.size():
		var row: RankingRow = row_scene.instantiate()
		_list.add_child(row)
		var is_own: bool = ranking[i].player == season.player
		row.show_entry(i + 1, ranking[i], ranking[i].ranking_points(), is_own)
		if is_own:
			own = row
	# After the rows have their places
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(own):
		_scroll.scroll_vertical = int(own.position.y - _scroll.size.y / 2.0)


func _show_form(form: float) -> void:
	_form_bar.value = form
	for from: float in FORM_WORDS:
		if form >= from:
			_form_label.text = tr(FORM_WORDS[from])
			return


func _show_rival(rival: SeasonEntry) -> void:
	_rival_row.visible = rival != null
	_no_rival_label.visible = rival == null
	for row in _meetings.get_children():
		_meetings.remove_child(row)
		row.queue_free()
	if not rival:
		return
	var history: Array[Meeting] = rival.history.duplicate()
	history.reverse()
	for meeting: Meeting in history.slice(0, meetings_shown):
		var row := Label.new()
		row.text = meeting.text()
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_theme_font_size_override(&"font_size", 17)
		row.theme_type_variation = &"BoldLabel" if meeting.is_final else &"MutedLabel"
		_meetings.add_child(row)
	_rival_avatar.show_player(rival.player)
	_rival_name_label.text = rival.player.full_name()
	var record: String = tr("You are level at %d-%d")
	if rival.beaten > rival.lost_to:
		record = tr("You lead %d-%d")
	elif rival.beaten < rival.lost_to:
		record = tr("You trail %d-%d")
	_rival_record_label.text = record % [rival.beaten, rival.lost_to]
