## Main player entity that handles movement, strokes, and AI/human control
class_name Player
extends CharacterBody3D

## Emitted when player successfully hits the ball
signal ball_hit

## Emitted when a stroke animation (swing and follow-through) has finished
signal stroke_finished

## Emitted when the ball is tossed for a serve
signal ball_spawned(ball: Ball)
## Emitted when the swing of a serve begins
signal serve_begun(stroke: Stroke)
## Emitted when another controller took over the player (another device or the AI)
signal controller_changed
## Emitted with the rating of the ball just hit and its quality in [0, 1] (see ShotFeedback)
signal shot_rated(rating: String, quality: float)
## Emitted when a foot starts to slide over the court `at` a point
signal slid(at: Vector3, player_velocity: Vector3)
## Emitted when a foot comes down `at` a point, with the way the player faces
signal stepped(at: Vector3, facing: Vector3)

const DISTANCE_THRESHOLD: float = 0.01
## The ball is only hit if it passes the racket's strings: within this distance (m) of the sweet
## spot where the racket meets it, reached out toward the ball by at most MAX_REACH (m) (_reach).
const RACKET_HEAD_RADIUS: float = 0.15
const MAX_REACH: float = 0.7
## A ball the player cannot get the racket to is not swung at: a swing being prepared is called off
## once the ball is this much (m) farther away than the player reaches.
const GIVE_UP_MARGIN: float = 0.02
## Readiness: a player moving slower than SET_SPEED (m/s) is set for the shot; being set for
## FULL_READINESS_SET_TIME seconds before contact is full readiness.
const SET_SPEED: float = 1.0
const FULL_READINESS_SET_TIME: float = 0.5
## A groundstroke swung while moving faster than this share of move_speed is hit on the run
const RUNNING_STROKE_SPEED_SHARE: float = 0.5
## Readiness: seconds the ball flies toward the player before contact. Below RUSHED_FLIGHT_TIME
## (a hard serve or drive) there is no time to attack, from RELAXED_FLIGHT_TIME on (a slow or
## short ball) there is plenty.
const RUSHED_FLIGHT_TIME: float = 0.75
const RELAXED_FLIGHT_TIME: float = 1.35
## Seconds after contact a player starts recovering, still in the follow-through: in tracking of
## the Australian Open 2019 final the players are back within ~1.3 m of the middle of the court
## by the time the opponent hits.
const RECOVERY_DELAY: float = 0.4
## The swing is only timed once the player is less than this far (m) in front of where it meets
## the ball: before that a lob would still pass over it.
const RUN_BACK_DISTANCE: float = 1.5
## Height (m) by which strokes (by default, see Stroke.net_clearance) and serves pass the net cord
const STROKE_NET_CLEARANCE: float = 0.15
const SERVE_NET_CLEARANCE: float = 0.03
## Gap (m) between the server's front foot and the baseline
const SERVE_LINE_GAP: float = 0.02
## Acceleration (m/s²) of a player walking between the points
const STROLL_ACCELERATION: float = 2.2
## A strolling player looks at the ground this far (m) ahead.
const STROLL_GAZE: float = 10.0
const EYE_HEIGHT: float = 1.65
## A server put to serve at most this far (m) from where it stands steps there
const SERVE_STEP_DISTANCE: float = 0.5
## Phases in which another controller takes over only once the point is over
const CONTROLLER_CHANGE_DEFERRED_PHASES: Array[MatchLifecycleBus.Phase] = [
	MatchLifecycleBus.Phase.SERVING, MatchLifecycleBus.Phase.RALLY
]
## Stamina (share) below which the player starts to breathe heavily, and at which most
const EXHAUSTED: Vector2 = Vector2(0.6, 0.2)
## Seconds before contact in which the body stretches out for a ball the swing would miss, and
## those it takes to come back after it
const REACH_OUT_TIME: float = 0.32
const REACH_BACK_TIME: float = 0.35
## Seconds after contact in which it comes down from a reach up: the swing goes up by itself then
const REACH_DOWN_TIME: float = 0.18
## Largest share of the reach that is taken back in a frame; one that is given up goes back over
## REACH_BACK_TIME
const REACH_BACK_STEP: float = 0.2

## Static player identity/config data (name, handedness, sounds, stats).
@export var player_data: PlayerData
## Base top speed (m/s) running toward the net; sideways and backward are slower (see
## MovementController) and the player's stats scale it.
@export var move_speed: float = 5.6
## Team slot index; picks the input device (or AI) controlling this player.
@export var team_index: int = 0
## Opposing player reference for serve/rally synchronization.
@export var opponent: Player
## Ball scene spawned as the toss ball when serving.
@export var ball_scene: PackedScene
@export var footwork: FootworkModifier
## Maximum stroke playback speed used to reach the ball when the swing starts late.
@export var max_stroke_speed: float = 1.8

