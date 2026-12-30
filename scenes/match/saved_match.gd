## A match saved between points, to be continued later from the start of the next point: its
## players, the devices playing them and the match so far (score, statistics and match time). The
## match manager saves it after every point and deletes it when the match is over or a new one
## starts. There is a slot each for a match outside a tournament, for the player's match of the
## saved tournament and for the one of the season; the latter two are continued from the
## tournament's draw.
class_name SavedMatch
extends Resource

enum Slot { MATCH, TOURNAMENT, SEASON }

const FILE_NAMES: Dictionary[Slot, String] = {
	Slot.MATCH: "match.tres",
	Slot.TOURNAMENT: "us_open_match.tres",
	Slot.SEASON: "season_match.tres",
}

## Player 1 and player 2 of the match (in a tournament: the player and the opponent)
@export var players: Array[PlayerData] = []
## Device id per team (see GlobalGameData.set_match_input_devices)
@export var input_devices: Array[int] = []
@export var slot: Slot = Slot.MATCH
## Whether the match is played at night
@export var night_session: bool = false
## What the match is played on
@export var surface: CourtSurface.Type = CourtSurface.Type.HARD
## Where the match is played, null in matches saved before there were other venues
@export var venue: Venue
## The weather, null in matches saved before there was any
@export var conditions: MatchConditions
@export var match_data: MatchData


static func create(
	match_players: Array[PlayerData],
	devices: Array[int],
	saved_slot: Slot,
	at_night: bool,
	played_at: Venue,
	data: MatchData
) -> SavedMatch:
	var saved := SavedMatch.new()
	saved.players = match_players
	saved.input_devices = devices
	saved.slot = saved_slot
	saved.night_session = at_night
	saved.surface = played_at.surface
	saved.venue = played_at
	saved.conditions = MatchConditions.current
	saved.match_data = data
	return saved


## The match saved in `saved_slot`, or null if there is none.
static func load_saved(saved_slot: Slot) -> SavedMatch:
	return SaveFiles.load_resource(FILE_NAMES[saved_slot]) as SavedMatch


static func delete_saved(saved_slot: Slot) -> void:
	SaveFiles.delete(FILE_NAMES[saved_slot])


func save() -> void:
	SaveFiles.save_resource(self, FILE_NAMES[slot])


## Whether this is the match of `player` against `opponent`.
func is_between(player: PlayerData, opponent: PlayerData) -> bool:
	return players.size() == 2 and _is_same(players[0], player) and _is_same(players[1], opponent)


## A player invented for a career is saved with the match and with the season: two copies.
static func _is_same(saved: PlayerData, player: PlayerData) -> bool:
	return saved == player or saved.full_name() == player.full_name()


## The score as on a scoreboard, from player 1's side (e.g. "6-4 2-3").
func score_text() -> String:
	var score: Score = match_data.score
	var sets: PackedStringArray = []
	for games in score.completed_sets:
		sets.append("%d-%d" % [games.x, games.y])
	sets.append("%d-%d" % [score.games[0], score.games[1]])
	return " ".join(sets)
