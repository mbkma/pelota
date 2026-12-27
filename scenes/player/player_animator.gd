## Drives the player AnimationTree: locomotion blending with strokes layered on top (the Stroke
## blend, faded in and out here).
## Locomotion: the idle crossfades into the moving blend space up to walking speed: walking and
## running forward and backward, and to the side shuffling and, faster, crossing over. The moving
## clips are gait cycles of equal length that all start at the left foot's touchdown (see
## AnimationClipImport); the blend space plays them in sync, so blending never mixes different
## steps, at the cadence of the speed in that direction.
## Strokes: a StrokeBlend plays on a stroke clock this animator runs (the tree only seeks its clips
## to it, and the animator fades the stroke in and out by the clock, not by the clips): its speed
## can change at any time, and it can hold at a marker, e.g. with the racket taken back (`swing`)
## until the forward swing has to start. The blend's marker times (`swing`, `hit`, `toss`, ...) lie
## between its two clips' by its weight; each clip is played from its own times so that both reach
## every marker together. Passing a marker emits `stroke_marker_reached`. While the player runs
## during a stroke, before or after its hit, the legs and hips run under it; the slower it gets, the
## more the stroke's own footwork takes over.
## On top of the tree, the skeleton modifiers turn the chest to where the stroke has it and plant
## the feet (see TorsoModifier and FootworkModifier).
## Gestures (the split step, bouncing the ball before the serve) play full body over locomotion and
## under the strokes, on a clock of their own like a stroke's. A gesture played `walking` (e.g. a
## fist pump) leaves the legs to locomotion while the player moves.
## The tree is advanced here, right after the clock (callback mode manual), so a marker's pose is
## on the skeleton when it is reached.
class_name PlayerAnimator
extends AnimationTree

## Emitted when the playing stroke passes one of its markers.
signal stroke_marker_reached(marker: StringName)

## Emitted when the stroke starts to fade out and locomotion takes over again.
signal stroke_finished

## Emitted right before the pose changes suddenly: another stroke or gesture replaces the one
## playing. The body gets into the new pose over `seconds` (0: as fast as it changes strokes).
signal pose_changing(seconds: float)

const HIT_MARKER: StringName = &"hit"
const TOSS_MARKER: StringName = &"toss"
## The racket is taken back the farthest: the forward swing to `hit` starts.
const SWING_MARKER: StringName = &"swing"

const READY_ANIMATION: StringName = &"ready"
## Clips whose cycle time and speed set the cadence, moving forward or backward and to the side
const WALK_ANIMATION: StringName = &"walk"
const JOG_ANIMATION: StringName = &"jog"
const RUN_ANIMATION: StringName = &"run"
const SHUFFLE_ANIMATION: StringName = &"shuffle_left"
const CROSSOVER_ANIMATION: StringName = &"crossover_left"
## Moving slower than this share above the slower clip's speed is blended at it, so the blend never
## falls between clips of opposite directions.
const MIN_MOVE_BLEND_FACTOR: float = 1.1
## The locomotion follows the speed with this time constant (s), and turns its direction at
## most at LOCOMOTION_TURN_SPEED (rad/s, about as fast as the body turns), so sudden changes
## crossfade instead of popping. Speed and direction follow separately: a reversal turns the
## direction around rather than passing through standing still.
const LOCOMOTION_SMOOTHING_TIME: float = 0.08
const LOCOMOTION_TURN_SPEED: float = 12.0
## Below this speed (m/s) the locomotion takes a new direction right away
const LOCOMOTION_STANDING_SPEED: float = 0.05
## Below this speed (m/s) the player stands rather than steps: a creeping player would otherwise
## patter on the spot. The steps fade in from there over STEPPING_FADE (m/s), and the slower the
## player walks the shorter they are (see _step_share).
const STEPPING_SPEED: float = 0.15
const STEPPING_FADE: float = 0.3
## Seconds it takes to get from standing into stepping and back
const STEPPING_TIME: float = 0.1
## Speeds (m/s) between which the legs of a preparing stroke change over from the stroke's stance
## to running, and the time constant (s) the legs change over with
const RUNNING_LEGS_SPEED: Vector2 = Vector2(1.0, 2.5)
const RUNNING_LEGS_TIME: float = 0.1
## Around the hit the player steps into the stroke's own stance unless it really runs: the legs only
## go on running between these speeds (m/s) then. The stance is taken from the first to the second
## of STANCE_TIMES (s from `hit` on the stroke's timeline), and left from the third to the fourth:
## not before the weight went over onto the front foot and the back foot came through.
const STANCE_LEGS_SPEED: Vector2 = Vector2(2.6, 4.4)
const STANCE_TIMES: Vector4 = Vector4(-0.85, -0.5, 0.3, 0.6)
## Seconds of the stroke's timeline after `hit` that play before the stroke may start to fade out:
## a clip ending soon after its hit (e.g. at the top of its follow-through) holds its last pose
## while it fades, so the follow-through is not faded away.
const MIN_FOLLOW_THROUGH: float = 0.3
## Share of the fade-out that is over when the stroke's clip ends: the follow-through plays nearly
## to its end before the fade takes it.
const FADE_BEFORE_END: float = 0.4

