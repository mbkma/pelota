## All drills of the training.
class_name DrillCatalog
extends Resource

@export var sets: Array[DrillSet] = []


## The drill after `drill` in its set, null after the last one
func next_drill(drill: Drill) -> Drill:
	for drill_set in sets:
		var index: int = drill_set.drills.find(drill)
		if index >= 0 and index + 1 < drill_set.drills.size():
			return drill_set.drills[index + 1]
	return null
