## Tennis ball with analytic flight, bounce, roll and net physics.
## The ball and its trajectory prediction run the same simulation step, so predicted and real
## flight match. Only the stadium walls use the physics engine; the ground, the net and the
## players are excluded from physics collisions (the ground and net are simulated
## analytically), so the ball cannot snag on them.
class_name Ball
extends CharacterBody3D

## Emitted when the ball touches the ground (each bounce, and once when it starts rolling)
signal on_ground
## Emitted when the ball runs into the net and drops back on the hitter's side
signal on_net
## Emitted when the ball clips the net cord and still goes over
signal on_net_cord
## Emitted with the speed (m/s) the ball hit a wall or fence around the court with
signal on_wall(speed: float)
## Emitted with where the ball ran into the net or clipped its cord, and the velocity it had
signal struck_net(point: Vector3, impact: Vector3)

## Result of a simulation step
enum StepEvent { NONE, BOUNCED, ROLLING_STARTED, HIT_NET, CLIPPED_NET_CORD }

const RADIUS: float = 0.033
const GRAVITY: float = GameConstants.GRAVITY

# Air as dense as usual (see MatchConditions.air_density): quadratic drag (1/m), 0.5 * air density
# * drag coefficient (~0.6 for a fuzzy ball) * area / mass
const AIR_DRAG: float = 0.022
## Vertical spin acceleration (m/s²) at full spin on a fast ball: topspin dips the ball, backspin
## lifts it. The lift carries a slow slice: hit above the net it flies almost straight, hit below
## it the ball is lifted over the net, and it floats down as it slows.
const TOPSPIN_ACCEL_MAX: float = 15.0
const BACKSPIN_ACCEL_MAX: float = 12.0
const SIDESPIN_ACCEL_MAX: float = 8.0

# Ground: what the ball keeps of its speed and what its spin does is up to the surface (see
# CourtSurface; on the hard court rallies are about 1.2-1.3 s from stroke to stroke, as in Hawk-Eye
# tracking of the Australian Open). Gentle impacts keep more of the vertical speed than hard ones,
# up to the impact speed BOUNCE_HARD_IMPACT_SPEED; below ROLL_SPEED_THRESHOLD the ball rolls.
const BOUNCE_HARD_IMPACT_SPEED: float = 12.0
const ROLL_SPEED_THRESHOLD: float = 0.6
# Spin on the bounce: topspin kicks the ball higher and forward, backspin keeps it low and
# checks it, sidespin kicks it sideways, fully at a speed of SPIN_KICK_FULL_SPEED.
const SPIN_RETENTION_ON_BOUNCE: float = 0.6
const SPIN_KICK_FULL_SPEED: float = 20.0

# Net: a singles net, its posts 0.914 m outside the singles sidelines (inside the doubles alleys,
# no singles sticks); the cord sags from NET_POST_HEIGHT at the posts to NET_CENTER_HEIGHT.
const NET_CENTER_HEIGHT: float = 0.914
const NET_POST_HEIGHT: float = 1.07
const NET_HALF_WIDTH: float = 5.029
## Share of its speed a ball clipping the cord shakes the net with
const CORD_IMPACT_SHARE: float = 0.35
# Share of the speed a ball keeps after clipping the cord, and after running into the net.
const NET_CORD_SPEED_RETENTION: float = 0.45
const NET_REBOUND: float = 0.1

# Walls (physics engine): share of the speed kept by a wall bounce
const WALL_BOUNCE_RETENTION: float = 0.3

# Look of the turning ball (visual only, the flight uses `spin`): rate at full spin on a fast
# ball (a tracked ATP forehand turns at ~2800 rpm, a backhand at ~1950, which is about 0.6 and
# 0.42 of full spin), share of it a slow ball keeps, and the
# ball speed (m/s) for the full rate. On a bounce the felt grips the court and pulls the ball
# toward rolling by BOUNCE_ROLL_GRIP; in the air the spin slowly decays (share lost per second).
const SPIN_RATE_MAX: float = 5000.0 * TAU / 60.0
const SPIN_RATE_SLOW_SHARE: float = 0.4
const SPIN_RATE_FULL_SPEED: float = 40.0
const BOUNCE_ROLL_GRIP: float = 0.6
const AIR_SPIN_DECAY: float = 0.1
const NET_SPIN_RETENTION: float = 0.2
## Largest rotation shown per physics frame (rad): faster spin would alias and seem to turn
## slowly or backwards, like a wagon wheel on film.
const MAX_VISUAL_ROTATION_PER_FRAME: float = PI * 0.4

