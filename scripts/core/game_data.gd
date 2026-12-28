## Global game data: the available players, the selection for the next match or training (or the
## saved match it continues), and the tournament and the season being played.
extends Node

## The devices controlling the teams changed (see set_match_input_devices)
signal match_input_devices_changed

const CHARACTER_DATA_DIR := "res://scenes/player/resources/data/"
## Sets of a match outside a tournament
const DEFAULT_BEST_OF_SETS: int = 3

## Players of the next match; null until picked in the player select menu
var selected_match_player: PlayerData
var selected_match_opponent: PlayerData
## Player of the next training; null until picked in the training select menu
var selected_training_player: PlayerData
## Drill the training begins with (see DrillRunner); null to pick one there
var training_drill: Drill
## Sets of the next match
var best_of_sets: int = DEFAULT_BEST_OF_SETS
## Whether the next match is played at night, under the floodlights
var night_session: bool = false
## Where the next match outside a tournament is played
var match_venue: Venue = Venue.us_open()
## The tournament being played; null outside a tournament
var tournament: Tournament
## The season the tournament belongs to; null outside a season
var season: Season
## The saved match the next match continues; null for a new match
var resumed_match: SavedMatch
## Input device id per team; InputDevice.NO_DEVICE_ID means the team is AI controlled.
var _match_input_devices: Array[int] = [InputDevice.NO_DEVICE_ID, InputDevice.NO_DEVICE_ID]
## All players, best ranked first, unranked players last
var _players: Array[PlayerData] = []


func _ready() -> void:
	for file_name in ResourceLoader.list_directory(CHARACTER_DATA_DIR):
		if file_name.get_extension() == "tres":
			_players.append(load(CHARACTER_DATA_DIR.path_join(file_name)))
	_players.sort_custom(_ranked_before)


func get_players() -> Array[PlayerData]:
	return _players.duplicate()


## The players with an ATP ranking, best ranked first
func get_ranked_players() -> Array[PlayerData]:
	return _players.filter(func(p: PlayerData) -> bool: return p.rank > 0)


static func _ranked_before(a: PlayerData, b: PlayerData) -> bool:
	if (a.rank > 0) != (b.rank > 0):
		return a.rank > 0
	if a.rank == b.rank:
		return a.last_name < b.last_name
	return a.rank < b.rank


## Sets up a match outside a tournament.
func set_match_players(player: PlayerData, opponent: PlayerData) -> void:
	_leave_tournament()
	resumed_match = null
	best_of_sets = DEFAULT_BEST_OF_SETS
	selected_match_player = player
	selected_match_opponent = opponent


## Starts the tournament `info` with the ranked players, in which the player plays `player`; it
## replaces a saved one (and a saved match of it).
func start_tournament(player: PlayerData, info: TournamentInfo = TournamentInfo.us_open()) -> void:
	season = null
	tournament = Tournament.create(info, get_ranked_players(), player, DEFAULT_BEST_OF_SETS)
	save_tournament()
	SavedMatch.delete_saved(SavedMatch.Slot.TOURNAMENT)


## Starts a new career of `player`; it replaces a saved one (and a saved match of it).
func start_season(player: PlayerData) -> void:
	tournament = null
	season = Season.create(get_ranked_players(), player, DEFAULT_BEST_OF_SETS)
	season.save()
	SavedMatch.delete_saved(SavedMatch.Slot.SEASON)


## Continues the saved `saved_season`, the player playing with `device_id`.
func continue_season(saved_season: Season, device_id: int) -> void:
	season = saved_season
	tournament = season.tournament
	set_match_input_devices(device_id, InputDevice.NO_DEVICE_ID)


## Draws the next tournament of the season.
func start_season_event() -> void:
	season.start_event()
	tournament = season.tournament
	SavedMatch.delete_saved(SavedMatch.Slot.SEASON)
	save_tournament()


## Books the season's tournament once it is over (see Season.finish_event).
func finish_season_event() -> void:
	season.finish_event()
	tournament = null
	season.save()


## Saves the tournament being played, or the season it belongs to.
func save_tournament() -> void:
	if season:
		season.save()
	else:
		tournament.save()


## Where the match being played is saved.
func saved_match_slot() -> SavedMatch.Slot:
	if season:
		return SavedMatch.Slot.SEASON
	return SavedMatch.Slot.TOURNAMENT if tournament else SavedMatch.Slot.MATCH


