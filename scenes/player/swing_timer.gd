## Times a stroke's swing so that its `hit` marker meets the ball. A stroke is prepared as a player
## does: the turn first, then the swing. The turn is everything up to SWING_TIME before `hit`: the
## player turns early, up to PREPARATION_LEAD seconds before it would have to at its natural speed,
## quickly at first and then ever more slowly, so that it is turned well before the ball comes and
## the racket still never stands still. The swing, in which the racket goes back, drops and comes
## forward, plays at about its natural speed however the ball comes: it is what one sees of a
## stroke. A ball leaving little time thus shortens the turn, which plays faster, up to
## MAX_TURN_SPEED, and starts part of the way through when that is still too slow. Only a ball that
## leaves less time than the forward swing from `swing` to `hit` takes speeds that up (at most at
## the player's max speed) and, when even that is too slow, starts it part of the way through. A
## ball whose height changes while the swing prepares moves it to the clips for that height, as far
## through as it was; another stroke (e.g. a backhand instead of a forehand) prepares anew.
class_name SwingTimer
extends RefCounted

## Seconds the preparation may start before the swing would have to start at its natural speed
const PREPARATION_LEAD: float = 0.15
## Seconds before `hit` at which a stroke's turn is over and its swing starts: the racket is
## farthest back about 0.2 s before `hit`.
const SWING_TIME: float = 0.45
## Fastest the turn plays; a turn that would have to be faster starts later in the clip instead.
const MAX_TURN_SPEED: float = 2.0
## How much faster than evenly the turn starts: it slows down toward its end by as much
const TURN_HASTE: float = 1.15
## Fastest the swing plays up to `swing` when the ball comes earlier than it seemed
const MAX_SWING_SPEED: float = 1.4
## Seconds before contact at which it is too late to start a swing: nobody would see it
const SHORTEST_SWING: float = 0.1
## Slowest the turn and the swing up to `swing` play when there is time to spare
const MIN_PREPARATION_SPEED: float = 0.85

## Swing preparing or swinging, null while there is none
var swing: StrokeBlend = null

var _animator: PlayerAnimator
## Fastest the swing plays to reach the ball in time
var _max_speed: float
## Whether the forward swing has started (playing through to the follow-through)
var _released: bool = false
## Seconds until the tossed ball of a prepared serve reaches its contact point; INF before the toss
var _toss_time_left: float = INF


func _init(animator: PlayerAnimator, max_speed: float) -> void:
	_animator = animator
	_max_speed = max_speed


func is_swinging() -> bool:
	return swing != null


## Whether the forward swing toward the ball has started.
func is_released() -> bool:
	return _released


## Prepares, holds or releases the swing `candidate` for a ball reaching its contact point in
## `time_to_contact` seconds: starts preparing it when due, takes over a changed contact height
## while preparing, or prepares a different swing (e.g. a backhand instead of a forehand).
func update(candidate: StrokeBlend, time_to_contact: float) -> void:
	if _released:
		return
	time_to_contact += _animator.drawing_delay
	if swing and not candidate.is_same_swing(swing):
		if candidate.is_same_stroke(swing):
			_animator.change_stroke(candidate)
			swing = candidate
		else:
			_animator.stop_stroke()
			swing = null
	if not swing:
		var lead_time: float = (
			_animator.get_marker_time(candidate, PlayerAnimator.HIT_MARKER) + PREPARATION_LEAD
		)
		if time_to_contact > lead_time or time_to_contact < SHORTEST_SWING:
			return
		swing = candidate
		_start_preparation(time_to_contact)
		return
	if candidate.weight != swing.weight:
		_animator.set_stroke_weight(candidate.weight)
	_pace(time_to_contact)


## Prepares the serve `stroke` from its start at its natural speed; it holds at its `swing`
## marker (the trophy position) until its tossed ball has fallen to one forward swing away (see
## toss and update_serve).
func prepare_serve(stroke: StrokeBlend) -> void:
	swing = stroke
	_released = false
	_toss_time_left = INF
	_animator.play_stroke(stroke, 1.0, 0.0, PlayerAnimator.SWING_MARKER)


