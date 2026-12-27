## Base class for player control (human/AI): decides movement and strokes for its player.
@abstract class_name Controller
extends Node

## Farthest (m) a player moves back from where it stands when the ball comes in to meet a
## groundstroke; a deeper ball is taken earlier and higher.
const MAX_RETREAT: float = 1.0
## Time (s) a player wants to be in place before a groundstroke, to set for the swing
const GROUNDSTROKE_SETUP_TIME: float = 0.25
## Lowest ball height (m) a stroke can still reach
const MIN_CONTACT_HEIGHT: float = 0.2
## Farthest (m) a volleying player steps in toward the net to cut the ball off
const VOLLEY_STEP_IN: float = 1.5
## Time (s) a volleying player wants to be in place before contact, to set for the punch
const VOLLEY_SETUP_TIME: float = 0.1
## Latest (s) a player gets to a volley it still goes for: it plays it reaching out on the run
const VOLLEY_LUNGE_TIME: float = 0.25
## Time (s) a player wants to be under the ball before it smashes it
const SMASH_SETUP_TIME: float = 0.25
## A player backs off farther than MAX_RETREAT from a ball that bounces up higher than this (m), as
## far as there is time, and runs after one that lands behind it.
const HIGH_BOUNCE: float = 1.6
## Highest ball (m) a groundstroke reaches
const MAX_GROUNDSTROKE_HEIGHT: float = 1.85
## Covering the court on its own: share of the top speed, distance (m) behind the baseline, and the
## distance (m) from the net from which on a player closes in to volley instead: from around the
## service line it is nearer to the net than to the baseline.
const COVER_SPEED_FACTOR: float = 0.55
const COVER_BEHIND_BASELINE: float = 0.9
const COVER_NET_DEPTH: float = 8.5
## After a point the player watches the ball for STROLL_DELAY seconds, then walks back behind the
## baseline at STROLL_SPEED_FACTOR of its top speed, unless it is within STROLL_MIN_DISTANCE (m):
## to where it plays the next point from.
const STROLL_DELAY: float = 0.6
const STROLL_SPEED_FACTOR: float = 0.25
const STROLL_MIN_DISTANCE: float = 0.6
## Share of the top speed a player walks to its spot at to return a serve
const RETURN_WALK_FACTOR: float = 0.4
const STROLL_BEHIND_BASELINE: float = 1.2
## On its way it walks toward the back fence first, to this far (m) behind the baseline and at least
## STROLL_DETOUR (m) deeper than its spot, and turns around STROLL_TURN_RADIUS (m) before getting
## there.
const STROLL_DEPTH: float = 4.2
const STROLL_DETOUR: float = 1.2
const STROLL_TURN_RADIUS: float = 0.7
## A human direction at most this far (cosine) off the way to the ball runs there; within
## SPOT_RADIUS (m) of the spot the player stays on it whatever the direction.
const SPOT_HEADING: float = 0.5
const SPOT_RADIUS: float = 0.6
## Share of the top speed a human direction still gets passing the ideal position.
const PASSING_SPEED_FACTOR: float = 0.3

const STROKE_STATES: Array[PlayerStateMachine.State] = [
	PlayerStateMachine.State.PREPARING_STROKE, PlayerStateMachine.State.STROKING
]

## Player this controller drives
var player: Player
## Where the player was sent to between the points (see walk_to), null when it goes its own way
var errand: Variant = null


func _init(controlled_player: Player) -> void:
	player = controlled_player


## Update controller state - called by Player each frame
@abstract func update(delta: float) -> void

## Request the controller to initiate a serve
@abstract func request_serve() -> void

## Desired movement direction; its length is the share of the top speed.
@abstract func get_move_direction() -> Vector3

## Stroke the controller wants to play, null if none.
@abstract func get_stroke() -> Stroke


func ball_changed(_ball: Ball) -> void:
	pass


## The opponent hit the ball in play (a serve if `is_serve`).
func watch_shot(_is_serve: bool) -> void:
	pass


## The point is over, `won` by the player or not.
func point_played(_won: bool) -> void:
	pass


