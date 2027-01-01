## What the game asks when it is started for the first time: the language, the favorite player, who
## stands on the menu's court meanwhile, and whether to play the tutorial. Opened by the main menu
## (see is_due).
class_name FirstStartMenu
extends Control

## The player to be shown on the court, null for the menu's usual one
signal player_shown(player: PlayerData)
## Everything is answered.
signal finished(plays_tutorial: bool)

## The questions, one after the other
enum Step { LANGUAGE, PLAYER, TUTORIAL }

const DONE_KEY: StringName = &"FirstStartDone"

var _players: Array[PlayerData] = []
var _step := Step.LANGUAGE

## The buttons of the languages, in the order of UiSettings.LANGUAGES
@onready var languages: VBoxContainer = %Languages
@onready var _steps: Dictionary[Step, Control] = {
	Step.LANGUAGE: %LanguageStep,
	Step.PLAYER: %PlayerStep,
	Step.TUTORIAL: %TutorialStep,
}
@onready var _player_list: ItemList = %PlayerList
@onready var _player_label: Label = %PlayerLabel
@onready var _choose_button: Button = %ChooseButton
@onready var _tutorial_button: Button = %TutorialButton
@onready var _later_button: Button = %LaterButton


## Whether the questions are still to be answered.
static func is_due() -> bool:
	return not PlayerConfig.get_config(AppSettings.GAME_SECTION, DONE_KEY, false)


func _ready() -> void:
	for i in languages.get_child_count():
		var button: Button = languages.get_child(i)
		button.pressed.connect(_on_language_pressed.bind(UiSettings.LANGUAGES[i]))
	_players = GlobalGameData.get_players()
	for player in _players:
		_player_list.add_item(player.full_name())
	_player_list.select(_players.find(FavoritePlayer.get_player()))
	_player_list.item_selected.connect(_show_player.unbind(1))
	_player_list.item_activated.connect(_choose_player.unbind(1))
	_choose_button.pressed.connect(_choose_player)
	_tutorial_button.pressed.connect(_finish.bind(true))
	_later_button.pressed.connect(_finish.bind(false))
	_show_step(Step.LANGUAGE)


## Back to the question before.
func go_back() -> void:
	_show_step(Step.LANGUAGE if _step != Step.TUTORIAL else Step.PLAYER)


func _show_step(step: Step) -> void:
	_step = step
	for other in _steps:
		_steps[other].visible = other == step
	match step:
		Step.LANGUAGE:
			player_shown.emit(null)
			var language: String = TranslationServer.get_locale().left(2)
			languages.get_child(maxi(UiSettings.LANGUAGES.find(language), 0)).grab_focus()
		Step.PLAYER:
			_player_list.grab_focus()
			_player_list.ensure_current_is_visible()
			_show_player()
		Step.TUTORIAL:
			_tutorial_button.grab_focus()


func _on_language_pressed(language: String) -> void:
	UiSettings.set_language(language)
	_show_step(Step.PLAYER)


func _selected_player() -> PlayerData:
	return _players[_player_list.get_selected_items()[0]]


func _show_player() -> void:
	var player: PlayerData = _selected_player()
	var standing: String = "#%d" % player.rank
	if player.rank == 0:
		standing = tr("Retired") if player.is_retired else tr("Newcomer")
	var hand: String = tr("Left-handed") if player.is_left_handed() else tr("Right-handed")
	_player_label.text = (
		"%s  |  %s  |  %d cm  |  %s" % [standing, tr(player.country), player.height, hand]
	)
	player_shown.emit(player)


func _choose_player() -> void:
	FavoritePlayer.set_player(_selected_player())
	_show_step(Step.TUTORIAL)


func _finish(plays_tutorial: bool) -> void:
	PlayerConfig.set_config(AppSettings.GAME_SECTION, DONE_KEY, true)
	finished.emit(plays_tutorial)
