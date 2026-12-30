@tool
## A racket bag, the one that goes with a racket (see RacketDesign.bag_texture). Pick the racket in
## the inspector; on a player's bench the stadium gives it the player's.
class_name TennisBag
extends MeshInstance3D

@export var design: RacketDesign:
	set(value):
		design = value
		if is_node_ready():
			_show_design()


func _ready() -> void:
	_show_design()


func _show_design() -> void:
	if design and design.bag_texture:
		var material: ShaderMaterial = material_override
		material.set_shader_parameter(&"paint_texture", design.bag_texture)
