## The voice of the coach. He speaks the language of the game: every line is a clip of its own,
## res://assets/sounds/coach/<language>/<name>.ogg, spoken by pelota-files/sounds/coach (another
## voice only needs clips with the same names). A line missing in the language is heard in English.
class_name CoachVoice
extends AudioStreamPlayer

const FOLDER: String = "res://assets/sounds/coach"
const FALLBACK_LANGUAGE: String = "en"

## Loudness (dB) of his voice the mouth opens from, and is open at
@export var mouth_loudness := Vector2(-34.0, -12.0)


## The clip of `line`, null without one.
static func clip_of(line: StringName) -> AudioStream:
	for language: String in [TranslationServer.get_locale().left(2), FALLBACK_LANGUAGE]:
		var path: String = "%s/%s/%s.ogg" % [FOLDER, language, line]
		if ResourceLoader.exists(path):
			return load(path)
	return null


func say(line: StringName) -> void:
	stream = clip_of(line)
	if stream:
		play()


## How far (0 to 1) he opens his mouth now
func mouth() -> float:
	if not playing:
		return 0.0
	var loudness: float = AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index(bus), 0)
	return clampf(inverse_lerp(mouth_loudness.x, mouth_loudness.y, loudness), 0.0, 1.0)
