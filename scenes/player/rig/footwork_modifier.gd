## Footwork of the player on top of the played animation. While the player moves in a gait, the gait
## clock says which foot is on the ground (see GaitClock): that foot stays where it came down, and
## the other one swings to its next step. The steps are fitted to how the player really moves: as
## long as its speed needs and in the direction it goes, though the clip steps straight ahead or to
## the side. Otherwise (standing, in a stroke's stance) it works out from the pose itself which foot
## stands: keeps a foot where it is planted instead
## of letting it slide over the court, takes small steps of its own when the body moves away from
## its feet (e.g. drifting in a stroke's stance), lunges for a ball out of the swing's reach,
## slides on the front foot braking hard in a stroke, keeps the feet above the ground, lowers the
## body into an athletic stance and shifts its weight into every start, stop and turn. Each foot is
## planted (stays where it is), swings (follows the animation, running out the distance it was
## planted off it) or steps (moves itself to where the animation has it). The bones between a joint
## and the next (the twist bones) move along with the joint, which the engine's TwoBoneIK3D could
## do as well, but it cannot keep the foot's rotation.
class_name FootworkModifier
extends SkeletonModifier3D

## Emitted when a foot comes down `at` a point of the court, with how fast the player moves (m/s)
## and speeds up, brakes or turns (m/s²)
signal foot_landed(at: Vector3, speed: float, acceleration: float)
## Emitted when a planted foot starts to slide
signal foot_slid(at: Vector3)

enum FootState { SWINGING, PLANTED, STEPPING }

const HIPS_BONE: StringName = &"Hips"
const GRAVITY: float = 9.8
## Slower than this (m/s) the player does not walk: only lifted feet swing.
const WALKING_SPEED: float = 0.5
## Seconds over which the middle of a foot's steps is worked out
const MIDDLE_TIME: float = 0.5

@export var model: Model
@export_group("Planting")
## A foot at most this high above where it stands touches the ground; higher than lift_height the
## animation has lifted it.
@export_range(0.0, 0.1, 0.005, "suffix:m") var plant_height: float = 0.02
@export_range(0.0, 0.2, 0.005, "suffix:m") var lift_height: float = 0.045
## A foot the animation moves over the ground faster than this share of the player's speed swings to
## its next step, however low it passes.
@export_range(0.1, 2.0, 0.05) var swing_speed_share: float = 0.45
## Seconds in which a lifted foot gets back to the animation
@export_range(0.01, 0.3, 0.01, "suffix:s") var release_time: float = 0.07
@export_group("Gait")
## From this share of the gait in the legs on, the gait clock says which foot is on the ground.
@export_range(0.0, 1.0, 0.05) var gait_share: float = 0.5
## Farthest a foot on the ground stays behind the animation: beyond it, it slides along
@export_range(0.05, 0.6, 0.01, "suffix:m") var gait_tolerance: float = 0.3
## Share of a swing in which the foot gets from where it stood back to the animation
@export_range(0.1, 1.0, 0.05) var gait_release: float = 0.8
## Least height a foot reaches in the middle of its swing: a shuffle barely clears the ground
@export_range(0.0, 0.2, 0.005, "suffix:m") var gait_lift: float = 0.05
## Farthest the steps turn from the clip's direction to where the player goes
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var max_step_turn: float = deg_to_rad(50.0)
@export_group("Steps")
## A planted foot steps once the animation has it farther away than this, standing and moving.
@export_range(0.02, 0.5, 0.01, "suffix:m") var standing_tolerance: float = 0.09
@export_range(0.02, 0.6, 0.01, "suffix:m") var moving_tolerance: float = 0.28
@export_range(0.05, 0.5, 0.01, "suffix:s") var step_time: float = 0.17
@export_range(0.0, 0.2, 0.005, "suffix:m") var step_lift: float = 0.05
## A foot this far off steps even while the other one does.
@export_range(0.1, 1.0, 0.01, "suffix:m") var urgent_tolerance: float = 0.42
@export_group("Body")
## How far the hips sink below the ready stance and the gaits, and braking hard on top
@export_range(0.0, 0.2, 0.005, "suffix:m") var crouch: float = 0.01
@export_range(0.0, 0.2, 0.005, "suffix:m") var braking_crouch: float = 0.05
## Largest shift of the hips into an acceleration
@export_range(0.0, 0.3, 0.005, "suffix:m") var weight_shift: float = 0.09
## Seconds the weight takes to follow
@export_range(0.01, 0.5, 0.01, "suffix:s") var weight_shift_time: float = 0.12