## Speeds (m/s) between which a player shuffling with the racket ready in front of it starts to
## swing its arms, running
const RUNNING_ARMS_SPEED: Vector2 = Vector2(3.6, 4.8)

## Both locomotion branches: the full body and the legs running under a stroke
const _LOCOMOTION_BRANCHES: Array[String] = ["Locomotion", "LegLocomotion"]
const _READY_ARMS: StringName = &"parameters/ReadyArms/blend_amount"
const _RUNNING_LEGS: StringName = &"parameters/RunningLegs/blend_amount"
const _STROKE_BLEND: StringName = &"parameters/Stroke/blend_amount"
const _STROKE_CLOCK: StringName = &"parameters/StrokeClock/scale"
const _HEIGHT_BLEND: StringName = &"parameters/HeightBlend/blend_amount"
const _LOW_SELECT: StringName = &"parameters/LowSelect/transition_request"
const _HIGH_SELECT: StringName = &"parameters/HighSelect/transition_request"
const _LOW_SEEK: StringName = &"parameters/LowSeek/seek_request"
const _HIGH_SEEK: StringName = &"parameters/HighSeek/seek_request"
const _STROKE_SELECT_NODE: StringName = &"LowSelect"
const _WAIT_SELECT: String = "parameters/%s/WaitSelect/transition_request"
const _GESTURE_BLEND: StringName = &"parameters/Gesture/blend_amount"
const _GESTURE_CLOCK: StringName = &"parameters/GestureClock/scale"
const _GESTURE_SELECT: StringName = &"parameters/GestureSelect/transition_request"
const _GESTURE_SEEK: StringName = &"parameters/GestureSeek/seek_request"

## Seconds a stroke fades in over when it starts, and out over when it ends
@export var stroke_fade_in_time: float = 0.2
@export var stroke_fade_out_time: float = 0.35
## Seconds a swing played faster than natural takes to slow down to its natural speed after the hit
@export var follow_through_ease_time: float = 0.25
## Seconds a gesture fades in and out over
@export var gesture_fade_in_time: float = 0.12
@export var gesture_fade_out_time: float = 0.3
## Seconds a standing player takes to get into or out of the ready stance
@export var ready_stance_time: float = 0.35

## Whether a standing player waits in the ready stance rather than at ease
var ready_stance: bool = false
## Loop the ready stance is: one of the inputs of WaitSelect in the tree (e.g. swaying)
var waiting_animation: StringName = READY_ANIMATION:
	set(value):
		if value == waiting_animation:
			return
		waiting_animation = value
		for branch in _LOCOMOTION_BRANCHES:
			set(_WAIT_SELECT % branch, String(value))
## Whether the player plays left-handed: the clips are mirrored (see MirrorModifier)
var left_handed: bool = false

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
## Rotation of the bone get_stroke_rotation was last asked for
var _last_stroke_rotation := Quaternion.IDENTITY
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
## Whether the gesture stays in its last pose
var _gesture_holds: bool = false
## Whether the legs walk on under the gesture
var _gesture_walks: bool = false
var _gesture_fade_in: float = 0.0
var _gesture_weight: float = 0.0
## Share in [0, 1] of the ready stance over standing at ease
var _ready_weight: float = 0.0
## Share in [0, 1] of the stroke over locomotion
var _stroke_weight: float = 0.0
## Locomotion velocity (m/s) the animation follows, smoothed
var _locomotion_velocity: Vector2 = Vector2.ZERO
## Share of the steps over standing, following _step_share
var _stepping: float = 0.0
## The gaits forward and to the side, from the slowest to the fastest
var _forward_gaits: Array[Gait]
var _side_gaits: Array[Gait]
## Length (s) of the gait cycle clips
var _gait_cycle_length: float


