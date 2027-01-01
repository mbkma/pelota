## All animations of the player's AnimationLibrary for the animation viewer, in order: the general
## ones first, then those of each player by last name, and within them by category, stroke and
## height. Whose an animation is follows from its name, which begins with the player's: the name of
## the player's file or a part of it ("deminaur_serve" of de-minaur.tres, "zandschulp_serve" of
## van-de-zandschulp.tres).
class_name AnimationCatalog
extends RefCounted

const ACCENTS: Dictionary[String, String] = {
	"á": "a",
	"à": "a",
	"ä": "a",
	"ã": "a",
	"ć": "c",
	"č": "c",
	"ç": "c",
	"é": "e",
	"è": "e",
	"ë": "e",
	"ê": "e",
	"í": "i",
	"ï": "i",
	"ł": "l",
	"ñ": "n",
	"ó": "o",
	"ö": "o",
	"ø": "o",
	"ř": "r",
	"š": "s",
	"ş": "s",
	"ú": "u",
	"ü": "u",
	"ý": "y",
	"ž": "z",
	"-": " ",
	"_": " ",
}

var entries: Array[AnimationEntry] = []

var _categories: Array[AnimationCategory] = []


## `defaults` are the strokes of a player without its own.
func _init(
	library: AnimationMixer,
	players: Array[PlayerData],
	defaults: Array[StrokeClip],
	categories: Array[AnimationCategory]
) -> void:
	_categories = categories
	var owners: Dictionary[String, PlayerData] = _owners(players)
	var by_name: Dictionary[StringName, AnimationEntry] = {}
	for animation in library.get_animation_list():
		if animation == &"RESET":
			continue
		var entry := AnimationEntry.new()
		entry.animation = animation
		entry.length = library.get_animation(animation).length
		entry.player = owners.get(animation.get_slice("_", 0))
		entry.motion = animation
		if entry.player:
			entry.motion = animation.substr(animation.find("_") + 1)
		entry.category = _category_of(entry.motion)
		entries.append(entry)
		by_name[animation] = entry
	for player in players:
		var style: StrokeStyle = player.stroke_style
		for clip in style.applied_to(defaults) if style else defaults:
			var entry: AnimationEntry = by_name.get(clip.animation)
			if entry:
				entry.clip = clip
				entry.swung_by.append(player)
	for clip in defaults:
		by_name[clip.animation].clip = clip
	entries.sort_custom(_comes_before)


## `text` in lower case and without accents, to search in.
static func normalized(text: String) -> String:
	var plain: String = text.to_lower()
	for accent in ACCENTS:
		plain = plain.replace(accent, ACCENTS[accent])
	return plain


## The entries whose names have all words of `query`; if there are none, those that match with the
## name of a player who swings them, though they are not its own. `category` null: of any.
func search(query: String, category: AnimationCategory = null) -> Array[AnimationEntry]:
	var words: PackedStringArray = normalized(query).split(" ", false)
	var candidates: Array[AnimationEntry] = entries.filter(
		func(entry: AnimationEntry) -> bool: return category == null or entry.category == category
	)
	var found: Array[AnimationEntry] = candidates.filter(
		func(entry: AnimationEntry) -> bool: return entry.matches(words)
	)
	if found.is_empty() and not words.is_empty():
		found = candidates.filter(
			func(entry: AnimationEntry) -> bool: return entry.matches_swinger(words)
		)
	return found


func find(animation: StringName) -> AnimationEntry:
	for entry in entries:
		if entry.animation == animation:
			return entry
	return null


## The same motion as `entry` of everybody who has it, in order.
func same_motion(entry: AnimationEntry) -> Array[AnimationEntry]:
	return entries.filter(func(other: AnimationEntry) -> bool: return other.motion == entry.motion)


func _owners(players: Array[PlayerData]) -> Dictionary[String, PlayerData]:
	var owners: Dictionary[String, PlayerData] = {}
	for player in players:
		var file: String = player.resource_path.get_file().get_basename()
		owners[file.get_slice("-", 0)] = player
		if not player.stroke_style:
			continue
		# Of players who share a name (the Cerundolos), the one with strokes of that name
		for clip in player.stroke_style.clips:
			var owner: String = clip.animation.get_slice("_", 0)
			if owner in file.split("-"):
				owners[owner] = player
	# Whole names count more than parts of others.
	for player in players:
		owners[player.resource_path.get_file().get_basename().replace("-", "")] = player
	return owners


## The first category that holds `motion`; the last one takes what is left.
func _category_of(motion: String) -> AnimationCategory:
	for category in _categories:
		if category.holds(motion):
			return category
	return _categories[-1]


func _comes_before(a: AnimationEntry, b: AnimationEntry) -> bool:
	if a.player != b.player:
		if a.player == null or b.player == null:
			return a.player == null
		return (
			normalized(a.player.last_name + a.player.first_name)
			< normalized(b.player.last_name + b.player.first_name)
		)
	if a.category != b.category:
		return _categories.find(a.category) < _categories.find(b.category)
	if a.stem() != b.stem():
		return a.stem().naturalnocasecmp_to(b.stem()) < 0
	return a.height_order() < b.height_order()