@export_group("Lunge")
## Share of the reach for a ball (see Model.get_reach) the hips go along sideways, and down
@export_range(0.0, 1.0, 0.05) var lunge_share: float = 0.5
@export_range(0.0, 1.0, 0.05) var dig_share: float = 0.6
## How much farther out the foot on the ball's side steps, and the hips sink, for each meter of
## reach
@export_range(0.0, 2.0, 0.05) var lunge_step: float = 0.9
@export_range(0.0, 1.0, 0.05) var lunge_sink: float = 0.22
## How far the legs straighten and lift the hips for a groundstroke at the height of the highest
## clip, and for each meter the racket reaches up beyond it
@export_range(0.0, 0.3, 0.01, "suffix:m") var rise: float = 0.1
@export_range(0.0, 1.0, 0.05) var rise_share: float = 0.4
## Longest a leg gets by it (share of its length): the knee stays a little bent
@export_range(0.8, 1.0, 0.005) var straight_leg: float = 0.98
@export_group("Slide")
## Share of its speed the foot of a player moves with that slides, braking for a stroke; when it
## does depends on the court (see CourtSurface.slide_speed)
@export_range(0.0, 1.0, 0.05) var slide_share: float = 0.8

var _legs: Array[Leg] = []
var _previous_position: Vector3 = Vector3.INF
## Smoothed acceleration (m/s², horizontal) and how far the hips sink (m)
var _acceleration: Vector3 = Vector3.ZERO
var _sink: float = 0.0
## How far (m) the hips go along with a reach for the ball
var _lunge_shift: Vector3 = Vector3.ZERO
## Whether the gait clock says which foot is on the ground
var _in_gait: bool = false


## A leg and what its foot does. Positions are those of the toes, in the world.
class Leg:
	var upper: int
	var lower: int
	var foot: int
	var toes: int
	var is_left: bool
	## Middle (m, relative to the skeleton) of the foot's steps, which they are fitted around
	var middle: Vector3 = Vector3.ZERO
	## `offset` as the foot left the ground
	var release_offset: Vector3 = Vector3.ZERO
	## Heights (m) of the ankle and the toes standing flat
	var foot_height: float
	var toes_height: float
	var state: FootState = FootState.SWINGING
	var is_sliding: bool = false
	## Where the foot is, where the animation has it, and by how much it is off it when swinging
	var position: Vector3
	var animated: Vector3
	var offset: Vector3
	## Start and progress (0 to 1) of a step
	var step_start: Vector3
	var step_progress: float
	## The animated foot, relative to the skeleton, and its height above standing flat (m)
	var foot_pose: Transform3D
	var toes_from_foot: Vector3
	## The tip of the shoe on the ground, relative to the foot
	var shoe_tip: Vector3
	var height: float
	## How fast (m/s) the animation moves the foot over the ground
	var speed: float = 0.0
	## Whether the foot is on its way to the next step
	var swings: bool = false

	func _init(skeleton: Skeleton3D, side: String) -> void:
		is_left = side == "Left"
		upper = skeleton.find_bone(side + "UpperLeg")
		lower = skeleton.find_bone(side + "LowerLeg")
		foot = skeleton.find_bone(side + "Foot")
		toes = skeleton.find_bone(side + "Toes")
		foot_height = skeleton.get_bone_global_rest(foot).origin.y
		var toes_rest: Transform3D = skeleton.get_bone_global_rest(toes)
		toes_height = toes_rest.origin.y
		var front: Vector3 = toes_rest * (Model.SHOE_FRONT * 2.0)
		shoe_tip = skeleton.get_bone_global_rest(foot).affine_inverse() * front


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if _legs.is_empty():
		_legs = [Leg.new(skeleton, "Left"), Leg.new(skeleton, "Right")]
	if delta <= 0.0:
		_solve(skeleton)
		return
	var position: Vector3 = model.get_seen_transform().origin
	var teleported: bool = (
		_previous_position == Vector3.INF or position.distance_to(_previous_position) > 0.5
	)
	_previous_position = position
	var in_gait: bool = model.animator.gait_share > gait_share
	for leg in _legs:
		_read_animation(skeleton, leg, delta)
		if in_gait and not _in_gait and leg.state == FootState.SWINGING:
			leg.release_offset = leg.offset
	_in_gait = in_gait
	if teleported:
		_start_anew()
	_update_weight(delta)
	_lunge(skeleton)
	for i in _legs.size():
		_update_foot(_legs[i], _legs[1 - i], delta)
	_solve(skeleton)


