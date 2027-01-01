extends MainMenu
## Main menu extension: animates the title and menu fading in (the player can skip it with
## any input), starts the music, asks what is to be known at the first start (see FirstStartMenu),
## continues a saved match, starts the tutorial, opens the player select before a new match and the
## modes menu, whose entries (training, season, tournament, saved ones) open their own player select
## or continue. Debug builds also have the debug tools (see DebugToolsMenu).

## Player select opened by 'New Game'; confirming it starts the match.
@export var player_select_packed_scene: PackedScene
## Plays the music (a random song per game launch) and keeps running across scenes.
@export var music_director_scene: PackedScene
## Modes menu opened by the 'Modes' button.
@export var modes_packed_scene: PackedScene
## Lobby for a match against a friend at another computer, opened by the 'Play Online' button
@export var online_packed_scene: PackedScene
## The player's mods, opened by the 'Mods' button
@export var mods_packed_scene: PackedScene
## Questions asked when the game is started for the first time
@export var first_start_packed_scene: PackedScene
## The developer's tools, opened by the 'Debug' button, which only debug builds show
@export var debug_tools_packed_scene: PackedScene
## The tutorial, started by the 'How to Play' button
@export_file("*.tscn") var tutorial_scene_path: String
## Player select opened by the modes menu's 'Training'; confirming it starts the training.
@export var training_select_packed_scene: PackedScene
@export_file("*.tscn") var training_scene_path: String
## Player select opened by the modes menu's 'Grand Slam Tournament'; confirming it starts a new
## tournament.
@export var tournament_select_packed_scene: PackedScene
## The tournament's draw, opened when a tournament starts or continues
@export_file("*.tscn") var tournament_scene_path: String

## Player select opened by the modes menu's 'New Season'; confirming it starts the season.
@export var season_select_packed_scene: PackedScene
## The season's calendar and ranking, opened when a season starts or continues
@export_file("*.tscn") var season_scene_path: String

var animation_state_machine: AnimationNodeStateMachinePlayback
## The saved tournament, null if there is none
var _saved_tournament: Tournament
## The saved season, null if there is none
var _saved_season: Season
## The saved match outside a tournament, null if there is none
var _saved_match: SavedMatch
## Whether the modes menu opens again when the sub menu opened from it closes
var _return_to_modes: bool = false
## Releasing ui_cancel closes the open sub menu only after its press reached the main menu: the
## press that closes an open dropdown list does not.
var _cancel_press := UiCancelPress.new()

@onready var _background: MenuBackground = $MenuBackground


func _ready() -> void:
	super._ready()
	%DebugButton.visible = OS.is_debug_build()
	_background.follow_entries(menu_buttons_box_container)
	_start_music_once()
	animation_state_machine = $MenuAnimationTree.get("parameters/playback")
	_saved_tournament = Tournament.load_saved()
	_saved_season = Season.load_saved()
	_saved_match = SavedMatch.load_saved(SavedMatch.Slot.MATCH)
	_show_saved_match()
	OnlineUpdates.new_version_found.connect(_show_new_version)
	OnlineUpdates.start()
	_show_new_version()
	if FirstStartMenu.is_due():
		_open_first_start()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show_saved_match()
		_show_new_version()


func _show_saved_match() -> void:
	var continue_button: Button = %ContinueMatchButton
	var file: String = SavedMatch.FILE_NAMES[SavedMatch.Slot.MATCH]
	var missing_mods: PackedStringArray = SaveFiles.missing_mods(file)
	continue_button.visible = _saved_match != null or not missing_mods.is_empty()
	continue_button.disabled = _saved_match == null
	if _saved_match:
		continue_button.text = tr("Continue Match (%s)") % _saved_match.score_text()
	elif missing_mods:
		continue_button.text = tr("Continue Match")
		continue_button.tooltip_text = tr("Needs these mods: %s") % ", ".join(missing_mods)


func _show_new_version() -> void:
	var update_button: Button = %UpdateButton
	update_button.visible = not OnlineUpdates.new_version.is_empty()
	update_button.text = tr("Get Version %s") % OnlineUpdates.new_version


func _input(event: InputEvent) -> void:
	if _cancel_press.is_unpaired_release(event):
		return
	if sub_menu is FirstStartMenu:
		if event.is_action_released("ui_cancel"):
			(sub_menu as FirstStartMenu).go_back()
		return
	if _is_in_intro() and _event_skips_intro(event):
		intro_done()
		return
	super._input(event)


func new_game() -> void:
	_open_sub_menu(player_select_packed_scene).selection_confirmed.connect(load_game_scene)


func intro_done() -> void:
	animation_state_machine.travel("OpenMainMenu")


func _is_in_intro() -> bool:
	return animation_state_machine.get_current_node() == "Intro"


func _event_skips_intro(event: InputEvent) -> bool:
	return (
		event.is_action_released("ui_accept")
		or event.is_action_released("ui_select")
		or event.is_action_released("ui_cancel")
	)


