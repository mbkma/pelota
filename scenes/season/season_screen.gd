## The career (GlobalGameData.season) week by week: calendar, newspaper, the player's skills,
## training, finances and team, each a card of its own (see scenes/season/screen), and buttons to go
## on to the next week, to play or simulate this week's tournament or, after the last week, to start
## the next season. A tournament that is over is booked when the screen opens.
class_name SeasonScreen
extends Control

@export_file("*.tscn") var tournament_scene_path: String
@export_file("*.tscn") var training_scene_path: String

var _season: Season

@onready var _season_label: Label = %SeasonLabel
@onready var _date_label: Label = %DateLabel
@onready var _player_label: Label = %PlayerLabel
@onready var _record_label: Label = %RecordLabel
@onready var _next_label: Label = %NextLabel
@onready var _energy_bar: ProgressBar = %EnergyBar
@onready var _energy_label: Label = %EnergyLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _health_label: Label = %HealthLabel
@onready var _popularity_bar: ProgressBar = %PopularityBar
@onready var _popularity_label: Label = %PopularityLabel
@onready var _injury_label: Label = %InjuryLabel
@onready var _calendar: CalendarCard = %CalendarCard
@onready var _newspaper: Newspaper = %Newspaper
@onready var _skills: SkillsCard = %SkillsCard
@onready var _training: TrainingCard = %TrainingCard
@onready var _finances: FinancesCard = %FinancesCard
@onready var _team: TeamCard = %TeamCard
@onready var _play_button: Button = %PlayButton
@onready var _simulate_button: Button = %SimulateButton
@onready var _next_week_button: Button = %NextWeekButton
@onready var _next_event_button: Button = %NextEventButton
@onready var _next_season_button: Button = %NextSeasonButton
@onready var _ranking_button: Button = %RankingButton
@onready var _career_button: Button = %CareerButton
@onready var _main_menu_button: Button = %MainMenuButton
@onready var _week_window: WeekWindow = %WeekWindow
@onready var _partner_window: PartnerWindow = %PartnerWindow
@onready var _news_window: NewsWindow = %NewsWindow
@onready var _finances_window: FinancesWindow = %FinancesWindow
@onready var _team_window: TeamWindow = %TeamWindow
@onready var _ranking_window: RankingWindow = %RankingWindow
@onready var _sponsors_window: SponsorsWindow = %SponsorsWindow
@onready var _career_window: CareerWindow = %CareerWindow
@onready var _event_window: EventWindow = %EventWindow
@onready var _goals_window: GoalsWindow = %GoalsWindow


func _ready() -> void:
	# Back from a match the music goes on (no music director when the screen is run directly).
	get_tree().call_group(MusicDirector.GROUP, &"resume")
	_season = GlobalGameData.season
	if _season.tournament and _season.tournament.is_over():
		GlobalGameData.finish_season_week()
	_calendar.week_picked.connect(_open_week)
	_newspaper.opened.connect(func() -> void: _news_window.open(_season))
	_training.plan_requested.connect(func() -> void: _open_week(_season.week))
	_training.drill_requested.connect(_on_drill_requested)
	_finances.details_requested.connect(func() -> void: _finances_window.open(_season))
	_team.team_requested.connect(func() -> void: _team_window.open(_season))
	_finances.sponsors_requested.connect(func() -> void: _sponsors_window.open(_season))
	_career_button.pressed.connect(func() -> void: _career_window.open(_season))
	_ranking_button.pressed.connect(func() -> void: _ranking_window.open(_season))
	_week_window.changed.connect(_season.save)
	_week_window.partner_requested.connect(_on_partner_requested)
	_partner_window.accepted.connect(_on_partner_accepted)
	_partner_window.refused.connect(_season.save)
	_team_window.changed.connect(_season.save)
	_sponsors_window.changed.connect(_season.save)
	_event_window.decided.connect(_season.save)
	_goals_window.agreed.connect(_season.save)
	_training.injury_plan_changed.connect(_on_injury_plan_changed)
	# What the windows change shows once they are closed and the buttons can take the focus again.
	_week_window.closed.connect(_refresh)
	_team_window.closed.connect(_refresh)
	_sponsors_window.closed.connect(_refresh)
	_event_window.closed.connect(_refresh)
	_goals_window.closed.connect(_on_goals_closed)
	_play_button.pressed.connect(_on_play_pressed)
	_simulate_button.pressed.connect(_on_simulate_pressed)
	_next_week_button.pressed.connect(_on_next_week_pressed)
	_next_event_button.pressed.connect(_on_next_event_pressed)
	_next_season_button.pressed.connect(_on_next_season_pressed)
	_main_menu_button.pressed.connect(SceneLoader.load_scene.bind(AppConfig.main_menu_scene_path))
	_refresh()
	_focus_main_button()
	_show_event.call_deferred()


## The shoulder buttons and Page Up / Page Down turn the pages of the calendar.
func _unhandled_input(event: InputEvent) -> void:
	var step: int = UiPage.step(event)
	if step == 0 or _is_window_open():
		return
	_calendar.turn(step)
	get_viewport().set_input_as_handled()


func _is_window_open() -> bool:
	return get_children().any(
		func(child: Node) -> bool: return child is OverlaidWindow and child.visible
	)


