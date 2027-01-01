extends Control
## Player select menu. Every connected input device is shown in the device lanes (see DeviceLanes):
## moving a device left or right gives it control of that player; a player without a device is AI
## controlled. A device on a side picks that side's character with up and down and confirms with
## its accept button (A / Enter). The start button gets the focus once every human player has
## confirmed. Cancel (B / Esc) on a confirmed device takes the confirmation back; otherwise it
## leaves the menu. The selected players stand beside their stats (see PlayerPreview). In training,
## for a tournament and for a season only player 1 is picked, and a device has to control it.
## The retired players stand under a heading of their own at the end of the lists.

signal selection_confirmed

## What the players are picked for
enum Mode {
	MATCH,
	TRAINING,
	TOURNAMENT,
	SEASON,
}

const PLAYER1_CHART_COLOR := Palette.PLAYER_1
const PLAYER2_CHART_COLOR := Palette.PLAYER_2
const READY_COLOR := Palette.AMBER

## What the players are picked for: a match picks both, the others the player's own.
@export var mode: Mode = Mode.MATCH

var _players: Array[PlayerData] = []
## What the venue button lists: the Grand Slam tournaments, all venues or the training courts
var _venues: Array[Venue] = []
## The user's own player, once one is made (see CreatePlayerWindow)
var _own_player: PlayerData

@onready var player_option_button: OptionButton = %PlayerOptionButton
@onready var opponent_option_button: OptionButton = %OpponentOptionButton
@onready var player_outfit_button: OptionButton = %PlayerOutfitButton
@onready var opponent_outfit_button: OptionButton = %OpponentOutfitButton
@onready var player1_header_label: Label = %Player1HeaderLabel
@onready var player2_header_label: Label = %Player2HeaderLabel
@onready var player1_control_label: Label = %Player1ControlLabel
@onready var player2_control_label: Label = %Player2ControlLabel
@onready var selected_player_label: Label = %SelectedPlayerLabel
@onready var selected_opponent_label: Label = %SelectedOpponentLabel
@onready var device_lanes: DeviceLanes = %DeviceLanes
@onready var player_preview: PlayerPreview = %PlayerPreview
@onready var opponent_preview: PlayerPreview = %OpponentPreview
@onready var stats_chart: Chart = %StatsChart
@onready var start_button: Button = %StartButton
@onready var night_session_button: CheckButton = %NightSessionButton
@onready var venue_row: Control = %VenueRow
@onready var venue_label: Label = %VenueLabel
@onready var venue_button: OptionButton = %VenueButton
@onready var venue_play_label: Label = %VenuePlayLabel
@onready var difficulty_row: Control = %DifficultyRow
@onready var difficulty_button: OptionButton = %DifficultyButton
@onready var create_player_button: Button = %CreatePlayerButton
@onready var create_player_window: CreatePlayerWindow = %CreatePlayerWindow
@onready var tournament_logo: TextureRect = %TournamentLogo
@onready var title_label: Label = %TitleLabel
@onready var devices_hint_label: Label = %DevicesHintLabel
@onready var opponent_select_column: Control = %OpponentSelectColumn
@onready var _us_open_logo: Texture2D = tournament_logo.texture


func _ready() -> void:
	if _picks_one_player():
		_apply_one_player_layout()
	# A tournament plays its rounds by day and by night in turn.
	night_session_button.visible = mode == Mode.MATCH
	night_session_button.button_pressed = GlobalGameData.night_session
	venue_row.visible = mode != Mode.SEASON
	create_player_button.visible = mode == Mode.SEASON
	create_player_button.pressed.connect(_on_create_player_pressed)
	create_player_window.created.connect(_on_player_created)
	create_player_window.closed.connect(_on_create_player_closed)
	_populate_venues()
	_players = GlobalGameData.get_players()
	_populate_option_buttons()
	_populate_difficulties()
	device_lanes.changed.connect(_refresh_control_labels)
	device_lanes.character_step_requested.connect(_cycle_character)
	player_option_button.item_selected.connect(_on_player_selected.unbind(1))
	opponent_option_button.item_selected.connect(_on_opponent_selected.unbind(1))
	player_outfit_button.item_selected.connect(_on_outfit_selected.bind(player_option_button))
	opponent_outfit_button.item_selected.connect(_on_outfit_selected.bind(opponent_option_button))
	night_session_button.toggled.connect(_refresh_previews.unbind(1))
	venue_button.item_selected.connect(_refresh_previews.unbind(1))
	for button: OptionButton in [
		player_option_button, opponent_option_button, player_outfit_button, opponent_outfit_button
	]:
		button.get_popup().popup_hide.connect(_update_start_focus)
	_refresh_view()
	_refresh_control_labels()


