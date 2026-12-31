## Where a human player aims a shot or serve within its target area (see HumanController), moved
## the way the device aims (see InputDevice.AimMode):
## - Stick: the direction sets an aim goal per axis that is kept while the direction eases back
##   toward neutral; the aim moves toward that goal at SPEED. Full deflection in any direction
##   reaches the edge of the target area (diagonals reach the corners).
## - Pointer: the pointer motion moves the aim.
## - Zones: the direction held picks one of nine zones (no direction: the middle).
## Directions and the pointer motion are relative to the player (x = right, y = forward).
## The aim turns into a target on the court: in the opponent's court for a rally shot (a neutral
## groundstroke aim goes deep crosscourt, the safest rally ball) or in the service box for a serve.
class_name ShotAim
extends RefCounted

## How fast the aim moves toward its goal, in aim ranges (center to line) per second.
const SPEED: float = 1.4
## Direction axis values below this count as neutral.
const NEUTRAL: float = 0.05
## An aim axis only follows the direction while it stays above this share of the push's peak,
## so the aim holds while the stick springs back.
const RELEASE_RATIO: float = 0.9
## Share of a full direction from which an axis counts toward a zone: a diagonal picks a corner.
const ZONE_THRESHOLD: float = 0.38
## Targets stay this far inside the lines (m).
const LINE_MARGIN: float = 0.5
## Depth range (m from the net) of drop shot targets.
const DROP_SHOT_DEPTH: Vector2 = Vector2(1.5, 4.0)
## Shortest serve target, as a share of the depth of the service box: a serve has to be the slower,
## to clear the net, the shorter it lands.
const SERVE_DEPTH_MIN: float = 0.68
## Neutral aim of a groundstroke: this share of the half width crosscourt (for a player on the
## sideline, less from nearer the middle) and this far toward the deep end of the depth range
## (in aim units).
const NEUTRAL_CROSSCOURT: float = 0.45
const NEUTRAL_DEPTH: float = 0.3

## Pointer motion counts this much more for a shot aimed by a flick (see flick).
const FLICK_GAIN: float = 1.6
## The direction held as a shot begins only aims once it was eased back below this length or turned
## by this many degrees: until then it still means where the player was running.
const CARRIED_LENGTH: float = 0.4
const CARRIED_DEGREES: float = 50.0
## Shortest direction that aims a flicked shot
const FLICK_LENGTH: float = 0.45

## Distance (m) targets of groundstrokes stay inside the lines, and the depth of their neutral aim
## (see NEUTRAL_DEPTH)
var line_margin: float = LINE_MARGIN
var neutral_depth: float = NEUTRAL_DEPTH
## Distance (m) they stay farther inside the baseline than inside the sidelines
var depth_margin: float = 0.0
## Aim within the target area: x = left/right, y = short/deep, each in [-1, 1].
var value: Vector2 = Vector2.ZERO
## Where the aim is moving to, set by the direction (stick).
var _goal: Vector2 = Vector2.ZERO
## Peak deflection per axis of the current push of the direction (stick).
var _peak: Vector2 = Vector2.ZERO
## Direction held since before the shot began (see begin_flick)
var _carried: Vector2 = Vector2.ZERO
## Longest direction of the current flick
var _flicked: float = 0.0


func update(
	mode: InputDevice.AimMode, direction: Vector2, pointer_motion: Vector2, delta: float
) -> void:
	match mode:
		InputDevice.AimMode.STICK:
			_follow_stick(direction, delta)
		InputDevice.AimMode.POINTER:
			value = (value + pointer_motion).clamp(-Vector2.ONE, Vector2.ONE)
		InputDevice.AimMode.ZONES:
			value = Vector2(_zone_axis(direction.x), _zone_axis(direction.y))


## Begins a shot aimed by a flick, with `direction` held.
func begin_flick(direction: Vector2) -> void:
	reset()
	_carried = direction
	_flicked = 0.0