const TRAJECTORY_MAX_TIME: float = 5.0
const TRAJECTORY_SIMULATION_DT: float = 1.0 / 240.0
const TRAJECTORY_MAX_STEPS: int = int(TRAJECTORY_MAX_TIME / TRAJECTORY_SIMULATION_DT)
# Velocity solver: landing tolerance (m) and step limit of the vertical speed (m/s)
const VELOCITY_SOLVER_MAX_ITERATIONS: int = 12
const VELOCITY_SOLVER_TOLERANCE: float = 0.03
const VELOCITY_SOLVER_MAX_STEP: float = 6.0
# Net clearance: a shot that would pass the cord lower than the requested clearance is hit
# slower (with a higher arc) by this factor, up to this many times.
const NET_CLEARANCE_SPEED_FACTOR: float = 0.9
const NET_CLEARANCE_MAX_ATTEMPTS: int = 8
# Steps that lower a shot meant to hit the net (see lowered_into_net).
const NET_MISS_ITERATIONS: int = 3
## How far (m) off its height a lob may be
const LOB_APEX_TOLERANCE: float = 0.1
## A trajectory prediction ends after this many bounces since the last stroke
const PREDICTED_BOUNCES: int = 3


## Simulated ball state for one step.
class State:
	var position: Vector3
	var velocity: Vector3
	var spin: Vector3
	var rolling: bool = false
	## Wind (m/s) the ball flies through
	var wind: Vector3 = Vector3.ZERO

	func _init(
		p_position: Vector3,
		p_velocity: Vector3,
		p_spin: Vector3,
		p_rolling: bool,
		p_wind: Vector3 = Vector3.ZERO
	) -> void:
		position = p_position
		velocity = p_velocity
		spin = p_spin
		rolling = p_rolling
		wind = p_wind


## Flight of an aimed ball until it first lands (see _fly).
class Flight:
	## Where the ball lands, after how many seconds and with which velocity
	var landing: Vector3
	var time: float = 0.0
	var velocity: Vector3
	## Velocity it was hit with
	var start_velocity: Vector3
	## Highest point (m)
	var apex: float
	## How far above the net cord (m) the ball passes: INF if it lands before the net, negative if
	## it would hit the net
	var net_clearance: float = INF


## What the ball bounces on
var surface: CourtSurface = CourtSurface.current
## The weather it flies in: the wind and the thinner or thicker air
var conditions: MatchConditions = MatchConditions.current
var initial_position: Vector3
var initial_velocity: Vector3
## Last predicted trajectory of the ball itself (see predict_trajectory)
var trajectory: Array[TrajectoryStep] = []

# x: sidespin, y: topspin/backspin - 1.0 heavy top spin, -1.0 heavy underspin
var spin: Vector3 = Vector3.ZERO
## Ground contacts since the last stroke; predicted trajectory steps count on from it.
var bounces_since_stroke: int = 0
## Where the ball last touched the ground
var last_bounce_position: Vector3 = Vector3.ZERO
## Velocity the ball met the ground or the net with last
var impact: Vector3 = Vector3.ZERO
## Spin it had then (see `spin`)
var impact_spin: Vector3 = Vector3.ZERO
## Seconds the AI reacts late to the last stroke (a disguised drop shot)
var reaction_delay: float = 0.0
## How fast time passes for the ball since the last stroke: below 1 it flies the same way more
## slowly (to the opponent of an online match, see OnlineLink)
var flight_rate: float = 1.0
var _rolling: bool = false
var _air_density: float = conditions.air_density()
## What the last trajectory was predicted from: everybody on court asks for it, often several times
## in the same frame
var _predicted_from: Array = []
## How the ball turns (rad/s, world axis), for its look only
var _angular_velocity: Vector3 = Vector3.ZERO


func _ready() -> void:
	set_meta("logger_name", "Ball")
	velocity = initial_velocity
	global_position = initial_position
	reset_physics_interpolation()
	_angular_velocity = _spin_angular_velocity(velocity, spin)
	for group in ["Ground", "Net", "Players"]:
		for body in get_tree().get_nodes_in_group(group):
			add_collision_exception_with(body)


