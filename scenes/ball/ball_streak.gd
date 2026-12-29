## Motion blur of the flying ball (see MotionStreak): as wide as the ball, facing the camera.
class_name BallStreak
extends MotionStreak

## Width of the ribbon as a share of the ball's: its edges are soft, so it is a little narrower.
const WIDTH: float = 0.85

@export var ball: Ball


func _edges() -> PackedVector3Array:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not ball.is_visible_in_tree():
		return []
	var center: Vector3 = ball.get_global_transform_interpolated().origin
	var across: Vector3 = ball.velocity.cross(camera.global_position - center)
	if across.is_zero_approx():
		return []
	across = across.normalized() * Ball.RADIUS * WIDTH
	return [center - across, center + across]
