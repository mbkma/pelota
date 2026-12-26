## The mark a ball leaves where it touches the court: an ellipse, the longer the flatter and faster
## the ball came in. The ball is in if any of it touches the line.
class_name BounceMark
extends RefCounted

## Half the width (m) of a mark, and half the length of the longest
const HALF_WIDTH: float = 0.026
const MAX_HALF_LENGTH: float = 0.06
## Share of its width a mark is longer by for each m/s along the court per m/s down
const STRETCH: float = 0.3

## Middle of the mark on the court (x, z), and where the ball flew
var center: Vector2
var direction: Vector2
var half_length: float


func _init(position: Vector3, impact: Vector3) -> void:
	center = Vector2(position.x, position.z)
	var along := Vector2(impact.x, impact.z)
	direction = along.normalized() if along.length() > 0.01 else Vector2.DOWN
	var flatness: float = along.length() / maxf(absf(impact.y), 0.1)
	half_length = minf(HALF_WIDTH * (1.0 + STRETCH * flatness), MAX_HALF_LENGTH)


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
	var across: float = direction.orthogonal().dot(axis) * HALF_WIDTH
	return sqrt(along * along + across * across)
