## Drives the player AnimationTree: locomotion blending with strokes layered on top (the Stroke
## blend, faded in and out here).
## Locomotion: standing (at ease or ready) or moving in one of the gaits: walking, jogging and
## running ahead, backward, and to the side shuffling and, faster, running sideways. A GaitClock
## chooses the gait and runs its step cycle: the gait clips are cycles of equal length that all
## start at the left foot's touchdown, and the tree only seeks them to the clock's phase, in the
## full body as in the legs under a stroke. So blending never mixes different steps, and the clock
## knows which foot is on the ground.
## Strokes: a StrokeBlend plays on a stroke clock this animator runs (the tree only seeks its clips
## to it, and the animator fades the stroke in and out by the clock, not by the clips): its speed
## can change at any time, and it can hold at a marker, e.g. with the racket taken back (`swing`)
## until the forward swing has to start. The blend's marker times (`swing`, `hit`, `toss`, ...) lie
## between its two clips' by its weight; each clip is played from its own times so that both reach
## every marker together. Passing a marker emits `stroke_marker_reached`. While the player moves
## in the preparation or after the follow-through, the legs and hips take steps under the stroke;
## for the swing itself the whole body is the stroke's (see STANCE_TIMES).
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
## playing. The body gets into the new pose over `seconds`.
signal pose_changing(seconds: float)

const HIT_MARKER: StringName = &"hit"
const TOSS_MARKER: StringName = &"toss"
## The racket is taken back the farthest: the forward swing to `hit` starts.
const SWING_MARKER: StringName = &"swing"

const READY_ANIMATION: StringName = &"ready"
const AHEAD_GAITS: Array[StringName] = [&"walk", &"jog", &"run"]
const BACK_GAITS: Array[StringName] = [&"walk_backward", &"run_backward"]
const LEFT_GAITS: Array[StringName] = [&"shuffle_left", &"crossover_left"]
const RIGHT_GAITS: Array[StringName] = [&"shuffle_right", &"crossover_right"]
## Speeds (m/s) between which the legs of a stroke change over from its stance to the gait, and the
## time constants (s) they take up steps with and stop with. A player who moves takes steps: in the
## stroke's stance it would slide over the court.
const RUNNING_LEGS_SPEED: Vector2 = Vector2(0.6, 1.3)
const RUNNING_LEGS_TIME: Vector2 = Vector2(0.07, 0.14)
## Around the hit the whole body is the stroke's, however fast the player moves: it rather slides a
## bit than swings on running legs. The stance is taken from the first to the second of these times
## (s from the hit), and left from the third to the fourth. It follows within STANCE_EASE_TIME (s):
## when the ball comes is known better only after its bounce.
const STANCE_TIMES: Vector4 = Vector4(-0.75, -0.45, 0.3, 0.6)
const STANCE_EASE_TIME: float = 0.2
## A player at speed runs on longer and takes the stance as it brakes, or at the latest, and leaves
## it, at these times: fully from the second of these speeds (m/s) on
const FAST_STANCE_TIMES: Vector4 = Vector4(-0.45, -0.2, 0.2, 0.45)
const FAST_STANCE_SPEED: Vector2 = Vector2(2.0, 4.5)
## Seconds the player takes to leave the stance of a stroke with a recovery of its own (see
## StrokeClip.recovery_time)
const RECOVERY_STEP_TIME: float = 0.3
## Seconds of the stroke's timeline after `hit` that play before the stroke may start to fade out:
## a clip ending soon after its hit (e.g. at the top of its follow-through) holds its last pose
## while it fades, so the follow-through is not faded away.
const MIN_FOLLOW_THROUGH: float = 0.3
## Share of the fade-out that is over when the stroke's clip ends: the follow-through plays nearly
## to its end before the fade takes it.
const FADE_BEFORE_END: float = 0.4

## Seconds of a stroke that cannot be skipped unseen
const SEEN_SKIP: float = 0.03
## Seconds before `hit` from which a groundstroke rises to a high ball (see StrokeBlend.rises):
## until the forward swing it is taken back like any other.
const RISE_TIME: float = 0.25
## Seconds after `hit` in which its body comes down again
const SETTLE_TIME: float = 0.45

