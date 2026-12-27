## The tournaments of a season, in the order they are played.
class_name SeasonCalendar
extends Resource

const PATH: String = "res://scenes/season/calendar.tres"

@export var events: Array[TournamentInfo] = []


static func load_calendar() -> SeasonCalendar:
	return load(PATH)
