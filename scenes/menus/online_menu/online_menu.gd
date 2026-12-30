## Lobby of an online match against a friend (see OnlinePlay). First the player hosts a match or
## joins one with the friend's code. Then both pick their player and what they play with, and the
## host where, when and how long to play. The guest says when it is ready, and the host starts.
class_name OnlineMenu
extends Control

## The match begins; GlobalGameData is set up for it.
signal match_started

const ROUTER_CLOSED: String = (
	"Your router does not let your friend in by itself. Let your friend host, or forward the UDP"
	+ " port %d to this computer and tell your friend your IP address."
)

var _players: Array[PlayerData] = []
var _venues: Array[Venue] = []

@onready var _connect_page: Control = %ConnectPage
@onready var _host_button: Button = %HostButton
@onready var _code_edit: LineEdit = %CodeEdit
@onready var _join_button: Button = %JoinButton
@onready var _connect_status_label: Label = %ConnectStatusLabel
@onready var _back_button: Button = %BackButton
@onready var _lobby_page: Control = %LobbyPage
@onready var _codes_card: Control = %CodesCard
@onready var _internet_code_row: Control = %InternetCodeRow
@onready var _internet_code_label: Label = %InternetCodeLabel
@onready var _internet_code_copy_button: Button = %InternetCodeCopyButton
@onready var _router_label: Label = %RouterLabel
@onready var _network_code_row: Control = %NetworkCodeRow
@onready var _network_code_label: Label = %NetworkCodeLabel
@onready var _network_code_copy_button: Button = %NetworkCodeCopyButton
@onready var _character_button: OptionButton = %CharacterButton
@onready var _own_preview: PlayerPreview = %OwnPreview
@onready var _venue_button: OptionButton = %VenueButton
@onready var _venue_play_label: Label = %VenuePlayLabel
@onready var _sets_button: OptionButton = %SetsButton
@onready var _night_session_button: CheckButton = %NightSessionButton
@onready var _device_button: OptionButton = %DeviceButton
@onready var _opponent_label: Label = %OpponentLabel
@onready var _opponent_preview: PlayerPreview = %OpponentPreview
@onready var _status_label: Label = %StatusLabel
@onready var _start_button: Button = %StartButton
@onready var _ready_button: Button = %ReadyButton
@onready var _leave_button: Button = %LeaveButton


func _ready() -> void:
	_populate_characters()
	_populate_match_options()
	_populate_devices()
	Input.joy_connection_changed.connect(_populate_devices.unbind(2))
	_connect_buttons()
	OnlinePlay.lobby_changed.connect(_refresh)
	OnlinePlay.connection_lost.connect(_on_connection_lost)
	OnlinePlay.match_started.connect(_on_match_started)
	_show_connect_page("")


## Closing the menu leaves the lobby, but not the match that begins.
func _exit_tree() -> void:
	if not OnlinePlay.is_playing():
		OnlinePlay.leave()


func _connect_buttons() -> void:
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_code_edit.text_submitted.connect(_on_join_pressed.unbind(1))
	_back_button.pressed.connect(queue_free)
	_leave_button.pressed.connect(_on_leave_pressed)
	_start_button.pressed.connect(OnlinePlay.start_match)
	_ready_button.toggled.connect(OnlinePlay.set_guest_ready)
	_character_button.item_selected.connect(_share_character.unbind(1))
	_venue_button.item_selected.connect(_share_match.unbind(1))
	_sets_button.item_selected.connect(_share_match.unbind(1))
	_night_session_button.pressed.connect(_share_match)
	_internet_code_copy_button.pressed.connect(
		func() -> void: DisplayServer.clipboard_set(OnlinePlay.internet_code)
	)
	_network_code_copy_button.pressed.connect(
		func() -> void: DisplayServer.clipboard_set(OnlinePlay.network_code)
	)


func _populate_characters() -> void:
	_players = GlobalGameData.get_players()
	for retired: bool in [false, true]:
		if retired:
			_character_button.add_separator(tr("Retired"))
		for i in _players.size():
			if _players[i].is_retired == retired:
				_character_button.add_item(_players[i].full_name(), i)


func _populate_match_options() -> void:
	_venues = Venue.for_matches()
	for venue in _venues:
		_venue_button.add_item(
			"%s  (%s)" % [tr(venue.display_name), tr(venue.court_surface().display_name)]
		)
	for sets in OnlinePlay.SET_COUNTS:
		_sets_button.add_item(tr("Best of %d") % sets if sets > 1 else tr("One set"), sets)


## A gamepad is what most play with, if there is one.
func _populate_devices() -> void:
	_device_button.clear()
	for device_id in InputDevice.get_connected_device_ids():
		_device_button.add_item(InputDevice.create(device_id).get_display_name())
		_device_button.set_item_metadata(-1, device_id)
	_device_button.select(_device_button.item_count - 1)


