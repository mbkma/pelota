## TV graphic about a player, shown while the broadcast has them in close-up before a match (see
## WarmUp): who they are, what they play with, what they do best in the game, and a fact about them.
class_name PlayerFactsCard
extends PanelContainer

## Strengths named
const STRENGTH_COUNT: int = 2

@onready var _first_name_label: Label = %FirstNameLabel
@onready var _last_name_label: Label = %LastNameLabel
@onready var _country_label: Label = %CountryLabel
@onready var _flag: CountryFlag = %CountryFlag
@onready var _ranking_label: Label = %RankingLabel
@onready var _age_label: Label = %AgeLabel
@onready var _height_label: Label = %HeightLabel
@onready var _plays_label: Label = %PlaysLabel
@onready var _backhand_label: Label = %BackhandLabel
@onready var _racket_label: Label = %RacketLabel
@onready var _strengths_label: Label = %StrengthsLabel
@onready var _fact: Control = %Fact
@onready var _fact_label: Label = %FactLabel


func show_player(player: PlayerData) -> void:
	_first_name_label.text = player.first_name
	_last_name_label.text = player.last_name.to_upper()
	_country_label.text = tr(player.country).to_upper()
	_flag.country_code = player.country_code
	var rank: int = GlobalGameData.rank_of(player)
	_ranking_label.text = "#%d" % rank if rank > 0 else "-"
	_age_label.text = str(GlobalGameData.age_of(player))
	_height_label.text = "%d cm" % player.height
	_plays_label.text = tr("Left-handed") if player.hand == "L" else tr("Right-handed")
	_backhand_label.text = tr("One-handed") if player.backhand == 1 else tr("Two-handed")
	_racket_label.text = _racket_name(player.racket)
	_strengths_label.text = " · ".join(_strengths(GlobalGameData.stats_of(player)))
	_fact.visible = not player.fact.is_empty()
	_fact_label.text = player.fact


static func _racket_name(racket: RacketDesign) -> String:
	if not racket:
		return "-"
	if racket.brand == RacketDesign.Brand.OTHER:
		return racket.model
	var brand: String = RacketDesign.Brand.keys()[racket.brand]
	return brand.capitalize()


## What the player is best at, the best first.
func _strengths(stats: PlayerStatsProfile) -> Array[String]:
	var ratings: Dictionary[String, float] = {
		tr("Forehand"): stats.forehand,
		tr("Backhand"): stats.backhand,
		tr("Serve"): MatchSimulator.serve_rating(stats),
		tr("Return"): MatchSimulator.return_rating(stats),
		tr("Speed"): stats.top_speed,
		tr("Net play"): (stats.volley_skill + stats.net_play) / 2.0,
		tr("Stamina"): stats.stamina,
		tr("Nerves"): (stats.composure + stats.clutch) / 2.0,
	}
	var names: Array[String] = ratings.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return ratings[a] > ratings[b])
	return names.slice(0, STRENGTH_COUNT)