## Deceleration rate in m/s² without movement input.
@export var friction: float = 12.0
## Deceleration rate in m/s² once the point is over: the player runs out its last steps.
@export var run_out_friction: float = 5.0
## Base acceleration in m/s² (pros sprint 5 m in ~1.0 s); the player's stats scale it.
@export var acceleration: float = 11.0

## What the player knows about the opponent from their matches before, null for nothing
var study: OpponentStudy
## Current active ball this player tracks and can hit, null once it is gone.
var ball: Ball:
	get:
		return ball if is_instance_valid(ball) else null
## Runtime stat profile: the player's stats affected by stamina and pressure.
var stats: PlayerRuntimeStats
## How much better (in stat points) the player plays than usual (see SeasonEntry)
var form: float = 0.0
## How fresh the player comes on court, in [0, 1] (see PlayerStamina.freshness). Set during a match,
## it goes on that fresh, as in a match played before (see SavedMatch).
var start_freshness: float = 1.0:
	set(value):
		start_freshness = value
		if _stamina:
			_stamina = PlayerStamina.new(stats, value)
## Runtime mental state used by tactical and execution systems.
var mental_state: PlayerMentalState
## Stroke waiting for the ball or being swung until racket contact.
var queued_stroke: Stroke = null

## Where it waits for the opponent's serve
var return_position := ReturnPosition.new(self)
var controller: Controller
## Whom the player looks at between the points (e.g. the opponent at the handshake), null for nobody
var looks_at: Player = null
## Match or training this player plays in; set by the session.
var session: PlaySession
## Positioning quality in [0, 1] of the last ball hit (1 for serves)
var last_positioning_quality: float = 1.0

## Angle bisector visualization data for debug drawing
var bisector_service_line_left: Vector3 = Vector3.ZERO
var bisector_service_line_right: Vector3 = Vector3.ZERO
var bisector_direction: Vector3 = Vector3.ZERO
var opponent_hit_position: Vector3 = Vector3.ZERO

var _movement := MovementController.new()
## Prepares and swings the queued stroke so that it meets the ball
var _swing_timer: SwingTimer
## Seconds until the racket is expected to meet the ball; INF while no contact is predicted.
var _seconds_to_contact: float = INF
var _reach: Vector3 = Vector3.ZERO
## The same as the body shows it, also before the swing starts and after the hit (see
## _stretch_for_ball)
var _shown_reach: Vector3 = Vector3.ZERO
## Share of it the ball asks for, that of a reach given up when it was, and what is left of that
var _reach_share: float = 0.0
var _given_up_share: float = 0.0
var _giving_up: float = 0.0
## Seconds the player has been set (moving slower than SET_SPEED).
var _set_time: float = 0.0
## Seconds the active ball has been flying toward this player.
var _incoming_time: float = 0.0
var _last_consumed_decision: Stroke = null
var _stamina: PlayerStamina
## Whether the player has turned to run backward
var _leg_turn := LegTurn.new()

var _is_replay_mode: bool = false
## Whether the player plays out a stroke after the point ended (see end_point)
var _playing_out: bool = false
## Device the controller plays with; InputDevice.NO_DEVICE_ID for the AI
var _controller_device_id: int = InputDevice.NO_DEVICE_ID
## Whether the player warms up for a match (see WarmUp)
var _is_warming_up: bool = false
## Whether another device takes over once the point is over
var _controller_change_pending: bool = false

@onready var model: Model = $Model
@onready var first_person_camera: PlayerEyes = $FirstPersonCamera
@onready var label_3d: Label3D = $Label3D
@onready var shot_rating_label: ShotRatingLabel = $ShotRatingLabel
@onready var reactions: PlayerReactions = $PlayerReactions
@onready var _stroke_sounds: StrokeSounds = $StrokeSounds
@onready var _gestures: PlayerGestures = $PlayerGestures
@onready var _controller_markers: ControllerMarkers = $ControllerMarkers

@onready var _state_machine: PlayerStateMachine = $PlayerStateMachine
@onready var _lifecycle_bus: MatchLifecycleBus = $MatchLifecycleBus


