## Makes a player of the user's own for a career (see PlayerDraft), who can be seen while choosing.
@tool
class_name CreatePlayerWindow
extends OverlaidWindow

signal created(player: PlayerData)

const HAIR_NAMES: Array[String] = ["Black", "Dark Brown", "Brown", "Light Brown", "Blond", "Red"]
const EYE_NAMES: Array[String] = [
	"Brown", "Light Brown", "Blue", "Light Blue", "Green", "Gray", "Blue-Green"
]

@export var archetypes: Array[PlayerArchetype] = []

var _draft: PlayerDraft
var _pools: Array[NamePool] = []
var _taken: PackedStringArray = []

@onready var _first_name_edit: LineEdit = %FirstNameEdit
@onready var _last_name_edit: LineEdit = %LastNameEdit
@onready var _random_name_button: Button = %RandomNameButton
@onready var _country_button: OptionButton = %CountryButton
@onready var _hand_button: OptionButton = %HandButton
@onready var _backhand_button: OptionButton = %BackhandButton
@onready var _style_button: OptionButton = %StyleButton
@onready var _style_label: Label = %StyleLabel
@onready var _strokes_button: OptionButton = %StrokesButton
@onready var _racket_button: OptionButton = %RacketButton
@onready var _body_button: OptionButton = %BodyButton
@onready var _skin_button: OptionButton = %SkinButton
@onready var _hair_button: OptionButton = %HairButton
@onready var _eyes_button: OptionButton = %EyesButton
@onready var _kit_button: OptionButton = %KitButton
@onready var _wristbands_button: CheckButton = %WristbandsButton
@onready var _random_look_button: Button = %RandomLookButton
@onready var _preview: PlayerPreview = %PlayerPreview
@onready var _error_label: Label = %ErrorLabel
@onready var _create_button: Button = %CreateButton


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	_fill_lists()
	for edit: LineEdit in [_first_name_edit, _last_name_edit]:
		edit.text_changed.connect(_read_names.unbind(1))
	for button: OptionButton in [
		_country_button,
		_hand_button,
		_style_button,
		_strokes_button,
		_racket_button,
		_body_button,
		_skin_button,
		_hair_button,
		_eyes_button,
		_kit_button,
	]:
		button.item_selected.connect(_read_choices.unbind(1))
	_backhand_button.item_selected.connect(_on_backhand_selected)
	_wristbands_button.toggled.connect(_read_choices.unbind(1))
	_random_name_button.pressed.connect(_on_random_name_pressed)
	_random_look_button.pressed.connect(_on_random_look_pressed)
	_create_button.pressed.connect(_on_create_pressed)


## Opens with the player made before, or a new one; nobody in `players` can have the same name.
func open(players: Array[PlayerData]) -> void:
	_taken.clear()
	for player in players:
		_taken.append(player.last_name)
	if not _draft:
		_draft = PlayerDraft.new()
		_draft.country = _pools.pick_random()
		_draft.archetype = archetypes[0]
		_draft.racket = PlayerGenerator.racket_names()[0]
		_draft.pick_name(_taken)
		_draft.randomize_look()
	_show_draft()
	show()
	await get_tree().process_frame
	if visible:
		_country_button.grab_focus()


func _fill_lists() -> void:
	_pools = NamePools.load_pools().pools.duplicate()
	_pools.sort_custom(
		func(a: NamePool, b: NamePool) -> bool:
			return tr(a.country).naturalnocasecmp_to(tr(b.country)) < 0
	)
	for pool in _pools:
		_country_button.add_item(tr(pool.country))
	for text: String in [tr("Right-handed"), tr("Left-handed")]:
		_hand_button.add_item(text)
	for text: String in [tr("One-handed"), tr("Two-handed")]:
		_backhand_button.add_item(text)
	for archetype in archetypes:
		_style_button.add_item(tr(archetype.display_name))
	for racket in PlayerGenerator.racket_names():
		_racket_button.add_item(racket.capitalize())
		_racket_button.set_item_metadata(-1, racket)
	for racket in Mods.rackets:
		_racket_button.add_item((racket as RacketDesign).model)
		_racket_button.set_item_metadata(-1, racket.resource_path)
	var heights: Dictionary[String, int] = PlayerDraft.body_heights()
	for body in heights:
		var text: String = tr("%d cm")
		if body in PlayerGenerator.GENERIC_HEADBAND_BODIES:
			text = tr("%d cm, with a headband")
		_body_button.add_item(text % heights[body])
		_body_button.set_item_metadata(-1, body)
	for i in PlayerDraft.SKINS.size():
		_skin_button.add_item(tr("Tone %d") % (i + 1))
	for hair in HAIR_NAMES:
		_hair_button.add_item(tr(hair))
	for eyes in EYE_NAMES:
		_eyes_button.add_item(tr(eyes))
	for i in PlayerGenerator.KITS.size():
		_kit_button.add_item(tr("Outfit %d") % (i + 1))


