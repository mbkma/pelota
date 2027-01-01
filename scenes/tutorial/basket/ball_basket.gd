## The coach's basket: a wire basket on legs, full of balls (see BallBasketBuilder).
class_name BallBasket
extends Node3D

## Height (m) it is carried at
const CARRY_HEIGHT: float = 0.07
## Distance (m) of the rim from the middle
const RIM_RADIUS: float = 0.2

@onready var _top: Marker3D = $Top


## Puts the basket on the court at `spot`.
func place(spot: Vector3) -> void:
	global_position = Vector3(spot.x, 0.0, spot.z)
	global_rotation.y = 0.0
	reset_physics_interpolation()


## In the hand of who carries it: over `spot`, turned to `facing` and `share` of the way lifted
func carry(spot: Vector3, facing: float, share: float) -> void:
	global_position = Vector3(spot.x, CARRY_HEIGHT * share, spot.z)
	global_rotation.y = facing


## Where a hand takes hold of the rim, coming from `from`
func rim_point(from: Vector3) -> Vector3:
	var way: Vector3 = (from - global_position).slide(Vector3.UP).normalized()
	return _top.global_position + way * RIM_RADIUS


## Where a hand takes the next ball
func balls_point() -> Vector3:
	return _top.global_position