func _refresh() -> void:
	_show_header()
	_calendar.show_season(_season)
	_newspaper.show_season(_season)
	_skills.show_season(_season)
	_training.show_season(_season)
	_finances.show_season(_season)
	_team.show_season(_season)
	var over: bool = _season.is_over()
	var info: TournamentInfo = _season.current_event()
	_play_button.visible = info != null
	_simulate_button.visible = info != null
	_next_week_button.visible = not over and info == null
	_next_event_button.visible = _next_week_button.visible and _season.next_event_week() > 0
	_next_season_button.visible = over
	if info:
		_play_button.text = (
			(tr("Continue: %s") if _season.tournament else tr("Play: %s")) % tr(info.display_name)
		)


func _show_header() -> void:
	var own: SeasonEntry = _season.own_entry()
	var career: Career = _season.career
	_season_label.text = tr("SEASON %d") % _season.number
	_date_label.text = SeasonCalendar.date_text(mini(_season.week, SeasonCalendar.WEEKS))
	_player_label.text = _season.player.full_name()
	_record_label.text = (
		tr("World no. %d  |  %d points  |  Season: %d-%d  |  Titles: %d")
		% [
			_season.rank_of(_season.player),
			own.ranking_points(),
			own.wins,
			own.losses,
			_season.title_count(),
		]
	)
	_next_label.text = _next_text()
	_show_gauge(_energy_bar, _energy_label, career.energy)
	_show_gauge(_health_bar, _health_label, career.health)
	_popularity_bar.value = career.popularity
	_popularity_label.text = str(roundi(career.popularity))
	_injury_label.visible = career.is_injured()
	_injury_label.text = tr("Injured: %s") % tr(career.injury)


func _show_gauge(bar: ProgressBar, label: Label, value: float) -> void:
	bar.value = value
	label.text = str(roundi(value))
	bar.self_modulate = Palette.TEAL_LIGHT
	if value < 30.0:
		bar.self_modulate = Palette.RED_LIGHT
	elif value < 60.0:
		bar.self_modulate = Palette.AMBER


func _next_text() -> String:
	if _season.is_over():
		return tr("The season is over. You finish it as world no. %d.") % _season.year_end_ranks[-1]
	if _season.tournament:
		var event_name: String = tr(_season.tournament.info.display_name)
		var next_match: TournamentMatch = _season.tournament.player_match()
		if next_match:
			return (
				tr("%s: you are in the %s")
				% [event_name, _season.tournament.round_name(next_match.round_index)]
			)
		return tr("%s: you are out") % event_name
	var week: int = _season.next_event_week()
	if week == 0:
		return tr("Pick the tournaments you want to play in the calendar.")
	var info: TournamentInfo = _season.career.plan_of(week).event
	return tr("Next: %s, %s") % [tr(info.display_name), SeasonCalendar.date_text(week)]


func _focus_main_button() -> void:
	for button: Button in [_play_button, _next_week_button, _next_season_button]:
		if button.visible:
			button.grab_focus()
			return


## Asks for the goals at the start of a season, and for the decision that has come up, if there is
## one.
func _show_event() -> void:
	if _season.career.goals.is_empty() and _season.week == 1 and not _season.tournament:
		if not _goals_window.visible:
			_goals_window.open(_season)
	elif _season.career.pending_event and not _event_window.visible:
		_event_window.open(_season)


func _open_week(week: int) -> void:
	_week_window.open(_season, week)


func _on_partner_requested(week: int, skill: Skill) -> void:
	_partner_window.open(_season, week, skill)


func _on_partner_accepted() -> void:
	_season.save()
	_week_window.refresh()


func _on_play_pressed() -> void:
	if not _season.tournament:
		GlobalGameData.start_season_event()
	SceneLoader.load_scene(_season.tournament.info.category.screen(tournament_scene_path))


## Simulates the whole tournament, the player's matches too, and the main draw after a qualifying.
func _on_simulate_pressed() -> void:
	if not _season.tournament:
		GlobalGameData.start_season_event()
	SavedMatch.delete_saved(SavedMatch.Slot.SEASON)
	if _season.is_qualifying():
		_season.tournament.finish()
		GlobalGameData.finish_season_week()
	if _season.tournament:
		_season.tournament.finish()
		GlobalGameData.finish_season_week()
	_show_week()


func _on_next_week_pressed() -> void:
	GlobalGameData.finish_season_week()
	_show_week()


## Lives through the weeks as planned up to the next tournament entered, an injury or a decision.
func _on_next_event_pressed() -> void:
	var was_injured: bool = _season.career.is_sidelined()
	while not _season.is_over() and not _season.current_event():
		_season.finish_week()
		if _season.career.pending_event:
			break
		if _season.career.is_sidelined() and not was_injured:
			break
		was_injured = _season.career.is_sidelined()
	_season.save()
	_refresh()
	_focus_main_button()
	_show_event()


## Shows the week that begins.
func _show_week() -> void:
	_refresh()
	_focus_main_button()
	_show_event()


func _on_drill_requested() -> void:
	GlobalGameData.set_season_training()
	SceneLoader.load_scene(training_scene_path)


func _on_next_season_pressed() -> void:
	_season.start_next_season()
	_season.save()
	_show_week()


func _on_goals_closed() -> void:
	_refresh()
	_focus_main_button()
	_show_event()


## Plays with the injury from now on, or rests it.
func _on_injury_plan_changed() -> void:
	_season.career.plays_injured = not _season.career.plays_injured
	_season.save()
	_refresh()
