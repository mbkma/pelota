## A player to invite to train: ranking, how good they are at the skill, and what they will probably
## say.
class_name PartnerRow
extends MarginContainer

signal picked(partner: PlayerData)

var partner: PlayerData

@onready var _button: Button = %Button
@onready var _rank_label: Label = %RankLabel
@onready var _flag: CountryFlag = %Flag
@onready var _name_label: Label = %NameLabel
@onready var _rating_label: Label = %RatingLabel
@onready var _chance_label: Label = %ChanceLabel


func _ready() -> void:
	_button.pressed.connect(func() -> void: picked.emit(partner))


## Shows `player`, ranked `rank`. `refusal` says why they cannot come (see Invitations.refusal),
## otherwise they accept with `chance`.
func show_partner(
	player: PlayerData, rank: int, skill: Skill, refusal: String, chance: float
) -> void:
	partner = player
	_rank_label.text = str(rank)
	_flag.country_code = player.country_code
	_name_label.text = player.full_name()
	_rating_label.text = str(roundi(skill.value(player.stats)))
	set_refusal(refusal)
	if not refusal.is_empty():
		return
	if chance >= 0.7:
		_chance_label.text = tr("Will gladly come")
		_chance_label.add_theme_color_override(&"font_color", Palette.TEAL_LIGHT)
	elif chance >= 0.35:
		_chance_label.text = tr("Might come")
	else:
		_chance_label.text = tr("Will hardly come")
		_chance_label.add_theme_color_override(&"font_color", Palette.RED_LIGHT)


func set_refusal(refusal: String) -> void:
	_button.disabled = not refusal.is_empty()
	modulate.a = 1.0 if refusal.is_empty() else 0.5
	if not refusal.is_empty():
		_chance_label.text = refusal
		_chance_label.remove_theme_color_override(&"font_color")


func focus() -> void:
	_button.grab_focus()
