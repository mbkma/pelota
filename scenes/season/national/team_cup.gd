## A cup of national teams, round by round to the title: in a tie of two countries their players
## meet in SINGLES matches, the first against the first and so on, and the country that wins most of
## them goes on. The user's player plays their own match of each tie; the others are simulated. So
## the team can win although the player lost, and the other way round.
##
## The matches of a round are those of its first tie, then of the second and so on; in each match
## the player of the tie's upper team comes first.
class_name TeamCup
extends Tournament

## Matches of a tie, and players of a team
const SINGLES: int = 3

@export var teams: Array[NationTeam] = []


## A new cup `event` of the `entered` teams (the best first), in which the user plays `own_player`
## (null to have all of it simulated).
static func create_cup(
	event: TournamentInfo, entered: Array[NationTeam], own_player: PlayerData, own_sets: int
) -> TeamCup:
	var cup := TeamCup.new()
	cup.info = event
	cup.player = own_player
	cup.best_of_sets = own_sets
	cup.teams = entered
	# The two best can only meet in the final.
	var others: Array[NationTeam] = entered.slice(2)
	others.shuffle()
	var lines: Array[NationTeam] = [entered[0]]
	lines.append_array(others)
	lines.append(entered[1])
	cup._draw_ties(lines)
	return cup


func matches_per_tie() -> int:
	return SINGLES


func tie_count(round_index: int) -> int:
	return teams.size() >> (round_index + 1)


## The matches of tie `tie` of a round, empty while it is not drawn.
func tie_matches(round_index: int, tie: int) -> Array[TournamentMatch]:
	return round_matches(round_index).slice(tie * SINGLES, (tie + 1) * SINGLES)


## Matches won by the upper and by the lower team of a tie
func tie_score(round_index: int, tie: int) -> Vector2i:
	var won := Vector2i.ZERO
	for m in tie_matches(round_index, tie):
		if m.is_played():
			won[m.winner] += 1
	return won


## The upper and the lower team of a tie, empty while it is not drawn
func tie_teams(round_index: int, tie: int) -> Array[NationTeam]:
	var ties: Array[TournamentMatch] = tie_matches(round_index, tie)
	if ties.is_empty():
		return []
	return [team_of(ties[0].players[0]), team_of(ties[0].players[1])]


func team_of(entrant: PlayerData) -> NationTeam:
	for team in teams:
		if entrant in team.players:
			return team
	return null


## The team that won the tie, null while it is not over.
func tie_winner(round_index: int, tie: int) -> NationTeam:
	var won: Vector2i = tie_score(round_index, tie)
	if won.x + won.y < SINGLES:
		return null
	return tie_teams(round_index, tie)[0 if won.x > won.y else 1]


func winning_team() -> NationTeam:
	return tie_winner(round_count() - 1, 0)


## The best player of the country that won
func champion() -> PlayerData:
	return winning_team().players[0]


func finalist() -> PlayerData:
	var finalists: Array[NationTeam] = tie_teams(round_count() - 1, 0)
	finalists.erase(winning_team())
	return finalists[0].players[0]


## Matches won in the final, e.g. "2-1"
func final_score() -> String:
	var won: Vector2i = tie_score(round_count() - 1, 0)
	return "%d-%d" % [maxi(won.x, won.y), mini(won.x, won.y)]


## Ties won by the team of `entrant`
func rounds_won(entrant: PlayerData) -> int:
	var team: NationTeam = team_of(entrant)
	var won: int = 0
	for round_index in current_round + 1:
		for tie in tie_count(round_index):
			won += int(tie_winner(round_index, tie) == team)
	return won


func _draw_next_round() -> void:
	var winners: Array[NationTeam] = []
	for tie in tie_count(current_round):
		winners.append(tie_winner(current_round, tie))
	current_round += 1
	_draw_ties(winners)


## Draws the matches of the current round between the teams of `lines`, two by two.
func _draw_ties(lines: Array[NationTeam]) -> void:
	for i in range(0, lines.size(), 2):
		for place in SINGLES:
			var drawn := TournamentMatch.new()
			drawn.round_index = current_round
			drawn.players = [lines[i].players[place], lines[i + 1].players[place]]
			matches.append(drawn)
