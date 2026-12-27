## Builds the players from the ATP ranking in RANKING_FILE into PlayerData resources in DATA_DIR.
## Run it after changing the ranking:
##
##     godot --headless --path . -s res://scenes/player/resources/roster/roster_builder.gd
##
## A player with a resource of their own (hand made: stats, play style and look tuned by hand)
## gets the ranking's facts (name, country, age, height, hand, backhand, rank, racket), and their
## stats are shifted to the level of their rank, keeping their strengths and weaknesses. Who has no
## captured strokes of their own swings those of a player of the same playing style. Any other
## player is generated: the stats from the rank (a better ranked player is better all round)
## and the playing style the ranking file gives, with a little variation per player; the play
## style from the playing style; the look (a generic body of about their height, skin, eyes,
## hair and kit) from a few of each. A hand made player missing from the ranking keeps playable
## but unranked (rank 0).
class_name RosterBuilder
extends SceneTree

const RANKING_FILE: String = "res://scenes/player/resources/roster/atp_top_128.csv"
const DATA_DIR: String = "res://scenes/player/resources/data/"
## The racket designs; the ranking names each player's (its "racket" column, a design's file
## name; "racket_source" tells where it is known from, or that it is estimated)
const RACKET_DIR: String = "res://scenes/player/racket/designs/"
## The umpire calling each player's name, one clip per player resource, named like it (see
## pelota-files/sounds/umpire/make_umpire_calls.py)
const NAME_CALL_DIR: String = "res://assets/sounds/effects/umpire/names/"
## Overall level (stat points) of the best and of the 128th ranked player; the level falls off
## with the logarithm of the rank (shifted by RANK_OFFSET, so the very best are close together).
const LEVEL_TOP: float = 88.0
const LEVEL_128: float = 72.0
const RANK_OFFSET: float = 3.0
## Random variation (stat points, both ways) of each generated stat
const STAT_VARIATION: float = 2.5
## Stat changes by playing style
const STYLE_STATS: Dictionary[String, Dictionary] = {
	"big_server":
	{
		"serve_power": 8.0,
		"serve_accuracy": 4.0,
		"return_skill": -5.0,
		"agility": -4.0,
		"top_speed": -3.0,
		"volley_skill": 3.0,
		"net_play": 3.0,
		"consistency": -2.0,
	},
	"aggressive":
	{
		"forehand": 4.0,
		"backhand": 2.0,
		"accuracy": 1.0,
		"consistency": -3.0,
		"topspin_skill": 2.0,
	},
	"baseliner":
	{
		"consistency": 4.0,
		"backhand": 2.0,
		"stamina": 3.0,
		"serve_power": -2.0,
		"net_play": -4.0,
		"volley_skill": -3.0,
	},
	"counterpuncher":
	{
		"top_speed": 6.0,
		"agility": 5.0,
		"return_skill": 6.0,
		"consistency": 5.0,
		"stamina": 4.0,
		"serve_power": -7.0,
		"forehand": -1.0,
	},
	"all_court":
	{
		"volley_skill": 7.0,
		"net_play": 8.0,
		"slice_skill": 6.0,
		"timing": 2.0,
		"consistency": -1.0,
	},
}
## Play style by playing style: aggression, shot power, topspin, court position, consistency,
## drop shots
const STYLE_PLAY: Dictionary[String, Array] = {
	"big_server": [0.75, 0.85, 0.45, -0.1, 0.55, 0.2],
	"aggressive": [0.8, 0.85, 0.65, -0.2, 0.6, 0.3],
	"baseliner": [0.5, 0.65, 0.75, 0.4, 0.82, 0.25],
	"counterpuncher": [0.35, 0.55, 0.6, 0.85, 0.9, 0.3],
	"all_court": [0.65, 0.7, 0.55, -0.3, 0.65, 0.5],
}
const STYLE_PATTERN: Dictionary[String, AiPlayStyle.PreferredPattern] = {
	"big_server": AiPlayStyle.PreferredPattern.FOREHAND_INSIDE_OUT,
	"aggressive": AiPlayStyle.PreferredPattern.FOREHAND_INSIDE_OUT,
	"baseliner": AiPlayStyle.PreferredPattern.CROSS_CROSS,
	"counterpuncher": AiPlayStyle.PreferredPattern.CROSS_CROSS,
	"all_court": AiPlayStyle.PreferredPattern.RANDOM,
}
## Return by playing style: meters behind the baseline for a first and a second serve; varied by
## up to RETURN_VARIATION (m) per player
const STYLE_RETURN: Dictionary[String, Vector2] = {
	"big_server": Vector2(1.9, 1.0),
	"aggressive": Vector2(1.7, 0.8),
	"baseliner": Vector2(2.7, 1.7),
	"counterpuncher": Vector2(2.3, 1.3),
	"all_court": Vector2(1.6, 0.6),
}
const RETURN_VARIATION: float = 0.4
const RETURN_STYLE_DIR: String = "res://scenes/player/resources/return_styles/"
## How the generated players wait for a serve; the more often listed, the more players do
const RETURN_STYLES: Array[String] = ["sway", "sway", "wide", "tall", "sway", "wide", "tall"]
const STROKE_STYLE_DIR: String = "res://scenes/player/resources/stroke_styles/"
## Whose captured strokes the players without strokes of their own swing, by playing style (a
## stroke style's file name; "" for the model's own strokes, which are MODEL_PLAYER's)
const STROKE_STYLES: Dictionary[String, Array] = {
	"big_server": ["fritz", "zverev", "shelton", "medvedev"],
	"aggressive": ["fils", "sinner", "tiafoe", "alcaraz"],
	"baseliner": ["cobolli", "jodar", "", "tiafoe"],
	"counterpuncher": ["medvedev", "", "cobolli"],
	"all_court": ["alcaraz", "", "sinner"],
}
## Those of the players with a one-handed backhand
const ONE_HANDED_STROKE_STYLES: Dictionary[String, String] = {
	"big_server": "one_handed_big_server",
	"aggressive": "one_handed_aggressive",
	"baseliner": "one_handed_baseliner",
	"counterpuncher": "one_handed_baseliner",
	"all_court": "one_handed_all_court",
}
const MODEL_PLAYER: String = "djokovic.tres"
## Serve power (stat points) per cm of height above or below AVERAGE_HEIGHT, and the speed lost
## per cm above it
const AVERAGE_HEIGHT: float = 186.0
const SERVE_PER_CM: float = 0.35
const SPEED_PER_CM: float = 0.15
## A one-handed backhand: better slice, a little weaker backhand
const ONE_HANDED_SLICE: float = 5.0
const ONE_HANDED_BACKHAND: float = -1.5
## Outfits of the generated players: the pattern of the shirt (assets/textures/players/kit/), its
## main, second and trim color, and the color of the shorts
const KIT_DIR: String = "res://assets/textures/players/kit/"
const KITS: Array[Array] = [
	[
		"collar",
		Color(0.95, 0.95, 0.95),
		Color(0.08, 0.11, 0.22),
		Color(0.08, 0.11, 0.22),
		Color(0.08, 0.11, 0.22)
	],
	[
		"shoulders",
		Color(0.95, 0.95, 0.95),
		Color(0.12, 0.27, 0.66),
		Color(0.12, 0.27, 0.66),
		Color(0.95, 0.95, 0.95)
	],
	[
		"collar",
		Color(0.08, 0.11, 0.22),
		Color(0.95, 0.95, 0.95),
		Color(0.95, 0.95, 0.95),
		Color(0.95, 0.95, 0.95)
	],
	[
		"side_panels",
		Color(0.12, 0.38, 0.62),
		Color(0.08, 0.11, 0.22),
		Color(0.95, 0.95, 0.95),
		Color(0.08, 0.11, 0.22)
	],
	[
		"heather",
		Color(0.62, 0.65, 0.69),
		Color(0.24, 0.25, 0.28),
		Color(0.24, 0.25, 0.28),
		Color(0.07, 0.07, 0.08)
	],
	[
		"collar",
		Color(0.07, 0.07, 0.08),
		Color(0.62, 0.65, 0.69),
		Color(0.62, 0.65, 0.69),
		Color(0.07, 0.07, 0.08)
	],
	[
		"trims",
		Color(0.55, 0.72, 0.88),
		Color(0.95, 0.95, 0.95),
		Color(0.95, 0.95, 0.95),
		Color(0.08, 0.11, 0.22)
	],
	[
		"fade",
		Color(0.1, 0.52, 0.5),
		Color(0.08, 0.11, 0.22),
		Color(0.95, 0.95, 0.95),
		Color(0.08, 0.11, 0.22)
	],
	[
		"pinstripes",
		Color(0.12, 0.27, 0.66),
		Color(0.08, 0.11, 0.22),
		Color(0.95, 0.95, 0.95),
		Color(0.95, 0.95, 0.95)
	],
	[
		"shards",
		Color(0.08, 0.11, 0.22),
		Color(0.14, 0.2, 0.4),
		Color(0.2, 0.7, 0.72),
		Color(0.07, 0.07, 0.08)
	],
	[
		"diagonals",
		Color(0.95, 0.95, 0.95),
		Color(0.62, 0.65, 0.69),
		Color(0.08, 0.11, 0.22),
		Color(0.08, 0.11, 0.22)
	],
	[
		"collar",
		Color(0.45, 0.1, 0.17),
		Color(0.95, 0.95, 0.95),
		Color(0.95, 0.95, 0.95),
		Color(0.24, 0.25, 0.28)
	],
	[
		"shoulders",
		Color(0.94, 0.36, 0.16),
		Color(0.24, 0.25, 0.28),
		Color(0.24, 0.25, 0.28),
		Color(0.24, 0.25, 0.28)
	],
	[
		"chest_band",
		Color(0.95, 0.95, 0.95),
		Color(0.1, 0.27, 0.22),
		Color(0.1, 0.27, 0.22),
		Color(0.1, 0.27, 0.22)
	],
	[
		"heather",
		Color(0.14, 0.36, 0.3),
		Color(0.28, 0.52, 0.44),
		Color(0.95, 0.95, 0.95),
		Color(0.95, 0.95, 0.95)
	],
	[
		"camo",
		Color(0.2, 0.26, 0.4),
		Color(0.13, 0.17, 0.29),
		Color(0.42, 0.52, 0.66),
		Color(0.07, 0.07, 0.08)
	],
	[
		"collar",
		Color(0.9, 0.86, 0.35),
		Color(0.08, 0.11, 0.22),
		Color(0.08, 0.11, 0.22),
		Color(0.08, 0.11, 0.22)
	],
	[
		"sleeves",
		Color(0.95, 0.95, 0.95),
		Color(0.8, 0.12, 0.13),
		Color(0.8, 0.12, 0.13),
		Color(0.07, 0.07, 0.08)
	],
]
const WRISTBANDS_SHARE: float = 0.33
## Bodies of the generated players (pelota-files/player/presets/generic_*.json, made by
## pelota-files/tools/blender/generate_players.py) and their height (cm); some are made to wear a
## headband. A player gets one of the bodies nearest their height. A player with a body of their
## own, or one who none of these suits (generic_e and generic_f), is given it in the editor.
const BODY_DIR: String = "res://assets/models/players/"
const GENERIC_BODIES: Dictionary[String, int] = {
	"generic_a": 178,
	"generic_b": 182,
	"generic_c": 185,
	"generic_d": 187,
	"generic_g": 194,
	"generic_h": 198,
	"generic_j": 186,
	"generic_l": 191,
}
const GENERIC_HEADBAND_BODIES: Dictionary[String, int] = {
	"generic_i": 181,
	"generic_k": 190,
}
const HEADBAND_SHARE: float = 0.15
## Skin tones, eye colors and hair colors of the generated players
const SKIN_DIR: String = "res://assets/textures/players/skin/"
const SKINS: Array[String] = ["light", "light_2", "light_mature", "olive", "olive_mature"]
const EYE_DIR: String = "res://assets/textures/players/eyes/"
const EYE_COLORS: Array[String] = [
	"brown", "brownlight", "blue", "lightblue", "green", "grey", "bluegreen"
]
const HAIR_COLORS: Array[Color] = [
	Color(0.13, 0.1, 0.09),
	Color(0.2, 0.145, 0.115),
	Color(0.36, 0.26, 0.19),
	Color(0.5, 0.38, 0.26),
	Color(0.76, 0.6, 0.38),
	Color(0.62, 0.36, 0.19),
]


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
			_shift_to_level(player.stats, _level(int(row.rank)))
		else:
			player = _generated(row)
		_apply_facts(player, row)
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


