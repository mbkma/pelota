## A contract of a sponsor, offered or signed: what it pays, its goal and how far the player is.
class_name DealCard
extends PanelContainer

signal sign_requested(deal: SponsorDeal)

var _deal: SponsorDeal

@onready var _brand_label: Label = %BrandLabel
@onready var _product_label: Label = %ProductLabel
@onready var _pay_label: Label = %PayLabel
@onready var _goal_label: Label = %GoalLabel
@onready var _state_label: Label = %StateLabel
@onready var _sign_button: Button = %SignButton


func _ready() -> void:
	_sign_button.pressed.connect(func() -> void: sign_requested.emit(_deal))


func show_deal(season: Season, deal: SponsorDeal) -> void:
	_deal = deal
	theme_type_variation = &"DrawCardOwn" if deal.is_signed else &"DrawCard"
	_brand_label.text = deal.brand
	_product_label.text = tr(deal.product)
	_pay_label.text = (
		tr("%s a week, bonus: %s")
		% [LedgerEntry.money_text(deal.weekly), LedgerEntry.money_text(deal.bonus)]
	)
	_goal_label.text = deal.goal_text()
	_sign_button.visible = not deal.is_signed
	_sign_button.disabled = season.week > season.career.rules.last_signing_week
	_state_label.text = ""
	if deal.is_reached:
		_state_label.text = tr("Goal reached!")
	elif deal.is_signed:
		_state_label.text = tr("So far: %d") % deal.progress(season)
