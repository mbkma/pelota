## How far shots miss by: like in real tennis most of them only just miss. A shot that would land
## far out lands closer to the line instead; how many shots miss does not change.
class_name MissMargin
extends RefCounted

## Distance (m) beyond the lines misses are squeezed to: a shot this far out lands at 0.7 of it,
## one five times as far at 1.8 times it.
const RALLY_MARGIN: float = 0.4
const SERVE_MARGIN: float = 0.22


## `target` of a ball hit from `from`, moved closer to the lines if it is out: of the singles court,
## or for a serve of the service box across.
static func tightened(target: Vector3, from: Vector3, is_serve: bool) -> Vector3:
	var beyond: Vector2 = _beyond_lines(target, from, is_serve)
	var margin: float = SERVE_MARGIN if is_serve else RALLY_MARGIN
	var squeezed := Vector2(_squeezed(beyond.x, margin), _squeezed(beyond.y, margin))
	return target + Vector3(squeezed.x - beyond.x, 0.0, squeezed.y - beyond.y)


static func is_out(target: Vector3, from: Vector3, is_serve: bool) -> bool:
	return _beyond_lines(target, from, is_serve) != Vector2.ZERO


## How far (m, across and along the court) `target` lies beyond the lines; zero inside them.
static func _beyond_lines(target: Vector3, from: Vector3, is_serve: bool) -> Vector2:
	var length: float = GameConstants.SERVICE_LINE if is_serve else GameConstants.COURT_LENGTH_HALF
	var left: float = -GameConstants.COURT_WIDTH_HALF
	var right: float = GameConstants.COURT_WIDTH_HALF
	if is_serve:
		if from.x > 0.0:
			right = 0.0
		else:
			left = 0.0
	return Vector2(
		target.x - clampf(target.x, left - Ball.RADIUS, right + Ball.RADIUS),
		target.z - clampf(target.z, -length - Ball.RADIUS, length + Ball.RADIUS)
	)


static func _squeezed(distance: float, margin: float) -> float:
	return signf(distance) * margin * log(1.0 + absf(distance) / margin)
