## A player's season: the ranking points won at each tournament this season and the last, the
## form, and the matches against the user's player.
class_name SeasonEntry
extends Resource

## Points of a tournament not played yet this season
const NOT_PLAYED: int = -1
## Form (in stat points, 0: as always) at its best and worst, how much of it is kept from one
## tournament to the next, and how much a match won more or fewer than expected changes it
const MAX_FORM: float = 5.0
const FORM_KEPT: float = 0.6
const FORM_PER_ROUND: float = 1.2

@export var player: PlayerData
## Points per tournament of the calendar, last season's and this season's
@export var previous_points: Array[int] = []
@export var points: Array[int] = []
@export var form: float = 0.0
@export var wins: int = 0
@export var losses: int = 0
@export var titles: int = 0
## Matches the user's player won and lost against this player, over all seasons
@export var beaten: int = 0
@export var lost_to: int = 0


## Ranking points: each tournament counts with this season's points once it was played, with last
## season's until then.
func ranking_points() -> int:
	var total: int = 0
	for i in points.size():
		total += points[i] if points[i] != NOT_PLAYED else previous_points[i]
	return total


## Points won this season.
func season_points() -> int:
	var total: int = 0
	for event_points in points:
		total += maxi(event_points, 0)
	return total


func meetings() -> int:
	return beaten + lost_to


## Moves the form after a tournament with `rounds_won` matches won where the seeding promised
## `rounds_expected`.
func update_form(rounds_won: int, rounds_expected: float) -> void:
	form = clampf(
		form * FORM_KEPT + FORM_PER_ROUND * (rounds_won - rounds_expected), -MAX_FORM, MAX_FORM
	)


## A tournament the player did not play: the form fades.
func rest() -> void:
	form *= FORM_KEPT
