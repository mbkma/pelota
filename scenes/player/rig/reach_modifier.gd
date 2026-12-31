## Lets the racket meet a ball that passes beside the swing the player was captured in: the arm
## that holds the racket stretches toward it around contact and comes back to the swing after it.
## A second hand on the handle (see RacketGripModifier) goes along with it, and where its arm is too
## short for that, the chest leans over to the ball.
## The body goes along (see FootworkModifier, which lunges). Comes after the modifiers that move
## the torso.
class_name ReachModifier
extends SkeletonModifier3D

## Share of its length an arm is stretched to at most
const MAX_STRETCH: float = 0.997

@export var model: Model
@export var grip: RacketGripModifier
## Bones of the arm that holds the racket: upper arm, lower arm and hand
@export var right_arm: Array[StringName] = [&"RightUpperArm", &"RightLowerArm", &"RightHand"]
@export var left_arm: Array[StringName] = [&"LeftUpperArm", &"LeftLowerArm", &"LeftHand"]
## Bone the chest leans from, and how far (degrees) at most
@export var lean_bone: StringName = &"Spine"
@export_range(0.0, 45.0, 1.0, "degrees") var max_lean: float = 18.0
## Share of a reach up that the head of the racket makes by tilting up, the hands staying lower, and
## how far (degrees) it tilts and how steep it gets by it at most
@export_range(0.0, 1.0, 0.05) var tilt_share: float = 0.7
@export_range(0.0, 60.0, 1.0, "degrees") var max_tilt: float = 32.0
@export_range(0.0, 90.0, 1.0, "degrees") var steepest: float = 62.0


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	# What the lunge has not already brought the body nearer to the ball by
	var reach: Vector3 = model.get_reach() - model.lunge_shift
	if maxf(model.get_reach().length(), model.lunge_shift.length()) < 0.01:
		return
	reach = skeleton.global_basis.inverse() * reach
	var arm: Array[StringName] = left_arm if model.left_handed else right_arm
	var hand: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(arm[2]))
	var way: Transform3D = _way_to_ball(skeleton, hand.origin, reach)
	if grip.hold_share <= 0.0:
		_put_hand(skeleton, arm, way * hand)
		return
	var second_arm: Array[StringName] = right_arm if model.left_handed else left_arm
	var second_hand: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(second_arm[2]))
	var second_target: Transform3D = second_hand.interpolate_with(
		way * second_hand, grip.hold_share
	)
	_lean(skeleton, second_arm, second_target.origin)
	_put_hand(skeleton, arm, way * hand)
	_put_hand(skeleton, second_arm, second_target)


## How the racket moves for its sweet spot to go by `reach`: for a high ball its head also tilts up
## around the ball, held by the hand at `hand`.
func _way_to_ball(skeleton: Skeleton3D, hand: Vector3, reach: Vector3) -> Transform3D:
	var spot: Vector3 = model.get_racket_pose(skeleton) * model.racket.sweet_spot.position
	var shaft: Vector3 = spot - hand
	var axis: Vector3 = shaft.cross(Vector3.UP).normalized()
	if reach.y <= 0.0 or axis == Vector3.ZERO:
		return Transform3D(Basis.IDENTITY, reach)
	var steepness: float = asin(clampf(shaft.y / shaft.length(), -1.0, 1.0))
	var wanted: float = asin(
		clampf((shaft.y + reach.y * tilt_share) / shaft.length(), -1.0, sin(deg_to_rad(steepest)))
	)
	var tilt := Basis(axis, clampf(wanted - steepness, 0.0, deg_to_rad(max_tilt)))
	return Transform3D(tilt, spot + reach - tilt * spot)


## Leans the chest so that `arm` gets to `target`, as far as it falls short.
func _lean(skeleton: Skeleton3D, arm: Array[StringName], target: Vector3) -> void:
	var shoulder: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone(arm[0])).origin
	var elbow: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone(arm[1])).origin
	var wrist: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone(arm[2])).origin
	var length: float = (shoulder.distance_to(elbow) + elbow.distance_to(wrist)) * MAX_STRETCH
	var short: float = shoulder.distance_to(target) - length
	if short <= 0.0:
		return
	var bone: int = skeleton.find_bone(lean_bone)
	var upright: Vector3 = shoulder - skeleton.get_bone_global_pose(bone).origin
	var way: Vector3 = (target - shoulder).normalized().slide(upright.normalized())
	# Only the part of the way across the back brings the shoulder nearer.
	var angle: float = atan(short / maxf(upright.length() * way.length(), 0.05))
	var axis: Vector3 = upright.cross(way).normalized()
	if axis != Vector3.ZERO:
		_turn(skeleton, bone, Quaternion(axis, minf(angle, deg_to_rad(max_lean))))


## Brings the hand of `arm` to `pose`, or as near as the arm is long: the racket keeps its face to
## the ball.
func _put_hand(skeleton: Skeleton3D, arm: Array[StringName], pose: Transform3D) -> void:
	_stretch(skeleton, arm, pose.origin)
	var hand: int = skeleton.find_bone(arm[2])
	var parent: Quaternion = _rotation(skeleton, skeleton.get_bone_parent(hand))
	skeleton.set_bone_pose_rotation(hand, parent.inverse() * pose.basis.get_rotation_quaternion())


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
		(upper_length + lower_length) * MAX_STRETCH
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
