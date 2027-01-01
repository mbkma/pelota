## What the player does between its strokes: it waits for a serve in its own way (see ReturnStyle),
## bounces on its toes during a rally, split steps for the opponent's hit, bounces the ball before
## it serves and takes the one for a second serve out of its pocket (see PlayerAnimator's gestures).
class_name PlayerGestures
extends Node

const SPLIT_STEP_ANIMATION: StringName = &"split_step"
const SPLIT_STEP_LAND_MARKER: StringName = &"land"
const TAKE_BALL_ANIMATION: StringName = &"take_ball"
## The hand has the ball from here on.
const TAKE_BALL_MARKER: StringName = &"grab"

@export var player: Player
@export var model: Model
@export var lifecycle_bus: MatchLifecycleBus
@export_group("Waiting for the ball")
## Footwork on the spot during a rally, one after the other: the next one follows each time the
## player has hit the ball. All of them are inputs of WaitSelect in the player's AnimationTree.
@export var rally_waits: Array[StringName] = [&"rally_steps", &"rally_hop", &"rally_shuffle"]
## The same where players do not bounce on their toes (see PlaySession.hops_in_rallies)
@export var practice_waits: Array[StringName] = [&"rally_steps", &"rally_shuffle"]
@export_group("Split step")
## The player hops as the opponent swings and lands this long after the opponent's contact, seeing
## by then where the ball goes.
@export_range(-0.1, 0.3, 0.01, "suffix:s") var land_delay: float = 0.06
## Added to it for a player without any stamina left
@export_range(0.0, 0.4, 0.01, "suffix:s") var tired_land_delay: float = 0.18
## A player running faster than this runs on instead; a slower one goes on stepping under it.
@export_range(0.0, 6.0, 0.1, "suffix:m/s") var split_step_max_speed: float = 2.0
## Setting off faster than this after the landing cuts the split step short.
@export_range(0.0, 6.0, 0.1, "suffix:m/s") var leave_speed: float = 1.0
@export_group("Ball bounce")
## How often the server bounces the ball in a row
@export_range(1, 10) var bounces: int = 4
## Seconds the server stands still before it bounces the ball, and holds it before it does so again
@export_range(0.0, 5.0, 0.05, "suffix:s") var bounce_delay: float = 0.25
## Seconds it takes to get into the stance it bounces the ball in
@export_range(0.05, 1.0, 0.05, "suffix:s") var bounce_fade_in: float = 0.45
@export_range(0.0, 5.0, 0.05, "suffix:s") var bounce_pause: float = 1.6
## Moving slower than this counts as standing still.
@export_range(0.0, 1.0, 0.05, "suffix:m/s") var bounce_max_speed: float = 0.3
@export_group("Next ball")
## Seconds it takes from the end of the serve to reaching for the pocket
@export_range(0.05, 1.0, 0.05, "suffix:s") var take_ball_fade_in: float = 0.3

## Whether the split step for the opponent's next hit is still to come
var _split_step_due: bool = false
## Seconds until the server may bounce the ball (again)
var _bounce_wait: float = 0.0
## How many strokes the player has played: which footwork is next
var _strokes_played: int = 0
var _was_playing_stroke: bool = false
## Whether the player is still to take the ball for another serve out of its pocket
var _next_ball_due: bool = false

@onready var _animator: PlayerAnimator = model.animator


func _ready() -> void:
	lifecycle_bus.phase_changed.connect(_on_phase_changed)


func _physics_process(delta: float) -> void:
	if not player.is_physics_processing():
		# A replay shows the recorded gestures.
		return
	var is_awaiting_serve: bool = player.is_awaiting_serve()
	_animator.ready_stance = is_awaiting_serve or _is_in_phase(MatchLifecycleBus.Phase.RALLY)
	if is_awaiting_serve:
		_animator.waiting_animation = player.player_data.return_style.waiting_animation
	elif _animator.ready_stance:
		_animator.waiting_animation = _rally_wait()
	_update_split_step()
	if _is_in_phase(MatchLifecycleBus.Phase.SERVE_SETUP):
		_update_bounce(delta)
	elif _next_ball_due and not _is_playing_stroke():
		_next_ball_due = false
		_animator.play_gesture(TAKE_BALL_ANIMATION, 1, take_ball_fade_in, true, true)
	elif has_next_ball():
		model.hold_ball(true)


