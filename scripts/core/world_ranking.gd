## The real ATP singles ranking as ESPN publishes it: reads it, keeps the last one for starts
## without internet, and gives the players of the game their ranks. A ranking maps the names of the
## players to their ranks.
class_name WorldRanking
extends RefCounted

const FILE_NAME: String = "world_ranking.json"
## A ranking with fewer players is not taken for a real one
const MIN_PLAYERS: int = 100


## The ranking in `text`, the answer of ESPN; empty if there is none in it.
static func parse(text: String) -> Dictionary[String, int]:
	var answer: Dictionary = _parse_dictionary(text)
	var lists: Variant = answer.get("rankings")
	if not (lists is Array and not lists.is_empty() and lists[0] is Dictionary):
		return {}
	var rows: Variant = lists[0].get("ranks")
	if not rows is Array:
		return {}
	var ranking: Dictionary = {}
	for row: Variant in rows:
		if row is Dictionary and row.get("athlete") is Dictionary:
			ranking[row["athlete"].get("displayName")] = row.get("current")
	return _checked(ranking)


## The ranking of the last start with internet; empty if there was none.
static func load_saved() -> Dictionary[String, int]:
	var path: String = SaveFiles.path(FILE_NAME)
	if not FileAccess.file_exists(path):
		return {}
	return _checked(_parse_dictionary(FileAccess.get_file_as_string(path)))


static func save(ranking: Dictionary[String, int]) -> void:
	var file := FileAccess.open(SaveFiles.path(FILE_NAME), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(ranking))


## Gives the ranked ones of `players` (best ranked first) their rank in `ranking`. It ends at
## about 150: who is not in it any more comes right behind, in the order they had; a mod's player
## keeps its own rank.
static func apply(ranking: Dictionary[String, int], players: Array[PlayerData]) -> void:
	if ranking.is_empty():
		return
	var words_of: Dictionary[String, PackedStringArray] = {}
	for name in ranking:
		words_of[name] = _words(name)
	var next_rank: int = ranking.values().max() + 1
	for player in players:
		if player.rank <= 0:
			continue
		var rank: int = _rank_of(_words(player.full_name()), ranking, words_of)
		if rank == 0 and Mods.has_made(player):
			# An invented player keeps the rank the mod gives it.
			continue
		if rank == 0:
			rank = next_rank
			next_rank += 1
		player.rank = rank


## The rank of the player whose name has all of `words`, 0 without one. The order and further names
## do not matter: "Coleman Wong" is "Chak Lam Coleman Wong", "Yibing Wu" is "Wu Yibing".
static func _rank_of(
	words: PackedStringArray,
	ranking: Dictionary[String, int],
	words_of: Dictionary[String, PackedStringArray]
) -> int:
	for name in ranking:
		var has_word := func(word: String) -> bool: return word in words_of[name]
		if Array(words).all(has_word):
			return ranking[name]
	return 0


## "Félix Auger-Aliassime" as ["felix", "auger", "aliassime"]
static func _words(name: String) -> PackedStringArray:
	var plain: String = TextServerManager.get_primary_interface().strip_diacritics(name)
	plain = plain.to_lower().replace("-", " ").replace("'", "").replace("’", "")
	return plain.split(" ", false)


## `ranking` if it is one, as whole numbers; otherwise empty.
static func _checked(ranking: Dictionary) -> Dictionary[String, int]:
	var checked: Dictionary[String, int] = {}
	for name: Variant in ranking:
		var rank: Variant = ranking[name]
		if name is String and not name.is_empty() and (rank is float or rank is int) and rank >= 1:
			checked[name] = int(rank)
	if checked.size() < MIN_PLAYERS:
		return {}
	return checked


static func _parse_dictionary(text: String) -> Dictionary:
	# Unlike JSON.parse_string this reports no error: a hotel's login page may answer, too.
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	return json.data
