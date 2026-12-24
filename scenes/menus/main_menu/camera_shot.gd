## One shot of the menu's camera (see MenuCameraDirector): a move from one position, focus and
## field of view to another. Its resource name says what it shows.
class_name CameraShot
extends Resource

@export var from_position: Vector3
@export var to_position: Vector3
## Point the camera looks at, moving too
@export var from_focus: Vector3
@export var to_focus: Vector3
@export_range(1.0, 179.0, 0.1, "degrees") var from_fov: float = 50.0
@export_range(1.0, 179.0, 0.1, "degrees") var to_fov: float = 50.0
@export_range(0.1, 60.0, 0.1, "or_greater", "suffix:s") var duration: float = 12.0