## Speed (m/s) of a gait clip and the distance (m) it covers in a cycle.
class Gait:
	var speed: float
	var stride: float

	func _init(clip: Animation) -> void:
		speed = clip.get_meta(&"travel_speed")
		stride = speed * float(clip.get_meta(&"cycle_time"))


func _ready() -> void:
	var walk: Animation = get_animation(WALK_ANIMATION)
	_forward_gaits = [
		Gait.new(walk),
		Gait.new(get_animation(JOG_ANIMATION)),
		Gait.new(get_animation(RUN_ANIMATION))
	]
	_side_gaits = [
		Gait.new(get_animation(SHUFFLE_ANIMATION)), Gait.new(get_animation(CROSSOVER_ANIMATION))
	]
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
	if left_handed:
		velocity.x = -velocity.x
	var follow: float = 1.0 - exp(-delta / LOCOMOTION_SMOOTHING_TIME)
	var speed: float = lerpf(_locomotion_velocity.length(), velocity.length(), follow)
	var direction: float = _locomotion_velocity.angle()
	if _locomotion_velocity.length() < LOCOMOTION_STANDING_SPEED:
		direction = velocity.angle()
	elif velocity != Vector2.ZERO:
		var max_turn: float = LOCOMOTION_TURN_SPEED * delta
		direction += clampf(wrapf(velocity.angle() - direction, -PI, PI), -max_turn, max_turn)
	_stepping = lerpf(
		_stepping,
		_step_share(Vector2.from_angle(direction) * speed),
		1.0 - exp(-delta / STEPPING_TIME)
	)
	_apply_locomotion(Vector2.from_angle(direction) * speed)


func _apply_locomotion(velocity: Vector2) -> void:
	_locomotion_velocity = velocity
	var speed: float = velocity.length()
	for branch in _LOCOMOTION_BRANCHES:
		set("parameters/%s/Moving/blend_amount" % branch, _stepping)
		set("parameters/%s/Cadence/scale" % branch, _cadence(velocity) * _gait_cycle_length)
		if speed > 0.0:
			set(
				"parameters/%s/Move/blend_position" % branch,
				velocity / speed * maxf(speed, _slow_speed(velocity) * MIN_MOVE_BLEND_FACTOR)
			)


## Lets the legs run under a stroke as far as the player runs; otherwise they follow the stroke's
## footwork.
func _update_running_legs(delta: float) -> void:
	var speeds: Vector2 = RUNNING_LEGS_SPEED.lerp(STANCE_LEGS_SPEED, _stance_share())
	var running: float = smoothstep(speeds.x, speeds.y, _locomotion_velocity.length())
	if _gesture_walks and not _gesture.is_empty():
		running = maxf(running, _stepping)
	_running_legs = lerpf(_running_legs, running, 1.0 - exp(-delta / RUNNING_LEGS_TIME))
	set(_RUNNING_LEGS, _running_legs)


## Share in [0, 1] the player stands in the stroke's stance by now (see STANCE_TIMES).
func _stance_share() -> float:
	if not _stroke:
		return 0.0
	var time: float = _stroke_time - _key_time(HIT_MARKER)
	var taken: float = smoothstep(STANCE_TIMES.x, STANCE_TIMES.y, time)
	return taken * (1.0 - smoothstep(STANCE_TIMES.z, STANCE_TIMES.w, time))


## Share of the steps over standing at `velocity` (m/s): full from the slower gait's speed on.
func _step_share(velocity: Vector2) -> float:
	var speed: float = velocity.length()
	var share: float = clampf(speed / _slow_speed(velocity), 0.0, 1.0)
	return sqrt(share) * smoothstep(STEPPING_SPEED, STEPPING_SPEED + STEPPING_FADE, speed)


## Share of the sideways gaits over the forward ones moving at `velocity`.
func _side_share(velocity: Vector2) -> float:
	return velocity.normalized().x ** 2