## How far (m) to the side (along x) of its usual place, marked by `marker`, the player waits for a
## serve.
func get_return_lean(_marker: Vector3) -> float:
	return 0.0


## Lifecycle callback from the player's lifecycle bus (serve/rally/point phases)
func on_lifecycle_phase_changed(_current_phase: MatchLifecycleBus.Phase) -> void:
	pass


## Whether the point is over and the player walks about.
func is_strolling() -> bool:
	return (
		player.get_lifecycle_bus().get_phase() == MatchLifecycleBus.Phase.POINT_ENDED
		and player.get_current_state() not in STROKE_STATES
	)


## Sends the player walking to `spot` (e.g. to the net after the match), whatever its device says;
## null lets it go its own way again.
func walk_to(spot: Variant) -> void:
	errand = spot
	if spot == null:
		player.cancel_movement()
	else:
		player.request_move_to(spot)


## Walks back behind the baseline after a point, around to where the next one starts if it is on
## this side. Between two serves of a point it only takes the steps to its place.
func stroll_home() -> void:
	await get_tree().create_timer(STROLL_DELAY, false).timeout
	if not is_inside_tree() or not is_strolling() or errand != null:
		return
	var side: float = signf(player.global_position.z)
	var home := Vector3(
		player.global_position.x * 0.5,
		player.global_position.y,
		(GameConstants.COURT_LENGTH_HALF + STROLL_BEHIND_BASELINE) * side
	)
	var next: Variant = player.session.get_next_position(player)
	var session: PlaySession = player.session
	if session.is_serving_again(player) or session.is_serving_again(player.opponent):
		if next != null and next.distance_to(player.global_position) > STROLL_MIN_DISTANCE:
			player.request_move_to(next)
		return
	if next != null and signf(next.z) == side:
		home = next
	var turn := Vector3(
		(player.global_position.x + home.x) * 0.5,
		home.y,
		maxf(GameConstants.COURT_LENGTH_HALF + STROLL_DEPTH, absf(home.z) + STROLL_DETOUR) * side
	)
	player.request_move_to(turn)
	while turn.distance_to(player.global_position) > STROLL_TURN_RADIUS:
		await get_tree().physics_frame
		# Another controller took over or the match was left.
		if not is_inside_tree():
			return
		if not is_strolling() or player.get_movement_target() == null or errand != null:
			return
	if home.distance_to(player.global_position) > STROLL_MIN_DISTANCE:
		player.request_move_to(home)


## Aim marker position; null hides the marker.
func get_aim_marker_position() -> Variant:
	return null


## Where the player should stand to meet the incoming ball, shown by the ideal position
## marker; null hides the marker.
func get_ideal_position() -> Variant:
	return null


## Where the player may stand to meet the incoming ball, from the earliest to the latest contact
## (see ContactWindow), shown by the ideal position marker; empty hides the range.
func get_ideal_range() -> PackedVector3Array:
	return PackedVector3Array()


## Radii (m) of the ellipse the aimed stroke may land in, across (x) and along (y) its flight,
## shown by the aim marker
func get_aim_marker_spread() -> Vector2:
	return Vector2.ONE * BallAimMarker.DEFAULT_RADIUS


## Timing quality in [0, 1] the stroke indicator shows while the stroke button can be used;
## null hides it.
func get_stroke_indicator_quality() -> Variant:
	return null


## Whether the aim marker should be highlighted (e.g. perfectly timed stroke)
func is_aim_marker_highlighted() -> bool:
	return false


## Moves the player to where the racket contact point of `stroke` meets the ball at `step`.
func move_to_contact(step: TrajectoryStep, stroke: Stroke) -> void:
	player.request_move_to(position_for_contact(step, stroke))


## Where the player has to stand so the racket contact point of `stroke` meets the ball at
## `step`.
func position_for_contact(step: TrajectoryStep, stroke: Stroke) -> Vector3:
	var contact_to_body: Vector3 = (
		player.model.get_racket_contact_point(stroke) - player.global_position
	)
	contact_to_body.y = 0.0
	var body_position: Vector3 = step.point - contact_to_body
	body_position.y = player.position.y
	return body_position