func _ready() -> void:
	var profile: PlayerStatsProfile = GlobalGameData.stats_of(player_data)
	mental_state = PlayerMentalState.new(profile)
	stats = PlayerRuntimeStats.new(profile, mental_state, form)
	_stamina = PlayerStamina.new(stats, start_freshness)
	label_3d.text = player_data.last_name
	model.load_body(player_data.body)
	model.load_appearance(
		player_data.appearance,
		Outfits.worn_by(player_data, GlobalGameData.venue(), GlobalGameData.night_session)
	)
	first_person_camera.wear(model)
	model.load_stroke_style(player_data.stroke_style)
	model.load_handedness(player_data.is_left_handed())
	_swing_timer = SwingTimer.new(model.animator, max_stroke_speed)
	model.racket.show_design(player_data.racket, player_data.grip_color)
	set_meta("logger_name", player_data.last_name)

	_lifecycle_bus.phase_changed.connect(_on_lifecycle_phase_changed)
	model.animator.stroke_marker_reached.connect(_on_stroke_marker_reached)
	model.animator.stroke_finished.connect(_on_stroke_animation_finished)
	footwork.foot_slid.connect(func(at: Vector3) -> void: slid.emit(at, velocity))
	footwork.foot_landed.connect(
		func(at: Vector3, _speed: float, _acceleration: float) -> void:
			stepped.emit(at, -model.global_basis.z)
	)
	_add_controller()
	GlobalGameData.match_input_devices_changed.connect(_on_match_input_devices_changed)


## The controller of the device controlling the team, the AI without one; in the warm-up everybody's
## is the same.
func _add_controller() -> void:
	_controller_device_id = GlobalGameData.get_match_input_device(team_index)
	if _is_warming_up:
		controller = WarmUpController.new(self)
	elif OnlinePlay.is_remote(team_index):
		controller = RemoteController.new(self)
	elif GlobalGameData.is_human_controlled(team_index):
		controller = HumanController.new(self)
	else:
		controller = AiController.new(self)
	add_child(controller)
	if study and controller is AiController:
		(controller as AiController).recall(study)


## Another device (or the AI) takes over the player: right away between points and while waiting
## to serve, once the point is over during a serve or a rally.
func _on_match_input_devices_changed() -> void:
	_controller_change_pending = (
		GlobalGameData.get_match_input_device(team_index) != _controller_device_id
	)
	var phase: MatchLifecycleBus.Phase = _lifecycle_bus.get_phase()
	if _controller_change_pending and phase not in CONTROLLER_CHANGE_DEFERRED_PHASES:
		_change_controller()


## Starts or ends the warm-up, played by a controller of its own (see WarmUpController). It costs
## no stamina.
func set_warming_up(warming_up: bool) -> void:
	stop()
	_is_warming_up = warming_up
	_stamina = PlayerStamina.new(stats, start_freshness)
	_change_controller()


func _change_controller() -> void:
	_controller_change_pending = false
	var waiting_to_serve: bool = _lifecycle_bus.get_phase() == MatchLifecycleBus.Phase.SERVE_SETUP
	remove_child(controller)
	controller.queue_free()
	_add_controller()
	controller.ball_changed(ball)
	if waiting_to_serve:
		controller.request_serve()
	controller_changed.emit()


## Set player state through dedicated state machine
func _set_state(new_state: PlayerStateMachine.State) -> void:
	_state_machine.transition_to(new_state)


func _process(delta: float) -> void:
	# Before the controller plans where to meet the ball, which depends on the stance.
	model.update_stance(ball)
	controller.update(delta)
	_controller_markers.update(controller)
	_consume_controller_stroke()


## Serves or queues the stroke the controller decided on, once per decision.
func _consume_controller_stroke() -> void:
	var stroke: Stroke = controller.get_stroke()
	if not stroke or stroke == _last_consumed_decision:
		return

	if stroke.stroke_type == Stroke.StrokeType.SERVE:
		serve(stroke)
	elif not queue_stroke(stroke):
		return
	_last_consumed_decision = stroke


## The engine shows the player between its physics steps, so it runs evenly at any frame rate.
func _physics_process(delta: float) -> void:
	_apply_movement(controller.get_move_direction(), delta)
	_update_readiness(delta)
	_update_stroke_timing()
	_stretch_for_ball(delta)


## Request the input handler to initiate a serve
func request_serve() -> void:
	model.hold_ball(true)
	_lifecycle_bus.begin_serve_setup(self)
	controller.request_serve()


## Stop all player actions and clean up state
func stop() -> void:
	_playing_out = false
	cancel_movement()
	cancel_stroke()
	if not _gestures.has_next_ball():
		model.hold_ball(false)
	set_active_ball(null)
	_lifecycle_bus.end_point(self)


## Ends the point for this player. A human player (here or online) with a stroke queued for the ball
## still plays it (the ball no longer counts), as a player hits back a ball that just went out;
## everybody else stops.
func end_point() -> void:
	var is_human: bool = controller is HumanController or controller is RemoteController
	if queued_stroke and is_human and is_instance_valid(ball):
		_playing_out = true
		_lifecycle_bus.end_point(self)
		return
	stop()


## Whether the player plays out a stroke after the point ended (see end_point).
func is_playing_out() -> bool:
	return _playing_out


## Movement System
####################


