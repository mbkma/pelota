## The drills of the training (see Drill), above all those with rallies.
extends TestSuite

const CATALOG: DrillCatalog = preload("res://scenes/training/drills/drill_catalog.tres")


func test_medals_can_be_won() -> void:
	for drill in _drills():
		if drill.is_partner_practice():
			continue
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


func test_partner_practice_wins_no_medals() -> void:
	var practices: Array[Drill] = _drills().filter(
		func(drill: Drill) -> bool: return drill.is_partner_practice()
	)
	check_equal(practices.size(), 3, "exercises with a partner")
	for drill in practices:
		check_equal(drill.medal_for(100), Drill.Medal.NONE, "%s: medal" % drill.title)
		check(not drill.size_text().is_empty(), "%s: says how long it takes" % drill.title)


func test_serves_from_the_left_are_mirrored() -> void:
	var drill: Drill = load("res://scenes/training/drills/rallies/serve_plus_one.tres")
	var right: Rect2 = drill.step(0, 0).zone
	var left: Rect2 = drill.step(1, 0).zone
	check_near(left.position.x, -right.end.x, 0.001, "left edge")
	check_near(left.size.x, right.size.x, 0.001, "width")


func test_every_kind_of_ball_has_its_drill() -> void:
	for id: String in ["sit_up_balls", "deep_balls", "kicking_balls", "low_slices", "wide_balls"]:
		var drill: Drill = load("res://scenes/training/drills/reading/%s.tres" % id)
		check(not drill.choices.is_empty(), "%s has good answers" % drill.title)
		check(not drill.wrong_choice.is_empty(), "%s explains a wrong one" % drill.title)


func test_only_a_sit_up_ball_is_attacked() -> void:
	var attack: Stroke = _stroke(Stroke.Choice.ATTACK)
	var high: Stroke = _stroke(Stroke.Choice.HIGH)
	var sit_up: Drill = load("res://scenes/training/drills/reading/sit_up_balls.tres")
	check(_is_answer(sit_up, attack), "a sit-up ball is attacked")
	check(not _is_answer(sit_up, high), "a sit-up ball is not played high")
	var deep: Drill = load("res://scenes/training/drills/reading/deep_balls.tres")
	check(_is_answer(deep, high), "a deep ball is played high")
	check(not _is_answer(deep, attack), "a deep ball is not attacked")


func test_a_ball_allows_only_so_much() -> void:
	var limits: BallLimits = HumanShot.LIMITS
	var neutral := BallLimits.Reading.new()
	neutral.limit = limits.neutral_limit
	neutral.slice_limit = limits.neutral_limit
	var sit_up := BallLimits.Reading.new()
	sit_up.limit = limits.neutral_limit + limits.sit_up_gain
	sit_up.sit_up = 1.0
	var attack: Stroke = _stroke(Stroke.Choice.ATTACK)
	var rally: Stroke = _stroke(Stroke.Choice.RALLY)
	check_equal(limits.overreach(rally, neutral, 0.0), 0.0, "rallying a neutral ball")
	check(limits.overreach(attack, neutral, 0.0) > 0.0, "attacking a neutral ball")
	check_equal(limits.overreach(attack, sit_up, 0.0), 0.0, "attacking a sit-up ball")
	var line: float = deg_to_rad(20.0)
	check(
		limits.demand(rally, neutral, line) > limits.demand(rally, neutral, 0.0),
		"changing the direction asks for more"
	)


func test_only_repeated_high_balls_are_expected() -> void:
	var memory := OpponentMemory.new()
	memory.see_height(true)
	check_equal(memory.expected_high_ball(), 0.0, "one high ball is a good defense")
	for i in 5:
		memory.see_height(true)
	check(memory.expected_high_ball() > 0.9, "nothing but high balls")
	memory.see_height(false)
	check_equal(memory.expected_high_ball(), 0.0, "this one is not high")


func _stroke(choice: Stroke.Choice) -> Stroke:
	var stroke := Stroke.new()
	stroke.stroke_type = Stroke.StrokeType.FOREHAND
	stroke.choose(choice)
	return stroke


func _is_answer(drill: Drill, stroke: Stroke) -> bool:
	return drill.choices.any(func(choice: DrillChoice) -> bool: return choice.matches(stroke))


func _drills() -> Array[Drill]:
	var drills: Array[Drill] = []
	for drill_set in CATALOG.sets:
		drills.append_array(drill_set.drills)
	return drills