## A player holding the racket ready in front of it starts to swing its arms, running, as the gait
## comes to clips of these speeds (m/s).
const RUNNING_ARMS_SPEED: Vector2 = Vector2(2.6, 3.8)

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
const _GAIT_SEEK: String = "parameters/%s/GaitSeek/seek_request"
const _GESTURE_BLEND: StringName = &"parameters/Gesture/blend_amount"
const _GESTURE_CLOCK: StringName = &"parameters/GestureClock/scale"
const _GESTURE_SELECT: StringName = &"parameters/GestureSelect/transition_request"
const _GESTURE_SEEK: StringName = &"parameters/GestureSeek/seek_request"

## Seconds a stroke fades in over when it starts, and out over when it ends
@export var stroke_fade_in_time: float = 0.35
@export var stroke_fade_out_time: float = 0.5
## Seconds the body takes from one stroke into another
@export var stroke_change_time: float = 0.4
## Shares of the time left until contact a stroke fades in, or changes, within at most: it is there
## when the racket meets the ball
@export_range(0.1, 1.0, 0.05) var share_until_contact: float = 0.6
## Seconds a swing played faster than natural takes to slow down to its natural speed after the hit
@export var follow_through_ease_time: float = 0.25
## Seconds a gesture fades in and out over
@export var gesture_fade_in_time: float = 0.18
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
		_select_waiting_animation()
## Whether the player plays left-handed: the clips are mirrored (see MirrorModifier)
var left_handed: bool = false
## The gait the player moves in and its step cycle
var gait_clock: GaitClock
## Seconds the engine draws what moves in the physics behind it: a marker is passed that much
## before the pose shows it, so the ball seen meets the racket seen
var drawing_delay: float = 1.0 / Engine.physics_ticks_per_second
## Way (m, in the world) the strokes have taken the player that it is still to be moved on by (see
## _carry_on)
var carried_way: Vector3 = Vector3.ZERO
## Share in [0, 1] of the gait in what the legs do: the rest is standing, a stroke or a gesture
var gait_share: float:
	get = _compute_gait_share
## How far in [0, 1] the body is up for a high groundstroke (see StrokeBlend.rises)
var rise: float:
	get = _compute_rise
## Share in [0, 1] of the stroke's stance the player has taken for the hit
var stance_share: float:
	get:
		return clampf(_stance.value.x, 0.0, 1.0)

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
## Share of the legs that take steps for the speed the player moves with (see RUNNING_LEGS_SPEED),
## and what the stroke's stance leaves of it
var _stepping_legs: float = 0.0
var _stance := SmoothFollow.new(Vector3.ZERO)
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
## Whether the gesture stands still in the pose it was stopped in
var _gesture_frozen: bool = false
## Whether the legs walk on under the gesture
var _gesture_walks: bool = false
var _gesture_fade_in: float = 0.0
var _gesture_weight: float = 0.0
## Share in [0, 1] of the ready stance over standing at ease
var _ready_weight: float = 0.0
## Share in [0, 1] of the stroke over locomotion, and the seconds it fades in over
var _stroke_weight: float = 0.0
var _stroke_fade_in: float = 0.35
## Velocity (m/s, x = right, y = ahead) the player moves with, relative to where its legs are turned
var _locomotion_velocity: Vector2 = Vector2.ZERO

## Length (s) of the gait clips
var _gait_length: float = 1.0


func _ready() -> void:
	gait_clock = GaitClock.new(
		_load_gaits(AHEAD_GAITS),
		_load_gaits(LEFT_GAITS),
		_load_gaits(BACK_GAITS),
		_load_gaits(RIGHT_GAITS)
	)
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	set(_STROKE_CLOCK, 0.0)
	set(_STROKE_BLEND, 0.0)
	set(_GESTURE_CLOCK, 0.0)
	set(_GESTURE_BLEND, 0.0)
	_select_waiting_animation()
	active = true


func _process(delta: float) -> void:
	if not active:
		return
	gait_clock.left_handed = left_handed
	gait_clock.advance(_locomotion_velocity, delta)
	_apply_locomotion()
	_advance_stroke(delta)
	var stance: float = _stance_weight()
	_fade_stroke(delta)
	_update_running_legs(delta)
	_carry_on(stance - _stance_weight())
	_advance_gesture(delta)
	_ready_weight = move_toward(_ready_weight, float(ready_stance), delta / ready_stance_time)
	_apply_ready_weight()
	advance(delta)


