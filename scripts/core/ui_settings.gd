## The UI settings: the language, which of the match's UI elements are shown, and the camera view
## the match is watched from. By default only the score panel and the status panel of the human
## players are shown: the players watch the ball. The rest is turned on in the options. The camera
## view is set in the options and in the pause menu. The settings are kept in the player config (see
## PlayerConfig) and apply at once when one changes (see changed).
extends Node

signal changed

enum Element {
	## Circle above a human player's head while the stroke button can be used (see
	## StrokeIndicator)
	STROKE_INDICATOR,
	## Where a human player's aimed shot may land
	AIM_MARKER,
	## Line along which a human player's shot will fly (see FlightPreview)
	FLIGHT_PREVIEW,
	## Where an AI player's shot is aimed
	AI_AIM_MARKER,
	## Where to stand to meet the incoming ball
	POSITION_MARKER,
	## Rating of a human player's shot ("PERFECT!") above the player
	SHOT_RATING,
	## The TV score panel with its captions and statistics
	SCORE_PANEL,
	## Stamina, pressure and confidence of a human player
	PLAYER_STATUS,
	## Stamina, pressure and confidence of an AI player
	AI_PLAYER_STATUS,
}

## Camera views a match is watched from (see MatchCameras)
enum CameraView {
	## High behind the baseline, like a TV broadcast
	BROADCAST,
	## Lower and closer behind the baseline
	ELEVATED,
	## Low behind the baseline, turning after the player
	COURTSIDE,
	## From straight above
	OVERHEAD,
	## Through the eyes of the player
	PLAYER,
	## At court level behind the baseline, rolling left and right with the player
	RAIL,
}

const SECTION: StringName = AppSettings.GAME_SECTION
const CAMERA_VIEW_KEY: StringName = &"CameraView"
const LANGUAGE_KEY: StringName = &"Language"
## The language of the system, if the game has it
const SYSTEM_LANGUAGE: String = "auto"
## Languages of the game: English, and one per file in res://translations
const LANGUAGES: Array[String] = ["en", "de", "es", "fr"]
## Config key of each element
const KEYS: Dictionary[Element, StringName] = {
	Element.STROKE_INDICATOR: &"ShowStrokeIndicator",
	Element.AIM_MARKER: &"ShowAimMarker",
	Element.FLIGHT_PREVIEW: &"ShowFlightPreview",
	Element.AI_AIM_MARKER: &"ShowAiAimMarker",
	Element.POSITION_MARKER: &"ShowPositionMarker",
	Element.SHOT_RATING: &"ShowShotRating",
	Element.SCORE_PANEL: &"ShowScorePanel",
	Element.PLAYER_STATUS: &"ShowPlayerStatus",
	Element.AI_PLAYER_STATUS: &"ShowAiPlayerStatus",
}
const HIDDEN_BY_DEFAULT: Array[Element] = [
	Element.STROKE_INDICATOR,
	Element.AIM_MARKER,
	Element.FLIGHT_PREVIEW,
	Element.AI_AIM_MARKER,
	Element.POSITION_MARKER,
	Element.SHOT_RATING,
	Element.AI_PLAYER_STATUS,
]


func _ready() -> void:
	_apply_language()


func is_shown(element: Element) -> bool:
	return PlayerConfig.get_config(SECTION, KEYS[element], is_shown_by_default(element))


func is_shown_by_default(element: Element) -> bool:
	return not HIDDEN_BY_DEFAULT.has(element)


func set_shown(element: Element, shown: bool) -> void:
	PlayerConfig.set_config(SECTION, KEYS[element], shown)
	changed.emit()


func get_camera_view() -> CameraView:
	return PlayerConfig.get_config(SECTION, CAMERA_VIEW_KEY, CameraView.ELEVATED)


func set_camera_view(view: CameraView) -> void:
	PlayerConfig.set_config(SECTION, CAMERA_VIEW_KEY, view)
	changed.emit()


## All languages there are: those of the game and those the mods add
func languages() -> Array[String]:
	var found: Array[String] = LANGUAGES.duplicate()
	found.append_array(Array(Mods.languages))
	return found


## One of languages() or SYSTEM_LANGUAGE
func get_language() -> String:
	return PlayerConfig.get_config(SECTION, LANGUAGE_KEY, SYSTEM_LANGUAGE)


func set_language(language: String) -> void:
	PlayerConfig.set_config(SECTION, LANGUAGE_KEY, language)
	_apply_language()
	changed.emit()


func _apply_language() -> void:
	var language: String = get_language()
	if language not in languages():
		language = OS.get_locale_language()
	TranslationServer.set_locale(language if language in languages() else "en")
