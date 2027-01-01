## The connection to the opponent of an online match. Two computers play directly with each other,
## without a server in between: one hosts, the other joins with the host's code (see JoinCode). In
## the lobby (see OnlineMenu) both pick their player, the host also where and how long to play. In
## the match (see OnlineLink) the host's player is player 1 and the guest's player 2, on both sides.
## Nothing is sent before the player hosts or joins a match.
extends Node

## Something in the lobby changed: who is there, who is ready, the codes, or what is picked
signal lobby_changed
## The connection could not be made or has ended, for `reason`, a text to show
signal connection_lost(reason: String)
## The host has started the match: GlobalGameData is set up for it.
signal match_started
## The opponent is ready for the next serve.
signal opponent_ready
signal state_received(state: OnlineState)
signal serve_received(hit: OnlineHit)
signal hit_received(hit: OnlineHit)
signal bounce_received(at: Vector3, impact: Vector3, spin: Vector3, clipped_net: bool)

enum Phase {
	OFFLINE,
	## Waiting for somebody to join
	HOSTING,
	## Joining
	CONNECTING,
	## Both are there and pick their players.
	LOBBY,
	PLAYING,
}

## Why a connection could not be made or ended
const NOBODY_ANSWERED: String = "Nobody answered. Check the code and try again."
const OPPONENT_LEFT: String = "Your opponent has left."
const VERSIONS_DIFFER: String = "Your game is version %s, your friend's is version %s."
const MODS_DIFFER: String = "You and your friend need the same mods to play with each other."
## Raised whenever the messages change: only games that send the same ones play with each other.
const PROTOCOL: int = 3
const PORT: int = 24870
## Ports tried from PORT on, if other programs use them
const PORT_COUNT: int = 5
## Seconds after which nobody is expected to answer any more
const JOIN_TIMEOUT: float = 10.0
## Milliseconds without an answer after which the opponent counts as gone, at least and at most:
## while a slow computer loads the match it does not answer.
const SILENCE_LIMIT: Vector2i = Vector2i(15000, 30000)
const SET_COUNTS: Array[int] = [1, 3, 5]
## Channel of the players' states: a late one must not hold up the strokes.
const STATE_CHANNEL: int = 1

var phase: Phase = Phase.OFFLINE
## Which player is the own one: 0 for the host, 1 for the guest
var local_team: int = 0
## Codes the friend joins with: over the internet ("" while the router has not answered or if it
## does not let anybody in) and in the same network ("" without a network)
var internet_code: String = ""
var network_code: String = ""
var is_asking_router: bool = false
## Files (without extension) of the players picked, "" while not known
var own_character: String = ""
var opponent_character: String = ""
## Whether the guest is ready to play
var is_guest_ready: bool = false
## What the host picked: the index in Venue.for_matches(), day or night, and the sets
var venue_index: int = 0
var is_night: bool = false
var best_of_sets: int = 1
## The weather of the match, and the gusts in it, the same for both
var conditions: MatchConditions
var gusts := RandomNumberGenerator.new()
## Whether a menu is open over the match: the match goes on, but its keys do not move the player.
var is_menu_open: bool = false

var _opponent_id: int = 0
var _peer: ENetMultiplayerPeer
var _router := RouterPort.new()
var _join_timer := Timer.new()
## How often this player and the opponent were ready to serve (see meet_opponent)
var _ready_count: int = 0
var _opponent_ready_count: int = 0


func _ready() -> void:
	# The match goes on while the opponent's computer is loading or a menu is open.
	process_mode = PROCESS_MODE_ALWAYS
	add_child(_router)
	_router.answered.connect(_on_router_answered)
	_join_timer.one_shot = true
	_join_timer.timeout.connect(_fail.bind(NOBODY_ANSWERED))
	add_child(_join_timer)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connection_failed.connect(_fail.bind(NOBODY_ANSWERED))


func _exit_tree() -> void:
	leave()


## Lobby
##########


## Waits for a friend to join. Returns whether that works.
func host() -> bool:
	leave()
	for port in range(PORT, PORT + PORT_COUNT):
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(port, 1) != OK:
			continue
		_peer = peer
		multiplayer.multiplayer_peer = peer
		local_team = 0
		phase = Phase.HOSTING
		network_code = JoinCode.create(_network_address(), port)
		is_asking_router = true
		_router.open(port)
		lobby_changed.emit()
		return true
	return false


## Joins the match with the code or address `text`. Returns whether it is one.
func join(text: String) -> bool:
	leave()
	var code: JoinCode = JoinCode.parse(text, PORT)
	if not code:
		return false
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_client(code.host, code.port) != OK:
		_peer = null
		return false
	multiplayer.multiplayer_peer = _peer
	local_team = 1
	phase = Phase.CONNECTING
	_join_timer.start(JOIN_TIMEOUT)
	lobby_changed.emit()
	return true


