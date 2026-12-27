## The flight and the bounce of the ball (see Ball).
extends TestSuite

const BALL_SCENE: PackedScene = preload("res://scenes/ball/ball.tscn")
## Hawk-Eye like rally ball: from the baseline, a little topspin
const START: Vector3 = Vector3(0.5, 1.0, 11.5)
const TOPSPIN: Vector3 = Vector3(0.0, 0.5, 0.0)

var _ball: Ball


func before_each() -> void:
	_ball = BALL_SCENE.instantiate()
	_ball.initial_position = START
	add_child(_ball)


func after_each() -> void:
	_ball.queue_free()


func test_shots_land_on_their_target() -> void:
	for target: Vector3 in [
		Vector3(-3.0, 0.0, -10.0), Vector3(3.5, 0.0, -6.0), Vector3.FORWARD * 9
	]:
		for spin: Vector3 in [
			Vector3.ZERO, TOPSPIN, Vector3(0.0, -0.6, 0.0), Vector3(0.7, 0.2, 0.0)
		]:
			var velocity: Vector3 = _ball.calculate_velocity(START, target, -28.0, spin, 0.2)
			var landing: Vector3 = _first_bounce(velocity, spin).point
			var miss: float = Vector2(landing.x - target.x, landing.z - target.z).length()
			check(miss < 0.35, "target %s with spin %s missed by %.2f m" % [target, spin, miss])


func test_lob_rises_to_its_height() -> void:
	var target := Vector3(0.0, 0.0, -10.0)
	var velocity: Vector3 = _ball.calculate_lob_velocity(START, target, 7.0, Vector3.ZERO)
	var top: float = 0.0
	for step in _flight(velocity, Vector3.ZERO):
		top = maxf(top, step.point.y)
	check_near(top, 7.0, 0.3, "top of the lob")


func test_bounce_loses_speed() -> void:
	for spin: Vector3 in [Vector3.ZERO, TOPSPIN, -TOPSPIN]:
		var before := Vector3(2.0, -8.0, -22.0)
		var after: Vector3 = _bounce(before, spin)
		check(after.y > 0.0, "the ball comes up")
		check(after.y < -before.y, "slower than it came down")
		check(absf(after.z) < absf(before.z), "slower along the court")
		check(signf(after.z) == signf(before.z), "and goes on")


func test_spin_changes_the_bounce() -> void:
	var before := Vector3(0.0, -8.0, -22.0)
	var flat: Vector3 = _bounce(before, Vector3.ZERO)
	check(_bounce(before, TOPSPIN).y > flat.y, "topspin kicks up")
	check(_bounce(before, -TOPSPIN).y < flat.y, "slice stays low")
	check(absf(_bounce(before, Vector3(0.8, 0.0, 0.0)).x) > 0.5, "sidespin kicks sideways")


func test_net_stops_a_low_ball() -> void:
	var hits: Array[Vector3] = []
	_ball.struck_net.connect(func(point: Vector3, _impact: Vector3) -> void: hits.append(point))
	_ball.apply_stroke(Vector3(0.0, 0.0, -25.0), Vector3.ZERO, 0.0)
	for frame in 120:
		await get_tree().physics_frame
	check_equal(hits.size(), 1, "it hits the net")
	check(_ball.global_position.z > 0.0, "and stays on the hitter's side")


## The AI and the human controller play by the prediction: the ball has to fly as predicted.
func test_ball_flies_as_predicted() -> void:
	var velocity: Vector3 = _ball.calculate_velocity(
		START, Vector3(2.0, 0, -9.5), -30.0, TOPSPIN, 0.2
	)
	_ball.apply_stroke(velocity, TOPSPIN, 0.0)
	_ball.predict_trajectory()
	var predicted: Vector3 = _ball.position_in(1.0)
	for frame in Engine.physics_ticks_per_second:
		await get_tree().physics_frame
	var miss: float = _ball.global_position.distance_to(predicted)
	check(miss < 0.6, "after a second it is %.2f m off its prediction" % miss)


func test_ball_comes_to_rest() -> void:
	_ball.apply_stroke(Vector3(0.0, 2.0, 3.0), Vector3.ZERO, 0.0)
	for frame in 15 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
	check(_ball.velocity.length() < 0.1, "the ball lies still")
	check_near(_ball.global_position.y, Ball.RADIUS, 0.01, "on the ground")


## Velocity after a bounce that the ball meets with `velocity`.
func _bounce(velocity: Vector3, spin: Vector3) -> Vector3:
	var state := Ball.State.new(Vector3(0.0, Ball.RADIUS, -8.0), velocity, spin, false)
	_ball._touch_ground(state)
	return state.velocity


func _flight(velocity: Vector3, spin: Vector3) -> Array[TrajectoryStep]:
	_ball.global_position = START
	_ball.apply_stroke(velocity, spin, 0.0)
	return _ball.predict_trajectory(600, 1.0 / 120.0)


func _first_bounce(velocity: Vector3, spin: Vector3) -> TrajectoryStep:
	for step in _flight(velocity, spin):
		if step.bounces > 0:
			return step
	return TrajectoryStep.new(Vector3.INF, 0.0, 0)
