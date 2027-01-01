## Hangs the loose hems of the player's shirt, sleeves and shorts from the bones the bodies have
## along them (see pelota-files/tools/blender/cloth_fit.py): they fall down, swing with the body and
## lie on it. So does the ponytail of a ball girl. The collision capsules under this node are the
## parts of the body, each as big as the BodyCapsule of its name that was measured on the player.
## Comes last of the skeleton modifiers, as the cloth lies on the pose the body ends up in.
class_name ClothBones
extends SpringBoneSimulator3D

const SHIRT: StringName = &"shirt"
const SHORTS: StringName = &"shorts"
const SLEEVE: StringName = &"sleeve"
const PONYTAIL: StringName = &"tail"
## A chain of cloth bones: cloth_<part>_<chain>_<joint>.<side>
const CHAIN_NAME: String = "cloth_%s_%d_%d.%s"
const SIDES: Array[String] = ["L", "R"]

@export var shirt: ClothHang
@export var shorts: ClothHang
@export var sleeves: ClothHang
@export var ponytail: ClothHang
## The parts of the body each piece lies on
@export var under_shirt: Array[SpringBoneCollisionCapsule3D] = []
@export var under_shorts: Array[SpringBoneCollisionCapsule3D] = []
@export var under_left_sleeve: Array[SpringBoneCollisionCapsule3D] = []
@export var under_right_sleeve: Array[SpringBoneCollisionCapsule3D] = []
@export var under_ponytail: Array[SpringBoneCollisionCapsule3D] = []


## Moves to the body of `skeleton` and hangs its cloth.
func hang_on(skeleton: Skeleton3D) -> void:
	# Before the move: the new body may not have the bones of the last one (sleeves)
	clear_settings()
	reparent(skeleton, false)
	var body: Dictionary = skeleton.get_meta(BodyCapsule.META, {})
	for shape: SpringBoneCollisionCapsule3D in find_children("*", "SpringBoneCollisionCapsule3D"):
		_place(skeleton, shape, body[shape.name])
	for side: String in SIDES:
		_hang(skeleton, SHIRT, side, shirt, under_shirt)
		_hang(skeleton, SHORTS, side, shorts, under_shorts)
		_hang(skeleton, PONYTAIL, side, ponytail, under_ponytail)
		_hang(
			skeleton,
			SLEEVE,
			side,
			sleeves,
			under_left_sleeve if side == "L" else under_right_sleeve
		)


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


## Makes `shape` the part `capsule` of the body.
func _place(
	skeleton: Skeleton3D, shape: SpringBoneCollisionCapsule3D, capsule: BodyCapsule
) -> void:
	var rest: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone(capsule.bone))
	var way: Vector3 = capsule.to - capsule.from
	shape.bone_name = capsule.bone
	shape.position_offset = rest.affine_inverse() * ((capsule.from + capsule.to) * 0.5)
	shape.rotation_offset = (
		rest.basis.get_rotation_quaternion().inverse() * Quaternion(Vector3.UP, way.normalized())
	)
	shape.radius = capsule.radius
	shape.height = way.length() + capsule.radius * 2.0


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
