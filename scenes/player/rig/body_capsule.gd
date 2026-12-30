## A part of the player's body as the cloth on it feels it (see ClothBones): a capsule from one
## point to another (m, in the skeleton's rest pose), moving with a bone. Measured from the skin
## when a body is imported.
class_name BodyCapsule
extends Resource

## Metadata of a body's skeleton with its capsules, by name
const META: StringName = &"body_capsules"
## Share of its skin a limb is as thick as: some of it presses into the cloth
const LIMB_SHARE: float = 0.55

@export var bone: StringName
@export var from: Vector3
@export var to: Vector3
@export var radius: float


## The capsules of the body with `skeleton` whose skin has the vertices `skin`: the hips, the belly
## and the waist lying across, both sides of the seat, the thighs and the arms.
static func measured(skeleton: Skeleton3D, skin: PackedVector3Array) -> Dictionary:
	var capsules: Dictionary = {}
	var hip: Vector3 = _joint(skeleton, &"LeftUpperLeg")
	var waist: float = _joint(skeleton, &"LowerChest").y
	capsules[&"Hips"] = _across(skin, &"Hips", hip.y - 0.04, true)
	capsules[&"Belly"] = _across(skin, &"Hips", lerpf(hip.y, waist, 0.6), false)
	capsules[&"Waist"] = _across(skin, &"LowerChest", waist + 0.05, false)
	for side: String in ["Left", "Right"]:
		var sign_x: float = 1.0 if side == "Left" else -1.0
		capsules[StringName(side + "Seat")] = _seat(skin, hip, sign_x)
		capsules[StringName(side + "Thigh")] = _limb(
			skeleton, skin, StringName(side + "UpperLeg"), StringName(side + "LowerLeg"), 0.25, 0.5
		)
		capsules[StringName(side + "Arm")] = _limb(
			skeleton, skin, StringName(side + "UpperArm"), StringName(side + "LowerArm"), 0.35, 0.6
		)
	return capsules


static func _create(on: StringName, start: Vector3, end: Vector3, thick: float) -> BodyCapsule:
	var capsule := BodyCapsule.new()
	capsule.bone = on
	capsule.from = start
	capsule.to = end
	capsule.radius = thick
	return capsule


static func _joint(skeleton: Skeleton3D, bone_name: StringName) -> Vector3:
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone_name)).origin


## Across the trunk at `height`, out to its sides; `sideways` as thin as it is there.
static func _across(
	skin: PackedVector3Array, on: StringName, height: float, sideways: bool
) -> BodyCapsule:
	var front: float = -INF
	var back: float = INF
	var side: float = 0.0
	for point in skin:
		# No hand reaches in between
		if absf(point.y - height) < 0.02 and absf(point.x) < 0.24:
			side = maxf(side, absf(point.x))
			if absf(point.x) < 0.06:
				front = maxf(front, point.z)
				back = minf(back, point.z)
	var thick: float = (front - back) * (0.4 if sideways else 0.5)
	var middle: float = (front + back) * 0.5
	var reach: float = maxf(side - thick, 0.01)
	return _create(on, Vector3(-reach, height, middle), Vector3(reach, height, middle), thick)


## One side of the seat: against the point of it farthest back.
static func _seat(skin: PackedVector3Array, hip: Vector3, sign_x: float) -> BodyCapsule:
	var farthest := Vector3(0.0, 0.0, INF)
	for point in skin:
		var out: float = point.x * sign_x
		if out > 0.03 and out < 0.16 and point.y > hip.y - 0.14 and point.y < hip.y + 0.06:
			if point.z < farthest.z:
				farthest = point
	var thick: float = absf(hip.x) * 0.72
	var middle := Vector3(farthest.x, farthest.y, farthest.z + thick)
	# Up to the small of the back it gets flatter
	var top := Vector3(farthest.x * 0.8, hip.y + 0.05, middle.z + 0.012)
	return _create(&"Hips", top, middle, thick)


## Along the limb from the joint `bone_name` to `end`, as thick as its skin between the shares
## `first` and `last` of the way.
static func _limb(
	skeleton: Skeleton3D,
	skin: PackedVector3Array,
	bone_name: StringName,
	end: StringName,
	first: float,
	last: float
) -> BodyCapsule:
	var start: Vector3 = _joint(skeleton, bone_name)
	var way: Vector3 = _joint(skeleton, end) - start
	var around: Array[Vector3] = []
	var middle := Vector3.ZERO
	for point in skin:
		var along: float = (point - start).dot(way) / way.length_squared()
		if along > first and along < last:
			var off: Vector3 = point - (start + way * along)
			if off.length() < 0.14 and point.x * start.x > 0.0:
				around.append(off)
				middle += off
	middle /= maxi(around.size(), 1)
	var distances: Array[float] = []
	for off in around:
		distances.append((off - middle).length())
	distances.sort()
	var thick: float = distances[int(distances.size() * LIMB_SHARE)]
	return _create(bone_name, start + middle, start + way + middle, thick)