func _input(event: InputEvent) -> void:
	if create_player_window.visible:
		return
	if event.is_action("ui_cancel") and device_lanes.handle_cancel(event):
		get_viewport().set_input_as_handled()
		return
	# Until everybody confirmed nothing has the focus; keep accept presses from reaching other
	# menus.
	if event.is_action("ui_accept") and get_viewport().gui_get_focus_owner() == null:
		get_viewport().set_input_as_handled()


func _populate_option_buttons() -> void:
	for button: OptionButton in [player_option_button, opponent_option_button]:
		button.clear()
		for retired: bool in [false, true]:
			if retired:
				button.add_separator(tr("Retired"))
			for i in _players.size():
				if _players[i].is_retired == retired:
					button.add_item(_players[i].full_name(), i)
	# The user's own player stands first and goes before the favorite.
	var favorite: int = 0 if _own_player else _players.find(FavoritePlayer.get_player())
	_select_player(player_option_button, favorite)
	_select_player(opponent_option_button, 1 if favorite == 0 else 0)


## Selects player `index` (of _players) in `button`: the heading is an item of the list, too, so the
## items are found by their id.
func _select_player(button: OptionButton, index: int) -> void:
	button.select(button.get_item_index(index))


## Where the match is played, or which tournament: each with its surface.
func _populate_venues() -> void:
	venue_button.clear()
	match mode:
		Mode.MATCH:
			_venues = Venue.for_matches()
		Mode.TRAINING:
			_venues.assign(Venue.PRACTICE_PATHS.keys().map(Venue.practice))
		_:
			_venues = Venue.all()
	for venue in _venues:
		var surface_name: String = tr(venue.court_surface().display_name)
		var item: String = "%s  (%s)" % [tr(venue.display_name), surface_name]
		venue_button.add_item(surface_name if mode == Mode.TRAINING else item)
	venue_button.select(maxi(_venues.find(GlobalGameData.match_venue), 0))
	venue_button.item_selected.connect(_refresh_venue.unbind(1))
	_refresh_venue()


func _selected_venue() -> Venue:
	return _venues[venue_button.selected]


## Shows the logo of the tournament picked: the US Open's, or the emblem on the boards of the
## others. The space for it stays without one, as the title is centered beside it.
func _refresh_venue() -> void:
	var venue: Venue = _selected_venue()
	if venue.is_us_open():
		tournament_logo.texture = _us_open_logo
	else:
		tournament_logo.texture = UsOpenLogos.emblem(venue.boards())
	tournament_logo.modulate.a = 0.0 if mode == Mode.SEASON else 1.0
	venue_play_label.visible = mode in [Mode.MATCH, Mode.TOURNAMENT]
	venue_play_label.text = venue.play_text()
	if mode == Mode.TOURNAMENT:
		title_label.text = tr(venue.display_name)
		start_button.text = tr("Start %s") % tr(venue.display_name)


## How good the CPU is, for a match against it. The setting is the one in the options.
func _populate_difficulties() -> void:
	difficulty_button.clear()
	for difficulty in GameplaySettings.DIFFICULTY_NAMES:
		difficulty_button.add_item(GameplaySettings.DIFFICULTY_NAMES[difficulty], difficulty)
	difficulty_button.select(difficulty_button.get_item_index(GameplaySettings.get_difficulty()))
	difficulty_button.item_selected.connect(
		func(index: int) -> void:
			GameplaySettings.set_difficulty(difficulty_button.get_item_id(index))
	)


func _picks_one_player() -> bool:
	return mode != Mode.MATCH


## Training, tournament and season: only the player's side, and its device lane.
func _apply_one_player_layout() -> void:
	match mode:
		Mode.TRAINING:
			title_label.text = tr("Training")
			venue_label.text = tr("Court")
			start_button.text = tr("Start Training")
		Mode.SEASON:
			title_label.text = tr("Career")
			start_button.text = tr("Start Career")
	devices_hint_label.text = tr(
		"Move a controller left to play with it, then confirm with A / Enter"
	)
	device_lanes.one_player = true
	opponent_select_column.hide()
	opponent_preview.hide()


## Device lanes
##################


func _refresh_control_labels() -> void:
	_refresh_control_label(player1_control_label, DeviceLanes.Lane.PLAYER1)
	_refresh_control_label(player2_control_label, DeviceLanes.Lane.PLAYER2)
	difficulty_row.visible = _plays_against_cpu()
	_update_start_focus()


