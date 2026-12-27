## What the court is made of (see CourtSurface): each surface has to play like itself.
extends TestSuite

const BALL_SCENE: PackedScene = preload("res://scenes/ball/ball.tscn")
## A rally ball landing deep with topspin, and a flat first serve
const RALLY_IMPACT: Vector3 = Vector3(0.0, -9.0, -20.0)
const RALLY_SPIN: Vector3 = Vector3(0.0, 0.6, 0.0)

var _hard: CourtSurface = CourtSurface.of_type(CourtSurface.Type.HARD)
var _clay: CourtSurface = CourtSurface.of_type(CourtSurface.Type.CLAY)
var _grass: CourtSurface = CourtSurface.of_type(CourtSurface.Type.GRASS)


func after_each() -> void:
	CourtSurface.current = _hard


func test_every_surface_is_complete() -> void:
	for surface in CourtSurface.all():
		for property in ["court_material", "line_material", "surround_material"]:
			check(surface.get(property) != null, "%s has a %s" % [surface.display_name, property])
		for property in ["bounce_sound", "step_sound", "slide_sound"]:
			check(surface.get(property) != null, "%s has a %s" % [surface.display_name, property])
		var stats := PlayerStatsProfile.new()
		for stat in surface.specialist_stats:
			check(stats.get(stat) != null, "%s is a stat" % stat)


## The values measured on real courts are those of the hard court (see Ball).
func test_hard_court_bounce() -> void:
	var after: Vector3 = _bounce(_hard, Vector3(0.0, -12.0, -20.0), Vector3.ZERO)
	check_near(after.y, 7.2, 0.01, "vertical speed")
	check_near(after.z, -12.0, 0.01, "speed along the court")


func test_clay_is_high_and_slow_and_grass_low_and_fast() -> void:
	var hard: Vector3 = _bounce(_hard, RALLY_IMPACT, RALLY_SPIN)
	var clay: Vector3 = _bounce(_clay, RALLY_IMPACT, RALLY_SPIN)
	var grass: Vector3 = _bounce(_grass, RALLY_IMPACT, RALLY_SPIN)
	check(clay.y > hard.y and hard.y > grass.y, "clay bounces highest, grass lowest")
	check(-clay.z < -hard.z and -hard.z < -grass.z, "clay is slowest, grass fastest")


func test_slice_stays_lowest_on_grass() -> void:
	var slice := Vector3(0.0, -0.7, 0.0)
	var heights: Array[float] = []
	for surface: CourtSurface in [_grass, _hard, _clay]:
		heights.append(_bounce(surface, Vector3(0.0, -6.0, -18.0), slice).y)
	check(heights[0] < heights[1] and heights[1] < heights[2], "bounces %s" % [heights])


func test_shoes_grip_less_on_clay() -> void:
	var seconds: Array[float] = []
	for surface: CourtSurface in [_hard, _clay]:
		CourtSurface.current = surface
		var stats := PlayerStatsProfile.new()
		var runtime := PlayerRuntimeStats.new(stats, PlayerMentalState.new(stats))
		seconds.append(
			MovementController.new().reach_time(
				Vector3.RIGHT * 4.0, Vector3.FORWARD, runtime, 1.0, 5.6, 11.0
			)
		)
	check(seconds[1] > seconds[0], "4 m take longer on clay (%s s)" % [seconds])


func test_only_clay_keeps_marks() -> void:
	var court: Court = load("res://scenes/court/court.tscn").instantiate()
	add_child(court)
	court.marks.add_ball_mark(Vector3.ZERO, RALLY_IMPACT)
	check_equal(court.marks.multimesh.visible_instance_count, 0, "marks on a hard court")
	CourtSurface.current = _clay
	for mark in CourtMarks.CAPACITY + 10:
		court.marks.add_ball_mark(Vector3.ZERO, RALLY_IMPACT)
	check_equal(
		court.marks.multimesh.visible_instance_count, CourtMarks.CAPACITY, "marks on clay, at most"
	)
	court.queue_free()


func _bounce(surface: CourtSurface, velocity: Vector3, spin: Vector3) -> Vector3:
	var ball: Ball = BALL_SCENE.instantiate()
	ball.surface = surface
	var state := Ball.State.new(Vector3(0.0, Ball.RADIUS, -8.0), velocity, spin, false)
	ball._touch_ground(state)
	ball.free()
	return state.velocity
