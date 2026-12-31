## Broadcast camera low behind a baseline, centred on the court just over the back wall, operated
## like the baseline cameras of a real tennis broadcast (measured from US Open 2025 footage): it
## shows the court from behind the player on its end and pans after them, keeping them off centre
## towards their side so the court stays in the picture. It tilts up after high balls (see
## HighBallTilt).
class_name CourtsideCamera
extends Camera3D

## Share of the angle to the player that the camera pans
const PAN_SHARE: float = 0.55
## How quickly (1/s) the camera turns after the player
const PAN_RATE: float = 3.0
## The court (length in m) stays sharp up to the far baseline, the stands behind it do not.
const COURT_LENGTH: float = 23.77
## Distance (m) behind the far baseline a player still stands sharp at
const FAR_MARGIN: float = 6.0

## Player on this camera's end
var _player: Player
## Tilt (rad) of the shot without a high ball, as set in the scene
var _level_tilt: float = 0.0
var _high_ball := HighBallTilt.new()


func _ready() -> void:
	_level_tilt = rotation.x
	set_process(false)


func _process(delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, _pan(), 1.0 - exp(-PAN_RATE * delta))
	_tilt_up(delta)


## Stands at `place` from now on, turned like it and showing `new_fov` (degrees).
func set_up(place: Transform3D, new_fov: float) -> void:
	transform = place
	fov = new_fov
	_level_tilt = rotation.x


## Follows `player` (on this camera's end), cutting straight to them.
func follow(player: Player) -> void:
	_player = player
	rotation = Vector3(_level_tilt, _pan(), 0.0)
	_high_ball.reset()
	focus_on_court()
	set_process(true)


func _tilt_up(delta: float) -> void:
	rotation.x = _level_tilt + _high_ball.follow(self, _level_tilt, _player.ball, delta)


## Keeps everything up to behind the far baseline sharp.
func focus_on_court() -> void:
	var far_end: float = absf(global_position.z) + COURT_LENGTH * 0.5 + FAR_MARGIN
	CameraFocus.focus(self, far_end * 0.5, far_end * 0.5)


func _pan() -> float:
	var to_player: Vector3 = _player.get_global_transform_interpolated().origin - global_position
	var bearing: float = atan2(-to_player.x, -to_player.z)
	# Straight down the court, towards the net
	var ahead: float = atan2(global_position.x, global_position.z)
	return ahead + wrapf(bearing - ahead, -PI, PI) * PAN_SHARE
