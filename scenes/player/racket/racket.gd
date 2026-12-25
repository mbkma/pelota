## Tennis racket: frame and strings, textured by a racket design.
class_name Racket
extends MeshInstance3D

## Surfaces of the racket mesh
const STRINGS_SURFACE: int = 0
const FRAME_SURFACE: int = 1

## Middle of the strings, where the racket should meet the ball: x across the racket (which is the
## same on both sides of it), y toward the tip, z off the strings
@export var sweet_spot: Marker3D
## Bottom end of the handle, on its axis
@export var butt: Marker3D
## Material of the frame, which a design sets the textures of
@export var frame_material: ShaderMaterial


## Shows the frame and strings of `design`.
func show_design(design: RacketDesign) -> void:
	var frame: ShaderMaterial = frame_material.duplicate()
	frame.set_shader_parameter("front_texture", design.frame_texture)
	frame.set_shader_parameter("back_texture", design.frame_back_texture)
	set_surface_override_material(FRAME_SURFACE, frame)
	var strings: StandardMaterial3D = mesh.surface_get_material(STRINGS_SURFACE).duplicate()
	strings.albedo_texture = design.strings_texture
	strings.albedo_color = Color.WHITE
	set_surface_override_material(STRINGS_SURFACE, strings)
