## Makes the players of a mod from its JSON files: like a player of the game, or made up from a
## rank and a style as the game does it for the lower ranked ones (see PlayerGenerator), with
## whatever the file changes.
class_name ModPlayerBuilder
extends RefCounted

const DATA_DIR: String = "res://scenes/player/resources/data/"
const GRUNT_DIR: String = "res://scenes/player/sounds/grunts/"
const LOGO_DIR: String = "res://assets/textures/players/kit/logos/"
const HANDS: Dictionary[String, String] = {"right": "R", "left": "L"}
## Rank the ratings of a player without one are made for
const RANK_WITHOUT_ONE: int = 50
const MAX_RANK: int = 5000
const MAX_OUTFITS: int = 8
## As many as the shader draws (see kit.gdshader)
const MAX_LOGOS_ON_GARMENT: int = 4

var _reader: ModReader
## The rackets of the mod, by their file names
var _rackets: Dictionary[String, RacketDesign] = {}


func _init(reader: ModReader, rackets: Dictionary[String, RacketDesign]) -> void:
	_reader = reader
	_rackets = rackets


## The player in `fields`; if `original` is given, a changed copy of it.
func build(fields: ModFields, original: PlayerData) -> PlayerData:
	var player: PlayerData = _start(fields, original)
	_read_facts(fields, player)
	fields.object("stats").fill(player.stats)
	fields.object("play_style").fill(player.play_style)
	fields.fill(player, ["first_return_depth", "second_return_depth", "is_retired"])
	if player.is_retired:
		player.rank = 0
	if fields.has("return_style"):
		player.return_style = fields.resource("return_style", PlayerGenerator.RETURN_STYLE_DIR)
	if fields.has("strokes"):
		player.stroke_style = fields.resource("strokes", PlayerGenerator.STROKE_STYLE_DIR)
	if fields.has("racket"):
		player.racket = _racket(fields)
	player.grip_color = fields.color("grip_color", player.grip_color)
	if fields.has("name_call"):
		player.name_call = _reader.read_sound(fields.text("name_call"))
	if fields.has("grunt"):
		player.grunt = _grunt(fields.object("grunt"), player.grunt)
	_read_body(fields, player)
	_read_look(fields.object("look"), player.appearance)
	_read_outfits(fields, player.appearance)
	fields.refuse_others()
	return player


## The player to begin with: a copy of the one it replaces or is like, or one made up
func _start(fields: ModFields, original: PlayerData) -> PlayerData:
	if original:
		return _copy(original)
	if not fields.has("like"):
		return _made_up(fields)
	var like: PlayerData = fields.resource("like", DATA_DIR)
	if not like:
		return _made_up(fields)
	var player: PlayerData = _copy(like)
	# Only the real one has earned these.
	player.name_call = null
	player.fact = ""
	player.rank = 0
	player.is_retired = false
	return player


static func _made_up(fields: ModFields) -> PlayerData:
	var rank: int = fields.whole("rank", 0, 0, MAX_RANK)
	var row: Dictionary = {
		"first_name": fields.text("first_name"),
		"last_name": fields.text("last_name"),
		"height": fields.whole("height", 185, 160, 215),
		"backhand": fields.whole("backhand", 2, 1, 2),
		"rank": rank if rank > 0 else RANK_WITHOUT_ONE,
		"style": fields.choice("style", "aggressive", PlayerGenerator.STYLE_STATS.keys()),
	}
	var player: PlayerData = PlayerGenerator.generated(row)
	player.stroke_style = PlayerGenerator.stroke_style_for(row)
	player.racket = PlayerGenerator.racket_of(PlayerGenerator.racket_names()[0])
	player.rank = 0
	return player


## A copy of `player` whose parts can be changed without changing it
static func _copy(player: PlayerData) -> PlayerData:
	var copy: PlayerData = player.duplicate()
	copy.stats = player.stats.duplicate() if player.stats else PlayerStatsProfile.new()
	copy.play_style = player.play_style.duplicate() if player.play_style else AiPlayStyle.new()
	copy.appearance = (
		player.appearance.duplicate() if player.appearance else PlayerAppearance.new()
	)
	copy.appearance.other_kits = copy.appearance.other_kits.duplicate()
	return copy


func _read_facts(fields: ModFields, player: PlayerData) -> void:
	var is_new: bool = not fields.has("replaces")
	for name: String in ["first_name", "last_name", "country"]:
		player.set(name, fields.text(name, "" if is_new else player.get(name), 30))
		if player.get(name).is_empty():
			fields.refuse(name, "is missing")
	player.country_code = fields.text("country_code", "" if is_new else player.country_code, 3)
	if player.country_code.length() != 3 or player.country_code != player.country_code.to_upper():
		fields.refuse("country_code", 'has to be three capital letters like "ESP"')
	player.age = fields.whole("age", player.age, 14, 99)
	player.height = fields.whole("height", player.height, 160, 215)
	player.hand = HANDS[fields.choice("hand", HANDS.find_key(player.hand), HANDS.keys())]
	player.backhand = fields.whole("backhand", player.backhand, 1, 2)
	player.rank = fields.whole("rank", player.rank, 0, MAX_RANK)
	player.fact = fields.text("fact", player.fact, 200)


