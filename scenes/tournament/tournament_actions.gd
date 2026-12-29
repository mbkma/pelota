## What the player can do in the running tournament (GlobalGameData.tournament), below its draw:
## choose how long their matches are, which points of them to play and the plan for the next one,
## play, scout or simulate it, simulate the rest of the tournament once they are out, and go back to
## the main menu, or to the season the tournament belongs to.
class_name TournamentActions
extends VBoxContainer

## A match or more have been simulated
signal simulated
signal sets_changed

## Sets of the player's matches the player can choose
const BEST_OF_SETS_CHOICES: Array[int] = [3, 5]

@export_file("*.tscn") var match_scene_path: String
## The season a tournament of one goes back to
@export_file("*.tscn") var season_scene_path: String

var _tournament: Tournament
var _scouting_window: ScoutingWindow
var _plan_window: PlanWindow

@onready var _sets_option: OptionButton = %SetsOption
@onready var _points_option: OptionButton = %PointsOption
@onready var _plan_button: Button = %PlanButton
@onready var _play_button: Button = %PlayButton
@onready var _scouting_button: Button = %ScoutingButton
@onready var _simulate_match_button: Button = %SimulateMatchButton
@onready var _simulate_button: Button = %SimulateButton
@onready var _leave_button: Button = %LeaveButton


## Gets ready with the windows of the screen it is on.
func setup(scouting_window: ScoutingWindow, plan_window: PlanWindow) -> void:
	_tournament = GlobalGameData.tournament
	_scouting_window = scouting_window
	_plan_window = plan_window
	for sets in BEST_OF_SETS_CHOICES:
		_sets_option.add_item(tr("Your matches: best of %d sets") % sets)
	_sets_option.select(BEST_OF_SETS_CHOICES.find(_tournament.best_of_sets))
	_points_option.add_item(tr("Play every point"))
	_points_option.add_item(tr("Play the key moments only"))
	_points_option.select(int(_tournament.key_moments_only))
	if GlobalGameData.season:
		_leave_button.text = tr("Career")
	_sets_option.item_selected.connect(_on_sets_selected)
	_points_option.item_selected.connect(_on_points_selected)
	_plan_button.pressed.connect(func() -> void: _plan_window.open(GlobalGameData.season))
	_plan_window.closed.connect(_on_plan_closed)
	_play_button.pressed.connect(_on_play_pressed)
	_scouting_button.pressed.connect(_on_scouting_pressed)
	_simulate_match_button.pressed.connect(_on_simulate_match_pressed)
	_simulate_button.pressed.connect(_on_simulate_pressed)
	_leave_button.pressed.connect(_on_leave_pressed)


## Shows what can be done as the tournament stands, with the focus on what comes next.
func refresh() -> void:
	var own_match: TournamentMatch = _tournament.player_match()
	var saved_match: SavedMatch = GlobalGameData.saved_tournament_match()
	var season: Season = GlobalGameData.season
	if season and own_match:
		season.career.playbook.prepare(season, own_match.opponent_of(_tournament.player))
	_play_button.visible = own_match != null
	_simulate_match_button.visible = own_match != null
	_scouting_button.visible = own_match != null
	_points_option.visible = own_match != null
	# A started match keeps its sets and its plan.
	_plan_button.visible = own_match != null and saved_match == null and season != null
	_sets_option.visible = (
		own_match != null and saved_match == null and not _tournament.is_qualifying()
	)
	_simulate_button.visible = own_match == null and not _tournament.is_over()
	_show_plan()
	if own_match:
		var round_name: String = _tournament.round_name(_tournament.current_round)
		_play_button.text = (
			tr("Continue the %s (%s)") % [round_name, saved_match.score_text()]
			if saved_match
			else tr("Play the %s") % round_name
		)
		_play_button.grab_focus()
	elif _simulate_button.visible:
		_simulate_button.grab_focus()
	else:
		_leave_button.grab_focus()


func _show_plan() -> void:
	if not _plan_button.visible:
		return
	var plan: Tactic = GlobalGameData.season.career.playbook.plan
	_plan_button.text = tr("Match plan: %s") % (tr(plan.display_name) if plan else tr("none"))


func _on_sets_selected(index: int) -> void:
	_tournament.best_of_sets = BEST_OF_SETS_CHOICES[index]
	GlobalGameData.save_tournament()
	sets_changed.emit()


## The choice also counts for the next tournaments of the season.
func _on_points_selected(index: int) -> void:
	_tournament.key_moments_only = index == 1
	if GlobalGameData.season:
		GlobalGameData.season.key_moments_only = index == 1
	GlobalGameData.save_tournament()


func _on_plan_closed() -> void:
	GlobalGameData.save_tournament()
	_show_plan()
	_plan_button.grab_focus()


func _on_scouting_pressed() -> void:
	_scouting_window.open(_tournament.player_match().opponent_of(_tournament.player))
	await _scouting_window.hidden
	_scouting_button.grab_focus()


func _on_play_pressed() -> void:
	GlobalGameData.prepare_tournament_match()
	SceneLoader.load_scene(match_scene_path)


func _on_simulate_match_pressed() -> void:
	GlobalGameData.finish_tournament_match()
	# A started match of it is simulated too, from the start.
	SavedMatch.delete_saved(GlobalGameData.saved_match_slot())
	simulated.emit()


func _on_simulate_pressed() -> void:
	_tournament.finish()
	GlobalGameData.save_tournament()
	simulated.emit()


func _on_leave_pressed() -> void:
	SceneLoader.load_scene(
		season_scene_path if GlobalGameData.season else AppConfig.main_menu_scene_path
	)
