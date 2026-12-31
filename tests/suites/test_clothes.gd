## The body under the player's clothes, and changing a soaked shirt.
extends TestSuite

const MODEL_SCENE: String = "res://scenes/player/model.tscn"
const PLAYER_DIR: String = "res://scenes/player/resources/data/"
## Match time (s) after which a shirt is soaked
const LONG: float = 3600.0

var _model: Model


func before_each() -> void:
	_model = load(MODEL_SCENE).instantiate()
	add_child(_model)


func after_each() -> void:
	_model.queue_free()


func test_soaked_shirt_is_changed() -> void:
	_dress_as("sinner")
	_model.exert_after_match_time(0.0)
	check(_model.shirt_sweat < Model.SOAKED_SHIRT, "a dry shirt stays on")
	_model.exert_after_match_time(LONG)
	check(_model.shirt_sweat >= Model.SOAKED_SHIRT, "a soaked shirt is changed")
	_model.exert_after_match_time(LONG, 0.0)
	check(_model.shirt_sweat < Model.SOAKED_SHIRT, "the new shirt is dry")
	check(_model.sweat > 0.9, "the player still sweats")


func test_body_goes_on_under_the_shirt() -> void:
	_dress_as("alcaraz")
	var skin: ShaderMaterial = _model.get_slot_mesh(&"Body").material_override
	check(skin.get_shader_parameter("shirt_worn"), "the shirt hides the trunk")
	_model.wears_shirt = false
	check(not _model.get_slot_mesh(&"Shirt").visible, "the shirt is off")
	check(not skin.get_shader_parameter("shirt_worn"), "the trunk shows")


## The cloth lies on the shapes of each body, also of one without sleeves after one with them.
func test_cloth_lies_on_every_body() -> void:
	for player_name: String in ["sinner", "alcaraz", "medvedev"]:
		_dress_as(player_name)
		var capsules: Dictionary = _model.get_skeleton().get_meta(BodyCapsule.META, {})
		for capsule_name: StringName in capsules:
			var radius: float = capsules[capsule_name].radius
			check(
				radius > 0.03 and radius < 0.2,
				"%s of %s is %.3f m thick" % [capsule_name, player_name, radius]
			)
		check(_model.cloth_bones.setting_count > 0, "the hems of %s hang" % player_name)


func test_outfit_suits_the_day_and_the_venue() -> void:
	var player: PlayerData = load(PLAYER_DIR + "djokovic.tres")
	var kits: Array[KitDesign] = player.appearance.kits()
	var pick: int = Outfits.get_pick(player)
	var wimbledon: Venue = load("res://scenes/environments/venues/wimbledon.tres")
	Outfits.set_pick(player, Outfits.AUTOMATIC)
	check_equal(Outfits.worn_by(player, Venue.us_open(), false), kits[0], "by day")
	check_equal(Outfits.worn_by(player, Venue.us_open(), true), kits[1], "at night")
	check(Outfits.worn_by(player, wimbledon, false).is_white(), "white at Wimbledon")
	check(not kits[0].is_white(), "the kit itself keeps its colors")
	Outfits.set_pick(player, 2)
	check_equal(Outfits.worn_by(player, Venue.us_open(), true), kits[2], "the one picked")
	Outfits.set_pick(player, pick)


## Every outfit has a name for the menu where there are several to pick from.
func test_outfits_are_named() -> void:
	for player in GlobalGameData.get_players():
		var kits: Array[KitDesign] = player.appearance.kits()
		for kit in kits:
			check(kits.size() == 1 or not kit.display_name.is_empty(), player.last_name)


func _dress_as(player_name: String) -> void:
	var player: PlayerData = load(PLAYER_DIR + player_name + ".tres")
	_model.load_body(player.body)
	_model.load_appearance(player.appearance)