## The ball of the prepared serve is tossed and reaches its contact point in `flight_time` seconds.
func toss(flight_time: float) -> void:
	_toss_time_left = flight_time


## Times the prepared serve by its toss over `delta` seconds. Returns the seconds until its ball
## reaches the contact point, INF before the toss.
func update_serve(delta: float) -> float:
	if _toss_time_left == INF:
		return INF
	_toss_time_left -= delta
	update(swing, _toss_time_left)
	return _toss_time_left


## Drops the swing: a swing still preparing fades out, a forward swing plays its follow-through.
func cancel() -> void:
	if swing and not _released:
		_animator.stop_stroke()
	swing = null
	_released = false
	_toss_time_left = INF


## Starts the turn from as far into the clip as the time left asks for; without time for a turn,
## the swing at its natural speed.
func _start_preparation(time_to_contact: float) -> void:
	if time_to_contact <= _forward_time():
		_release_late(time_to_contact)
		return
	var hit_time: float = _animator.get_marker_time(swing, PlayerAnimator.HIT_MARKER)
	var turn_left: float = maxf(time_to_contact - SWING_TIME, 0.0)
	var swing_left: float = minf(time_to_contact, SWING_TIME)
	var start_time: float = maxf(hit_time - swing_left - turn_left * MAX_TURN_SPEED, 0.0)
	_animator.play_stroke(swing, 1.0, start_time, PlayerAnimator.SWING_MARKER)
	_pace(time_to_contact)


## Paces the turn and the swing so that `swing` is reached when the forward swing has to start;
## releases the forward swing then.
func _pace(time_to_contact: float) -> void:
	var forward_time: float = _forward_time()
	if time_to_contact <= forward_time:
		_release(time_to_contact)
		return
	var time: float = _animator.get_stroke_time()
	var hit_time: float = _animator.get_marker_time(swing, PlayerAnimator.HIT_MARKER)
	var turn: float = hit_time - SWING_TIME - time
	var turn_left: float = time_to_contact - SWING_TIME
	var speed: float
	if turn > 0.0 and turn_left > 0.0 and _toss_time_left == INF:
		speed = clampf(turn / turn_left * TURN_HASTE, MIN_PREPARATION_SPEED, MAX_TURN_SPEED)
	else:
		speed = clampf(
			(hit_time - forward_time - time) / (time_to_contact - forward_time),
			MIN_PREPARATION_SPEED,
			MAX_SWING_SPEED
		)
	_animator.set_stroke_speed(speed)


## Starts the forward swing so that it reaches `hit` in `time_to_contact` seconds.
func _release(time_to_contact: float) -> void:
	var hit_time: float = _animator.get_marker_time(swing, PlayerAnimator.HIT_MARKER)
	var time: float = maxf(_animator.get_stroke_time(), hit_time - time_to_contact * _max_speed)
	_animator.skip_stroke_to(time)
	_released = true
	_animator.release_stroke(_speed_to_hit(time, time_to_contact))


## Swings at once for a ball that leaves no time to prepare: from as early as the swing can still
## reach `hit` in `time_to_contact` seconds.
func _release_late(time_to_contact: float) -> void:
	var hit_time: float = _animator.get_marker_time(swing, PlayerAnimator.HIT_MARKER)
	var start_time: float = maxf(hit_time - time_to_contact * _max_speed, 0.0)
	_released = true
	_animator.play_stroke(swing, _speed_to_hit(start_time, time_to_contact), start_time)


## Speed (at least the natural one) at which the swing gets from `time` to `hit` in
## `time_to_contact` seconds.
func _speed_to_hit(time: float, time_to_contact: float) -> float:
	var hit_time: float = _animator.get_marker_time(swing, PlayerAnimator.HIT_MARKER)
	return clampf((hit_time - time) / maxf(time_to_contact, 0.001), 1.0, _max_speed)


## Seconds the forward swing from `swing` to `hit` takes at its natural speed.
func _forward_time() -> float:
	return (
		_animator.get_marker_time(swing, PlayerAnimator.HIT_MARKER)
		- _animator.get_marker_time(swing, PlayerAnimator.SWING_MARKER)
	)