## Moves with the velocity (m/s) relative to where the legs are turned to (x = right, y = ahead).
func set_locomotion(velocity: Vector2) -> void:
	_locomotion_velocity = velocity


func _apply_locomotion() -> void:
	for branch in _LOCOMOTION_BRANCHES:
		set("parameters/%s/Moving/blend_amount" % branch, gait_clock.stepping)
		set("parameters/%s/Move/blend_position" % branch, gait_clock.get_blend_position())
		set(_GAIT_SEEK % branch, gait_clock.phase * _gait_length)


## The gait's part in what the legs do.
func _compute_gait_share() -> float:
	var stroke_share: float = get_stroke_share()
	var gesture_share: float = smoothstep(0.0, 1.0, _gesture_weight) * (1.0 - stroke_share)
	return gait_clock.stepping * lerpf(1.0, _running_legs, stroke_share + gesture_share)


func _load_gaits(names: Array[StringName]) -> Array[Gait]:
	var gaits: Array[Gait] = []
	for gait_name in names:
		var clip: Animation = get_animation(gait_name)
		_gait_length = clip.length
		gaits.append(Gait.new(clip))
	return gaits


## Lets the legs take steps under a stroke as far as the player moves; otherwise they follow the
## stroke's footwork.
func _update_running_legs(delta: float) -> void:
	var speeds: Vector2 = RUNNING_LEGS_SPEED
	var stepping: float = smoothstep(speeds.x, speeds.y, _locomotion_velocity.length())
	var time: float = RUNNING_LEGS_TIME.x if stepping > _stepping_legs else RUNNING_LEGS_TIME.y
	_stepping_legs = lerpf(_stepping_legs, stepping, 1.0 - exp(-delta / time))
	_running_legs = _stepping_legs
	if _gesture_walks and not _gesture.is_empty():
		_running_legs = maxf(_running_legs, gait_clock.stepping)
	_stance.follow(Vector3(_wanted_stance(), 0.0, 0.0), delta, STANCE_EASE_TIME)
	_running_legs *= 1.0 - stance_share
	set(_RUNNING_LEGS, _running_legs)


## Share of its stance the stroke calls for by now (see STANCE_TIMES).
func _wanted_stance() -> float:
	if not _stroke:
		return 0.0
	var time: float = _stroke_time - _key_time(HIT_MARKER)
	if time < 0.0:
		time = -_seconds_to_hit()
	var fast: float = smoothstep(
		FAST_STANCE_SPEED.x, FAST_STANCE_SPEED.y, _locomotion_velocity.length()
	)
	var times: Vector4 = STANCE_TIMES.lerp(FAST_STANCE_TIMES, fast)
	var taken: float = smoothstep(times.x, times.y, time)
	if _stroke_fading:
		# A swing given up lets the player run on.
		taken *= get_stroke_share()
	var recovery: float = _stroke.recovery_time()
	if recovery > 0.0:
		times.z = maxf(times.z, recovery - 0.5 * RECOVERY_STEP_TIME)
		times.w = maxf(times.w, recovery + 0.5 * RECOVERY_STEP_TIME)
	return taken * (1.0 - smoothstep(times.z, times.w, time))


## Seconds until `hit`: the take-back plays at the speed of the clock, a forward swing still to come
## at its natural one.
func _seconds_to_hit() -> float:
	var hit: float = _key_time(HIT_MARKER)
	if _stroke_released or _stroke_speed < 0.01 or not has_marker(_stroke, SWING_MARKER):
		return (hit - _stroke_time) / maxf(_stroke_speed, 0.01)
	var swing: float = _key_time(SWING_MARKER)
	return maxf(swing - _stroke_time, 0.0) / _stroke_speed + hit - swing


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
	_gesture_frozen = false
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


## Fades the gesture out right away; `freeze` keeps it in the pose it is in, for a stroke to take
## over from there.
func stop_gesture(freeze: bool = false) -> void:
	_gesture_frozen = freeze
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
	_stroke = stroke
	_stroke_speed = speed
	_hold_marker = hold_marker
	_stroke_released = hold_marker.is_empty()
	_stroke_fading = false
	_set_stroke_keys()
	_stroke_time = start_time
	_stroke_fade_in = _until_contact(stroke_fade_in_time)
	if has_marker(stroke, TOSS_MARKER):
		# From wherever the hand holds the ball it swings up evenly, without dropping first.
		_stroke_fade_in = maxf(_stroke_fade_in, _key_time(TOSS_MARKER))
	if _stroke_weight > 0.0:
		pose_changing.emit(_until_contact(stroke_change_time))
	set(_LOW_SELECT, String(stroke.low.animation))
	set(_HIGH_SELECT, String(stroke.high.animation))
	_seek_stroke()