func _show_connect_page(status: String) -> void:
	_lobby_page.hide()
	_connect_page.show()
	_connect_status_label.text = status
	_set_connecting(false)
	_host_button.grab_focus()


func _set_connecting(is_connecting: bool) -> void:
	_host_button.disabled = is_connecting
	_join_button.disabled = is_connecting
	_code_edit.editable = not is_connecting


func _open_lobby() -> void:
	_connect_page.hide()
	_lobby_page.show()
	var is_host: bool = OnlinePlay.is_host()
	for button: BaseButton in [_venue_button, _sets_button, _night_session_button]:
		button.disabled = not is_host
	_start_button.visible = is_host
	_ready_button.visible = not is_host
	_ready_button.set_pressed_no_signal(false)
	# The first of the list for the host, the next for the guest
	_character_button.select(_character_button.get_item_index(OnlinePlay.local_team))
	_share_character()
	if is_host:
		_share_match()
	(_character_button if is_host else _ready_button).grab_focus()


## Shows what OnlinePlay knows of the lobby.
func _refresh() -> void:
	match OnlinePlay.phase:
		OnlinePlay.Phase.CONNECTING:
			_set_connecting(true)
			_connect_status_label.text = tr("Connecting...")
			return
		OnlinePlay.Phase.OFFLINE, OnlinePlay.Phase.PLAYING:
			return
	if not _lobby_page.visible:
		_open_lobby()
	_refresh_codes()
	_refresh_match()
	_refresh_opponent()
	_status_label.text = _status()
	_start_button.disabled = not OnlinePlay.can_start()


func _refresh_codes() -> void:
	_codes_card.visible = OnlinePlay.phase == OnlinePlay.Phase.HOSTING
	_internet_code_row.visible = not OnlinePlay.internet_code.is_empty()
	_internet_code_label.text = OnlinePlay.internet_code
	_network_code_row.visible = not OnlinePlay.network_code.is_empty()
	_network_code_label.text = OnlinePlay.network_code
	_router_label.visible = OnlinePlay.internet_code.is_empty()
	if OnlinePlay.is_asking_router:
		_router_label.text = tr("Asking your router to let your friend in...")
	else:
		_router_label.text = (tr(ROUTER_CLOSED) % OnlinePlay.PORT)


func _refresh_match() -> void:
	var venue: Venue = _venues[OnlinePlay.venue_index]
	_venue_button.select(OnlinePlay.venue_index)
	_venue_play_label.text = venue.play_text()
	_sets_button.select(_sets_button.get_item_index(OnlinePlay.best_of_sets))
	_night_session_button.set_pressed_no_signal(OnlinePlay.is_night)


func _refresh_opponent() -> void:
	var opponent: PlayerData = OnlinePlay.find_character(OnlinePlay.opponent_character)
	_opponent_label.text = opponent.full_name() if opponent else ""
	# Hidden it would give its place away.
	_opponent_preview.modulate.a = 1.0 if opponent else 0.0
	if opponent:
		_opponent_preview.show_player(opponent)


func _status() -> String:
	if OnlinePlay.phase == OnlinePlay.Phase.HOSTING:
		return tr("Waiting for your friend to join...")
	if not OnlinePlay.are_characters_different():
		return tr("Pick different players.")
	if OnlinePlay.is_host():
		if OnlinePlay.is_guest_ready:
			return tr("Your friend is ready.")
		return tr("Your friend is not ready yet.")
	if OnlinePlay.is_guest_ready:
		return tr("Your friend starts the match.")
	return tr("Press Ready when you want to play.")


func _share_character() -> void:
	var player: PlayerData = _players[_character_button.get_selected_id()]
	_own_preview.show_player(player)
	OnlinePlay.pick_character(OnlinePlay.character_of(player))
	_status_label.text = _status()
	_start_button.disabled = not OnlinePlay.can_start()


func _share_match() -> void:
	OnlinePlay.pick_match(
		_venue_button.selected, _night_session_button.button_pressed, _sets_button.get_selected_id()
	)
	_refresh_match()


func _on_host_pressed() -> void:
	if not OnlinePlay.host():
		_connect_status_label.text = tr("The match cannot be hosted on this computer.")


func _on_join_pressed() -> void:
	if not OnlinePlay.join(_code_edit.text):
		_connect_status_label.text = tr("This code is not complete or has a typing mistake.")


func _on_leave_pressed() -> void:
	OnlinePlay.leave()
	_show_connect_page("")


func _on_connection_lost(reason: String) -> void:
	_show_connect_page(reason)


func _on_match_started() -> void:
	var device_id: int = _device_button.get_selected_metadata()
	if OnlinePlay.is_host():
		GlobalGameData.set_match_input_devices(device_id, InputDevice.NO_DEVICE_ID)
	else:
		GlobalGameData.set_match_input_devices(InputDevice.NO_DEVICE_ID, device_id)
	match_started.emit()
