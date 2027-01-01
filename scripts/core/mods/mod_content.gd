## What a mod adds to the game and changes in it, made from its JSON files: players, rackets,
## venues, translations and the numbers of the gameplay. Making it changes nothing; apply() puts it
## into the game, and is only for a mod without mistakes.
class_name ModContent
extends RefCounted

## Folder of each kind of file
const PLAYERS: String = "players"
const RACKETS: String = "rackets"
const VENUES: String = "venues"
const TRANSLATIONS: String = "translations"
const TUNING: String = "tuning"
## What the kinds are called in the menu
const KIND_NAMES: Dictionary[String, String] = {
	PLAYERS: "Players",
	RACKETS: "Rackets",
	VENUES: "Venues",
	TRANSLATIONS: "Languages",
	TUNING: "Gameplay",
}

const FILE_NAME_PATTERN: String = "^[a-z0-9][a-z0-9_-]{0,39}$"
const LANGUAGE_PATTERN: String = "^[a-z]{2,3}(_[A-Z]{2})?$"
const MESH_DIR: String = "res://assets/models/racket/"
const VENUE_DIRS: PackedStringArray = [
	"res://scenes/environments/venues/", "res://scenes/environments/venues/tour/"
]
## What a mod may change of a venue: not which files it is made of
const VENUE_PROPERTIES: PackedStringArray = [
	"display_name",
	"court_name",
	"surface",
	"court_speed",
	"court_bounce",
	"altitude",
	"temperature",
	"wind",
	"crowd_share",
	"press_share",
	"is_all_white",
	"drawn_court_color",
	"drawn_surround_color",
	"drawn_wall_color",
	"prop_color",
	"light_clothes",
	"seat_color",
	"wall_color",
	"trim_color",
	"canvas_color",
	"panel_color",
	"panel_edge_color",
	"caption_color",
]
## The resources whose numbers can be tuned
const TUNED: Dictionary[String, String] = {
	"career": "res://scenes/season/career/career_rules.tres",
	"hard": "res://scenes/court/surfaces/hard.tres",
	"clay": "res://scenes/court/surfaces/clay.tres",
	"grass": "res://scenes/court/surfaces/grass.tres",
	"cpu_beginner": "res://scenes/player/ai/difficulty/beginner.tres",
	"cpu_easy": "res://scenes/player/ai/difficulty/easy.tres",
	"cpu_normal": "res://scenes/player/ai/difficulty/normal.tres",
	"cpu_hard": "res://scenes/player/ai/difficulty/hard.tres",
}

var players: Array[PlayerData] = []
var rackets: Array[RacketDesign] = []
var venues: Array[Venue] = []
## Languages the game does not have itself
var languages: PackedStringArray = []

var _reader: ModReader
var _path_prefix: String
## The mod's own resources by the path they get
var _resources: Dictionary[String, Resource] = {}
## Resources of the game and the changed copies whose values they get
var _changes: Dictionary[Resource, Resource] = {}
var _translations: Dictionary[String, Translation] = {}


## Makes the content of the mod read by `reader`, which notes the mistakes; the paths of its
## resources begin with `path_prefix`.
func _init(reader: ModReader, path_prefix: String) -> void:
	_reader = reader
	_path_prefix = path_prefix
	_check_folders()
	var own_rackets: Dictionary[String, RacketDesign] = {}
	for fields in _files(RACKETS):
		_read_racket(fields, own_rackets)
	var builder := ModPlayerBuilder.new(reader, own_rackets)
	for fields in _files(PLAYERS):
		_read_player(fields, builder)
	for fields in _files(VENUES):
		_read_venue(fields)
	for fields in _files(TUNING):
		_read_tuning(fields)
	for file in reader.archive.list(TRANSLATIONS, ["po"]):
		_read_translation(file)


## Puts everything into the game.
func apply() -> void:
	for file in _reader.media:
		if not file.begins_with(ModReplacements.FOLDER):
			_reader.media[file].take_over_path(_path_prefix + file)
	for path in _resources:
		_resources[path].take_over_path(path)
	for original in _changes:
		for property in original.get_property_list():
			if (
				property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE
				and property.usage & PROPERTY_USAGE_STORAGE
			):
				original.set(property.name, _changes[original].get(property.name))
	for language in _translations:
		TranslationServer.add_translation(_translations[language])


## "Players: 2  |  Rackets: 1"
func summary() -> String:
	var parts: PackedStringArray = []
	for folder in KIND_NAMES:
		var count: int = _reader.archive.list(folder, ["json", "po"]).size()
		if count > 0:
			parts.append("%s: %d" % [TranslationServer.translate(KIND_NAMES[folder]), count])
	return "  |  ".join(parts)


## Stands for all files that change how a match is played: everything but the translations.
func gameplay_hash() -> String:
	var texts: PackedStringArray = []
	for folder in KIND_NAMES:
		for file in _reader.archive.list(folder, ["json"]):
			texts.append(file + _reader.archive.read(file).get_string_from_utf8())
	return "\n".join(texts).sha256_text() if texts else ""