## Plays `stroke` (the same stroke at another height: another pair of clips with the same
## markers) instead of the playing stroke, as far through it as the playing stroke is: at the
## same share between the same markers.
func change_stroke(stroke: StrokeBlend) -> void:
	var previous_keys: PackedFloat32Array = _blend_keys
	_stroke = stroke
	_set_stroke_keys()
	_remap_stroke_time(previous_keys)
	pose_changing.emit(_until_contact(stroke_change_time))
	set(_LOW_SELECT, String(stroke.low.animation))
	set(_HIGH_SELECT, String(stroke.high.animation))
	_seek_stroke()


## Changes the blend weight of the playing stroke (e.g. as the ball's height becomes clearer).
func set_stroke_weight(weight: float) -> void:
	var previous_keys: PackedFloat32Array = _blend_keys
	_stroke.weight = weight
	_set_stroke_keys()
	_remap_stroke_time(previous_keys)
	set(_HEIGHT_BLEND, _shown_weight())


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
	var is_seen: bool = time - _stroke_time > SEEN_SKIP
	_stroke_time = maxf(_stroke_time, time)
	if is_seen:
		pose_changing.emit(_until_contact(stroke_change_time))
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
	var pose: Transform3D = _stroke_pose(skeleton, bone, times)
	_last_stroke_rotation = pose.basis.get_rotation_quaternion()
	if left_handed:
		_last_stroke_rotation = MirrorModifier.mirrored_rotation(
			skeleton, bone, _last_stroke_rotation
		)
	return _last_stroke_rotation


## Seconds until the playing stroke reaches `marker` at its current speed.
func seconds_until_marker(marker: StringName) -> float:
	return (_key_time(marker) - _stroke_time) / _stroke_speed - drawing_delay


## Seconds since the racket met the ball in the playing stroke, negative before it; INF without one
func get_seconds_from_contact() -> float:
	return -seconds_until_marker(HIT_MARKER) if _stroke else INF


## Fade the current stroke out back into locomotion; [param at_once]: without fading, another player
## stands there now.
func stop_stroke(at_once: bool = false) -> void:
	if _stroke and not _stroke_fading:
		_finish_stroke()
	if at_once:
		_stroke = null
		_stroke_fading = false
		_stroke_weight = 0.0


func get_snapshot() -> Dictionary:
	var stroke_snapshot: Dictionary = {}
	if _stroke and not _stroke_fading:
		stroke_snapshot = {
			"low": _stroke.low,
			"high": _stroke.high,
			"weight": _stroke.weight,
			"rises": _stroke.rises,
			"time": _stroke_time,
		}
	return {
		"locomotion": _locomotion_velocity,
		"gait": gait_clock.get_state(),
		"stroke": stroke_snapshot,
		"gesture": get_gesture(),
		"gesture_time": _gesture_time,
		"gesture_walks": _gesture_walks,
		"ready": ready_stance,
		"waiting": waiting_animation,
	}


