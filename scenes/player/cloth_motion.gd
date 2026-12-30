## Lets the player's clothes and hair lag behind the body: each frame it works out how far their
## loose ends swing (a damped spring pulled by the body's acceleration and by the air it runs
## through). The hems are pulled by it (see ClothBones), the hair is bent in its shader (see
## cloth_sway.gdshaderinc).
class_name ClothMotion
extends Node

const SWAY_PARAMETER: StringName = &"sway"
## The hips as the cloth feels them: the bone whose motion pulls at it
const BODY_BONE: StringName = &"Hips"
## A jump farther than this (m) in one frame puts the player somewhere else.
const MAX_JUMP: float = 0.5

@export var model: Model
## Body mesh slots with loose ends (see Model), and how far (m) those swing at most
@export var slots: Dictionary[StringName, float] = {
	&"Hair": 0.018,
}
@export var cloth_bones: ClothBones
## Pull on the hems (see ClothBones) for each meter they swing, and the farthest swing (m)
@export_range(0.0, 60.0, 0.5) var hem_pull: float = 0.7
@export_range(0.0, 0.2, 0.005) var hem_swing: float = 0.045
## How stiff the cloth is (1/s²) and how fast its swinging dies down (1/s)
@export_range(10.0, 1000.0, 5.0) var stiffness: float = 190.0
@export_range(0.5, 40.0, 0.5) var damping: float = 9.0
## Pull (m/s²) of the air for each m/s the player moves
@export_range(0.0, 5.0, 0.1) var air_drag: float = 1.3
## Share of the body's acceleration the cloth lags behind by
@export_range(0.0, 1.0, 0.05) var inertia: float = 0.35

## How far the loose ends are off the body (m), and how fast they move (m/s)
var _offset: Vector3 = Vector3.ZERO
var _speed: Vector3 = Vector3.ZERO
var _previous_position: Vector3 = Vector3.INF
var _previous_velocity: Vector3 = Vector3.ZERO


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var skeleton: Skeleton3D = model.get_skeleton()
	var hips: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(BODY_BONE))
	var position: Vector3 = model.get_seen_transform() * hips.origin
	if position.distance_to(_previous_position) > MAX_JUMP:
		_previous_position = position
		_previous_velocity = Vector3.ZERO
		_offset = Vector3.ZERO
		_speed = Vector3.ZERO
	var velocity: Vector3 = (position - _previous_position) / delta
	var acceleration: Vector3 = ((velocity - _previous_velocity) / delta).limit_length(40.0)
	_previous_position = position
	_previous_velocity = velocity

	var pull: Vector3 = -acceleration * inertia - velocity * air_drag
	# Solved for the end of the step, so it stays stable at any frame rate
	_speed = (
		(_speed + (pull - _offset * stiffness) * delta)
		/ (1.0 + damping * delta + stiffness * delta * delta)
	)
	_offset += _speed * delta
	var sway: Vector3 = skeleton.global_basis.orthonormalized().inverse() * _offset
	cloth_bones.pull(sway.limit_length(hem_swing) * hem_pull)
	for slot in slots:
		var mesh: MeshInstance3D = model.get_slot_mesh(slot)
		if mesh:
			mesh.set_instance_shader_parameter(SWAY_PARAMETER, sway.limit_length(slots[slot]))
