## How hard the opponent's last shot makes the next one, to tell forced from unforced errors: an
## error is unforced when the player had time to set up for a ball that was neither fast nor deep.
class_name ShotPressure
extends RefCounted

## Pressure from which a miss counts as forced
const FORCING: float = 0.5
## Speed (m/s, averaged from the opponent's contact to the player's own) at which a player gets to
## the ball without hurry, and flat out.
const RUN_SPEED: Vector2 = Vector2(1.2, 3.2)
## Speed (m/s) of the opponent's shot off the racket from which it is hard to control, and from
## which fully (half of the rally balls leave the racket slower than ~33 m/s).
const PACE: Vector2 = Vector2(32.0, 40.0)
## Seconds from the opponent's contact below which the player has to react (a ball at the net), and
## from which there is time to set up.
const REACTION_TIME: Vector2 = Vector2(0.45, 0.9)

var _seconds: float = 0.0
var _shot_speed: float = 0.0
var _receiver_position: Vector3


## Starts watching the shot that just left the racket at `shot_speed` (m/s, 0 for a serve, whose
## pace says little: it arrives much slower) toward a player at `receiver_position`.
func watch_shot(shot_speed: float, receiver_position: Vector3) -> void:
	_seconds = 0.0
	_shot_speed = shot_speed
	_receiver_position = receiver_position


func advance(delta: float) -> void:
	_seconds += delta


## Whether the shot watched forces an error of the player who meets it now, standing at
## `position`. A miss off a first serve is always forced. `depth_pressure` is that of the bounce
## (see ContactQuality.depth_pressure), 0 for a volley.
func is_forcing(position: Vector3, depth_pressure: float, is_first_serve_return: bool) -> bool:
	if is_first_serve_return:
		return true
	var seconds: float = maxf(_seconds, 0.001)
	var run := Vector2(position.x - _receiver_position.x, position.z - _receiver_position.z)
	var pressure: float = maxf(_share(RUN_SPEED, run.length() / seconds), _share(PACE, _shot_speed))
	pressure = maxf(pressure, 1.0 - _share(REACTION_TIME, seconds))
	return maxf(pressure, depth_pressure) >= FORCING


static func _share(from_to: Vector2, value: float) -> float:
	return clampf(inverse_lerp(from_to.x, from_to.y, value), 0.0, 1.0)
