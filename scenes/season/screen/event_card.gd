## A tournament in the window of its week: what it is and brings, how it ended, or a button to enter
## it or withdraw.
class_name EventCard
extends PanelContainer

signal entry_toggled(info: TournamentInfo)

var _info: TournamentInfo

@onready var _surface_chip: ColorRect = %SurfaceChip
@onready var _name_label: Label = %NameLabel
@onready var _info_label: Label = %InfoLabel
@onready var _play_label: Label = %PlayLabel
@onready var _prize_label: Label = %PrizeLabel
@onready var _state_label: Label = %StateLabel
@onready var _enter_button: Button = %EnterButton


func _ready() -> void:
	_enter_button.pressed.connect(func() -> void: entry_toggled.emit(_info))


func show_event(season: Season, index: int) -> void:
	_info = season.events()[index]
	var category: TournamentCategory = _info.category
	var has_entered: bool = season.has_entered(_info)
	theme_type_variation = &"DrawCardOwn" if has_entered else &"DrawCard"
	_surface_chip.color = _info.court_surface().color
	_name_label.text = tr(_info.display_name)
	_info_label.text = (
		"%s  |  %s  |  %s"
		% [tr(category.display_name), tr(_info.court_surface().display_name), tr(_info.location)]
	)
	_play_label.text = _info.venue.play_text()
	var defended: int = season.own_entry().previous_points[index]
	_prize_label.text = (
		tr("For the title: %d points, %s")
		% [category.points[0], LedgerEntry.money_text(category.prize_money[0])]
	)
	if category.is_national():
		_prize_label.text = tr("For your country: no points and no prize money")
	if defended > 0:
		_prize_label.text += tr("  |  %d points to defend") % defended
	var result: SeasonResult = season.result_of_event(index)
	if result:
		_state_label.text = result.text()
		_enter_button.hide()
		return
	var is_running: bool = season.tournament != null and season.tournament.info == _info
	var refusal: String = season.entry_refusal(_info)
	_state_label.text = refusal
	if has_entered:
		_state_label.text = tr("Being played") if is_running else tr("Entered")
	elif refusal.is_empty() and season.needs_wild_card(_info):
		_state_label.text = tr("Wild card")
	elif refusal.is_empty() and season.needs_qualifying(_info):
		_state_label.text = tr("Through the qualifying")
	_enter_button.visible = refusal.is_empty() or (has_entered and not is_running)
	_enter_button.text = tr("Withdraw") if has_entered else tr("Enter")


func focus_button() -> bool:
	if _enter_button.visible:
		_enter_button.grab_focus()
	return _enter_button.visible
