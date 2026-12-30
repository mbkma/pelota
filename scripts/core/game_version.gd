## Versions of the game, such as "0.3.0-alpha" or "1.0.0": which of two is newer.
class_name GameVersion
extends RefCounted

const PATTERN: String = "^v?(\\d+)\\.(\\d+)\\.(\\d+)(?:-(alpha|beta|rc)(?:\\.?(\\d+))?)?$"
## What comes before the finished version, in this order
const STAGES: PackedStringArray = ["alpha", "beta", "rc"]


## The version of this game
static func current() -> String:
	return ProjectSettings.get_setting("application/config/version")


## Whether `version` is newer than `other`; not if one of them is no version.
static func is_newer(version: String, other: String) -> bool:
	var parts: Array[int] = _parts(version)
	var other_parts: Array[int] = _parts(other)
	return not parts.is_empty() and not other_parts.is_empty() and parts > other_parts


## Major, minor, patch, stage and number of the stage; empty if `version` is none.
static func _parts(version: String) -> Array[int]:
	var found: RegExMatch = RegEx.create_from_string(PATTERN).search(version)
	if not found:
		return []
	var stage: String = found.get_string(4)
	return [
		int(found.get_string(1)),
		int(found.get_string(2)),
		int(found.get_string(3)),
		STAGES.find(stage) if stage else STAGES.size(),
		int(found.get_string(5)),
	]
