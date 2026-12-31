## Hands on the racket on top of the played animation: the right hand's fingers close around the
## handle (the captured motions know no fingers), and a left hand the animation brings to the
## racket (a two-handed backhand, the ready stance) holds it: at the handle above the right hand,
## or up to the throat. The player can also carry the racket in the left hand alone, the right one
## being free (see Model.racket_in_other_hand). Comes before the MirrorModifier: the hands are
## those of the clips.
class_name RacketGripModifier
extends SkeletonModifier3D

@export var model: Model
@export var right_grip: HandPose
@export var left_grip: HandPose
@export_group("Left hand")
@export var upper_arm_bone: StringName = &"LeftUpperArm"
@export var lower_arm_bone: StringName = &"LeftLowerArm"
@export var hand_bone: StringName = &"LeftHand"
## Where the handle lies in the left hand (m), and its direction toward the racket head: x from the
## wrist to the middle knuckle, y toward the thumb, z out of the back of the hand
@export var hold_point: Vector3 = Vector3(0.084, 0.0, -0.036)
@export var hold_direction: Vector3 = Vector3(0.41, 0.90, 0.14)
## Distance (m) of the palm from the racket up to which the hand holds it, and from which it does
## not
@export var hold_distance: Vector2 = Vector2(0.15, 0.24)
## Where on the racket the left hand can hold it: distance (m) from the butt
@export var hold_range: Vector2 = Vector2(0.14, 0.32)

## Seconds the left hand takes to the racket or off it
@export_range(0.01, 0.5, 0.01, "suffix:s") var hold_time: float = 0.12

## Share in [0, 1] the left hand holds the racket by
var hold_share: float = 0.0
## The same as it follows the hand coming to the racket (x)
var _hold := SmoothFollow.new()


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if model.racket_in_other_hand:
		hold_share = 0.0
		_carry_in_left_hand(skeleton)
		return
	_pose_fingers(skeleton, right_grip, 1.0)
	_hold_with_left_hand(skeleton, delta)


func _pose_fingers(skeleton: Skeleton3D, pose: HandPose, share: float) -> void:
	for bone_name in pose.rotations:
		var bone: int = skeleton.find_bone(bone_name)
		var animated: Quaternion = skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, animated.slerp(pose.rotations[bone_name], share))


## The racket in the left hand as the right one holds it, seen in a mirror.
func _carry_in_left_hand(skeleton: Skeleton3D) -> void:
	for bone_name in right_grip.rotations:
		var bone: int = skeleton.find_bone(bone_name)
		var left: int = MirrorModifier.other_bone(skeleton, bone)
		skeleton.set_bone_pose_rotation(
			left, MirrorModifier.mirrored_pose(skeleton, left, right_grip.rotations[bone_name])
		)
	var grip: int = skeleton.find_bone(Model.RACKET_GRIP_BONE)
	var right_hand: int = skeleton.get_bone_parent(grip)
	var in_rest: Transform3D = (
		skeleton.get_bone_global_rest(right_hand) * skeleton.get_bone_pose(grip)
	)
	var left_hand: int = MirrorModifier.other_bone(skeleton, right_hand)
	var in_hand: Transform3D = (
		skeleton.get_bone_global_rest(left_hand).affine_inverse()
		* MirrorModifier.mirrored_grip(model, in_rest)
	)
	skeleton.set_bone_global_pose(grip, skeleton.get_bone_global_pose(left_hand) * in_hand)


