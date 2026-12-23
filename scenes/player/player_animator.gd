## Drives the player AnimationTree: locomotion blending with strokes layered on top (the Stroke
## blend, faded in and out here).
## Locomotion: the idle crossfades into the moving blend space up to walking speed. The moving
## clips are gait cycles of equal length that all start at the left foot's touchdown (see the
## Mixamo locomotion import); the blend space plays them in sync, so blending never mixes
## different steps, at the cadence of the running speed.
## Strokes: a StrokeBlend plays on a stroke clock this animator runs (the tree only seeks its clips
## to it, and the animator fades the stroke in and out by the clock, not by the clips): its speed
## can change at any time, and it can hold at a marker, e.g. with the racket taken back (`swing`)
## until the forward swing has to start. The blend's marker times (`swing`, `hit`, `toss`, ...) lie
## between its two clips' by its weight; each clip is played from its own times so that both reach
## every marker together. Passing a marker emits `stroke_marker_reached`. While the player runs
## during a stroke's preparation, the legs and hips keep running under it; from the forward swing
## on, the stroke's own footwork takes over.
## Gestures (the split step, bouncing the ball before the serve) play full body over locomotion and
## under the strokes, on a clock of their own like a stroke's.
## The tree is advanced here, right after the clock (callback mode manual), so a marker's pose is
## on the skeleton when it is reached.
class_name PlayerAnimator
extends AnimationTree

## Emitted when the playing stroke passes one of its markers.
signal stroke_marker_reached(marker: StringName)

## Emitted when the stroke starts to fade out and locomotion takes over again.
signal stroke_finished

const HIT_MARKER: StringName = &"hit"
const TOSS_MARKER: StringName = &"toss"
## The racket is taken back the farthest: the forward swing to `hit` starts.
const SWING_MARKER: StringName = &"swing"

## Clips whose cycle time and running speed set the cadence
const WALK_ANIMATION: StringName = &"walk"
const RUN_ANIMATION: StringName = &"run"
## Moving slower than this share above the walk clip's speed is blended at it, so the blend never
## falls between clips of opposite directions.
const MIN_MOVE_BLEND_FACTOR: float = 1.1
## The locomotion follows the speed with this time constant (s), and turns its direction at
## most at LOCOMOTION_TURN_SPEED (rad/s, a little slower than the body turns), so sudden changes
## crossfade instead of popping. Speed and direction follow separately: a reversal turns the
## direction around rather than passing through standing still.
const LOCOMOTION_SMOOTHING_TIME: float = 0.08
const LOCOMOTION_TURN_SPEED: float = 6.0
## Below this speed (m/s) the locomotion takes a new direction right away
const LOCOMOTION_STANDING_SPEED: float = 0.05
## Below this speed (m/s) the player stands rather than steps: a creeping player would otherwise
## patter on the spot. The steps fade in up to walking speed.
const STEPPING_SPEED: float = 0.4
## Speeds (m/s) between which the legs of a preparing stroke change over from the stroke's stance
## to running, and the time constant (s) the legs change over with
const RUNNING_LEGS_SPEED: Vector2 = Vector2(1.0, 2.5)
const RUNNING_LEGS_TIME: float = 0.12
## Seconds of the stroke's timeline after `hit` that play before the stroke may start to fade out:
## a clip ending soon after its hit (e.g. at the top of its follow-through) holds its last pose
## while it fades, so the follow-through is not faded away.
const MIN_FOLLOW_THROUGH: float = 0.3

