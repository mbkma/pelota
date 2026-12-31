## Look of a player's body (see Model): skin, eyes and hair, and the kit they wear. The body's
## shape, hair style and kit garments come from the player's body (see PlayerData.body).
## Every field left unset (null, a color with alpha 0, or a share of -1) is taken from the base
## appearance (see Model), so player appearances only need what makes them different.
class_name PlayerAppearance
extends Resource

## Color meaning "not set, use the base appearance's"
const UNSET_COLOR := Color(0, 0, 0, 0)
## Share meaning "not set, use the base appearance's"
const UNSET_SHARE: float = -1.0

## Skin tone (from assets/textures/players/skin/) and a tint over it
@export var skin_texture: Texture2D
@export var skin_tint: Color = UNSET_COLOR
## The face painted from photos (see pelota-files/tools/faces/photo_faces.py), over the skin where
## its alpha says so; it has the brows and a short beard, and its body the shape that goes with it
@export var face_texture: Texture2D
## A face for every skin tone, where there is no `face_texture`: the one named as the body in
## assets/textures/players/faces/plain/ (see pelota-files/tools/faces/blend_faces.py)
@export var plain_face_texture: Texture2D
## Eye color (from assets/textures/players/eyes/)
@export var eye_texture: Texture2D
## Color of the hair and the eyebrows
@export var hair_color: Color = UNSET_COLOR
## Color of the beard; unset it is the hair's
@export var beard_color: Color = UNSET_COLOR
## How much the muscles and veins of the arms and legs stand out; -1: the base appearance's
@export_range(-1.0, 1.5, 0.05) var muscle_definition: float = UNSET_SHARE
## How densely hair grows on the arms and legs, in the color of the hair; -1: the base appearance's
@export_range(-1.0, 1.0, 0.05) var body_hair: float = UNSET_SHARE
## How much browner the arms and legs are than the skin under the kit; -1: the base appearance's
@export_range(-1.0, 1.0, 0.05) var sun_tan: float = UNSET_SHARE
@export var kit: KitDesign
## Other outfits the player has; the first of them is the one for the night (see Outfits)
@export var other_kits: Array[KitDesign] = []


## This appearance with every unset field taken from `base`.
func merged_onto(base: PlayerAppearance) -> PlayerAppearance:
	var merged: PlayerAppearance = base.duplicate()
	for property in get_property_list():
		if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var value: Variant = get(property.name)
		var is_unset: bool = (
			value == null
			or (value is Color and value == UNSET_COLOR)
			or (value is float and value == UNSET_SHARE)
		)
		if not is_unset:
			merged.set(property.name, value)
	return merged


## Every outfit of the player, the usual one first.
func kits() -> Array[KitDesign]:
	var all: Array[KitDesign] = [kit]
	all.append_array(other_kits)
	return all
