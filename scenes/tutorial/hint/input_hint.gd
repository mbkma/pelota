## What the player does on its device in a lesson, as a short loop: the pictures of the devices (see
## GamepadPicture and KeyboardPicture) show it again and again.
class_name InputHint
extends Resource

enum Shot {
	NONE,
	TOPSPIN,
	SLICE,
	DROP_SHOT,
	LOB,
}

enum Move {
	NONE,
	## Running: one direction after the other
	AROUND,
	## Stepping in for the ball
	FORWARD,
	## Giving ground to it
	BACK,
	## Running to the side for it, to the right and to the left in turn
	SIDE,
}

## The moments of the loop (s): the stance is taken, the button held and the shot aimed meanwhile
const LENGTH: float = 2.8
const MOVE_TIME := Vector2(0.15, 0.95)
const SIDE_TIME := Vector2(0.1, 0.65)
const PRESS_START: float = 0.9
const AIM_TIME := Vector2(1.1, 1.9)
## The button that plays high is held a little longer than the stroke button, by this on both sides.
const HIGH_LEAD: float = 0.15
## When the button of a serve is pressed again, to hit the ball
const SERVE_PRESS_TIME := Vector2(2.2, 2.4)
## Seconds a button or a stick takes from one place to the other
const TRAVEL: float = 0.12

@export var button: Shot = Shot.NONE
## How long the button is held: the longer, the harder the ball is hit
@export_range(0.1, 1.2, 0.05, "suffix:s") var hold_time: float = 0.5
## Whether the button that plays high is held with it
@export var is_high: bool = false
@export var move: Move = Move.NONE
## Whether the shot is aimed, to the left and to the right in turn
@export var aims: bool = false
## Only to this side, 0 for both
@export_enum("Left:-1", "Both:0", "Right:1") var aim_side: int = 0
## Whether the button is pressed again to hit the ball (a serve)
@export var is_serve: bool = false


## How far (0 to 1) the button is down `time` seconds after the loop began.
func press_at(time: float) -> float:
	if button == Shot.NONE:
		return 0.0
	var press: float = _pulse(time, Vector2(PRESS_START, PRESS_START + hold_time))
	return maxf(press, _pulse(time, SERVE_PRESS_TIME)) if is_serve else press


## How far the button that plays high is down.
func high_at(time: float) -> float:
	if not is_high:
		return 0.0
	var start: float = PRESS_START - HIGH_LEAD
	return _pulse(time, Vector2(start, PRESS_START + hold_time + HIGH_LEAD))


## Where the player moves (x right, y forward).
func move_at(time: float) -> Vector2:
	match move:
		Move.AROUND:
			var part: float = LENGTH / 4.0
			var turn: int = int(fmod(time, LENGTH) / part)
			var way: Vector2 = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][turn]
			return way * _pulse(fmod(time, part), Vector2(0.06, part - 0.12), part)
		Move.FORWARD:
			return Vector2.DOWN * _pulse(time, MOVE_TIME)
		Move.BACK:
			return Vector2.UP * _pulse(time, MOVE_TIME)
		Move.SIDE:
			return Vector2(_side_at(time), 0.0) * _pulse(time, SIDE_TIME)
	return Vector2.ZERO


## Where the shot is aimed (x right, y deeper).
func aim_at(time: float) -> Vector2:
	if not aims:
		return Vector2.ZERO
	var side: float = float(aim_side) if aim_side != 0 else _side_at(time)
	return Vector2(side, 0.0) * _pulse(time, AIM_TIME)


## Right (1) and left (-1) in turn
static func _side_at(time: float) -> float:
	return 1.0 if int(time / LENGTH) % 2 == 0 else -1.0


## Up between the two moments of `span` in each loop of `length`.
static func _pulse(time: float, span: Vector2, length: float = LENGTH) -> float:
	var at: float = fmod(time, length)
	return smoothstep(span.x, span.x + TRAVEL, at) * (1.0 - smoothstep(span.y, span.y + TRAVEL, at))
