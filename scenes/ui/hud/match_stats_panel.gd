## Overlay with the match statistics of both players. Opened from the pause menu; shown
## automatically after each set (with a Continue button that starts the next set) and when the
## match ends; in a tournament, then with a button back to the draw.
class_name MatchStatsPanel
extends Control

@export var match_manager: MatchManager
## Row of one statistic
@export var row_scene: PackedScene
## The tournament's draw, opened after a match of a tournament
@export_file("*.tscn") var tournament_scene_path: String

@onready var _title_label: Label = %TitleLabel
@onready var _player1_label: Label = %Player1Label
@onready var _player2_label: Label = %Player2Label
@onready var _rows: VBoxContainer = %StatsRows
@onready var _footer_label: Label = %FooterLabel
@onready var _hint_label: Label = %HintLabel
@onready var _continue_button: Button = %ContinueButton


func _ready() -> void:
	visible = false
	_player1_label.text = match_manager.player0.player_data.last_name
	_player2_label.text = match_manager.player1.player_data.last_name
	match_manager.match_finished.connect(_on_match_finished)
	match_manager.set_break_started.connect(_on_set_break_started)
	_continue_button.pressed.connect(_on_continue_pressed)


## Shows the statistics over the pause menu until they are hidden; the pause menu hides them
## on ui_cancel.
func show_over_pause_menu() -> void:
	z_index = 1
	_hint_label.visible = true
	show()
	await hidden
	z_index = 0
	_hint_label.visible = false


## After the match, ui_cancel hides the statistics. While the game is paused, the pause menu
## shows them and handles ui_cancel.
func _unhandled_input(event: InputEvent) -> void:
	if (
		visible
		and not _continue_button.visible
		and not get_tree().paused
		and event.is_action_pressed(&"ui_cancel")
	):
		visible = false
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible:
		return
	var statistics: Array[MatchStatistics] = match_manager.match_data.statistics
	var player1_texts: Dictionary[String, String] = _stat_texts(statistics[0])
	var player2_texts: Dictionary[String, String] = _stat_texts(statistics[1])
	while _rows.get_child_count() < player1_texts.size():
		_rows.add_child(row_scene.instantiate())
	for i in player1_texts.size():
		var statistic: String = player1_texts.keys()[i]
		var row: MatchStatsRow = _rows.get_child(i)
		row.show_values(statistic, player1_texts[statistic], player2_texts[statistic])
	_footer_label.text = tr("Longest rally: %d shots") % match_manager.match_data.longest_rally


func _on_set_break_started(set_number: int) -> void:
	var games: Vector2i = match_manager.match_data.score.completed_sets[set_number - 1]
	var set_winner: Player = match_manager.player0 if games.x > games.y else match_manager.player1
	var winner_games: int = maxi(games.x, games.y)
	var loser_games: int = mini(games.x, games.y)
	_title_label.text = (
		tr("%s wins set %d  ·  %d-%d")
		% [set_winner.player_data.last_name, set_number, winner_games, loser_games]
	)
	_hint_label.visible = false
	_continue_button.visible = true
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_continue_button.grab_focus()


func _on_continue_pressed() -> void:
	if match_manager.current_state == MatchManager.MatchState.GAME_OVER:
		var category: TournamentCategory = GlobalGameData.tournament.info.category
		SceneLoader.load_scene(category.screen(tournament_scene_path))
		return
	_continue_button.visible = false
	_title_label.text = tr("Match Statistics")
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	match_manager.continue_after_set_break()


func _on_match_finished(winner_index: int) -> void:
	var winner: Player = match_manager.player0 if winner_index == 0 else match_manager.player1
	_title_label.text = tr("%s wins the match") % winner.player_data.last_name
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if GlobalGameData.tournament:
		_hint_label.visible = false
		_continue_button.text = tr("Back to the Draw")
		_continue_button.visible = true
		_continue_button.grab_focus()


## Texts of one player's statistics by their names, in the order they are shown.
func _stat_texts(s: MatchStatistics) -> Dictionary[String, String]:
	return {
		tr("Aces"): str(s.aces),
		tr("Double faults"): str(s.double_faults),
		tr("1st serve in"): _ratio(s.first_serves_in, s.first_serves_total),
		tr("1st serve points won"): _ratio(s.first_serve_points_won, s.first_serve_points_played),
		tr("2nd serve points won"): _ratio(s.second_serve_points_won, s.second_serve_points_played),
		tr("Fastest serve"): "%d km/h" % roundi(s.fastest_serve_kmh),
		tr("Avg. 1st serve speed"): "%d km/h" % roundi(s.average_first_serve_kmh()),
		tr("Break points won"): _ratio(s.break_points_won, s.break_points_played),
		tr("Break points saved"): _ratio(s.break_points_saved, s.break_points_faced),
		tr("Winners"): str(s.winners),
		tr("Errors"): str(s.errors),
		tr("Unforced errors"): str(s.unforced_errors),
		tr("Net points won"): _ratio(s.net_points_won, s.net_points_played),
		tr("Total points won"): str(s.total_points_won),
		tr("Distance covered"): "%d m" % roundi(s.distance_covered),
	}


static func _ratio(part: int, total: int) -> String:
	if total == 0:
		return "-"
	return "%d/%d (%d%%)" % [part, total, roundi(100.0 * part / total)]
