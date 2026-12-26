## The best results of the drills, kept in the player config (see PlayerConfig).
class_name DrillRecords
extends RefCounted

const SECTION: StringName = &"DrillRecords"


## The most points scored in `drill`, 0 if it has not been played
static func best(drill: Drill) -> int:
	return PlayerConfig.get_config(SECTION, drill.id, 0)


static func best_medal(drill: Drill) -> Drill.Medal:
	return drill.medal_for(best(drill))


## Saves `points` if they are more than ever before; returns whether they are.
static func submit(drill: Drill, points: int) -> bool:
	if points <= best(drill):
		return false
	PlayerConfig.set_config(SECTION, drill.id, points)
	return true
