## Focuses a camera the way a camera operator does with a long lens: what is near its subject is
## sharp, what lies in front of and behind it blurs. How much it blurs, and over which distance, is
## set in the camera's CameraAttributesPractical. A graphics setting turns the blur off (see
## GraphicsSettings).
class_name CameraFocus
extends RefCounted


## Focuses `camera` on what is `distance` meters away and at most `depth` meters nearer or farther.
static func focus(camera: Camera3D, distance: float, depth: float) -> void:
	var attributes: CameraAttributesPractical = camera.attributes
	attributes.dof_blur_near_distance = maxf(distance - depth, 0.1)
	attributes.dof_blur_far_distance = distance + depth