## A file in another folder would do nothing: most likely the folder is misspelled.
func _check_folders() -> void:
	for file in _reader.archive.files:
		var folder: String = file.get_base_dir()
		if file == ModArchive.MANIFEST or file.begins_with(ModReplacements.FOLDER):
			continue
		if file.get_extension() == "json" and (folder not in KIND_NAMES or folder == TRANSLATIONS):
			_reader.errors.append("%s: there is no such kind of file." % file)
		elif file.get_extension() == "po" and folder != TRANSLATIONS:
			_reader.errors.append("%s: belongs in %s/." % [file, TRANSLATIONS])


## The fields of each JSON file in `folder`; files that cannot be read are left out.
func _files(folder: String) -> Array[ModFields]:
	var pattern := RegEx.create_from_string(FILE_NAME_PATTERN)
	var files: Array[ModFields] = []
	for file in _reader.archive.list(folder, ["json"]):
		if not pattern.search(file.get_file().get_basename()):
			_reader.errors.append("%s: name it with small letters, digits, - and _." % file)
			continue
		var error_count: int = _reader.errors.size()
		var values: Dictionary = _reader.read_json(file)
		if _reader.errors.size() == error_count:
			files.append(ModFields.new(_reader, values, file))
	return files


## Keeps `changed`, made from `fields`, as the new values of `original`; if there is none, as a
## resource of the mod.
func _keep(fields: ModFields, changed: Resource, original: Resource) -> void:
	fields.refuse_others()
	if original:
		_changes[original] = changed
	else:
		_resources[_path_prefix + fields.place.get_basename()] = changed


func _read_racket(fields: ModFields, own_rackets: Dictionary[String, RacketDesign]) -> void:
	var is_new: bool = not fields.has("replaces")
	var original: RacketDesign = fields.resource(
		"like" if is_new else "replaces", PlayerGenerator.RACKET_DIR
	)
	if not original:
		return
	var racket: RacketDesign = original.duplicate()
	fields.fill(racket)
	if fields.has("shape"):
		racket.mesh = fields.resource("shape", MESH_DIR, ".obj")
	for part: String in ["frame", "strings", "bag"]:
		if fields.has(part):
			racket.set(part + "_texture", _reader.read_picture(fields.text(part)))
	_keep(fields, racket, null if is_new else original)
	if is_new:
		rackets.append(racket)
		own_rackets[fields.place.get_file().get_basename()] = racket


func _read_player(fields: ModFields, builder: ModPlayerBuilder) -> void:
	var is_new: bool = not fields.has("replaces")
	var original: PlayerData = null
	if not is_new:
		original = fields.resource("replaces", ModPlayerBuilder.DATA_DIR)
		if not original:
			return
	var player: PlayerData = builder.build(fields, original)
	_keep(fields, player, original)
	if is_new:
		players.append(player)


func _read_venue(fields: ModFields) -> void:
	var is_new: bool = not fields.has("replaces")
	var original: Venue = _venue_of(fields, "like" if is_new else "replaces")
	if not original:
		return
	if is_new and not fields.has("display_name"):
		fields.refuse("display_name", "is missing")
	var venue: Venue = original.duplicate()
	fields.fill(venue, VENUE_PROPERTIES)
	if venue.surface != original.surface or fields.has("drawn_court_color"):
		# The paint of the old court does not fit any more.
		venue.court_material = null
		venue.surround_material = null
		venue.is_court_painted = venue.surface == CourtSurface.Type.HARD
	if fields.has("boards"):
		var boards: String = fields.text("boards")
		if _reader.read_picture(boards):
			venue.boards_path = _path_prefix + boards
	if fields.has("towel"):
		venue.towel = _reader.read_picture(fields.text("towel"))
	_keep(fields, venue, null if is_new else original)
	if is_new:
		venues.append(venue)


## The venue of the game that `key` names. None can be like the US Open: its stadium is the
## stadium scene itself (see Venue.stadium_path).
static func _venue_of(fields: ModFields, key: String) -> Venue:
	var paths: Dictionary[String, String] = {}
	for folder in VENUE_DIRS:
		for name in ModFields.names_in(folder, "", ".tres"):
			paths[name] = folder + name + ".tres"
	if key == "like":
		paths.erase("us_open")
	var picked: String = fields.choice(key, "", paths.keys())
	return load(paths[picked]) if picked else null


func _read_tuning(fields: ModFields) -> void:
	for name in TUNED:
		if not fields.has(name):
			continue
		var original: Resource = load(TUNED[name])
		var tuned: Resource = _changes.get(original, original.duplicate())
		var tuned_fields: ModFields = fields.object(name)
		var numbers: PackedStringArray = []
		for property in original.get_property_list():
			if property.type in [TYPE_INT, TYPE_FLOAT] and property.hint != PROPERTY_HINT_ENUM:
				numbers.append(property.name)
		tuned_fields.fill(tuned, numbers)
		tuned_fields.refuse_others()
		_changes[original] = tuned
	fields.refuse_others()


## A translation into a new language, or better texts for one the game has
func _read_translation(file: String) -> void:
	var language: String = file.get_file().get_basename()
	if not RegEx.create_from_string(LANGUAGE_PATTERN).search(language):
		_reader.errors.append('%s: name it after the language, like "pt.po".' % file)
		return
	var translation: Translation = PoFile.read(_reader, file)
	translation.locale = language
	_translations[language] = translation
	if language != "en" and not ResourceLoader.exists("res://translations/%s.po" % language):
		languages.append(language)
