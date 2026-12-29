## The strokes a player swings in its own way, e.g. captured from the real player: they replace the
## model's stroke clips of the same stroke types and stance (see Model.stroke_clips); all other
## strokes are the model's.
class_name StrokeStyle
extends Resource

## The style this one builds on, if any: its strokes are swung but for those `clips` replace.
@export var base: StrokeStyle
@export var clips: Array[StrokeClip] = []
## Whether the backhand is hit with one hand: the player then never swings the two-handed running
## backhand, but its own one also on the run.
@export var one_handed_backhand: bool = false
## The gesture bouncing the ball before the serve. It stands on the spots the player's own serve
## starts on, so that no foot moves in between: a serve of its own needs a bounce of its own.
@export var serve_bounce: StringName = &"serve_bounce"
## The same for the serve's further versions, from version 1 (see StrokeClip.version)
@export var version_bounces: Array[StringName] = []


## `defaults` with the player's own clips in place of those they replace.
func applied_to(defaults: Array[StrokeClip]) -> Array[StrokeClip]:
	var based_on: Array[StrokeClip] = base.applied_to(defaults) if base else defaults
	var result: Array[StrokeClip] = based_on.filter(
		func(clip: StrokeClip) -> bool:
			return (
				not clips.any(func(own: StrokeClip) -> bool: return own.replaces(clip))
				and not (one_handed_backhand and _is_running_backhand(clip))
			)
	)
	result.append_array(clips)
	return result


func _is_running_backhand(clip: StrokeClip) -> bool:
	return clip.stance == StrokeClip.Stance.RUNNING and clip.supports(Stroke.StrokeType.BACKHAND)