static func _apply_facts(player: PlayerData, row: Dictionary) -> void:
	player.first_name = row.first_name
	player.last_name = row.last_name
	player.country = row.country
	player.country_code = row.country_code
	player.age = int(row.age)
	player.height = int(row.height)
	player.hand = row.hand
	player.backhand = int(row.backhand)
	player.rank = int(row.rank)
	player.racket = load(RACKET_DIR + row.racket + ".tres")


## Saves `player` to `path`, keeping the UID of the file there (scenes refer to players by it).
static func _save(player: PlayerData, path: String) -> void:
	var uid: int = ResourceLoader.get_resource_uid(path)
	if uid == ResourceUID.INVALID_ID:
		uid = ResourceUID.create_id()
	var error: Error = ResourceSaver.save(player, path)
	assert(error == OK, "Could not save %s: %s" % [path, error_string(error)])
	ResourceSaver.set_uid(path, uid)
	print("saved ", path)


## A player generated from the ranking (see the top of the file).
static func _generated(row: Dictionary) -> PlayerData:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(row.first_name + row.last_name)
	var player := PlayerData.new()
	player.stats = _stats(row, rng)
	player.play_style = _play_style(row.style)
	_set_look(player, int(row.height), rng)
	_set_return(player, row.style, rng)
	return player


