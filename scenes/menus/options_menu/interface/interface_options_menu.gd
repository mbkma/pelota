## Options tab of the UI settings (see UiSettings): the language, the camera view, one toggle
## per UI element of the match, and whether the game may go online (see OnlineUpdates).
class_name InterfaceOptionsMenu
extends MarginContainer

@onready var _controls: Dictionary[UiSettings.Element, OptionControl] = {
	UiSettings.Element.STROKE_INDICATOR: %StrokeIndicatorControl,
	UiSettings.Element.AIM_MARKER: %AimMarkerControl,
	UiSettings.Element.FLIGHT_PREVIEW: %FlightPreviewControl,
	UiSettings.Element.AI_AIM_MARKER: %AiAimMarkerControl,
	UiSettings.Element.POSITION_MARKER: %PositionMarkerControl,
	UiSettings.Element.SHOT_RATING: %ShotRatingControl,
	UiSettings.Element.SCORE_PANEL: %ScorePanelControl,
	UiSettings.Element.PLAYER_STATUS: %PlayerStatusControl,
	UiSettings.Element.AI_PLAYER_STATUS: %AiPlayerStatusControl,
}
@onready var _language_control: ListOptionControl = %LanguageControl
@onready var _camera_view_control: ListOptionControl = %CameraViewControl
@onready var _internet_access_control: OptionControl = %InternetAccessControl


func _ready() -> void:
	_add_languages_of_mods()
	_language_control.value = UiSettings.get_language()
	_language_control.setting_changed.connect(UiSettings.set_language)
	for element in _controls:
		var control: OptionControl = _controls[element]
		control.value = UiSettings.is_shown(element)
		control.setting_changed.connect(_on_setting_changed.bind(element))
	_camera_view_control.value = UiSettings.get_camera_view()
	_camera_view_control.setting_changed.connect(UiSettings.set_camera_view)
	_internet_access_control.value = OnlineUpdates.is_internet_allowed()
	_internet_access_control.setting_changed.connect(OnlineUpdates.set_internet_allowed)


func _add_languages_of_mods() -> void:
	if Mods.languages.is_empty():
		return
	var titles: Array[String] = _language_control.option_titles.duplicate()
	for language in Mods.languages:
		titles.append(TranslationServer.get_locale_name(language))
	_language_control.option_values = _language_control.option_values + Array(Mods.languages)
	_language_control.option_titles = titles


func _on_setting_changed(shown: bool, element: UiSettings.Element) -> void:
	UiSettings.set_shown(element, shown)
