## Poses of a skeleton's bones in an animation, worked out from its tracks without playing it.
## Bones without a track keep their rest; positions are only animated where the clip has a
## position track (the hips), scaled by the skeleton's motion scale like the AnimationMixer does.
class_name ClipPose
extends RefCounted


## Pose of `bone` relative to the skeleton at `time` (s) of `animation`.
static func bone_pose(
	animation: Animation, skeleton: Skeleton3D, bone: int, time: float
) -> Transform3D:
	var local: Transform3D = _local_pose(animation, skeleton, bone, time)
	var parent: int = skeleton.get_bone_parent(bone)
	if parent == -1:
		return local
	return bone_pose(animation, skeleton, parent, time) * local


## Poses at `time` (s) of `animation` of `bone` and all it hangs on up to the root, each relative to
## its parent.
static func bone_chain(
	animation: Animation, skeleton: Skeleton3D, bone: int, time: float
) -> Array[Transform3D]:
	var chain: Array[Transform3D] = []
	while bone != -1:
		chain.append(_local_pose(animation, skeleton, bone, time))
		bone = skeleton.get_bone_parent(bone)
	return chain


## Pose relative to the skeleton of the bone the chains `low` and `high` lead to (see bone_chain),
## blended by `weight` (0: `low`), as the AnimationTree blends them: rotations slerped, positions
## lerped.
static func blended_pose(
	low: Array[Transform3D], high: Array[Transform3D], weight: float
) -> Transform3D:
	var pose := Transform3D.IDENTITY
	for i in low.size():
		var rotation: Quaternion = low[i].basis.get_rotation_quaternion().slerp(
			high[i].basis.get_rotation_quaternion(), weight
		)
		pose = Transform3D(Basis(rotation), low[i].origin.lerp(high[i].origin, weight)) * pose
	return pose


## Pose of `bone` relative to its parent at `time` (s) of `animation`.
static func _local_pose(
	animation: Animation, skeleton: Skeleton3D, bone: int, time: float
) -> Transform3D:
	var path := NodePath("%GeneralSkeleton:" + skeleton.get_bone_name(bone))
	var rest: Transform3D = skeleton.get_bone_rest(bone)
	var rotation: Quaternion = rest.basis.get_rotation_quaternion()
	var position: Vector3 = rest.origin
	var rotation_track: int = animation.find_track(path, Animation.TYPE_ROTATION_3D)
	if rotation_track != -1:
		rotation = animation.rotation_track_interpolate(rotation_track, time)
	var position_track: int = animation.find_track(path, Animation.TYPE_POSITION_3D)
	if position_track != -1:
		position = (
			animation.position_track_interpolate(position_track, time) * skeleton.motion_scale
		)
	return Transform3D(Basis(rotation), position)