## Ends the match or the lobby; the opponent is told.
func leave() -> void:
	_join_timer.stop()
	if _peer:
		_peer.close()
		_peer = null
		multiplayer.multiplayer_peer = null
	if phase != Phase.OFFLINE:
		_router.close()
	phase = Phase.OFFLINE
	is_asking_router = false
	is_menu_open = false
	internet_code = ""
	network_code = ""
	_forget_opponent()


## Picks the own player: the file it is in, without extension.
func pick_character(character: String) -> void:
	own_character = character
	_share_picks()


func set_guest_ready(is_ready: bool) -> void:
	is_guest_ready = is_ready
	_share_picks()


## Picks where and how long to play, as the host.
func pick_match(new_venue_index: int, at_night: bool, new_best_of_sets: int) -> void:
	venue_index = new_venue_index
	is_night = at_night
	best_of_sets = new_best_of_sets
	_share_picks()


func is_host() -> bool:
	return local_team == 0


func are_characters_different() -> bool:
	return own_character != opponent_character


## Whether the host can start the match.
func can_start() -> bool:
	return phase == Phase.LOBBY and is_host() and is_guest_ready and are_characters_different()


## Starts the match for both, as the host.
func start_match() -> void:
	if not can_start():
		return
	var weather: MatchConditions = MatchConditions.drawn_for(
		Venue.for_matches()[venue_index], is_night
	)
	_begin_match.rpc(
		PackedStringArray([own_character, opponent_character]),
		PackedInt32Array([venue_index, int(is_night), best_of_sets, randi() >> 1]),
		PackedFloat32Array([weather.wind.x, weather.wind.y, weather.temperature, weather.altitude])
	)


## The player in the file `character` (without extension), null if there is none.
static func find_character(character: String) -> PlayerData:
	for player in GlobalGameData.get_players():
		if character_of(player) == character:
			return player
	return null


static func character_of(player: PlayerData) -> String:
	# A mod's player may have the same file name as one of the game.
	if Mods.has_made(player):
		return player.resource_path
	return player.resource_path.get_file().get_basename()


## Match
##########


func is_playing() -> bool:
	return phase == Phase.PLAYING


## Whether the opponent plays the player of team `team_index` on another computer.
func is_remote(team_index: int) -> bool:
	return is_playing() and team_index != local_team


## Returns once the opponent has called this as often: both are ready for the next serve.
func meet_opponent() -> void:
	_ready_count += 1
	_receive_ready.rpc(_ready_count)
	while is_waiting_for_opponent():
		await opponent_ready


func is_waiting_for_opponent() -> bool:
	return _opponent_ready_count < _ready_count


## Seconds a message takes to the opponent and back
func round_trip() -> float:
	if not _peer or _opponent_id == 0:
		return 0.0
	var opponent: ENetPacketPeer = _peer.get_peer(_opponent_id)
	return opponent.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 1000.0 if opponent else 0.0


func send_state(state: OnlineState) -> void:
	if is_playing():
		_receive_state.rpc(state.to_floats())


func send_serve(serve: OnlineHit) -> void:
	if is_playing():
		_receive_serve.rpc(serve.to_floats())


func send_hit(hit: OnlineHit) -> void:
	if is_playing():
		_receive_hit.rpc(hit.to_floats())


func send_bounce(at: Vector3, impact: Vector3, spin: Vector3, clipped_net: bool) -> void:
	if is_playing():
		_receive_bounce.rpc(at, impact, spin, clipped_net)


## Messages: only the opponent sends them, and only what fits is taken.
#########################################################################

## Both introduce themselves; games that do not fit together part again.
@rpc("any_peer", "call_remote", "reliable")
func _greet(protocol: int, version: String, mods: String) -> void:
	if protocol != PROTOCOL or version != GameVersion.current():
		if is_host():
			# The guest leaves by itself, and somebody else can join.
			return
		_fail(tr(VERSIONS_DIFFER) % [GameVersion.current(), version.left(20)])
		return
	if mods != Mods.fingerprint():
		if not is_host():
			_fail(tr(MODS_DIFFER))
		return
	phase = Phase.LOBBY
	_join_timer.stop()
	_share_picks()
	lobby_changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _receive_character(character: String, is_ready: bool) -> void:
	if phase != Phase.LOBBY or not find_character(character):
		return
	opponent_character = character
	if is_host():
		is_guest_ready = is_ready
	lobby_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _receive_match_picks(new_venue_index: int, at_night: bool, new_best_of_sets: int) -> void:
	if phase != Phase.LOBBY or not _is_match_possible(new_venue_index, new_best_of_sets):
		return
	venue_index = new_venue_index
	is_night = at_night
	best_of_sets = new_best_of_sets
	lobby_changed.emit()


