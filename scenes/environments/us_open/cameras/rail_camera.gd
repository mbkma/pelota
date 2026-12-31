## Broadcast camera at court level that runs on a rail along the wall behind a baseline: it rolls
## left and right with the player on its end instead of turning, so the court keeps its
## perspective while the stands slide by. It follows only part of the way and a little late, like
## an operator pushing the camera on its wheels.
class_name RailCamera
extends CourtsideCamera

## Share of the player's way off the middle of the court that the camera goes along
@export_range(0.0, 1.0, 0.01) var follow_share: float = 0.62
## How far (m) the rail reaches to either side of the middle
@export_range(0.0, 8.0, 0.1, "suffix:m") var rail_reach: float = 4.5
## Seconds the camera is behind the player, and how fast it rolls at most
@export_range(0.05, 2.0, 0.05, "suffix:s") var lag: float = 0.45
@export_range(0.5, 10.0, 0.1, "suffix:m/s") var top_speed: float = 4.0

var _speed: float = 0.0


func _process(delta: float) -> void:
	# A critically damped spring starts and stops as softly as a rolling weight.
	var rate: float = 2.0 / lag
	var pull: float = (_place() - position.x) * rate * rate - 2.0 * rate * _speed
	_speed = clampf(_speed + pull * delta, -top_speed, top_speed)
	position.x += _speed * delta
	_tilt_up(delta)


## Follows `player` (on this camera's end), cutting straight to them; the tilt set in the scene
## stays.
func follow(player: Player) -> void:
	_player = player
	_speed = 0.0
	position.x = _place()
	rotation.x = _level_tilt
	_high_ball.reset()
	focus_on_court()
	set_process(true)


## Where on the rail the camera wants to be.
func _place() -> float:
	return clampf(
		_player.get_global_transform_interpolated().origin.x * follow_share, -rail_reach, rail_reach
	)
