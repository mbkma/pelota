## Something a player holds that hangs down from the hand, whichever way the hand turns.
class_name HangingProp
extends Node3D

## Where it is held in the hand
@export var grip: Vector3 = Vector3(0.0, 0.08, 0.0)


func _process(_delta: float) -> void:
	var hand: Transform3D = (get_parent() as Node3D).global_transform
	var across: Vector3 = hand.basis.x
	global_transform = Transform3D(Basis(Vector3.UP, atan2(-across.z, across.x)), hand * grip)
