## A contract with a sponsor for a season: money every week, and a bonus for reaching a goal.
class_name SponsorDeal
extends Resource

enum Goal { RANK, TITLES, WINS, GRAND_SLAM }

@export var brand: String = ""
@export var product: String = ""
@export var weekly: int = 0
@export var bonus: int = 0
@export var goal: Goal = Goal.WINS
@export var target: int = 1
@export var is_signed: bool = false
@export var is_reached: bool = false


func goal_text() -> String:
	match goal:
		Goal.RANK:
			return TranslationServer.translate("End the season in the top %d") % target
		Goal.TITLES:
			return TranslationServer.translate("Titles this season: %d") % target
		Goal.GRAND_SLAM:
			return TranslationServer.translate("Matches won at one Grand Slam: %d") % target
	return TranslationServer.translate("Matches won this season: %d") % target


## How far the player of `season` is with the goal.
func progress(season: Season) -> int:
	match goal:
		Goal.RANK:
			return season.rank_of(season.player)
		Goal.TITLES:
			return season.own_entry().titles
		Goal.GRAND_SLAM:
			var best: int = 0
			for result in season.results:
				if result.season == season.number and result.info.category.weeks == 2:
					best = maxi(best, result.rounds_won)
			return best
	return season.own_entry().wins