## The world ranking of `player` (in the season, if one is played), 0 without one.
func rank_of(player: PlayerData) -> int:
	return season.rank_of(player) if season and season.entry_of(player) else player.rank


## How much better (in stat points) `player` plays than usual, see SeasonEntry.
func form_of(player: PlayerData) -> float:
	return tournament.forms.get(player, 0.0) if tournament else 0.0


## Where the match is played.
func venue() -> Venue:
	return tournament.info.venue if tournament else match_venue


## Whether the boards are those of the venue, not the game's own (at the smaller tournaments).
func has_venue_boards() -> bool:
	return not tournament or tournament.info.has_venue_boards


## The logos on the boards (see UsOpenLogos).
func boards() -> Texture2D:
	return venue().boards() if has_venue_boards() else UsOpenLogos.TOUR_ATLAS


func is_at_us_open() -> bool:
	return venue().is_us_open() and has_venue_boards()


## Sets up a match outside a tournament at `at_venue`, on its court.
func set_match_venue(at_venue: Venue) -> void:
	match_venue = at_venue
	CourtSurface.current = at_venue.court_surface()


## Continues `saved`, a match outside a tournament, with the devices it was played with that are
## still connected: player 1 with the first connected device otherwise, player 2 by the CPU.
func continue_match(saved: SavedMatch) -> void:
	_leave_tournament()
	resumed_match = saved
	selected_match_player = saved.players[0]
	selected_match_opponent = saved.players[1]
	best_of_sets = saved.match_data.score.best_of_sets
	night_session = saved.night_session
	# Matches saved before there were other venues only know their surface.
	set_match_venue(saved.venue if saved.venue else Venue.with_surface(saved.surface))
	var connected: Array[int] = InputDevice.get_connected_device_ids()
	var player1_device: int = saved.input_devices[0]
	if player1_device != InputDevice.NO_DEVICE_ID and player1_device not in connected:
		player1_device = connected[0]
	var player2_device: int = saved.input_devices[1]
	if player2_device not in connected or player2_device == player1_device:
		player2_device = InputDevice.NO_DEVICE_ID
	set_match_input_devices(player1_device, player2_device)


## Continues the saved `saved_tournament`, the player playing with `device_id`.
func continue_tournament(saved_tournament: Tournament, device_id: int) -> void:
	season = null
	tournament = saved_tournament
	set_match_input_devices(device_id, InputDevice.NO_DEVICE_ID)


## Sets up the player's next match of the tournament: the player against the opponent in the
## draw, over the tournament's sets, or the saved match of it to continue.
func prepare_tournament_match() -> void:
	selected_match_player = tournament.player
	selected_match_opponent = tournament.player_match().opponent_of(tournament.player)
	resumed_match = saved_tournament_match()
	night_session = tournament.is_night_session()
	CourtSurface.current = tournament.info.court_surface()
	best_of_sets = (
		resumed_match.match_data.score.best_of_sets if resumed_match else tournament.best_of_sets
	)


## The saved match of the player's next match of the tournament, null if there is none.
func saved_tournament_match() -> SavedMatch:
	var saved: SavedMatch = SavedMatch.load_saved(saved_match_slot())
	var own_match: TournamentMatch = tournament.player_match()
	if not saved or not own_match:
		return null
	if not saved.is_between(tournament.player, own_match.opponent_of(tournament.player)):
		return null
	return saved


## Sets up a training of `player`, beginning with `drill` if there is one.
func set_training(player: PlayerData, drill: Drill = null) -> void:
	_leave_tournament()
	set_match_venue(Venue.us_open())
	selected_training_player = player
	training_drill = drill


func _leave_tournament() -> void:
	tournament = null
	season = null


func set_match_input_devices(player1_device_id: int, player2_device_id: int) -> void:
	_match_input_devices = [player1_device_id, player2_device_id]
	match_input_devices_changed.emit()


func get_match_input_device(team_index: int) -> int:
	return _match_input_devices[team_index]


func is_human_controlled(team_index: int) -> bool:
	return _match_input_devices[team_index] != InputDevice.NO_DEVICE_ID


func has_match_players() -> bool:
	return selected_match_player != null and selected_match_opponent != null