## Both locomotion branches: the full body and the legs running under a stroke
const _LOCOMOTION_BRANCHES: Array[String] = ["Locomotion", "LegLocomotion"]
const _RUNNING_LEGS: StringName = &"parameters/RunningLegs/blend_amount"
const _STROKE_BLEND: StringName = &"parameters/Stroke/blend_amount"
const _STROKE_CLOCK: StringName = &"parameters/StrokeClock/scale"
const _HEIGHT_BLEND: StringName = &"parameters/HeightBlend/blend_amount"
const _LOW_SELECT: StringName = &"parameters/LowSelect/transition_request"
const _HIGH_SELECT: StringName = &"parameters/HighSelect/transition_request"
const _LOW_SEEK: StringName = &"parameters/LowSeek/seek_request"
const _HIGH_SEEK: StringName = &"parameters/HighSeek/seek_request"
const _STROKE_SELECT_NODE: StringName = &"LowSelect"
const _GESTURE_BLEND: StringName = &"parameters/Gesture/blend_amount"
const _GESTURE_CLOCK: StringName = &"parameters/GestureClock/scale"
const _GESTURE_SELECT: StringName = &"parameters/GestureSelect/transition_request"
const _GESTURE_SEEK: StringName = &"parameters/GestureSeek/seek_request"

## Seconds a stroke fades in over when it starts, and out over when it ends
@export var stroke_fade_in_time: float = 0.2
@export var stroke_fade_out_time: float = 0.25
## Seconds a swing played faster than natural takes to slow down to its natural speed after the hit
@export var follow_through_ease_time: float = 0.25
## Seconds a gesture fades in and out over
@export var gesture_fade_in_time: float = 0.12
@export var gesture_fade_out_time: float = 0.3
## Seconds a standing player takes to get into or out of the ready stance
@export var ready_stance_time: float = 0.35

## Whether a standing player waits in the ready stance rather than at ease
var ready_stance: bool = false

## Stroke playing (also while it fades out), null when none is
var _stroke: StrokeBlend = null
## Stroke clock (s on the blend's timeline), its speed and the marker it holds at (empty: none)
var _stroke_time: float = 0.0
var _stroke_speed: float = 1.0
var _hold_marker: StringName = &""
## Whether the stroke fades out already (stroke_finished was emitted)
var _stroke_fading: bool = false
## Stroke clock time (s) at which the fade-out is done
var _fade_end_time: float = 0.0
## Whether the stroke plays through to its end: its forward swing started, or it never holds
var _stroke_released: bool = false
## Share of the legs running under the stroke (see RUNNING_LEGS_SPEED)
var _running_legs: float = 0.0
## Key times (s) of the two clips and of the blend: start, markers by time, end
var _low_keys: PackedFloat32Array
var _high_keys: PackedFloat32Array
var _blend_keys: PackedFloat32Array
var _marker_names: Array[StringName] = []
## Gesture playing (also while it fades out; empty: none), its clock (s), how often it still plays
## and its share in [0, 1] over locomotion
var _gesture: StringName = &""
var _gesture_time: float = 0.0
var _gesture_plays_left: int = 0
var _gesture_weight: float = 0.0
## Share in [0, 1] of the ready stance over standing at ease
var _ready_weight: float = 0.0
## Share in [0, 1] of the stroke over locomotion
var _stroke_weight: float = 0.0
## Locomotion velocity (m/s) the animation follows, smoothed
var _locomotion_velocity: Vector2 = Vector2.ZERO
## Running speed (m/s) and gait cycles per second of the walk and the run clip
var _walk_speed: float
var _walk_cadence: float
var _run_speed: float
var _run_cadence: float
## Length (s) of the gait cycle clips
var _gait_cycle_length: float


func _ready() -> void:
	var walk: Animation = get_animation(WALK_ANIMATION)
	var run: Animation = get_animation(RUN_ANIMATION)
	_walk_speed = walk.get_meta(&"travel_speed")
	_walk_cadence = 1.0 / walk.get_meta(&"cycle_time")
	_run_speed = run.get_meta(&"travel_speed")
	_run_cadence = 1.0 / run.get_meta(&"cycle_time")
	_gait_cycle_length = walk.length
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	set(_STROKE_CLOCK, 0.0)
	set(_STROKE_BLEND, 0.0)
	set(_GESTURE_CLOCK, 0.0)
	set(_GESTURE_BLEND, 0.0)
	active = true