func _physics_process(delta: float) -> void:
	delta *= flight_rate
	var state := State.new(global_position, velocity, spin, _rolling, conditions.wind_now())
	var velocity_before: Vector3 = velocity
	var spin_before: Vector3 = spin
	var event: StepEvent = _simulate_step(state, delta)
	if event != StepEvent.NONE:
		impact = velocity_before
		impact_spin = spin_before

	# Walls are the only obstacles left to the physics engine.
	var collision: KinematicCollision3D = move_and_collide(state.position - global_position)
	if collision:
		state.velocity = state.velocity.bounce(collision.get_normal()) * WALL_BOUNCE_RETENTION

	velocity = state.velocity
	spin = state.spin
	_rolling = state.rolling
	_turn(event, collision != null, delta)

	if collision:
		on_wall.emit(velocity_before.length())
	match event:
		StepEvent.BOUNCED, StepEvent.ROLLING_STARTED:
			bounces_since_stroke += 1
			last_bounce_position = global_position
			on_ground.emit()
		StepEvent.HIT_NET:
			on_net.emit()
			struck_net.emit(global_position, impact)
		StepEvent.CLIPPED_NET_CORD:
			on_net_cord.emit()
			struck_net.emit(global_position, impact * CORD_IMPACT_SHARE)


## Applies a stroke to the ball with given velocity and spin; the AI reacts `delay` seconds late
## to it.
func apply_stroke(stroke_velocity: Vector3, spin_amount: Vector3, delay: float) -> void:
	reaction_delay = delay
	flight_rate = 1.0
	spin = spin_amount.clamp(-Vector3.ONE, Vector3.ONE)
	velocity = stroke_velocity
	_rolling = false
	bounces_since_stroke = 0
	_angular_velocity = _spin_angular_velocity(velocity, spin)


## Updates how the ball turns after a step with `event` and turns it: it keeps its spin in the
## air, grips the court on a bounce and rolls on the ground.
func _turn(event: StepEvent, hit_wall: bool, delta: float) -> void:
	if _rolling:
		_angular_velocity = _rolling_angular_velocity(velocity)
	else:
		match event:
			StepEvent.BOUNCED:
				_angular_velocity = _angular_velocity.lerp(
					_rolling_angular_velocity(velocity), BOUNCE_ROLL_GRIP
				)
			StepEvent.HIT_NET, StepEvent.CLIPPED_NET_CORD:
				_angular_velocity *= NET_SPIN_RETENTION
			_:
				_angular_velocity /= 1.0 + AIR_SPIN_DECAY * delta
		if hit_wall:
			_angular_velocity *= WALL_BOUNCE_RETENTION

	var rate: float = _angular_velocity.length()
	if rate > 0.001:
		global_rotate(_angular_velocity / rate, minf(rate * delta, MAX_VISUAL_ROTATION_PER_FRAME))


## Angular velocity (rad/s) of a ball flying with `base_velocity` and `spin_value`: topspin
## turns its top forward, backspin backward, and sidespin turns it about the vertical axis
## (the turning that makes the spin forces of _compute_spin_force). Faster balls turn faster.
func _spin_angular_velocity(base_velocity: Vector3, spin_value: Vector3) -> Vector3:
	return (
		(_sidespin_direction(base_velocity) * spin_value.y + Vector3.UP * spin_value.x)
		* spin_rate(base_velocity.length())
	)


## How fast (rad/s) a ball with full spin turns that flies at `speed` (m/s).
static func spin_rate(speed: float) -> float:
	return SPIN_RATE_MAX * lerpf(SPIN_RATE_SLOW_SHARE, 1.0, minf(speed / SPIN_RATE_FULL_SPEED, 1.0))


## Angular velocity (rad/s) of a ball rolling on the ground with `base_velocity`.
static func _rolling_angular_velocity(base_velocity: Vector3) -> Vector3:
	return Vector3.UP.cross(Vector3(base_velocity.x, 0.0, base_velocity.z)) / RADIUS


## Height of the net cord at `x`, or -INF outside the net posts.
static func net_height(x: float) -> float:
	if absf(x) > NET_HALF_WIDTH:
		return -INF
	return lerpf(NET_CENTER_HEIGHT, NET_POST_HEIGHT, absf(x) / NET_HALF_WIDTH)