## Standard point to meet the incoming ball: a volley if the ball can be taken before the bounce
## in the net zone, otherwise the standard groundstroke contact of `window` (see
## groundstroke_contact_step). Null if the ball does not bounce on this side (`window` is null).
func get_ideal_contact_step(
	trajectory: Array[TrajectoryStep], window: ContactWindow
) -> TrajectoryStep:
	var overhead: TrajectoryStep = _smash_step(trajectory, 1.0)
	if overhead:
		return overhead
	var closest_step: TrajectoryStep = _closest_playable_step(trajectory)
	if closest_step and closest_step.is_volley_contact() and closest_step.is_in_net_zone():
		var intercept: TrajectoryStep = _volley_intercept_step(trajectory, 1.0)
		return intercept if intercept else closest_step
	if not window:
		return null
	return groundstroke_contact_step(trajectory, window, ContactWindow.STANDARD)


## Where the player can meet the ball flying along `trajectory` with a groundstroke, moving back
## at most MAX_RETREAT from where it stands (see ContactWindow); null if the ball does not bounce
## on this side.
func contact_window(trajectory: Array[TrajectoryStep]) -> ContactWindow:
	var depth: float = absf(player.global_position.z)
	var lands_behind: bool = false
	for step in trajectory:
		if step.bounces == 1:
			lands_behind = absf(step.point.z) > depth
			break
	return ContactWindow.create(
		trajectory,
		signf(player.global_position.z),
		func(step: TrajectoryStep) -> bool:
			if lands_behind:
				return true
			var spot: Vector3 = ideal_position_for_step(step)
			if absf(spot.z) <= depth + MAX_RETREAT:
				return true
			return (
				step.point.y > HIGH_BOUNCE
				and player.time_to_reach(spot) <= step.time - GROUNDSTROKE_SETUP_TIME
			)
	)


## Where a player taking the ball at `earliness` meets it in `window`. If the player cannot get
## there and set in time, it takes the ball at the nearest point of the window it can get to; if
## there is none, where it is least late. Null if the ball is past the window.
func groundstroke_contact_step(
	trajectory: Array[TrajectoryStep], window: ContactWindow, earliness: float
) -> TrajectoryStep:
	var candidates: Array[TrajectoryStep] = window.steps_in(trajectory)
	if candidates.is_empty():
		return null
	var preferred_depth: float = window.depth_at(earliness)
	var preferred_index: int = candidates.size() - 1
	for i in candidates.size():
		if absf(candidates[i].point.z) >= preferred_depth:
			preferred_index = i
			break

	var best: TrajectoryStep = null
	var best_offset: int = 0
	var least_late: TrajectoryStep = null
	var least_lateness: float = INF
	for i in candidates.size():
		var step: TrajectoryStep = candidates[i]
		if step.point.y > MAX_GROUNDSTROKE_HEIGHT and i < candidates.size() - 1:
			continue
		var reach_time: float = player.time_to_reach(ideal_position_for_step(step))
		var lateness: float = reach_time - (step.time - GROUNDSTROKE_SETUP_TIME)
		if lateness <= 0.0 and (not best or absi(i - preferred_index) < best_offset):
			best = step
			best_offset = absi(i - preferred_index)
		if lateness < least_lateness:
			least_late = step
			least_lateness = lateness
	return best if best else least_late


## Where the player should stand to meet the ball at `step` with a forehand or backhand
## (whichever side the ball is on).
func ideal_position_for_step(step: TrajectoryStep) -> Vector3:
	var stroke := Stroke.new()
	stroke.step = step
	var to_ball: Vector3 = step.point - player.global_position
	var is_forehand: bool = to_ball.dot(player.model.forehand_direction()) > 0.0
	if step.is_smash_contact():
		stroke.stroke_type = Stroke.StrokeType.SMASH
	elif step.is_volley_contact():
		stroke.stroke_type = (
			Stroke.StrokeType.FOREHAND_VOLLEY if is_forehand else Stroke.StrokeType.BACKHAND_VOLLEY
		)
	else:
		stroke.stroke_type = (
			Stroke.StrokeType.FOREHAND if is_forehand else Stroke.StrokeType.BACKHAND
		)
	return position_for_contact(step, stroke)