## Puts the player at a court position facing the net, without any leftover movement.
func place_at(target_position: Vector3) -> void:
	reactions.stop()
	_halt()
	_leg_turn.running_backward = false
	model.face_net()
	global_position = target_position
	rotation.y = PI if target_position.z < 0.0 else 0.0
	reset_physics_interpolation()


## Puts the player in the stance of its serve, the front foot right behind the baseline, whose back
## edge is at `line_position`.
func place_to_serve(line_position: Vector3) -> void:
	var spot: Vector3 = get_serve_spot(line_position)
	var is_there: bool = global_position.distance_to(spot) < SERVE_STEP_DISTANCE
	place_at(spot)
	_gestures.stand_to_serve(not is_there)


## Where the player stands to serve from the baseline's back edge at `line_position`.
func get_serve_spot(line_position: Vector3) -> Vector3:
	var behind: float = SERVE_LINE_GAP + model.get_serve_reach()
	return line_position + Vector3(0.0, 0.0, behind * signf(line_position.z))


## Whether the opponent is about to serve.
func is_awaiting_serve() -> bool:
	return (
		opponent != null
		and (
			opponent.get_lifecycle_bus().get_phase()
			in [MatchLifecycleBus.Phase.SERVE_SETUP, MatchLifecycleBus.Phase.SERVING]
		)
	)


## Drops the movement target and all momentum.
func _halt() -> void:
	_movement.stop()
	velocity = Vector3.ZERO


## Moves in `direction` for `delta` seconds.
func _apply_movement(direction: Vector3, delta: float) -> void:
	_leg_turn.update(global_basis.inverse() * velocity, _state_machine.is_stroke_in_progress())
	var given_velocity: Variant = controller.get_given_velocity(delta)
	if given_velocity != null:
		velocity = given_velocity
		_stamina.set_ratio((controller as RemoteController).stamina)
	else:
		velocity = _movement.tick(
			delta,
			direction,
			_running_facing(),
			stats,
			get_stamina_ratio(),
			move_speed,
			STROLL_ACCELERATION if controller.is_strolling() else acceleration,
			run_out_friction if controller.is_strolling() else friction
		)
	move_and_slide()
	global_position += model.animator.carried_way
	model.animator.carried_way = Vector3.ZERO

	var purpose: LegTurn.Purpose = _movement_purpose()
	model.move(velocity, delta)
	model.watched_point = _watched_point()
	model.faces_net = purpose != LegTurn.Purpose.STROLL
	var yaw: float = _leg_turn.compute_yaw(
		global_basis.inverse() * velocity, purpose, model, _distance_to_go()
	)
	# The stroke itself is played with the hips where its clip has them.
	model.turn_to(yaw * (1.0 - model.animator.stance_share))
	model.shed_sweat(Vector2(velocity.x, velocity.z).length(), get_stamina_ratio(), delta)
	model.exhaustion = clampf(inverse_lerp(EXHAUSTED.x, EXHAUSTED.y, get_stamina_ratio()), 0.0, 1.0)
	if not _state_machine.is_stroke_in_progress():
		if direction.length() > 0:
			_set_state(PlayerStateMachine.State.MOVING)
		else:
			_set_state(PlayerStateMachine.State.IDLE)

	if direction.length_squared() > 0.001:
		_stamina.drain_running(_movement.get_velocity().length() / move_speed, delta)
	else:
		_stamina.recover(delta, _lifecycle_bus.get_phase() != MatchLifecycleBus.Phase.RALLY)


## How far (m) the player still has to go to its movement target, 0 without one (steered by hand).
func _distance_to_go() -> float:
	var target: Variant = _movement.get_target()
	if target == null:
		return 0.0
	return Vector2(target.x - global_position.x, target.z - global_position.z).length()


func _movement_purpose() -> LegTurn.Purpose:
	if controller.is_strolling():
		return LegTurn.Purpose.STROLL
	if queued_stroke != null or _incoming_time > 0.0 or _leg_turn.running_backward:
		return LegTurn.Purpose.CHASE
	return LegTurn.Purpose.RECOVER


## What the player looks at: the ball in play, the server, or strolling the ground ahead.
func _watched_point() -> Variant:
	if looks_at:
		return looks_at.global_position + Vector3.UP * EYE_HEIGHT
	if controller.is_strolling():
		if velocity.length() < 0.5:
			return null
		return global_position + velocity.normalized() * STROLL_GAZE
	if not is_instance_valid(ball):
		return opponent.global_position + Vector3.UP if is_awaiting_serve() else null
	return ball.global_position


## Direction toward the movement target at most at `speed_factor` of the top speed (see
## MovementController.compute_direction).
func compute_move_dir(speed_factor: float = 1.0) -> Vector3:
	_movement.check_and_consume_reached(position, DISTANCE_THRESHOLD)
	return _movement.compute_direction(
		position,
		_running_facing(),
		stats,
		get_stamina_ratio(),
		move_speed,
		speed_factor,
		_seconds_to_contact if queued_stroke else INF,
		queued_stroke != null and model.get_stroke_blend(queued_stroke).is_running()
	)


