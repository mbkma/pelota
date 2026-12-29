## The contracts of the season: one per product can be signed, at the start of the year.
@tool
class_name SponsorsWindow
extends OverlaidWindow

signal changed

@export var card_scene: PackedScene

var _season: Season

@onready var _hint_label: Label = %HintLabel
@onready var _cards: GridContainer = %Cards


func open(season: Season) -> void:
	_season = season
	show()
	_refresh()


func _refresh() -> void:
	var career: Career = _season.career
	_hint_label.text = (
		(
			tr("One contract per product, for this season. Offers are open until: %s.")
			% SeasonCalendar.date_text(career.rules.last_signing_week)
		)
		if _season.week <= career.rules.last_signing_week
		else tr("New offers come with the next season.")
	)
	for card in _cards.get_children():
		_cards.remove_child(card)
		card.queue_free()
	for deal in career.deals:
		var card: DealCard = card_scene.instantiate()
		_cards.add_child(card)
		card.show_deal(_season, deal)
		card.sign_requested.connect(_on_sign_requested)


func _on_sign_requested(deal: SponsorDeal) -> void:
	_season.career.sign_deal(deal)
	changed.emit()
	_refresh()
	close_button.grab_focus()
