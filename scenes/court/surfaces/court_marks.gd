## The marks balls, sliding shoes and steps leave on a clay court, and fainter on grass. The oldest
## vanish first, and all of them when the court is swept between the sets. What a surface keeps is
## up to its mark colors (see CourtSurface).
class_name CourtMarks
extends MultiMeshInstance3D

## What left a mark (see court_mark.gdshader)
enum Kind { BALL, SLIDE, STEP }

## Height (m) above the court and its lines
const HEIGHT: float = 0.004
## Width (m) of the mark of a sliding shoe, and how far (m) it slides for each m/s of the player
const SLIDE_WIDTH: float = 0.13
const SLIDE_LENGTH: float = 0.17
## Size (m) of a shoe's print
const STEP_SIZE: Vector2 = Vector2(0.105, 0.29)
## How strongly the relief of each kind shows
const RELIEF: Dictionary[Kind, float] = {Kind.BALL: 2.4, Kind.SLIDE: 0.6, Kind.STEP: 0.14}
## How much larger than its mark a ball's is drawn, for the clay it pushes up around it
const BALL_RIM: float = 1.35
## How deep a ball that barely drops digs in, compared with one that lands at a rally's pace
const SOFT_BALL_DEPTH: float = 0.35

## Marks kept
@export_range(1, 4000) var capacity: int = 320

var _next: int = 0


func _ready() -> void:
	multimesh.instance_count = capacity
	sweep()


func sweep() -> void:
	_next = 0
	multimesh.visible_instance_count = 0


## The mark of a ball that landed on `position_on_court` with the velocity `impact` and `spin`: a
## hard ball digs in deep, a soft one or one that skids along only scratches the ground.
func add_ball_mark(position_on_court: Vector3, impact: Vector3, spin: Vector3) -> void:
	var mark := BounceMark.new(position_on_court, impact, spin)
	var depth: float = lerpf(SOFT_BALL_DEPTH, 1.3, mark.hardness)
	depth *= sqrt(mark.half_width / mark.half_length)
	var color: Color = CourtSurface.current.mark_color
	color.a *= clampf(0.35 + 0.65 * depth, 0.0, 1.0)
	_add(
		Kind.BALL,
		position_on_court,
		Vector3(mark.direction.x, 0.0, mark.direction.y),
		Vector2(mark.half_width, mark.half_length) * 2.0 * BALL_RIM,
		color,
		depth,
		mark.twist
	)


## The mark of a shoe that starts to slide at `position_on_court` with the player's `velocity`.
func add_slide_mark(position_on_court: Vector3, velocity: Vector3) -> void:
	var length: float = velocity.length() * SLIDE_LENGTH
	var direction: Vector3 = velocity.normalized()
	_add(
		Kind.SLIDE,
		position_on_court + direction * length * 0.5,
		direction,
		Vector2(SLIDE_WIDTH, length),
		CourtSurface.current.slide_mark_color
	)


## The print of a shoe that comes down at `position_on_court`, pointing in `direction`.
func add_step(position_on_court: Vector3, direction: Vector3) -> void:
	_add(
		Kind.STEP,
		position_on_court,
		direction.normalized(),
		STEP_SIZE,
		CourtSurface.current.step_mark_color
	)


## A mark `size` (m: across, along `direction`) big, `depth` times as deep as usual for its kind and
## twisted by `twist` (-1 to 1).
func _add(
	kind: Kind,
	center: Vector3,
	direction: Vector3,
	size: Vector2,
	color: Color,
	depth: float = 1.0,
	twist: float = 0.0
) -> void:
	if color.a <= 0.0:
		return
	var material := multimesh.mesh.surface_get_material(0) as ShaderMaterial
	material.set_shader_parameter(&"loose_lightness", CourtSurface.current.loose_lightness)
	material.set_shader_parameter(&"line_mark_color", CourtSurface.current.line_mark_color)
	var along := Vector3(direction.x, 0.0, direction.z)
	along = along.normalized() if along.length_squared() > 0.01 else Vector3.FORWARD
	# The mark runs along the plane's -Z.
	var basis_on_court := Basis(along.cross(Vector3.UP) * size.x, Vector3.UP, -along * size.y)
	multimesh.set_instance_transform(
		_next, Transform3D(basis_on_court, Vector3(center.x, HEIGHT, center.z))
	)
	multimesh.set_instance_color(_next, color)
	multimesh.set_instance_custom_data(
		_next, Color(float(kind) + twist * 0.4, randf(), RELIEF[kind] * depth, size.y / size.x)
	)
	_next = (_next + 1) % capacity
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _next)
	if _next == 0:
		multimesh.visible_instance_count = capacity
