## The upper teeth in the mouth of a player, there only while it is open.
class_name Teeth
extends Node3D

## Tells when the pose of the body is final
@export var pose_recorder: PoseRecorder
@export_group("Bones")
@export var head_bone: StringName = &"Head"
@export var jaw_bone: StringName = &"Jaw"
## Bone of the upper lip's middle, which the teeth are placed by, and where their edge is from it
@export var lip_bone: StringName = &"oris05"
@export var offset: Vector3 = Vector3(0.0, -0.0135, -0.0035)
## How far the jaw is open when the teeth show
@export_range(0.0, 30.0, 0.5, "radians_as_degrees") var least_opening: float = deg_to_rad(6.0)


func _ready() -> void:
	pose_recorder.modification_processed.connect(_follow)
	hide()


func _follow() -> void:
	var skeleton: Skeleton3D = pose_recorder.get_skeleton()
	var jaw: int = skeleton.find_bone(jaw_bone)
	var opening: float = skeleton.get_bone_pose_rotation(jaw).angle_to(
		skeleton.get_bone_rest(jaw).basis.get_rotation_quaternion()
	)
	visible = opening > least_opening
	if not visible:
		return
	var lip: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone(lip_bone)).origin
	var head: int = skeleton.find_bone(head_bone)
	var moved: Transform3D = (
		skeleton.get_bone_global_pose(head) * skeleton.get_bone_global_rest(head).affine_inverse()
	)
	global_transform = (
		skeleton.global_transform * moved * Transform3D(Basis.IDENTITY, lip + offset)
	)