## Whether a human player plays against the CPU: only then the difficulty counts.
func _plays_against_cpu() -> bool:
	if mode != Mode.MATCH:
		return mode in [Mode.TOURNAMENT, Mode.SEASON]
	return (
		(device_lanes.get_lane_device_id(DeviceLanes.Lane.PLAYER1) == InputDevice.NO_DEVICE_ID)
		!= (device_lanes.get_lane_device_id(DeviceLanes.Lane.PLAYER2) == InputDevice.NO_DEVICE_ID)
	)


func _refresh_control_label(label: Label, lane: DeviceLanes.Lane) -> void:
	label.text = _control_text(lane)
	if device_lanes.is_lane_confirmed(lane):
		label.add_theme_color_override("font_color", READY_COLOR)
	else:
		label.remove_theme_color_override("font_color")


func _control_text(lane: DeviceLanes.Lane) -> String:
	var device_name: String = device_lanes.get_lane_device_name(lane)
	if device_name.is_empty():
		return tr("CPU")
	if device_lanes.is_lane_confirmed(lane):
		return tr("%s - READY") % device_name
	return tr("%s - press A / Enter to confirm") % device_name


## Focuses the start button once every human player confirmed (right away without humans). A
## training, a tournament or a season can only start once a device controls the player.
func _update_start_focus() -> void:
	start_button.disabled = (
		_picks_one_player()
		and device_lanes.get_lane_device_id(DeviceLanes.Lane.PLAYER1) == InputDevice.NO_DEVICE_ID
	)
	if start_button.disabled or not device_lanes.are_sides_confirmed():
		start_button.release_focus()
		return
	start_button.grab_focus()


## Character selection
########################


## Cycles the character of the side `lane`.
func _cycle_character(lane: DeviceLanes.Lane, step: int) -> void:
	match lane:
		DeviceLanes.Lane.PLAYER1:
			_select_character(player_option_button, opponent_option_button, step)
			_on_player_selected()
		DeviceLanes.Lane.PLAYER2:
			_select_character(opponent_option_button, player_option_button, step)
			_on_opponent_selected()


## Selects the next character in `step` direction that the other side has not picked.
func _select_character(button: OptionButton, other_button: OptionButton, step: int) -> void:
	var index: int = posmod(button.get_selected_id() + step, _players.size())
	if index == other_button.get_selected_id():
		index = posmod(index + step, _players.size())
	_select_player(button, index)


func _on_player_selected() -> void:
	_keep_apart(player_option_button, opponent_option_button)


func _on_opponent_selected() -> void:
	_keep_apart(opponent_option_button, player_option_button)


## Gives `other_button` the next player if it has the one just picked in `button`.
func _keep_apart(button: OptionButton, other_button: OptionButton) -> void:
	var index: int = button.get_selected_id()
	if index == other_button.get_selected_id():
		_select_player(other_button, (index + 1) % _players.size())
	_refresh_view()


func _refresh_view() -> void:
	var player := _players[player_option_button.get_selected_id()]
	var opponent := _players[opponent_option_button.get_selected_id()]

	selected_player_label.text = _player_summary(player)
	selected_opponent_label.text = _player_summary(opponent)
	_populate_outfits(player_outfit_button, player)
	_populate_outfits(opponent_outfit_button, opponent)
	_refresh_previews()
	_plot_stats(player, opponent)


func _refresh_previews() -> void:
	_refresh_preview(player_preview, player_option_button)
	if not _picks_one_player():
		_refresh_preview(opponent_preview, opponent_option_button)


## Shows the player picked in `button` as dressed for the match.
func _refresh_preview(preview: PlayerPreview, button: OptionButton) -> void:
	var player: PlayerData = _players[button.get_selected_id()]
	var is_night: bool = mode == Mode.MATCH and night_session_button.button_pressed
	preview.show_player(player, Outfits.worn_by(player, _selected_venue(), is_night))


## Lists the outfits of `player` in `button`; a player with a single one has none to pick.
func _populate_outfits(button: OptionButton, player: PlayerData) -> void:
	var kits: Array[KitDesign] = player.appearance.kits()
	button.visible = kits.size() > 1
	button.clear()
	button.add_item(tr("Outfit: Automatic"))
	for kit in kits:
		button.add_item(tr("Outfit: %s") % tr(kit.display_name))
	button.select(Outfits.get_pick(player) + 1)


## The first item is the automatic pick (see Outfits).
func _on_outfit_selected(item: int, player_button: OptionButton) -> void:
	Outfits.set_pick(_players[player_button.get_selected_id()], item - 1)
	_refresh_previews()


func _player_summary(player_data: PlayerData) -> String:
	return (
		"%s  %s\n%s  |  %s cm  |  %s"
		% [
			_standing(player_data),
			player_data.full_name(),
			tr(player_data.country),
			str(player_data.height),
			tr("Left-handed") if player_data.hand == "L" else tr("Right-handed"),
		]
	)


