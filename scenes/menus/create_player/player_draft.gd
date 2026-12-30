## A player of the user's own in the making: what is chosen in the CreatePlayerWindow, and the
## player it makes (see PlayerGenerator): a talent of FIRST_AGE outside the world's top 100.
class_name PlayerDraft
extends RefCounted

const FIRST_AGE: int = 17
## Average rating to begin with
const FIRST_LEVEL: float = 71.0
## World ranking the first ratings are made for
const RANK: int = 130
## Skin tones: the texture and a tint over it
const SKINS: Array[Array] = [
	["light", Color.WHITE],
	["light_2", Color.WHITE],
	["olive", Color.WHITE],
	["olive_mature", Color.WHITE],
	["light", Color(0.77, 0.7, 0.65)],
	["light", Color(0.56, 0.49, 0.45)],
]
## Players whose captured strokes can be swung, by the backhand
const STROKES_LIKE: Dictionary[int, Array] = {
	1: ["federer"],
	2:
	[
		"alcaraz",
		"auger-aliassime",
		"cobolli",
		"de-minaur",
		"djokovic",
		"fils",
		"fritz",
		"jodar",
		"medvedev",
		"shelton",
		"sinner",
		"tiafoe",
		"zverev",
	],
}

var first_name: String = ""
var last_name: String = ""
var country: NamePool
var is_left_handed: bool = false
## 1 or 2 hands
var backhand: int = 2
var archetype: PlayerArchetype
## One of stroke_names(); "" for those that go with the archetype
var strokes: String = ""
## One of body_names(), and indices of the looks
var body: String = "generic_a"
var skin: int = 0
var eyes: int = 0
var hair: int = 0
var kit: int = 0
var wristbands: bool = false
var racket: String = ""


## The bodies to choose from with their heights (cm), the smallest first.
static func body_heights() -> Dictionary[String, int]:
	var all: Dictionary[String, int] = PlayerGenerator.GENERIC_BODIES.duplicate()
	all.merge(PlayerGenerator.GENERIC_HEADBAND_BODIES)
	var names: Array = all.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return all[a] < all[b])
	var sorted: Dictionary[String, int] = {}
	for body_name: String in names:
		sorted[body_name] = all[body_name]
	return sorted


## A name from the country, not one in `taken`.
func pick_name(taken: PackedStringArray) -> void:
	var free: Array = Array(country.last_names).filter(
		func(name: String) -> bool: return name not in taken
	)
	first_name = Array(country.first_names).pick_random()
	last_name = free.pick_random() if free else country.last_names[0]


## Everything at random but the way to play, which stays.
func randomize_look() -> void:
	body = body_heights().keys().pick_random()
	skin = randi() % SKINS.size()
	eyes = randi() % PlayerGenerator.EYE_COLORS.size()
	hair = randi() % PlayerGenerator.HAIR_COLORS.size()
	kit = randi() % PlayerGenerator.KITS.size()
	wristbands = randf() < PlayerGenerator.WRISTBANDS_SHARE


func build() -> PlayerData:
	var row: Dictionary = {
		"first_name": first_name.strip_edges(),
		"last_name": last_name.strip_edges(),
		"country": country.country,
		"country_code": country.country_code,
		"age": FIRST_AGE,
		"height": body_heights()[body],
		"hand": "L" if is_left_handed else "R",
		"backhand": backhand,
		"rank": RANK,
		"style": archetype.style,
		"racket": racket,
	}
	var player: PlayerData = PlayerGenerator.generated(row)
	PlayerGenerator.apply_facts(player, row)
	PlayerGenerator.shift_to_level(player.stats, FIRST_LEVEL)
	player.rank = 0
	if strokes:
		player.stroke_style = load(PlayerGenerator.STROKE_STYLE_DIR + strokes + ".tres")
	else:
		player.stroke_style = PlayerGenerator.stroke_style_for(row)
	player.body = PlayerGenerator.body_of(body)
	player.appearance = _appearance()
	return player


func _appearance() -> PlayerAppearance:
	var appearance := PlayerAppearance.new()
	appearance.skin_texture = load(PlayerGenerator.SKIN_DIR + SKINS[skin][0] + ".png")
	appearance.skin_tint = SKINS[skin][1]
	appearance.plain_face_texture = PlayerGenerator.plain_face_of(body)
	appearance.eye_texture = load(
		PlayerGenerator.EYE_DIR + PlayerGenerator.EYE_COLORS[eyes] + ".png"
	)
	appearance.hair_color = PlayerGenerator.HAIR_COLORS[hair]
	appearance.kit = PlayerGenerator.kit_design(
		kit, body in PlayerGenerator.GENERIC_HEADBAND_BODIES
	)
	appearance.kit.wristbands = wristbands
	return appearance
