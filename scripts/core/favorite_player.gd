## The player's favorite, picked when the game is started for the first time (see FirstStartMenu):
## the one on the court behind the main menu, and the one the player select, the drills and the
## tutorial begin with.
class_name FavoritePlayer
extends RefCounted

const KEY: StringName = &"FavoritePlayer"


## Whether one was picked (and not only taken for the best ranked player).
static func is_picked() -> bool:
	return PlayerConfig.has_section_key(AppSettings.GAME_SECTION, KEY)


## The favorite; without one (or if the game does not have him any more) the best ranked player.
static func get_player() -> PlayerData:
	var favorite: String = PlayerConfig.get_config(AppSettings.GAME_SECTION, KEY, "")
	for player in GlobalGameData.get_players():
		if player.full_name() == favorite:
			return player
	return GlobalGameData.get_ranked_players()[0]


static func set_player(player: PlayerData) -> void:
	PlayerConfig.set_config(AppSettings.GAME_SECTION, KEY, player.full_name())
