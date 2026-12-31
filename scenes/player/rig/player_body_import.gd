## Post-import script of the player bodies (see pelota-files/tools/blender/generate_players.py): a
## rig retargeted to the Pelota skeleton profile (see mpfb_bone_map.tres) with its meshes named by
## slot. Adds the attachments the player model hangs the racket, the sweat drops and the ball held
## for the serve on, gives the garments their rest positions for the logos and the sweat patches,
## and measures the body the cloth lies on (see BodyCapsule).
@tool
extends EditorScenePostImport

## Mesh slots every body has (see Model); some also have Eyebrows, a Beard, a Cap, a Collar
## or a Necklace
const SLOTS: Array[StringName] = [
	&"Body",
	&"Eyes",
	&"Eyelashes",
	&"Hair",
	&"Shirt",
	&"Shorts",
	&"Socks",
	&"Shoes",
	&"Headband",
	&"WristbandLeft",
	&"WristbandRight",
]
## Mesh slots that get their rest positions
const REST_POSITION_SLOTS: Array[StringName] = [
	&"Body",
	&"Shirt",
	&"Shorts",
	&"Socks",
	&"Shoes",
	&"Cap",
	&"Headband",
]
## The garments whose vertex colors say where the skin is under them (see cloth_fit.py)
const CLOTH_SLOTS: Array[StringName] = [&"Shirt", &"Shorts"]
## Height (m) of the head bone of the default body: the rest positions of every body are scaled to
## it, so the logos and the sweat patches lie on the same parts of every garment
const REFERENCE_HEAD_HEIGHT: float = 1.683
## Attachments added to the skeleton, by the bone they follow
const ATTACHMENTS: Dictionary[StringName, StringName] = {
	&"RacketAttachment": &"RacketGrip",
	&"HeadAttachment": &"Head",
	&"TossAttachment": &"LeftHand",
}


func _post_import(scene: Node) -> Object:
	var skeleton: Skeleton3D = scene.get_node("%GeneralSkeleton")
	for slot in SLOTS:
		assert(_find_mesh(scene, slot) != null, "The body has no %s mesh" % slot)
	for attachment_name in ATTACHMENTS:
		var bone: StringName = ATTACHMENTS[attachment_name]
		assert(skeleton.find_bone(bone) != -1, "The skeleton has no %s bone" % bone)
		var attachment := BoneAttachment3D.new()
		attachment.name = attachment_name
		attachment.bone_name = bone
		skeleton.add_child(attachment)
		attachment.owner = scene
		attachment.unique_name_in_owner = true
	var head_height: float = skeleton.get_bone_global_rest(skeleton.find_bone(&"Head")).origin.y
	for slot in REST_POSITION_SLOTS:
		var garment: MeshInstance3D = _find_mesh(scene, slot)
		if garment:
			garment.mesh = _with_rest_positions(
				garment.mesh, REFERENCE_HEAD_HEIGHT / head_height, slot in CLOTH_SLOTS
			)
	var skin: Array = _find_mesh(scene, &"Body").mesh.surface_get_arrays(0)
	skeleton.set_meta(BodyCapsule.META, BodyCapsule.measured(skeleton, skin[Mesh.ARRAY_VERTEX]))
	return scene


func _find_mesh(scene: Node, slot: StringName) -> MeshInstance3D:
	return scene.find_child(slot, true, false) as MeshInstance3D


## `mesh` with each vertex's rest position, scaled by `scale`, also in CUSTOM0, for the logos (see
## kit.gdshader) and the sweat and dirt on it (see exertion.gdshaderinc), which have to follow the
## cloth when the player moves. With `is_cloth`, the directions away from the skin in its colors are
## turned into the tangent space of the cloth, so that they move along, too. Keeps the less detailed
## levels of the import: a player far away, like a ball kid, is drawn with a tenth of the triangles.
func _with_rest_positions(mesh: ArrayMesh, scale: float, is_cloth: bool) -> ArrayMesh:
	var levels: ImporterMesh = ImporterMesh.from_mesh(mesh)
	var result := ArrayMesh.new()
	result.resource_name = mesh.resource_name
	for surface in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var rest := PackedFloat32Array()
		rest.resize(positions.size() * 4)
		for i in positions.size():
			rest[i * 4] = positions[i].x * scale
			rest[i * 4 + 1] = positions[i].y * scale
			rest[i * 4 + 2] = positions[i].z * scale
		arrays[Mesh.ARRAY_CUSTOM0] = rest
		if is_cloth:
			_turn_into_tangent_space(arrays)
		var flags: int = (
			(mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		)
		var less_detailed: Dictionary[float, PackedInt32Array] = {}
		for level in levels.get_surface_lod_count(surface):
			var size: float = levels.get_surface_lod_size(surface, level)
			less_detailed[size] = levels.get_surface_lod_indices(surface, level)
		result.add_surface_from_arrays(
			mesh.surface_get_primitive_type(surface), arrays, [], less_detailed, flags
		)
		result.surface_set_material(surface, mesh.surface_get_material(surface))
	return result


## Red and green of the colors of the surface `arrays`: from an octahedral map of a direction to its
## share along the tangent and the binormal.
func _turn_into_tangent_space(arrays: Array) -> void:
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	for i in colors.size():
		var color: Color = colors[i]
		var away: Vector3 = Vector3.octahedron_decode(Vector2(color.r, color.g))
		var tangent := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
		var binormal: Vector3 = normals[i].cross(tangent) * tangents[i * 4 + 3]
		colors[i] = Color(
			away.dot(tangent) * 0.5 + 0.5, away.dot(binormal) * 0.5 + 0.5, color.b, color.a
		)
	arrays[Mesh.ARRAY_COLOR] = colors
