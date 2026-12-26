## A point just played, as the commentators and the crowd saw it.
class_name PointReport
extends RefCounted

enum Ending { ACE, DOUBLE_FAULT, WINNER, NET_WINNER, OUT, NET }

## Rally length (shots, serve included) that excites the most, and how much it does (see excitement)
const MOST_EXCITING_RALLY_SHOTS: int = 12
const MAX_RALLY_EXCITEMENT: float = 0.65
## Excitement the end of a point adds, how important it was, and what it decided
const ENDING_EXCITEMENT: Dictionary[Ending, float] = {
	Ending.ACE: 0.35,
	Ending.DOUBLE_FAULT: -0.15,
	Ending.WINNER: 0.15,
	Ending.NET_WINNER: 0.2,
	Ending.OUT: 0.0,
	Ending.NET: 0.0,
}
const IMPORTANCE_EXCITEMENT: Dictionary[Score.PointImportance, float] = {
	Score.PointImportance.NORMAL: 0.0,
	Score.PointImportance.GAME: 0.05,
	Score.PointImportance.BREAK: 0.2,
	Score.PointImportance.SET: 0.3,
	Score.PointImportance.MATCH: 0.45,
}
const COMEBACK_EXCITEMENT: float = 0.15
const BREAK_EXCITEMENT: float = 0.15
const SET_EXCITEMENT: float = 0.35
const MATCH_EXCITEMENT: float = 1.0

var winner: int = 0
## Who served the point
var server: int = 0
var ending: Ending = Ending.WINNER
## Shots of the rally, serve included
var rally_length: int = 0
var was_break_point: bool = false
## What the point would have decided, for either player
var importance: Score.PointImportance = Score.PointImportance.NORMAL
## Where the ball that decided the point landed, and how far (m) it was in, negative out; INF if
## none did (a ball into the net)
var landing: Vector3 = Vector3.ZERO
var line_margin: float = INF
## How far the winner was behind in the match before it, in [0, 1] (see Score.standing)
var deficit: float = 0.0
## Whether the point ended a game to love
var loser_scored: bool = true
var game_ended: bool = false
## Whether the game was a tiebreak
var was_tiebreak: bool = false
var set_ended: bool = false
var match_ended: bool = false


## How exciting the point was, in [0, 1]: a long rally, a great shot, a big point, what it decided
## and a player coming back.
func excitement() -> float:
	var value: float = (
		MAX_RALLY_EXCITEMENT
		* clampf(float(rally_length - 1) / (MOST_EXCITING_RALLY_SHOTS - 1), 0.0, 1.0)
	)
	value += ENDING_EXCITEMENT[ending]
	value += IMPORTANCE_EXCITEMENT[importance]
	value += COMEBACK_EXCITEMENT * deficit
	if match_ended:
		value += MATCH_EXCITEMENT
	elif set_ended:
		value += SET_EXCITEMENT
	elif is_break():
		value += BREAK_EXCITEMENT
	return clampf(value, 0.0, 1.0)


## Whether the loser made a mistake, rather than the winner hitting a winner.
func is_error() -> bool:
	return ending in [Ending.DOUBLE_FAULT, Ending.OUT, Ending.NET]


func is_break() -> bool:
	return game_ended and not was_tiebreak and winner != server
