## Smooths a sudden change of the played animation, e.g. from a forehand being prepared to a
## backhand: the body goes on from the pose it is in and eases into the new motion, which plays on
## from the start (inertialization), instead of jumping there. Fading between the two animations
## would need both to keep playing. Comes before the modifiers that work on the final pose.
class_name PoseTransitionModifier
extends SkeletonModifier3D

## Seconds until the body moves with the new animation entirely, unless `begin` says otherwise
@export_range(0.05, 1.0, 0.01, "suffix:s") var duration: float = 0.24

var _time_left: float = 0.0
## Seconds the current change takes
var _length: float = 0.0
## Pose of each bone when the animation changed, until the first pose of the new one is known, and
## how far each bone is off the new animation then
var _left_pose: Array[Quaternion] = []
var _left_hips: Vector3 = Vector3.ZERO
var _offsets: Array[Quaternion] = []
var _hips_offset: Vector3 = Vector3.ZERO


## The animation is about to change: takes the pose the body is in, and leaves it over `seconds`
## (0: `duration`).
func begin(seconds: float = 0.0) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var share: float = _share()
	_left_pose.clear()
	for bone in skeleton.get_bone_count():
		var rotation: Quaternion = skeleton.get_bone_pose_rotation(bone)
		if share > 0.0:
			rotation = Quaternion.IDENTITY.slerp(_offsets[bone], share) * rotation
		_left_pose.append(rotation)
	_left_hips = skeleton.get_bone_pose_position(0) + _hips_offset * share
	_length = seconds if seconds > 0.0 else duration


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if not _left_pose.is_empty():
		_offsets.clear()
		for bone in skeleton.get_bone_count():
			var rotation: Quaternion = skeleton.get_bone_pose_rotation(bone)
			_offsets.append((_left_pose[bone] * rotation.inverse()).normalized())
		_hips_offset = _left_hips - skeleton.get_bone_pose_position(0)
		_left_pose.clear()
		_time_left = _length
	elif _time_left > 0.0:
		_time_left = maxf(_time_left - delta, 0.0)
	var share: float = _share()
	if share <= 0.0:
		return
	for bone in skeleton.get_bone_count():
		var rotation: Quaternion = skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(
			bone, Quaternion.IDENTITY.slerp(_offsets[bone], share) * rotation
		)
	skeleton.set_bone_pose_position(0, skeleton.get_bone_pose_position(0) + _hips_offset * share)


## Share of the offsets left
func _share() -> float:
	return smoothstep(0.0, 1.0, _time_left / _length) if _time_left > 0.0 else 0.0