## Whether the player has taken the ball for the next serve.
func has_next_ball() -> bool:
	return (
		_animator.get_gesture() == TAKE_BALL_ANIMATION
		and (
			_animator.get_gesture_time()
			>= _animator.get_animation(TAKE_BALL_ANIMATION).get_marker_time(TAKE_BALL_MARKER)
		)
	)


## The server takes the stance it bounces the ball and starts its serve in: right away with
## `at_once` (it is put there), otherwise stepping into it.
func stand_to_serve(at_once: bool) -> void:
	_animator.hold_gesture(model.serve_bounce, 0.0 if at_once else bounce_fade_in)


## The footwork the player waits for the next ball with. It changes as a stroke begins, when none of
## it is seen.
func _rally_wait() -> StringName:
	var is_playing_stroke: bool = _is_playing_stroke()
	if is_playing_stroke and not _was_playing_stroke:
		_strokes_played += 1
	_was_playing_stroke = is_playing_stroke
	var waits: Array[StringName] = (
		rally_waits if player.session.hops_in_rallies() else practice_waits
	)
	if waits.is_empty():
		return PlayerAnimator.READY_ANIMATION
	return waits[_strokes_played % waits.size()]


func _update_split_step() -> void:
	var land_time: float = _animator.get_animation(SPLIT_STEP_ANIMATION).get_marker_time(
		SPLIT_STEP_LAND_MARKER
	)
	if _animator.get_gesture() == SPLIT_STEP_ANIMATION:
		if _animator.get_gesture_time() > land_time and _speed() > leave_speed:
			_animator.stop_gesture()
		return
	if player.opponent == null:
		return
	var delay: float = land_delay + tired_land_delay * (1.0 - player.get_stamina_ratio())
	if player.opponent.get_seconds_to_contact() + delay > land_time:
		_split_step_due = true
	elif _split_step_due:
		_split_step_due = false
		if not _is_playing_stroke() and _speed() < split_step_max_speed:
			_animator.play_gesture(
				SPLIT_STEP_ANIMATION, 1, _animator.gesture_fade_in_time, false, true
			)


func _update_bounce(delta: float) -> void:
	if _speed() > bounce_max_speed:
		_animator.finish_gesture()
		_bounce_wait = maxf(_bounce_wait, bounce_delay)
	elif _animator.get_gesture().is_empty() or _animator.is_holding_gesture():
		_bounce_wait -= delta
		if _bounce_wait <= 0.0:
			_animator.play_gesture(model.serve_bounce, bounces, bounce_fade_in, true)
			_bounce_wait = bounce_pause


func _speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()


func _is_playing_stroke() -> bool:
	return (
		player.get_current_state()
		in [PlayerStateMachine.State.PREPARING_STROKE, PlayerStateMachine.State.STROKING]
	)


func _is_in_phase(phase: MatchLifecycleBus.Phase) -> bool:
	return lifecycle_bus.get_phase() == phase


func _on_phase_changed(phase: MatchLifecycleBus.Phase) -> void:
	match phase:
		MatchLifecycleBus.Phase.SERVE_SETUP:
			_bounce_wait = bounce_delay
			_next_ball_due = false
		MatchLifecycleBus.Phase.SERVING:
			# The ball stays in the hand; one off it comes back first (see Player.serve).
			if model.is_ball_bouncing:
				_animator.finish_gesture()
			else:
				_animator.stop_gesture(true)
		MatchLifecycleBus.Phase.POINT_ENDED:
			_animator.stop_gesture()
			_next_ball_due = player.session.is_serving_again(player)
