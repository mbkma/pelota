## How far the player's legs turn away from the net to where it runs, and whether it has turned to
## run backward. The chest turns less, or by the stroke being played (see TorsoModifier).
class_name LegTurn
extends RefCounted

## Why the player moves
enum Purpose { CHASE, RECOVER, STROLL }

## Moving backward faster than BACKWARD_RUN_SPEED (m/s), within about 60 degrees of straight
## back (BACKWARD_RUN_ALIGNMENT: share of the speed pointing backward), the player turns and runs
## as fast as forward; slower than BACKPEDAL_SPEED it backpedals.
const BACKWARD_RUN_SPEED: float = 3.5
const BACKPEDAL_SPEED: float = 2.8
const BACKWARD_RUN_ALIGNMENT: float = 0.5
## The legs turn to where the player runs: not at all up to the first speed (m/s), where it shuffles
## and crosses over facing the net, and fully from the second on. A player with a long way to go
## turns and runs at once (TURN_SPEED); a short way it covers side on (NEAR_TURN_SPEED), and so the
## last steps of a long one. Straight back the turn stops at MAX_TURN (rad), side on, so that the
## player keeps the ball in sight.
const TURN_SPEED: Vector2 = Vector2(2.2, 3.6)
const NEAR_TURN_SPEED: Vector2 = Vector2(3.6, 4.8)
## Ways (m) still to go that are short and long
const TURN_DISTANCE: Vector2 = Vector2(2.2, 4.2)
const BACKWARD_TURN_SPEED: Vector2 = Vector2(2.6, 3.8)
const TURN_SHARE: float = 0.88
const MAX_TURN: float = deg_to_rad(125.0)
## Recovering after a shot, the player pushes off with a crossover step and then shuffles, watching
## the opponent: its legs turn less and only at a higher speed.
const RECOVERY_TURN_SPEED: Vector2 = Vector2(3.0, 4.6)
const MAX_RECOVERY_TURN: float = deg_to_rad(60.0)
## Farthest (rad) the legs turn away from the chest during a stroke: a player running around its
## backhand shuffles rather than turning its back to the shot.
const MAX_STROKE_TWIST: float = deg_to_rad(65.0)
## How much worse it is to twist farther than that than to turn away from where the legs would be
const TWIST_COST: float = 4.0
## Between points the player walks where it goes, turned that way from this speed (m/s) on.
const STROLL_TURN_SPEED: Vector2 = Vector2(0.3, 0.9)

## Whether the player has turned to run backward
var running_backward: bool = false


## Updates `running_backward` for a player moving at `local_velocity` (m/s, relative to the way it
## faces the net).
func update(local_velocity: Vector3, is_stroke_in_progress: bool) -> void:
	var speed: float = Vector2(local_velocity.x, local_velocity.z).length()
	if is_stroke_in_progress:
		running_backward = false
	elif running_backward:
		running_backward = speed > BACKPEDAL_SPEED and local_velocity.z > 0.0
	else:
		running_backward = (
			speed > BACKWARD_RUN_SPEED and local_velocity.z > BACKWARD_RUN_ALIGNMENT * speed
		)


## Yaw (rad) the legs of `model` turn to, relative to the player's facing: toward where the player
## runs, the faster the more; shuffling and backpedaling it faces the net. `distance` (m) is how far
## it still has to go.
func compute_yaw(local_velocity: Vector3, purpose: Purpose, model: Model, distance: float) -> float:
	var speed: float = Vector2(local_velocity.x, local_velocity.z).length()
	if speed < 0.01:
		return 0.0
	# The body faces -z at yaw 0.
	var direction: float = atan2(-local_velocity.x, -local_velocity.z)
	if purpose == Purpose.STROLL:
		# Straight back it goes on turning the way it does.
		direction = model.body_yaw + angle_difference(model.body_yaw, direction)
		return direction * smoothstep(STROLL_TURN_SPEED.x, STROLL_TURN_SPEED.y, speed)
	var backward: float = clampf(local_velocity.z / speed, 0.0, 1.0)
	var way: float = smoothstep(TURN_DISTANCE.x, TURN_DISTANCE.y, distance)
	var turn_speed: Vector2 = NEAR_TURN_SPEED.lerp(TURN_SPEED, way)
	turn_speed = turn_speed.lerp(BACKWARD_TURN_SPEED, backward)
	var turn: float = clampf(direction * TURN_SHARE, -MAX_TURN, MAX_TURN)
	if purpose == Purpose.RECOVER:
		turn_speed = RECOVERY_TURN_SPEED
		turn = clampf(turn, -MAX_RECOVERY_TURN, MAX_RECOVERY_TURN)
	turn *= smoothstep(turn_speed.x, turn_speed.y, speed)
	return _aligned(_limit_twist(turn, model), direction, model)


## `turn` changed so that running in `direction` is one of the gaits: ahead, back or to a side, the
## one that takes the least turning. Recovering diagonally the player turns a little and shuffles.
## During a stroke a gait that twists the legs too far from the chest gives way to another one.
func _aligned(turn: float, direction: float, model: Model) -> float:
	var gait_clock: GaitClock = model.animator.gait_clock
	var chest_yaw: float = model.get_stroke_chest_yaw()
	var stroke_share: float = model.animator.get_stroke_share()
	var aligned: float = turn
	var least: float = INF
	for way: GaitClock.Way in GaitClock.Way.values():
		var off: float = angle_difference(turn, direction - GaitClock.yaw_of_way(way))
		var twist: float = absf(turn + off - chest_yaw) - MAX_STROKE_TWIST
		var cost: float = absf(off) + TWIST_COST * maxf(twist, 0.0) * stroke_share
		if way == gait_clock.get_way():
			cost -= GaitClock.WAY_HYSTERESIS
		if cost < least:
			least = cost
			aligned = turn + off
	return aligned


## `turn` limited to MAX_STROKE_TWIST from the chest while a stroke is played.
func _limit_twist(turn: float, model: Model) -> float:
	var stroke_share: float = model.animator.get_stroke_share()
	if stroke_share <= 0.0:
		return turn
	var chest_yaw: float = model.get_stroke_chest_yaw()
	var twisted: float = clampf(turn, chest_yaw - MAX_STROKE_TWIST, chest_yaw + MAX_STROKE_TWIST)
	# Only turns less, never the other way.
	twisted = clampf(twisted, minf(turn, 0.0), maxf(turn, 0.0))
	return lerpf(turn, twisted, stroke_share)
