## The career so far: the ranking week by week, a line per season, and the trophies.
@tool
class_name CareerWindow
extends OverlaidWindow

@onready var _summary_label: Label = %SummaryLabel
@onready var _chart: RankChart = %RankChart
@onready var _seasons: GridContainer = %Seasons
@onready var _trophies: VBoxContainer = %Trophies
@onready var _goals_title: Label = %GoalsTitle
@onready var _goals: VBoxContainer = %Goals
@onready var _reputation_bar: ProgressBar = %ReputationBar
@onready var _no_trophies_label: Label = %NoTrophiesLabel


func open(season: Season) -> void:
	_summary_label.text = (
		tr("Age: %d  ·  Best ranking: %d  ·  Titles: %d")
		% [season.career.age, season.career.best_rank, season.title_count()]
	)
	_chart.show_ranks(season.career.rank_history)
	_show_seasons(season)
	_show_goals(season)
	_show_trophies(season)
	_reputation_bar.value = season.career.reputation
	show()


func _show_seasons(season: Season) -> void:
	_clear(_seasons)
	for heading: String in [
		tr("Season"), tr("Ranking"), tr("Matches"), tr("Titles"), tr("Prize money")
	]:
		_add(_seasons, heading, &"MutedLabel")
	for number in range(season.number, 0, -1):
		var wins: int = 0
		var losses: int = 0
		var titles: int = 0
		var prize: int = 0
		for result in season.results:
			if result.season != number or result.rounds_won == SeasonResult.NOT_ENTERED:
				continue
			if result.info.category.is_national():
				continue
			wins += result.rounds_won
			losses += int(not result.is_title())
			titles += int(result.is_title())
			prize += result.info.category.prize_for(result.rounds_won)
		var rank: int = season.rank_of(season.player)
		if number <= season.year_end_ranks.size():
			rank = season.year_end_ranks[number - 1]
		for text: String in [
			str(number),
			"#%d" % rank,
			"%d-%d" % [wins, losses],
			str(titles),
			LedgerEntry.money_text(prize),
		]:
			_add(_seasons, text, &"BoldLabel" if number == season.number else &"")


## The goals agreed on, green once reached.
func _show_goals(season: Season) -> void:
	_clear(_goals)
	_goals_title.visible = not season.career.goals.is_empty()
	for goal in season.career.goals:
		var label: Label = _add(_goals, goal.status_text(season), &"")
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if goal.is_reached(season):
			label.add_theme_color_override(&"font_color", Palette.TEAL_LIGHT)


## A line per tournament won, the biggest first.
func _show_trophies(season: Season) -> void:
	_clear(_trophies)
	var counts: Dictionary[TournamentInfo, int] = {}
	for result in season.results:
		if result.is_title() and result.medal == SeasonResult.Medal.NONE:
			counts[result.info] = counts.get(result.info, 0) + 1
	var won: Array[TournamentInfo] = counts.keys()
	won.sort_custom(
		func(a: TournamentInfo, b: TournamentInfo) -> bool:
			return a.category.points[0] > b.category.points[0]
	)
	var medals: Array[SeasonResult] = season.results.filter(
		func(result: SeasonResult) -> bool: return result.medal != SeasonResult.Medal.NONE
	)
	_no_trophies_label.visible = won.is_empty() and medals.is_empty()
	for result in medals:
		var medal_text: String = tr("%s, season %d") % [result.text(), result.season]
		_add(_trophies, medal_text, &"BoldLabel").add_theme_color_override(
			&"font_color", Palette.AMBER
		)
	for info in won:
		var text: String = tr(info.display_name)
		if counts[info] > 1:
			text += "  ×%d" % counts[info]
		var label: Label = _add(_trophies, text, &"BoldLabel")
		if info.category.weeks == 2:
			label.add_theme_color_override(&"font_color", Palette.AMBER)


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _add(container: Container, text: String, type: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = type
	label.add_theme_font_size_override(&"font_size", 19)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.add_child(label)
	return label
