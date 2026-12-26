## Lets the racket meet a ball that passes beside the swing the player was captured in: the arm
## that holds the racket stretches toward it around contact and comes back to the swing after it.
## The body goes along (see FootworkModifier, which lunges). Comes after the modifiers that move
## the torso.
class_name ReachModifier
extends SkeletonModifier3D

@export var model: Model
## Bones of the arm that holds the racket: upper arm, lower arm and hand
@export var right_arm: Array[StringName] = [&"RightUpperArm", &"RightLowerArm", &"RightHand"]
@export var left_arm: Array[StringName] = [&"LeftUpperArm", &"LeftLowerArm", &"LeftHand"]


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	# What the lunge has not already brought the body nearer to the ball by
	var reach: Vector3 = model.get_reach() - model.lunge_shift
	if model.get_reach().length_squared() < 0.0001:
		return
	reach = skeleton.global_basis.inverse() * reach
	var arm: Array[StringName] = left_arm if model.left_handed else right_arm
	var hand: int = skeleton.find_bone(arm[2])
	var hand_rotation: Quaternion = _rotation(skeleton, hand)
	_stretch(skeleton, arm, skeleton.get_bone_global_pose(hand).origin + reach)
	# The racket keeps its face to the ball.
	var parent: Quaternion = _rotation(skeleton, skeleton.get_bone_parent(hand))
	skeleton.set_bone_pose_rotation(hand, parent.inverse() * hand_rotation)


## Bends the elbow and turns the upper arm so that the hand comes to `target`, as near as the arm is
## long.
func _stretch(skeleton: Skeleton3D, arm: Array[StringName], target: Vector3) -> void:
	var upper: int = skeleton.find_bone(arm[0])
	var lower: int = skeleton.find_bone(arm[1])
	var hand: int = skeleton.find_bone(arm[2])
	var shoulder: Vector3 = skeleton.get_bone_global_pose(upper).origin
	var elbow: Vector3 = skeleton.get_bone_global_pose(lower).origin
	var wrist: Vector3 = skeleton.get_bone_global_pose(hand).origin
	var upper_length: float = shoulder.distance_to(elbow)
	var lower_length: float = elbow.distance_to(wrist)
	var distance: float = clampf(
		shoulder.distance_to(target),
		absf(upper_length - lower_length) + 0.05,
		(upper_length + lower_length) * 0.997
	)
	var bend_axis: Vector3 = (shoulder - elbow).cross(wrist - elbow).normalized()
	if bend_axis != Vector3.ZERO:
		var cosine: float = (
			(upper_length ** 2 + lower_length ** 2 - distance ** 2)
			/ (2.0 * upper_length * lower_length)
		)
		var bend: float = (
			acos(clampf(cosine, -1.0, 1.0)) - (shoulder - elbow).angle_to(wrist - elbow)
		)
		_turn(skeleton, lower, Quaternion(bend_axis, bend))
	wrist = skeleton.get_bone_global_pose(hand).origin
	_turn(
		skeleton,
		upper,
		Quaternion((wrist - shoulder).normalized(), (target - shoulder).normalized())
	)


## Turns `bone` by `turn` (in the skeleton's space).
func _turn(skeleton: Skeleton3D, bone: int, turn: Quaternion) -> void:
	var parent: Quaternion = _rotation(skeleton, skeleton.get_bone_parent(bone))
	skeleton.set_bone_pose_rotation(bone, parent.inverse() * turn * _rotation(skeleton, bone))


func _rotation(skeleton: Skeleton3D, bone: int) -> Quaternion:
	return skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