## `characters` are the players by team; `picks` the venue, whether it is night, the sets and the
## seed of the gusts; `weather` the wind (x, y), the temperature and the altitude.
@rpc("authority", "call_local", "reliable")
func _begin_match(
	characters: PackedStringArray, picks: PackedInt32Array, weather: PackedFloat32Array
) -> void:
	if phase != Phase.LOBBY or characters.size() != 2 or picks.size() != 4 or weather.size() != 4:
		return
	var players: Array[PlayerData] = [find_character(characters[0]), find_character(characters[1])]
	if null in players or not _is_match_possible(picks[0], picks[2]):
		return
	conditions = MatchConditions.new()
	conditions.wind = Vector2(weather[0], weather[1]).limit_length(MatchConditions.MAX_WIND)
	conditions.temperature = clampf(weather[2], -20.0, 60.0)
	conditions.altitude = clampf(weather[3], 0.0, 5000.0)
	gusts.seed = picks[3]
	_ready_count = 0
	_opponent_ready_count = 0
	phase = Phase.PLAYING
	GlobalGameData.set_match_players(players[0], players[1])
	GlobalGameData.best_of_sets = picks[2]
	GlobalGameData.night_session = picks[1] != 0
	GlobalGameData.set_match_venue(Venue.for_matches()[picks[0]])
	match_started.emit()


@rpc("any_peer", "call_remote", "reliable")
func _receive_ready(count: int) -> void:
	_opponent_ready_count = count
	opponent_ready.emit()


@rpc("any_peer", "call_remote", "unreliable_ordered", STATE_CHANNEL)
func _receive_state(floats: PackedFloat32Array) -> void:
	var state: OnlineState = OnlineState.from_floats(floats)
	if state and is_playing():
		state_received.emit(state)


@rpc("any_peer", "call_remote", "reliable")
func _receive_serve(floats: PackedFloat32Array) -> void:
	var serve: OnlineHit = OnlineHit.from_floats(floats)
	if serve and is_playing():
		serve_received.emit(serve)


@rpc("any_peer", "call_remote", "reliable")
func _receive_hit(floats: PackedFloat32Array) -> void:
	var hit: OnlineHit = OnlineHit.from_floats(floats)
	if hit and is_playing():
		hit_received.emit(hit)


@rpc("any_peer", "call_remote", "reliable")
func _receive_bounce(at: Vector3, impact: Vector3, spin: Vector3, clipped_net: bool) -> void:
	if is_playing() and at.is_finite() and impact.is_finite() and spin.is_finite():
		bounce_received.emit(at, impact, spin.clamp(-Vector3.ONE, Vector3.ONE), clipped_net)


## Connection
###############


func _share_picks() -> void:
	if phase != Phase.LOBBY:
		return
	_receive_character.rpc(own_character, is_guest_ready)
	if is_host():
		_receive_match_picks.rpc(venue_index, is_night, best_of_sets)


func _is_match_possible(new_venue_index: int, new_best_of_sets: int) -> bool:
	return (
		new_venue_index >= 0
		and new_venue_index < Venue.for_matches().size()
		and new_best_of_sets in SET_COUNTS
	)


func _on_peer_connected(id: int) -> void:
	_opponent_id = id
	_peer.get_peer(id).set_timeout(0, SILENCE_LIMIT.x, SILENCE_LIMIT.y)
	_greet.rpc_id(id, PROTOCOL, GameVersion.current(), Mods.fingerprint())


## In the lobby the host goes on waiting for somebody.
func _on_peer_disconnected(_id: int) -> void:
	if phase == Phase.OFFLINE:
		return
	if is_host() and phase != Phase.PLAYING:
		_forget_opponent()
		phase = Phase.HOSTING
		lobby_changed.emit()
		return
	_fail(OPPONENT_LEFT)


func _forget_opponent() -> void:
	_opponent_id = 0
	opponent_character = ""
	is_guest_ready = false


## Ends everything for `reason`. Not at once: the engine may still be handing out messages.
func _fail(reason: String) -> void:
	if phase == Phase.OFFLINE:
		return
	leave.call_deferred()
	connection_lost.emit.call_deferred(tr(reason))


func _on_router_answered(address: String) -> void:
	is_asking_router = false
	if phase == Phase.OFFLINE:
		return
	internet_code = JoinCode.create(address, _peer.host.get_local_port()) if address else ""
	lobby_changed.emit()


## The address of this computer in the own network, "" without one: home networks before others
static func _network_address() -> String:
	for prefix: String in ["192.168.", "10.", "172."]:
		for address in IP.get_local_addresses():
			if address.begins_with(prefix):
				return address
	return ""