## Speed (m/s) of the slower gait in the direction of `velocity`.
func _slow_speed(velocity: Vector2) -> float:
	return lerpf(_forward_gaits[0].speed, _side_gaits[0].speed, _side_share(velocity))


## Gait cycles per second at `velocity` (m/s): as many as cover the ground with the stride the
## blended clips have, so that the feet do not slide.
func _cadence(velocity: Vector2) -> float:
	var speed: float = velocity.length()
	var stride: float = lerpf(
		_stride(_forward_gaits, speed), _stride(_side_gaits, speed), _side_share(velocity)
	)
	return speed / (stride * maxf(_stepping, 0.3))


## Distance (m) covered in a cycle of the blend of the two of `gaits` around `speed`.
func _stride(gaits: Array[Gait], speed: float) -> float:
	for i in range(1, gaits.size()):
		if speed < gaits[i].speed:
			var share: float = inverse_lerp(gaits[i - 1].speed, gaits[i].speed, speed)
			return lerpf(gaits[i - 1].stride, gaits[i].stride, maxf(share, 0.0))
	return gaits[-1].stride


## Plays the gesture `animation` `plays` times in a row, fading in over `fade_in_time` (s; by
## default gesture_fade_in_time; 0: at once). With `hold` it stays in its last pose then, until
## finish_gesture. `walking` leaves the legs to locomotion while the player moves.
func play_gesture(
	animation: StringName,
	plays: int = 1,
	fade_in_time: float = gesture_fade_in_time,
	hold: bool = false,
	walking: bool = false
) -> void:
	if _gesture_weight > 0.0 and fade_in_time > 0.0 and animation != _gesture:
		pose_changing.emit(fade_in_time)
	_gesture_holds = hold
	_gesture_walks = walking
	_gesture_fade_in = fade_in_time
	_gesture = animation
	_gesture_time = 0.0
	_gesture_plays_left = plays
	set(_GESTURE_SELECT, String(animation))
	set(_GESTURE_SEEK, 0.0)


## Takes the last pose of the gesture `animation` and stays in it, until finish_gesture.
func hold_gesture(animation: StringName, fade_in_time: float) -> void:
	play_gesture(animation, 1, fade_in_time, true)
	_gesture_time = get_animation(animation).length


## Lets the gesture play to the end of its clip, however often it was still to play.
func finish_gesture() -> void:
	_gesture_holds = false
	_gesture_plays_left = mini(_gesture_plays_left, 1)


## Fades the gesture out right away.
func stop_gesture() -> void:
	_gesture_holds = false
	_gesture_plays_left = 0


## Takes the gesture off at once, for a player put somewhere else.
func cut_gesture() -> void:
	stop_gesture()
	_gesture = &""
	_gesture_weight = 0.0
	set(_GESTURE_BLEND, 0.0)


## Gesture playing, empty when none is (or it only fades out).
func get_gesture() -> StringName:
	return _gesture if _gesture_plays_left > 0 else &""


## Time (s) in the clip of the gesture playing.
func get_gesture_time() -> float:
	return _gesture_time


## Whether the gesture has ended and stays in its last pose.
func is_holding_gesture() -> bool:
	return _gesture_holds and _gesture_time >= get_animation(_gesture).length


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
	if _stroke_weight > 0.0:
		pose_changing.emit(0.0)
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
	pose_changing.emit(0.0)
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


## Share in [0, 1] of the stroke over locomotion, of the legs running under it, and of the ready
## stance.
func get_stroke_share() -> float:
	return smoothstep(0.0, 1.0, _stroke_weight)


func get_running_share() -> float:
	return _running_legs


func get_ready_share() -> float:
	return smoothstep(0.0, 1.0, _ready_weight)


## Rotation of `bone` (in the middle of the body) relative to the skeleton in the playing stroke's
## clips, whatever the legs do.
## Without a stroke, the last one's.
func get_stroke_rotation(skeleton: Skeleton3D, bone: int) -> Quaternion:
	if not _stroke:
		return _last_stroke_rotation
	var times: Vector2 = get_stroke_clip_times()
	var pose: Transform3D = ClipPose.blended_bone_pose(
		get_animation(_stroke.low.animation),
		times.x,
		get_animation(_stroke.high.animation),
		times.y,
		_stroke.weight,
		skeleton,
		bone
	)
	_last_stroke_rotation = pose.basis.get_rotation_quaternion()
	if left_handed:
		_last_stroke_rotation = MirrorModifier.mirrored_rotation(
			skeleton, bone, _last_stroke_rotation
		)
	return _last_stroke_rotation


