## A point just played, as the commentators saw it.
class_name PointReport
extends RefCounted

enum Ending { ACE, DOUBLE_FAULT, WINNER, NET_WINNER, OUT, NET }

var winner: int = 0
## Who served the point
var server: int = 0
var ending: Ending = Ending.WINNER
## Shots of the rally, serve included
var rally_length: int = 0
var was_break_point: bool = false
## Whether the point ended a game to love
var loser_scored: bool = true
var game_ended: bool = false
## Whether the game was a tiebreak
var was_tiebreak: bool = false
var set_ended: bool = false
var match_ended: bool = false


func is_break() -> bool:
	return game_ended and not was_tiebreak and winner != server
