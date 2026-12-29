## Builds the players from the ATP ranking in RANKING_FILE into PlayerData resources in DATA_DIR.
## Run it after changing the ranking:
##
##     godot --headless --path . -s res://scenes/player/resources/roster/roster_builder.gd
##
## A player with a resource of their own (hand made: stats, play style and look tuned by hand)
## gets the ranking's facts (name, country, age, height, hand, backhand, rank, racket), and their
## stats are shifted to the level of their rank, keeping their strengths and weaknesses. Who has no
## captured strokes of their own swings those of a player of the same playing style. Any other
## player is generated (see PlayerGenerator): the stats from the rank (a better ranked player is
## better all round) and the playing style the ranking file gives, with a little variation per
## player; the play style from the playing style; the look (a generic body of about their height,
## skin, eyes, hair and kit) from a few of each. A hand made player missing from the ranking keeps
## playable but unranked (rank 0).
class_name RosterBuilder
extends SceneTree

const RANKING_FILE: String = "res://scenes/player/resources/roster/atp_top_128.csv"
const DATA_DIR: String = "res://scenes/player/resources/data/"
## The umpire calling each player's name, one clip per player resource, named like it (see
## pelota-files/sounds/umpire/make_umpire_calls.py)
const NAME_CALL_DIR: String = "res://assets/sounds/effects/umpire/names/"
## The player whose strokes are the model's
const MODEL_PLAYER: String = "djokovic.tres"


func _initialize() -> void:
	var rows: Array[Dictionary] = _read_ranking()
	var last_name_counts: Dictionary[String, int] = {}
	for row in rows:
		last_name_counts[row.last_name] = last_name_counts.get(row.last_name, 0) + 1
	var ranked_files: PackedStringArray = []
	for row in rows:
		var file_name: String = _file_name(row, last_name_counts[row.last_name] > 1)
		ranked_files.append(file_name)
		var path: String = DATA_DIR + file_name
		var player: PlayerData
		if ResourceLoader.exists(path):
			player = load(path)
			PlayerGenerator.shift_to_level(player.stats, PlayerGenerator.level(int(row.rank)))
		else:
			player = PlayerGenerator.generated(row)
		PlayerGenerator.apply_facts(player, row)
		_set_stroke_style(player, row, file_name)
		player.name_call = load(NAME_CALL_DIR + file_name.get_basename() + ".ogg")
		_save(player, path)
	for file_name in ResourceLoader.list_directory(DATA_DIR):
		if file_name.get_extension() == "tres" and not ranked_files.has(file_name):
			var unranked: PlayerData = load(DATA_DIR + file_name)
			unranked.rank = 0
			unranked.name_call = load(NAME_CALL_DIR + file_name.get_basename() + ".ogg")
			_save(unranked, DATA_DIR + file_name)
	quit()


func _read_ranking() -> Array[Dictionary]:
	var file := FileAccess.open(RANKING_FILE, FileAccess.READ)
	var header: PackedStringArray = file.get_csv_line()
	var rows: Array[Dictionary] = []
	while not file.eof_reached():
		var values: PackedStringArray = file.get_csv_line()
		if values.size() != header.size():
			continue
		var row: Dictionary = {}
		for i in header.size():
			row[header[i]] = values[i]
		rows.append(row)
	return rows


## Resource file of a player: the last name, with the first name when two players share it.
static func _file_name(row: Dictionary, shared_last_name: bool) -> String:
	var name: String = row.last_name
	if shared_last_name:
		name = "%s %s" % [row.first_name, row.last_name]
	return name.to_lower().replace("'", "").replace(" ", "-") + ".tres"


## Saves `player` to `path`, keeping the UID of the file there (scenes refer to players by it).
static func _save(player: PlayerData, path: String) -> void:
	var uid: int = ResourceLoader.get_resource_uid(path)
	if uid == ResourceUID.INVALID_ID:
		uid = ResourceUID.create_id()
	var error: Error = ResourceSaver.save(player, path)
	assert(error == OK, "Could not save %s: %s" % [path, error_string(error)])
	ResourceSaver.set_uid(path, uid)
	print("saved ", path)


## Players with captured strokes of their own (a stroke style named like them) keep them.
static func _set_stroke_style(player: PlayerData, row: Dictionary, file_name: String) -> void:
	if file_name == MODEL_PLAYER:
		return
	if not ResourceLoader.exists(PlayerGenerator.STROKE_STYLE_DIR + file_name):
		player.stroke_style = PlayerGenerator.stroke_style_for(row)