## Horizontal direction the player runs fastest in: toward the net, or once it has turned to run
## backward, that way.
func _running_facing() -> Vector3:
	if _leg_turn.running_backward:
		return Vector3(velocity.x, 0.0, velocity.z).normalized()
	return _facing()


## Horizontal direction the player faces (toward the net).
func _facing() -> Vector3:
	var facing: Vector3 = -global_basis.z
	facing.y = 0.0
	return facing.normalized()


## Seconds this player needs from a standstill to run to `target` and stop there, at
## `speed_factor` of its top speed (see MovementController.reach_time).
func time_to_reach(target: Vector3, speed_factor: float = 1.0) -> float:
	var offset: Vector3 = target - global_position
	offset.y = 0.0
	return _movement.reach_time(
		offset, _facing(), stats, get_stamina_ratio(), move_speed, acceleration, speed_factor
	)


## Queue a movement to target position
func request_move_to(target: Vector3) -> void:
	_movement.request_move_to(target)


## Cancel all pending movement
func cancel_movement() -> void:
	_movement.cancel()


## Moves to a defensive position RECOVERY_DELAY seconds after contact, still in the
## follow-through, unless the player already moves to meet the next ball by then. After a stretch
## for the ball it takes longer (see StrokeClip.recovery_time).
func move_to_defensive_position(target_position: Vector3) -> void:
	var stroke: StrokeBlend = model.animator.get_stroke()
	var delay: float = maxf(RECOVERY_DELAY, stroke.recovery_time() if stroke else 0.0)
	await get_tree().create_timer(delay, false).timeout
	if queued_stroke:
		return
	request_move_to(target_position)


## Stroke System
##################


## Queue a rally stroke. It is prepared and swung automatically so that the animation's `hit`
## marker coincides with the ball reaching the racket contact point (see SwingTimer).
## Returns false while a swing is already on its way to contact.
func queue_stroke(stroke: Stroke) -> bool:
	if _swing_timer.is_released() or not is_instance_valid(ball):
		return false

	queued_stroke = stroke
	if _state_machine.get_state() != PlayerStateMachine.State.STROKING:
		_set_state(PlayerStateMachine.State.PREPARING_STROKE)
	return true


## Seconds until the racket is expected to meet the ball; INF while no contact is predicted.
func get_seconds_to_contact() -> float:
	return _seconds_to_contact


## Prepares and swings the queued stroke for the ball (see SwingTimer); during the forward swing,
## lets the racket hand reach for a ball the swing would miss.
func _update_stroke_timing() -> void:
	if _swing_timer.is_released():
		_seconds_to_contact = model.animator.seconds_until_marker(PlayerAnimator.HIT_MARKER)
		_stroke_sounds.update_swing(_seconds_to_contact)
		_reach_for_ball()
		return
	if queued_stroke and queued_stroke.stroke_type == Stroke.StrokeType.SERVE:
		_update_serve_timing()
		return
	if not queued_stroke or not is_instance_valid(ball):
		_seconds_to_contact = INF
		_turn_for(controller.get_expected_stroke() if is_instance_valid(ball) else null)
		return

	var swing: StrokeBlend = model.get_stroke_blend(queued_stroke)
	var contact_point: Vector3 = model.get_contact_point(swing)
	if _is_running_back(contact_point):
		_seconds_to_contact = INF
		return
	if ball.is_moving_away_from(contact_point):
		# Ball already passed the contact point: the stroke is too late.
		cancel_stroke()
		return

	var time_to_contact: float = _predict_time_to_contact(contact_point)
	if time_to_contact < 0.0:
		_seconds_to_contact = INF
		return
	# The stroke clock runs on in the next animation frame.
	time_to_contact -= get_process_delta_time()
	_seconds_to_contact = time_to_contact
	if _can_reach(contact_point, time_to_contact):
		_swing_timer.update(swing, time_to_contact)
	else:
		_swing_timer.cancel()
	if _swing_timer.is_released():
		_on_swing_released()


## Turns sideways for a ball coming in before the player has decided how to play it: `stroke` is
## the one it will most likely be (null: none). It waits with the racket back until the ball has
## passed.
func _turn_for(stroke: Stroke) -> void:
	if stroke:
		var swing: StrokeBlend = model.get_stroke_blend(stroke)
		var contact_point: Vector3 = model.get_contact_point(swing)
		var seconds: float = _predict_time_to_contact(contact_point) - get_process_delta_time()
		if seconds > SwingTimer.SHORTEST_SWING and _can_reach(contact_point, seconds):
			_swing_timer.update(swing, maxf(seconds, SwingTimer.SWING_TIME))
			return
	if _swing_timer.is_swinging():
		_swing_timer.cancel()