func _hold_with_left_hand(skeleton: Skeleton3D, delta: float) -> void:
	var hand: int = skeleton.find_bone(hand_bone)
	var hand_pose: Transform3D = skeleton.get_bone_global_pose(hand)
	var frame: Basis = hand_pose.basis.orthonormalized() * _hand_frame(skeleton, hand)
	var grip: Transform3D = model.get_racket_pose(skeleton)
	var butt: Vector3 = grip * model.racket.butt.position
	var shaft: Vector3 = (grip * model.racket.sweet_spot.position - butt).normalized()

	var palm: Vector3 = hand_pose.origin + frame * hold_point
	var along: float = clampf((palm - butt).dot(shaft), hold_range.x, hold_range.y)
	var hold: Vector3 = butt + shaft * along
	var near: float = 1.0 - smoothstep(hold_distance.x, hold_distance.y, palm.distance_to(hold))
	hold_share = clampf(_hold.follow(Vector3(near, 0.0, 0.0), delta, hold_time).x, 0.0, 1.0)
	if hold_share <= 0.001:
		hold_share = 0.0
		return
	var share: float = hold_share

	var turn := Quaternion((frame * hold_direction).normalized(), shaft)
	turn = Quaternion.IDENTITY.slerp(turn, share)
	var turned: Quaternion = turn * hand_pose.basis.get_rotation_quaternion()
	var wrist: Vector3 = hand_pose.origin.lerp(hold - Basis(turn) * frame * hold_point, share)
	_reach(skeleton, hand, wrist)
	var parent: Quaternion = _rotation(skeleton, skeleton.get_bone_parent(hand))
	skeleton.set_bone_pose_rotation(hand, parent.inverse() * turned)
	_pose_fingers(skeleton, left_grip, share)


## Directions of hold_point relative to the hand bone.
func _hand_frame(skeleton: Skeleton3D, hand: int) -> Basis:
	var rest: Transform3D = skeleton.get_bone_global_rest(hand)
	var middle: Vector3 = _knuckle(skeleton, &"LeftMiddleIntermediate") - rest.origin
	var across: Vector3 = (
		_knuckle(skeleton, &"LeftIndexIntermediate") - _knuckle(skeleton, &"LeftLittleIntermediate")
	)
	var x: Vector3 = middle.normalized()
	var z: Vector3 = across.cross(x).normalized()
	return rest.basis.orthonormalized().inverse() * Basis(x, across.slide(x).normalized(), z)


func _knuckle(skeleton: Skeleton3D, bone_name: StringName) -> Vector3:
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone_name)).origin


## Bends the elbow and turns the upper arm so that the hand comes to `target`.
func _reach(skeleton: Skeleton3D, hand: int, target: Vector3) -> void:
	var upper: int = skeleton.find_bone(upper_arm_bone)
	var lower: int = skeleton.find_bone(lower_arm_bone)
	var shoulder: Vector3 = skeleton.get_bone_global_pose(upper).origin
	var elbow: Vector3 = skeleton.get_bone_global_pose(lower).origin
	var wrist: Vector3 = skeleton.get_bone_global_pose(hand).origin
	var upper_length: float = shoulder.distance_to(elbow)
	var lower_length: float = elbow.distance_to(wrist)
	var reach: float = minf(shoulder.distance_to(target), (upper_length + lower_length) * 0.995)
	var bend_axis: Vector3 = (shoulder - elbow).cross(wrist - elbow).normalized()
	if bend_axis == Vector3.ZERO:
		return
	var angle: float = (shoulder - elbow).angle_to(wrist - elbow)
	var wanted: float = acos(
		clampf(
			(
				(upper_length ** 2 + lower_length ** 2 - reach ** 2)
				/ (2.0 * upper_length * lower_length)
			),
			-1.0,
			1.0
		)
	)
	_turn(skeleton, lower, Quaternion(bend_axis, wanted - angle))
	wrist = skeleton.get_bone_global_pose(hand).origin
	var aim := Quaternion((wrist - shoulder).normalized(), (target - shoulder).normalized())
	_turn(skeleton, upper, aim)


## Turns `bone` by `turn` (in the skeleton's space).
func _turn(skeleton: Skeleton3D, bone: int, turn: Quaternion) -> void:
	var parent: Quaternion = _rotation(skeleton, skeleton.get_bone_parent(bone))
	skeleton.set_bone_pose_rotation(bone, parent.inverse() * turn * _rotation(skeleton, bone))


func _rotation(skeleton: Skeleton3D, bone: int) -> Quaternion:
	return skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
