## The strokes a player swings in its own way, e.g. captured from the real player: they replace the
## model's stroke clips of the same stroke types and stance (see Model.stroke_clips); all other
## strokes are the model's.
class_name StrokeStyle
extends Resource

@export var clips: Array[StrokeClip] = []
## How much farther (m) behind the baseline the player waits to serve, for a serve whose front foot
## steps forward during the toss: it must not touch the baseline before contact.
@export_range(0.0, 1.0, 0.01, "suffix:m") var serve_setback: float = 0.0


## `defaults` with the player's own clips in place of those they replace.
func applied_to(defaults: Array[StrokeClip]) -> Array[StrokeClip]:
	var result: Array[StrokeClip] = defaults.filter(
		func(clip: StrokeClip) -> bool:
			return not clips.any(func(own: StrokeClip) -> bool: return own.replaces(clip))
	)
	result.append_array(clips)
	return result
