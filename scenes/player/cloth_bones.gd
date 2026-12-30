## Hangs the loose hems of the player's shirt, sleeves and shorts from the bones the bodies have
## along them (see pelota-files/tools/blender/cloth_fit.py): they fall down, swing with the body and
## lie on the legs, the hips and the arms, whose shapes are the collision capsules under this node.
## Comes last of the skeleton modifiers, as the cloth lies on the pose the body ends up in.
class_name ClothBones
extends SpringBoneSimulator3D

const HIPS: StringName = &"Hips"
const SHIRT: StringName = &"shirt"
const SHORTS: StringName = &"shorts"
const SLEEVE: StringName = &"sleeve"
## A chain of cloth bones: cloth_<part>_<chain>_<joint>.<side>
const CHAIN_NAME: String = "cloth_%s_%d_%d.%s"
const SIDES: Dictionary[String, String] = {"L": "Left", "R": "Right"}

@export var shirt: ClothHang
@export var shorts: ClothHang
@export var sleeves: ClothHang
## How much farther (m) than at rest the shirt stays off the thighs, for the shorts moving on them
@export_range(0.0, 0.05, 0.001) var shirt_legroom: float = 0.018
## Collision shapes of the body: the hips and the thighs as the shirt lies on them, the thighs as
## the shorts lie on them, and the arms
@export var hips_shape: SpringBoneCollisionCapsule3D
@export var left_hip_shape: SpringBoneCollisionCapsule3D
@export var right_hip_shape: SpringBoneCollisionCapsule3D
@export var left_thigh_shape: SpringBoneCollisionCapsule3D
@export var right_thigh_shape: SpringBoneCollisionCapsule3D
@export var left_arm_shape: SpringBoneCollisionCapsule3D
@export var right_arm_shape: SpringBoneCollisionCapsule3D


## Moves to the body of `skeleton` and hangs its cloth.
func hang_on(skeleton: Skeleton3D) -> void:
	# Before the move: the new body may not have the bones of the last one (sleeves)
	clear_settings()
	reparent(skeleton, false)
	for side in SIDES:
		var left: bool = side == "L"
		var thigh: SpringBoneCollisionCapsule3D = left_thigh_shape if left else right_thigh_shape
		var arm: SpringBoneCollisionCapsule3D = left_arm_shape if left else right_arm_shape
		var leg: StringName = SIDES[side] + "UpperLeg"
		var upper_arm: StringName = SIDES[side] + "UpperArm"
		_shape_limb(
			skeleton, thigh, leg, SIDES[side] + "LowerLeg", SHORTS, side, shorts.joint_radius
		)
		_shape_limb(
			skeleton, arm, upper_arm, SIDES[side] + "LowerArm", SLEEVE, side, sleeves.joint_radius
		)
		_shape_hip(skeleton, left_hip_shape if left else right_hip_shape, thigh, side)
		_hang(skeleton, SHIRT, side, shirt, [hips_shape, left_hip_shape, right_hip_shape])
		_hang(skeleton, SHORTS, side, shorts, [left_thigh_shape, right_thigh_shape])
		_hang(skeleton, SLEEVE, side, sleeves, [arm])
	_shape_hips(skeleton)


## Pulls all the cloth by `force` (in the skeleton's space, as the gravity of a ClothHang).
func pull(force: Vector3) -> void:
	external_force = force


func _hang(
	skeleton: Skeleton3D,
	part: StringName,
	side: String,
	hang: ClothHang,
	shapes: Array[SpringBoneCollisionCapsule3D]
) -> void:
	for chain in _chain_count(skeleton, part, side):
		var setting: int = setting_count
		setting_count += 1
		set_root_bone_name(setting, CHAIN_NAME % [part, chain, 0, side])
		set_end_bone_name(
			setting, CHAIN_NAME % [part, chain, _joints(skeleton, part, side) - 1, side]
		)
		# The motion over the court pulls through ClothMotion
		set_center_from(setting, SpringBoneSimulator3D.CENTER_FROM_NODE)
		set_center_node(setting, get_path_to(skeleton))
		set_radius(setting, hang.joint_radius)
		set_stiffness(setting, hang.stiffness)
		set_drag(setting, hang.drag)
		set_gravity(setting, hang.gravity)
		set_enable_all_child_collisions(setting, false)
		set_collision_count(setting, shapes.size())
		for i in shapes.size():
			set_collision_path(setting, i, get_path_to(shapes[i]))


