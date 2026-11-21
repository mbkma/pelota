## Marker painted on the court for where a stroke is aimed. The ellipse shows where the ball may
## land, along and across its flight; the dot marks the aim point itself.
class_name BallAimMarker
extends Node3D

## Radius used when a controller does not report an uncertainty.
const DEFAULT_RADIUS: float = 0.3

@export var normal_color: Color = Color(0.85, 0.95, 0.3, 0.5)
@export var highlight_color: Color = Color(1.0, 0.8, 0.1, 0.75)

@onready var _area: MeshInstance3D = $Area
@onready var _area_material: StandardMaterial3D = _area.get_active_material(0)


## Sets the landing area: radii (m) across (x) and along (y) the flight of a ball hit from `from`
## to the marker.
func set_spread(spread: Vector2, from: Vector3) -> void:
	var along: Vector3 = global_position - from
	var yaw: float = atan2(along.x, along.z) if along.length_squared() > 0.0001 else 0.0
	_area.global_basis = (
		Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(spread.x, 1.0, spread.y))
	)


## Highlights the marker, e.g. for a perfectly timed stroke.
func set_highlighted(highlighted: bool) -> void:
	_area_material.albedo_color = highlight_color if highlighted else normal_color
