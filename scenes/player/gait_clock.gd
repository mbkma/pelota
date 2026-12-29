## Which gait the player moves in and where in its step it is. The player always moves in one clean
## gait, ahead, back or to a side: the legs turn so that the way it goes is one of these (see
## LegTurn), and what is left of the difference the feet make up for (see FootworkModifier). Mixing
## e.g. a side step with a backpedal for a diagonal would show neither.
## All gaits run on this one clock: `phase` is the share of the cycle that has passed, the same for
## every clip. It runs as fast as the ground is covered. Slower than its gait was captured, the
## player takes shorter steps (`stride_scale`) as well as fewer; the clip itself plays in full, not
## faded into standing.
## Directions are yaws (rad): 0 ahead, positive to the left.
class_name GaitClock
extends RefCounted

enum Way { AHEAD, LEFT, BACK, RIGHT }

## Another way is taken once it is this much (rad) nearer than the current one.
const WAY_HYSTERESIS: float = deg_to_rad(12.0)
## Slower than the first speed (m/s) the player stands, from the second on it steps in full; it
## takes STEPPING_TIME (s) to get from one into the other.
const STEPPING_SPEED: Vector2 = Vector2(0.2, 0.6)
const STEPPING_TIME: float = 0.07
## Seconds the clips take to change over
const BLEND_TIME: float = 0.3
## Speeds (m/s) between which walking becomes jogging, jogging running, shuffling running sideways,
## and walking backward backpedaling: the gaits differ too much to stay in between.
const JOG_SPEED: Vector2 = Vector2(1.9, 2.5)
const RUN_SPEED: Vector2 = Vector2(2.6, 3.4)
const CROSSOVER_SPEED: Vector2 = Vector2(2.2, 2.8)
const BACKPEDAL_SPEED: Vector2 = Vector2(1.8, 2.6)
## Shortest and longest steps, as a share of the captured ones
const STRIDE_RANGE: Vector2 = Vector2(0.55, 1.2)

## Whether the player is left-handed: it plays the clips, those of a right-handed one, mirrored
var left_handed: bool = false
var phase: float = 0.0
## Share of the steps over standing
var stepping: float = 0.0
## Length of the steps as a share of the captured ones
var stride_scale: float = 1.0

## Gaits of each way, from the slowest to the fastest, and the speeds between which they change
var _gaits: Array[Array] = []
var _changes: Array[Array] = []
## The way the clips go
var _way: Way = Way.AHEAD
var _is_standing: bool = true
var _speed: float = 0.0
## Where in the blend space the clips are taken from (x = right, y = ahead)
var _blend := SmoothFollow.new(Vector3(0.0, 1.0, 0.0))


func _init(ahead: Array[Gait], left: Array[Gait], back: Array[Gait], right: Array[Gait]) -> void:
	_gaits = [ahead, left, back, right]
	_changes = [[JOG_SPEED, RUN_SPEED], [CROSSOVER_SPEED], [BACKPEDAL_SPEED], [CROSSOVER_SPEED]]


## Moves on by `delta` (s) at `velocity` (m/s, x = right, y = ahead).
func advance(velocity: Vector2, delta: float) -> void:
	var clip_velocity := Vector2(-velocity.x, velocity.y) if left_handed else velocity
	var speed: float = velocity.length()
	if speed > STEPPING_SPEED.x:
		_way = _nearest_way(yaw_of(clip_velocity))
	if _is_standing and speed > STEPPING_SPEED.x:
		# The first step is that of the foot on the side the player goes to.
		_is_standing = false
		var first: int = 1 if _way == Way.RIGHT else 0
		phase = fposmod(_down(first) + _stance(first), 1.0)
	elif speed < STEPPING_SPEED.x * 0.5:
		_is_standing = true
	stepping = lerpf(
		stepping,
		smoothstep(STEPPING_SPEED.x, STEPPING_SPEED.y, speed),
		1.0 - exp(-delta / STEPPING_TIME)
	)
	var wanted: Vector2 = _wanted_blend(speed)
	_blend.follow(Vector3(wanted.x, wanted.y, 0.0), delta, BLEND_TIME)
	_speed = speed
	var natural: float = _mixed(func(gait: Gait) -> float: return gait.speed)
	stride_scale = clampf(sqrt(speed / natural), STRIDE_RANGE.x, STRIDE_RANGE.y)
	phase = fposmod(phase + get_cadence() * delta, 1.0)


