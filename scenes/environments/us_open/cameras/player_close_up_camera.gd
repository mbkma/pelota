## Broadcast camera at court level that shows one player between points, with a long lens like the
## courtside cameras of a real tennis broadcast: the whole player with some of the court around, and
## it follows them like an operator, with a little lag.
class_name PlayerCloseUpCamera
extends Camera3D

## How quickly (1/s) the camera turns and zooms after the player
const FOLLOW_RATE: float = 4.0
## Distance (m) in front of and behind the player that stays sharp
const FOCUS_DEPTH: float = 1.5

## Height (m) above the player's feet the shot is centred on, and how much (m) it shows from top to
## bottom
@export_range(0.0, 2.0, 0.05, "suffix:m") var aim_height: float = 1.1
@export_range(1.0, 10.0, 0.1, "suffix:m") var picture_height: float = 3.4

var _player: Player


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	if not current:
		set_process(false)
		return
	_aim(1.0 - exp(-FOLLOW_RATE * delta))


## Cuts to `player` and follows them while the camera is on air.
func frame(player: Player) -> void:
	_player = player
	_aim(1.0)
	set_process(true)


## Turns and zooms `weight` (0 to 1) of the way to the shot of the player.
func _aim(weight: float) -> void:
	var target: Vector3 = (
		_player.get_global_transform_interpolated().origin + Vector3.UP * aim_height
	)
	var to_target: Vector3 = target - global_position
	global_basis = global_basis.slerp(Basis.looking_at(to_target), weight)
	var framed_fov: float = rad_to_deg(2.0 * atan(picture_height * 0.5 / to_target.length()))
	fov = lerpf(fov, framed_fov, weight)
	CameraFocus.focus(self, to_target.length(), FOCUS_DEPTH)
