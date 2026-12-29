## A way to play that the player can learn and take into a match as the plan (see Playbook): what to
## do again and again, whom it hurts, and what the player has to be good at for it. The resources in
## scenes/season/career/tactics are those there are.
class_name Tactic
extends Resource

## What has to be done in a point (see PlanWatch)
enum Kind {
	SERVE_WIDE,
	SERVE_DOWN_THE_T,
	PLAY_THE_BACKHAND,
	PLAY_THE_FOREHAND,
	COME_TO_THE_NET,
	DROP_SHOTS,
	MAKE_THEM_RUN,
	SHORT_POINTS,
}

@export var kind: Kind = Kind.SERVE_WIDE
@export var display_name: String = ""
## What to do, in a sentence
@export var description: String = ""
## What it is good against, in a sentence
@export var advice: String = ""
## Share of the points it has to be done in for the whole bonus
@export_range(0.05, 1.0, 0.05) var full_share: float = 0.6
## Ratings of the player it needs, and ratings of the opponent it plays against
@export var own_ratings: Array[StringName] = []
@export var their_ratings: Array[StringName] = []


## How many rating points better than usual it suits `own` against `theirs`.
func fit(own: PlayerStatsProfile, theirs: PlayerStatsProfile) -> float:
	return (
		(_mean(own, own_ratings) - own.average()) * 0.5
		+ theirs.average()
		- _mean(theirs, their_ratings)
	)


static func _mean(stats: PlayerStatsProfile, ratings: Array[StringName]) -> float:
	var sum: float = 0.0
	for rating in ratings:
		sum += stats.get(rating)
	return sum / ratings.size()