func _process(delta: float) -> void:
	if not active:
		return
	_advance_stroke(delta)
	_fade_stroke(delta)
	_update_running_legs(delta)
	_advance_gesture(delta)
	_ready_weight = move_toward(_ready_weight, float(ready_stance), delta / ready_stance_time)
	_apply_ready_weight()
	advance(delta)


## Moves the locomotion toward the velocity (m/s) relative to where the body faces (x = right,
## y = forward).
func set_locomotion(velocity: Vector2, delta: float) -> void:
	var follow: float = 1.0 - exp(-delta / LOCOMOTION_SMOOTHING_TIME)
	var speed: float = lerpf(_locomotion_velocity.length(), velocity.length(), follow)
	var direction: float = _locomotion_velocity.angle()
	if _locomotion_velocity.length() < LOCOMOTION_STANDING_SPEED:
		direction = velocity.angle()
	elif velocity != Vector2.ZERO:
		var max_turn: float = LOCOMOTION_TURN_SPEED * delta
		direction += clampf(wrapf(velocity.angle() - direction, -PI, PI), -max_turn, max_turn)
	_apply_locomotion(Vector2.from_angle(direction) * speed)


func _apply_locomotion(velocity: Vector2) -> void:
	_locomotion_velocity = velocity
	var speed: float = velocity.length()
	var moving: float = clampf(inverse_lerp(STEPPING_SPEED, _walk_speed, speed), 0.0, 1.0)
	for branch in _LOCOMOTION_BRANCHES:
		set("parameters/%s/Moving/blend_amount" % branch, moving)
		set("parameters/%s/Cadence/scale" % branch, _cadence(speed) * _gait_cycle_length)
		if speed > 0.0:
			set(
				"parameters/%s/Move/blend_position" % branch,
				velocity / speed * maxf(speed, _walk_speed * MIN_MOVE_BLEND_FACTOR)
			)


## Lets the legs run as fast as the player runs, except under a stroke playing its forward swing
## and follow-through, whose footwork they follow.
func _update_running_legs(delta: float) -> void:
	var running: float = 0.0
	if not _stroke or not _stroke_released or _stroke_fading:
		running = smoothstep(
			RUNNING_LEGS_SPEED.x, RUNNING_LEGS_SPEED.y, _locomotion_velocity.length()
		)
	_running_legs = lerpf(_running_legs, running, 1.0 - exp(-delta / RUNNING_LEGS_TIME))
	set(_RUNNING_LEGS, _running_legs)


## Gait cycles per second at `speed` (m/s): from the walk's to the run's cadence between their
## speeds; faster than the run clip the cadence rises with the square root of the speed, since
## the stride lengthens as well.
func _cadence(speed: float) -> float:
	if speed > _run_speed:
		return _run_cadence * sqrt(speed / _run_speed)
	var run_share: float = clampf(inverse_lerp(_walk_speed, _run_speed, speed), 0.0, 1.0)
	return lerpf(_walk_cadence, _run_cadence, run_share)


## Plays the gesture `animation` `plays` times in a row.
func play_gesture(animation: StringName, plays: int = 1) -> void:
	_gesture = animation
	_gesture_time = 0.0
	_gesture_plays_left = plays
	set(_GESTURE_SELECT, String(animation))
	set(_GESTURE_SEEK, 0.0)


## Lets the gesture play to the end of its clip, however often it was still to play.
func finish_gesture() -> void:
	_gesture_plays_left = mini(_gesture_plays_left, 1)


## Fades the gesture out right away.
func stop_gesture() -> void:
	_gesture_plays_left = 0


## Gesture playing, empty when none is (or it only fades out).
func get_gesture() -> StringName:
	return _gesture if _gesture_plays_left > 0 else &""


## Time (s) in the clip of the gesture playing.
func get_gesture_time() -> float:
	return _gesture_time


