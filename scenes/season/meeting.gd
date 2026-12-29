## A match of the user's player against somebody, for the history of a rivalry.
class_name Meeting
extends Resource

@export var season: int = 1
@export var event: TournamentInfo
## Round as on a draw ("SF")
@export var round_name: String = ""
@export var is_final: bool = false
## Whether the user's player won, and the score from the winner's side
@export var won: bool = false
@export var score: String = ""


## "Season 2, Miami Masters, SF: won 6-4 6-4"
func text() -> String:
	var result: String = (
		TranslationServer.translate("Season %d, %s, %s: won %s")
		if won
		else TranslationServer.translate("Season %d, %s, %s: lost %s")
	)
	return result % [season, TranslationServer.translate(event.display_name), round_name, score]
