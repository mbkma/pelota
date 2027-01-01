## A ball kid, a boy or a girl, beside the court: waits in its place, runs for the ball after a
## point, picks it up and carries it back. While it waits it follows the ball in play with its head
## and eyes. It moves on the same animations as the players (see Model).
class_name BallKid
extends Node3D

enum State { WAITING, FETCHING, PICKING_UP, RETURNING }

const PICK_UP_MARKER: StringName = &"grab"
## Where it looks without a ball in play: the middle of the court
const COURT_LOOK_TARGET: Vector3 = Vector3(0.0, 1.0, 0.0)

@export var body: PackedScene
@export var appearance: PlayerAppearance
## Gesture it waits in
@export var waiting_gesture: StringName = &"stand_by"
@export var pick_up_gesture: StringName = &"pick_up"
@export_group("Running")
@export_range(1.0, 7.0, 0.1, "suffix:m/s") var run_speed: float = 4.6
@export_range(1.0, 12.0, 0.1, "suffix:m/s²") var acceleration: float = 6.0
## How far from the ball it stops to pick it up
@export_range(0.1, 1.0, 0.01, "suffix:m") var pick_up_distance: float = 0.42

var _state: State = State.WAITING
var _ball: Ball
## Ball in play it follows with its head, null while there is none
var _watched_ball: Ball
var _velocity: Vector3 = Vector3.ZERO
var _home: Transform3D
var _pick_up_left: float = 0.0

@onready var _model: Model = $Model


func _ready() -> void:
	_home = global_transform
	_model.load_body(body)
	var kit: KitDesign = GlobalGameData.venue().ball_kid_kit
	if kit:
		appearance = appearance.duplicate()
		appearance.kit = kit
	_model.load_appearance(appearance)
	_model.load_handedness(false)
	_model.racket.hide()
	place()


func _physics_process(delta: float) -> void:
	match _state:
		State.WAITING:
			_model.watched_point = (
				_watched_ball.global_position
				if is_instance_valid(_watched_ball)
				else COURT_LOOK_TARGET
			)
		State.FETCHING:
			_fetch(delta)
		State.PICKING_UP:
			_pick_up(delta)
		State.RETURNING:
			_model.watched_point = null
			_run_to(_home.origin, delta)
			if global_position.distance_to(_home.origin) < 0.12:
				_wait_in_place()


## Follows `ball` with its head while it waits; null when no ball is in play.
func follow_ball(ball: Ball) -> void:
	_watched_ball = ball


func is_waiting() -> bool:
	return _state == State.WAITING


## Whether it waits where it belongs, in its pose.
func is_in_place() -> bool:
	return (
		is_waiting()
		and global_position.is_equal_approx(_home.origin)
		and _model.animator.get_gesture() == waiting_gesture
	)


## Runs for `ball`, which no longer counts.
func fetch(ball: Ball) -> void:
	_ball = ball
	_state = State.FETCHING
	_model.animator.stop_gesture()


## Puts the kid in its place at once, whatever it was doing.
func place() -> void:
	_ball = null
	_wait_in_place(0.0)
	reset_physics_interpolation()


func _fetch(delta: float) -> void:
	if not is_instance_valid(_ball):
		_state = State.RETURNING
		return
	var spot: Vector3 = _ball.global_position
	spot.y = global_position.y
	# It meets a ball still rolling where that will be.
	var rolling := Vector3(_ball.velocity.x, 0.0, _ball.velocity.z)
	var distance: float = global_position.distance_to(spot)
	spot += rolling * minf(distance / run_speed, 0.6)
	var short_of: Vector3 = global_position - spot
	_model.watched_point = _ball.global_position
	_run_to(spot + short_of.normalized() * pick_up_distance, delta)
	if distance < pick_up_distance + 0.12 and _velocity.length() < 1.2:
		_state = State.PICKING_UP
		_velocity = Vector3.ZERO
		var clip: Animation = _model.animator.get_animation(pick_up_gesture)
		_pick_up_left = clip.length
		_model.animator.play_gesture(pick_up_gesture, 1, 0.12)


func _pick_up(delta: float) -> void:
	_move(delta)
	var clip: Animation = _model.animator.get_animation(pick_up_gesture)
	var before: float = clip.length - _pick_up_left
	_pick_up_left -= delta
	var grab: float = clip.get_marker_time(PICK_UP_MARKER)
	if before < grab and clip.length - _pick_up_left >= grab:
		_model.hold_ball(true)
		if is_instance_valid(_ball):
			_ball.queue_free()
	if _pick_up_left <= 0.0:
		_state = State.RETURNING


## Runs toward `spot`, braking in time.
func _run_to(spot: Vector3, delta: float) -> void:
	var way: Vector3 = spot - global_position
	way.y = 0.0
	var speed: float = minf(run_speed, sqrt(2.0 * acceleration * way.length()))
	_velocity = _velocity.move_toward(way.normalized() * speed, acceleration * delta)
	_move(delta)


func _move(delta: float) -> void:
	global_position += _velocity * delta
	_model.move(_velocity, delta)
	_model.faces_net = false
	var local: Vector3 = global_basis.orthonormalized().inverse() * _velocity
	var speed: float = local.length()
	if speed > 0.3:
		var yaw: float = atan2(-local.x, -local.z)
		_model.turn_to(_model.body_yaw + angle_difference(_model.body_yaw, yaw))


## Waits in its place, taking `seconds` to get into its pose.
func _wait_in_place(seconds: float = 0.35) -> void:
	_state = State.WAITING
	_velocity = Vector3.ZERO
	global_position = _home.origin
	_model.hold_ball(false)
	_model.face_net()
	if seconds > 0.0 or _model.animator.get_gesture() != waiting_gesture:
		_model.animator.play_gesture(waiting_gesture, 1000000, seconds)