func _standing(player_data: PlayerData) -> String:
	if player_data.is_retired:
		return tr("Retired")
	return "#%d" % player_data.rank if player_data.rank > 0 else tr("Newcomer")


## The controllers steer the window while it is open.
func _on_create_player_pressed() -> void:
	device_lanes.process_mode = Node.PROCESS_MODE_DISABLED
	create_player_window.open(GlobalGameData.get_players())


func _on_create_player_closed() -> void:
	device_lanes.process_mode = Node.PROCESS_MODE_INHERIT
	_update_start_focus()


## Puts the user's own player first in the list, in place of one made before.
func _on_player_created(player: PlayerData) -> void:
	_players.erase(_own_player)
	_own_player = player
	_players.push_front(player)
	_populate_option_buttons()
	_refresh_view()


## Stats chart
################


func _plot_stats(player_data: PlayerData, opponent_data: PlayerData) -> void:
	var x_values: Array = [
		tr("Serve"),
		tr("Serve Acc"),
		tr("Forehand"),
		tr("Backhand"),
		tr("Speed"),
		tr("Agility"),
		tr("Stamina"),
		tr("Focus")
	]
	var player_values: Array = _extract_chart_stats(player_data.stats)
	var opponent_values: Array = _extract_chart_stats(opponent_data.stats)

	var range_min: float = player_values.min() - 10.0
	var range_max: float = minf(player_values.max() + 10.0, 100.0)
	if range_max <= range_min:
		range_max = range_min + 1.0

	var player_function := Function.new(
		x_values,
		player_values,
		"player1",
		_radar_style(PLAYER1_CHART_COLOR, Function.Marker.CIRCLE, range_min, range_max)
	)
	var opponent_function := Function.new(
		x_values,
		opponent_values,
		"player2",
		_radar_style(PLAYER2_CHART_COLOR, Function.Marker.CROSS, range_min, range_max)
	)

	var chart_properties := ChartProperties.new()
	chart_properties.title = ""
	chart_properties.show_legend = false
	chart_properties.show_x_label = false
	chart_properties.show_y_label = false
	chart_properties.draw_vertical_grid = false
	chart_properties.draw_horizontal_grid = false
	chart_properties.draw_ticks = false
	chart_properties.draw_grid_box = false
	chart_properties.draw_bounding_box = false
	chart_properties.interactive = true
	chart_properties.draw_frame = false
	chart_properties.draw_background = false
	chart_properties.colors.frame = Color(0.0, 0.0, 0.0, 0.0)
	chart_properties.colors.background = Color(0.0, 0.0, 0.0, 0.0)

	var functions: Array[Function] = [player_function]
	if not _picks_one_player():
		functions.append(opponent_function)
	stats_chart.plot(functions, chart_properties)


func _radar_style(
	color: Color, marker: Function.Marker, range_min: float, range_max: float
) -> Dictionary:
	return {
		color = color,
		marker = marker,
		type = Function.Type.RADAR,
		radar_fill_alpha = 0.20,
		radar_grid_levels = 5,
		radar_grid_color = Color(Palette.CREAM, 0.35),
		radar_axis_color = Color(Palette.CREAM, 0.35),
		radar_label_color = Palette.CREAM,
		radar_scale_label_color = Palette.CREAM,
		radar_show_scale_labels = true,
		radar_min_value = range_min,
		radar_max_value = range_max,
		line_width = 2.0
	}


func _extract_chart_stats(stats: PlayerStatsProfile) -> Array:
	return [
		stats.serve_power,
		stats.serve_accuracy,
		stats.forehand,
		stats.backhand,
		stats.top_speed,
		stats.agility,
		stats.stamina,
		stats.focus,
	]


func _on_start_button_pressed() -> void:
	var player: PlayerData = _players[player_option_button.get_selected_id()]
	match mode:
		Mode.MATCH:
			GlobalGameData.set_match_players(
				player, _players[opponent_option_button.get_selected_id()]
			)
			GlobalGameData.night_session = night_session_button.button_pressed
			GlobalGameData.set_match_venue(_selected_venue())
		Mode.TRAINING:
			GlobalGameData.set_training(player, null, _selected_venue().surface)
		Mode.TOURNAMENT:
			GlobalGameData.start_tournament(player, TournamentInfo.grand_slam(_selected_venue()))
		Mode.SEASON:
			GlobalGameData.start_season(player)
	GlobalGameData.set_match_input_devices(
		device_lanes.get_lane_device_id(DeviceLanes.Lane.PLAYER1),
		device_lanes.get_lane_device_id(DeviceLanes.Lane.PLAYER2)
	)
	selection_confirmed.emit()