## Lays `shape` through the middle of the cloth of `part` around the limb of `bone`, down to `end`,
## as thick as it leaves room for from front to back between its joints, which are
## `joint_radius` thick.
func _shape_limb(
	skeleton: Skeleton3D,
	shape: SpringBoneCollisionCapsule3D,
	bone: StringName,
	end: StringName,
	part: StringName,
	side: String,
	joint_radius: float
) -> void:
	shape.bone_name = bone
	shape.radius = 0.001
	var joints: int = _joints(skeleton, part, side)
	if joints == 0:
		return
	var upper: PackedVector3Array = _ring(skeleton, part, side, joints - 2)
	var hem: PackedVector3Array = _ring(skeleton, part, side, joints - 1)
	var middle: Vector3 = _center(hem)
	var axis: Vector3 = (middle - _center(upper)).normalized()
	var room: float = _depth(hem, axis) * 0.5
	var limb: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	var limb_end: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone(end)).origin
	var from: Vector3 = middle + axis * (limb.origin - middle).dot(axis)
	var to: Vector3 = middle + axis * (limb_end - middle).dot(axis)
	_place(shape, limb, (from + to) * 0.5, axis)
	shape.radius = room - joint_radius
	shape.height = from.distance_to(to) + shape.radius * 2.0


## Lays `shape` along the thigh as `thigh` lies, filling the half of the shirt's hem on its `side`.
func _shape_hip(
	skeleton: Skeleton3D,
	shape: SpringBoneCollisionCapsule3D,
	thigh: SpringBoneCollisionCapsule3D,
	side: String
) -> void:
	var rest: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone(thigh.bone_name))
	var axis: Vector3 = rest.basis.orthonormalized() * (thigh.rotation_offset * Vector3.UP)
	var hem: PackedVector3Array = _ring(skeleton, SHIRT, side, _joints(skeleton, SHIRT, side) - 1)
	var room: float = _depth(hem, axis) * 0.5
	# Against the outermost point of the hem, midway between its front and its back
	var middle := Vector3(0.0, _center(hem).y, _middle_depth(hem))
	for point in hem:
		if absf(point.x) > absf(middle.x):
			middle.x = point.x
	middle.x -= signf(middle.x) * room
	middle += axis * (rest * thigh.position_offset - middle).dot(axis)
	shape.bone_name = thigh.bone_name
	_place(shape, rest, middle, axis)
	shape.radius = room - shirt.joint_radius + shirt_legroom
	shape.height = thigh.height - (thigh.radius - shape.radius) * 2.0


## Lays the hips' shape across, from one leg to the other, filling the shirt from front to back.
func _shape_hips(skeleton: Skeleton3D) -> void:
	var hips: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone(HIPS))
	var left: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone(&"LeftUpperLeg")).origin
	var ring: PackedVector3Array = _ring(skeleton, SHIRT, "L", 1) + _ring(skeleton, SHIRT, "R", 1)
	hips_shape.bone_name = HIPS
	_place(hips_shape, hips, Vector3(0.0, left.y, _middle_depth(ring)), Vector3.RIGHT)
	hips_shape.radius = _depth(ring, Vector3.UP) * 0.5 - shirt.joint_radius
	hips_shape.height = (absf(left.x) * 0.5 + hips_shape.radius) * 2.0


## How far (m) `ring` reaches from front to back, across `axis`.
func _depth(ring: PackedVector3Array, axis: Vector3) -> float:
	var ahead: Vector3 = (Vector3.BACK - axis * axis.z).normalized()
	var front: float = -INF
	var back: float = INF
	for point in ring:
		front = maxf(front, point.dot(ahead))
		back = minf(back, point.dot(ahead))
	return front - back


func _middle_depth(ring: PackedVector3Array) -> float:
	var front: float = -INF
	var back: float = INF
	for point in ring:
		front = maxf(front, point.z)
		back = minf(back, point.z)
	return (front + back) * 0.5


## Puts `shape` at `middle`, along `axis` (in the skeleton's space), on the bone resting at `rest`.
func _place(
	shape: SpringBoneCollisionCapsule3D, rest: Transform3D, middle: Vector3, axis: Vector3
) -> void:
	shape.position_offset = rest.affine_inverse() * middle
	shape.rotation_offset = (
		rest.basis.get_rotation_quaternion().inverse() * Quaternion(Vector3.UP, axis)
	)


## Where the `joint` of every chain of `part` rests, all around the limb.
func _ring(skeleton: Skeleton3D, part: StringName, side: String, joint: int) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for chain in _chain_count(skeleton, part, side):
		var bone: int = skeleton.find_bone(CHAIN_NAME % [part, chain, joint, side])
		ring.append(skeleton.get_bone_global_rest(bone).origin)
	return ring


func _center(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for point in points:
		sum += point
	return sum / points.size()


func _chain_count(skeleton: Skeleton3D, part: StringName, side: String) -> int:
	var count: int = 0
	while skeleton.find_bone(CHAIN_NAME % [part, count, 0, side]) != -1:
		count += 1
	return count


func _joints(skeleton: Skeleton3D, part: StringName, side: String) -> int:
	var count: int = 0
	while skeleton.find_bone(CHAIN_NAME % [part, 0, count, side]) != -1:
		count += 1
	return count
