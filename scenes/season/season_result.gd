## A finished tournament of a season: who won it, and how the user's player did.
class_name SeasonResult
extends Resource

## Rounds won by a user's player who did not take part
const NOT_ENTERED: int = -1

@export var season: int = 1
@export var info: TournamentInfo
@export var champion: PlayerData
@export var finalist: PlayerData
@export var score: String = ""
## Matches the user's player won, NOT_ENTERED if it did not take part, and its points
@export var rounds_won: int = NOT_ENTERED
@export var points: int = 0


func is_title() -> bool:
	return rounds_won == info.category.round_count()
