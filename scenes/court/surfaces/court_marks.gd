## The marks balls and sliding shoes leave on a clay court. The oldest vanish first, and all of them
## when the court is swept between the sets. Surfaces without a mark_color keep none.
class_name CourtMarks
extends MultiMeshInstance3D

## Marks kept
const CAPACITY: int = 320
## Height (m) above the court and its lines
const HEIGHT: float = 0.004
## Width (m) of the mark of a sliding shoe, and how far (m) it slides for each m/s of the player
const SLIDE_WIDTH: float = 0.09
const SLIDE_LENGTH: float = 0.16

var _next: int = 0


func _ready() -> void:
	multimesh.instance_count = CAPACITY
	sweep()


func sweep() -> void:
	_next = 0
	multimesh.visible_instance_count = 0


## The mark of a ball that landed on `position` with the velocity `impact`.
func add_ball_mark(position_on_court: Vector3, impact: Vector3) -> void:
	var mark := BounceMark.new(position_on_court, impact)
	_add(
		position_on_court,
		Vector3(mark.direction.x, 0.0, mark.direction.y),
		Vector2(BounceMark.HALF_WIDTH, mark.half_length) * 2.0
	)


## The mark of a shoe that starts to slide at `position_on_court` with the player's `velocity`.
func add_slide_mark(position_on_court: Vector3, velocity: Vector3) -> void:
	var length: float = velocity.length() * SLIDE_LENGTH
	var direction: Vector3 = velocity.normalized()
	_add(position_on_court + direction * length * 0.5, direction, Vector2(SLIDE_WIDTH, length))


## A mark `size` (m: across, along `direction`) big.
func _add(center: Vector3, direction: Vector3, size: Vector2) -> void:
	var color: Color = CourtSurface.current.mark_color
	if color.a <= 0.0:
		return
	var along: Vector3 = direction if direction.length_squared() > 0.5 else Vector3.FORWARD
	var basis_on_court := Basis(Vector3.UP.cross(along) * size.x, Vector3.UP, along * size.y)
	multimesh.set_instance_transform(
		_next, Transform3D(basis_on_court, Vector3(center.x, HEIGHT, center.z))
	)
	multimesh.set_instance_color(_next, color)
	_next = (_next + 1) % CAPACITY
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _next)
	if _next == 0:
		multimesh.visible_instance_count = CAPACITY
