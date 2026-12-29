## Smooths a sudden change of the played animation, e.g. from a forehand being prepared to a
## backhand: the body goes on from the pose it is in, as fast as it moves, and eases into the new
## motion, which plays on from the start (see RotationInertia), instead of jumping there. Fading
## between the two animations would need both to keep playing. Comes before the modifiers that work
## on the final pose.
class_name PoseTransitionModifier
extends SkeletonModifier3D

## Seconds until the body moves with the new animation entirely, unless `begin` says otherwise
@export_range(0.05, 1.0, 0.01, "suffix:s") var duration: float = 0.35

var _inertia := RotationInertia.new()


## The animation is about to change: leaves the pose the body is in over `seconds` (0: `duration`).
func begin(seconds: float = 0.0) -> void:
	_inertia.begin(seconds if seconds > 0.0 else duration)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var rotations: Array[Quaternion] = []
	rotations.resize(skeleton.get_bone_count())
	for bone in rotations.size():
		rotations[bone] = skeleton.get_bone_pose_rotation(bone)
	var is_changing: bool = _inertia.is_changing()
	var hips: Vector3 = _inertia.apply(rotations, delta, skeleton.get_bone_pose_position(0))
	if not is_changing:
		return
	for bone in rotations.size():
		skeleton.set_bone_pose_rotation(bone, rotations[bone])
	skeleton.set_bone_pose_position(0, hips)
