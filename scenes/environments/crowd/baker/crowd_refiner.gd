## Refines the baked crowd characters (see CrowdBaker): levels of detail made in Blender instead of
## Godot's automatic ones, which tear faces and clothes apart at few triangles, caps, the brightness
## of the clothes' textures, and clips moved so that the spectators really sit on their seats. It
## runs in two steps around make_crowd_levels.py of the pelota-files repository:
##
##     godot --headless --path . -s res://scenes/environments/crowd/baker/crowd_refiner.gd \
##         -- export <work folder>
##     blender -b -P ../pelota-files/tools/blender/make_crowd_levels.py -- <work folder> 1 2 3 ...
##     godot --headless --path . -s res://scenes/environments/crowd/baker/crowd_refiner.gd \
##         -- import <work folder>
##
## A refined character keeps no more detail than NEAR_TRIANGLES, which looks the same as the full
## mesh even in the crowd shots. So refine freshly baked characters, not refined ones again.
class_name CrowdRefiner
extends SceneTree

const CHARACTER_DIR: String = "res://scenes/environments/crowd/characters/"
const CHARACTER_COUNT: int = 9
## Most triangles of the most detailed level kept
const NEAR_TRIANGLES: int = 15000
## How far (m) the surface of each level below it is off, roughly: a level is drawn once that is
## less than the pixels the mesh detail setting allows
const LEVEL_ERRORS: PackedFloat32Array = [0.004, 0.008, 0.017, 0.032, 0.06]
## Columns of a level's arrays in the work files, in their order; the triangles follow
const VERTEX_ARRAYS: Array[Mesh.ArrayType] = [
	Mesh.ARRAY_VERTEX,
	Mesh.ARRAY_NORMAL,
	Mesh.ARRAY_TEX_UV,
	Mesh.ARRAY_TEX_UV2,
	Mesh.ARRAY_CUSTOM0,
	Mesh.ARRAY_CUSTOM1,
]


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	for number in range(1, CHARACTER_COUNT + 1):
		if arguments[0] == "export":
			_export(number, arguments[1])
		else:
			_import(number, arguments[1])
	quit()


static func _character_path(number: int) -> String:
	return CHARACTER_DIR + "crowd_character_%d.res" % number


func _export(number: int, folder: String) -> void:
	var character: CrowdCharacter = load(_character_path(number))
	var material: ShaderMaterial = character.get_material()
	var bones: Image = (material.get_shader_parameter("bone_texture") as Texture2D).get_image()
	bones.convert(Image.FORMAT_RGBAF)
	var arrays: Array = character.mesh.surface_get_arrays(0)
	var near: Array = character.get_mesh(NEAR_TRIANGLES).surface_get_arrays(0)
	var file := FileAccess.open("%s/c%d.bin" % [folder, number], FileAccess.WRITE)
	for type in VERTEX_ARRAYS:
		_store(file, arrays[type].to_byte_array())
	_store(file, arrays[Mesh.ARRAY_INDEX].to_byte_array())
	_store(file, near[Mesh.ARRAY_INDEX].to_byte_array())
	_store(file, bones.get_data())
	var atlas: Image = (material.get_shader_parameter("atlas") as Texture2D).get_image()
	atlas.decompress()
	atlas.save_png("%s/c%d.png" % [folder, number])
	var clips: Array[PackedInt32Array] = []
	var starts: PackedFloat32Array = material.get_shader_parameter("clip_start")
	var frames: PackedFloat32Array = material.get_shader_parameter("clip_frames")
	for clip in starts.size():
		clips.append(PackedInt32Array([roundi(starts[clip]), roundi(frames[clip])]))
	var info := FileAccess.open("%s/c%d.json" % [folder, number], FileAccess.WRITE)
	info.store_string(JSON.stringify({"clips": clips}))


static func _store(file: FileAccess, data: PackedByteArray) -> void:
	file.store_64(data.size())
	file.store_buffer(data)


func _import(number: int, folder: String) -> void:
	var character: CrowdCharacter = load(_character_path(number))
	var material: ShaderMaterial = character.get_material()
	var info: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("%s/levels%d.json" % [folder, number])
	)
	var file := FileAccess.open("%s/levels%d.bin" % [folder, number], FileAccess.READ)
	# All levels share the vertex arrays, each with vertices of its own.
	var data: Array[PackedByteArray] = []
	for type in VERTEX_ARRAYS:
		data.append(PackedByteArray())
	var levels: Array[PackedInt32Array] = []
	for level in int(info["levels"]):
		var first: int = roundi(data[0].size() / 12.0)
		for i in VERTEX_ARRAYS.size():
			data[i].append_array(file.get_buffer(file.get_64()))
		var triangles: PackedInt32Array = file.get_buffer(file.get_64()).to_int32_array()
		for i in triangles.size():
			triangles[i] += first
		levels.append(triangles)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data[0].to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = data[1].to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV] = data[2].to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV2] = data[3].to_vector2_array()
	arrays[Mesh.ARRAY_CUSTOM0] = data[4].to_float32_array()
	arrays[Mesh.ARRAY_CUSTOM1] = data[5].to_float32_array()
	arrays[Mesh.ARRAY_INDEX] = levels[0]
	var less_detailed: Dictionary = {}
	for i in range(1, levels.size()):
		less_detailed[LEVEL_ERRORS[i - 1]] = levels[i]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES, arrays, [], less_detailed, CrowdCharacter.custom_format_flags()
	)
	mesh.surface_set_material(0, material)
	mesh.custom_aabb = character.mesh.custom_aabb

	var old_bones: Texture2D = material.get_shader_parameter("bone_texture")
	var bones := Image.create_from_data(
		old_bones.get_width(),
		old_bones.get_height(),
		false,
		Image.FORMAT_RGBAF,
		FileAccess.get_file_as_bytes("%s/bones%d.bin" % [folder, number])
	)
	# Half precision places a vertex to half a millimeter.
	bones.convert(Image.FORMAT_RGBAH)
	material.set_shader_parameter("bone_texture", ImageTexture.create_from_image(bones))
	var brightness: Array = info["brightness"]
	material.set_shader_parameter(
		"part_brightness", Vector3(brightness[0], brightness[1], brightness[2])
	)
	material.set_shader_parameter("cap_middle", _vector(info["cap_middle"]))
	material.set_shader_parameter("cap_size", _vector(info["cap_size"]))
	material.set_shader_parameter("can_wear_cap", info["can_wear_cap"])
	character.mesh = mesh
	var error: Error = ResourceSaver.save(
		character, _character_path(number), ResourceSaver.FLAG_COMPRESS
	)
	assert(error == OK, "Could not save character %d: %s" % [number, error_string(error)])
	print("refined character ", number)


static func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])