## Seconds until the playing stroke reaches `marker` at its current speed.
func seconds_until_marker(marker: StringName) -> float:
	return (_key_time(marker) - _stroke_time) / _stroke_speed


## Seconds since the racket met the ball in the playing stroke, negative before it; INF without one
func get_seconds_from_contact() -> float:
	return -seconds_until_marker(HIT_MARKER) if _stroke else INF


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
		"stepping": _stepping,
		"stroke": stroke_snapshot,
		"gesture": get_gesture(),
		"gesture_time": _gesture_time,
		"gesture_walks": _gesture_walks,
		"ready": ready_stance,
		"waiting": waiting_animation,
	}


## Reproduce a pose recorded with `get_snapshot` (used by replays).
func apply_snapshot(snapshot: Dictionary) -> void:
	_stepping = snapshot["stepping"]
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
## fade-out near the end of the clips.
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


## Stroke clock time (s) at which the playing stroke starts to fade out: near the end of its clips
## (see FADE_BEFORE_END), but not before MIN_FOLLOW_THROUGH after `hit`.
func _fade_start_time() -> float:
	return maxf(
		_blend_keys[-1] - stroke_fade_out_time * FADE_BEFORE_END,
		_key_time(HIT_MARKER) + MIN_FOLLOW_THROUGH
	)


## Fades the stroke in while it plays and out once it fades (or is gone).
func _fade_stroke(delta: float) -> void:
	if _stroke and not _stroke_fading:
		_stroke_weight = minf(_stroke_weight + delta / stroke_fade_in_time, 1.0)
	else:
		_stroke_weight = maxf(_stroke_weight - delta / stroke_fade_out_time, 0.0)
	set(_STROKE_BLEND, smoothstep(0.0, 1.0, _stroke_weight))


func _is_stroke_fading_in() -> bool:
	return _stroke != null and not _stroke_fading and _stroke_weight < 1.0


## Runs the gesture clock and fades the gesture in while it plays and out after it. A stroke takes
## over from the gesture itself, not from the locomotion under it: the feet of a server stay put.
func _advance_gesture(delta: float) -> void:
	if _gesture.is_empty():
		return
	var length: float = get_animation(_gesture).length
	_gesture_time += delta
	if _gesture_holds and _gesture_plays_left == 1:
		_gesture_time = minf(_gesture_time, length)
	elif _gesture_plays_left > 0 and _gesture_time >= length:
		_gesture_plays_left -= 1
		if _gesture_plays_left > 0:
			_gesture_time -= length
	if _gesture_plays_left > 0:
		var fade: float = delta / _gesture_fade_in if _gesture_fade_in > 0.0 else 1.0
		_gesture_weight = minf(_gesture_weight + fade, 1.0)
	elif not _is_stroke_fading_in():
		_gesture_weight = maxf(_gesture_weight - delta / gesture_fade_out_time, 0.0)
	set(_GESTURE_SEEK, minf(_gesture_time, length))
	set(_GESTURE_BLEND, smoothstep(0.0, 1.0, _gesture_weight))
	if _gesture_weight == 0.0:
		_gesture = &""


func _apply_ready_weight() -> void:
	for branch in _LOCOMOTION_BRANCHES:
		set("parameters/%s/Stance/blend_amount" % branch, get_ready_share())
	var running: float = smoothstep(
		RUNNING_ARMS_SPEED.x, RUNNING_ARMS_SPEED.y, _locomotion_velocity.length()
	)
	# Standing, the arms are those of the loop the player waits in.
	set(_READY_ARMS, get_ready_share() * (1.0 - running) * _stepping)


func _apply_gesture_snapshot(snapshot: Dictionary) -> void:
	ready_stance = snapshot["ready"]
	waiting_animation = snapshot["waiting"]
	var gesture: StringName = snapshot["gesture"]
	if gesture.is_empty():
		stop_gesture()
		return
	if gesture != get_gesture():
		# It ends when the recorded one does.
		play_gesture(gesture, 1, gesture_fade_in_time, true, snapshot.get("gesture_walks", false))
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
