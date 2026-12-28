## The blades of grass that stand up from a lawn court where the camera is close enough to see them:
## a patch that follows what the camera looks at (see grass_blades.gdshader). Hidden on the other
## surfaces and from afar, where a blade is smaller than a pixel.
class_name GrassBlades
extends MeshInstance3D

## Sheets the blades are made of, and half the size (m) of the patch
@export_range(2, 24) var sheets: int = 10
@export_range(1.0, 20.0, 0.5, "suffix:m") var radius: float = 7.0
## Size (m) of a pixel at the patch from which on the blades are not drawn
@export_range(0.001, 0.02, 0.0005, "suffix:m") var largest_pixel: float = 0.005


func _ready() -> void:
	mesh = _make_mesh()
	set_process(CourtSurface.current.type == CourtSurface.Type.GRASS)
	hide()


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera:
		return
	var from: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z
	# Where the camera looks at the ground, or the ground in front of it when it looks up
	var distance: float = -from.y / forward.y if forward.y < -0.02 else INF
	var pixel: float = (
		2.0 * tan(deg_to_rad(camera.fov) * 0.5) / get_viewport().get_visible_rect().size.y
	)
	distance = minf(distance, largest_pixel / pixel)
	var ahead: Vector3 = from + forward * distance
	visible = from.distance_to(Vector3(ahead.x, 0.0, ahead.z)) * pixel <= largest_pixel
	global_position = Vector3(ahead.x, 0.0, ahead.z)


## The sheets on top of each other, each with its height (0 to 1) in the vertex color.
func _make_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sheet in sheets:
		tool.set_color(Color((sheet + 0.5) / sheets, 0.0, 0.0))
		tool.set_normal(Vector3.UP)
		for corner: Vector2 in [
			Vector2(-1, -1),
			Vector2(1, -1),
			Vector2(1, 1),
			Vector2(-1, -1),
			Vector2(1, 1),
			Vector2(-1, 1)
		]:
			tool.add_vertex(Vector3(corner.x * radius, 0.0, corner.y * radius))
	return tool.commit()