## Players with captured strokes of their own (a stroke style named like them) keep them.
static func _set_stroke_style(player: PlayerData, row: Dictionary, file_name: String) -> void:
	if file_name == MODEL_PLAYER or ResourceLoader.exists(STROKE_STYLE_DIR + file_name):
		return
	var styles: Array = STROKE_STYLES[row.style]
	var style: String = styles[hash(row.last_name + row.first_name) % styles.size()]
	if int(row.backhand) == 1:
		style = ONE_HANDED_STROKE_STYLES[row.style]
	player.stroke_style = load(STROKE_STYLE_DIR + style + ".tres") if style else null


static func _set_return(player: PlayerData, style: String, rng: RandomNumberGenerator) -> void:
	var variation: float = rng.randf_range(-RETURN_VARIATION, RETURN_VARIATION)
	player.first_return_depth = snappedf(STYLE_RETURN[style].x + variation, 0.1)
	player.second_return_depth = snappedf(STYLE_RETURN[style].y + variation * 0.7, 0.1)
	player.return_style = load(RETURN_STYLE_DIR + _pick(RETURN_STYLES, rng) + ".tres")


## Overall level (mean stat) of the player ranked `rank`.
static func _level(rank: int) -> float:
	var spread: float = log(128.0 + RANK_OFFSET) - log(1.0 + RANK_OFFSET)
	return lerpf(LEVEL_TOP, LEVEL_128, (log(rank + RANK_OFFSET) - log(1.0 + RANK_OFFSET)) / spread)


