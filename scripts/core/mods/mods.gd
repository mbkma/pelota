## The mods of the player: zip files, or folders while they are being made, in user://mods. They
## are loaded before the rest of the game (this is the first autoload), so that whatever the game
## loads later already has their pictures and sounds: turning one on or off needs a new start.
##
## A mod holds only data (see ModArchive) and runs no code: the game reads it, checks every value
## and makes its own resources from it. One with a mistake is left out.
extends Node

const SECTION: StringName = &"Mods"
## The mod being loaded; still there at the next start if the game crashed over it
const LOADING_KEY: StringName = &"__loading"
## Resources of a mod have paths like "mod://id/players/name": saved games name them by these.
const PATH_PREFIX: String = "mod://"
## Loaded only when it is needed: it uses much of the game, and the replaced pictures and sounds
## have to be there before.
const CONTENT_SCRIPT: String = "res://scripts/core/mods/mod_content.gd"

## Where the mods are, and where pack() puts the finished ones; the tests use others.
var folder: String = "user://mods"
var packed_folder: String = "user://mods_packed"
## All mods in the folder, by name
var all: Array[Mod] = []
## What the loaded mods add: PlayerData, RacketDesign and Venue resources (not named here, see
## CONTENT_SCRIPT) and languages
var players: Array[Resource] = []
var rackets: Array[Resource] = []
var venues: Array[Resource] = []
var languages: PackedStringArray = []
## The mod that was turned off as the game crashed while loading it, "" if none was
var crashed_mod: String = ""

## Keeps what the mods made and changed: the game would load its own again.
var _loaded: Array[RefCounted] = []
## The mods being loaded
var _readers: Dictionary[Mod, ModReader] = {}
## The loaded mods that change the gameplay, with a hash of what they change (see fingerprint)
var _gameplay_hashes: PackedStringArray = []


func _init() -> void:
	_turn_off_crashed_mod()
	scan()
	_apply_replacements()


## By now the scripts of all autoloads are there. The mods' content needs them, and the game's data
## (see GlobalGameData), which is the next to get ready, needs the content.
func _ready() -> void:
	_load_contents()


## Reads anew which mods are in the folder.
func scan() -> void:
	var loaded: Dictionary[String, String] = {}
	for mod in all:
		if mod.is_loaded:
			loaded[mod.info.id] = mod.stamp
	all.clear()
	DirAccess.make_dir_recursive_absolute(folder)
	var paths: PackedStringArray = []
	for sub_folder in DirAccess.get_directories_at(folder):
		if not sub_folder.begins_with("."):
			paths.append(folder.path_join(sub_folder))
	for file in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() == "zip":
			paths.append(folder.path_join(file))
	for path in paths:
		var mod: Mod = Mod.open(path)
		if mod.errors.is_empty() and find(mod.info.id):
			mod.errors.append("There is another mod with the id '%s'." % mod.info.id)
		if mod.errors.is_empty():
			mod.is_enabled = PlayerConfig.get_config(SECTION, mod.info.id, false) == true
			mod.is_loaded = loaded.get(mod.info.id) == mod.stamp
		all.append(mod)
	all.sort_custom(
		func(a: Mod, b: Mod) -> bool: return a.title().naturalnocasecmp_to(b.title()) < 0
	)


## The mod with `id` in the folder, null if there is none.
func find(id: String) -> Mod:
	for mod in all:
		if mod.info.id == id and mod.errors.is_empty():
			return mod
	return null


## Turns `mod` on or off, from the next start on. Only one without mistakes can be turned on.
func set_enabled(mod: Mod, enabled: bool) -> void:
	if enabled:
		examine(mod)
	mod.is_enabled = enabled and mod.errors.is_empty()
	PlayerConfig.set_config(SECTION, mod.info.id, mod.is_enabled)


## Looks the whole mod through without changing the game: notes its mistakes and what is in it.
func examine(mod: Mod) -> void:
	if not mod.errors.is_empty() or mod.summary:
		return
	var reader := ModReader.new(mod.archive)
	var replaced: int = ModReplacements.new(reader).count()
	var content: RefCounted = _read_content(mod, reader)
	mod.errors = reader.errors
	mod.summary = content.summary()
	if replaced > 0:
		var text: String = "%s: %d" % [tr("Replaced pictures and sounds"), replaced]
		mod.summary = "  |  ".join([mod.summary, text]) if mod.summary else text
	mod.archive.close()


## Takes the zip `path` into the folder, in place of an older version, and turns it on. Returns the
## mod; if it has errors nothing was done.
func install(path: String) -> Mod:
	var mod: Mod = Mod.open(path)
	examine(mod)
	var old: Mod = find(mod.info.id)
	if mod.archive.is_folder:
		mod.errors.append("This is a folder. Put it into the mods folder yourself.")
	elif old and old.archive.is_folder:
		mod.errors.append("There is a folder with this mod in the mods folder.")
	if not mod.errors.is_empty():
		return mod
	var result: Error = _put_in_folder(mod, old)
	if result != OK:
		mod.errors.append("The file could not be copied: %s." % error_string(result))
		return mod
	PlayerConfig.set_config(SECTION, mod.info.id, true)
	scan()
	return find(mod.info.id)


