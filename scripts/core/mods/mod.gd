## A mod in the player's mods folder: what it is, whether it is turned on, and what is wrong with
## it.
class_name Mod
extends RefCounted

var archive: ModArchive
var info: ModInfo
## Mistakes in the mod, for its author; with one it is not loaded.
var errors: PackedStringArray = []
## Whether it is to be loaded at the next start
var is_enabled: bool = false
## Whether it was loaded at this start
var is_loaded: bool = false
## Tells a newer file of the same mod from the one that was loaded
var stamp: String = ""
## What is in it, once it was looked through (see Mods.examine)
var summary: String = ""


## The mod in the zip or folder `path`, whose mod.json has been read but nothing else.
static func open(path: String) -> Mod:
	var mod := Mod.new()
	mod.archive = ModArchive.open(path)
	var reader := ModReader.new(mod.archive)
	mod.info = ModInfo.read(reader)
	mod.errors = reader.errors
	mod.archive.close()
	mod.stamp = "%s %d" % [path, FileAccess.get_modified_time(path)]
	return mod


## Its name, or its file's if it has none
func title() -> String:
	return info.name if info.name else archive.path.get_file()
