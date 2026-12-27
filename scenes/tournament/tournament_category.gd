## A class of tournaments: the size of the draw and the ranking points of its rounds (see
## the resources in scenes/tournament/categories/).
class_name TournamentCategory
extends Resource

@export var display_name: String = "Grand Slam"
## Players in the draw and how many of them are seeded, both powers of two
@export var draw_size: int = 128
@export var seed_count: int = 32
## Sets of the simulated matches
@export var best_of_sets: int = 5
## Ranking points of the champion, the finalist, the semifinalists and so on back to those who
## lost in the first round
@export var points: Array[int] = [2000, 1300, 800, 400, 200, 100, 50, 10]
## Whether only the best players of the season's ranking play
@export var qualified_only: bool = false
## Whether only a few of the best play, among many from further down the ranking (see Season); the
## best ranked players play otherwise
@export var is_small: bool = false


func round_count() -> int:
	return points.size() - 1


## Ranking points of a player who won `rounds_won` matches.
func points_for(rounds_won: int) -> int:
	return points[points.size() - 1 - rounds_won]
