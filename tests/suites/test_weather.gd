## Wind, heat and thin air (see MatchConditions), and how the players cope with them.
extends TestSuite

const BALL_SCENE: PackedScene = preload("res://scenes/ball/ball.tscn")
const START := Vector3(0.0, 1.0, 12.0)
const TARGET := Vector3(0.0, 0.0, -9.0)
const TOPSPIN := Vector3(0.0, 0.6, 0.0)


func after_each() -> void:
	MatchConditions.current = null
	PlayerConfig.set_config(GameplaySettings.SECTION, GameplaySettings.WEATHER_KEY, true)


func test_usual_conditions_change_nothing() -> void:
	var usual := MatchConditions.new()
	check_equal(usual.wind_now(), Vector3.ZERO, "wind")
	check_near(usual.air_density(), 1.0, 0.0001, "density of the air")
	check_near(usual.stamina_drain(), 1.0, 0.0001, "stamina")


func test_wind_carries_the_ball_off_its_target() -> void:
	check(absf(_landing_in(0.0, false).x) < 0.05, "without wind it lands on its target")
	var rally: float = _landing_in(5.0, false).x
	var lob: float = _landing_in(5.0, true).x
	check(rally > 0.1 and rally < 1.0, "a rally ball drifts %.2f m" % rally)
	check(lob > rally * 1.5, "a lob drifts %.2f m, more than a rally ball" % lob)


func test_ball_is_faster_high_up() -> void:
	var seconds: Array[float] = []
	for altitude: float in [0.0, 1050.0]:
		MatchConditions.current = MatchConditions.new()
		MatchConditions.current.altitude = altitude
		var ball: Ball = _launch(Vector3(0.0, 2.0, -35.0))
		for step in ball.predict_trajectory():
			if step.point.z <= -9.0:
				seconds.append(step.time)
				break
		ball.free()
	check(seconds[1] < seconds[0], "seconds to the baseline: %s" % [seconds])


func test_heat_tires() -> void:
	var left: Array[float] = []
	for temperature: float in [20.0, 38.0]:
		MatchConditions.current = MatchConditions.new()
		MatchConditions.current.temperature = temperature
		var stats := PlayerStatsProfile.new()
		var stamina := PlayerStamina.new(
			PlayerRuntimeStats.new(stats, PlayerMentalState.new(stats))
		)
		stamina.drain_running(1.0, 5.0)
		left.append(stamina.ratio())
	check(left[1] < left[0], "stamina left: %s" % [left])


func test_weather_belongs_to_the_venue() -> void:
	var gstaad: Venue = load("res://scenes/environments/venues/tour/gstaad_trophy.tres")
	var hall: Venue = load("res://scenes/environments/venues/tour/season_finals.tres")
	check_equal(MatchConditions.drawn_for(gstaad, false).altitude, 1050.0, "altitude")
	check_equal(MatchConditions.drawn_for(hall, false).wind, Vector2.ZERO, "wind indoors")
	PlayerConfig.set_config(GameplaySettings.SECTION, GameplaySettings.WEATHER_KEY, false)
	var off: MatchConditions = MatchConditions.drawn_for(gstaad, false)
	check_near(off.air_density(), 1.0, 0.0001, "density of the air without weather")
	check(off.is_calm(), "no wind without weather")


func test_wind_changes_between_points_but_not_too_much() -> void:
	var weather := MatchConditions.new()
	weather.wind = Vector2(6.0, 0.0)
	var winds: Dictionary[Vector3, bool] = {}
	for point in 20:
		weather.blow()
		winds[weather.wind_now()] = true
		check(weather.wind_now().length() <= MatchConditions.MAX_WIND + 0.001, "the strongest wind")
	check(winds.size() > 10, "it blows differently")


## Where a ball aimed at TARGET lands in a crosswind of `wind` (m/s).
func _landing_in(wind: float, is_lob: bool) -> Vector3:
	MatchConditions.current = MatchConditions.new()
	MatchConditions.current.wind = Vector2(wind, 0.0)
	var ball: Ball = _launch(Vector3.ZERO)
	ball.velocity = (
		ball.calculate_lob_velocity(START, TARGET, 7.0, Vector3.ZERO)
		if is_lob
		else ball.calculate_velocity(START, TARGET, -30.0, TOPSPIN, 0.2)
	)
	ball.spin = Vector3.ZERO if is_lob else TOPSPIN
	var landing: Vector3 = ball.landing_point()
	ball.free()
	return landing


func _launch(velocity: Vector3) -> Ball:
	var ball: Ball = BALL_SCENE.instantiate()
	add_child(ball)
	ball.global_position = START
	ball.velocity = velocity
	return ball
