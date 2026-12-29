## The stroke animation a swing plays: one stroke clip, or two clips of the same stroke type
## blended by `weight` (0 plays `low`, 1 plays `high`) to meet the ball at a height between theirs
## (see Model.get_stroke_blend). Both clips have the same markers; the blend plays on a common
## timeline whose marker times lie between theirs by `weight` (see PlayerAnimator).
class_name StrokeBlend
extends RefCounted

var low: StrokeClip
var high: StrokeClip
var weight: float


func _init(p_low: StrokeClip, p_high: StrokeClip, p_weight: float) -> void:
	low = p_low
	high = p_high
	weight = p_weight


## Whether the player hits the ball running on through it.
func is_running() -> bool:
	return low.stance == StrokeClip.Stance.RUNNING


func is_same_swing(other: StrokeBlend) -> bool:
	return other != null and other.low == low and other.high == high


## Whether `other` plays the same stroke (e.g. both a backhand), at whatever height.
func is_same_stroke(other: StrokeBlend) -> bool:
	return other != null and other.low.stroke_types == low.stroke_types
