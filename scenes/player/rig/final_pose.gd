## Comes last of the skeleton modifiers and changes nothing: once it is processed
## (modification_processed) the pose is final, for whatever goes with a bone, on any body.
class_name FinalPose
extends SkeletonModifier3D


func _process_modification_with_delta(_delta: float) -> void:
	pass