## Whether the player can still get its racket to the ball in `seconds`, running for it as fast as
## it can: from the swing's contact point `contact_point` it reaches out by at most MAX_REACH.
func _can_reach(contact_point: Vector3, seconds: float) -> bool:
	var way: Vector3 = ball.position_in(seconds) - contact_point
	var sideways := Vector3(way.x, 0.0, way.z)
	var direction: Vector3 = sideways.normalized()
	var top_speed: float = _movement.top_speed(
		direction, _running_facing(), stats, get_stamina_ratio(), move_speed
	)
	var speed: float = minf(velocity.dot(direction) + acceleration * seconds, top_speed)
	var left: float = maxf(sideways.length() - maxf(speed, 0.0) * seconds, 0.0)
	var reach: float = MAX_REACH + RACKET_HEAD_RADIUS
	if _swing_timer.is_swinging():
		reach += GIVE_UP_MARGIN
	return Vector2(left, way.y).length() <= reach


## Whether the player still runs back to where it meets a ball that flies over it (a lob).
func _is_running_back(contact_point: Vector3) -> bool:
	if not queued_stroke.step or _swing_timer.is_swinging():
		return false
	var way: float = (queued_stroke.step.point.z - contact_point.z) * signf(contact_point.z)
	return way > RUN_BACK_DISTANCE


func _on_swing_released() -> void:
	_reach = Vector3.ZERO
	var speed: float = Vector2(velocity.x, velocity.z).length()
	_stroke_sounds.start_swing(queued_stroke, speed >= move_speed * RUNNING_STROKE_SPEED_SHARE)
	_stroke_sounds.update_swing(_seconds_to_contact)
	_set_state(PlayerStateMachine.State.STROKING)


## Reaches (_reach) from the swing's contact point toward the ball at contact, at most MAX_REACH.
func _reach_for_ball() -> void:
	if not is_instance_valid(ball) or not queued_stroke or _seconds_to_contact <= 0.0:
		return
	_reach = _missed_by(_swing_timer.swing)


## From where the racket of `swing` will be at contact to where the ball is then, at most MAX_REACH.
func _missed_by(swing: StrokeBlend) -> Vector3:
	var contact: Vector3 = model.get_contact_point(swing) + _body_travel(_seconds_to_contact)
	return (ball.position_in(_seconds_to_contact) - contact).limit_length(MAX_REACH)


## Shows the reach for the ball: the body stretches out for it before contact and comes back after
## it.
func _stretch_for_ball(delta: float) -> void:
	var share: float = 0.0
	var reach: Vector3 = _shown_reach
	if queued_stroke and queued_stroke.stroke_type != Stroke.StrokeType.SERVE:
		if is_instance_valid(ball) and _seconds_to_contact < REACH_OUT_TIME:
			if _seconds_to_contact > 0.0:
				var swing: StrokeBlend = _swing_timer.swing
				var missed: Vector3 = _missed_by(
					swing if swing else model.get_stroke_blend(queued_stroke)
				)
				# Along its way the ball comes to the racket by itself.
				_shown_reach = missed.slide(ball.velocity.normalized())
				reach = _shown_reach
			share = 1.0 - smoothstep(0.0, REACH_OUT_TIME, _seconds_to_contact)
	elif not queued_stroke:
		var after: float = model.animator.get_seconds_from_contact()
		share = 1.0 - smoothstep(0.0, REACH_BACK_TIME, after)
		if reach.y > 0.0:
			reach.y *= 1.0 - smoothstep(0.0, REACH_DOWN_TIME, after)
		if share >= 1.0:
			# The stroke was called off before contact.
			share = 0.0
	if share < _reach_share - REACH_BACK_STEP:
		_given_up_share = _reach_share
		_giving_up = 1.0
	_reach_share = share
	_giving_up = move_toward(_giving_up, 0.0, delta / REACH_BACK_TIME)
	model.reach_for(reach, maxf(share, _given_up_share * smoothstep(0.0, 1.0, _giving_up)))


## Seconds until the ball crosses the depth (z) of the contact point before its second bounce,
## or -1 if it does not. The contact point moves along with the player running to its target.
func _predict_time_to_contact(contact_point: Vector3) -> float:
	var side: float = signf(ball.global_position.z - contact_point.z)
	var previous_offset: float = ball.global_position.z - contact_point.z
	var previous_time: float = 0.0
	for step in ball.predict_trajectory():
		if step.bounces > 1:
			return -1.0
		var offset: float = step.point.z - (contact_point.z + _body_travel(step.time).z)
		if signf(offset) != side:
			var crossing: float = previous_offset / (previous_offset - offset)
			return lerpf(previous_time, step.time, crossing)
		previous_offset = offset
		previous_time = step.time
	return -1.0