## Advances `state` by `delta`: flight with gravity, spin and drag, ground bounces and
## rolling, and the net. Shared by the ball and its trajectory prediction.
func _simulate_step(state: State, delta: float) -> StepEvent:
	if state.rolling:
		_roll(state, delta)
		return StepEvent.NONE

	var previous_position: Vector3 = state.position
	state.velocity = _advance_velocity(state.velocity, state.spin, state.wind, delta)
	state.position += state.velocity * delta

	var net_event: StepEvent = _collide_with_net(state, previous_position)
	if net_event != StepEvent.NONE:
		return net_event

	if state.position.y < RADIUS:
		return _touch_ground(state)
	return StepEvent.NONE


## The air slows the ball toward the speed of the wind. In thin air it does so less, and the spin
## grips it less. Spin acts more on fast balls. Runs hundreds of times to aim a shot, so it does
## its sums itself rather than calling others.
func _advance_velocity(
	base_velocity: Vector3, spin_value: Vector3, wind: Vector3, delta: float
) -> Vector3:
	var next_velocity: Vector3 = base_velocity
	next_velocity.y -= GRAVITY * delta
	if spin_value != Vector3.ZERO:
		var grip: float = minf(base_velocity.length() / 40.0, 1.0) * _air_density * delta
		next_velocity += (
			_sidespin_direction(base_velocity) * (spin_value.x * SIDESPIN_ACCEL_MAX * grip)
		)
		next_velocity.y -= (
			spin_value.y * grip * (TOPSPIN_ACCEL_MAX if spin_value.y > 0.0 else BACKSPIN_ACCEL_MAX)
		)
	var through_air: Vector3 = next_velocity - wind
	return wind + through_air / (1.0 + AIR_DRAG * _air_density * through_air.length() * delta)


## Horizontal direction a positive sidespin pushes the ball (to the hitter's left).
func _sidespin_direction(base_velocity: Vector3) -> Vector3:
	var horizontal := Vector3(base_velocity.x, 0.0, base_velocity.z)
	if horizontal.length_squared() <= 0.0001:
		return Vector3.RIGHT
	return Vector3(horizontal.z, 0.0, -horizontal.x).normalized()


func _touch_ground(state: State) -> StepEvent:
	state.position.y = RADIUS
	var impact_speed: float = -state.velocity.y
	if impact_speed < ROLL_SPEED_THRESHOLD:
		state.velocity.y = 0.0
		state.spin = Vector3.ZERO
		state.rolling = true
		return StepEvent.ROLLING_STARTED

	var horizontal := Vector3(state.velocity.x, 0.0, state.velocity.z)
	var forward: Vector3 = horizontal.normalized() if horizontal.length() > 0.01 else Vector3.ZERO
	var side: Vector3 = _sidespin_direction(state.velocity)
	# Slow balls carry less spin into the bounce.
	var kick_factor: float = minf(horizontal.length() / SPIN_KICK_FULL_SPEED, 1.0)
	horizontal *= surface.speed_retention
	horizontal += forward * state.spin.y * surface.forward_kick * kick_factor
	horizontal += side * state.spin.x * surface.side_kick * kick_factor

	var upward: float = impact_speed * surface.restitution(impact_speed, state.spin.y)
	state.velocity = Vector3(horizontal.x, upward, horizontal.z)
	state.spin *= SPIN_RETENTION_ON_BOUNCE
	return StepEvent.BOUNCED


func _roll(state: State, delta: float) -> void:
	var speed: float = state.velocity.length()
	if speed > 0.0:
		state.velocity *= maxf(speed - surface.roll_deceleration * delta, 0.0) / speed
	state.position += state.velocity * delta
	state.position.y = RADIUS


