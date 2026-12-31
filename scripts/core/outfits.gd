## Which of its outfits a player wears (see PlayerAppearance.kits): the one picked in the player
## select menu, which is kept in the player config, or else the usual one by day and the second one
## at night. Where white is asked for (see Venue.is_all_white) everybody plays in white.
class_name Outfits
extends RefCounted

const SECTION: StringName = &"Outfits"
## Pick meaning that the time of the day decides
const AUTOMATIC: int = -1


## The outfit picked for `player`: an index of its kits, or AUTOMATIC.
static func get_pick(player: PlayerData) -> int:
	var pick: int = PlayerConfig.get_config(SECTION, _key(player), AUTOMATIC)
	return pick if pick < player.appearance.kits().size() else AUTOMATIC


static func set_pick(player: PlayerData, pick: int) -> void:
	PlayerConfig.set_config(SECTION, _key(player), pick)


## What `player` wears at `venue`, at night or by day.
static func worn_by(player: PlayerData, venue: Venue, is_night: bool) -> KitDesign:
	var kits: Array[KitDesign] = player.appearance.kits()
	var pick: int = get_pick(player)
	if pick == AUTOMATIC:
		pick = 1 if is_night and not venue.is_practice and kits.size() > 1 else 0
	var kit: KitDesign = kits[pick]
	if kit and venue.is_all_white and not kit.is_white():
		return kit.in_white()
	return kit


static func _key(player: PlayerData) -> String:
	return player.full_name()
