## The drills of the training (see Drill), above all those with rallies.
extends TestSuite

const CATALOG: DrillCatalog = preload("res://scenes/training/drills/drill_catalog.tres")


func test_medals_can_be_won() -> void:
	for drill in _drills():
		var medals: Vector3i = drill.medals
		check(medals.x < medals.y and medals.y < medals.z, "%s: medals in order" % drill.title)
		check(medals.z <= drill.max_points(), "%s: gold within reach" % drill.title)


func test_drills_have_records_of_their_own() -> void:
	var ids: Array[StringName] = []
	for drill in _drills():
		check(drill.id not in ids, "%s has its own id" % drill.title)
		ids.append(drill.id)


func test_rallies_have_strokes_in_the_court() -> void:
	var rallies: int = 0
	for drill in _drills():
		check_equal(drill.is_rally(), not drill.steps.is_empty(), "%s: strokes" % drill.title)
		if not drill.is_rally():
			continue
		rallies += 1
		for index in drill.steps.size():
			var step: DrillStep = drill.step(0, index)
			var box := Rect2(
				-GameConstants.COURT_WIDTH_HALF,
				0.0,
				GameConstants.COURT_WIDTH_HALF * 2.0,
				GameConstants.COURT_LENGTH_HALF
			)
			check(box.encloses(step.zone), "%s: zone %d in the court" % [drill.title, index])
			check(box.has_point(step.reply), "%s: reply %d in the court" % [drill.title, index])
	check(rallies >= 3, "%d drills with rallies" % rallies)


func test_serves_from_the_left_are_mirrored() -> void:
	var drill: Drill = load("res://scenes/training/drills/rallies/serve_plus_one.tres")
	var right: Rect2 = drill.step(0, 0).zone
	var left: Rect2 = drill.step(1, 0).zone
	check_near(left.position.x, -right.end.x, 0.001, "left edge")
	check_near(left.size.x, right.size.x, 0.001, "width")


func _drills() -> Array[Drill]:
	var drills: Array[Drill] = []
	for drill_set in CATALOG.sets:
		drills.append_array(drill_set.drills)
	return drills