## Where a player in the net zone volleys the ball flying along `trajectory`, running at
## `speed_factor` of its top speed: like a net player cutting the ball off, it steps in and meets
## the ball as early as it can be there and set, at most VOLLEY_STEP_IN closer to the net. A ball it
## cannot be set for is met where it is least late, reaching out. Null if the ball cannot be
## volleyed in time.
func _volley_intercept_step(
	trajectory: Array[TrajectoryStep], speed_factor: float
) -> TrajectoryStep:
	var side: float = signf(player.global_position.z)
	var closest_depth: float = maxf(
		absf(player.global_position.z) - VOLLEY_STEP_IN, GameConstants.VOLLEY_MIN_NET_DISTANCE
	)
	var least_late: TrajectoryStep = null
	var least_lateness: float = VOLLEY_LUNGE_TIME
	for step in trajectory:
		if not step.is_volley_contact():
			break
		if signf(step.point.z) != side or not step.is_in_net_zone():
			continue
		if step.point.y < MIN_CONTACT_HEIGHT or step.is_smash_contact():
			continue
		var body_position: Vector3 = ideal_position_for_step(step)
		if absf(body_position.z) < closest_depth:
			continue
		var lateness: float = player.time_to_reach(body_position, speed_factor) - step.time
		if lateness <= -VOLLEY_SETUP_TIME:
			return step
		if lateness < least_lateness:
			least_late = step
			least_lateness = lateness
	return least_late


## Where a player smashes the ball flying along `trajectory`, running at `speed_factor` of its top
## speed: where it drops to the height the racket meets it at. Null if it does not come down that
## high within SMASH_MAX_NET_DISTANCE of the net, or the player does not get under it in time; a
## player already going for the smash (`is_committed`) stays with it.
func _smash_step(
	trajectory: Array[TrajectoryStep], speed_factor: float, is_committed: bool = false
) -> TrajectoryStep:
	var side: float = signf(player.global_position.z)
	var height: float = player.model.get_smash_height()
	var previous_height: float = 0.0
	for step in trajectory:
		if not step.is_volley_contact():
			break
		var is_dropping: bool = step.point.y < previous_height
		previous_height = step.point.y
		if signf(step.point.z) != side or not is_dropping or step.point.y > height:
			continue
		var depth: float = absf(step.point.z)
		if not step.is_smash_contact() or depth > GameConstants.SMASH_MAX_NET_DISTANCE:
			return null
		var spot: Vector3 = ideal_position_for_step(step)
		if absf(spot.z) < GameConstants.VOLLEY_MIN_NET_DISTANCE:
			return null
		if is_committed:
			return step
		var reach_time: float = player.time_to_reach(spot, speed_factor)
		return step if reach_time <= step.time - SMASH_SETUP_TIME else null
	return null


## Playable step of `trajectory` (before the second bounce, high enough to reach) closest to the
## player by Z distance. A ball dying short of the player (e.g. a drop shot) is met at the last
## step it can still be played.
func _closest_playable_step(trajectory: Array[TrajectoryStep]) -> TrajectoryStep:
	var closest_step: TrajectoryStep = null
	for step in trajectory:
		if step.bounces > 1:
			break
		if step.point.y < MIN_CONTACT_HEIGHT:
			continue
		if not closest_step or _z_distance(step) < _z_distance(closest_step):
			closest_step = step
	return closest_step


func _z_distance(step: TrajectoryStep) -> float:
	return absf(step.point.z - player.global_position.z)