## Handles the ball crossing the net plane during the last step: it either clears the net,
## clips the cord and dribbles over slowed down, or runs into the net and drops back.
func _collide_with_net(state: State, previous_position: Vector3) -> StepEvent:
	if previous_position.z * state.position.z > 0.0 or previous_position.z == 0.0:
		return StepEvent.NONE

	var crossing: float = previous_position.z / (previous_position.z - state.position.z)
	var crossing_point: Vector3 = previous_position.lerp(state.position, crossing)
	var cord: float = net_height(crossing_point.x)
	if crossing_point.y - RADIUS >= cord:
		return StepEvent.NONE

	if crossing_point.y + RADIUS * 0.5 >= cord:
		# Clips the cord: pops up a little and dribbles over.
		state.velocity *= NET_CORD_SPEED_RETENTION
		state.velocity.y = absf(state.velocity.y) * 0.5 + 0.5
		state.spin = Vector3.ZERO
		return StepEvent.CLIPPED_NET_CORD

	# Runs into the net: stays on the hitter's side and drops.
	var hitter_side: float = signf(previous_position.z)
	state.position = Vector3(crossing_point.x, crossing_point.y, hitter_side * (RADIUS + 0.01))
	state.velocity = Vector3(
		state.velocity.x * 0.3, minf(state.velocity.y, 0.0) * 0.3, -state.velocity.z * NET_REBOUND
	)
	state.spin = Vector3.ZERO
	return StepEvent.HIT_NET


## Velocity that makes a ball with the given spin land on `target_position`, passing over the
## net cord with at least `net_clearance` meters to spare: the forward speed starts at
## `velocity_z0` and is lowered (for a higher arc) until the ball clears the net, like a player
## would play a safer, loopier shot.
func calculate_velocity(
	start_position: Vector3,
	target_position: Vector3,
	velocity_z0: float,
	spin_value: Vector3,
	net_clearance: float
) -> Vector3:
	var shot_velocity: Vector3 = _first_guess(start_position, target_position, velocity_z0)
	var flight: Flight = null
	for attempt in NET_CLEARANCE_MAX_ATTEMPTS + 1:
		if attempt > 0:
			shot_velocity = _guess_from(
				flight,
				start_position,
				target_position,
				shot_velocity.z * NET_CLEARANCE_SPEED_FACTOR
			)
		flight = _solve_velocity(start_position, target_position, shot_velocity, spin_value)
		shot_velocity = flight.start_velocity
		if flight.net_clearance >= net_clearance:
			break
	return shot_velocity


## Velocity of a lob that rises to `apex_height` (m) and lands on `target_position`: the speed
## upward is corrected by the height it reaches, the speed along the court by where it lands.
func calculate_lob_velocity(
	start_position: Vector3, target_position: Vector3, apex_height: float, spin_value: Vector3
) -> Vector3:
	var travel: Vector3 = target_position - start_position
	var rise: float = maxf(apex_height - start_position.y, 0.5)
	var seconds: float = sqrt(2.0 * rise / GRAVITY) + sqrt(2.0 * apex_height / GRAVITY)
	var lob_velocity := Vector3(travel.x / seconds, sqrt(2.0 * GRAVITY * rise), travel.z / seconds)
	for _iteration in VELOCITY_SOLVER_MAX_ITERATIONS:
		var flight: Flight = _fly(start_position, lob_velocity, spin_value)
		var risen: float = maxf(flight.apex - start_position.y, 0.1)
		var error: Vector3 = target_position - flight.landing
		error.y = 0.0
		if absf(risen - rise) < LOB_APEX_TOLERANCE and error.length() < VELOCITY_SOLVER_TOLERANCE:
			break
		lob_velocity += error / flight.time
		# The height goes with the square of the speed.
		lob_velocity.y *= sqrt(rise / risen)
	return lob_velocity


## `shot_velocity` of a ball hit from here, aimed lower so that it hits the net `depth` (m) below
## the cord.
func lowered_into_net(shot_velocity: Vector3, spin_value: Vector3, depth: float) -> Vector3:
	var lowered: Vector3 = shot_velocity
	var seconds_to_net: float = absf(position.z / shot_velocity.z)
	for _iteration in range(NET_MISS_ITERATIONS):
		var clearance: float = _fly(position, lowered, spin_value).net_clearance
		if clearance == INF:
			break
		lowered.y -= (clearance + depth) / seconds_to_net
	return lowered


## Velocity that takes a ball from `start_position` to `target_position` with the forward speed
## `velocity_z`, without air and spin.
static func _first_guess(
	start_position: Vector3, target_position: Vector3, velocity_z: float
) -> Vector3:
	var travel: Vector3 = target_position - start_position
	var seconds: float = maxf(absf(travel.z), 0.1) / absf(velocity_z)
	return Vector3(travel.x / seconds, travel.y / seconds + 0.5 * GRAVITY * seconds, velocity_z)


