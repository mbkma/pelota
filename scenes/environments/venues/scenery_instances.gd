@tool
## Draws the same mesh at many places, e.g. the trees around a small stadium.
class_name SceneryInstances
extends Node3D

@export var mesh: Mesh
## Where each stands (x, z), how big it is (z) and how far it is turned (w, radians)
@export var places := PackedVector4Array()
## Whether it stands at the court, where the probes of the baked light are
@export var is_at_court: bool = false


func _ready() -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = places.size()
	for i in places.size():
		var place: Vector4 = places[i]
		var turned := Basis(Vector3.UP, place.w).scaled(Vector3.ONE * place.z)
		multimesh.set_instance_transform(i, Transform3D(turned, Vector3(place.x, 0.0, place.y)))
		# No two trees are the same green.
		var shade: float = 0.82 + 0.36 * fposmod(place.w * 7.3, 1.0)
		multimesh.set_instance_color(i, Color(shade, shade, shade * 0.95))
	var instances := MultiMeshInstance3D.new()
	instances.multimesh = multimesh
	# Out in the open the sky lights them.
	instances.gi_mode = (
		GeometryInstance3D.GI_MODE_DYNAMIC if is_at_court else GeometryInstance3D.GI_MODE_DISABLED
	)
	add_child(instances)
