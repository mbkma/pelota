## The men's singles of a tournament (see TournamentInfo): a draw of the best ranked players, round
## by round to the title. The player plays their own matches; every other match is simulated (see
## MatchSimulator). A round is finished once the player's match is played: then the other matches
## of the round are simulated and the winners drawn into the next round. Once the player is out,
## the rest of the tournament can be simulated to the end.
##
## The draw is made like the tour's: the best ranked players are seeded and kept apart (seeds 1 and
## 2 can only meet in the final, 1 to 4 in the semifinals, 1 to 8 in the quarterfinals, and so on),
## the others are drawn at random into the remaining places.
class_name Tournament
extends Resource

## Where the running tournament outside a season is saved (a season saves its own)
const FILE_NAME: String = "us_open.tres"
## Rounds before the quarterfinals
const EARLY_ROUND_NAMES: PackedStringArray = ["1st Round", "2nd Round", "3rd Round", "4th Round"]

## What is played, and where
@export var info: TournamentInfo
## The player's own player, null for a tournament without one
@export var player: PlayerData
## Sets of the player's own matches
@export var best_of_sets: int = 3
## Seeded players, the first seed first
@export var seeds: Array[PlayerData] = []
## All matches played or drawn so far, round by round, each round in draw order
@export var matches: Array[TournamentMatch] = []
## Round being played
@export var current_round: int = 0
## Stat points the players play better (or worse) than usual (see SeasonEntry); empty outside a
## season
@export var forms: Dictionary[PlayerData, float] = {}


## A new tournament `event` of the best ranked `entrants` (at least the size of the draw, best
## ranked first), in which the player plays `own_player` (null to have all of it simulated).
static func create(
	event: TournamentInfo,
	entrants: Array[PlayerData],
	own_player: PlayerData,
	own_best_of_sets: int
) -> Tournament:
	var tournament := Tournament.new()
	tournament.info = event
	tournament.player = own_player
	tournament.best_of_sets = own_best_of_sets
	var draw_size: int = event.category.draw_size
	var field: Array[PlayerData] = entrants.slice(0, draw_size)
	if own_player and not field.has(own_player):
		# A player outside the field takes the place of the lowest ranked one.
		field[draw_size - 1] = own_player
	tournament.seeds = field.slice(0, event.category.seed_count)
	var lines: Array[PlayerData] = _draw(field, event.category.seed_count)
	for i in range(0, draw_size, 2):
		var first_round := TournamentMatch.new()
		first_round.players = [lines[i], lines[i + 1]]
		tournament.matches.append(first_round)
	return tournament


## The saved tournament, or null if there is none.
static func load_saved() -> Tournament:
	var saved := SaveFiles.load_resource(FILE_NAME) as Tournament
	if saved and not saved.info:
		# Saved before there were other tournaments
		saved.info = TournamentInfo.us_open()
	return saved


func save() -> void:
	SaveFiles.save_resource(self, FILE_NAME)


func round_count() -> int:
	return info.category.round_count()


## Whether the player's match is played at night: every other round, and the final in the afternoon.
func is_night_session() -> bool:
	return (round_count() - 1 - current_round) % 2 == 1


func round_name(round_index: int) -> String:
	match _players_left(round_index):
		8:
			return tr("Quarterfinals")
		4:
			return tr("Semifinals")
		2:
			return tr("Final")
	return tr(EARLY_ROUND_NAMES[round_index])


## Short name of a round as on a draw: R128, R64, R32, R16, QF, SF, F.
func round_short_name(round_index: int) -> String:
	var players_left: int = _players_left(round_index)
	match players_left:
		8:
			return tr("QF")
		4:
			return tr("SF")
		2:
			return tr("F")
	return tr("R%d") % players_left


func round_matches(round_index: int) -> Array[TournamentMatch]:
	return matches.filter(func(m: TournamentMatch) -> bool: return m.round_index == round_index)


## Seed of `entrant` (1 for the first), 0 if not seeded.
func seed_of(entrant: PlayerData) -> int:
	return seeds.find(entrant) + 1


func is_over() -> bool:
	var final: TournamentMatch = final_match()
	return final != null and final.is_played()


## The final, null until it is drawn.
func final_match() -> TournamentMatch:
	var final: Array[TournamentMatch] = round_matches(round_count() - 1)
	return null if final.is_empty() else final[0]


func has_entrant(entrant: PlayerData) -> bool:
	return not matches_of(entrant).is_empty()


func champion() -> PlayerData:
	return final_match().get_winner()


## The player's match of the current round, null once the player is out or the tournament over.
func player_match() -> TournamentMatch:
	for m in round_matches(current_round):
		if m.has_player(player) and not m.is_played():
			return m
	return null


## The matches `entrant` played or is drawn to play, first round first.
func matches_of(entrant: PlayerData) -> Array[TournamentMatch]:
	return matches.filter(func(m: TournamentMatch) -> bool: return m.has_player(entrant))


## Matches `entrant` won and lost so far.
func win_loss(entrant: PlayerData) -> Vector2i:
	var record := Vector2i.ZERO
	for m in matches_of(entrant):
		if m.is_played():
			if m.get_winner() == entrant:
				record.x += 1
			else:
				record.y += 1
	return record


