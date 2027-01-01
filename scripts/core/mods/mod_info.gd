## What a mod says about itself in its mod.json.
class_name ModInfo
extends RefCounted

## The id names the mod's file and is part of the saved games that use it.
const ID_PATTERN: String = "^[a-z0-9][a-z0-9_-]{2,39}$"
const VERSION_PATTERN: String = "^[0-9A-Za-z][0-9A-Za-z.+-]{0,19}$"
## Version of the mods' format; raised when older games cannot read newer mods any more
const FORMAT: int = 1

var id: String = ""
var name: String = ""
var version: String = ""
var author: String = ""
var description: String = ""
## Web page of the mod, always https; may be empty
var homepage: String = ""


## Reads the mod.json; mistakes in it are noted by `reader`.
static func read(reader: ModReader) -> ModInfo:
	var info := ModInfo.new()
	var values: Dictionary = reader.read_json(ModArchive.MANIFEST)
	var fields := ModFields.new(reader, values, ModArchive.MANIFEST)
	info.id = fields.text("id", "", 40)
	info.name = fields.text("name", "", 60)
	info.version = fields.text("version", "1.0", 20)
	info.author = fields.text("author", "", 60)
	info.description = fields.text("description", "", 1000)
	info.homepage = fields.text("homepage", "", 200)
	var game_version: String = fields.text("game_version", "", 20)
	var format: int = fields.whole("format", FORMAT, 1, 1000)
	fields.refuse_others()
	if not reader.errors.is_empty():
		return info
	if not RegEx.create_from_string(ID_PATTERN).search(info.id):
		fields.refuse("id", "has to be 3 to 40 small letters, digits, - and _")
	if info.name.is_empty():
		fields.refuse("name", "is missing")
	if not RegEx.create_from_string(VERSION_PATTERN).search(info.version):
		fields.refuse("version", "has to be like 1.0")
	if not info.homepage.is_empty() and not info.homepage.begins_with("https://"):
		fields.refuse("homepage", "has to begin with https://")
	if format > FORMAT or GameVersion.is_newer(game_version, GameVersion.current()):
		reader.errors.append("This mod needs a newer version of the game.")
	return info
