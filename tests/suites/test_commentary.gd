## What the commentators say fits the match.
extends TestSuite

const LIBRARY: String = "res://scenes/match/commentary/commentary_library.tres"


## Commentators of two recorded players without a match
class FakeCommentary:
	extends Commentary

	func _player_index(name_of: CommentaryLine.NameOf) -> int:
		return 1 if name_of == CommentaryLine.NameOf.SECOND else 0

	func _player_name(index: int) -> String:
		return library.names.keys()[index]


func after_each() -> void:
	GlobalGameData.tournament = null


## Away from the US Open nobody speaks of it, and there is still something to say on each event.
func test_exchanges_fit_the_tournament() -> void:
	var commentary := FakeCommentary.new()
	commentary.library = load(LIBRARY)
	GlobalGameData.tournament = Tournament.create(
		SeasonCalendar.load_calendar().events[0], GlobalGameData.get_ranked_players(), null, 3
	)
	check(not GlobalGameData.venue().is_us_open(), "the first tournament is another one")
	for event in commentary.library.events:
		var choices: Array[CommentaryExchange] = commentary.library.events[event].exchanges.filter(
			commentary._can_say
		)
		check(not choices.is_empty(), "nothing to say on '%s'" % event)
		for exchange in choices:
			for line in exchange.lines:
				for word: String in ["New York", "Arthur Ashe", "Flushing"]:
					check(not line.text.contains(word), line.text)
	commentary.free()
