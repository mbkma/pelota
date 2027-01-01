## The mark a ball leaves where it touches the court: an oval, the wider the harder the ball comes
## down, and the longer the further it skids. A slice, which turns against its flight, or a flat
## serve skids and scrapes a long mark; topspin makes the ball almost roll over the ground and
## leaves a short, round one. The ball is in if any of it touches the line.
class_name BounceMark
extends RefCounted

## Half the width (m) of the mark of a ball that barely drops, and of one that comes down with
## HARD_IMPACT (m/s) or more
const HALF_WIDTHS: Vector2 = Vector2(0.018, 0.031)
const HARD_IMPACT: float = 15.0
## Half the length (m) of the longest mark
const MAX_HALF_LENGTH: float = 0.08
## Seconds a ball skids over the ground before it jumps off
const SKID_TIME: float = 0.003

## Middle of the mark on the court (x, z), and where the ball flew
var center: Vector2
var direction: Vector2
var half_width: float
var half_length: float
## How hard (0 to 1) the ball came down
var hardness: float
## How far the ball's sidespin twists the mark: from -1 to 1 (to the hitter's left)
var twist: float


## `spin` is the ball's before it bounces (see Ball.spin).
func _init(position: Vector3, impact: Vector3, spin: Vector3) -> void:
	center = Vector2(position.x, position.z)
	var along := Vector2(impact.x, impact.z)
	direction = along.normalized() if along.length() > 0.01 else Vector2.DOWN
	hardness = clampf(absf(impact.y) / HARD_IMPACT, 0.0, 1.0)
	half_width = lerpf(HALF_WIDTHS.x, HALF_WIDTHS.y, hardness)
	# How fast the bottom of the turning ball slides over the ground
	var skid: float = along.length() - spin.y * Ball.spin_rate(impact.length()) * Ball.RADIUS
	half_length = minf(half_width + absf(skid) * SKID_TIME * 0.5, MAX_HALF_LENGTH)
	twist = clampf(spin.x, -1.0, 1.0)


## How far (m) the mark reaches into `region` of the court (x, z), over the line it is nearest to;
## negative by how far it is out.
func margin(region: Rect2) -> float:
	var reach := Vector2(_reach(Vector2.RIGHT), _reach(Vector2.DOWN))
	var inside: Vector2 = (center - region.position).min(region.end - center) + reach
	if inside.x < 0.0 and inside.y < 0.0:
		return -inside.length()
	return minf(inside.x, inside.y)


## How far (m) the mark reaches from its middle along `axis`.
func _reach(axis: Vector2) -> float:
	var along: float = direction.dot(axis) * half_length
	var across: float = direction.orthogonal().dot(axis) * half_width
	return sqrt(along * along + across * across)