## The strokes there are for the backhand.
func _fill_strokes() -> void:
	_strokes_button.clear()
	_strokes_button.add_item(tr("What suits the style"))
	_strokes_button.set_item_metadata(0, "")
	for strokes: String in PlayerDraft.STROKES_LIKE[_draft.backhand]:
		_strokes_button.add_item(tr("Like %s") % _name_of(strokes))
		_strokes_button.set_item_metadata(-1, strokes)
	_select(_strokes_button, _draft.strokes)


static func _name_of(strokes: String) -> String:
	return "-".join(
		Array(strokes.split("-")).map(func(part: String) -> String: return part.capitalize())
	)


func _show_draft() -> void:
	_first_name_edit.text = _draft.first_name
	_last_name_edit.text = _draft.last_name
	_country_button.select(_pools.find(_draft.country))
	_hand_button.select(int(_draft.is_left_handed))
	_backhand_button.select(_draft.backhand - 1)
	_style_button.select(archetypes.find(_draft.archetype))
	_fill_strokes()
	_select(_racket_button, _draft.racket)
	_select(_body_button, _draft.body)
	_skin_button.select(_draft.skin)
	_hair_button.select(_draft.hair)
	_eyes_button.select(_draft.eyes)
	_kit_button.select(_draft.kit)
	_wristbands_button.set_pressed_no_signal(_draft.wristbands)
	_refresh()


func _select(button: OptionButton, metadata: String) -> void:
	for i in button.item_count:
		if button.get_item_metadata(i) == metadata:
			button.select(i)
			return


func _refresh() -> void:
	_style_label.text = tr(_draft.archetype.description)
	_preview.show_player(_draft.build())
	_check_names()


func _check_names() -> void:
	var last_name: String = _draft.last_name.strip_edges()
	_error_label.text = ""
	if _draft.first_name.strip_edges().is_empty() or last_name.is_empty():
		_error_label.text = tr("Your player needs a first and a last name.")
	elif last_name in _taken:
		_error_label.text = tr("Somebody on the tour already has this last name.")
	_create_button.disabled = not _error_label.text.is_empty()


func _read_names() -> void:
	_draft.first_name = _first_name_edit.text
	_draft.last_name = _last_name_edit.text
	_check_names()


func _read_choices() -> void:
	_draft.country = _pools[_country_button.selected]
	_draft.is_left_handed = _hand_button.selected == 1
	_draft.archetype = archetypes[_style_button.selected]
	_draft.strokes = _strokes_button.get_selected_metadata()
	_draft.racket = _racket_button.get_selected_metadata()
	_draft.body = _body_button.get_selected_metadata()
	_draft.skin = _skin_button.selected
	_draft.hair = _hair_button.selected
	_draft.eyes = _eyes_button.selected
	_draft.kit = _kit_button.selected
	_draft.wristbands = _wristbands_button.button_pressed
	_refresh()


func _on_backhand_selected(index: int) -> void:
	_draft.backhand = index + 1
	_draft.strokes = ""
	_fill_strokes()
	_refresh()


func _on_random_name_pressed() -> void:
	_draft.pick_name(_taken)
	_show_draft()


func _on_random_look_pressed() -> void:
	_draft.randomize_look()
	_show_draft()


func _on_create_pressed() -> void:
	created.emit(_draft.build())
	close()