func _start_anew() -> void:
	_acceleration = Vector3.ZERO
	for leg in _legs:
		leg.state = FootState.SWINGING
		leg.offset = Vector3.ZERO
		leg.release_offset = Vector3.ZERO
		leg.position = leg.animated


func _read_animation(skeleton: Skeleton3D, leg: Leg, delta: float) -> void:
	leg.foot_pose = skeleton.get_bone_global_pose(leg.foot)
	var toes: Vector3 = skeleton.get_bone_global_pose(leg.toes).origin
	leg.toes_from_foot = toes - leg.foot_pose.origin
	leg.height = minf(toes.y - leg.toes_height, leg.foot_pose.origin.y - leg.foot_height)
	# A foot the animation has below the ground stands on it.
	toes.y -= minf(leg.height, 0.0)
	toes = _fitted_step(skeleton, leg, toes, delta)
	var animated: Vector3 = model.get_seen_transform() * toes
	leg.speed = Vector2(animated.x - leg.animated.x, animated.z - leg.animated.z).length() / delta
	leg.animated = animated
	var speed: float = model.velocity.length()
	leg.swings = (
		leg.height > lift_height
		or (speed > WALKING_SPEED and leg.speed > speed * swing_speed_share)
	)


## Where the gait's step has the `toes` once it is as long as the player's speed needs and goes
## where the player goes. Only the way of the foot along the clip's direction changes, around its
## middle.
func _fitted_step(skeleton: Skeleton3D, leg: Leg, toes: Vector3, delta: float) -> Vector3:
	var share: float = model.animator.gait_share
	if share < 0.01:
		leg.middle = toes
		return toes
	var cycle: float = 1.0 - exp(-delta / MIDDLE_TIME)
	leg.middle = leg.middle.lerp(toes, cycle)
	var velocity: Vector3 = skeleton.global_basis.inverse() * model.velocity
	velocity.y = 0.0
	var ahead: Vector3 = Vector3.BACK.rotated(
		Vector3.UP, GaitClock.yaw_of_way(model.animator.gait_clock.get_way())
	)
	var turn: float = clampf(
		ahead.signed_angle_to(velocity, Vector3.UP), -max_step_turn, max_step_turn
	)
	var along: float = (toes - leg.middle).dot(ahead)
	var fitted: Vector3 = ahead.rotated(Vector3.UP, turn) * model.animator.gait_clock.stride_scale
	return toes + (fitted - ahead) * along * share


func _update_weight(delta: float) -> void:
	var velocity: Vector3 = model.velocity
	var follow: float = 1.0 - exp(-delta / weight_shift_time)
	_acceleration = _acceleration.lerp(model.acceleration.limit_length(GRAVITY), follow)
	var moving: float = smoothstep(0.5, 2.0, velocity.length())
	var athletic: float = maxf(moving, model.animator.get_ready_share())
	var braking: float = clampf(-_acceleration.dot(velocity.normalized()) / GRAVITY, 0.0, 1.0)
	# A stroke brings its own stance.
	var sink: float = crouch * athletic + braking_crouch * braking
	sink *= 1.0 - model.animator.get_stroke_share() * (1.0 - model.animator.get_running_share())
	_sink = lerpf(_sink, sink, 1.0 - exp(-delta / 0.1))


## Takes the hips along with a reach for the ball and sets the foot on its side out for it.
func _lunge(skeleton: Skeleton3D) -> void:
	var reach: Vector3 = model.get_reach()
	var sideways := Vector3(reach.x, 0.0, reach.z)
	_lunge_shift = sideways * lunge_share + Vector3.DOWN * maxf(-reach.y, 0.0) * dig_share
	_lunge_shift += Vector3.DOWN * sideways.length() * lunge_sink
	if sideways.length() < 0.02:
		return
	var direction: Vector3 = sideways.normalized()
	var hips: Vector3 = (
		model.get_seen_transform()
		* skeleton.get_bone_global_pose(skeleton.find_bone(HIPS_BONE)).origin
	)
	var near: Leg = _legs[0]
	if (_legs[1].animated - hips).dot(direction) > (near.animated - hips).dot(direction):
		near = _legs[1]
	near.animated += sideways * lunge_step


## Whether the foot of `leg` slides over the court: the front one of a player braking in a stroke.
func _is_sliding(leg: Leg, other: Leg) -> bool:
	var from_contact: float = model.animator.get_seconds_from_contact()
	var surface: CourtSurface = CourtSurface.current
	if from_contact < surface.slide_times.x or from_contact > surface.slide_times.y:
		return false
	var velocity: Vector3 = model.velocity
	return (
		velocity.length() > surface.slide_speed
		and _acceleration.dot(velocity) < 0.0
		and (leg.position - other.position).dot(velocity) > 0.0
	)


