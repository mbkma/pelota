## The real ranking and the check for a newer version, without going online.
extends TestSuite

var _ranks_before: Dictionary[PlayerData, int] = {}


func before_each() -> void:
	for player in GlobalGameData.get_players():
		_ranks_before[player] = player.rank


func after_each() -> void:
	SaveFiles.delete(WorldRanking.FILE_NAME)
	for player in _ranks_before:
		player.rank = _ranks_before[player]


func test_players_get_their_ranks() -> void:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	var reversed: Array[PlayerData] = players.duplicate()
	reversed.reverse()
	_apply(WorldRanking.parse(_answer(_names(reversed))))
	check_equal(GlobalGameData.get_ranked_players(), reversed, "order")
	check_equal(reversed[0].rank, 1, "first")
	for player in GlobalGameData.get_players():
		check(not player.is_retired or player.rank == 0, "%s stays retired" % player.last_name)


func test_names_are_found_however_they_are_written() -> void:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	var names: PackedStringArray = _names(players)
	var other_names: Dictionary[String, String] = {
		"Coleman Wong": "Chak Lam Coleman Wong",
		"Yibing Wu": "Wu Yibing",
		"Felix Auger-Aliassime": "Félix Auger Aliassime",
		"Christopher O'Connell": "Christopher O’Connell",
	}
	for name in other_names:
		check(name in names, "%s plays" % name)
		names[names.find(name)] = other_names[name]
	_apply(WorldRanking.parse(_answer(names)))
	for i in players.size():
		check_equal(players[i].rank, i + 1, players[i].full_name())


func test_players_missing_in_the_ranking_come_last() -> void:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	var names: PackedStringArray = _names(players)
	names[3] = "Somebody Else"
	names[7] = "Another One"
	_apply(WorldRanking.parse(_answer(names)))
	check_equal(players[3].rank, names.size() + 1, "first missing")
	check_equal(players[7].rank, names.size() + 2, "second missing")
	check_equal(GlobalGameData.get_ranked_players().size(), players.size(), "all still ranked")


func test_ranking_is_kept_for_the_next_start() -> void:
	check(WorldRanking.load_saved().is_empty(), "none at first")
	var ranking: Dictionary[String, int] = WorldRanking.parse(
		_answer(_names(GlobalGameData.get_ranked_players()))
	)
	WorldRanking.save(ranking)
	check_equal(WorldRanking.load_saved(), ranking, "saved ranking")


func test_other_answers_change_nothing() -> void:
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	for text: String in [
		"",
		"<html>Log in</html>",
		"[]",
		"{}",
		'{"rankings": []}',
		'{"rankings": [{"ranks": null}]}',
		'{"rankings": [{"ranks": [1, {"athlete": {}}]}]}',
		_answer(["Jannik Sinner"]),
	]:
		check(WorldRanking.parse(text).is_empty(), "no ranking: " + text)
		_apply(WorldRanking.parse(text))
	check_equal(GlobalGameData.get_ranked_players(), players, "order")


func test_newer_versions() -> void:
	var versions: PackedStringArray = [
		"0.0.1",
		"0.3.0-alpha",
		"0.3.0-alpha.2",
		"0.3.0-beta",
		"0.3.0-rc1",
		"0.3.0",
		"0.10.0",
		"1.0.0"
	]
	for i in versions.size():
		for j in versions.size():
			check_equal(
				GameVersion.is_newer(versions[i], versions[j]),
				i > j,
				"%s after %s" % [versions[i], versions[j]]
			)
	check(GameVersion.is_newer("v0.4.0-alpha", "0.3.0-alpha"), "tag of a release")
	check(not GameVersion.is_newer("nightly", "0.3.0-alpha"), "no version")
	check(not GameVersion._parts(GameVersion.current()).is_empty(), "version of the game")


func _apply(ranking: Dictionary[String, int]) -> void:
	WorldRanking.apply(ranking, GlobalGameData.get_players())


func _names(players: Array[PlayerData]) -> PackedStringArray:
	return players.map(func(player: PlayerData) -> String: return player.full_name())


## What ESPN answers if `names` are ranked in this order.
func _answer(names: PackedStringArray) -> String:
	var rows: Array[Dictionary] = []
	for i in names.size():
		rows.append({"current": i + 1, "athlete": {"displayName": names[i]}})
	return JSON.stringify({"rankings": [{"ranks": rows}]})
