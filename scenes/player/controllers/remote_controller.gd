## Shows the opponent of an online match, who plays on another computer: the player moves and swings
## as the messages from there say (see OnlineLink). It decides nothing itself, not even whether it
## hits the ball (see Player.take_over_hit).
class_name RemoteController
extends Controller

## How fast (1/s) the player makes up for being somewhere else than its state says
const CATCH_UP_RATE: float = 8.0
## It moves on for this long (s) at most without a new state.
const MAX_FORESIGHT: float = 0.2
## Being off by less (m) does not matter while it stands; from the second distance on it is put
## there.
const TOLERANCE: float = 0.03
const JUMP_DISTANCE: float = 2.5
## Two contact points this close (m) are the same one.
const SAME_CONTACT: float = 0.02

## Share in [0, 1] of its stamina the player has left
var stamina: float = 1.0

## The state last heard of, null before the first since the player was put somewhere
var _state: OnlineState
var _state_age: float = 0.0
var _stroke: Stroke


func update(_delta: float) -> void:
	pass


func request_serve() -> void:
	_stroke = null


func ball_changed(_ball: Ball) -> void:
	_stroke = null


## The player was put somewhere: what was heard before does not count any more.
func forget_state() -> void:
	_state = null


## Takes over `state`, in which the player has hit `hits_ahead` balls more than here. Its stroke
## only counts for the same ball.
func follow(state: OnlineState, hits_ahead: int) -> void:
	_state = state
	_state_age = 0.0
	stamina = state.stamina
	if player.queued_stroke and player.queued_stroke.stroke_type == Stroke.StrokeType.SERVE:
		return
	# The state was faster than the news of the hit: the swing goes on until that is here.
	if hits_ahead > 0:
		return
	var stroke: Stroke = state.create_stroke() if hits_ahead == 0 else null
	if not stroke or stroke.stroke_type == Stroke.StrokeType.SERVE:
		if _stroke and player.queued_stroke == _stroke:
			player.cancel_stroke()
		_stroke = null
	elif not _is_same(stroke):
		_stroke = stroke


## The opponent began to serve.
func serve(stroke: Stroke) -> void:
	_stroke = stroke


func get_stroke() -> Stroke:
	return _stroke


func get_move_direction() -> Vector3:
	if errand != null:
		return _own_move_direction(COVER_SPEED_FACTOR)
	return player.velocity.limit_length(1.0)


func get_given_velocity(delta: float) -> Variant:
	if errand != null:
		return null
	if not _state:
		return Vector3.ZERO
	_state_age += delta
	var is_heard: bool = _state_age < MAX_FORESIGHT
	var spot: Vector3 = _state.position + _state.velocity * minf(_state_age, MAX_FORESIGHT)
	var offset: Vector3 = spot - player.global_position
	offset.y = 0.0
	if offset.length() > JUMP_DISTANCE:
		player.global_position += offset
		player.reset_physics_interpolation()
		return _state.velocity
	var own_velocity: Vector3 = _state.velocity if is_heard else Vector3.ZERO
	if own_velocity.is_zero_approx() and offset.length() < TOLERANCE:
		return Vector3.ZERO
	return own_velocity + offset * CATCH_UP_RATE


func _is_same(stroke: Stroke) -> bool:
	return (
		_stroke != null
		and _stroke.stroke_type == stroke.stroke_type
		and _stroke.step.point.distance_to(stroke.step.point) < SAME_CONTACT
	)
