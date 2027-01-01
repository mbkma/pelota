## The coach's free arm on top of the played animation: it takes the next ball out of the basket,
## the chest leaning over to it, and goes along with what he says.
class_name CoachArmModifier
extends ReachModifier

## How the free hand moves while the coach speaks: how far (m), and how often a second
@export var wave := Vector3(0.05, 0.07, 0.05)
@export var wave_rate := Vector3(0.43, 0.71, 0.31)

## Where the hand takes the ball (in the world), and how far (0 to 1) it is there
var basket_point: Vector3 = Vector3.ZERO
var basket_share: float = 0.0
## Where the hand is while the coach speaks (seen from the model), and how far (0 to 1)
var talking_point: Vector3 = Vector3.ZERO
var talking_share: float = 0.0

var _seconds: float = 0.0


func _process_modification_with_delta(delta: float) -> void:
	_seconds += delta
	var skeleton: Skeleton3D = get_skeleton()
	var arm: Array[StringName] = right_arm if model.left_handed else left_arm
	if talking_share > 0.001:
		var way: Vector3 = Vector3(
			sin(_seconds * wave_rate.x * TAU),
			sin(_seconds * wave_rate.y * TAU),
			sin(_seconds * wave_rate.z * TAU)
		)
		_bring(skeleton, arm, model.to_global(talking_point + way * wave), talking_share)
	if basket_share > 0.001:
		_bring(skeleton, arm, basket_point, basket_share)


## Brings the hand of `arm` `share` of the way to `point` (in the world).
func _bring(skeleton: Skeleton3D, arm: Array[StringName], point: Vector3, share: float) -> void:
	var target: Vector3 = skeleton.global_transform.affine_inverse() * point
	var hand: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(arm[2]))
	target = hand.origin.lerp(target, share)
	_lean(skeleton, arm, target)
	_stretch(skeleton, arm, target)