## Whether the AnimationTree can play the given animation as a stroke.
func has_stroke_animation(animation_name: StringName) -> bool:
	var select: AnimationNodeTransition = (tree_root as AnimationNodeBlendTree).get_node(
		_STROKE_SELECT_NODE
	)
	return has_animation(animation_name) and select.find_input(animation_name) != -1


## Time (s) of `marker` on the timeline of `stroke`.
func get_marker_time(stroke: StrokeBlend, marker: StringName) -> float:
	var low: Animation = get_animation(stroke.low.animation)
	var high: Animation = get_animation(stroke.high.animation)
	assert(low.has_marker(marker), "%s has no '%s' marker" % [stroke.low.animation, marker])
	assert(high.has_marker(marker), "%s has no '%s' marker" % [stroke.high.animation, marker])
	return lerpf(low.get_marker_time(marker), high.get_marker_time(marker), stroke.weight)


## Whether `stroke` has `marker`.
func has_marker(stroke: StrokeBlend, marker: StringName) -> bool:
	return get_animation(stroke.low.animation).has_marker(marker)


## Plays `stroke` on top of locomotion from `start_time` (s on its timeline; markers before it
## do not fire) at `speed`, holding at `hold_marker` (none: plays through) until released.
func play_stroke(
	stroke: StrokeBlend, speed: float = 1.0, start_time: float = 0.0, hold_marker := &""
) -> void:
	_stroke = stroke
	_stroke_speed = speed
	_hold_marker = hold_marker
	_stroke_released = hold_marker.is_empty()
	_stroke_fading = false
	_set_stroke_keys()
	_stroke_time = start_time
	set(_LOW_SELECT, String(stroke.low.animation))
	set(_HIGH_SELECT, String(stroke.high.animation))
	set(_HEIGHT_BLEND, stroke.weight)
	_seek_stroke()


## Plays `stroke` (the same stroke at another height: another pair of clips with the same
## markers) instead of the playing stroke, as far through it as the playing stroke is: at the
## same share between the same markers.
func change_stroke(stroke: StrokeBlend) -> void:
	var previous_keys: PackedFloat32Array = _blend_keys
	_stroke = stroke
	_set_stroke_keys()
	_remap_stroke_time(previous_keys)
	set(_LOW_SELECT, String(stroke.low.animation))
	set(_HIGH_SELECT, String(stroke.high.animation))
	set(_HEIGHT_BLEND, stroke.weight)
	_seek_stroke()


## Changes the blend weight of the playing stroke (e.g. as the ball's height becomes clearer).
func set_stroke_weight(weight: float) -> void:
	var previous_keys: PackedFloat32Array = _blend_keys
	_stroke.weight = weight
	_set_stroke_keys()
	_remap_stroke_time(previous_keys)
	set(_HEIGHT_BLEND, weight)


## Changes the speed of the stroke clock.
func set_stroke_speed(speed: float) -> void:
	_stroke_speed = speed


## Releases a stroke holding (or about to hold) at its hold marker, going on at `speed`.
func release_stroke(speed: float) -> void:
	_hold_marker = &""
	_stroke_released = true
	_stroke_speed = speed


## Jumps the stroke clock forward to `time` (s on the stroke's timeline); markers before it do
## not fire.
func skip_stroke_to(time: float) -> void:
	_stroke_time = maxf(_stroke_time, time)
	_seek_stroke()


## Stroke playing (also while it fades out), null when none is.
func get_stroke() -> StrokeBlend:
	return _stroke


## Time (s) on the playing stroke's timeline.
func get_stroke_time() -> float:
	return _stroke_time


## Times (s) in the playing stroke's low and high clip at the stroke clock.
func get_stroke_clip_times() -> Vector2:
	return Vector2(_clip_time(_low_keys), _clip_time(_high_keys))


## Seconds until the playing stroke reaches `marker` at its current speed.
func seconds_until_marker(marker: StringName) -> float:
	return (_key_time(marker) - _stroke_time) / _stroke_speed