## The stats of `stats`, which are stored as floats.
static func _stat_names(stats: PlayerStatsProfile) -> PackedStringArray:
	var names: PackedStringArray = []
	for property in stats.get_property_list():
		if property.type == TYPE_FLOAT and property.usage & PROPERTY_USAGE_STORAGE:
			names.append(property.name)
	return names


## Shifts all `stats` by the same amount so their mean is `level`.
static func _shift_to_level(stats: PlayerStatsProfile, level: float) -> void:
	var names: PackedStringArray = _stat_names(stats)
	var total: float = 0.0
	for stat in names:
		total += stats.get(stat)
	var shift: float = level - total / names.size()
	for stat in names:
		stats.set(stat, clampf(roundf(stats.get(stat) + shift), 1.0, 100.0))


static func _stats(row: Dictionary, rng: RandomNumberGenerator) -> PlayerStatsProfile:
	var stats := PlayerStatsProfile.new()
	var level: float = _level(int(row.rank))
	var style: Dictionary = STYLE_STATS[row.style]
	var height_offset: float = float(row.height) - AVERAGE_HEIGHT
	for stat in _stat_names(stats):
		var value: float = level + style.get(stat, 0.0)
		value += rng.randf_range(-STAT_VARIATION, STAT_VARIATION)
		match stat:
			"serve_power":
				value += height_offset * SERVE_PER_CM
			"top_speed", "agility":
				value -= height_offset * SPEED_PER_CM
			"slice_skill":
				value += ONE_HANDED_SLICE if int(row.backhand) == 1 else 0.0
			"backhand":
				value += ONE_HANDED_BACKHAND if int(row.backhand) == 1 else 0.0
		stats.set(stat, clampf(roundf(value), 1.0, 100.0))
	return stats


