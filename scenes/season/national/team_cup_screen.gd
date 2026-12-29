## The running event of national teams (GlobalGameData.tournament, a TeamCup): the ties of the round
## picked, the player's next match beside them, and below what the player can do.
class_name TeamCupScreen
extends Control

var _cup: TeamCup

@onready var _badge_name_label: Label = %BadgeNameLabel
@onready var _badge_category_label: Label = %BadgeCategoryLabel
@onready var _title_label: Label = %TitleLabel
@onready var _info_label: Label = %InfoLabel
@onready var _status_label: Label = %StatusLabel
@onready var _round_buttons: Array[Node] = %RoundButtons.get_children()
@onready var _ties: Array[Node] = %Ties.get_children()
@onready var _head_to_head: HeadToHeadCard = %HeadToHeadCard
@onready var _profile: PlayerProfileCard = %PlayerProfileCard
@onready var _actions: TournamentActions = %Actions


func _ready() -> void:
	# Back from a match the music goes on (no music director when the screen is run directly).
	get_tree().call_group(MusicDirector.GROUP, &"resume")
	_cup = GlobalGameData.tournament
	_title_label.text = tr(_cup.info.display_name)
	_badge_name_label.text = _title_label.text.to_upper()
	_badge_category_label.text = tr(_cup.info.category.display_name).to_upper()
	_info_label.text = (
		tr("%s  |  %s  |  %d teams, %d singles each time")
		% [
			tr(_cup.info.location),
			tr(_cup.info.court_surface().display_name),
			_cup.teams.size(),
			TeamCup.SINGLES,
		]
	)
	for i in _round_buttons.size():
		var button: Button = _round_buttons[i]
		button.visible = i < _cup.round_count()
		if button.visible:
			button.text = _cup.round_name(i)
			button.pressed.connect(_show_round.bind(i))
	_actions.simulated.connect(_refresh)
	_actions.sets_changed.connect(_show_own_match)
	_actions.setup(%ScoutingWindow, %PlanWindow)
	_refresh()


## The shoulder buttons and Page Up / Page Down switch between the rounds.
func _unhandled_input(event: InputEvent) -> void:
	var step: int = UiPage.step(event)
	if step == 0:
		return
	var shown: int = _round_buttons.find_custom(
		func(button: Button) -> bool: return button.button_pressed
	)
	_show_round(posmod(shown + step, _cup.round_count()))
	get_viewport().set_input_as_handled()


func _refresh() -> void:
	_status_label.text = _status()
	_show_round(_cup.current_round)
	_show_own_match()
	_actions.refresh()


func _status() -> String:
	if _cup.is_over():
		return tr("%s wins the %s!") % [tr(_cup.winning_team().country), _title_label.text]
	var own_match: TournamentMatch = _cup.player_match()
	if own_match:
		return (
			tr("%s: you play against %s")
			% [
				_cup.round_name(_cup.current_round),
				own_match.opponent_of(_cup.player).full_name(),
			]
		)
	return tr("Your team is out.")


func _show_round(round_index: int) -> void:
	for i in _round_buttons.size():
		(_round_buttons[i] as Button).set_pressed_no_signal(i == round_index)
	for i in _ties.size():
		var card: TieCard = _ties[i]
		card.visible = i < _cup.tie_count(round_index)
		if card.visible:
			card.show_tie(_cup, round_index, i)


## The player's next match, or the last one.
func _show_own_match() -> void:
	var own: TournamentMatch = _cup.matches_of(_cup.player)[-1]
	_head_to_head.show_match(own, _cup)
	_profile.show_player(own.opponent_of(_cup.player), _cup)
