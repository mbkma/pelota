## A tournament of the season's calendar: when, where and on what it is played, and once played who
## won it, how far the player got and the points for it.
class_name SeasonEventRow
extends PanelContainer

@onready var _month_label: Label = %MonthLabel
@onready var _surface_chip: ColorRect = %SurfaceChip
@onready var _name_label: Label = %NameLabel
@onready var _info_label: Label = %InfoLabel
@onready var _result_label: Label = %ResultLabel
@onready var _points_label: Label = %PointsLabel


## Shows tournament `index` of `season`'s calendar.
func show_event(season: Season, index: int) -> void:
	var info: TournamentInfo = season.events()[index]
	var surface: CourtSurface = info.court_surface()
	var is_next: bool = index == season.event_index
	theme_type_variation = &"DrawCardOwn" if is_next else &"DrawCard"
	_month_label.text = info.month
	_surface_chip.color = surface.color
	_name_label.text = tr(info.display_name)
	_info_label.text = "%s  |  %s" % [tr(info.category.display_name), tr(surface.display_name)]
	var result: SeasonResult = season.result_of_event(index)
	if result:
		_result_label.text = _result_text(result)
		_points_label.text = "+%d" % result.points
	else:
		_result_label.text = ""
		if is_next:
			_result_label.text = tr("Being played") if season.tournament else tr("Up Next")
		var defended: int = season.own_entry().previous_points[index]
		_points_label.text = "(%d)" % defended if defended > 0 else ""
	_points_label.modulate.a = 1.0 if result else 0.5


static func _result_text(result: SeasonResult) -> String:
	if result.is_title():
		return TranslationServer.translate("You won the title!")
	var champion: String = (
		TranslationServer.translate("Champion: %s") % result.champion.short_name()
	)
	if result.rounds_won == SeasonResult.NOT_ENTERED:
		return champion
	var rounds: int = result.info.category.round_count()
	return "%s  ·  %s" % [_exit_text(rounds - result.rounds_won), champion]


## Where the player went out, `rounds_missing` matches short of the title.
static func _exit_text(rounds_missing: int) -> String:
	match rounds_missing:
		1:
			return TranslationServer.translate("Lost the final")
		2:
			return TranslationServer.translate("Out in the semifinals")
		3:
			return TranslationServer.translate("Out in the quarterfinals")
	return TranslationServer.translate("Out in the round of %d") % (1 << rounds_missing)
