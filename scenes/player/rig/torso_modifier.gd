## Torso and head of the player on top of the played animation. The legs run wherever the player
## runs, but a stroke is played toward the net: the chest is turned the way the stroke's clip has
## it, seen from the court rather than from the hips, so a stroke prepared or finished on the run
## looks like the captured one whatever the legs do. Without a stroke the chest stays half turned to
## the net while the legs run sideways, leans into starts and stops, and the head follows the ball.
## The gaits tip the pelvis forward under a straight back: it is tucked in, or the seat sticks out.
class_name TorsoModifier
extends SkeletonModifier3D

const GRAVITY: float = 9.8

@export var model: Model
## Bones between the hips and the chest, which share its turn
@export var spine_bones: Array[StringName] = [&"Spine", &"LowerChest", &"Chest", &"spine02"]
@export var chest_bone: StringName = &"UpperChest"
@export var neck_bones: Array[StringName] = [&"Neck", &"neck02", &"neck03", &"Head"]
@export var hips_bone: StringName = &"Hips"
@export var thigh_bones: Array[StringName] = [&"LeftUpperLeg", &"RightUpperLeg"]
## How far the pelvis may tip forward against the lower back, from the rest pose
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var max_hollow_back: float = deg_to_rad(2.0)
@export_group("Running")
## Share of the legs' turn away from the net the chest turns back, at most by max_counter_turn
@export_range(0.0, 1.0, 0.05) var counter_turn: float = 0.35
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var max_counter_turn: float = deg_to_rad(25.0)
## Largest lean into an acceleration
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var max_lean: float = deg_to_rad(6.0)
@export_range(0.01, 0.5, 0.01, "suffix:s") var lean_time: float = 0.12
@export_group("Head")
## How far the head turns (up or down and sideways) from the chest to follow the ball, and the
## seconds it takes to
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var max_head_turn: float = deg_to_rad(65.0)
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var max_head_tilt: float = deg_to_rad(20.0)
@export_range(0.01, 1.0, 0.01, "suffix:s") var head_time: float = 0.12

var _lean: Vector3 = Vector3.ZERO
## Share of the counter turn: none for a player who walks where it goes
var _facing: float = 1.0
## The chest's yaw and tilt in the stroke, carried over to another one
var _stroke_inertia := RotationInertia.new()
## Yaw (rad) the chest is turned by into the stroke, and whether it is
var _chest_yaw: float = 0.0
var _is_chest_turned: bool = false
## Turn of the head from the animation's (yaw, pitch; rad)
var _head_turn: Vector2 = Vector2.ZERO


## The stroke is about to change: the chest turns to the new one over `seconds`.
func begin_change(seconds: float) -> void:
	_stroke_inertia.begin(seconds)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var stroke_share: float = model.animator.get_stroke_share()
	var chest: int = skeleton.find_bone(chest_bone)
	_tuck_pelvis(skeleton)
	_turn_chain(
		skeleton, spine_bones, _running_turn(delta).slerp(Quaternion.IDENTITY, stroke_share)
	)
	if stroke_share > 0.0:
		_turn_chest(skeleton, chest, _stroke_turn(skeleton, chest, delta), stroke_share)
	else:
		_stroke_inertia.reset()
		_is_chest_turned = false
	_turn_head(skeleton, delta, 1.0 - stroke_share)


## Tips the pelvis back about the hip joints where it leans forward more than max_hollow_back
## against the lower back. The legs stay where they are and the back keeps its direction.
func _tuck_pelvis(skeleton: Skeleton3D) -> void:
	var hips: int = skeleton.find_bone(hips_bone)
	var spine: int = skeleton.find_bone(spine_bones[0])
	var hips_turn: Quaternion = (
		_rotation(skeleton, hips) * _rest_rotation(skeleton, hips).inverse()
	)
	var spine_rotation: Quaternion = _rotation(skeleton, spine)
	var spine_turn: Quaternion = spine_rotation * _rest_rotation(skeleton, spine).inverse()
	var up: Vector3 = spine_turn.inverse() * hips_turn * Vector3.UP
	var excess: float = atan2(up.z, up.y) - max_hollow_back
	if excess <= 0.0:
		return
	var thighs: Array[Transform3D] = []
	var center := Vector3.ZERO
	for thigh in thigh_bones:
		thighs.append(skeleton.get_bone_global_pose(skeleton.find_bone(thigh)))
		center += thighs[-1].origin / thigh_bones.size()
	var tuck := Basis(Quaternion(hips_turn * Vector3.RIGHT, -excess))
	var pose: Transform3D = skeleton.get_bone_global_pose(hips)
	skeleton.set_bone_global_pose(
		hips, Transform3D(tuck * pose.basis, center + tuck * (pose.origin - center))
	)
	for i in thigh_bones.size():
		skeleton.set_bone_global_pose(skeleton.find_bone(thigh_bones[i]), thighs[i])
	var back: Transform3D = skeleton.get_bone_global_pose(spine)
	skeleton.set_bone_global_pose(spine, Transform3D(Basis(spine_rotation), back.origin))


## Rotation (in the skeleton's space) the stroke has the chest in. To another stroke's it turns
## across the net side too: its yaw is carried over apart from its tilt.
func _stroke_turn(skeleton: Skeleton3D, chest: int, delta: float) -> Quaternion:
	var in_stroke: Quaternion = model.animator.get_stroke_rotation(skeleton, chest)
	var ahead: Vector3 = in_stroke * _rest_rotation(skeleton, chest).inverse() * Vector3.BACK
	var yaw: float = atan2(ahead.x, ahead.z)
	var tilt: Array[Quaternion] = [Quaternion(Vector3.UP, -yaw) * in_stroke]
	yaw = _stroke_inertia.apply(tilt, delta, Vector3(0.0, yaw, 0.0)).y
	return Quaternion(Vector3.UP, yaw - model.body_yaw) * tilt[0]


## Turns the chest `share` of the way to the rotation `wanted` (in the skeleton's space), first
## about the vertical and always across the net side: from a forehand to a backhand the player does
## not turn its back to the net, though that may be the shorter way.
func _turn_chest(skeleton: Skeleton3D, chest: int, wanted: Quaternion, share: float) -> void:
	var now: Quaternion = _rotation(skeleton, chest)
	var yaw: float = _net_yaw(skeleton, chest, wanted) - _net_yaw(skeleton, chest, now)
	if _is_chest_turned:
		# Where either passes the back it goes on the same way around.
		yaw = _chest_yaw + wrapf(yaw - _chest_yaw, -PI, PI)
	_chest_yaw = yaw
	_is_chest_turned = true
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
	_facing = lerpf(_facing, float(model.faces_net), 1.0 - exp(-maxf(delta, 0.0) / lean_time))
	var back: float = clampf(-model.body_yaw * counter_turn, -max_counter_turn, max_counter_turn)
	back *= _facing
	_lean = _lean.lerp(
		model.acceleration.limit_length(GRAVITY) / GRAVITY, 1.0 - exp(-maxf(delta, 0.0) / lean_time)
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
			model.get_seen_transform().affine_inverse() * (model.watched_point as Vector3)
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
