## The running season (GlobalGameData.season): the calendar with the results so far, the world
## ranking around the player, the player's form and rival, and buttons to play or simulate the next
## tournament or, after the last one, to start the next season. A tournament that is over is booked
## when the screen opens.
class_name SeasonScreen
extends Control

## Words for the form, from this form (stat points) on, the best first
const FORM_WORDS: Dictionary[float, String] = {
	3.0: "Unstoppable",
	1.0: "In good form",
	-1.0: "Steady",
	-3.0: "Struggling",
	-100.0: "Out of form"
}

@export_file("*.tscn") var tournament_scene_path: String
@export var event_row_scene: PackedScene
@export var ranking_row_scene: PackedScene
## Lines of the ranking, and how many of them always show the top
@export var ranking_lines: int = 14
@export var top_lines: int = 8

var _season: Season

@onready var _season_label: Label = %SeasonLabel
@onready var _player_label: Label = %PlayerLabel
@onready var _record_label: Label = %RecordLabel
@onready var _next_label: Label = %NextLabel
@onready var _calendar: VBoxContainer = %Calendar
@onready var _ranking: VBoxContainer = %Ranking
@onready var _form_label: Label = %FormLabel
@onready var _form_bar: ProgressBar = %FormBar
@onready var _rival_row: Control = %RivalRow
@onready var _rival_avatar: PlayerAvatar = %RivalAvatar
@onready var _rival_name_label: Label = %RivalNameLabel
@onready var _rival_record_label: Label = %RivalRecordLabel
@onready var _no_rival_label: Label = %NoRivalLabel
@onready var _play_button: Button = %PlayButton
@onready var _simulate_button: Button = %SimulateButton
@onready var _next_season_button: Button = %NextSeasonButton
@onready var _main_menu_button: Button = %MainMenuButton


func _ready() -> void:
	# Back from a match the music goes on (no music director when the screen is run directly).
	get_tree().call_group(MusicDirector.GROUP, &"resume")
	_season = GlobalGameData.season
	if _season.tournament and _season.tournament.is_over():
		GlobalGameData.finish_season_event()
	_play_button.pressed.connect(_on_play_pressed)
	_simulate_button.pressed.connect(_on_simulate_pressed)
	_next_season_button.pressed.connect(_on_next_season_pressed)
	_main_menu_button.pressed.connect(SceneLoader.load_scene.bind(AppConfig.main_menu_scene_path))
	_refresh()


func _refresh() -> void:
	var own: SeasonEntry = _season.own_entry()
	_season_label.text = tr("SEASON %d") % _season.number
	_player_label.text = _season.player.full_name()
	_record_label.text = (
		tr("World no. %d  |  %d points  |  Season: %d-%d  |  Titles: %d")
		% [
			_season.rank_of(_season.player),
			own.ranking_points(),
			own.wins,
			own.losses,
			_season.title_count(),
		]
	)
	_next_label.text = _next_text()
	_show_calendar()
	_show_ranking()
	_show_form(own.form)
	_show_rival(_season.rival())
	var over: bool = _season.is_over()
	_play_button.visible = not over and (_season.tournament != null or _season.is_qualified())
	_simulate_button.visible = not over
	_next_season_button.visible = over
	if not over:
		_play_button.text = (
			(tr("Continue: %s") if _season.tournament else tr("Play: %s"))
			% tr(_season.current_event().display_name)
		)
	for button: Button in [_play_button, _simulate_button, _next_season_button]:
		if button.visible:
			button.grab_focus()
			break


func _next_text() -> String:
	if _season.is_over():
		return tr("The season is over. You finish it as world no. %d.") % _season.year_end_ranks[-1]
	var info: TournamentInfo = _season.current_event()
	if _season.tournament:
		var next_match: TournamentMatch = _season.tournament.player_match()
		if next_match:
			return (
				tr("%s: you are in the %s")
				% [tr(info.display_name), _season.tournament.round_name(next_match.round_index)]
			)
		return tr("%s: you are out") % tr(info.display_name)
	if not _season.is_qualified():
		return (
			tr("Only the best %d of the season play the %s. You did not qualify.")
			% [info.category.draw_size, tr(info.display_name)]
		)
	var defended: int = _season.own_entry().previous_points[_season.event_index]
	var text: String = tr("Next: %s, %s") % [tr(info.display_name), tr(info.location)]
	if defended > 0:
		text += tr("  |  %d points to defend") % defended
	return text


func _show_calendar() -> void:
	_clear(_calendar)
	for index in _season.events().size():
		var row: SeasonEventRow = event_row_scene.instantiate()
		_calendar.add_child(row)
		row.show_event(_season, index)


## The top of the ranking, and the player with those around when further down.
func _show_ranking() -> void:
	_clear(_ranking)
	var ranking: Array[SeasonEntry] = _season.ranking()
	var own_index: int = ranking.find(_season.own_entry())
	var indices: Array = range(ranking_lines)
	if own_index >= ranking_lines - 1:
		var around: int = ranking_lines - top_lines
		@warning_ignore("integer_division")
		var first: int = clampi(own_index - around / 2, top_lines, ranking.size() - around)
		indices = range(top_lines) + range(first, first + around)
	for index: int in indices:
		var row: RankingRow = ranking_row_scene.instantiate()
		_ranking.add_child(row)
		row.show_entry(
			index + 1, ranking[index], ranking[index].ranking_points(), index == own_index
		)


func _show_form(form: float) -> void:
	_form_bar.value = form
	for from: float in FORM_WORDS:
		if form >= from:
			_form_label.text = tr(FORM_WORDS[from])
			return


func _show_rival(rival: SeasonEntry) -> void:
	_rival_row.visible = rival != null
	_no_rival_label.visible = rival == null
	if not rival:
		return
	_rival_avatar.show_player(rival.player)
	_rival_name_label.text = rival.player.full_name()
	var record: String = tr("You are level at %d-%d")
	if rival.beaten > rival.lost_to:
		record = tr("You lead %d-%d")
	elif rival.beaten < rival.lost_to:
		record = tr("You trail %d-%d")
	_rival_record_label.text = record % [rival.beaten, rival.lost_to]


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _on_play_pressed() -> void:
	if not _season.tournament:
		GlobalGameData.start_season_event()
	SceneLoader.load_scene(tournament_scene_path)


## Simulates the whole tournament, the player's matches too.
func _on_simulate_pressed() -> void:
	if not _season.tournament:
		GlobalGameData.start_season_event()
	_season.tournament.finish()
	SavedMatch.delete_saved(SavedMatch.Slot.SEASON)
	GlobalGameData.finish_season_event()
	_refresh()


func _on_next_season_pressed() -> void:
	_season.start_next_season()
	_season.save()
	_refresh()
