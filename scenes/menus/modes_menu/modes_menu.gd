## The game modes beyond a single match, opened by the main menu's 'Modes' button: the season and
## the tournament (continuing saved ones too) and the training. The main menu opens the mode
## picked. A new season asks before it replaces a saved one.
class_name ModesMenu
extends Control

signal season_requested
signal continue_season_requested
signal tournament_requested
signal continue_tournament_requested
signal training_requested

var _has_saved_season: bool = false

## The buttons of the modes
@onready var entries: VBoxContainer = %VBox
@onready var _continue_season_button: Button = %ContinueSeasonButton
@onready var _season_button: Button = %SeasonButton
@onready var _continue_button: Button = %ContinueTournamentButton
@onready var _tournament_button: Button = %TournamentButton
@onready var _training_button: Button = %TrainingButton
@onready var _back_button: Button = %BackButton
@onready var _new_season_confirmation: ConfirmationOverlaidWindow = %NewSeasonConfirmation


## Shows the continue buttons of what is saved.
func setup(has_saved_season: bool, saved_tournament: Tournament) -> void:
	_has_saved_season = has_saved_season
	_continue_season_button.visible = has_saved_season
	_continue_button.visible = saved_tournament != null
	if saved_tournament:
		_continue_button.text = tr("Continue %s") % tr(saved_tournament.info.display_name)
	_focus_first()


func _ready() -> void:
	_continue_season_button.pressed.connect(continue_season_requested.emit)
	_season_button.pressed.connect(_on_season_pressed)
	_continue_button.pressed.connect(continue_tournament_requested.emit)
	_tournament_button.pressed.connect(tournament_requested.emit)
	_training_button.pressed.connect(training_requested.emit)
	_back_button.pressed.connect(queue_free)
	_new_season_confirmation.confirmed.connect(season_requested.emit)
	_new_season_confirmation.hidden.connect(_focus_first)
	_focus_first()


func _focus_first() -> void:
	(_continue_season_button if _continue_season_button.visible else _season_button).grab_focus()


func _on_season_pressed() -> void:
	if _has_saved_season:
		_new_season_confirmation.show()
	else:
		season_requested.emit()
