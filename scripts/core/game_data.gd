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
## All players (see get_players)
var _players: Array[PlayerData] = []


func _ready() -> void:
	for file_name in ResourceLoader.list_directory(CHARACTER_DATA_DIR):
		if file_name.get_extension() == "tres":
			_players.append(load(CHARACTER_DATA_DIR.path_join(file_name)))
	_players.append_array(Mods.players)


## All players, best ranked first, unranked players last. The ranks change when the game gets the
## real ranking (see OnlineUpdates).
func get_players() -> Array[PlayerData]:
	_players.sort_custom(_ranked_before)
	return _players.duplicate()


## The players with an ATP ranking, best ranked first
func get_ranked_players() -> Array[PlayerData]:
	return get_players().filter(func(p: PlayerData) -> bool: return p.rank > 0)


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


## Draws the tournament the player plays this week of the season.
func start_season_event() -> void:
	season.start_event()
	tournament = season.tournament
	SavedMatch.delete_saved(SavedMatch.Slot.SEASON)
	save_tournament()


## Ends the week of the season, and the tournament played in it; after a qualifying the main draw
## may follow (see Season.finish_week).
func finish_season_week() -> void:
	season.finish_week()
	tournament = season.tournament
	season.save()


## Records the player's match of the tournament, which has been played with `data`; without it the
## match is simulated. In a season the opponent learns from it (see Playbook), and an injury needs
## care again.
func finish_tournament_match(data: MatchData = null) -> void:
	var opponent: PlayerData = tournament.player_match().opponent_of(tournament.player)
	if data:
		tournament.record_player_match(data.score)
	else:
		tournament.simulate_player_match()
	if season:
		season.career.playbook.note_match(season, opponent, data.tendencies[0] if data else null)
		season.career.is_treated = false
	save_tournament()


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


func age_of(player: PlayerData) -> int:
	return season.age_of(player) if season else player.age


## How much better (in stat points) `player` plays than usual, see SeasonEntry.
func form_of(player: PlayerData) -> float:
	return tournament.forms.get(player, 0.0) if tournament else 0.0


## How fresh `player` comes on court, in [0, 1]: in a season the user's player may be tired (see
## Career).
func freshness_of(player: PlayerData) -> float:
	return season.career.freshness() if season and season.player == player else 1.0


## The ratings of `player`: in a season the user's player trains them (see Career).
func stats_of(player: PlayerData) -> PlayerStatsProfile:
	return season.stats_of(player) if season else player.stats


## Where the match is played.
func venue() -> Venue:
	return tournament.info.venue if tournament else match_venue


## The logos on the boards (see UsOpenLogos).
func boards() -> Texture2D:
	return venue().boards()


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


## Sets up a training of `player` on a court of `surface`, beginning with `drill` if there is one.
func set_training(
	player: PlayerData, drill: Drill = null, surface: CourtSurface.Type = CourtSurface.Type.HARD
) -> void:
	_leave_tournament()
	set_match_venue(Venue.practice(surface))
	selected_training_player = player
	training_drill = drill


## Sets up the training of this week of the season: its drill, with the partner invited to it, on
## the surface of the next tournament.
func set_season_training() -> void:
	var plan: WeekPlan = season.career.plan_of(season.week)
	set_match_venue(Venue.practice(season.next_surface()))
	selected_training_player = season.player
	training_drill = plan.skill.drill


## The player invited to the season's training, null for none.
func training_partner() -> PlayerData:
	return season.career.plan_of(season.week).partner if season else null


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