## Aims at once where the direction is pushed after the shot began, and stays there when it springs
## back; a pointer moves the aim.
func flick(mode: InputDevice.AimMode, direction: Vector2, pointer_motion: Vector2) -> void:
	if mode == InputDevice.AimMode.POINTER:
		value = (value + pointer_motion * FLICK_GAIN).clamp(-Vector2.ONE, Vector2.ONE)
		return
	var length: float = direction.length()
	if _carried != Vector2.ZERO:
		var turned: float = absf(rad_to_deg(_carried.angle_to(direction)))
		if length >= CARRIED_LENGTH and turned < CARRIED_DEGREES:
			return
		_carried = Vector2.ZERO
	if length < FLICK_LENGTH:
		_flicked = 0.0
		return
	if length < _flicked * RELEASE_RATIO:
		return
	_flicked = maxf(_flicked, length)
	if mode == InputDevice.AimMode.ZONES:
		value = Vector2(_zone_axis(direction.x), _zone_axis(direction.y))
	else:
		value = direction / maxf(absf(direction.x), absf(direction.y)) * length


## Back to the middle.
func reset() -> void:
	value = Vector2.ZERO
	_goal = Vector2.ZERO
	_peak = Vector2.ZERO


## Rally target in the opponent's court of `player`: aim x picks the side, aim y the depth. A
## neutral aim goes deep crosscourt for a groundstroke. A drop shot aims short; a volley (met at
## `contact_height`, m) aims shorter, and its neutral aim goes toward the open court away from
## the opponent.
func rally_target(player: Player, is_drop: bool, is_volley: bool, contact_height: float) -> Vector3:
	var depth_min: float = GameConstants.SERVICE_LINE
	var depth_max: float = GameConstants.COURT_LENGTH_HALF - line_margin
	var side_margin: float = LINE_MARGIN
	var aim: Vector2 = value
	if is_drop:
		depth_min = DROP_SHOT_DEPTH.x
		depth_max = DROP_SHOT_DEPTH.y
	elif is_volley:
		# A high ball can be angled off short, a low one only goes deep.
		depth_min = lerpf(
			GameConstants.VOLLEY_DEPTH_LOW_BALL,
			GameConstants.VOLLEY_DEPTH_MIN,
			ContactQuality.volley_put_away_share(contact_height)
		)
		depth_max = GameConstants.VOLLEY_DEPTH_MAX
		aim.x = _toward_neutral(aim.x, _open_court_neutral(player))
	else:
		aim.x = _toward_neutral(aim.x, _crosscourt_neutral(player))
		aim.y = _toward_neutral(aim.y, neutral_depth)
		side_margin = line_margin
		depth_max -= depth_margin

	var lateral: float = aim.x * (GameConstants.COURT_WIDTH_HALF - side_margin)
	var depth: float = lerpf(depth_min, depth_max, (aim.y + 1.0) * 0.5)
	return _opponent_court_point(player, lateral, depth)


## Target of a lob in the opponent's court of `player`: deep, a neutral aim a little crosscourt.
func lob_target(player: Player) -> Vector3:
	var side: float = _toward_neutral(value.x, _crosscourt_neutral(player))
	var depth: float = _toward_neutral(value.y, NEUTRAL_DEPTH)
	return _opponent_court_point(
		player,
		side * (GameConstants.COURT_WIDTH_HALF - LINE_MARGIN * 2.0),
		lerpf(GameConstants.LOB_DEPTH.x, GameConstants.LOB_DEPTH.y, (depth + 1.0) * 0.5)
	)


## Serve target of `player` in the diagonal service box, serving from the half of the baseline on
## the side `serve_side` (sign of x): aim x picks the side, aim y the depth.
func serve_target(player: Player, serve_side: float) -> Vector3:
	var right_x: float = signf(player.global_basis.x.x)
	var box_sign: float = -serve_side * right_x
	var inner: float = box_sign * LINE_MARGIN
	var outer: float = box_sign * (GameConstants.COURT_WIDTH_HALF - LINE_MARGIN)
	var lateral: float = lerpf(minf(inner, outer), maxf(inner, outer), (value.x + 1.0) * 0.5)
	var depth: float = lerpf(
		GameConstants.SERVICE_LINE * SERVE_DEPTH_MIN,
		GameConstants.SERVICE_LINE - LINE_MARGIN,
		(value.y + 1.0) * 0.5
	)
	return _opponent_court_point(player, lateral, depth)