func _racket(fields: ModFields) -> RacketDesign:
	var name: String = fields.text("racket")
	if _rackets.has(name):
		return _rackets[name]
	return fields.resource("racket", PlayerGenerator.RACKET_DIR)


## Grunts of a player of the game, or the mod's own sounds
func _grunt(fields: ModFields, old: PlayerGrunt) -> PlayerGrunt:
	var grunt: PlayerGrunt = old.duplicate() if old else PlayerGrunt.new()
	fields.fill(grunt)
	if fields.has("like"):
		grunt.sounds = fields.resource("like", GRUNT_DIR)
	if fields.has("sound"):
		grunt.sounds = _reader.read_sound(fields.text("sound"))
	if not grunt.sounds:
		fields.refuse("sound", "is missing, and so is 'like'")
	fields.refuse_others()
	return grunt


## The body, with the face that goes with it
func _read_body(fields: ModFields, player: PlayerData) -> void:
	if not fields.has("body"):
		return
	var bodies: PackedStringArray = []
	for name in ResourceLoader.list_directory(PlayerGenerator.BODY_DIR):
		name = name.trim_suffix("/")
		var file: String = "%s%s/%s.glb" % [PlayerGenerator.BODY_DIR, name, name]
		if not name.begins_with("kid_") and ResourceLoader.exists(file):
			bodies.append(name)
	var body: String = fields.choice("body", "", bodies)
	if body.is_empty():
		return
	player.body = PlayerGenerator.body_of(body)
	player.appearance.face_texture = null
	player.appearance.plain_face_texture = null
	var owner_path: String = DATA_DIR + body + ".tres"
	if ResourceLoader.exists(PlayerGenerator.PLAIN_FACE_DIR + body + ".png"):
		player.appearance.plain_face_texture = PlayerGenerator.plain_face_of(body)
	elif ResourceLoader.exists(owner_path):
		var owner: PlayerAppearance = (load(owner_path) as PlayerData).appearance
		player.appearance.face_texture = owner.face_texture
		player.appearance.plain_face_texture = owner.plain_face_texture


func _read_look(fields: ModFields, look: PlayerAppearance) -> void:
	fields.fill(look)
	look.skin_texture = _picture(
		fields, "skin", look.skin_texture, PlayerGenerator.SKIN_DIR, PlayerGenerator.SKINS
	)
	look.eye_texture = _picture(
		fields,
		"eyes",
		look.eye_texture,
		PlayerGenerator.EYE_DIR,
		ModFields.names_in(PlayerGenerator.EYE_DIR, "", ".png")
	)
	look.face_texture = _picture(fields, "face", look.face_texture, "", [])
	fields.refuse_others()


## "outfits" are all a player has, "more_outfits" come on top of those there are.
func _read_outfits(fields: ModFields, look: PlayerAppearance) -> void:
	var outfits: Array[ModFields] = fields.objects("outfits", MAX_OUTFITS)
	if not outfits.is_empty():
		look.kit = _outfit(outfits[0])
		look.other_kits = []
		for i in range(1, outfits.size()):
			look.other_kits.append(_outfit(outfits[i]))
	for outfit in fields.objects("more_outfits", MAX_OUTFITS):
		look.other_kits.append(_outfit(outfit))


func _outfit(fields: ModFields) -> KitDesign:
	var kit := KitDesign.new()
	fields.fill(kit)
	for garment: String in ["shirt", "shorts", "socks"]:
		var key: String = garment + "_pattern"
		var patterns: PackedStringArray = ModFields.names_in(
			PlayerGenerator.KIT_DIR, garment + "_", ".png"
		)
		# These two are how the cloth itself looks.
		var names: Array = Array(patterns).filter(
			func(name: String) -> bool: return name not in ["normal", "detail"]
		)
		kit.set(key, _picture(fields, key, null, PlayerGenerator.KIT_DIR + garment + "_", names))
	var count: Dictionary[StringName, int] = {}
	for logo_fields in fields.objects("logos", MAX_LOGOS_ON_GARMENT * KitLogo.Place.size()):
		var logo := KitLogo.new()
		logo_fields.fill(logo)
		logo.offset = logo_fields.vector("offset", Vector2.ZERO, 0.5)
		logo.texture = _picture(
			logo_fields, "picture", null, LOGO_DIR, ModFields.names_in(LOGO_DIR, "", ".png")
		)
		logo_fields.refuse_others()
		if not logo.texture:
			if not logo_fields.has("picture"):
				logo_fields.refuse("picture", "is missing")
			continue
		count[logo.get_slot()] = count.get(logo.get_slot(), 0) + 1
		if count[logo.get_slot()] > MAX_LOGOS_ON_GARMENT:
			fields.refuse("logos", "has more than %d on one garment" % MAX_LOGOS_ON_GARMENT)
		kit.logos.append(logo)
	fields.refuse_others()
	return kit


## The picture `key`: a file of the mod, or one of the game's `names` in `folder`; `old` if it is
## not given.
func _picture(
	fields: ModFields, key: String, old: Texture2D, folder: String, names: Array
) -> Texture2D:
	if not fields.has(key):
		return old
	var file: String = fields.text(key)
	if _reader.archive.has(file):
		return _reader.read_picture(file)
	if file in names:
		return load(folder + file + ".png")
	var choices: String = ", or one of: " + ", ".join(names) if names else ""
	fields.refuse(key, "has to be a picture of the mod" + choices)
	return old