## Gait cycles per second: as many as cover the ground, so that the feet do not slide.
func get_cadence() -> float:
	return _speed / (_mixed(func(gait: Gait) -> float: return gait.stride) * stride_scale)


## Where in the blend space (x = right, y = ahead; m/s) the clips are taken from.
func get_blend_position() -> Vector2:
	return Vector2(_blend.value.x, _blend.value.y)


## The way the player goes.
func get_way() -> Way:
	if left_handed and _way in [Way.LEFT, Way.RIGHT]:
		return Way.RIGHT if _way == Way.LEFT else Way.LEFT
	return _way


## Whether the gait has the left or right foot of the player on the ground.
func is_down(is_left: bool) -> bool:
	var foot: int = _clip_foot(is_left)
	return _since_down(foot) < _stance(foot)


## How far, in [0, 1], a foot in the air is on its way to the next step.
func get_swing(is_left: bool) -> float:
	var foot: int = _clip_foot(is_left)
	var stance: float = _stance(foot)
	return clampf((_since_down(foot) - stance) / (1.0 - stance), 0.0, 1.0)


func get_state() -> Array:
	return [_way, phase, stepping, stride_scale, _blend.value, _speed]


func set_state(state: Array) -> void:
	_way = state[0]
	phase = state[1]
	stepping = state[2]
	stride_scale = state[3]
	_blend.set_to(state[4])
	_speed = state[5]


static func yaw_of_way(of: Way) -> float:
	return of * PI / 2.0


## Yaw of `velocity` (x = right, y = ahead).
static func yaw_of(velocity: Vector2) -> float:
	return atan2(-velocity.x, velocity.y)


## Index of a foot of the player in the clips
func _clip_foot(is_left: bool) -> int:
	return 0 if is_left != left_handed else 1


## The way nearest to `yaw`, staying with the current one unless another is clearly nearer.
func _nearest_way(yaw: float) -> Way:
	var nearest: Way = _way
	var least: float = absf(angle_difference(yaw_of_way(_way), yaw)) - WAY_HYSTERESIS
	for candidate: Way in Way.values():
		var off: float = absf(angle_difference(yaw_of_way(candidate), yaw))
		if off < least:
			nearest = candidate
			least = off
	return nearest


func _wanted_blend(speed: float) -> Vector2:
	var gaits: Array = _gaits[_way]
	var changes: Array = _changes[_way]
	var clip_speed: float = gaits[0].speed
	for i in changes.size():
		var share: float = smoothstep(changes[i].x, changes[i].y, speed)
		clip_speed = lerpf(clip_speed, gaits[i + 1].speed, share)
	return Vector2(0.0, clip_speed).rotated(yaw_of_way(_way))


## The two gaits of the current way that play now: the slower one's index, and the share of the
## faster one.
func _playing() -> Vector2:
	var gaits: Array = _gaits[_way]
	var clip_speed: float = get_blend_position().length()
	var i: int = 0
	while i < gaits.size() - 2 and clip_speed > gaits[i + 1].speed:
		i += 1
	return Vector2(
		i, clampf(inverse_lerp(gaits[i].speed, gaits[i + 1].speed, clip_speed), 0.0, 1.0)
	)


## The mean of a `value` of the two gaits mixed now.
func _mixed(value: Callable) -> float:
	var at: Vector2 = _playing()
	var gaits: Array = _gaits[_way]
	return lerpf(value.call(gaits[int(at.x)]), value.call(gaits[int(at.x) + 1]), at.y)


func _down(foot: int) -> float:
	var at: Vector2 = _playing()
	var gaits: Array = _gaits[_way]
	var from: float = gaits[int(at.x)].down[foot]
	var difference: float = wrapf(gaits[int(at.x) + 1].down[foot] - from, -0.5, 0.5)
	return fposmod(from + difference * at.y, 1.0)


func _stance(foot: int) -> float:
	return _mixed(func(gait: Gait) -> float: return gait.stance[foot])


func _since_down(foot: int) -> float:
	return fposmod(phase - _down(foot), 1.0)
