## Torso and head of the player on top of the played animation. The legs run wherever the player
## runs, but a stroke is played toward the net: the chest is turned the way the stroke's clip has
## it, seen from the court rather than from the hips, so a stroke prepared or finished on the run
## looks like the captured one whatever the legs do. Without a stroke the chest stays half turned to
## the net while the legs run sideways, leans into starts and stops, and the head follows the ball.
class_name TorsoModifier
extends SkeletonModifier3D

const GRAVITY: float = 9.8

@export var model: Model
## Bones between the hips and the chest, which share its turn
@export var spine_bones: Array[StringName] = [&"Spine", &"LowerChest", &"Chest", &"spine02"]
@export var chest_bone: StringName = &"UpperChest"
@export var neck_bones: Array[StringName] = [&"Neck", &"neck02", &"neck03", &"Head"]
@export_group("Running")
## Share of the legs' turn away from the net the chest turns back, at most by max_counter_turn
@export_range(0.0, 1.0, 0.05) var counter_turn: float = 0.4
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var max_counter_turn: float = deg_to_rad(35.0)
## Largest lean into an acceleration
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var max_lean: float = deg_to_rad(10.0)
@export_range(0.01, 0.5, 0.01, "suffix:s") var lean_time: float = 0.12
@export_group("Head")
## How far the head turns (up or down and sideways) from the chest to follow the ball, and the
## seconds it takes to
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var max_head_turn: float = deg_to_rad(65.0)
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var max_head_tilt: float = deg_to_rad(20.0)
@export_range(0.01, 1.0, 0.01, "suffix:s") var head_time: float = 0.12

var _previous_velocity: Vector3 = Vector3.ZERO
var _lean: Vector3 = Vector3.ZERO
## Turn of the head from the animation's (yaw, pitch; rad)
var _head_turn: Vector2 = Vector2.ZERO


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var stroke_share: float = model.animator.get_stroke_share()
	var chest: int = skeleton.find_bone(chest_bone)
	_turn_chain(
		skeleton, spine_bones, _running_turn(delta).slerp(Quaternion.IDENTITY, stroke_share)
	)
	if stroke_share > 0.0:
		var wanted: Quaternion = (
			Quaternion(Vector3.UP, -model.body_yaw)
			* model.animator.get_stroke_rotation(skeleton, chest)
		)
		_turn_chest(skeleton, chest, wanted, stroke_share)
	_turn_head(skeleton, delta, 1.0 - stroke_share)


## Turns the chest `share` of the way to the rotation `wanted` (in the skeleton's space), first
## about the vertical and always across the net side: from a forehand to a backhand the player does
## not turn its back to the net, though that may be the shorter way.
func _turn_chest(skeleton: Skeleton3D, chest: int, wanted: Quaternion, share: float) -> void:
	var now: Quaternion = _rotation(skeleton, chest)
	var yaw: float = _net_yaw(skeleton, chest, wanted) - _net_yaw(skeleton, chest, now)
	var tilt: Quaternion = wanted * now.inverse() * Quaternion(Vector3.UP, -yaw)
	var turned := Quaternion.IDENTITY
	for i in spine_bones.size():
		var part: float = share * (i + 1) / spine_bones.size()
		var turn: Quaternion = (
			Quaternion.IDENTITY.slerp(tilt, part) * Quaternion(Vector3.UP, yaw * part)
		)
		_turn_bone(skeleton, spine_bones[i], turn * turned.inverse())
		turned = turn


## Yaw (rad) from the net in [-PI, PI] of the chest with `rotation` (in the skeleton's space).
func _net_yaw(skeleton: Skeleton3D, chest: int, rotation: Quaternion) -> float:
	var ahead: Vector3 = rotation * _rest_rotation(skeleton, chest).inverse() * Vector3.BACK
	return wrapf(atan2(ahead.x, ahead.z) + model.body_yaw, -PI, PI)


## Turn (in the skeleton's space) of the chest without a stroke.
func _running_turn(delta: float) -> Quaternion:
	var back: float = clampf(-model.body_yaw * counter_turn, -max_counter_turn, max_counter_turn)
	if delta > 0.0:
		var acceleration: Vector3 = (model.velocity - _previous_velocity) / delta
		acceleration.y = 0.0
		_previous_velocity = model.velocity
		_lean = _lean.lerp(
			acceleration.limit_length(GRAVITY) / GRAVITY, 1.0 - exp(-delta / lean_time)
		)
	var lean: Vector3 = get_skeleton().global_basis.inverse() * _lean
	var turn := Quaternion(Vector3.UP, back)
	var axis: Vector3 = Vector3.UP.cross(lean)
	if axis.length() > 0.001:
		turn = Quaternion(axis.normalized(), axis.length() * max_lean) * turn
	return turn


## Turns the head toward what the player watches, `share` of the way.
func _turn_head(skeleton: Skeleton3D, delta: float, share: float) -> void:
	var wanted := Vector2.ZERO
	if model.watched_point != null:
		var head: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(neck_bones[-1]))
		var chest: int = skeleton.find_bone(chest_bone)
		var rest: Quaternion = _rest_rotation(skeleton, chest)
		var ahead: Vector3 = _rotation(skeleton, chest) * rest.inverse() * _forward(skeleton)
		var to_point: Vector3 = (
			skeleton.global_transform.affine_inverse() * (model.watched_point as Vector3)
			- head.origin
		)
		var yaw: float = wrapf(atan2(to_point.x, to_point.z) - atan2(ahead.x, ahead.z), -PI, PI)
		var pitch: float = atan2(to_point.y, Vector2(to_point.x, to_point.z).length())
		# A point far behind the player is not followed all the way.
		var behind: float = 1.0 - smoothstep(deg_to_rad(120.0), PI, absf(yaw))
		wanted.x = clampf(yaw, -max_head_turn, max_head_turn) * behind
		wanted.y = clampf(pitch, -max_head_tilt, max_head_tilt) * behind
	_head_turn = _head_turn.lerp(wanted * share, 1.0 - exp(-maxf(delta, 0.0) / head_time))
	var facing: Vector3 = Quaternion(Vector3.UP, _head_turn.x) * _forward(skeleton)
	var side: Vector3 = facing.cross(Vector3.UP).normalized()
	_turn_chain(
		skeleton, neck_bones, Quaternion(side, _head_turn.y) * Quaternion(Vector3.UP, _head_turn.x)
	)


## Turns the last of `bones` by `turn` (in the skeleton's space), every bone by an equal part.
func _turn_chain(skeleton: Skeleton3D, bones: Array[StringName], turn: Quaternion) -> void:
	var part: Quaternion = Quaternion.IDENTITY.slerp(turn, 1.0 / bones.size())
	for bone_name in bones:
		_turn_bone(skeleton, bone_name, part)


func _turn_bone(skeleton: Skeleton3D, bone_name: StringName, turn: Quaternion) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(turn) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func _rotation(skeleton: Skeleton3D, bone: int) -> Quaternion:
	return skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()


func _rest_rotation(skeleton: Skeleton3D, bone: int) -> Quaternion:
	return skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()


## Horizontal direction the skeleton faces in its rest pose, in its space.
func _forward(skeleton: Skeleton3D) -> Vector3:
	return (
		skeleton.global_basis.inverse()
		* -(model.global_basis * Basis(Vector3.UP, model.body_yaw)).z
	)
