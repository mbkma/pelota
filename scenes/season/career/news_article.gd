## An article of the newspaper: headline and text with what is filled in, so that it can be read in
## any language later on, and what its picture shows.
class_name NewsArticle
extends Resource

@export var season: int = 1
@export var week: int = 1
## English texts of CareerNews
@export var headline: String = ""
@export var headline_values: Array = []
@export var body: String = ""
@export var body_values: Array = []
## Who is in the picture, null for the emblem of `event`
@export var player: PlayerData
## The tournament announced, null for news of what has happened
@export var event: TournamentInfo
## The bigger story comes first
@export var weight: int = 0


## Whether it announced a tournament that is over by `now`.
func is_outdated(now: int) -> bool:
	return event != null and week != now


func headline_text() -> String:
	return _filled(headline, headline_values)


func body_text() -> String:
	return _filled(body, body_values)


static func _filled(text: String, values: Array) -> String:
	if text.is_empty():
		return ""
	var translated: Array = values.map(
		func(value: Variant) -> Variant:
			return TranslationServer.translate(value) if value is String else value
	)
	return TranslationServer.translate(text) % translated