func _open_sub_menu(menu: PackedScene) -> Node:
	animation_state_machine.travel("OpenSubMenu")
	_background.show_stage(
		menu in [modes_packed_scene, first_start_packed_scene, debug_tools_packed_scene]
	)
	return super._open_sub_menu(menu)


func _close_sub_menu() -> void:
	# The closing sub menu must not close the menu opened in its place when it leaves the tree.
	if sub_menu:
		# One-shot connections are already gone once their signal was emitted.
		for closing_signal: Signal in [sub_menu.hidden, sub_menu.tree_exiting]:
			if closing_signal.is_connected(_close_sub_menu):
				closing_signal.disconnect(_close_sub_menu)
	super._close_sub_menu()
	_background.show_stage(true)
	animation_state_machine.travel("OpenMainMenu")
	if _return_to_modes:
		_return_to_modes = false
		_open_modes_menu()


## Starts the music director the first time the main menu opens; afterwards (e.g. back from a
## match) resumes the music.
func _start_music_once() -> void:
	if get_tree().has_group(MusicDirector.GROUP):
		get_tree().call_group(MusicDirector.GROUP, &"resume")
		return
	get_tree().root.add_child.call_deferred(music_director_scene.instantiate())


func _on_continue_match_button_pressed() -> void:
	GlobalGameData.continue_match(_saved_match)
	load_game_scene()


func _on_update_button_pressed() -> void:
	OnlineUpdates.open_download_page()


func _on_how_to_play_button_pressed() -> void:
	_start_tutorial()


func _on_online_button_pressed() -> void:
	_open_sub_menu(online_packed_scene).match_started.connect(load_game_scene)


func _on_mods_button_pressed() -> void:
	_open_sub_menu(mods_packed_scene)


func _on_modes_button_pressed() -> void:
	_open_modes_menu()


func _on_debug_button_pressed() -> void:
	var debug_tools: DebugToolsMenu = _open_sub_menu(debug_tools_packed_scene)
	_background.follow_entries(debug_tools.entries)


func _open_modes_menu() -> void:
	var modes: ModesMenu = _open_sub_menu(modes_packed_scene)
	_background.follow_entries(modes.entries)
	modes.setup(_saved_season != null, _saved_tournament)
	modes.season_requested.connect(_open_from_modes.bind(_start_season_select))
	modes.continue_season_requested.connect(_continue_season)
	modes.tournament_requested.connect(_open_from_modes.bind(_start_tournament_select))
	modes.training_requested.connect(_open_from_modes.bind(_start_training_select))
	modes.continue_tournament_requested.connect(_continue_tournament)


## Replaces the modes menu by the menu `open` opens; closing that returns to the modes menu.
func _open_from_modes(open: Callable) -> void:
	_close_sub_menu()
	_return_to_modes = true
	open.call()


func _start_tournament_select() -> void:
	_open_sub_menu(tournament_select_packed_scene).selection_confirmed.connect(
		_load_mode_scene.bind(tournament_scene_path)
	)


func _start_season_select() -> void:
	_open_sub_menu(season_select_packed_scene).selection_confirmed.connect(
		_load_mode_scene.bind(season_scene_path)
	)


func _start_training_select() -> void:
	_open_sub_menu(training_select_packed_scene).selection_confirmed.connect(
		_load_mode_scene.bind(training_scene_path)
	)


func _open_first_start() -> void:
	var menu: FirstStartMenu = _open_sub_menu(first_start_packed_scene)
	_background.follow_entries(menu.languages)
	menu.player_shown.connect(_background.show_player)
	menu.finished.connect(_on_first_start_finished)


func _on_first_start_finished(plays_tutorial: bool) -> void:
	if plays_tutorial:
		_start_tutorial()
		return
	_background.show_player(null)
	_close_sub_menu()


## Starts the tutorial, with the gamepad if there is one; it follows the device used from there on.
func _start_tutorial() -> void:
	GlobalGameData.set_training(FavoritePlayer.get_player())
	GlobalGameData.set_match_input_devices(
		InputDevice.get_connected_device_ids().back(), InputDevice.NO_DEVICE_ID
	)
	SceneLoader.load_scene(tutorial_scene_path)


## Starts the mode picked from the modes menu: the menu closing as the scene changes must not
## open the modes menu again.
func _load_mode_scene(scene_path: String) -> void:
	_return_to_modes = false
	SceneLoader.load_scene(scene_path)


## Continues the saved tournament, played with the first connected device.
func _continue_tournament() -> void:
	GlobalGameData.continue_tournament(_saved_tournament, InputDevice.get_connected_device_ids()[0])
	SceneLoader.load_scene(tournament_scene_path)


## Continues the saved season, played with the first connected device.
func _continue_season() -> void:
	GlobalGameData.continue_season(_saved_season, InputDevice.get_connected_device_ids()[0])
	SceneLoader.load_scene(season_scene_path)
