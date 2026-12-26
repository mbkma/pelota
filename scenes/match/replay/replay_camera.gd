## Camera of the TV replays: it stands low beside the court in front of the player who hit the last
## stroke, stays on the player with a long lens until the ball has left the racket and then goes
## along with the ball, rising to look over the net and the ball kid kneeling at its post.
class_name ReplayCamera
extends Camera3D

## Where it stands: how far (m) beside the middle of the court, above it, and from the player
## toward the net
@export_range(5.0, 11.0, 0.1, "suffix:m") var beside: float = 9.6
@export_range(0.2, 4.0, 0.1, "suffix:m") var height: float = 0.9
@export_range(0.0, 12.0, 0.1, "suffix:m") var ahead: float = 6.0
## Height (m) it rises to while it goes along with the ball
@export_range(0.2, 6.0, 0.1, "suffix:m") var ball_height: float = 2.6
## Height (m) of the picture at the player, and of its middle above the player's feet
@export_range(1.0, 5.0, 0.1, "suffix:m") var picture_height: float = 2.7
@export_range(0.0, 2.0, 0.05, "suffix:m") var aim_height: float = 1.05
## Height (m) of the picture where the ball lands
@export_range(1.0, 10.0, 0.1, "suffix:m") var ball_picture_height: float = 3.6
## Distance (m) in front of and behind what it shows that stays sharp
@export_range(0.1, 5.0, 0.1, "suffix:m") var focus_depth: float = 1.4

var _aim: Vector3
var _picture: float


## Takes its place for a stroke `hitter` plays at `spot`.
func stand_by(spot: Vector3) -> void:
	global_position = Vector3(beside, height, spot.z - signf(spot.z) * ahead)
	_aim = spot + Vector3.UP * aim_height
	_picture = picture_height
	_point()


## Shows the player at `spot`, or `ball` by `ball_share` (0 to 1) of the way.
func follow(spot: Vector3, ball: Variant, ball_share: float) -> void:
	_aim = spot + Vector3.UP * aim_height
	_picture = picture_height
	global_position.y = lerpf(height, ball_height, ball_share)
	if ball != null:
		_aim = _aim.lerp((ball as Transform3D).origin, ball_share)
		_picture = lerpf(picture_height, ball_picture_height, ball_share)
	_point()


func _point() -> void:
	var distance: float = global_position.distance_to(_aim)
	look_at(_aim)
	fov = rad_to_deg(2.0 * atan(_picture * 0.5 / distance))
	CameraFocus.focus(self, distance, focus_depth)
