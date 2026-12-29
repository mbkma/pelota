## The champion beside the final on the draw.
class_name ChampionCard
extends PanelContainer

@onready var _avatar: PlayerAvatar = %PlayerAvatar
@onready var _title_label: Label = %TitleLabel
@onready var _name_label: Label = %NameLabel
@onready var _flag: CountryFlag = %CountryFlag
@onready var _country_label: Label = %CountryLabel


func show_champion(tournament: Tournament) -> void:
	var champion: PlayerData = tournament.champion()
	_avatar.show_player(champion)
	_title_label.text = tr("%s CHAMPION") % tr(tournament.info.display_name).to_upper()
	if tournament.is_qualifying():
		_title_label.text = tr("IN THE MAIN DRAW")
	_name_label.text = champion.full_name()
	_flag.country_code = champion.country_code
	_country_label.text = champion.country
