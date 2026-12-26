## Makes a left-handed player of the played animation, which is that of a right-handed one: every
## bone takes the pose of the one on the other side, mirrored, and the racket goes over to the left
## hand. The body itself is not mirrored, so its face and the logos on its kit stay as they are.
## Comes after the modifiers that work on the animation alone, and before those that move the body
## on the court.
class_name MirrorModifier
extends SkeletonModifier3D

const HIPS_BONE: StringName = &"Hips"
## The left and right of a space swapped, and the same with all its axes reversed, which is a turn
const MIRROR := Basis(Vector3.LEFT, Vector3.UP, Vector3.BACK)
const REVERSED_MIRROR := Basis(Vector3.RIGHT, Vector3.DOWN, Vector3.FORWARD)

@export var model: Model

var _skeleton: Skeleton3D
## Of each bone: the one on the other side (itself in the middle), and what its pose, relative to
## its parent, is turned by before and after to become the mirrored one
var _other_bones: PackedInt32Array = []
var _before: Array[Quaternion] = []
var _after: Array[Quaternion] = []


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton != _skeleton:
		_pair_bones(skeleton)
	var grip: Transform3D = skeleton.get_bone_global_pose(
		skeleton.find_bone(Model.RACKET_GRIP_BONE)
	)
	var rotations: Array[Quaternion] = []
	for bone in skeleton.get_bone_count():
		rotations.append(skeleton.get_bone_pose_rotation(bone))
	for bone in skeleton.get_bone_count():
		skeleton.set_bone_pose_rotation(
			bone, _before[bone] * rotations[_other_bones[bone]] * _after[bone]
		)
	var hips: int = skeleton.find_bone(HIPS_BONE)
	skeleton.set_bone_pose_position(hips, MIRROR * skeleton.get_bone_pose_position(hips))
	skeleton.set_bone_global_pose(
		skeleton.find_bone(Model.RACKET_GRIP_BONE), mirrored_grip(model, grip)
	)


func _pair_bones(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	_other_bones.clear()
	_before.clear()
	_after.clear()
	for bone in skeleton.get_bone_count():
		var other: int = other_bone(skeleton, bone)
		var parent: int = skeleton.get_bone_parent(bone)
		_other_bones.append(other)
		_after.append(_turn(skeleton, bone))
		_before.append(
			_turn(skeleton, parent).inverse() if parent != -1 else Quaternion(REVERSED_MIRROR)
		)


## The pose of the racket's grip bone seen in a mirror, `grip` being its pose (both in the
## skeleton's space). The racket is the same on both sides of its shaft, so mirrored it is only
## turned.
static func mirrored_grip(model: Model, grip: Transform3D) -> Transform3D:
	var racket: Transform3D = model.racket.transform
	var face: Transform3D = model.racket.sweet_spot.transform.orthonormalized()
	var mirror := Transform3D(MIRROR)
	return mirror * grip * racket * face * mirror * face.affine_inverse() * racket.affine_inverse()


## Pose rotation of `bone` that mirrors the pose rotation `other_rotation` of the bone on the other
## side.
static func mirrored_pose(
	skeleton: Skeleton3D, bone: int, other_rotation: Quaternion
) -> Quaternion:
	var parent: int = skeleton.get_bone_parent(bone)
	return _turn(skeleton, parent).inverse() * other_rotation * _turn(skeleton, bone)


## The bone on the other side of `bone`, itself for one in the middle.
static func other_bone(skeleton: Skeleton3D, bone: int) -> int:
	var bone_name: String = skeleton.get_bone_name(bone)
	var other_name: String = bone_name
	if bone_name.begins_with("Left"):
		other_name = "Right" + bone_name.trim_prefix("Left")
	elif bone_name.begins_with("Right"):
		other_name = "Left" + bone_name.trim_prefix("Right")
	elif bone_name.ends_with(".L"):
		other_name = bone_name.trim_suffix(".L") + ".R"
	elif bone_name.ends_with(".R"):
		other_name = bone_name.trim_suffix(".R") + ".L"
	var other: int = skeleton.find_bone(other_name)
	assert(other != -1, "Bone %s has no bone on the other side" % bone_name)
	return other


## `rotation` (in the skeleton's space) of the bone on the other side of `bone`, mirrored to that
## of `bone`.
static func mirrored_rotation(skeleton: Skeleton3D, bone: int, rotation: Quaternion) -> Quaternion:
	return Quaternion(REVERSED_MIRROR) * rotation * _turn(skeleton, bone)


## From the axes of the bone on the other side of `bone` to the mirrored ones of `bone`. Two
## mirrorings make a turn, so each is taken with all its axes reversed, which is a turn by itself.
static func _turn(skeleton: Skeleton3D, bone: int) -> Quaternion:
	var rest: Basis = skeleton.get_bone_global_rest(bone).basis.orthonormalized()
	var other: Basis = (
		skeleton.get_bone_global_rest(other_bone(skeleton, bone)).basis.orthonormalized()
	)
	return Quaternion(other.inverse() * REVERSED_MIRROR * rest)