## Whether `entrant` lost a match.
func is_out(entrant: PlayerData) -> bool:
	return win_loss(entrant).y > 0


## The match the player lost, null while the player is still in.
func player_lost_match() -> TournamentMatch:
	for m in matches:
		if m.is_played() and m.has_player(player) and m.get_winner() != player:
			return m
	return null


## Records the player's match of the current round, played to `final_score` (in which the
## player was index 0), simulates the other matches of the round and draws the next round.
func record_player_match(final_score: Score) -> void:
	var own: TournamentMatch = player_match()
	var player_index: int = own.players.find(player)
	var winner_in_score: int = 0 if final_score.sets[0] > final_score.sets[1] else 1
	var winner: int = player_index if winner_in_score == 0 else 1 - player_index
	own.record(winner, _seen_from(final_score, player_index))
	finish_round()


## Simulates the player's match of the current round over the player's sets (instead of playing
## it), then the other matches of the round, and draws the next round.
func simulate_player_match() -> void:
	var own: TournamentMatch = player_match()
	var final_score: Score = _simulate(own, best_of_sets)
	own.record(0 if final_score.sets[0] > final_score.sets[1] else 1, final_score)
	finish_round()


## Simulates the unplayed matches of the current round and draws the next one.
func finish_round() -> void:
	for m in round_matches(current_round):
		if not m.is_played():
			var final_score: Score = _simulate(m, info.category.best_of_sets)
			m.record(0 if final_score.sets[0] > final_score.sets[1] else 1, final_score)
	if current_round == round_count() - 1:
		return
	var winners: Array[PlayerData] = []
	for m in round_matches(current_round):
		winners.append(m.get_winner())
	current_round += 1
	for i in range(0, winners.size(), 2):
		var next := TournamentMatch.new()
		next.round_index = current_round
		next.players = [winners[i], winners[i + 1]]
		matches.append(next)


## Simulates the tournament to the end (once the player is out).
func finish() -> void:
	while not is_over():
		finish_round()


## The forms of the players of `m`, in its order.
func forms_of(m: TournamentMatch) -> Array[float]:
	return [forms.get(m.players[0], 0.0), forms.get(m.players[1], 0.0)]


func _simulate(m: TournamentMatch, sets: int) -> Score:
	return MatchSimulator.play(m.players, sets, info.court_surface(), forms_of(m))


func _players_left(round_index: int) -> int:
	return info.category.draw_size >> round_index


## `final_score` of a match where the players' indices in the draw were the other way around:
## the player was index 0 in the match played, but `player_index` in the draw.
static func _seen_from(final_score: Score, player_index: int) -> Score:
	if player_index == 0:
		return final_score
	var swapped := Score.new()
	for games in final_score.completed_sets:
		swapped.completed_sets.append(Vector2i(games.y, games.x))
	for points in final_score.set_tiebreaks:
		swapped.set_tiebreaks.append(Vector2i(points.y, points.x))
	swapped.sets = [final_score.sets[1], final_score.sets[0]]
	return swapped


## The players in draw order: the seeds in their places (see the top of the file), the others at
## random in between.
static func _draw(field: Array[PlayerData], seed_count: int) -> Array[PlayerData]:
	var lines: Array[PlayerData] = []
	lines.resize(field.size())
	# The draw has a section per seed (of four lines at a Grand Slam): the seed at the top of its
	# section in the upper half, at the bottom in the lower half.
	var section_seeds: Array[int] = _bracket_order(seed_count)
	_shuffle_seed_groups(section_seeds)
	@warning_ignore("integer_division")
	var section_size: int = field.size() / seed_count
	for section in seed_count:
		var line: int = section * section_size
		@warning_ignore("integer_division")
		if section >= seed_count / 2:
			line += section_size - 1
		lines[line] = field[section_seeds[section] - 1]
	var unseeded: Array[PlayerData] = field.slice(seed_count)
	unseeded.shuffle()
	for line in field.size():
		if lines[line] == null:
			lines[line] = unseeded.pop_back()
	return lines


## Seed number per place of a bracket of `count` seeds, such that the better seeds meet as late
## as possible: [1, 2] for 2, [1, 4, 2, 3] for 4 (1 meets 4 and 2 meets 3 first), and so on.
static func _bracket_order(count: int) -> Array[int]:
	var order: Array[int] = [1]
	while order.size() < count:
		var size: int = order.size() * 2
		var next: Array[int] = []
		for s in order:
			next.append(s)
			next.append(size + 1 - s)
		order = next
	return order


## Draws seeds 3 and 4, 5 to 8, 9 to 16 and 17 to 32 at random into their groups' places.
static func _shuffle_seed_groups(section_seeds: Array[int]) -> void:
	for group: Vector2i in [Vector2i(3, 4), Vector2i(5, 8), Vector2i(9, 16), Vector2i(17, 32)]:
		var places: Array[int] = []
		var group_seeds: Array[int] = []
		for section in section_seeds.size():
			var s: int = section_seeds[section]
			if s >= group.x and s <= group.y:
				places.append(section)
				group_seeds.append(s)
		group_seeds.shuffle()
		for i in places.size():
			section_seeds[places[i]] = group_seeds[i]