## Moves the mod's file or folder to the trash. Returns whether that worked.
func remove(mod: Mod) -> bool:
	var path: String = ProjectSettings.globalize_path(mod.archive.path)
	if OS.move_to_trash(path) != OK:
		return false
	if mod.errors.is_empty():
		PlayerConfig.erase_section_key(SECTION, mod.info.id)
	scan()
	return true


## Packs the folder of `mod` into a zip to pass on. Returns its path, "" if that did not work.
func pack(mod: Mod) -> String:
	examine(mod)
	if not mod.errors.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(packed_folder)
	var path: String = packed_folder.path_join("%s-%s.zip" % [mod.info.id, mod.info.version])
	if mod.archive.pack(path) != OK or not Mod.open(path).errors.is_empty():
		return ""
	return path


## Whether other mods are turned on than are loaded.
func needs_restart() -> bool:
	return all.any(func(mod: Mod) -> bool: return mod.is_enabled != mod.is_loaded)


func restart() -> void:
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()


## Stands for everything in the loaded mods that changes how a match is played, "" without any:
## in an online match it has to be the same on both sides.
func fingerprint() -> String:
	return "\n".join(_gameplay_hashes).sha256_text() if _gameplay_hashes else ""


## The ids of the mods that `file`, a saved game, needs and that are not loaded.
func missing_for(file: String) -> PackedStringArray:
	var missing: PackedStringArray = []
	if not FileAccess.file_exists(file):
		return missing
	for dependency in ResourceLoader.get_dependencies(file):
		var at: int = dependency.find(PATH_PREFIX)
		if at < 0 or ResourceLoader.has_cached(dependency.substr(at)):
			continue
		var id: String = dependency.substr(at + PATH_PREFIX.length()).get_slice("/", 0)
		if id not in missing:
			missing.append(id)
	return missing


## Whether `resource` is one a mod has added.
static func has_made(resource: Resource) -> bool:
	return resource.resource_path.begins_with(PATH_PREFIX)


## Copies the zip of `mod` into the folder; the `old` one goes only once the new one is there.
func _put_in_folder(mod: Mod, old: Mod) -> Error:
	var target: String = folder.path_join(mod.info.id + ".zip")
	if mod.archive.path == target:
		return OK
	var copy: String = target + ".new"
	var result: Error = DirAccess.copy_absolute(mod.archive.path, copy)
	if result == OK:
		result = DirAccess.rename_absolute(copy, target)
	if result != OK:
		DirAccess.remove_absolute(copy)
	elif old and old.archive.path != target:
		result = DirAccess.remove_absolute(old.archive.path)
	return result


func _turn_off_crashed_mod() -> void:
	crashed_mod = str(PlayerConfig.get_config(SECTION, LOADING_KEY, ""))
	if crashed_mod:
		PlayerConfig.set_config(SECTION, crashed_mod, false)
		PlayerConfig.erase_section_key(SECTION, LOADING_KEY)


## The mods that are turned on, in the order of their ids, which is the same on every computer
func _enabled() -> Array[Mod]:
	var enabled: Array[Mod] = all.filter(func(mod: Mod) -> bool: return mod.is_enabled)
	enabled.sort_custom(func(a: Mod, b: Mod) -> bool: return a.info.id < b.info.id)
	return enabled


## Puts the pictures and sounds of the mods in place, before the game loads its own.
func _apply_replacements() -> void:
	for mod in _enabled():
		PlayerConfig.set_config(SECTION, LOADING_KEY, mod.info.id)
		_readers[mod] = ModReader.new(mod.archive)
		var replacements := ModReplacements.new(_readers[mod])
		if _readers[mod].errors.is_empty():
			replacements.apply()
			_loaded.append(replacements)


## Puts everything else into the game.
func _load_contents() -> void:
	for mod: Mod in _readers:
		PlayerConfig.set_config(SECTION, LOADING_KEY, mod.info.id)
		if _readers[mod].errors.is_empty():
			_load_content(mod, _readers[mod])
		mod.archive.close()
		mod.errors = _readers[mod].errors
		mod.is_loaded = mod.errors.is_empty()
		mod.is_enabled = mod.is_loaded
		for error in mod.errors:
			push_warning("Mod %s: %s" % [mod.info.id, error])
	if _readers:
		_readers.clear()
		PlayerConfig.erase_section_key(SECTION, LOADING_KEY)


func _load_content(mod: Mod, reader: ModReader) -> void:
	var content: RefCounted = _read_content(mod, reader)
	if not reader.errors.is_empty():
		return
	content.apply()
	_loaded.append(content)
	players.append_array(content.players)
	rackets.append_array(content.rackets)
	venues.append_array(content.venues)
	languages.append_array(content.languages)
	var gameplay_hash: String = content.gameplay_hash()
	if gameplay_hash:
		_gameplay_hashes.append("%s %s" % [mod.info.id, gameplay_hash])


## The ModContent of `mod`
static func _read_content(mod: Mod, reader: ModReader) -> RefCounted:
	return load(CONTENT_SCRIPT).new(reader, PATH_PREFIX + mod.info.id + "/")
