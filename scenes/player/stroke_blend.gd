## The stroke animation a swing plays: one stroke clip, or two clips of the same stroke type
## blended by `weight` (0 plays `low`, 1 plays `high`) to meet the ball at a height between theirs
## (see Model.get_stroke_blend). Both clips have the same markers; the blend plays on a common
## timeline whose marker times lie between theirs by `weight` (see PlayerAnimator).
class_name StrokeBlend
extends RefCounted

var low: StrokeClip
var high: StrokeClip
var weight: float
## Whether the stroke is prepared like `low` and only rises to the height between its clips on the
## way to the ball: a high groundstroke has the take-back of a normal one.
var rises: bool


func _init(p_low: StrokeClip, p_high: StrokeClip, p_weight: float, p_rises: bool = false) -> void:
	low = p_low
	high = p_high
	weight = p_weight
	rises = p_rises


## Whether the player hits the ball running on through it.
func is_running() -> bool:
	return low.stance == StrokeClip.Stance.RUNNING


## Seconds after contact until the player recovers (see StrokeClip.recovery_time), 0: as usual.
func recovery_time() -> float:
	return lerpf(low.recovery_time, high.recovery_time, weight)


func is_same_swing(other: StrokeBlend) -> bool:
	return other != null and other.low == low and other.high == high


## Whether `other` plays the same stroke (e.g. both a backhand), at whatever height.
func is_same_stroke(other: StrokeBlend) -> bool:
	return other != null and other.low.stroke_types == low.stroke_types