func _update_foot(leg: Leg, other: Leg, delta: float) -> void:
	if _in_gait:
		_step_in_gait(leg, other, delta)
	else:
		_step_freely(leg, other, delta)


## Keeps a foot the gait has on the ground where it came down, and lets it swing otherwise.
func _step_in_gait(leg: Leg, other: Leg, delta: float) -> void:
	if not model.animator.gait_clock.is_down(leg.is_left):
		if leg.state != FootState.SWINGING:
			_release(leg)
		var swing: float = model.animator.gait_clock.get_swing(leg.is_left)
		leg.offset = leg.release_offset * (1.0 - smoothstep(0.0, 1.0, swing / gait_release))
		leg.position = leg.animated + leg.offset
		leg.position.y += maxf(gait_lift * sin(PI * swing) - maxf(leg.height, 0.0), 0.0)
		return
	if leg.state != FootState.PLANTED:
		_plant(leg)
	var was_sliding: bool = leg.is_sliding
	leg.is_sliding = _is_sliding(leg, other)
	if leg.is_sliding:
		leg.position += model.velocity * slide_share * delta
		if not was_sliding:
			foot_slid.emit(leg.position)
	var off: Vector3 = leg.position - leg.animated
	off.y = 0.0
	leg.position = leg.animated + off.limit_length(gait_tolerance)


func _step_freely(leg: Leg, other: Leg, delta: float) -> void:
	var speed: float = model.velocity.length()
	match leg.state:
		FootState.SWINGING:
			leg.offset *= exp(-delta / release_time)
			leg.position = leg.animated + leg.offset
			if leg.height < plant_height and not leg.swings:
				_plant(leg)
		FootState.PLANTED:
			var was_sliding: bool = leg.is_sliding
			leg.is_sliding = _is_sliding(leg, other)
			if leg.is_sliding:
				leg.position += model.velocity * slide_share * delta
				if not was_sliding:
					foot_slid.emit(leg.position)
			var off: Vector3 = leg.animated - leg.position
			leg.position.y = leg.animated.y
			off.y = 0.0
			var tolerance: float = lerpf(
				standing_tolerance, moving_tolerance, clampf(speed / 1.5, 0.0, 1.0)
			)
			if leg.swings:
				_release(leg)
			elif (
				off.length() > urgent_tolerance
				or (off.length() > tolerance and other.state != FootState.STEPPING)
			):
				leg.state = FootState.STEPPING
				leg.step_start = leg.position
				leg.step_progress = 0.0
		FootState.STEPPING:
			if leg.swings:
				_release(leg)
				return
			leg.step_progress = minf(leg.step_progress + delta / step_time, 1.0)
			# The step lands a little ahead, where the body will be over the foot.
			var target: Vector3 = (
				leg.animated + model.velocity * (1.0 - leg.step_progress * 0.6) * step_time
			)
			leg.position = leg.step_start.lerp(target, smoothstep(0.0, 1.0, leg.step_progress))
			leg.position.y = leg.animated.y + step_lift * sin(PI * leg.step_progress)
			if leg.step_progress >= 1.0:
				_plant(leg)


func _plant(leg: Leg) -> void:
	leg.state = FootState.PLANTED
	foot_landed.emit(leg.position, model.velocity.length(), _acceleration.length())


func _release(leg: Leg) -> void:
	leg.state = FootState.SWINGING
	leg.offset = leg.position - leg.animated
	leg.release_offset = leg.offset


## Moves the hips and puts the feet where they are.
func _solve(skeleton: Skeleton3D) -> void:
	var to_skeleton: Transform3D = model.get_seen_transform().affine_inverse()
	var hips: int = skeleton.find_bone(HIPS_BONE)
	var hips_pose: Transform3D = skeleton.get_bone_global_pose(hips)
	var shift: Vector3 = _acceleration / GRAVITY * weight_shift
	shift *= 1.0 - model.animator.get_stroke_share() * 0.6
	hips_pose.origin += to_skeleton.basis * (shift + _lunge_shift) + Vector3.DOWN * _sink
	skeleton.set_bone_global_pose(hips, hips_pose)
	var lift: Vector3 = Vector3.UP * _lift(skeleton, to_skeleton)
	hips_pose.origin += lift
	skeleton.set_bone_global_pose(hips, hips_pose)
	model.lunge_shift = _lunge_shift + lift
	for leg in _legs:
		var ankle: Vector3 = to_skeleton * leg.position - leg.toes_from_foot
		_reach(skeleton, leg, ankle)


