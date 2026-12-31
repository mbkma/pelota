## Tilts a camera up after a ball that would leave the picture at the top (a lob, a toss for a
## smash) and back down with it, as a camera operator does. Lower balls leave the shot as it is.
class_name HighBallTilt
extends RefCounted

## The ball stays this far (degrees) below the upper edge.
const ROOM_ABOVE: float = 2.5
## The furthest (degrees) the camera tilts up: the player is still in the picture
const MAX_TILT: float = 13.0
## Seconds the camera is behind the ball
const TIME: float = 0.3
## A ball closer (m) to the camera than this is flying over it.
const MIN_DISTANCE: float = 5.0

var _tilt := SmoothFollow.new()


## Tilt (rad) to add to that of `camera`, `pitch` (rad) without it, to see `ball` (null: none).
func follow(camera: Camera3D, pitch: float, ball: Ball, delta: float) -> float:
	var wanted: float = 0.0
	if ball and ball.is_visible_in_tree():
		var to_ball: Vector3 = ball.get_global_transform_interpolated().origin
		to_ball -= camera.global_position
		var level: float = Vector2(to_ball.x, to_ball.z).length()
		if level > MIN_DISTANCE:
			var top: float = pitch + deg_to_rad(camera.fov * 0.5 - ROOM_ABOVE)
			wanted = clampf(atan2(to_ball.y, level) - top, 0.0, deg_to_rad(MAX_TILT))
	return _tilt.follow(Vector3(wanted, 0.0, 0.0), delta, TIME).x


## Back to the shot without a high ball
func reset() -> void:
	_tilt.set_to(Vector3.ZERO)