## How far (m) the player moves in `seconds` at its current velocity, at most to its movement
## target.
func _body_travel(seconds: float) -> Vector3:
	var travel := Vector3(velocity.x, 0.0, velocity.z) * seconds
	var target: Variant = _movement.get_target()
	if target == null:
		return travel
	var to_target: Vector3 = target - global_position
	to_target.y = 0.0
	return travel.limit_length(to_target.length())


## Readiness in [0, 1] at contact: how long the player has been set and how much time the
## incoming ball gave; the worse of both counts.
func _readiness() -> float:
	var set_quality: float = clampf(_set_time / FULL_READINESS_SET_TIME, 0.0, 1.0)
	var time_quality: float = clampf(
		(_incoming_time - RUSHED_FLIGHT_TIME) / (RELAXED_FLIGHT_TIME - RUSHED_FLIGHT_TIME), 0.0, 1.0
	)
	return minf(set_quality, time_quality)


func _update_readiness(delta: float) -> void:
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	_set_time = _set_time + delta if horizontal_speed < SET_SPEED else 0.0
	var ball_incoming: bool = (
		is_instance_valid(ball) and ball.velocity.z * signf(global_position.z) > 0.0
	)
	_incoming_time = _incoming_time + delta if ball_incoming else 0.0


func _on_stroke_marker_reached(marker: StringName) -> void:
	if _is_replay_mode:
		return

	match marker:
		PlayerAnimator.TOSS_MARKER:
			# A serve called off after the swing began tosses no ball.
			if queued_stroke:
				_spawn_serve_ball()
		PlayerAnimator.HIT_MARKER:
			# The opponent's computer says whether an online opponent hits (see take_over_hit).
			if controller is not RemoteController:
				_on_stroke_contact()


## Racket reaches the contact point of the swinging stroke.
func _on_stroke_contact() -> void:
	var stroke: Stroke = queued_stroke
	var swing: StrokeBlend = _swing_timer.swing
	if not stroke or not swing:
		return

	var contact_point: Vector3 = model.get_contact_point(swing)
	if stroke.stroke_type == Stroke.StrokeType.SERVE:
		last_positioning_quality = ContactQuality.positioning(
			ball.passing_distance(contact_point, get_physics_process_delta_time())
		)
		_hit_ball(stroke)
		_lifecycle_bus.complete_serve(self)
		return

	if not is_instance_valid(ball):
		cancel_stroke()
		return
	var delta: float = get_physics_process_delta_time()
	if ball.passing_distance(contact_point + _reach, delta) > RACKET_HEAD_RADIUS + Ball.RADIUS:
		cancel_stroke()
		return
	last_positioning_quality = ContactQuality.positioning(
		ball.passing_distance(contact_point, delta)
	)
	ContactQuality.apply(stroke, self, last_positioning_quality, _readiness())
	_hit_ball(stroke)


## Execute ball hit with given stroke
func _hit_ball(stroke: Stroke) -> void:
	if not is_instance_valid(ball):
		cancel_stroke()
		return

	var is_serve: bool = stroke.stroke_type == Stroke.StrokeType.SERVE
	# Spin is defined in [-1, 1]; skill and timing bonuses cannot push it further.
	var spin: Vector3 = stroke.stroke_spin.clamp(-Vector3.ONE, Vector3.ONE)
	var target: Vector3 = MissMargin.tightened(stroke.stroke_target, position, is_serve)
	var stroke_velocity: Vector3
	if stroke.is_lob():
		stroke_velocity = ball.calculate_lob_velocity(
			ball.position, target, stroke.apex_height, spin
		)
	else:
		stroke_velocity = ball.calculate_velocity(
			ball.position,
			target,
			-sign(position.z) * stroke.stroke_power,
			spin,
			SERVE_NET_CLEARANCE if is_serve else stroke.net_clearance
		)
	if stroke.net_miss > 0.0:
		stroke_velocity = ball.lowered_into_net(stroke_velocity, spin, stroke.net_miss)

	ball.apply_stroke(stroke_velocity, spin, stroke.disguise_time)
	_stamina.drain_stroke(stroke)
	_finish_hit(stroke)


## The ball leaves the racket: everybody hears and gets to know it.
func _finish_hit(stroke: Stroke) -> void:
	_stroke_sounds.play_hit(
		stroke,
		player_data.sounds.grunt_flat,
		player_data.sounds.grunt_frequency,
		ball.velocity.length()
	)
	ball_hit.emit()
	cancel_stroke()