## Position at `depth` meters from the net on the bisector of the angle the opponent can play
## into from `opponent_hit_position` (toward both ends of the service line).
func _calculate_angle_bisector_position(opponent_hit_position: Vector3, depth: float) -> Vector3:
	var opponent_xz := Vector3(opponent_hit_position.x, 0, opponent_hit_position.z)
	var opponent_side: float = signf(opponent_xz.z)
	var service_line_z: float = -opponent_side * GameConstants.SERVICE_LINE
	var service_line_left := Vector3(-GameConstants.COURT_WIDTH_HALF, 0, service_line_z)
	var service_line_right := Vector3(GameConstants.COURT_WIDTH_HALF, 0, service_line_z)
	var bisector_direction: Vector3 = (
		(
			(service_line_left - opponent_xz).normalized()
			+ (service_line_right - opponent_xz).normalized()
		)
		. normalized()
	)

	# Shown by the debug drawer
	player.opponent_hit_position = opponent_xz
	player.bisector_service_line_left = service_line_left
	player.bisector_service_line_right = service_line_right
	player.bisector_direction = bisector_direction

	var position_z: float = depth * -opponent_side
	var t: float = (position_z - opponent_xz.z) / bisector_direction.z
	return Vector3(opponent_xz.x + t * bisector_direction.x, 0.0, position_z)


## Heads for the middle of the angles the opponent can play from `target` (see _guided_direction).
func _cover_court(target: Vector3) -> void:
	var depth: float = absf(player.global_position.z)
	if depth > COVER_NET_DEPTH:
		depth = GameConstants.COURT_LENGTH_HALF + COVER_BEHIND_BASELINE
	else:
		depth = minf(depth, GameConstants.NET_POSITION_DEPTH)
	player.move_to_defensive_position(_calculate_angle_bisector_position(target, depth))


## The movement direction `given` by a human; without one the player moves on its own, unless it
## waits for the ball coming in.
func _guided_direction(given: Vector3, is_ball_incoming: bool) -> Vector3:
	if errand != null:
		return _own_move_direction(COVER_SPEED_FACTOR)
	if given != Vector3.ZERO or (is_ball_incoming and not is_strolling()):
		player.cancel_movement()
		player.return_position.leave()
		return _slowed_at_ideal_position(given)
	return _own_move_direction(COVER_SPEED_FACTOR)


## The direction `given` by a human while the player has a spot to meet the ball at: heading there
## it runs to the spot and brakes in time, instead of running past the ball.
func _direction_to_spot(given: Vector3) -> Vector3:
	var spot: Variant = player.get_movement_target()
	if spot == null:
		return given
	var offset: Vector3 = spot - player.global_position
	offset.y = 0.0
	if offset.length() > SPOT_RADIUS and offset.normalized().dot(given.normalized()) < SPOT_HEADING:
		return given
	return player.compute_move_dir(given.length())


## The direction `given` by a human, slowed on its way to the ideal position (at any depth of its
## range) so the player arrives there set; holding on moves it past.
func _slowed_at_ideal_position(given: Vector3) -> Vector3:
	var ideal: Variant = get_ideal_position()
	if ideal == null or given == Vector3.ZERO:
		return given
	var offset: Vector3 = ideal - player.global_position
	var depths: PackedVector3Array = get_ideal_range()
	if depths.size() == 2:
		var near: float = minf(depths[0].z, depths[1].z)
		var far: float = maxf(depths[0].z, depths[1].z)
		offset.z = clampf(player.global_position.z, near, far) - player.global_position.z
	offset.y = 0.0
	if offset.normalized().dot(given.normalized()) < SPOT_HEADING:
		return given
	var stopping_speed: float = sqrt(
		2.0 * MovementController.arrival_deceleration() * offset.length()
	)
	return given.limit_length(maxf(stopping_speed / player.move_speed, PASSING_SPEED_FACTOR))


## Direction toward the player's movement target: walking after a point and before a serve,
## otherwise at `speed_factor` of the top speed.
func _own_move_direction(speed_factor: float) -> Vector3:
	if is_strolling():
		return player.compute_move_dir(STROLL_SPEED_FACTOR)
	if not player.is_awaiting_serve():
		return player.compute_move_dir(speed_factor)
	player.return_position.step_in()
	return player.compute_move_dir(RETURN_WALK_FACTOR)
