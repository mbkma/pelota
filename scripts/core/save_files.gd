## Where the game keeps its saved matches, tournaments and seasons. The tests use a folder of their
## own, so that they leave the player's saves alone (see TestRunner).
class_name SaveFiles
extends RefCounted

static var folder: String = "user://"


static func path(file_name: String) -> String:
	return folder.path_join(file_name)


## The resource saved as `file_name`, read anew from the disk; null if there is none, or if it
## needs mods that are not loaded (see missing_mods).
static func load_resource(file_name: String) -> Resource:
	if not ResourceLoader.exists(path(file_name)) or missing_mods(file_name):
		return null
	return ResourceLoader.load(path(file_name), "", ResourceLoader.CACHE_MODE_IGNORE)


## The ids of the mods the game saved as `file_name` needs and that are not loaded.
static func missing_mods(file_name: String) -> PackedStringArray:
	return Mods.missing_for(path(file_name))


static func save_resource(resource: Resource, file_name: String) -> void:
	var error: Error = ResourceSaver.save(resource, path(file_name))
	assert(error == OK, "Could not save %s: %s" % [file_name, error_string(error)])


static func delete(file_name: String) -> void:
	if FileAccess.file_exists(path(file_name)):
		DirAccess.remove_absolute(path(file_name))
