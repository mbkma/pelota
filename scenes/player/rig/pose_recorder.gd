## Notes the pose the body ends up in after all other modifiers, for a replay, and shows a noted
## pose instead during one. Comes last.
class_name PoseRecorder
extends SkeletonModifier3D

## The last pose: of each bone, relative to its parent
var rotations: Array[Quaternion] = []
var positions: PackedVector3Array = []
## Pose shown instead of the body's own; empty for none
var shown_rotations: Array[Quaternion] = []
var shown_positions: PackedVector3Array = []


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if shown_rotations.is_empty():
		_note(skeleton)
		return
	for bone in shown_rotations.size():
		skeleton.set_bone_pose_rotation(bone, shown_rotations[bone])
		skeleton.set_bone_pose_position(bone, shown_positions[bone])


func _note(skeleton: Skeleton3D) -> void:
	# New ones each time: a replay keeps the ones before.
	var count: int = skeleton.get_bone_count()
	var bone_rotations: Array[Quaternion] = []
	bone_rotations.resize(count)
	var bone_positions := PackedVector3Array()
	bone_positions.resize(count)
	for bone in count:
		bone_rotations[bone] = skeleton.get_bone_pose_rotation(bone)
		bone_positions[bone] = skeleton.get_bone_pose_position(bone)
	rotations = bone_rotations
	positions = bone_positions