## The same with another forward speed than `solved`, which reaches the target already: the
## corrections it needed for the air and the spin fit the new speed too.
static func _guess_from(
	solved: Flight, start_position: Vector3, target_position: Vector3, velocity_z: float
) -> Vector3:
	var solved_velocity: Vector3 = solved.start_velocity
	return (
		_first_guess(start_position, target_position, velocity_z)
		+ solved_velocity
		- _first_guess(start_position, target_position, solved_velocity.z)
	)


## Flight that lands on `target_position` with the forward speed of `first_guess`. The sideways
## speed is corrected by the landing error over the flight time; the vertical speed by the landing
## depth error over the depth gained per m/s of it: the longer the flight and the flatter the ball
## comes down, the more.
func _solve_velocity(
	start_position: Vector3, target_position: Vector3, first_guess: Vector3, spin_value: Vector3
) -> Flight:
	var start_velocity: Vector3 = first_guess
	var flight: Flight = null
	for _iteration in VELOCITY_SOLVER_MAX_ITERATIONS:
		flight = _fly(start_position, start_velocity, spin_value)
		var error_x: float = target_position.x - flight.landing.x
		var error_z: float = target_position.z - flight.landing.z
		if absf(error_x) < VELOCITY_SOLVER_TOLERANCE and absf(error_z) < VELOCITY_SOLVER_TOLERANCE:
			break

		start_velocity.x += error_x / maxf(flight.time, 0.05)
		var depth_per_vy: float = flight.velocity.z * flight.time / maxf(-flight.velocity.y, 0.5)
		if absf(depth_per_vy) > 0.01:
			start_velocity.y += clampf(
				error_z / depth_per_vy, -VELOCITY_SOLVER_MAX_STEP, VELOCITY_SOLVER_MAX_STEP
			)
	return flight


## Velocity that takes a ball without spin from `start_position` to `target_position` in
## `seconds` (e.g. a serve toss), flying as the ball does: each iteration corrects the velocity
## by the miss over the flight time.
func velocity_to_reach(
	start_position: Vector3, target_position: Vector3, seconds: float
) -> Vector3:
	var time_step: float = 1.0 / Engine.physics_ticks_per_second
	var steps: int = maxi(roundi(seconds / time_step), 1)
	var flight_time: float = steps * time_step
	var start_velocity: Vector3 = (
		(target_position - start_position) / flight_time + Vector3.UP * 0.5 * GRAVITY * flight_time
	)
	for _iteration in range(VELOCITY_SOLVER_MAX_ITERATIONS):
		var state := State.new(
			start_position, start_velocity, Vector3.ZERO, false, conditions.judged_wind()
		)
		for _step in steps:
			state.velocity = _advance_velocity(state.velocity, state.spin, state.wind, time_step)
			state.position += state.velocity * time_step
		var miss: Vector3 = target_position - state.position
		if miss.length() < VELOCITY_SOLVER_TOLERANCE * 0.1:
			break
		start_velocity += miss / flight_time
	return start_velocity


## Whether the ball has stopped bouncing.
func is_rolling() -> bool:
	return _rolling


## Whether the ball flies away from `point` along the length of the court.
func is_moving_away_from(point: Vector3) -> bool:
	return (global_position.z - point.z) * velocity.z > 0.0


## How far (m) the ball passes from `point` while it flies for `seconds` around now.
func passing_distance(point: Vector3, seconds: float) -> float:
	var travel: Vector3 = velocity * seconds
	var closest: Vector3 = Geometry3D.get_closest_point_to_segment(
		point, global_position - travel, global_position + travel
	)
	return closest.distance_to(point)


## Where the ball will be in `seconds`, by its predicted trajectory.
func position_in(seconds: float) -> Vector3:
	var previous_point: Vector3 = global_position
	var previous_time: float = 0.0
	for step in predict_trajectory():
		if step.time >= seconds:
			return previous_point.lerp(step.point, inverse_lerp(previous_time, step.time, seconds))
		previous_point = step.point
		previous_time = step.time
	return previous_point


