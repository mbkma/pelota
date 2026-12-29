## A finished tournament of a season: who won it, and how the user's player did.
class_name SeasonResult
extends Resource

enum Medal { NONE, BRONZE, SILVER, GOLD }

## Rounds won by a user's player who did not take part
const NOT_ENTERED: int = -1

@export var season: int = 1
@export var info: TournamentInfo
@export var champion: PlayerData
@export var finalist: PlayerData
@export var score: String = ""
## Matches the user's player won, NOT_ENTERED if it did not take part, and its points
@export var rounds_won: int = NOT_ENTERED
@export var points: int = 0
## Whether the user's player did not get past the qualifying
@export var lost_qualifying: bool = false
## Medal of the user's player at the Olympic tournament
@export var medal: Medal = Medal.NONE
## The country that won an event of teams, in English
@export var country: String = ""


func is_title() -> bool:
	return rounds_won == info.category.round_count()


## How the user's player did, or who won if it did not take part.
func text() -> String:
	if medal != Medal.NONE:
		return _medal_text()
	if is_title():
		return TranslationServer.translate("You won the title!")
	if lost_qualifying:
		return TranslationServer.translate("Out in the qualifying")
	if rounds_won == NOT_ENTERED:
		var winner: String = champion.short_name()
		if country:
			winner = TranslationServer.translate(country)
		return TranslationServer.translate("Champion: %s") % winner
	return _exit_text(info.category.round_count() - rounds_won)


func _medal_text() -> String:
	match medal:
		Medal.GOLD:
			return TranslationServer.translate("Gold medal!")
		Medal.SILVER:
			return TranslationServer.translate("Silver medal")
	return TranslationServer.translate("Bronze medal")


static func _exit_text(rounds_missing: int) -> String:
	match rounds_missing:
		1:
			return TranslationServer.translate("Lost the final")
		2:
			return TranslationServer.translate("Out in the semifinals")
		3:
			return TranslationServer.translate("Out in the quarterfinals")
	return TranslationServer.translate("Out in the round of %d") % (1 << rounds_missing)