## How far (m) the legs lift the hips for a high ball: until one of them is straight.
func _lift(skeleton: Skeleton3D, to_skeleton: Transform3D) -> float:
	var lift: float = rise * model.animator.rise + rise_share * maxf(model.get_reach().y, 0.0)
	if lift <= 0.0:
		return 0.0
	for leg in _legs:
		var hip: Vector3 = skeleton.get_bone_global_pose(leg.upper).origin
		var knee: Vector3 = skeleton.get_bone_global_pose(leg.lower).origin
		var foot: Vector3 = skeleton.get_bone_global_pose(leg.foot).origin
		var length: float = (hip.distance_to(knee) + knee.distance_to(foot)) * straight_leg
		var from_ankle: Vector3 = hip - to_skeleton * leg.position + leg.toes_from_foot
		var sideways: float = Vector2(from_ankle.x, from_ankle.z).length()
		var highest: float = sqrt(maxf(length ** 2 - sideways ** 2, 0.0))
		lift = clampf(highest - from_ankle.y, 0.0, lift)
	return lift


## Bends the leg so that its ankle is at `ankle`, the knee pointing the way it does in the
## animation, and keeps the foot's rotation but for the shoe's tip (see _on_ground).
func _reach(skeleton: Skeleton3D, leg: Leg, ankle: Vector3) -> void:
	var hip_pose: Transform3D = skeleton.get_bone_global_pose(leg.upper)
	var hip: Vector3 = hip_pose.origin
	var knee: Vector3 = skeleton.get_bone_global_pose(leg.lower).origin
	var foot: Vector3 = skeleton.get_bone_global_pose(leg.foot).origin
	var thigh: float = hip.distance_to(knee)
	var shin: float = knee.distance_to(foot)
	var to_ankle: Vector3 = ankle - hip
	var distance: float = clampf(
		to_ankle.length(), absf(thigh - shin) + 0.05, (thigh + shin) * 0.997
	)
	var direction: Vector3 = to_ankle.normalized()
	var old_direction: Vector3 = (foot - hip).normalized()
	var bend: Vector3 = (knee - hip) - old_direction * (knee - hip).dot(old_direction)
	bend = Quaternion(old_direction, direction) * bend
	if bend.length_squared() < 0.0001:
		bend = leg.toes_from_foot
	bend = (bend - direction * bend.dot(direction)).normalized()
	var along: float = (thigh * thigh + distance * distance - shin * shin) / (2.0 * distance)
	var out: float = sqrt(maxf(thigh * thigh - along * along, 0.0))
	var new_knee: Vector3 = hip + direction * along + bend * out

	var turn := Quaternion((knee - hip).normalized(), (new_knee - hip).normalized())
	hip_pose.basis = Basis(turn) * hip_pose.basis
	skeleton.set_bone_global_pose(leg.upper, hip_pose)
	var knee_pose: Transform3D = skeleton.get_bone_global_pose(leg.lower)
	foot = skeleton.get_bone_global_pose(leg.foot).origin
	turn = Quaternion(
		(foot - knee_pose.origin).normalized(),
		(hip + direction * distance - knee_pose.origin).normalized()
	)
	knee_pose.basis = Basis(turn) * knee_pose.basis
	skeleton.set_bone_global_pose(leg.lower, knee_pose)
	var foot_pose: Transform3D = skeleton.get_bone_global_pose(leg.foot)
	foot_pose.basis = _on_ground(leg, foot_pose.origin.y) * leg.foot_pose.basis
	skeleton.set_bone_global_pose(leg.foot, foot_pose)


## Turn of the foot of `leg` about its ankle, `height` above the ground, that lifts the tip of the
## shoe out of the ground: with the heel up a stiff shoe stands on its tip.
func _on_ground(leg: Leg, height: float) -> Basis:
	var tip: Vector3 = leg.foot_pose.basis * leg.shoe_tip
	if height + tip.y >= 0.0:
		return Basis.IDENTITY
	var length: float = tip.length()
	var down: float = clampf(height, 0.0, length)
	var ahead: Vector3 = Vector3(tip.x, 0.0, tip.z).normalized() * sqrt(length ** 2 - down ** 2)
	return Basis(Quaternion(tip / length, (ahead + Vector3.DOWN * down).normalized()))
