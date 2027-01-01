## The pictures and sounds of a mod that take the place of the game's: a file in the mod's folder
## replace/ stands in for the one with the same path in the game. They have to be in place before
## the game loads anything that uses them, so nothing of the game is named here.
class_name ModReplacements
extends RefCounted

const FOLDER: String = "replace/"

## New pictures and sounds by the path of those they replace
var _resources: Dictionary[String, Resource] = {}


## Reads them; mistakes are noted by `reader`.
func _init(reader: ModReader) -> void:
	for file in reader.archive.files:
		if not file.begins_with(FOLDER):
			continue
		var extension: String = file.get_extension()
		var is_picture: bool = extension in ModReader.PICTURES
		if not (is_picture or extension in ModReader.SOUNDS):
			continue
		var target: String = "res://" + file.trim_prefix(FOLDER)
		var original: Resource = load(target) if ResourceLoader.exists(target) else null
		if is_picture and original is Texture2D:
			_add(target, reader.read_picture(file))
		elif not is_picture and original is AudioStream:
			_add(target, _looped_like(reader.read_sound(file), original))
		else:
			reader.errors.append("%s: the game has no such file to replace." % file)


func count() -> int:
	return _resources.size()


## From now on the game loads these in place of its own.
func apply() -> void:
	for path in _resources:
		_resources[path].take_over_path(path)


func _add(path: String, resource: Resource) -> void:
	if resource:
		_resources[path] = resource


## `sound`, played over and over if `original` is
static func _looped_like(sound: AudioStream, original: AudioStream) -> AudioStream:
	var is_looped: bool = (
		(original is AudioStreamOggVorbis and original.loop)
		or (original is AudioStreamWAV and original.loop_mode != AudioStreamWAV.LOOP_DISABLED)
	)
	if not is_looped:
		return sound
	if sound is AudioStreamOggVorbis:
		sound.loop = true
	elif sound is AudioStreamWAV:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = roundi(sound.get_length() * sound.mix_rate)
	return sound