## Hits the ball as the opponent of an online match did on its own computer.
func take_over_hit(hit: OnlineHit) -> void:
	var is_serve: bool = hit.stroke.stroke_type == Stroke.StrokeType.SERVE
	if not ball and is_serve:
		# The toss was still to come here.
		var serve_ball: Ball = ball_scene.instantiate()
		serve_ball.initial_position = hit.ball_position
		model.hold_ball(false)
		get_parent().add_child(serve_ball)
		ball_spawned.emit(serve_ball)
	if not ball:
		return
	queued_stroke = hit.stroke
	last_positioning_quality = hit.positioning_quality
	ball.global_position = hit.ball_position
	ball.apply_stroke(hit.ball_velocity, hit.ball_spin, hit.stroke.disguise_time)
	_finish_hit(hit.stroke)
	if is_serve:
		_lifecycle_bus.complete_serve(self)


func get_stamina_ratio() -> float:
	return _stamina.ratio()


## Share of its stamina the player still gets back between the points.
func get_freshness() -> float:
	return _stamina.freshness


## Drop the queued stroke. A swing already playing finishes its animation. With `stays_turned` a
## player who has not swung yet stays turned for the ball as long as it may still play it (see
## _turn_for).
func cancel_stroke(stays_turned: bool = false) -> void:
	_stroke_sounds.cancel_swing()
	queued_stroke = null
	if not stays_turned or _swing_timer.is_released():
		_swing_timer.cancel()
	_seconds_to_contact = INF
	if _state_machine.get_state() == PlayerStateMachine.State.PREPARING_STROKE:
		_set_state(PlayerStateMachine.State.IDLE)


## Execute a serve with given stroke. The serve animation's `toss` marker spawns the ball,
## its `hit` marker hits it. A ball being bounced comes back to the hand first.
func serve(stroke: Stroke) -> void:
	queued_stroke = stroke
	# The last stroke's would show after contact.
	_shown_reach = Vector3.ZERO
	_seconds_to_contact = INF
	_lifecycle_bus.start_serving()
	_set_state(PlayerStateMachine.State.STROKING)
	_start_serve()


## Times the queued serve by its toss.
func _update_serve_timing() -> void:
	if not _swing_timer.is_swinging():
		_start_serve()
		return
	_seconds_to_contact = _swing_timer.update_serve(get_physics_process_delta_time())
	if _seconds_to_contact == INF:
		_seconds_to_contact = model.get_serve_seconds_to_contact()
	elif _swing_timer.is_released():
		_on_swing_released()


## Starts the swing of the queued serve, once the hand has the ball.
func _start_serve() -> void:
	if not model.is_ball_bouncing:
		_swing_timer.prepare_serve(model.get_stroke_blend(queued_stroke))
		serve_begun.emit(queued_stroke)


func _spawn_serve_ball() -> void:
	var serve_ball: Ball = ball_scene.instantiate()
	_swing_timer.toss(model.toss(serve_ball))
	get_parent().add_child(serve_ball)
	ball_spawned.emit(serve_ball)


## Set the active ball for this player
func set_active_ball(b: Ball) -> void:
	# Playing out a stroke after the point ended, the player keeps the ball it hits back.
	if b == null and _playing_out:
		return
	ball = b
	controller.ball_changed(b)


## Called when stroke animation finishes
func _on_stroke_animation_finished() -> void:
	if _is_replay_mode:
		return

	if queued_stroke:
		_set_state(PlayerStateMachine.State.PREPARING_STROKE)
	else:
		_set_state(PlayerStateMachine.State.IDLE)
	stroke_finished.emit()


func apply_replay_frame(
	replay_transform: Transform3D, replay_velocity: Vector3, animation_snapshot: Dictionary
) -> void:
	global_transform = replay_transform
	velocity = replay_velocity
	model.apply_snapshot(animation_snapshot)


func set_replay_mode(enabled: bool) -> void:
	_is_replay_mode = enabled
	_giving_up = 0.0
	_reach_share = 0.0
	model.reach_for(Vector3.ZERO, 0.0)


func set_replay_animation_paused(paused: bool) -> void:
	model.animator.active = not paused


func get_replay_animation_snapshot() -> Dictionary:
	return model.get_snapshot()


func _on_lifecycle_phase_changed(current_phase: MatchLifecycleBus.Phase) -> void:
	controller.on_lifecycle_phase_changed(current_phase)
	if current_phase != MatchLifecycleBus.Phase.POINT_ENDED:
		return
	if _controller_change_pending:
		_change_controller()


## Whether the next shot of this player is the return of a serve.
func is_returning_serve() -> bool:
	return session.is_return_of_serve(self)


func get_lifecycle_bus() -> MatchLifecycleBus:
	return _lifecycle_bus


func get_current_state() -> PlayerStateMachine.State:
	return _state_machine.get_state()


## Current movement target, null while there is none.
func get_movement_target() -> Variant:
	return _movement.get_target()