## Predicts the ball's trajectory with the same simulation the ball runs (walls excluded) and
## keeps it in `trajectory`. Step bounces count since the last stroke.
func predict_trajectory(
	steps: int = GameConstants.TRAJECTORY_PREDICTION_STEPS,
	time_step: float = GameConstants.TRAJECTORY_TIME_STEP
) -> Array[TrajectoryStep]:
	var wind: Vector3 = conditions.wind_now()
	var predicted_from: Array = [
		global_position,
		velocity,
		spin,
		_rolling,
		bounces_since_stroke,
		wind,
		surface,
		steps,
		time_step,
		flight_rate
	]
	if predicted_from != _predicted_from:
		_predicted_from = predicted_from
		var state := State.new(global_position, velocity, spin, _rolling, wind)
		trajectory = _simulate(state, steps, time_step)
	return trajectory


## Points a ball hit from `start_position` flies through, one every `interval` seconds until it
## touches the ground or the net, and the one there.
func flight_points(
	start_position: Vector3, start_velocity: Vector3, spin_value: Vector3, interval: float
) -> PackedVector3Array:
	var points := PackedVector3Array()
	var state := State.new(start_position, start_velocity, spin_value, false, conditions.wind_now())
	var until_next: float = 0.0
	var time_step: float = GameConstants.TRAJECTORY_TIME_STEP
	for _step in int(TRAJECTORY_MAX_TIME / time_step):
		if until_next <= 0.0:
			points.append(state.position)
			until_next += interval
		until_next -= time_step
		if _simulate_step(state, time_step) != StepEvent.NONE:
			break
	points.append(state.position)
	return points


## Where the ball bounces first since the last stroke, null if it is not predicted to.
func landing_point() -> Variant:
	for step in predict_trajectory():
		if step.bounces > 0:
			return step.point
	return null


## Flight of a ball launched from `start_position` until it first lands, ignoring the net, as the
## player who aims it expects it: they allow for the wind only in part (see MatchConditions). Flies
## like the ball itself (see _simulate_step), but keeps only what aiming needs.
func _fly(start_position: Vector3, start_velocity: Vector3, spin_value: Vector3) -> Flight:
	var flight := Flight.new()
	flight.start_velocity = start_velocity
	flight.apex = start_position.y
	var wind: Vector3 = conditions.judged_wind()
	var point: Vector3 = start_position
	var previous: Vector3 = point
	var current: Vector3 = start_velocity
	var steps: int = 0
	while steps < TRAJECTORY_MAX_STEPS:
		steps += 1
		previous = point
		current = _advance_velocity(current, spin_value, wind, TRAJECTORY_SIMULATION_DT)
		point += current * TRAJECTORY_SIMULATION_DT
		if point.y > flight.apex:
			flight.apex = point.y
		if previous.z * point.z <= 0.0 and previous.z != 0.0 and flight.net_clearance == INF:
			var crossing: Vector3 = previous.lerp(point, previous.z / (previous.z - point.z))
			flight.net_clearance = crossing.y - RADIUS - net_height(crossing.x)
		if point.y < RADIUS:
			break
	flight.velocity = current
	flight.landing = point
	flight.time = steps * TRAJECTORY_SIMULATION_DT
	if point.y < RADIUS and previous.y > point.y:
		# The ball bounces at the end of the step in which it comes down, half a step after it
		# touches the ground on average. Landing exactly there makes the landing change smoothly
		# with the velocity, so aiming finds the target at once.
		var touch: float = clampf(inverse_lerp(previous.y, point.y, RADIUS), 0.0, 1.0)
		flight.landing = previous.lerp(point, touch + 0.5)
	return flight


## Runs the simulation from `state` for up to `steps` steps; stops when the ball comes to rest or
## has bounced PREDICTED_BOUNCES times since the last stroke, at least once from now.
func _simulate(state: State, steps: int, time_step: float) -> Array[TrajectoryStep]:
	var simulated: Array[TrajectoryStep] = []
	var bounces: int = bounces_since_stroke
	var last_bounce: int = maxi(PREDICTED_BOUNCES, bounces + 1)
	for step_index in steps:
		var event: StepEvent = _simulate_step(state, time_step)
		if event == StepEvent.BOUNCED or event == StepEvent.ROLLING_STARTED:
			bounces += 1
		var seconds: float = (step_index + 1) * time_step / flight_rate
		simulated.append(TrajectoryStep.new(state.position, seconds, bounces))
		if bounces >= last_bounce:
			break
		if state.velocity.length() < GameConstants.TRAJECTORY_STOP_VELOCITY_THRESHOLD:
			break
	return simulated
