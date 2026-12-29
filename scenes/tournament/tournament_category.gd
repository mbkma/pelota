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
## Whether the winner is a champion; that of a qualifying only gets into the main draw
@export var has_champion: bool = true
## Prize money ($), in the order of the points
@export var prize_money: Array[int] = []
## Weeks it takes
@export_range(1, 2) var weeks: int = 1
## What the way there and the hotel cost ($)
@export var travel_cost: int = 0
@export_group("For the Country", "")
## Players of the same country at most, 0 for an event where that does not matter; more than 0: the
## players play for their countries, without points and prize money
@export var players_per_country: int = 0
## Whether teams play instead of single players (see TeamCup)
@export var is_team_event: bool = false
@export var has_medals: bool = false
## Popularity the title brings
@export var glory: float = 0.0
## The screen of the event, "" for that of all tournaments
@export_file("*.tscn") var screen_path: String = ""
@export_group("Entry", "")
## World ranking a player needs to enter; 0: any
@export var worst_rank: int = 0
## Best world ranking a player may have to enter; 0: any
@export var best_rank: int = 0
## How many of the very best a small tournament has
@export var top_players: int = 0
## The qualifying for players ranked below `worst_rank`, null without one: its winner enters the
## main draw. Down to the world ranking `qualifying_rank`; 0: any
@export var qualifying: TournamentCategory
@export var qualifying_rank: int = 0


func is_national() -> bool:
	return players_per_country > 0


func round_count() -> int:
	return points.size() - 1


## Ranking points of a player who won `rounds_won` matches.
func points_for(rounds_won: int) -> int:
	return points[points.size() - 1 - rounds_won]


## Prize money of a player who won `rounds_won` matches.
func prize_for(rounds_won: int) -> int:
	return prize_money[prize_money.size() - 1 - rounds_won]


## The scene that shows an event of this category, `usual` unless it has its own.
func screen(usual: String) -> String:
	return screen_path if screen_path else usual