## Turns a vector on the screen (x = right, y = up) into one relative to `player` (x = right,
## y = forward) by the facing on the ground of `view_camera` (null: the viewport's camera). Seen
## through the player's own eyes they are the same, wherever these look.
static func screen_to_player(
	player: Player, view_camera: Camera3D, screen_vector: Vector2
) -> Vector2:
	var camera: Camera3D = view_camera if view_camera else player.get_viewport().get_camera_3d()
	if camera is PlayerEyes:
		return screen_vector
	# The camera's right axis stays horizontal (no camera rolls); "up the screen" is the ground
	# direction perpendicular to it, also for cameras looking straight down.
	var screen_right := Vector3(camera.global_basis.x.x, 0.0, camera.global_basis.x.z)
	screen_right = screen_right.normalized()
	var screen_up: Vector3 = Vector3.UP.cross(screen_right)
	var world: Vector3 = screen_right * screen_vector.x + screen_up * screen_vector.y
	return Vector2(world.dot(player.global_basis.x), world.dot(-player.global_basis.z))


## Neutral aim x of a volley: toward the open court side, away from the opponent.
static func _open_court_neutral(player: Player) -> float:
	var right_x: float = signf(player.global_basis.x.x)
	var open_side: float = -signf(player.session.get_opponent_position(player).x) * right_x
	return open_side * GameConstants.VOLLEY_OPEN_COURT_AIM


## Neutral aim x of a groundstroke: crosscourt, away from the side the player stands on.
static func _crosscourt_neutral(player: Player) -> float:
	var right_x: float = signf(player.global_basis.x.x)
	var own_side: float = clampf(
		player.global_position.x * right_x / GameConstants.COURT_WIDTH_HALF, -1.0, 1.0
	)
	return -own_side * NEUTRAL_CROSSCOURT


## Remaps an aim axis in [-1, 1] so that neutral points to `neutral` while full deflection still
## reaches both ends.
static func _toward_neutral(axis: float, neutral: float) -> float:
	if axis < 0.0:
		return lerpf(neutral, -1.0, -axis)
	return lerpf(neutral, 1.0, axis)


## World point on the opponent's half of `player`: `lateral` along its right, `depth` from the
## net.
static func _opponent_court_point(player: Player, lateral: float, depth: float) -> Vector3:
	var right_x: float = signf(player.global_basis.x.x)
	var opponent_side: float = -signf(player.global_position.z)
	return Vector3(lateral * right_x, 0.0, depth * opponent_side)


## Zone (-1, 0 or 1) a direction axis picks.
static func _zone_axis(axis_value: float) -> float:
	return signf(axis_value) if absf(axis_value) >= ZONE_THRESHOLD else 0.0


func _follow_stick(direction: Vector2, delta: float) -> void:
	var largest_axis: float = maxf(absf(direction.x), absf(direction.y))
	if largest_axis == 0.0:
		_peak = Vector2.ZERO
	else:
		var square: Vector2 = direction / largest_axis * direction.length()
		_follow_stick_axis(Vector2.AXIS_X, square.x)
		_follow_stick_axis(Vector2.AXIS_Y, square.y)
	value = value.move_toward(_goal, SPEED * delta)


func _follow_stick_axis(axis: int, axis_value: float) -> void:
	var magnitude: float = absf(axis_value)
	if magnitude < NEUTRAL:
		_peak[axis] = 0.0
		return
	if signf(axis_value) != signf(_goal[axis]):
		# Pushing to the other side starts a new push.
		_peak[axis] = 0.0
	if magnitude >= _peak[axis] * RELEASE_RATIO:
		_peak[axis] = maxf(_peak[axis], magnitude)
		_goal[axis] = axis_value
