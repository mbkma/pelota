## Where a human player aims a shot or serve within its target area (see HumanController), moved
## the way the device aims (see InputDevice.AimMode):
## - Stick: a flick aims at once where the direction is pushed, and the aim stays there when it
##   springs back. Full deflection in any direction reaches the edge of the target area (diagonals
##   reach the corners).
## - Pointer: the pointer motion moves the aim.
## - Zones: a flick picks one of nine zones (no direction: the middle).
## Directions and the pointer motion are relative to the player (x = right, y = forward).
## The aim turns into a target on the court: in the opponent's court for a rally shot (a neutral
## groundstroke aim goes deep crosscourt, the safest rally ball) or in the service box for a serve.
class_name ShotAim
extends RefCounted

## The aim only follows the direction while it stays above this share of the push's peak, so the aim
## holds while the stick springs back.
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

## Aim ranges (center to line) the pointer motion moves the aim by per unit
const POINTER_GAIN: float = 1.6
## Forward or back held since before a rally shot was chosen means stepping in or back: it only aims
## deep or short once it was eased back below this share of a full direction.
const CARRIED_DEPTH: float = 0.4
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
## Sign of the forward or back direction held since before the shot began that does not aim, 0 if
## none (see begin_flick)
var _carried_depth: float = 0.0
## Longest direction of the current flick
var _flicked: float = 0.0


## Begins a shot aimed by a flick. The `direction` already held aims at once; `steps` tells that
## forward and back moved the player in or back until now, so that they do not aim yet.
func begin_flick(mode: InputDevice.AimMode, direction: Vector2, steps: bool) -> void:
	reset()
	_flicked = 0.0
	_carried_depth = signf(direction.y) if steps else 0.0
	flick(mode, direction, Vector2.ZERO)


## Aims at once where the direction is pushed, and stays there when it springs back; a pointer
## moves the aim.
func flick(mode: InputDevice.AimMode, direction: Vector2, pointer_motion: Vector2) -> void:
	if mode == InputDevice.AimMode.POINTER:
		value = (value + pointer_motion * POINTER_GAIN).clamp(-Vector2.ONE, Vector2.ONE)
		return
	if direction.y * _carried_depth < CARRIED_DEPTH:
		_carried_depth = 0.0
	var length: float = direction.length()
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
	if _carried_depth != 0.0:
		value.y = 0.0


## Back to the middle.
func reset() -> void:
	value = Vector2.ZERO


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
