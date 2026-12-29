## Something the player can work on in a training week: one or more ratings (see
## PlayerStatsProfile) that rise together.
class_name Skill
extends Resource

@export var display_name: String = ""
## Names of the ratings in PlayerStatsProfile
@export var ratings: Array[StringName] = []
## Who of the team makes the training better
@export var trainer: StaffMember.Role = StaffMember.Role.COACH
## Energy a week of it takes
@export_range(0.0, 50.0, 0.5) var effort: float = 18.0
## The drill the player can play for a better week; none if it is trained off court
@export var drill: Drill


## The average of its ratings in `stats`
func value(stats: PlayerStatsProfile) -> float:
	var sum: float = 0.0
	for rating in ratings:
		sum += stats.get(rating)
	return sum / ratings.size()


## Raises (or lowers) its ratings in `stats` by `amount`.
func change(stats: PlayerStatsProfile, amount: float) -> void:
	for rating in ratings:
		stats.set(rating, clampf(stats.get(rating) + amount, 1.0, 99.0))


func is_physical() -> bool:
	return trainer == StaffMember.Role.FITNESS_TRAINER
