## An animation in the animation viewer: whose it is and what it shows (see AnimationCatalog).
class_name AnimationEntry
extends RefCounted

## Endings of the clips of a stroke for other contact heights, and how they are called
const HEIGHTS: Dictionary[String, String] = {"_up": "high", "_down": "low"}

## Name in the AnimationLibrary, and without the player's name in front: the same for the same
## stroke of all players
var animation: StringName
var motion: String
## Player it was made for; null for a general one, which everybody plays
var player: PlayerData
var category: AnimationCategory
## Seconds
var length: float = 0.0
## Stroke clip that swings it, null if it is not a stroke
var clip: StrokeClip
## Players who swing it in a match
var swung_by: Array[PlayerData] = []


## The stroke or motion without its height, e.g. "forehand_2" of "forehand_2_up"
func stem() -> String:
	return motion.trim_suffix(_height())


## Place among the clips of the same stem: the plain one first
func height_order() -> int:
	return HEIGHTS.keys().find(_height()) + 1


## Name in the list, e.g. "Forehand 2, high" for "sinner_forehand_2_up"
func title() -> String:
	var words: String = stem().replace("_", " ")
	words = words.left(1).to_upper() + words.substr(1)
	return words + (", " + HEIGHTS[_height()] if _height() else "")


func owner_name() -> String:
	return player.full_name() if player else "General"


## Whether all `words` (see AnimationCatalog.normalized) are found in what the entry is called, or
## in that and the name of `swinger`.
func matches(words: PackedStringArray, swinger: PlayerData = null) -> bool:
	var names: PackedStringArray = [animation, title(), owner_name(), category.title]
	if swinger:
		names.append(swinger.full_name())
	var text: String = AnimationCatalog.normalized(" ".join(names))
	for word in words:
		if not text.contains(word):
			return false
	return true


## Whether a player who swings it makes `words` match.
func matches_swinger(words: PackedStringArray) -> bool:
	return swung_by.any(func(swinger: PlayerData) -> bool: return matches(words, swinger))


func _height() -> String:
	for ending in HEIGHTS:
		if motion.ends_with(ending):
			return ending
	return ""
