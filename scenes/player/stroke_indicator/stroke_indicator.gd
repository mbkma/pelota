## Filled circle above a human player's head while the stroke button can be used. It grows as the
## button loads the pace, and its color shows the timing letting go right now would give: red too
## early or too late, through amber, to green when it is clean; then the timing the shot got.
class_name StrokeIndicator
extends Sprite3D

const EARLY_COLOR := Color(0.9, 0.2, 0.15)
const CLOSE_COLOR := Color(1.0, 0.72, 0.2)
const PERFECT_COLOR := Color(0.3, 0.9, 0.35)

## Size without any load, as a share of the full one
@export_range(0.1, 1.0, 0.05) var smallest: float = 0.45


## Shows the timing `quality` in [0, 1] (1: clean) and how far the pace is loaded, in [0, 1].
func show_shot(quality: float, load01: float) -> void:
	scale = Vector3.ONE * lerpf(smallest, 1.0, load01)
	modulate = color_of(quality)


## Color of a `quality` in [0, 1]: from red through amber to green
static func color_of(quality: float) -> Color:
	if quality < 0.5:
		return EARLY_COLOR.lerp(CLOSE_COLOR, quality * 2.0)
	return CLOSE_COLOR.lerp(PERFECT_COLOR, (quality - 0.5) * 2.0)