static func _play_style(style: String) -> AiPlayStyle:
	var values: Array = STYLE_PLAY[style]
	var play_style := AiPlayStyle.new()
	play_style.aggression = values[0]
	play_style.shot_power = values[1]
	play_style.topspin = values[2]
	play_style.court_position = values[3]
	play_style.consistency = values[4]
	play_style.drop_shots = values[5]
	play_style.preferred_pattern = STYLE_PATTERN[style]
	return play_style


## Gives a generated player of `height` (cm) a body and an appearance.
static func _set_look(player: PlayerData, height: int, rng: RandomNumberGenerator) -> void:
	var headband: bool = rng.randf() < HEADBAND_SHARE
	var heights: Dictionary[String, int] = GENERIC_HEADBAND_BODIES if headband else GENERIC_BODIES
	var bodies: Array = heights.keys()
	bodies.sort_custom(
		func(a: String, b: String) -> bool:
			return absi(heights[a] - height) < absi(heights[b] - height)
	)
	var body: String = bodies[0] if headband else bodies[rng.randi() % 3]
	player.body = load(BODY_DIR + body + "/" + body + ".glb")
	player.appearance = _appearance(headband, rng)


static func _appearance(headband: bool, rng: RandomNumberGenerator) -> PlayerAppearance:
	var appearance := PlayerAppearance.new()
	appearance.skin_texture = load(SKIN_DIR + _pick(SKINS, rng) + ".png")
	appearance.eye_texture = load(EYE_DIR + _pick(EYE_COLORS, rng) + ".png")
	appearance.hair_color = _pick(HAIR_COLORS, rng)
	var outfit: Array = _pick(KITS, rng)
	var kit := KitDesign.new()
	kit.shirt_pattern = load(KIT_DIR + "shirt_" + outfit[0] + ".png")
	kit.shirt_color = outfit[1]
	kit.shirt_second_color = outfit[2]
	kit.shirt_trim_color = outfit[3]
	kit.shorts_color = outfit[4]
	kit.shoes_trim_color = outfit[4]
	kit.headband = headband
	kit.wristbands = rng.randf() < WRISTBANDS_SHARE
	appearance.kit = kit
	return appearance


static func _pick(values: Array, rng: RandomNumberGenerator) -> Variant:
	return values[rng.randi() % values.size()]
