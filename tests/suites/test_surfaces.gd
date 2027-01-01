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
		check(
			surface.type != CourtSurface.Type.CLAY or surface.scuff_sound != null,
			"a foot that brakes on clay does not sound like one that slides"
		)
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


## Balls leave marks on clay only, sliding shoes on grass, too.
func test_which_surfaces_keep_marks() -> void:
	var court: Court = load("res://scenes/court/court.tscn").instantiate()
	add_child(court)
	court.marks.add_ball_mark(Vector3.ZERO, RALLY_IMPACT, RALLY_SPIN)
	check_equal(court.marks.multimesh.visible_instance_count, 0, "marks on a hard court")
	court.marks.add_slide_mark(Vector3.ZERO, Vector3.RIGHT * 4.0)
	check_equal(court.marks.multimesh.visible_instance_count, 0, "slides on a hard court")
	CourtSurface.current = _grass
	court.marks.add_ball_mark(Vector3.ZERO, RALLY_IMPACT, RALLY_SPIN)
	check_equal(court.marks.multimesh.visible_instance_count, 0, "balls on grass")
	court.marks.add_slide_mark(Vector3.ZERO, Vector3.RIGHT * 4.0)
	check_equal(court.marks.multimesh.visible_instance_count, 1, "slides on grass")
	CourtSurface.current = _clay
	for mark in court.marks.capacity + 10:
		court.marks.add_ball_mark(Vector3.ZERO, RALLY_IMPACT, RALLY_SPIN)
	check_equal(
		court.marks.multimesh.visible_instance_count, court.marks.capacity, "marks on clay, at most"
	)
	court.queue_free()


## The mark tells how the ball landed: long if it skidded, wide if it came down hard.
func test_ball_marks_show_speed_and_spin() -> void:
	var topspin := BounceMark.new(Vector3.ZERO, RALLY_IMPACT, RALLY_SPIN)
	var flat := BounceMark.new(Vector3.ZERO, RALLY_IMPACT, Vector3.ZERO)
	var slice := BounceMark.new(Vector3.ZERO, RALLY_IMPACT, -RALLY_SPIN)
	check(topspin.half_length < flat.half_length, "topspin digs in shorter than a flat ball")
	check(flat.half_length < slice.half_length, "a slice skids further than a flat ball")
	var faster := BounceMark.new(Vector3.ZERO, RALLY_IMPACT * Vector3(1.0, 1.0, 1.5), RALLY_SPIN)
	check(faster.half_length > topspin.half_length, "a faster ball leaves a longer mark")
	var soft := BounceMark.new(Vector3.ZERO, RALLY_IMPACT * Vector3(1.0, 0.4, 1.0), RALLY_SPIN)
	check(soft.half_width < topspin.half_width, "a ball that barely drops leaves a narrow mark")
	check(
		BounceMark.new(Vector3.ZERO, RALLY_IMPACT, Vector3.RIGHT).twist > 0.0, "sidespin twists it"
	)


func test_every_venue_is_complete() -> void:
	var venues: Array[Venue] = Venue.for_matches()
	for info in SeasonCalendar.load_calendar().events:
		if info.venue not in venues:
			venues.append(info.venue)
	for type: CourtSurface.Type in Venue.PRACTICE_PATHS:
		check_equal(Venue.practice(type).surface, type, "surface of the training court")
		venues.append(Venue.practice(type))
	for venue in venues:
		check(venue.boards() != null, "%s has boards" % venue.display_name)
		check(venue.court_surface() != null, "%s has a surface" % venue.display_name)
		if venue.is_us_open():
			continue
		var paths: Array[String] = [venue.stadium_path]
		if not venue.is_indoor:
			paths.append(venue.day_light_path)
		if not venue.is_practice:
			paths.append(venue.night_light_path)
		for path in paths:
			check(ResourceLoader.exists(path), "%s has %s" % [venue.display_name, path])
		check(venue.seating() != null, "%s has seats" % venue.display_name)


## The things a venue has of its own take the place of the US Open's: a mesh that replaces none
## would never be seen.
func test_venues_own_things_replace_others() -> void:
	const OTHERS: PackedStringArray = [
		"res://scenes/court/",
		"res://scenes/match/umpire/",
		"res://scenes/environments/us_open/props/meshes/"
	]
	# These are placed in the stadium itself.
	const ADDED: PackedStringArray = ["net_box.res"]
	var venue: Venue = load("res://scenes/environments/venues/roland_garros.tres")
	check(not venue.props_path.is_empty(), "Roland-Garros has things of its own")
	for file in ResourceLoader.list_directory(venue.props_path):
		if file.get_extension() != "res" or file in ADDED:
			continue
		var replaces: Callable = func(folder: String) -> bool:
			return ResourceLoader.exists(folder + file)
		check(Array(OTHERS).any(replaces), "%s takes the place of a mesh" % file)
	var net := MeshInstance3D.new()
	net.mesh = load("res://scenes/court/net_model.res")
	Stadium.swap_props(net, venue)
	check_equal(net.mesh.resource_path.get_base_dir(), venue.props_path, "folder of the net")
	net.free()


func test_grand_slams_are_played_in_their_own_stadium() -> void:
	for venue in Venue.all():
		var info: TournamentInfo = TournamentInfo.grand_slam(venue)
		check_equal(info.venue, venue, "stadium of %s" % info.display_name)
		check_equal(info.surface, venue.surface, "surface of %s" % info.display_name)


func test_every_tournament_has_a_look_of_its_own() -> void:
	var boards: Array[String] = []
	for info in SeasonCalendar.load_calendar().events:
		check_equal(info.venue.surface, info.surface, "surface of %s" % info.display_name)
		check(info.venue.boards_path not in boards, "%s has its boards" % info.display_name)
		boards.append(info.venue.boards_path)


## The same kind of court plays differently from tournament to tournament, but stays of its kind.
func test_tournaments_have_courts_of_their_own() -> void:
	var speeds: Dictionary[CourtSurface.Type, Vector2] = {}
	var courts: Dictionary[Vector3, bool] = {}
	for info in SeasonCalendar.load_calendar().events:
		var court: CourtSurface = info.court_surface()
		check_equal(court.type, info.surface, "%s: kind of court" % info.display_name)
		check(court == info.court_surface(), "%s: the court is made once" % info.display_name)
		courts[Vector3(court.speed_retention, court.restitution_hard, court.type)] = true
		var speed: Vector2 = speeds.get(court.type, Vector2(INF, -INF))
		speeds[court.type] = Vector2(
			minf(speed.x, court.speed_retention), maxf(speed.y, court.speed_retention)
		)
	check(courts.size() >= 30, "%d different courts" % courts.size())
	var clay: Vector2 = speeds[CourtSurface.Type.CLAY]
	var hard: Vector2 = speeds[CourtSurface.Type.HARD]
	var grass: Vector2 = speeds[CourtSurface.Type.GRASS]
	check(clay.y < hard.x, "the fastest clay is slower than the slowest hard court")
	check(hard.x < grass.x and hard.y < grass.y, "grass is faster than hard courts")


func _bounce(surface: CourtSurface, velocity: Vector3, spin: Vector3) -> Vector3:
	var ball: Ball = BALL_SCENE.instantiate()
	ball.surface = surface
	var state := Ball.State.new(Vector3(0.0, Ball.RADIUS, -8.0), velocity, spin, false)
	ball._touch_ground(state)
	ball.free()
	return state.velocity