## Reproduce a pose recorded with `get_snapshot` (used by replays).
func apply_snapshot(snapshot: Dictionary) -> void:
	_locomotion_velocity = snapshot["locomotion"]
	gait_clock.set_state(snapshot["gait"])
	_apply_locomotion()
	_apply_gesture_snapshot(snapshot)
	var stroke_snapshot: Dictionary = snapshot["stroke"]
	if stroke_snapshot.is_empty():
		stop_stroke()
		return
	var stroke := StrokeBlend.new(
		stroke_snapshot["low"],
		stroke_snapshot["high"],
		stroke_snapshot["weight"],
		stroke_snapshot["rises"]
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
	var lead: float = drawing_delay * _stroke_speed
	for marker in _marker_names:
		var marker_time: float = _key_time(marker) - lead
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
		_stroke_weight = minf(_stroke_weight + delta / _stroke_fade_in, 1.0)
	else:
		_stroke_weight = maxf(_stroke_weight - delta / stroke_fade_out_time, 0.0)
	set(_STROKE_BLEND, smoothstep(0.0, 1.0, _stroke_weight))


## Share of the stroke's own stance in the pose of the hips and legs
func _stance_weight() -> float:
	return get_stroke_share() * (1.0 - _running_legs)


## A stroke that ends away from where it began (a serve lands in the court) leaves the player there:
## while its stance gives way, by `left` now, the player itself moves on by what the body loses.
func _carry_on(left: float) -> void:
	if not _stroke or is_zero_approx(left) or _stroke_time < _key_time(HIT_MARKER):
		return
	var skeleton: Skeleton3D = get_node(root_node).get_node("%GeneralSkeleton")
	var way: Vector3 = _stroke_hips(skeleton, get_stroke_clip_times())
	# A server has stood where the serve begins, any other stroke brought the player there itself.
	if not has_marker(_stroke, TOSS_MARKER):
		way -= _stroke_hips(skeleton, Vector2.ZERO)
	way.y = 0.0
	if left_handed:
		way = MirrorModifier.MIRROR * way
	carried_way += skeleton.global_basis * way * left


## Where the hips are in the stroke's clips at `times`.
func _stroke_hips(skeleton: Skeleton3D, times: Vector2) -> Vector3:
	return _stroke_pose(skeleton, skeleton.find_bone(FootworkModifier.HIPS_BONE), times).origin


## Pose of `bone` relative to the skeleton in the stroke's clips at `times`.
func _stroke_pose(skeleton: Skeleton3D, bone: int, times: Vector2) -> Transform3D:
	return ClipPose.blended_pose(
		ClipPose.bone_chain(get_animation(_stroke.low.animation), skeleton, bone, times.x),
		ClipPose.bone_chain(get_animation(_stroke.high.animation), skeleton, bone, times.y),
		_shown_weight()
	)


## `seconds`, or less when the racket meets the ball soon.
func _until_contact(seconds: float) -> float:
	var left: float = _key_time(HIT_MARKER) - _stroke_time
	if left <= 0.0:
		return seconds
	return clampf(left / maxf(_stroke_speed, 0.01) * share_until_contact, 0.05, seconds)


func _is_stroke_fading_in() -> bool:
	return _stroke != null and not _stroke_fading and _stroke_weight < 1.0


## Runs the gesture clock and fades the gesture in while it plays and out after it. A stroke takes
## over from the gesture itself, not from the locomotion under it: the feet of a server stay put.
func _advance_gesture(delta: float) -> void:
	if _gesture.is_empty():
		return
	var length: float = get_animation(_gesture).length
	if not _gesture_frozen:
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


## The tree starts without any of the loops selected, which would be the T pose.
func _select_waiting_animation() -> void:
	for branch in _LOCOMOTION_BRANCHES:
		set(_WAIT_SELECT % branch, String(waiting_animation))


func _apply_ready_weight() -> void:
	for branch in _LOCOMOTION_BRANCHES:
		set("parameters/%s/Stance/blend_amount" % branch, get_ready_share())
	var running: float = smoothstep(
		RUNNING_ARMS_SPEED.x, RUNNING_ARMS_SPEED.y, gait_clock.get_blend_position().length()
	)
	# Standing, the arms are those of the loop the player waits in.
	set(_READY_ARMS, get_ready_share() * (1.0 - running) * gait_clock.stepping)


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


func _compute_rise() -> float:
	if not _stroke or not _stroke.rises:
		return 0.0
	var after: float = smoothstep(0.0, SETTLE_TIME, _stroke_time - _key_time(HIT_MARKER))
	return _shown_weight() * (1.0 - after) * get_stroke_share()


## Seeks both stroke clips to the stroke clock, and shows them at the height they have there.
func _seek_stroke() -> void:
	set(_HEIGHT_BLEND, _shown_weight())
	set(_LOW_SEEK, _clip_time(_low_keys))
	set(_HIGH_SEEK, _clip_time(_high_keys))


## Share of the high clip in the pose at the stroke clock: that of the contact, but a stroke that
## rises to it does so only on the last RISE_TIME (s) of its way there.
func _shown_weight() -> float:
	if not _stroke.rises:
		return _stroke.weight
	var hit_time: float = _key_time(HIT_MARKER)
	return _stroke.weight * smoothstep(hit_time - RISE_TIME, hit_time, _stroke_time)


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
