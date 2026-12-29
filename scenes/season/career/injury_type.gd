## An injury the player can get: the weeks it takes to heal, at least and at most, and what it does
## to a player who plays with it.
class_name InjuryType
extends Resource

@export var display_name: String = ""
@export var weeks := Vector2i(1, 2)
@export_group("Playing With It")
@export var can_play: bool = true
## The ratings (see PlayerStatsProfile) that suffer, and by how much
@export var ratings: Array[StringName] = []
@export_range(0.0, 40.0, 0.5) var penalty: float = 8.0
## Chance per match that it gets worse
@export_range(0.0, 1.0, 0.01) var risk: float = 0.12
## Words for what is hard with it, e.g. "Every serve hurts."
@export var effect: String = ""


## `stats` as they are with the injury; `share` of the penalty.
func impaired(stats: PlayerStatsProfile, share: float) -> PlayerStatsProfile:
	var hurt: PlayerStatsProfile = stats.duplicate()
	for rating in ratings:
		hurt.set(rating, maxf(hurt.get(rating) - penalty * share, 1.0))
	return hurt