## Fade the current stroke out back into locomotion.
func stop_stroke() -> void:
	if not _stroke or _stroke_fading:
		return
	_finish_stroke()


func get_snapshot() -> Dictionary:
	var stroke_snapshot: Dictionary = {}
	if _stroke and not _stroke_fading:
		stroke_snapshot = {
			"low": _stroke.low,
			"high": _stroke.high,
			"weight": _stroke.weight,
			"time": _stroke_time,
		}
	return {
		"locomotion": _locomotion_velocity,
		"stroke": stroke_snapshot,
		"gesture": get_gesture(),
		"gesture_time": _gesture_time,
		"ready": ready_stance,
	}


## Reproduce a pose recorded with `get_snapshot` (used by replays).
func apply_snapshot(snapshot: Dictionary) -> void:
	_apply_locomotion(snapshot["locomotion"])
	_apply_gesture_snapshot(snapshot)
	var stroke_snapshot: Dictionary = snapshot["stroke"]
	if stroke_snapshot.is_empty():
		stop_stroke()
		return
	var stroke := StrokeBlend.new(
		stroke_snapshot["low"], stroke_snapshot["high"], stroke_snapshot["weight"]
	)
	if not stroke.is_same_swing(_stroke) or _stroke_fading:
		play_stroke(stroke, 0.0)
	elif stroke.weight != _stroke.weight:
		set_stroke_weight(stroke.weight)
	_stroke_speed = 0.0
	_stroke_time = stroke_snapshot["time"]
	_seek_stroke()


## Runs the stroke clock: fires the markers it passes, holds at the hold marker and starts the
## fade-out so that it ends with the clips.
func _advance_stroke(delta: float) -> void:
	if not _stroke:
		return
	var previous_time: float = _stroke_time
	_stroke_time += delta * _stroke_speed
	if _stroke_released and _stroke_speed > 1.0 and _stroke_time > _key_time(HIT_MARKER):
		# The follow-through runs out into its natural speed, however fast the swing was.
		_stroke_speed = lerpf(
			_stroke_speed, 1.0, 1.0 - exp(-3.0 * delta / follow_through_ease_time)
		)
	if not _hold_marker.is_empty():
		_stroke_time = minf(_stroke_time, _key_time(_hold_marker))
	if _stroke_fading and _stroke_time >= maxf(_blend_keys[-1], _fade_end_time):
		_stroke = null
		return
	_seek_stroke()
	if _stroke_fading:
		return
	for marker in _marker_names:
		var marker_time: float = _key_time(marker)
		if previous_time < marker_time and marker_time <= _stroke_time:
			stroke_marker_reached.emit(marker)
	if _stroke and _stroke_time >= _fade_start_time():
		stop_stroke()


## Stroke clock time (s) at which the playing stroke starts to fade out: so that it ends with the
## clips, but not before MIN_FOLLOW_THROUGH after `hit`.
func _fade_start_time() -> float:
	return maxf(_blend_keys[-1] - stroke_fade_out_time, _key_time(HIT_MARKER) + MIN_FOLLOW_THROUGH)


## Fades the stroke in while it plays and out once it fades (or is gone).
func _fade_stroke(delta: float) -> void:
	if _stroke and not _stroke_fading:
		_stroke_weight = minf(_stroke_weight + delta / stroke_fade_in_time, 1.0)
	else:
		_stroke_weight = maxf(_stroke_weight - delta / stroke_fade_out_time, 0.0)
	set(_STROKE_BLEND, smoothstep(0.0, 1.0, _stroke_weight))


## Runs the gesture clock and fades the gesture in while it plays and out after it.
func _advance_gesture(delta: float) -> void:
	if _gesture.is_empty():
		return
	var length: float = get_animation(_gesture).length
	_gesture_time += delta
	if _gesture_plays_left > 0 and _gesture_time >= length:
		_gesture_plays_left -= 1
		if _gesture_plays_left > 0:
			_gesture_time -= length
	if _gesture_plays_left > 0:
		_gesture_weight = minf(_gesture_weight + delta / gesture_fade_in_time, 1.0)
	else:
		_gesture_weight = maxf(_gesture_weight - delta / gesture_fade_out_time, 0.0)
	set(_GESTURE_SEEK, minf(_gesture_time, length))
	set(_GESTURE_BLEND, smoothstep(0.0, 1.0, _gesture_weight))
	if _gesture_weight == 0.0:
		_gesture = &""


