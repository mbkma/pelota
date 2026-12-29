## The player's money at a glance.
class_name FinancesCard
extends PanelContainer

signal details_requested
signal sponsors_requested

@onready var _balance_label: Label = %BalanceLabel
@onready var _income_label: Label = %IncomeLabel
@onready var _spent_label: Label = %SpentLabel
@onready var _weekly_label: Label = %WeeklyLabel


func _ready() -> void:
	(%DetailsButton as Button).pressed.connect(details_requested.emit)
	(%SponsorsButton as Button).pressed.connect(sponsors_requested.emit)


func show_season(season: Season) -> void:
	var career: Career = season.career
	var income: int = 0
	var spent: int = 0
	for entry in career.ledger:
		if entry.season == season.number:
			income += maxi(entry.amount, 0)
			spent += mini(entry.amount, 0)
	_balance_label.text = LedgerEntry.money_text(career.balance)
	_income_label.text = LedgerEntry.money_text(income)
	_spent_label.text = LedgerEntry.money_text(spent)
	var weekly: int = (
		career.sponsor_money(season.rank_of(season.player)) + career.deal_money() - career.wages()
	)
	_weekly_label.text = LedgerEntry.money_text(weekly)
	_weekly_label.add_theme_color_override(
		&"font_color", Palette.TEAL_LIGHT if weekly >= 0 else Palette.RED_LIGHT
	)