func _apply_ready_weight() -> void:
	for branch in _LOCOMOTION_BRANCHES:
		set("parameters/%s/Stance/blend_amount" % branch, smoothstep(0.0, 1.0, _ready_weight))


func _apply_gesture_snapshot(snapshot: Dictionary) -> void:
	ready_stance = snapshot["ready"]
	var gesture: StringName = snapshot["gesture"]
	if gesture.is_empty():
		stop_gesture()
		return
	if gesture != get_gesture():
		play_gesture(gesture)
	_gesture_time = snapshot["gesture_time"]


## Seeks both stroke clips to the stroke clock.
func _seek_stroke() -> void:
	set(_LOW_SEEK, _clip_time(_low_keys))
	set(_HIGH_SEEK, _clip_time(_high_keys))


## Time in the clip with key times `keys` at the stroke clock: between the same keys as on the
## blend's timeline.
func _clip_time(keys: PackedFloat32Array) -> float:
	for i in range(1, _blend_keys.size()):
		if _stroke_time <= _blend_keys[i] or i == _blend_keys.size() - 1:
			var share: float = inverse_lerp(_blend_keys[i - 1], _blend_keys[i], _stroke_time)
			return lerpf(keys[i - 1], keys[i], clampf(share, 0.0, 1.0))
	return keys[-1]


## Moves the stroke clock from the timeline with key times `previous_keys` onto the current
## `_blend_keys`, as far through the same stretch between markers as it was: a stroke whose
## markers move (its blend weight or clips changed) goes on from the same pose, and neither
## skips nor repeats a marker.
func _remap_stroke_time(previous_keys: PackedFloat32Array) -> void:
	for i in range(1, previous_keys.size()):
		if _stroke_time <= previous_keys[i] or i == previous_keys.size() - 1:
			var share: float = inverse_lerp(previous_keys[i - 1], previous_keys[i], _stroke_time)
			_stroke_time = lerpf(_blend_keys[i - 1], _blend_keys[i], clampf(share, 0.0, 1.0))
			return


func _set_stroke_keys() -> void:
	var low: Animation = get_animation(_stroke.low.animation)
	var high: Animation = get_animation(_stroke.high.animation)
	_marker_names.assign(low.get_marker_names())
	var high_markers: Array[StringName] = []
	high_markers.assign(high.get_marker_names())
	assert(
		high_markers == _marker_names,
		"%s and %s have different markers" % [_stroke.low.animation, _stroke.high.animation]
	)
	_low_keys = _key_times(low)
	_high_keys = _key_times(high)
	_blend_keys = PackedFloat32Array()
	for i in _low_keys.size():
		_blend_keys.append(lerpf(_low_keys[i], _high_keys[i], _stroke.weight))


## Start, marker and end times (s) of `animation`, in the order of `_marker_names` (by time).
func _key_times(animation: Animation) -> PackedFloat32Array:
	var keys := PackedFloat32Array([0.0])
	for marker in _marker_names:
		keys.append(animation.get_marker_time(marker))
	keys.append(animation.length)
	return keys


## Time (s) of `marker` on the playing stroke's timeline.
func _key_time(marker: StringName) -> float:
	return _blend_keys[_marker_names.find(marker) + 1]


func _finish_stroke() -> void:
	_stroke_fading = true
	_hold_marker = &""
	_stroke_speed = maxf(_stroke_speed, 1.0)
	_fade_end_time = _stroke_time + stroke_fade_out_time * _stroke_speed
	stroke_finished.emit()
